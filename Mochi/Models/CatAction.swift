import Foundation

/// Actions chosen by the behaviour engine (may map to one or more visual states).
enum CatAction: String, CaseIterable, Codable, Sendable {
    case idle
    case sit
    case walk
    case groom
    case sleep
    case stretch
    case jump
    case run
    case curious
    case lookAround

    // Rare events
    case zoomies
    case hugeJump
    case rollOver
    case wave
    case pawTap

    // Interaction-driven
    case followCursor
    case pounce
    case happy

    var defaultState: CatState {
        switch self {
        case .idle: return .idle
        case .sit: return .sit
        case .walk, .followCursor: return .walkRight
        case .groom: return .groom
        case .sleep: return .sleep
        case .stretch: return .stretch
        case .jump, .pounce, .hugeJump: return .jump
        case .run, .zoomies: return .run
        case .curious, .lookAround: return .curious
        case .rollOver: return .sit
        case .wave, .pawTap: return .happy
        case .happy: return .happy
        }
    }
}
