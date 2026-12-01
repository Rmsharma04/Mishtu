import SpriteKit

/// Jump and pounce physics using SpriteKit dynamics.
final class CatPhysicsController {
    private weak var body: SKNode?
    private var isActive = false

    func attach(to body: SKNode) {
        self.body = body
    }

    func performJump(height: CGFloat, horizontal: CGFloat, facingRight: Bool, onLand: @escaping () -> Void) {
        guard let body else { return }
        isActive = true

        let direction: CGFloat = facingRight ? 1 : -1
        let jumpUp = SKAction.moveBy(x: horizontal * direction * 0.4, y: height, duration: 0.22)
        jumpUp.timingMode = .easeOut
        let fall = SKAction.moveBy(x: horizontal * direction * 0.6, y: -height, duration: 0.28)
        fall.timingMode = .easeIn

        body.run(SKAction.sequence([jumpUp, fall, SKAction.run { [weak self] in
            self?.isActive = false
            onLand()
        }]))
    }

    func performHugeJump(on body: SKNode, facingRight: Bool, onLand: @escaping () -> Void) {
        performJump(height: 90, horizontal: 120, facingRight: facingRight, onLand: onLand)
    }
}
