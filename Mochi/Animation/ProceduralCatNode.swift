import SpriteKit

/// Vector-style cat built from shape nodes — swappable for texture atlas later.
final class ProceduralCatNode: SKNode {
    private let bodyNode = SKShapeNode()
    private let headNode = SKShapeNode()
    private let earLeft = SKShapeNode()
    private let earRight = SKShapeNode()
    private let eyeLeft = SKShapeNode()
    private let eyeRight = SKShapeNode()
    private let noseNode = SKShapeNode()
    private let tailNode = SKShapeNode()
    private let legFront = SKShapeNode()
    private let legBack = SKShapeNode()
    private let shadowNode = SKShapeNode()

    private(set) var currentState: CatState = .idle
    private var scaleFactor: CGFloat = 1

    override init() {
        super.init()
        buildCat()
        zPosition = 10
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var hitBounds: CGRect {
        CGRect(x: -34 * scaleFactor, y: 0, width: 68 * scaleFactor, height: 58 * scaleFactor)
    }

    func setScaleFactor(_ scale: CGFloat) {
        scaleFactor = scale
        setScale(scale)
    }

    func apply(state: CatState, speed: Double) {
        currentState = state
        removeAction(forKey: "stateAnim")

        switch state {
        case .idle:
            resetPose()
        case .sit:
            sitPose()
        case .walkLeft, .walkRight:
            walkCycle(speed: speed, facingRight: state == .walkRight)
        case .sleep:
            sleepPose()
        case .stretch:
            stretchAnimation(speed: speed)
        case .groom:
            groomAnimation(speed: speed)
        case .lookAround, .curious:
            lookAroundAnimation(speed: speed)
        case .jump:
            break // driven by physics controller
        case .run:
            walkCycle(speed: speed * 1.6, facingRight: xScale >= 0)
        case .happy:
            happyAnimation()
        }
    }

    func blink() {
        let close = SKAction.scaleY(to: 0.1, duration: 0.06)
        let open = SKAction.scaleY(to: 1, duration: 0.06)
        eyeLeft.run(SKAction.sequence([close, open]))
        eyeRight.run(SKAction.sequence([close, open]))
    }

    func runBreathing() {
        let breathe = SKAction.breathe(duration: 2.4, amount: 0.025)
        bodyNode.run(breathe, withKey: "breath")
    }

    func runTailSway() {
        let left = SKAction.rotate(toAngle: 0.25, duration: 0.6, shortestUnitArc: true)
        let right = SKAction.rotate(toAngle: -0.15, duration: 0.6, shortestUnitArc: true)
        left.timingMode = .easeInEaseOut
        right.timingMode = .easeInEaseOut
        tailNode.run(SKAction.repeatForever(SKAction.sequence([left, right])), withKey: "tail")
    }

    func lookAt(angle: CGFloat) {
        headNode.zRotation = angle.clamped(to: -0.35...0.35)
    }

    func resetLook() {
        headNode.run(SKAction.rotate(toAngle: 0, duration: 0.2, shortestUnitArc: true))
    }

    func setFacingRight(_ right: Bool) {
        xScale = abs(xScale) * (right ? 1 : -1)
    }

    func landSquash() {
        run(SKAction.landSquash())
    }

    // MARK: - Build

    private func buildCat() {
        let cream = SKColor(red: 0.98, green: 0.92, blue: 0.84, alpha: 1)
        let orange = SKColor(red: 0.93, green: 0.55, blue: 0.28, alpha: 1)
        let brown = SKColor(red: 0.45, green: 0.28, blue: 0.18, alpha: 1)

        shadowNode.path = CGPath(ellipseIn: CGRect(x: -22, y: -2, width: 44, height: 10), transform: nil)
        shadowNode.fillColor = SKColor.black.withAlphaComponent(0.15)
        shadowNode.strokeColor = .clear
        shadowNode.zPosition = 0
        addChild(shadowNode)

        bodyNode.path = CGPath(roundedRect: CGRect(x: -24, y: 14, width: 48, height: 28), cornerWidth: 10, cornerHeight: 10, transform: nil)
        bodyNode.fillColor = cream
        bodyNode.strokeColor = brown
        bodyNode.lineWidth = 2
        addChild(bodyNode)

        headNode.path = CGPath(ellipseIn: CGRect(x: -18, y: 34, width: 36, height: 30), transform: nil)
        headNode.fillColor = cream
        headNode.strokeColor = brown
        headNode.lineWidth = 2
        addChild(headNode)

        for (ear, x) in [(earLeft, CGFloat(-14)), (earRight, CGFloat(6))] {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: x, y: 58))
            path.addLine(to: CGPoint(x: x + 8, y: 72))
            path.addLine(to: CGPoint(x: x + 16, y: 58))
            path.closeSubpath()
            ear.path = path
            ear.fillColor = orange
            ear.strokeColor = brown
            ear.lineWidth = 1.5
            addChild(ear)
        }

        for (eye, x) in [(eyeLeft, CGFloat(-8)), (eyeRight, CGFloat(8))] {
            eye.path = CGPath(ellipseIn: CGRect(x: x - 3, y: 52, width: 6, height: 8), transform: nil)
            eye.fillColor = brown
            eye.strokeColor = .clear
            addChild(eye)
        }

        noseNode.path = CGPath(ellipseIn: CGRect(x: -3, y: 46, width: 6, height: 5), transform: nil)
        noseNode.fillColor = SKColor(red: 0.95, green: 0.55, blue: 0.55, alpha: 1)
        noseNode.strokeColor = .clear
        addChild(noseNode)

        tailNode.path = createTailPath(curve: 0.4)
        tailNode.strokeColor = orange
        tailNode.lineWidth = 5
        tailNode.lineCap = .round
        tailNode.position = CGPoint(x: -28, y: 24)
        addChild(tailNode)

        for (leg, x) in [(legFront, CGFloat(10)), (legBack, CGFloat(-10))] {
            leg.path = CGPath(roundedRect: CGRect(x: x - 4, y: 0, width: 8, height: 18), cornerWidth: 3, cornerHeight: 3, transform: nil)
            leg.fillColor = cream
            leg.strokeColor = brown
            leg.lineWidth = 1.5
            addChild(leg)
        }
    }

    private func createTailPath(curve: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: .zero)
        path.addQuadCurve(to: CGPoint(x: -18, y: 22), control: CGPoint(x: -8, y: 10 + curve * 20))
        return path
    }

    // MARK: - Poses

    private func resetPose() {
        headNode.position = .zero
        bodyNode.yScale = 1
        legFront.zRotation = 0
        legBack.zRotation = 0
    }

    private func sitPose() {
        bodyNode.yScale = 0.92
        legFront.zRotation = 0.3
        legBack.zRotation = -0.3
    }

    private func sleepPose() {
        bodyNode.yScale = 0.75
        headNode.position = CGPoint(x: 6, y: -8)
        eyeLeft.yScale = 0.1
        eyeRight.yScale = 0.1
        let curl = SKAction.repeatForever(SKAction.sequence([
            SKAction.scaleY(to: 0.72, duration: 1.2),
            SKAction.scaleY(to: 0.78, duration: 1.2)
        ]))
        bodyNode.run(curl, withKey: "stateAnim")
    }

    private func walkCycle(speed: Double, facingRight: Bool) {
        setFacingRight(facingRight)
        let step = 0.18 / speed
        let front = SKAction.sequence([
            SKAction.rotate(toAngle: 0.35, duration: step),
            SKAction.rotate(toAngle: -0.25, duration: step)
        ])
        let back = SKAction.sequence([
            SKAction.rotate(toAngle: -0.35, duration: step),
            SKAction.rotate(toAngle: 0.25, duration: step)
        ])
        legFront.run(SKAction.repeatForever(front), withKey: "stateAnim")
        legBack.run(SKAction.repeatForever(back), withKey: "stateAnim")
    }

    private func stretchAnimation(speed: Double) {
        let d = 0.35 / speed
        let stretch = SKAction.sequence([
            SKAction.group([
                SKAction.moveBy(x: 0, y: 8, duration: d),
                SKAction.scaleY(to: 1.15, duration: d)
            ]),
            SKAction.wait(forDuration: d),
            SKAction.group([
                SKAction.moveBy(x: 0, y: -8, duration: d),
                SKAction.scaleY(to: 1, duration: d)
            ])
        ])
        run(stretch, withKey: "stateAnim")
    }

    private func groomAnimation(speed: Double) {
        let d = 0.25 / speed
        let paw = SKAction.sequence([
            SKAction.moveBy(x: 8, y: 18, duration: d),
            SKAction.moveBy(x: -4, y: -6, duration: d),
            SKAction.moveBy(x: -4, y: -12, duration: d)
        ])
        legFront.run(SKAction.repeat(paw, count: 3), withKey: "stateAnim")
    }

    private func lookAroundAnimation(speed: Double) {
        let d = 0.3 / speed
        let look = SKAction.sequence([
            SKAction.rotate(toAngle: 0.2, duration: d),
            SKAction.rotate(toAngle: -0.2, duration: d * 2),
            SKAction.rotate(toAngle: 0, duration: d)
        ])
        headNode.run(look, withKey: "stateAnim")
    }

    private func happyAnimation() {
        eyeLeft.yScale = 0.3
        eyeRight.yScale = 0.3
        let bounce = SKAction.sequence([
            SKAction.scale(to: 1.08, duration: 0.12),
            SKAction.scale(to: 1, duration: 0.12)
        ])
        run(bounce, withKey: "stateAnim")
    }
}
