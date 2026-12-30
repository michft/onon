import SwiftUI

@main
struct OnonApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .task { await model.prepare() }
                .onOpenURL { url in
                    // Dev owns a different deep link. Scanned laptop QR codes
                    // keep the shared onon://pair wire format.
                    guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
                          parts.scheme == AppBuild.scheme else { return }
                    parts.scheme = "onon"
                    if let payload = parts.string { model.receivePairing(payload: payload) }
                }
        }
    }
}
