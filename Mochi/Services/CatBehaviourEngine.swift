import Foundation

/// Weighted behaviour decision engine with anti-repeat and rare events.
final class CatBehaviourEngine {
    struct Configuration {
        var personality: Personality
        var timeOfDay: TimeOfDay
        var animationSpeed: Double
    }

    var configuration = Configuration(
        personality: .lazy,
        timeOfDay: .current(),
        animationSpeed: 1.0
    )

    private var consecutiveAction: CatAction = .idle
    private var consecutiveCount = 0
    private var decisionTimer: Timer?
    private var followCursorUntil: Date?
    private var isInterrupted = false

    var onActionChosen: ((CatAction, CatState) -> Void)?

    /// Base weights for routine behaviour decisions.
    private let baseWeights: [CatAction: Double] = [
        .idle: 40,
        .sit: 20,
        .walk: 15,
        .groom: 8,
        .sleep: 5,
        .stretch: 5,
        .jump: 3,
        .run: 2,
        .curious: 2
    ]

    func start() {
        stop()
        scheduleNextDecision(after: randomInterval())
    }

    func stop() {
        decisionTimer?.invalidate()
        decisionTimer = nil
    }

    func interrupt(with action: CatAction) {
        isInterrupted = true
        perform(action)
        isInterrupted = false
    }

    func handleCursor(at point: CGPoint, catPosition: CGPoint) {
        let distance = hypot(point.x - catPosition.x, point.y - catPosition.y)
        guard distance < 120 else { return }

        onActionChosen?(.lookAround, .curious)

        if let until = followCursorUntil, until > Date() {
            onActionChosen?(.followCursor, .walkRight)
            return
        }

        let roll = Double.random(in: 0...1)
        if roll < 0.05 {
            interrupt(with: .pounce)
        } else if roll < 0.15 {
            followCursorUntil = Date().addingTimeInterval(5)
            interrupt(with: .followCursor)
        }
    }

    func handleClick() {
        interrupt(with: .happy)
    }

    private func scheduleNextDecision(after interval: TimeInterval) {
        decisionTimer?.invalidate()
        decisionTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            self?.decideNextAction()
        }
    }

    private func randomInterval() -> TimeInterval {
        Double.random(in: 4...8) / max(configuration.animationSpeed, 0.5)
    }

    private func decideNextAction() {
        defer { scheduleNextDecision(after: randomInterval()) }
        guard !isInterrupted else { return }

        if Double.random(in: 0...1) < RareEvent.triggerChance,
           let event = RareEvent.allCases.randomElement() {
            perform(event.action)
            return
        }

        guard let action = pickWeightedAction() else { return }
        perform(action)
    }

    private func pickWeightedAction() -> CatAction? {
        var weights: [CatAction: Double] = [:]
        for (action, base) in baseWeights {
            let mod = configuration.personality.multiplier(for: action)
                * configuration.timeOfDay.multiplier(for: action)
            weights[action] = base * mod
        }

        if consecutiveCount >= 3 {
            weights[consecutiveAction] = 0
        }

        return WeightedRandom.pick(from: weights)
    }

    private func perform(_ action: CatAction) {
        if action == consecutiveAction {
            consecutiveCount += 1
        } else {
            consecutiveAction = action
            consecutiveCount = 1
        }

        let state: CatState
        switch action {
        case .walk:
            state = Bool.random() ? .walkLeft : .walkRight
        case .followCursor:
            state = .walkRight
        default:
            state = action.defaultState
        }

        onActionChosen?(action, state)
    }
}
