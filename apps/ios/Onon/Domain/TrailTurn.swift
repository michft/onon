enum TrailTurn: String, Codable, CaseIterable, Sendable {
    case left, straight, right, uTurn

    var title: String {
        switch self {
        case .left: "Left"
        case .straight: "Straight"
        case .right: "Right"
        case .uTurn: "U-turn"
        }
    }

    var symbol: String {
        switch self {
        case .left: "arrow.turn.up.left"
        case .straight: "arrow.up"
        case .right: "arrow.turn.up.right"
        case .uTurn: "arrow.uturn.down"
        }
    }

    var instruction: String {
        switch self {
        case .left: "Turn left"
        case .straight: "Go straight"
        case .right: "Turn right"
        case .uTurn: "Turn back"
        }
    }
}
