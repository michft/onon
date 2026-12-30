import Combine
import XCTest
@testable import Onon

@MainActor
final class PairingApprovalTests: XCTestCase {
    func testAlertDismissalWaitsUntilAfterViewUpdate() async {
        let model = AppModel()
        model.alertMessage = "Retry"
        let alert = RootView.alertPresented(model)
        var updates = 0
        let observer = model.$alertMessage.dropFirst().sink { _ in updates += 1 }
        defer { observer.cancel() }
        XCTAssertTrue(alert.wrappedValue)
        alert.wrappedValue = false
        alert.wrappedValue = false
        XCTAssertEqual(updates, 0)
        await finishViewUpdate()
        XCTAssertNil(model.alertMessage)
        XCTAssertEqual(updates, 1)
    }

    func testPairingSheetDismissalWaitsAndNeverApproves() async {
        let model = AppModel(pairingExchange: { _ in XCTFail("Dismissal must not pair") })
        model.receivePairing(payload: "onon://pair?server=http%3A%2F%2Fonon.local%3A3000&code=test")
        let sheet = RootView.pairingPresented(model)
        XCTAssertTrue(sheet.wrappedValue)
        sheet.wrappedValue = false
        XCTAssertNotNil(model.pendingPairing)
        await finishViewUpdate()
        XCTAssertNil(model.pendingPairing)
        await model.confirmPairing()
    }

    func testOldDismissalsLeaveRepeatedPromptsIntact() async {
        let model = AppModel()
        let payload = "onon://pair?server=http%3A%2F%2Fonon.local%3A3000&code=test"
        model.alertMessage = "Retry"
        model.receivePairing(payload: payload)
        let alert = RootView.alertPresented(model)
        let sheet = RootView.pairingPresented(model)
        alert.wrappedValue = false
        sheet.wrappedValue = false
        model.alertMessage = "Retry"
        model.cancelPairing()
        model.receivePairing(payload: payload)
        alert.wrappedValue = false
        sheet.wrappedValue = false
        await finishViewUpdate()
        XCTAssertEqual(model.alertMessage, "Retry")
        XCTAssertEqual(model.pendingPairing?.pairingCode, "test")
    }

    private func finishViewUpdate() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
    }

    func testReceivingCancellingAndInvalidLinksNeverExchangeCredentials() async {
        var exchanges = 0
        let model = AppModel(pairingExchange: { _ in exchanges += 1; throw PairingError.invalidCode })
        model.receivePairing(payload: "onon://pair?server=https%3A%2F%2Fexample.com&code=test")
        XCTAssertNil(model.pendingPairing)
        await model.confirmPairing()
        model.receivePairing(payload: "onon://pair?server=http%3A%2F%2Fonon.local%3A3000&code=test")
        XCTAssertEqual(model.pendingPairing?.serverURL.absoluteString, "http://onon.local:3000")
        model.cancelPairing()
        await model.confirmPairing()
        XCTAssertEqual(exchanges, 0)
    }

    func testExplicitApprovalExchangesOnlyDisplayedCandidateOnce() async {
        var exchanged: [PairingQRCode] = []
        let model = AppModel(pairingExchange: { value in exchanged.append(value); throw PairingError.invalidCode })
        model.receivePairing(payload: "onon://pair?server=http%3A%2F%2Fonon.local%3A3000&code=original")
        let displayed = model.pendingPairing
        model.receivePairing(payload: "onon://pair?server=http%3A%2F%2Fother.local%3A3000&code=replacement")
        XCTAssertEqual(model.pendingPairing, displayed)
        XCTAssertTrue(exchanged.isEmpty)
        await model.confirmPairing()
        await model.confirmPairing()
        XCTAssertEqual(exchanged, displayed.map { [$0] } ?? [])
        XCTAssertNil(model.pendingPairing)
        XCTAssertFalse(model.isPairing)
    }

    func testStoredServerWithoutMatchingApprovalCannotUpload() async throws {
        let previousURL = ServerConfiguration.serverURL
        let previousApproval = UserDefaults.standard.string(forKey: "approved-pairing-origin")
        defer {
            ServerConfiguration.serverURL = previousURL
            UserDefaults.standard.set(previousApproval, forKey: "approved-pairing-origin")
        }
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let database = try RecordingDatabase(fileURL: folder.appending(path: "test.sqlite"))
        let id = try await database.startRecording()
        try await database.setState(recordingID: id, from: .active, to: .finished)
        let approved = URL(string: "http://onon.local:3000")!
        ServerConfiguration.approve(approved)
        XCTAssertNotNil(ServerConfiguration.endpoint("api/v1/recordings"))
        ServerConfiguration.serverURL = URL(string: "http://other.local:3000")!
        XCTAssertNil(ServerConfiguration.endpoint("api/v1/recordings"))
        await SyncService(database: database).syncPending()
        let snapshot = try await database.recording(id: id)
        XCTAssertEqual(snapshot?.summary.syncState, .local)
        ServerConfiguration.serverURL = URL(string: "https://example.com")!
        XCTAssertNil(ServerConfiguration.endpoint("api/v1/recordings"))
        ServerConfiguration.serverURL = nil
        ServerConfiguration.serverURL = approved
        XCTAssertNil(ServerConfiguration.endpoint("api/v1/recordings"))
    }
}
