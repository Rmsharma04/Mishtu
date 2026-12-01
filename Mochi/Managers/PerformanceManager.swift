import Foundation
import SpriteKit

/// Throttles SpriteKit frame rate based on cat activity to save CPU.
@MainActor
final class PerformanceManager {
    private weak var view: SKView?

    func attach(to view: SKView) {
        self.view = view
    }

    func update(for state: CatState, isPaused: Bool) {
        guard let view else { return }
        if isPaused {
            view.isPaused = true
            view.preferredFramesPerSecond = 15
            return
        }
        view.isPaused = false
        view.preferredFramesPerSecond = state.preferredFPS
    }
}
