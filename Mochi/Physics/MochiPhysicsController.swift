import CoreGraphics
import Foundation

/// Single source of truth for Mishtu's world-space position and motion.
///
/// Knows nothing about screens, docks, behaviors, or sprites. Movement is
/// driven by a horizontal walk target and constrained via `MochiWorld`.
final class MochiPhysicsController {
    private(set) var position: CGPoint
    private(set) var velocity: CGVector = .zero

    /// Horizontal destination in scene space. `nil` means coast / idle.
    private(set) var walkTargetX: CGFloat?

    /// Fired once when the current walk target is reached and horizontal speed
    /// has settled. Cleared after invoke so callers re-arm per leg.
    var onArrivedAtTarget: (() -> Void)?

    /// Points per second — cruise speed for a ~4s crossing of the default span.
    var maxWalkSpeed: CGFloat = 62
    /// Points per second² toward the desired walk velocity.
    var walkAcceleration: CGFloat = 140
    /// Points per second² when no walk target is set.
    var friction: CGFloat = 220
    /// Distance (points) at which the target counts as reached.
    var arrivalThreshold: CGFloat = 2.5
    /// Horizontal speed below which arrival is accepted.
    var arrivalSpeedEpsilon: CGFloat = 4

    init(position: CGPoint) {
        self.position = position
    }

    /// Teleport for spawn / reset only. Does not animate.
    func place(at point: CGPoint) {
        position = point
        velocity = .zero
        walkTargetX = nil
    }

    func setWalkTarget(x: CGFloat) {
        walkTargetX = x
    }

    func clearWalkTarget() {
        walkTargetX = nil
        onArrivedAtTarget = nil
    }

    /// Drop the walk goal and let friction bring velocity to rest.
    func stop() {
        walkTargetX = nil
        onArrivedAtTarget = nil
    }

    /// Integrate one frame. `world` supplies bounds; never screen geometry.
    func step(deltaTime: CGFloat, world: MochiWorld) {
        let dt = max(0, min(deltaTime, 1.0 / 15.0))
        guard dt > 0 else { return }

        if let targetX = walkTargetX {
            integrateTowardTarget(targetX, dt: dt)
        } else {
            applyFriction(dt: dt)
        }

        position.x += velocity.dx * dt
        // v1 is always grounded — no airborne Y motion.
        position.y += velocity.dy * dt
        velocity.dy = 0

        constrain(to: world)
        checkArrival()
    }

    // MARK: - Integration

    private func integrateTowardTarget(_ targetX: CGFloat, dt: CGFloat) {
        let dx = targetX - position.x
        let distance = abs(dx)
        let direction: CGFloat = dx >= 0 ? 1 : -1

        let brakingDistance = (maxWalkSpeed * maxWalkSpeed) / (2 * max(walkAcceleration, 1))
        let desiredSpeed: CGFloat
        if distance <= arrivalThreshold {
            desiredSpeed = 0
        } else if distance < brakingDistance {
            desiredSpeed = maxWalkSpeed * (distance / brakingDistance)
        } else {
            desiredSpeed = maxWalkSpeed
        }

        let desiredVelocity = direction * desiredSpeed
        let delta = desiredVelocity - velocity.dx
        let maxDelta = walkAcceleration * dt
        if abs(delta) <= maxDelta {
            velocity.dx = desiredVelocity
        } else {
            velocity.dx += delta > 0 ? maxDelta : -maxDelta
        }
    }

    private func applyFriction(dt: CGFloat) {
        let speed = abs(velocity.dx)
        if speed <= 0.01 {
            velocity.dx = 0
            return
        }
        let reduction = friction * dt
        if reduction >= speed {
            velocity.dx = 0
        } else {
            velocity.dx -= (velocity.dx > 0 ? reduction : -reduction)
        }
    }

    private func constrain(to world: MochiWorld) {
        let bounds = world.movementConstraints(forFeetAt: position)
        position.y = bounds.groundY

        if position.x < bounds.minX {
            position.x = bounds.minX
            if velocity.dx < 0 { velocity.dx = 0 }
        } else if position.x > bounds.maxX {
            position.x = bounds.maxX
            if velocity.dx > 0 { velocity.dx = 0 }
        }
    }

    private func checkArrival() {
        guard let targetX = walkTargetX else { return }
        let distance = abs(targetX - position.x)
        guard distance <= arrivalThreshold, abs(velocity.dx) <= arrivalSpeedEpsilon else { return }

        position.x = targetX
        velocity.dx = 0
        walkTargetX = nil

        let callback = onArrivedAtTarget
        onArrivedAtTarget = nil
        callback?()
    }
}
