import Foundation

/// Time-of-day period that adjusts behaviour energy.
enum TimeOfDay: Sendable {
    case morning
    case afternoon
    case night

    static func current(calendar: Calendar = .current, date: Date = Date()) -> TimeOfDay {
        let hour = calendar.component(.hour, from: date)
        switch hour {
        case 6..<11: return .morning
        case 11..<21: return .afternoon
        default: return .night
        }
    }

    func multiplier(for action: CatAction) -> Double {
        switch self {
        case .morning:
            switch action {
            case .walk, .run, .stretch, .jump: return 1.3
            case .sleep: return 0.7
            default: return 1.0
            }
        case .afternoon:
            return 1.0
        case .night:
            switch action {
            case .sleep, .idle: return 1.8
            case .run, .jump, .zoomies: return 0.5
            default: return 1.0
            }
        }
    }
}
