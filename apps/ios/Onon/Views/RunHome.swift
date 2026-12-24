import SwiftUI

enum RunDestination: Hashable {
    case hare, record, join(RunRole), saved, directions(UUID), server
}

struct RunHome: View {
    @EnvironmentObject private var model: AppModel
    @Binding var path: [RunDestination]
    let hasInvitations: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(AppBuild.name)
                        .font(.system(.largeTitle, design: .rounded, weight: .black))
                    TrailMark()
                        .frame(maxWidth: 174, minHeight: 66)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .accessibilityHidden(true)
                }
                if let recording = model.currentRecording {
                    Button {
                        path = [.hare, .record]
                    } label: {
                        Label(recording.summary.state == .paused ? "Return to paused recording" : "Return to recording",
                              systemImage: "record.circle")
                            .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                }
                Text("What’s your role today?")
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                roleLink(.hare, "Hare",
                         hasInvitations ? "Show your run invitations." : "Record a new trail or share a saved one.",
                         icon: "hare.fill", tint: .orange)
                roleLink(.join(.leader), RunRole.leader.title, "Reveal the trail as you go.",
                         icon: "flag.fill", tint: .teal)
                roleLink(.join(.hound), "Hound", "Follow the trail as it’s revealed.",
                         icon: "pawprint.fill", tint: .indigo)
                Divider().padding(.top, 6)
                ViewThatFits(in: .horizontal) {
                    HStack { tools }.fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading) { tools }
                }
                .frame(maxWidth: .infinity)
                .buttonStyle(.bordered)
                .controlSize(.large)
                ReportButton(workflow: .home)
                    .frame(maxWidth: .infinity)
                Text(AppBuild.label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(20)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder private var tools: some View {
        NavigationLink(value: RunDestination.saved) { Label("Saved trails", systemImage: "map") }
        NavigationLink(value: RunDestination.server) { Label("Server", systemImage: "laptopcomputer") }
    }

    private func roleLink(_ destination: RunDestination, _ title: String, _ detail: String,
                          icon: String, tint: Color) -> some View {
        NavigationLink(value: destination) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(tint)
                    .frame(width: 48, height: 48)
                    .background(tint.opacity(0.14), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.title3.bold())
                    Text(detail).font(.subheadline).foregroundStyle(.primary.opacity(0.72))
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(.tertiary)
            }
            .padding(18)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

private struct TrailMark: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let start = CGPoint(x: 9, y: h * 0.66)
            let end = CGPoint(x: w - 10, y: h * 0.25)
            var trail = Path()
            trail.move(to: start)
            trail.addCurve(to: CGPoint(x: w * 0.5, y: h * 0.5),
                           control1: CGPoint(x: w * 0.28, y: -h * 0.45),
                           control2: CGPoint(x: w * 0.72, y: h * 0.10))
            trail.addCurve(to: end, control1: CGPoint(x: w * 0.23, y: h * 1.11),
                           control2: CGPoint(x: w * 0.89, y: h * 1.10))
            context.stroke(trail, with: .color(.teal), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [5, 8]))
            for (point, color) in [(start, Color.orange), (end, Color.indigo)] {
                context.fill(Path(ellipseIn: CGRect(x: point.x - 7, y: point.y - 7, width: 14, height: 14)),
                             with: .color(color))
            }
        }
    }
}
