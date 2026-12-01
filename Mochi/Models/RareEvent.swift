import Foundation

/// Very rare surprise behaviours triggered by the behaviour engine.
enum RareEvent: String, CaseIterable, Sendable {
    case zoomies
    case hugeJump
    case rollOver
    case lookAtCursor
    case wave
    case pawTap

    var action: CatAction {
        switch self {
        case .zoomies: return .zoomies
        case .hugeJump: return .hugeJump
        case .rollOver: return .rollOver
        case .lookAtCursor: return .lookAround
        case .wave: return .wave
        case .pawTap: return .pawTap
        }
    }

    /// Probability per eligible decision tick (~0.5%).
    static let triggerChance: Double = 0.005
}
