import SpriteKit

extension SKAction {
    /// Scale pulse used for idle breathing.
    static func breathe(duration: TimeInterval, amount: CGFloat = 0.02) -> SKAction {
        let up = SKAction.scaleY(to: 1 + amount, duration: duration / 2)
        let down = SKAction.scaleY(to: 1, duration: duration / 2)
        up.timingMode = .easeInEaseOut
        down.timingMode = .easeInEaseOut
        return SKAction.repeatForever(SKAction.sequence([up, down]))
    }

    /// Quick squash on landing from a jump.
    static func landSquash() -> SKAction {
        let squash = SKAction.group([
            SKAction.scaleX(to: 1.08, duration: 0.06),
            SKAction.scaleY(to: 0.88, duration: 0.06)
        ])
        let restore = SKAction.group([
            SKAction.scaleX(to: 1, duration: 0.12),
            SKAction.scaleY(to: 1, duration: 0.12)
        ])
        restore.timingMode = .easeOut
        return SKAction.sequence([squash, restore])
    }
}
