import SpriteKit

/// Companion SKScene whose `update(_:)` is the single physics tick source.
final class MochiCompanionScene: SKScene {
    weak var world: MochiWorld?
    weak var physics: MochiPhysicsController?
    weak var cat: CatNode?
    weak var debugOverlay: MochiPhysicsDebugOverlay?

    private var lastUpdateTime: TimeInterval = 0
    private var isTornDown = false

    /// Stops the physics tick and drops every reference it walks.
    ///
    /// The session calls this before dismantling anything, so no frame can run
    /// against half-released state or schedule new work during shutdown.
    func teardown() {
        isTornDown = true
        isPaused = true
        world = nil
        physics = nil
        cat = nil
        debugOverlay = nil
    }

    override func update(_ currentTime: TimeInterval) {
        guard !isTornDown else { return }

        let dt: CGFloat
        if lastUpdateTime == 0 {
            dt = 1.0 / 60.0
        } else {
            dt = CGFloat(currentTime - lastUpdateTime)
        }
        lastUpdateTime = currentTime

        guard let world, let physics, let cat else { return }

        physics.step(deltaTime: dt, world: world)
        cat.syncRenderPosition(from: physics)

        // `cat` reports the state without hopping to the behaviour engine, which
        // is main-actor isolated and must not be read from the render callback.
        debugOverlay?.refresh(
            world: world,
            physics: physics,
            behaviorState: cat.currentBehaviorState,
            sceneSize: size
        )
    }
}
