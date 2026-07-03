import Foundation

/// Behavioral states Mochi can be in.
enum MochiBehaviorState: String, CaseIterable, Sendable {
    case idle
    case sit
    case walk
    case groom
    case sleep
    case stretch

    var logName: String {
        rawValue.prefix(1).uppercased() + rawValue.dropFirst()
    }

    /// States where a motivational speech bubble may appear.
    var isSpeechBubbleEligible: Bool {
        self == .idle || self == .sit
    }
}

/// Duration bounds and valid transitions for a behavior state.
struct MochiStateDefinition {
    let minDuration: TimeInterval
    let maxDuration: TimeInterval
    let allowedNext: [MochiBehaviorState]
}
