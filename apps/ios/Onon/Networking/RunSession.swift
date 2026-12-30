import CoreLocation
import Foundation

enum RunRole: String, Codable {
    case leader, hound
    var title: String { self == .leader ? "Trailmaster or trailmistress" : "Hound" }
}

struct RunInvite: Codable, Equatable {
    let server: URL
    let id: UUID
    let role: RunRole
    let token: String

    static func scan(_ payload: String) throws -> Self {
        let invite = try JSONDecoder().decode(Self.self, from: Data(payload.utf8))
        let origin = try LocalServer.origin(invite.server)
        guard invite.token.utf8.count == 43,
              invite.token.range(of: "^[A-Za-z0-9_-]+$", options: .regularExpression) != nil
        else { throw RunError.invalid }
        return Self(server: origin, id: invite.id, role: invite.role, token: invite.token)
    }

    static func scan(_ payload: String, for role: RunRole) throws -> Self {
        let invite = try scan(payload)
        guard invite.role == role else { throw RunError.wrongRole }
        return invite
    }

    static func create(recordingID: UUID) async throws -> [RunInvite] {
        guard let server = ServerConfiguration.approvedServerURL,
              let token = try DeviceTokenStore.load() else { throw RunError.invalid }
        var request = URLRequest(url: server.appending(path: "api/v1/runs"))
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(["recordingId": recordingID])
        struct Tokens: Decodable { let id: UUID, leaderToken: String, houndToken: String }
        let data = try await send(request, token: token)
        let result = try JSONDecoder().decode(Tokens.self, from: data)
        return [
            Self(server: server, id: result.id, role: .leader, token: result.leaderToken),
            Self(server: server, id: result.id, role: .hound, token: result.houndToken)
        ]
    }

    func request(_ method: String, after: Int? = nil, released: Int? = nil) throws -> URLRequest {
        var url = server.appending(path: "api/v1/runs/\(id.uuidString)")
        if let after { url.append(queryItems: [.init(name: "after", value: String(after))]) }
        var request = URLRequest(url: url)
        request.httpMethod = method
        if let released { request.httpBody = try JSONEncoder().encode(["released": released]) }
        return request
    }

    static func send(_ request: URLRequest, token: String) async throws -> Data {
        var request = request
        request.timeoutInterval = 8
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.httpShouldHandleCookies = false
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if request.httpBody != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        let (data, response) = try await URLSession.shared.data(for: request, delegate: RejectServerRedirects())
        guard let http = response as? HTTPURLResponse else { throw RunError.invalid }
        if http.statusCode == 403 { throw RunError.closed }
        guard (200...299).contains(http.statusCode) else { throw RunError.invalid }
        return data
    }
}

enum RunError: Error { case invalid, closed, wrongRole }

@MainActor
final class RunSession: ObservableObject {
    let invite: RunInvite
    let recorder = LocationRecorder()
    @Published private(set) var points: [TrailPoint] = []
    @Published private(set) var released = 0
    @Published private(set) var active = false
    @Published private(set) var connected = false
    @Published private(set) var closed = false
    @Published private(set) var ready = false
    @Published private(set) var progress = TrailProgress()
    private var refreshing = false
    private let send: (URLRequest, String) async throws -> Data

    init(invite: RunInvite, send: @escaping (URLRequest, String) async throws -> Data = RunInvite.send) {
        self.invite = invite
        self.send = send
        recorder.onAcceptedLocation = { [weak self] fix in
            guard let self, self.active else { return }
            self.progress.observe(fix, on: self.points)
        }
    }

    func start() {
        guard ready, !closed, invite.role == .leader else { return }
        active = true
        recorder.startCapture()
    }

    func pause() {
        active = false
        recorder.stopCapture()
    }

    func advance(to count: Int) {
        guard invite.role == .leader, !active, !closed,
              count > progress.count, count <= points.count else { return }
        progress = TrailProgress(count: count)
    }

    func close() async throws {
        guard invite.role == .leader else { throw RunError.invalid }
        pause()
        _ = try await send(invite.request("DELETE"), invite.token)
        clear()
    }

    private func clear() {
        pause()
        closed = true
        points = []
        progress = TrailProgress()
        released = 0
    }

    func refresh() async {
        // MainActor permits re-entry at each network await. Only one request
        // may own the current offset until the response has been applied.
        guard !closed, !refreshing else { return }
        refreshing = true
        defer { refreshing = false }
        do {
            if ready && invite.role == .leader && progress.count > released {
                struct Receipt: Decodable { let released: Int }
                let target = progress.count
                let data = try await send(invite.request("PUT", released: target), invite.token)
                let count = try JSONDecoder().decode(Receipt.self, from: data).released
                guard !closed, count >= target, count <= points.count else { throw RunError.invalid }
                released = count
            } else {
                struct Page: Decodable { let role: RunRole, released: Int, points: [TrailPoint] }
                let data = try await send(invite.request("GET", after: points.count), invite.token)
                let page = try JSONDecoder().decode(Page.self, from: data)
                let end = points.count + page.points.count
                guard !closed, page.role == invite.role, page.released >= released,
                      page.released <= end, invite.role == .leader || page.released == end,
                      page.points.allSatisfy({ CLLocationCoordinate2DIsValid($0.coordinate) })
                else { throw RunError.invalid }
                if !page.points.isEmpty { points += page.points }
                released = page.released
                ready = true
            }
            if released > progress.count { progress = TrailProgress(count: released) }
            if active && released == points.count { pause() }
            connected = true
        } catch RunError.closed {
            clear()
        } catch {
            connected = false
        }
    }
}
