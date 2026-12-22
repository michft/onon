import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        let pairing = Self.pairingPresented(model)
        Group {
            if model.isReady {
                RunView()
            } else {
                ProgressView("Opening recordings…")
            }
        }
        .alert("Onon", isPresented: Self.alertPresented(model)) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.alertMessage ?? "")
        }
        .sheet(isPresented: pairing) {
            if let candidate = model.pendingPairing {
                VStack(spacing: 20) {
                    Text(ServerConfiguration.serverURL == nil ? "Pair with this laptop?" : "Replace paired laptop?")
                        .font(.title2.bold())
                    Text(candidate.serverURL.absoluteString)
                        .font(.headline)
                        .textSelection(.enabled)
                    Text("Completed recordings, including precise GPS locations, will upload automatically to this laptop after approval. Only approve a laptop you trust.")
                    Button("Pair and enable uploads") { Task { await model.confirmPairing() } }
                        .buttonStyle(.borderedProminent)
                        .disabled(model.isSyncing || model.isPairing)
                    Button("Cancel", role: .cancel) { pairing.wrappedValue = false }
                }
                .padding()
                .presentationDetents([.medium, .large])
            }
        }
    }

    static func alertPresented(_ model: AppModel) -> Binding<Bool> {
        presentation(id: { model.alertID }) { model.alertMessage = nil }
    }

    static func pairingPresented(_ model: AppModel) -> Binding<Bool> {
        presentation(id: { model.pairingID }) { model.cancelPairing() }
    }

    private static func presentation(id: @escaping () -> UUID?, dismiss: @escaping () -> Void) -> Binding<Bool> {
        let presentedID = id()
        return Binding(
            get: { presentedID != nil && presentedID == id() },
            set: { visible in
                guard !visible, let presentedID else { return }
                // SwiftUI can write false during a view update. Only dismiss the prompt it showed.
                DispatchQueue.main.async {
                    guard id() == presentedID else { return }
                    dismiss()
                }
            }
        )
    }
}
