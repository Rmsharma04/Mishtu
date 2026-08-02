import SpriteKit

/// Development-only physics visualization. Flip `MochiPhysicsDebug.enabled` to off.
enum MochiPhysicsDebug {
    /// Set to `true` to show ground, bounds, and HUD text.
    static var enabled = false
}

/// Draws ground, walk edges, velocity, state, and walk target for the physics v1.
final class MochiPhysicsDebugOverlay: SKNode {
    private let groundLine = SKShapeNode()
    private let leftLine = SKShapeNode()
    private let rightLine = SKShapeNode()
    private let hud = SKLabelNode(fontNamed: "Menlo")

    private let lineHeight: CGFloat = 120

    /// Rebuilding paths and label text is expensive — `SKLabelNode` regenerates
    /// its texture on every assignment. Redrawing only on change keeps the tick
    /// off the main thread's critical path.
    private var lastBounds: MochiMovementConstraints?
    private var lastHUDText: String?
    private var lastSceneSize: CGSize?

    override init() {
        super.init()
        zPosition = 10_000
        isHidden = !MochiPhysicsDebug.enabled

        configureLine(groundLine, color: .systemGreen)
        configureLine(leftLine, color: .systemOrange)
        configureLine(rightLine, color: .systemOrange)

        hud.fontSize = 11
        hud.fontColor = .white
        hud.horizontalAlignmentMode = .left
        hud.verticalAlignmentMode = .top
        hud.numberOfLines = 0
        hud.preferredMaxLayoutWidth = 280
        addChild(hud)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func refresh(
        world: MochiWorld,
        physics: MochiPhysicsController,
        behaviorState: MochiBehaviorState,
        sceneSize: CGSize
    ) {
        isHidden = !MochiPhysicsDebug.enabled
        guard MochiPhysicsDebug.enabled else { return }

        let bounds = world.walkableBounds

        if bounds != lastBounds {
            lastBounds = bounds
            groundLine.path = CGPath(
                rect: CGRect(x: bounds.minX, y: bounds.groundY - 0.5, width: bounds.width, height: 1),
                transform: nil
            )
            leftLine.path = verticalLine(atX: bounds.minX, groundY: bounds.groundY)
            rightLine.path = verticalLine(atX: bounds.maxX, groundY: bounds.groundY)
        }

        let targetText: String
        if let target = physics.walkTargetX {
            targetText = String(format: "%.0f", target)
        } else {
            targetText = "none"
        }

        let text = """
        state: \(behaviorState.logName)
        vel: \(String(format: "%.0f", physics.velocity.dx)) pt/s
        pos: (\(String(format: "%.0f", physics.position.x)), \(String(format: "%.0f", physics.position.y)))
        targetX: \(targetText)
        """
        if text != lastHUDText {
            lastHUDText = text
            hud.text = text
        }

        if sceneSize != lastSceneSize {
            lastSceneSize = sceneSize
            hud.position = CGPoint(x: 12, y: sceneSize.height - 12)
        }
    }

    /// Drops cached geometry and detaches. Called during session shutdown.
    func teardown() {
        lastBounds = nil
        lastHUDText = nil
        lastSceneSize = nil
        removeAllActions()
        removeAllChildren()
        removeFromParent()
    }

    private func configureLine(_ node: SKShapeNode, color: SKColor) {
        node.strokeColor = color
        node.fillColor = color.withAlphaComponent(0.35)
        node.lineWidth = 1
        node.glowWidth = 0
        addChild(node)
    }

    private func verticalLine(atX x: CGFloat, groundY: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: x, y: groundY))
        path.addLine(to: CGPoint(x: x, y: groundY + lineHeight))
        return path
    }
}
