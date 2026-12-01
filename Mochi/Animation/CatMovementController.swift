import SpriteKit

/// Horizontal movement with easing and screen-edge turn-around.
final class CatMovementController {
    var positionX: CGFloat = 0
    var facingRight = true

    private var movementTask: Task<Void, Never>?
    private let baselineY: CGFloat = 48

    func baselinePosition(in sceneSize: CGSize) -> CGPoint {
        CGPoint(x: positionX, y: baselineY)
    }

    func clampPosition(catWidth: CGFloat, in screenFrame: CGRect) {
        let minX = screenFrame.minX + catWidth / 2
        let maxX = screenFrame.maxX - catWidth / 2
        positionX = positionX.clamped(to: minX...maxX)
    }

    func walkthrough() {
        movementTask?.cancel()
        movementTask = nil
    }

    /// Walk toward a target X with ease-in-out; never teleports.
    func walk(
        to targetX: CGFloat,
        speed: CGFloat,
        catWidth: CGFloat,
        screenFrame: CGRect,
        onStep: @escaping (CGFloat, Bool) -> Void,
        onComplete: @escaping () -> Void
    ) {
        movementTask?.cancel()

        var goal = targetX.clamped(to: (screenFrame.minX + catWidth / 2)...(screenFrame.maxX - catWidth / 2))

        // Edge turn-around: if we're at an edge, walk the other way.
        let minX = screenFrame.minX + catWidth / 2
        let maxX = screenFrame.maxX - catWidth / 2
        if positionX <= minX + 2 {
            goal = minX + CGFloat.random(in: 80...220)
            facingRight = true
        } else if positionX >= maxX - 2 {
            goal = maxX - CGFloat.random(in: 80...220)
            facingRight = false
        } else {
            facingRight = goal > positionX
        }

        let startX = positionX
        let distance = abs(goal - startX)
        guard distance > 1 else {
            onComplete()
            return
        }

        let duration = TimeInterval(distance / max(speed, 20))

        movementTask = Task { @MainActor in
            let start = Date()
            while !Task.isCancelled {
                let elapsed = Date().timeIntervalSince(start)
                let t = min(elapsed / duration, 1)
                let eased = Easing.easeInOut(t)
                let x = Easing.lerp(startX, goal, t: CGFloat(eased))
                positionX = x
                onStep(x, facingRight)
                if t >= 1 { break }
                try? await Task.sleep(nanoseconds: 16_000_000)
            }
            onComplete()
        }
    }

    func randomWalkTarget(in screenFrame: CGRect, catWidth: CGFloat) -> CGFloat {
        let minX = screenFrame.minX + catWidth / 2
        let maxX = screenFrame.maxX - catWidth / 2
        return CGFloat.random(in: minX...maxX)
    }
}
