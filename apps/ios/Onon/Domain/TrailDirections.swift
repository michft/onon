import CoreLocation
import Foundation

struct TrailStep: Identifiable, Sendable {
    enum Action: Equatable, Sendable {
        case start, finish, follow, turn(TrailTurn)
        var title: String {
            switch self {
            case .start: "Start"
            case .finish: "Finish"
            case .follow: "Continue"
            case .turn(let turn): turn.instruction
            }
        }
        var symbol: String {
            switch self {
            case .start: "flag.fill"
            case .finish: "flag.checkered"
            case .follow: "arrow.up"
            case .turn(let turn): turn.symbol
            }
        }
    }

    let id: Int
    let action: Action
    let metres: Double
    let street: String?
    let marked: Bool
}

enum TrailDirections {
    /// Work in sample order. Repeated visits to one intersection are distinct.
    static func steps(for points: [TrailPoint],
                      street: (TrailPoint, TrailPoint?) -> String?) -> [TrailStep] {
        guard let first = points.first else { return [] }
        var distance = 0.0
        var nodes = [(point: first, metres: 0.0)]
        for i in points.indices.dropFirst() {
            distance += points[i].location.distance(from: points[i-1].location)
            if points[i].direction != nil || i == points.count - 1 || distance - nodes.last!.metres >= 6 {
                nodes.append((points[i], distance))
            }
        }

        var names = [String?]()
        for (i, node) in nodes.enumerated() {
            if Task.isCancelled { return [] }
            let next = i + 1 < nodes.count ? nodes[i+1].point : nil
            names.append(street(node.point, next))
        }
        var result = [TrailStep]()
        func append(_ action: TrailStep.Action, at i: Int, name: String?, marked: Bool = false) {
            result.append(TrailStep(id: result.count, action: action, metres: nodes[i].metres,
                                    street: name, marked: marked))
        }
        var current = names[0]
        append(.start, at: 0, name: current)
        var lastTurn = -Double.infinity
        for (i, node) in nodes.enumerated() {
            // Use only the outgoing leg to label a turn. Never look across another marker.
            let next = i + 1 < nodes.count && nodes[i+1].metres - node.metres <= 20 &&
                nodes[i+1].point.direction == nil ? names[i+1] : nil
            if let turn = node.point.direction {
                current = next ?? names[i]
                append(.turn(turn), at: i, name: current, marked: true)
                lastTurn = node.metres
                continue
            }
            guard i > 0, i + 1 < nodes.count else { continue }
            let changed = names[i] != nil && names[i] != current && names[i] == next
            let nearMark = nodes[(i-1)...(i+1)].contains { $0.point.direction != nil }
            let turn = bend(from: nodes[i-1].point, via: node.point, to: nodes[i+1].point)
            if let turn, !nearMark, node.metres - lastTurn >= 15 {
                current = next ?? names[i]
                append(.turn(turn), at: i, name: current)
                lastTurn = node.metres
            } else if changed && !nearMark {
                current = names[i]
                append(.follow, at: i, name: current)
            }
            if names[i] == nil && next == nil { current = nil }
        }
        append(.finish, at: nodes.count - 1, name: names.last ?? nil)
        return result
    }

    private static func bend(from a: TrailPoint, via b: TrailPoint, to c: TrailPoint) -> TrailTurn? {
        let scale = cos(b.latitude * .pi / 180)
        let x = (b.longitude - a.longitude) * scale, y = b.latitude - a.latitude
        let u = (c.longitude - b.longitude) * scale, v = c.latitude - b.latitude
        guard hypot(x,y) > 0.00004, hypot(u,v) > 0.00004 else { return nil }
        let angle = atan2(x * v - y * u, x * u + y * v) * 180 / .pi
        if abs(angle) >= 150 { return .uTurn }
        guard abs(angle) >= 55 else { return nil }
        return angle > 0 ? .left : .right
    }
}
