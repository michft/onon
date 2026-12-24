import XCTest
@testable import Onon

@MainActor
final class RunSessionTests: XCTestCase {
    private func invitation(_ role: RunRole) -> RunInvite {
        RunInvite(server: URL(string: "http://laptop.local:3000")!, id: UUID(),
                  role: role, token: String(repeating: "a", count: 43))
    }

    func testQRRoundTripAndDestinationRestrictions() async throws {
        let invite = invitation(.leader)
        let payload = String(decoding: try JSONEncoder().encode(invite), as: UTF8.self)
        XCTAssertEqual(try RunInvite.scan(payload), invite)
        XCTAssertThrowsError(try RunInvite.scan(payload.replacingOccurrences(of: "laptop.local", with: "example.org")))
        XCTAssertThrowsError(try RunInvite.scan(payload.replacingOccurrences(of: invite.token, with: "invalid")))
    }

    func testRoleChoiceRequiresTheMatchingInvitation() async throws {
        for role in [RunRole.hound, .leader] {
            let invite = invitation(role)
            let payload = String(decoding: try JSONEncoder().encode(invite), as: UTF8.self)
            XCTAssertEqual(try RunInvite.scan(payload, for: role), invite)
            XCTAssertThrowsError(try RunInvite.scan(payload, for: role == .hound ? .leader : .hound)) {
                XCTAssertEqual($0 as? RunError, .wrongRole)
            }
        }
    }

    func testHoundWaitsAppendsRetainsOnDisconnectAndClearsOnClosure() async {
        var offsets: [String?] = []
        let session = RunSession(invite: invitation(.hound)) { request, _ in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertNil(request.httpBody)
            offsets.append(request.url?.query)
            switch offsets.count {
            case 1: return Data(#"{"role":"hound","released":0,"points":[]}"#.utf8)
            case 2: return Data(#"{"role":"hound","released":1,"points":[{"latitude":0,"longitude":1,"waypoint":true,"direction":"right"}]}"#.utf8)
            case 3: throw URLError(.notConnectedToInternet)
            default: throw RunError.closed
            }
        }
        await session.refresh()
        XCTAssertTrue(session.ready)
        XCTAssertTrue(session.points.isEmpty)
        session.start()
        XCTAssertFalse(session.active)
        await session.refresh()
        XCTAssertEqual(session.points.first?.waypoint, true)
        XCTAssertEqual(session.points.first?.direction, .right)
        await session.refresh()
        XCTAssertFalse(session.connected)
        XCTAssertEqual(session.points.count, 1)
        await session.refresh()
        XCTAssertTrue(session.closed)
        XCTAssertTrue(session.points.isEmpty)
        XCTAssertEqual(offsets, ["after=0", "after=0", "after=1", "after=1"])
    }

    func testConcurrentRefreshCannotFetchSamePageTwice() async {
        var calls = 0
        var nested: (() async -> Void)?
        let session = RunSession(invite: invitation(.hound)) { _, _ in
            calls += 1
            if calls == 1 { await nested?() }
            return Data(#"{"role":"hound","released":1,"points":[{"latitude":0,"longitude":1,"waypoint":false}]}"#.utf8)
        }
        nested = { [weak session] in await session?.refresh() }
        await session.refresh()
        XCTAssertEqual(calls, 1)
        XCTAssertTrue(session.connected)
        XCTAssertEqual(session.points.count, 1)
    }

    func testRejectsHiddenGeometryAndRoleMismatch() async {
        for role in ["leader", "hound"] {
            let session = RunSession(invite: invitation(.hound)) { _, _ in
                Data(#"{"role":"\#(role)","released":0,"points":[{"latitude":0,"longitude":1,"waypoint":false}]}"#.utf8)
            }
            await session.refresh()
            XCTAssertFalse(session.ready)
            XCTAssertTrue(session.points.isEmpty)
        }
    }

    func testLeaderRejoinsAndRetriesOnlyTheCount() async throws {
        var attempts = 0
        let session = RunSession(invite: invitation(.leader)) { request, _ in
            switch request.httpMethod {
            case "GET":
                return Data(#"{"role":"leader","released":1,"points":[{"latitude":0,"longitude":0,"waypoint":false},{"latitude":0,"longitude":1,"waypoint":true}]}"#.utf8)
            case "PUT":
                let body = try XCTUnwrap(request.httpBody)
                XCTAssertEqual(try JSONDecoder().decode([String: Int].self, from: body), ["released": 2])
                attempts += 1
                if attempts == 1 { throw URLError(.timedOut) }
                return Data(#"{"released":2}"#.utf8)
            case "DELETE": return Data()
            default: throw RunError.invalid
            }
        }
        await session.refresh()
        XCTAssertEqual(session.progress.count, 1)
        session.advance(to: 3)
        XCTAssertEqual(session.progress.count, 1)
        session.advance(to: 2)
        await session.refresh()
        XCTAssertEqual(session.released, 1)
        await session.refresh()
        XCTAssertEqual(session.released, 2)
        try await session.close()
        XCTAssertTrue(session.closed)
        XCTAssertTrue(session.points.isEmpty)
    }
}
