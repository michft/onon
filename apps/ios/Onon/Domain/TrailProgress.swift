import CoreLocation
import Foundation

struct TrailPoint: Codable, Equatable {
    let latitude: Double
    let longitude: Double
    let waypoint: Bool
    var direction: TrailTurn?

    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
    var location: CLLocation { .init(latitude: latitude, longitude: longitude) }
}

/// Only the leader evaluates fixes. The shared cursor counts a contiguous prefix.
struct TrailProgress {
    private(set) var count: Int
    private var anchor: CLLocation?
    private var latest: Date?

    init(count: Int = 0) { self.count = count }

    mutating func observe(_ fix: CLLocation, on trail: [TrailPoint], now: Date = Date()) {
        guard count < trail.count, (0...20).contains(fix.horizontalAccuracy),
              abs(fix.timestamp.timeIntervalSince(now)) <= 10,
              fix.timestamp > (latest ?? .distantPast) else { return }
        latest = fix.timestamp
        guard fix.distance(from: trail[count].location) <= 20 else { return }
        if count == 0 {
            count = 1
            anchor = fix
            return
        }

        let start = trail[count - 1].location
        let origin = anchor ?? start
        let moved = fix.distance(from: origin)
        guard moved >= 2 else { return }
        if let anchor, moved > 5 + 9 * fix.timestamp.timeIntervalSince(anchor.timestamp) { return }

        // Stop at the first local minimum, reversal or gap. Never search for a
        // better match further along a switchback, even inside the same circle.
        var previous = start
        var pathLength = 0.0
        var closest = fix.distance(from: start)
        let initial = count
        while count < trail.count {
            let next = trail[count].location
            let step = previous.distance(from: next)
            let distance = fix.distance(from: next)
            pathLength += step
            // With sparse sampling the next point may still be 20 m ahead.
            // Allow that margin once, never carry it around a corner.
            let sparse = count == initial && step >= 20
            guard distance <= 20, pathLength <= moved + (sparse ? 20 : 5) else { break }
            if step >= 0.5 {
                guard Self.forward(origin, fix, previous, next),
                      distance < (sparse ? origin.distance(from: next) : closest) else { break }
            }
            previous = next
            closest = distance
            count += 1
            if sparse { break }
        }
        if count != initial { anchor = fix }
    }

    private static func forward(_ from: CLLocation, _ to: CLLocation,
                                _ a: CLLocation, _ b: CLLocation) -> Bool {
        let scale = cos(a.coordinate.latitude * .pi / 180)
        let dx = (to.coordinate.longitude - from.coordinate.longitude) * scale
        let dy = to.coordinate.latitude - from.coordinate.latitude
        let x = (b.coordinate.longitude - a.coordinate.longitude) * scale
        let y = b.coordinate.latitude - a.coordinate.latitude
        return dx * x + dy * y > 0.15 * hypot(dx, dy) * hypot(x, y)
    }
}
