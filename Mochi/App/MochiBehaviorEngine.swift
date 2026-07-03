import Foundation

/// Chooses Mochi's next behavior state with weighted randomness and anti-repeat rules.
@MainActor
final class MochiBehaviorEngine {
    /// Keeps the engine alive for the app lifetime — `RedWindowTest` does not retain it.
    private static var activeInstance: MochiBehaviorEngine?

    weak var cat: CatNode?

    /// Called whenever Mochi enters a new behavior state.
    var onStateDidChange: ((MochiBehaviorState) -> Void)?

    private(set) var currentState: MochiBehaviorState = .idle
    private var stateTimer: Timer?
    private var lastState: MochiBehaviorState?
    private var consecutiveCount = 0
    private var isPetting = false
    private var resumeState: MochiBehaviorState?

    private static let definitions: [MochiBehaviorState: MochiStateDefinition] = [
        .idle: MochiStateDefinition(
            minDuration: 3, maxDuration: 8,
            allowedNext: [.sit, .walk, .groom, .stretch, .sleep]
        ),
        .sit: MochiStateDefinition(
            minDuration: 4, maxDuration: 10,
            allowedNext: [.idle, .walk, .groom, .sleep]
        ),
        .walk: MochiStateDefinition(
            minDuration: 5, maxDuration: 12,
            allowedNext: [.idle, .sit, .groom]
        ),
        .groom: MochiStateDefinition(
            minDuration: 3, maxDuration: 6,
            allowedNext: [.idle, .sit, .walk]
        ),
        .sleep: MochiStateDefinition(
            minDuration: 8, maxDuration: 15,
            allowedNext: [.idle, .stretch, .sit]
        ),
        .stretch: MochiStateDefinition(
            minDuration: 2, maxDuration: 4,
            allowedNext: [.idle, .walk, .sit, .groom]
        )
    ]

    func start(with cat: CatNode) {
        Self.activeInstance = self
        self.cat = cat
        enter(.idle)
    }

    func stop() {
        stateTimer?.invalidate()
        stateTimer = nil
        isPetting = false
        resumeState = nil
        if Self.activeInstance === self {
            Self.activeInstance = nil
        }
    }

    func handlePet(at scenePoint: CGPoint) {
        guard !isPetting, let cat else { return }

        isPetting = true
        resumeState = currentState
        print("Petting started (resume: \(currentState.logName))")

        cat.beginPetting(at: scenePoint) { [weak self] in
            self?.finishPetting()
        }
    }

    private func finishPetting() {
        guard isPetting else { return }
        isPetting = false

        let state = resumeState ?? currentState
        resumeState = nil
        print("Petting finished — resuming \(state.logName)")

        guard let cat else { return }
        cat.applyBehavior(state)
        scheduleTransition(from: state)
        onStateDidChange?(state)
    }

    deinit {
        stateTimer?.invalidate()
    }

    private func enter(_ state: MochiBehaviorState) {
        if state == lastState {
            consecutiveCount += 1
        } else {
            consecutiveCount = 1
        }
        lastState = state
        currentState = state

        print("Entering state: \(state.logName)")
        print("Current State: \(state.logName)")

        startAnimation(for: state)
        scheduleTransition(from: state)
        onStateDidChange?(state)
    }

    private func startAnimation(for state: MochiBehaviorState) {
        guard !isPetting else { return }
        guard let cat else {
            print("Animation started: \(state.logName) — failed (cat is nil)")
            return
        }
        cat.applyBehavior(state)
        print("Animation started: \(state.logName)")
    }

    private func scheduleTransition(from state: MochiBehaviorState) {
        stateTimer?.invalidate()
        stateTimer = nil

        guard let definition = Self.definitions[state] else {
            print("Timer started: \(state.logName) — failed (no definition)")
            return
        }

        let duration = Double.random(in: definition.minDuration...definition.maxDuration)
        print("Timer started: \(state.logName) (\(String(format: "%.1f", duration))s)")

        let timer = Timer(timeInterval: duration, repeats: false) { [weak self] _ in
            DispatchQueue.main.async {
                self?.handleTimerFinished(from: state)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        stateTimer = timer
    }

    private func handleTimerFinished(from state: MochiBehaviorState) {
        print("Timer finished: \(state.logName)")

        if isPetting {
            print("Next state selected: — deferred (petting)")
            return
        }

        guard currentState == state else {
            print("Next state selected: — ignored (state changed since timer was scheduled)")
            return
        }

        transition(from: state)
    }

    private func transition(from state: MochiBehaviorState) {
        guard let definition = Self.definitions[state] else { return }
        let next = pickNext(from: definition.allowedNext)
        print("Next state selected: \(next.logName)")
        enter(next)
    }

    private func pickNext(from allowed: [MochiBehaviorState]) -> MochiBehaviorState {
        var candidates = allowed

        if consecutiveCount >= 2, let lastState {
            candidates.removeAll { $0 == lastState }
        }

        if candidates.isEmpty {
            candidates = allowed
        }

        return candidates.randomElement() ?? .idle
    }
}
