import SpriteKit

/// Heart and Zzz particle effects for interactions and sleep.
enum ParticleEffects {
    static func emitHearts(from node: SKNode) {
        for i in 0..<4 {
            let heart = SKShapeNode(circleOfRadius: 4)
            heart.fillColor = SKColor(red: 0.95, green: 0.35, blue: 0.45, alpha: 1)
            heart.strokeColor = .clear
            heart.position = CGPoint(x: CGFloat.random(in: -10...10), y: 40)
            heart.zPosition = 20
            node.addChild(heart)

            let delay = SKAction.wait(forDuration: Double(i) * 0.08)
            let rise = SKAction.group([
                SKAction.moveBy(x: CGFloat.random(in: -12...12), y: 36, duration: 0.7),
                SKAction.fadeOut(withDuration: 0.7),
                SKAction.scale(to: 1.4, duration: 0.7)
            ])
            heart.run(SKAction.sequence([delay, rise, SKAction.removeFromParent()]))
        }
    }

    static func emitZzz(from node: SKNode) {
        let label = SKLabelNode(text: "Zzz")
        label.fontName = "AvenirNext-Medium"
        label.fontSize = 14
        label.fontColor = SKColor(white: 0.4, alpha: 0.8)
        label.position = CGPoint(x: 8, y: 52)
        label.zPosition = 20
        node.addChild(label)

        let anim = SKAction.group([
            SKAction.moveBy(x: 10, y: 18, duration: 1.4),
            SKAction.fadeOut(withDuration: 1.4)
        ])
        label.run(SKAction.sequence([anim, SKAction.removeFromParent()]))
    }
}
