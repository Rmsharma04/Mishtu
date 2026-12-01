import Foundation

/// Install-time personality that biases behaviour weights.
enum Personality: String, CaseIterable, Codable, Identifiable, Sendable {
    case lazy
    case playful
    case curious
    case sleepy
    case energetic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .lazy: return "Lazy"
        case .playful: return "Playful"
        case .curious: return "Curious"
        case .sleepy: return "Sleepy"
        case .energetic: return "Energetic"
        }
    }

    /// Weight multipliers applied on top of base behaviour weights.
    func multiplier(for action: CatAction) -> Double {
        switch self {
        case .lazy:
            switch action {
            case .sleep, .sit, .idle: return 1.4
            case .run, .jump, .zoomies: return 0.5
            default: return 1.0
            }
        case .playful:
            switch action {
            case .jump, .run, .curious, .zoomies: return 1.6
            case .sleep: return 0.6
            default: return 1.0
            }
        case .curious:
            switch action {
            case .curious, .lookAround, .followCursor: return 1.8
            default: return 1.0
            }
        case .sleepy:
            switch action {
            case .sleep: return 2.0
            case .idle, .sit: return 1.3
            case .run: return 0.4
            default: return 1.0
            }
        case .energetic:
            switch action {
            case .run, .walk, .stretch, .jump: return 1.5
            case .sit: return 0.7
            default: return 1.0
            }
        }
    }

    static func random() -> Personality {
        allCases.randomElement() ?? .lazy
    }
}
