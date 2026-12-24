import SwiftUI

struct TrailDirectionsView: View {
    @EnvironmentObject private var model: AppModel
    let recordingID: UUID
    @State private var steps: [TrailStep]?
    @State private var error: String?

    var body: some View {
        Group {
            if let error {
                ContentUnavailableView("Couldn’t load directions", systemImage: "exclamationmark.triangle",
                                       description: Text(error))
            } else if let steps, let finish = steps.last {
                List {
                    Section {
                        ForEach(steps) { step in
                            HStack(spacing: 14) {
                                Image(systemName: step.action.symbol)
                                    .font(.title3.bold())
                                    .frame(width: 40, height: 40)
                                    .foregroundStyle(step.marked ? .white : .primary)
                                    .background(step.marked ? Color(uiColor: .trailMark) : Color.secondary.opacity(0.13), in: Circle())
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(step.action.title).font(.headline)
                                    Text(step.street ?? "Street unknown").foregroundStyle(.secondary)
                                    if step.marked { Text("Hare’s mark").font(.caption.bold()).foregroundStyle(.secondary) }
                                }
                                Spacer()
                                Text(distance(step.metres)).monospacedDigit().font(.subheadline)
                            }
                            .padding(.vertical, 4)
                            .accessibilityElement(children: .combine)
                        }
                    } header: {
                        Text("\(distance(finish.metres)) · Distance from start")
                    } footer: {
                        Text("Street names and unmarked turns are estimates from the recorded path and offline map. © OpenStreetMap contributors · Protomaps")
                    }
                }
            } else if steps != nil {
                ContentUnavailableView("No GPS points", systemImage: "location.slash",
                                       description: Text("No directions were recorded for this trail."))
            } else {
                ProgressView("Reading trail…")
            }
        }
        .navigationTitle("Trail directions")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: recordingID) {
            do {
                let recording = try await model.finishedRecording(recordingID)
                let result = await Self.makeSteps(recording)
                if !Task.isCancelled { steps = result }
            } catch { self.error = error.localizedDescription }
        }
    }

    nonisolated private static func makeSteps(_ recording: RecordingSnapshot) async -> [TrailStep] {
        var index = StreetIndex()
        let points = recording.samples.map {
            TrailPoint(latitude: $0.latitude, longitude: $0.longitude, waypoint: false,
                       direction: recording.directions[$0.id])
        }
        return TrailDirections.steps(for: points) { index.street(at: $0, toward: $1) }
    }

    private func distance(_ metres: Double) -> String {
        metres < 1000 ? "\(Int(metres.rounded())) m" : String(format: "%.2f km", metres / 1000)
    }
}
