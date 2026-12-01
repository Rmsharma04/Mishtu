import Foundation

/// Limits callback frequency for expensive monitors (e.g. global mouse).
final class Throttle {
    private let interval: TimeInterval
    private var lastFire: Date = .distantPast

    init(interval: TimeInterval) {
        self.interval = interval
    }

    func shouldFire() -> Bool {
        let now = Date()
        guard now.timeIntervalSince(lastFire) >= interval else { return false }
        lastFire = now
        return true
    }
}
