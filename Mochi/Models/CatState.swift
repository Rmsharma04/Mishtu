import Foundation

/// Visual and behavioural states the cat can be in.
enum CatState: String, CaseIterable, Codable, Sendable {
    case idle
    case sit
    case walkLeft
    case walkRight
    case sleep
    case stretch
    case groom
    case lookAround
    case jump
    case run
    case happy
    case curious

    var isMovementState: Bool {
        switch self {
        case .walkLeft, .walkRight, .run:
            return true
        default:
            return false
        }
    }

    var isLooping: Bool {
        switch self {
        case .idle, .sit, .walkLeft, .walkRight, .sleep, .run:
            return true
        default:
            return false
        }
    }

    var preferredFPS: Int {
        switch self {
        case .sleep: return 15
        case .idle, .sit: return 30
        case .walkLeft, .walkRight, .run, .jump: return 60
        default: return 45
        }
    }
}
