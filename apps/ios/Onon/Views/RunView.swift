import CoreImage.CIFilterBuiltins
import SwiftUI

struct RunView: View {
    @State private var path: [RunDestination] = []
    @State private var invitations: [RunInvite] = []
    @State private var session: RunSession?

    var body: some View {
        if let session {
            NavigationStack {
                RunMap(session: session) {
                    session.pause()
                    self.session = nil
                }
                .navigationTitle(session.invite.role == .leader ? "Release trail" : "Follow trail")
                .navigationBarTitleDisplayMode(.inline)
            }
        } else {
            NavigationStack(path: $path) {
                RunHome(path: $path, hasInvitations: !invitations.isEmpty)
                    .navigationDestination(for: RunDestination.self) { destination in
                        switch destination {
                        case .hare: HareView(invitations: $invitations)
                        case .record:
                            RecordingView { id in
                                guard path.last == .record else { return }
                                path[path.count - 1] = .directions(id)
                            }
                        case .directions(let id): TrailDirectionsView(recordingID: id)
                        case .join(let role):
                            JoinRunView(role: role) { invite in
                                path.removeAll()
                                session = RunSession(invite: invite)
                            }
                        case .saved: RecordingsView()
                        case .server: PairingView()
                        }
                    }
            }
        }
    }
}

private struct JoinRunView: View {
    @EnvironmentObject private var model: AppModel
    let role: RunRole
    let join: (RunInvite) -> Void
    @State private var pending: RunInvite?
    @State private var scannedPayload: String?
    @State private var scanning = false

    private var leader: Bool { role == .leader }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Image(systemName: leader ? "flag.fill" : "pawprint.fill")
                    .font(.largeTitle)
                    .foregroundStyle(leader ? Color.teal : .indigo)
                    .accessibilityHidden(true)
                Text(leader ? "Release the trail" : "Follow the trail")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(leader
                     ? "Ask the hare for the private QR code. You’ll see the whole trail first. At the starting point, tap Start release. The trail appears for hounds as you move along it."
                     : "Ask the hare for the hound QR code. You’ll see your own position and the parts of the trail that have been released.")
                Label("Join the same Wi-Fi as the run laptop. Outside its range, trail updates stop.", systemImage: "wifi")
                    .foregroundStyle(.secondary)
                if model.currentRecording?.summary.state == .active {
                    Label("Your own recording is still running. Go back to pause or finish it.", systemImage: "record.circle")
                }
                Button { scanning = true } label: {
                    Label(leader ? "Scan private code" : "Scan hound code", systemImage: "qrcode.viewfinder")
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                Text("No laptop pairing needed. Joining won’t upload your recordings.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(role.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $scanning, onDismiss: readCode) {
            NavigationStack {
                QRCodeScannerView { payload in
                    scannedPayload = payload
                    scanning = false
                }
                .navigationTitle(leader ? "Scan private code" : "Scan hound code")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Cancel") { scanning = false } }
            }
        }
        .alert("Join as \(role.title)?", isPresented: Binding(
            get: { pending != nil }, set: { if !$0 { pending = nil } }
        ), presenting: pending) { invite in
            Button("Join") { join(invite) }
            Button("Cancel", role: .cancel) {}
        } message: { invite in
            Text("Join only if you trust this run laptop.\n\(invite.server.absoluteString)")
        }
    }

    private func readCode() {
        guard let payload = scannedPayload else { return }
        scannedPayload = nil
        do { pending = try RunInvite.scan(payload, for: role) }
        catch RunError.wrongRole {
            model.alertMessage = leader
                ? "That’s a hound invitation. Ask the hare for the private code."
                : "That’s the private leader code. Ask the hare for the hound code."
        } catch {
            model.alertMessage = "That code didn’t work. Ask the hare to show the run invitation for your role."
        }
    }
}

private struct HareView: View {
    @EnvironmentObject private var model: AppModel
    @Binding var invitations: [RunInvite]
    @State private var selected: RecordingSummary?
    @State private var creating = false
    @State private var confirmForget = false

    var body: some View {
        List {
            Section {
                NavigationLink(value: RunDestination.record) {
                    Label(model.currentRecording == nil ? "Record a trail" : "Return to recording",
                          systemImage: "record.circle")
                        .font(.headline)
                        .padding(.vertical, 8)
                }
                if model.recordings.contains(where: { $0.state == .finished }) {
                    NavigationLink(value: RunDestination.saved) {
                        Label("Saved trail directions", systemImage: "list.number")
                    }
                }
            } footer: {
                Text("Mark turns as you go. Finish to see street names and directions. Recording works offline. Allow precise location and Always access to keep recording with your phone locked.")
            }
            if invitations.isEmpty {
                share
            } else {
                Section {
                    ForEach(invitations, id: \.role) { invite in
                        NavigationLink {
                            InvitationCode(invite: invite)
                        } label: {
                            Label(invite.role == .leader ? "Private leader code" : "Hound code",
                                  systemImage: invite.role == .leader ? "lock.fill" : "qrcode")
                        }
                    }
                    Button("Forget codes", role: .destructive) { confirmForget = true }
                        .confirmationDialog("Forget both invitation codes?", isPresented: $confirmForget) {
                            Button("Forget codes", role: .destructive) { invitations = [] }
                        } message: {
                            Text("The run stays open, but you won’t be able to show these codes again.")
                        }
                } header: {
                    Text("Run invitations")
                } footer: {
                    Text("Show the private code only to the trailmaster or trailmistress. Everyone else scans the hound code. Codes expire in 24 hours and disappear if you quit Onon.")
                }
            }
        }
        .navigationTitle("Hare")
        .disabled(creating)
        .navigationBarBackButtonHidden(creating)
        .confirmationDialog("Create a 24-hour run?", isPresented: Binding(
            get: { selected != nil }, set: { if !$0 { selected = nil } }
        ), presenting: selected) { recording in
            Button("Create run") {
                creating = true
                Task {
                    defer { creating = false }
                    do { invitations = try await RunInvite.create(recordingID: recording.id) }
                    catch { model.alertMessage = "Couldn’t create the run. Check Wi-Fi and confirm this trail synced to the paired laptop." }
                }
            }
        } message: { recording in
            Text("The leader will see the whole trail recorded \(recording.startedAt.formatted()), including its start and finish. Hounds see only released sections.")
        }
    }

    @ViewBuilder private var share: some View {
        let finished = model.recordings.filter { $0.state == .finished }
        let usable = finished.filter { $0.sampleCount >= 2 }
        Section {
            if usable.isEmpty {
                Text(finished.isEmpty
                     ? "Finish a trail first. You can share it later from this phone."
                     : "Your trail needs at least two GPS points. Record a new trail while moving.")
            } else if !model.isPaired {
                Text("Your trail is saved on this phone. Pair with the run laptop to upload completed recordings and create invitation codes.")
                NavigationLink("Connect to laptop", value: RunDestination.server)
            } else {
                if usable.contains(where: { $0.syncState != .confirmed }) {
                    if model.isSyncing {
                        ProgressView("Sending saved trails…")
                    } else {
                        Button("Sync saved trails") { Task { await model.syncNow() } }
                        Text("If a trail is missing, connect to the laptop’s Wi-Fi and try again.")
                            .font(.footnote)
                    }
                }
                ForEach(usable.filter { $0.syncState == .confirmed }) { recording in
                    Button { selected = recording } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(recording.startedAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.headline)
                            Text("\(recording.sampleCount) points · \(recording.waypointCount) waypoints")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            if creating { ProgressView("Creating invitations…") }
        } header: {
            Text(model.isPaired && usable.contains(where: { $0.syncState == .confirmed }) ? "Choose a trail to share" : "Share a saved trail")
        } footer: {
            if !usable.isEmpty {
                Text("Everyone needs the laptop’s Wi-Fi for trail updates.")
            }
        }
    }
}

private struct InvitationCode: View {
    let invite: RunInvite

    var body: some View {
        VStack(spacing: 16) {
            Text(invite.role.title).font(.title2.bold())
            if let image = code {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .padding(24)
                    .background(.white)
                    .accessibilityLabel("Run QR code for \(invite.role.title)")
            } else {
                Text("Could not generate invitation.")
            }
            Text(invite.role == .leader ? "Anyone with this code can see and release the full trail." : "Choose Hound in Onon and scan this code.")
        }
        .padding()
    }

    private var code: UIImage? {
        guard let data = try? JSONEncoder().encode(invite) else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = data
        guard let output = filter.outputImage,
              let image = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: image)
    }
}

private struct RunMap: View {
    @ObservedObject var session: RunSession
    let leave: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @State private var recenter = 0
    @State private var preview = false
    @State private var manual: Double?
    @State private var confirmAdvance = false
    @State private var confirmClose = false
    @State private var failedClose = false

    var body: some View {
        VStack(spacing: 10) {
            if session.closed {
                ContentUnavailableView("Run ended or invitation expired", systemImage: "flag.checkered")
            } else if !session.ready {
                ProgressView("Connecting to run…")
                if !session.connected { Text("Check local network access. Retrying automatically.").font(.caption) }
            } else {
                if let style = BundledMap.cachedStyleURL(dark: colorScheme == .dark) {
                    MapCanvas(styleURL: style, recording: nil, visibleBounds: .constant(nil),
                              initialZoomLevel: 16, recenterRequest: recenter,
                              runPoints: session.points.prefix(visibleCount))
                    .overlay(alignment: .topTrailing) {
                        Button { recenter += 1 } label: {
                            Image(systemName: "location.fill").frame(width: 44, height: 44)
                        }
                        .background(.regularMaterial, in: Circle())
                        .accessibilityLabel("Follow my location")
                        .padding()
                    }
                } else {
                    ContentUnavailableView("Offline map unavailable", systemImage: "map")
                }
                if !session.connected { Label("Offline · Retrying", systemImage: "wifi.slash") }
                if session.invite.role == .leader {
                    controls.padding(.horizontal)
                } else {
                    Text(session.points.isEmpty ? "Waiting for trail release" : "Following released trail")
                }
            }
        }
        .padding(.bottom)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { Button("Leave", action: leave) }
            ToolbarItem(placement: .topBarTrailing) {
                ReportButton(workflow: session.invite.role == .leader ? .release : .follow).labelStyle(.iconOnly)
            }
            if session.invite.role == .leader && session.ready && !session.closed {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("End", role: .destructive) { confirmClose = true }
                }
            }
        }
        .confirmationDialog("End run and revoke both invitations?", isPresented: $confirmClose) {
            Button("End run", role: .destructive) {
                Task {
                    do { try await session.close() }
                    catch { failedClose = true }
                }
            }
        } message: { Text("Offline phones may retain the last released trail until they reconnect.") }
        .alert("Could not end run. Release paused. Reconnect and retry.", isPresented: $failedClose) {
            Button("OK") {}
        }
        .task {
            while !Task.isCancelled && !session.closed {
                await session.refresh()
                try? await Task.sleep(for: .seconds(3))
            }
        }
        .onDisappear { session.pause() }
    }

    private var visibleCount: Int {
        if let manual { return Int(manual) }
        return preview ? session.released : session.points.count
    }

    @ViewBuilder private var controls: some View {
        VStack(spacing: 8) {
            Text("\(session.released) of \(session.points.count) points released")
            if session.progress.count > session.released {
                Text("Waiting to send \(session.progress.count - session.released) points").font(.caption)
            }
            if let manual {
                Text("Preview through point \(Int(manual))").font(.headline)
                Slider(value: Binding(get: { manual }, set: { self.manual = $0 }),
                       in: Double(session.progress.count)...Double(session.points.count), step: 1)
                    .accessibilityLabel("Release through point")
                HStack {
                    Button("Cancel") { self.manual = nil }
                    Button("Release section") { confirmAdvance = true }
                        .disabled(Int(manual) <= session.progress.count)
                }
                .confirmationDialog("Release through point \(Int(manual))?", isPresented: $confirmAdvance) {
                    Button("Release to all hounds", role: .destructive) {
                        session.advance(to: Int(manual))
                        self.manual = nil
                    }
                }
            } else {
                Toggle("Show hounds’ view", isOn: $preview)
                if session.progress.count < session.points.count {
                    HStack {
                        if session.active {
                            Button("Pause release") { session.pause() }
                        } else {
                            Button("Start release") { session.start() }
                            Button("Advance manually") { manual = Double(session.progress.count) }
                        }
                    }.buttonStyle(.borderedProminent)
                    if session.active {
                        ReleaseStatus(recorder: session.recorder)
                    } else {
                        Text("Keep this map open. The visible trail end may suggest your position.").font(.caption)
                    }
                }
            }
        }
    }
}

private struct ReleaseStatus: View {
    @ObservedObject var recorder: LocationRecorder
    var body: some View {
        Text(recorder.lastError ?? (recorder.lastLocation == nil ? "Waiting for GPS" : "Following trail in order · 20 m radius"))
            .font(.caption)
    }
}
