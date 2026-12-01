import SpriteKit

/// Procedural blink, breathing, tail sway, and ear twitch overlays.
enum ProceduralAnimations {
    static func attach(to cat: ProceduralCatNode) {
        cat.runBreathing()
        scheduleBlink(on: cat)
        cat.runTailSway()
    }

    static func scheduleBlink(on cat: ProceduralCatNode) {
        let delay = SKAction.wait(forDuration: Double.random(in: 3...6))
        let blink = SKAction.run { cat.blink() }
        cat.run(SKAction.sequence([delay, blink, SKAction.run { scheduleBlink(on: cat) }]))
    }
}
