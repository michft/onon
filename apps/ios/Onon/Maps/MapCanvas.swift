import CoreLocation
import MapLibre
import SwiftUI
import UIKit

extension UIColor {
    static let trailMark = UIColor(red: 0.01, green: 0.36, blue: 0.38, alpha: 1)
}

struct MapCanvas: UIViewRepresentable {
    let styleURL: URL?
    let recording: RecordingSnapshot?
    @Binding var visibleBounds: OfflineBounds?
    var initialZoomLevel: Double = 11
    var recenterRequest = 0
    var runPoints: ArraySlice<TrailPoint>?

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> MLNMapView {
        let map = MLNMapView(frame: .zero, styleURL: styleURL)
        map.delegate = context.coordinator
        map.showsUserLocation = true
        map.logoView.isHidden = false
        map.attributionButton.isHidden = false
        map.maximumZoomLevel = 19
        // Opens on the last known fix so Melbourne users do not start in Sydney.
        let start = runPoints?.first?.coordinate ?? CLLocationManager().location?.coordinate ?? CLLocationCoordinate2D(latitude: -33.8685, longitude: 151.2024)
        map.setCenter(start, zoomLevel: initialZoomLevel, animated: false)
        return map
    }

    func updateUIView(_ map: MLNMapView, context: Context) {
        context.coordinator.parent = self
        if map.styleURL != styleURL, let styleURL { map.styleURL = styleURL }
        if context.coordinator.lastRecenterRequest != recenterRequest {
            context.coordinator.lastRecenterRequest = recenterRequest
            map.userTrackingMode = .follow
        }
        if let runPoints {
            context.coordinator.renderRun(runPoints, on: map)
        } else {
            context.coordinator.render(recording, on: map)
        }
    }

    final class Coordinator: NSObject, MLNMapViewDelegate {
        var parent: MapCanvas
        var lastRecenterRequest = 0

        private var renderedRecordingID: UUID?
        private var track: MLNPolyline?
        private var directionMarkers: [Int: DirectionAnnotation] = [:]
        private var renderedSampleCount = 0
        private var renderedWaypointIDs: Set<UUID> = []

        init(parent: MapCanvas) { self.parent = parent }

        private func extendTrack<C: Collection>(_ points: C, on map: MLNMapView)
            where C.Element == CLLocationCoordinate2D {
            guard points.count > renderedSampleCount, points.count > 1 else { return }
            if let track {
                var added = Array(points.dropFirst(renderedSampleCount))
                track.appendCoordinates(&added, count: UInt(added.count))
            } else {
                var coordinates = Array(points)
                let line = MLNPolyline(coordinates: &coordinates, count: UInt(coordinates.count))
                map.addAnnotation(line)
                track = line
            }
        }

        func renderRun(_ points: ArraySlice<TrailPoint>, on map: MLNMapView) {
            guard points.count != renderedSampleCount else { return }
            if points.count < renderedSampleCount {
                map.removeAnnotations(map.annotations ?? [])
                track = nil
                renderedSampleCount = 0
            }
            let added = points.dropFirst(renderedSampleCount)
            extendTrack(points.lazy.map(\.coordinate), on: map)
            for (offset, point) in added.enumerated() where point.waypoint || renderedSampleCount + offset == 0 {
                let marker = WaypointAnnotation()
                marker.coordinate = point.coordinate
                map.addAnnotation(marker)
            }
            for point in added {
                if let turn = point.direction {
                    map.addAnnotation(DirectionAnnotation(turn: turn, coordinate: point.coordinate))
                }
            }
            renderedSampleCount = points.count
        }

        /// Extends the drawn track and waypoints in place; rebuilding them per GPS fix grows with recording length.
        func render(_ recording: RecordingSnapshot?, on map: MLNMapView) {
            if recording?.summary.id != renderedRecordingID || (recording?.samples.count ?? 0) < renderedSampleCount {
                let prior = map.annotations ?? []
                if !prior.isEmpty { map.removeAnnotations(prior) }
                renderedRecordingID = recording?.summary.id
                track = nil
                renderedSampleCount = 0
                renderedWaypointIDs = []
                directionMarkers = [:]
            }
            guard let recording else { return }

            extendTrack(recording.samples.lazy.map(\.coordinate), on: map)
            renderedSampleCount = recording.samples.count

            for (index, marker) in directionMarkers where recording.directions[index] != marker.turn {
                map.removeAnnotation(marker)
                directionMarkers[index] = nil
            }
            for (index, turn) in recording.directions where directionMarkers[index] == nil {
                guard recording.samples.indices.contains(index) else { continue }
                let marker = DirectionAnnotation(turn: turn, coordinate: recording.samples[index].coordinate)
                directionMarkers[index] = marker
                map.addAnnotation(marker)
            }

            let newWaypoints = recording.waypoints.filter { !renderedWaypointIDs.contains($0.id) }
            guard !newWaypoints.isEmpty else { return }
            map.addAnnotations(newWaypoints.map { waypoint in
                let marker = WaypointAnnotation()
                marker.coordinate = CLLocationCoordinate2D(latitude: waypoint.latitude, longitude: waypoint.longitude)
                return marker
            })
            renderedWaypointIDs.formUnion(newWaypoints.map(\.id))
        }

        func mapView(_ mapView: MLNMapView, regionDidChangeAnimated animated: Bool) {
            let value = mapView.visibleCoordinateBounds
            parent.visibleBounds = OfflineBounds(
                west: value.sw.longitude, south: value.sw.latitude,
                east: value.ne.longitude, north: value.ne.latitude
            )
        }

        func mapView(_ mapView: MLNMapView, imageFor annotation: MLNAnnotation) -> MLNAnnotationImage? {
            if let marker = annotation as? DirectionAnnotation {
                let key = "turn-" + marker.turn.rawValue
                if let cached = mapView.dequeueReusableAnnotationImage(withIdentifier: key) { return cached }
                let image = UIGraphicsImageRenderer(size: CGSize(width: 36, height: 36)).image { context in
                    UIColor.white.setFill()
                    context.cgContext.fillEllipse(in: CGRect(x: 0, y: 0, width: 36, height: 36))
                    UIColor.trailMark.setFill()
                    context.cgContext.fillEllipse(in: CGRect(x: 2, y: 2, width: 32, height: 32))
                    let style = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)
                    if let icon = UIImage(systemName: marker.turn.symbol, withConfiguration: style) {
                        icon.withTintColor(.white, renderingMode: .alwaysOriginal)
                            .draw(at: CGPoint(x: 18 - icon.size.width / 2, y: 18 - icon.size.height / 2))
                    }
                }
                return MLNAnnotationImage(image: image, reuseIdentifier: key)
            }
            guard annotation is WaypointAnnotation else { return nil }
            let identifier = "waypoint-circle-dot"
            if let reused = mapView.dequeueReusableAnnotationImage(withIdentifier: identifier) { return reused }
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: 28, height: 28))
            let image = renderer.image { context in
                UIColor.white.withAlphaComponent(0.85).setFill()
                context.cgContext.fillEllipse(in: CGRect(x: 2, y: 2, width: 24, height: 24))
                UIColor.black.setStroke()
                context.cgContext.setLineWidth(3)
                context.cgContext.strokeEllipse(in: CGRect(x: 2, y: 2, width: 24, height: 24))
                UIColor.black.setFill()
                context.cgContext.fillEllipse(in: CGRect(x: 10, y: 10, width: 8, height: 8))
            }
            return MLNAnnotationImage(image: image, reuseIdentifier: identifier)
        }

        func mapView(_ mapView: MLNMapView, alphaForShapeAnnotation annotation: MLNShape) -> CGFloat { 1 }

        func mapView(_ mapView: MLNMapView, strokeColorForShapeAnnotation annotation: MLNShape) -> UIColor {
            UIColor.systemOrange
        }

        func mapView(_ mapView: MLNMapView, lineWidthForPolylineAnnotation annotation: MLNPolyline) -> CGFloat { 5 }
    }
}

private final class DirectionAnnotation: MLNPointAnnotation {
    let turn: TrailTurn

    init(turn: TrailTurn, coordinate: CLLocationCoordinate2D) {
        self.turn = turn
        super.init()
        self.coordinate = coordinate
        title = turn.instruction
    }

    required init?(coder: NSCoder) { return nil }
}

private final class WaypointAnnotation: MLNPointAnnotation {}
