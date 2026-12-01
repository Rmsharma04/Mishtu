import Foundation

/// Selects motivational quotes without immediate repeats.
final class MotivationQuoteService {
    private let defaults: UserDefaults
    private var timer: Timer?

    var onQuote: ((MotivationQuote) -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func start(enabled: Bool, intervalMinutes: Double) {
        stop()
        guard enabled else { return }

        let interval = max(intervalMinutes, 1) * 60
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.fireQuote()
        }
        // First quote after a short delay so launch isn't noisy.
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) { [weak self] in
            self?.fireQuote()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func nextQuote() -> MotivationQuote {
        let lastID = defaults.integer(forKey: SettingsKeys.lastQuoteID)
        var candidates = MotivationQuotes.all
        if candidates.count > 1 {
            candidates.removeAll { $0.id == lastID }
        }
        let quote = candidates.randomElement() ?? MotivationQuotes.all[0]
        defaults.set(quote.id, forKey: SettingsKeys.lastQuoteID)
        return quote
    }

    private func fireQuote() {
        onQuote?(nextQuote())
    }
}
