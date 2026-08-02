import SpriteKit

/// Procedural cat built from SKShapeNodes / sprites. World position is owned by
/// `MochiPhysicsController`; this node only renders that position each frame.
final class CatNode: SKNode {
    private let content = SKNode()
    private let headGroup = SKNode()

    private var bodyNode: SKShapeNode!
    private var backPawLeft: SKShapeNode!
    private var backPawRight: SKShapeNode!
    private var frontPawLeft: SKShapeNode!
    private var frontPawRight: SKShapeNode!
    private var toeBeanLeft: SKShapeNode!
    private var toeBeanRight: SKShapeNode!

    private var eyes: [SKNode] = []
    private var pupils: [SKShapeNode] = []
    private var whiskers: [SKShapeNode] = []
    private var tail: SKShapeNode?
    private var leftEar: SKNode?
    private var rightEar: SKNode?
    private var leftEarInner: SKNode?
    private var rightEarInner: SKNode?

    private let lookRadius: CGFloat = 250
    private let maxHeadTurn = CGFloat(25 * Double.pi / 180)
    private let maxPupilShift: CGFloat = 4.5
    private let earFollowRatio: CGFloat = 0.38

    private var targetHeadAngle: CGFloat = 0
    private var targetPupilOffset = CGPoint(x: 0, y: -1)
    private var isCursorNear = false

    private let trackHeadResponse: TimeInterval = 0.18
    private let trackEyeResponse: TimeInterval = 0.10
    private let returnResponse: TimeInterval = 0.65
    private let lookTick: TimeInterval = 0.05

    private weak var world: MochiWorld?
    private weak var physics: MochiPhysicsController?
    private var isSleeping = false
    private var isPetting = false
    private var speechBubble: SpeechBubbleNode?
    private var behaviorState: MochiBehaviorState = .idle

    /// Exposed for debug HUD when the behavior engine is unavailable.
    var currentBehaviorState: MochiBehaviorState { behaviorState }

    private let walkEyeReachRatio: CGFloat = 0.42

    private var mouthNode: SKShapeNode!
    private var purrLines: [SKShapeNode] = []

    private(set) var facingDirection: MochiFacingDirection = .right
    private var isTurning = false

    private let idleSpritePlayer = MochiSpriteSheetPlayer(
        config: MochiSpriteSheetConfig(resourceName: "mochi_idle", framesPerSecond: 8)
    )
    private var isIdleSpriteActive = false

    /// Drawn height of the sprite cat, in points, from feet to ear tips.
    private let idleSpriteCharacterHeight: CGFloat = 72

    /// Bounds of the neutral standing pose in the space the body parts are authored
    /// in, where y = 0 is roughly the body centre. Measured once from the built
    /// geometry so nothing has to guess how far the feet sit below that origin.
    private var authoredBounds: CGRect = .zero

    /// Shift applied to `content` so that `CatNode`'s own origin is the ground
    /// contact point: the lowest drawn pixel of the neutral pose lands on y = 0.
    private var groundContactOffset: CGPoint {
        CGPoint(x: 0, y: -authoredBounds.minY)
    }

    // MARK: - Canonical pose (right-facing reference; X is directed per facing)

    private struct BodyLayout {
        var head: CGPoint
        var body: CGPoint
        var backPawLeft: CGPoint
        var backPawRight: CGPoint
        var frontPawLeft: CGPoint
        var frontPawRight: CGPoint
        var toeBeanLeft: CGPoint
        var toeBeanRight: CGPoint
        var tailPosition: CGPoint
        var tailAngle: CGFloat
        var headRotation: CGFloat
    }

    private enum Pose {
        static let headY: CGFloat = 26
        static let body = CGPoint(x: 0, y: -16)
        static let backPawL = CGPoint(x: -22, y: -36)
        static let backPawR = CGPoint(x: 22, y: -36)
        static let frontPawL = CGPoint(x: -16, y: -42)
        static let frontPawR = CGPoint(x: 16, y: -42)
        static let toeBeanL = CGPoint(x: -16, y: -44)
        static let toeBeanR = CGPoint(x: 16, y: -44)
        static let tailY: CGFloat = -6
        static let tailBackX: CGFloat = 34
        static let frontPawZ: CGFloat = 8
    }

    override init() {
        super.init()
        addChild(content)
        content.addChild(headGroup)
        buildCat()
        calibrateGroundContact()
        applyBodyLayout(neutralBodyLayout(), animated: false, key: "behaviorPose")
        applyHeadFacingLayout()
        startBreathing()
        scheduleBlink()
        startTailSway()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Wires environment and physics. Does not set `position` — the scene copies
    /// `physics.position` every frame via `syncRenderPosition(from:)`.
    func attach(world: MochiWorld, physics: MochiPhysicsController) {
        self.world = world
        self.physics = physics
        facingDirection = .right
        applyBodyLayout(neutralBodyLayout(), animated: false, key: "behaviorPose")
        applyHeadFacingLayout()
    }

    /// Renders the physics body's feet position. Sole writer of `position`.
    func syncRenderPosition(from physics: MochiPhysicsController) {
        position = physics.position
    }

    /// Measures the built neutral pose and offsets `content` so the feet, rather
    /// than the body centre, define y = 0 for the whole node.
    ///
    /// Must run after `buildCat()`, which assigns part positions directly, and
    /// before any animation runs, so the measurement sees the resting pose.
    private func calibrateGroundContact() {
        authoredBounds = content.calculateAccumulatedFrame()
        content.position = groundContactOffset
    }

    /// Cat-space box covering the drawn character, standing on y = 0.
    private var characterBounds: CGRect {
        CGRect(
            x: authoredBounds.minX,
            y: 0,
            width: authoredBounds.width,
            height: authoredBounds.height
        )
    }

    /// Horizontal clearance derived from the current rendered body (procedural
    /// and/or sprite). Adapts automatically when artwork size or scale changes.
    func characterClearance(
        margin: CGFloat = MochiCharacterClearance.defaultMargin
    ) -> MochiCharacterClearance {
        let proceduralLeft = max(0, -characterBounds.minX)
        let proceduralRight = max(0, characterBounds.maxX)

        var left = proceduralLeft
        var right = proceduralRight

        if let sprite = idleSpritePlayer.spriteNode {
            // `size` is unscaled; visual width uses the absolute xScale.
            let spriteHalf = abs(sprite.xScale) * sprite.size.width / 2
            left = max(left, spriteHalf)
            right = max(right, spriteHalf)
        } else if idleSpritePlayer.load(), let size = idleSpritePlayer.loadedCharacterPointSize {
            // Sprite not attached yet — estimate from the sheet at the idle draw height.
            let scale = idleSpriteCharacterHeight / max(size.height, 1)
            let spriteHalf = size.width * scale / 2
            left = max(left, spriteHalf)
            right = max(right, spriteHalf)
        }

        return MochiCharacterClearance.fromBodyExtents(
            left: left,
            right: right,
            margin: margin
        )
    }

    /// Pushes the latest measured body size into the World so walk walls stay correct.
    func refreshWorldCharacterClearance() {
        world?.updateCharacterClearance(characterClearance())
    }

    var isPettingActive: Bool { isPetting }

    // MARK: - Directed geometry

    private func dirX(_ x: CGFloat) -> CGFloat {
        facingDirection == .right ? x : -x
    }

    private func directed(x: CGFloat, y: CGFloat) -> CGPoint {
        CGPoint(x: dirX(x), y: y)
    }

    private func directedAngle(_ angle: CGFloat) -> CGFloat {
        facingDirection == .right ? angle : -angle
    }

    private func neutralBodyLayout() -> BodyLayout {
        BodyLayout(
            head: CGPoint(x: 0, y: Pose.headY),
            body: Pose.body,
            backPawLeft: Pose.backPawL,
            backPawRight: Pose.backPawR,
            frontPawLeft: Pose.frontPawL,
            frontPawRight: Pose.frontPawR,
            toeBeanLeft: Pose.toeBeanL,
            toeBeanRight: Pose.toeBeanR,
            tailPosition: directed(x: -Pose.tailBackX, y: Pose.tailY),
            tailAngle: 0,
            headRotation: 0
        )
    }

    private func bodyLayout(for facing: MochiFacingDirection) -> BodyLayout {
        let sign: CGFloat = facing == .right ? 1 : -1
        func dx(_ x: CGFloat) -> CGFloat { x * sign }
        return BodyLayout(
            head: CGPoint(x: 0, y: Pose.headY),
            body: Pose.body,
            backPawLeft: CGPoint(x: dx(-22), y: -36),
            backPawRight: CGPoint(x: dx(22), y: -36),
            frontPawLeft: CGPoint(x: dx(-16), y: -42),
            frontPawRight: CGPoint(x: dx(16), y: -42),
            toeBeanLeft: CGPoint(x: dx(-16), y: -44),
            toeBeanRight: CGPoint(x: dx(16), y: -44),
            tailPosition: CGPoint(x: dx(-Pose.tailBackX), y: Pose.tailY),
            tailAngle: 0,
            headRotation: 0
        )
    }

    private func applyBodyLayout(_ layout: BodyLayout, animated: Bool, key: String) {
        let d = animated ? 0.35 : 0.0

        headGroup.run(SKAction.group([
            SKAction.move(to: layout.head, duration: d),
            SKAction.rotate(toAngle: layout.headRotation, duration: d, shortestUnitArc: true),
            SKAction.scale(to: 1.0, duration: d)
        ]), withKey: key)

        bodyNode.run(SKAction.group([
            SKAction.move(to: layout.body, duration: d),
            SKAction.scale(to: 1.0, duration: d)
        ]), withKey: key)

        backPawLeft.run(SKAction.group([
            SKAction.move(to: layout.backPawLeft, duration: d),
            SKAction.scale(to: 1.0, duration: d)
        ]), withKey: key)
        backPawRight.run(SKAction.group([
            SKAction.move(to: layout.backPawRight, duration: d),
            SKAction.scale(to: 1.0, duration: d)
        ]), withKey: key)

        frontPawLeft.zPosition = Pose.frontPawZ
        frontPawLeft.run(SKAction.group([
            SKAction.move(to: layout.frontPawLeft, duration: d),
            SKAction.scale(to: 1.0, duration: d)
        ]), withKey: key)
        frontPawRight.run(SKAction.group([
            SKAction.move(to: layout.frontPawRight, duration: d),
            SKAction.scale(to: 1.0, duration: d)
        ]), withKey: key)

        toeBeanLeft.run(SKAction.move(to: layout.toeBeanLeft, duration: d), withKey: key)
        toeBeanRight.run(SKAction.move(to: layout.toeBeanRight, duration: d), withKey: key)

        tail?.run(SKAction.group([
            SKAction.move(to: layout.tailPosition, duration: d),
            SKAction.rotate(toAngle: layout.tailAngle, duration: d, shortestUnitArc: true)
        ]), withKey: key)
    }

    private func applyHeadFacingLayout() {
        leftEar?.position = directed(x: -24, y: 28)
        rightEar?.position = directed(x: 24, y: 28)
        leftEarInner?.position = directed(x: -26, y: 32)
        rightEarInner?.position = directed(x: 26, y: 32)

        for (index, eye) in eyes.enumerated() {
            let side: CGFloat = index == 0 ? -14 : 14
            eye.position = directed(x: side, y: 8)
        }

        updateWhiskers()
        updateTailPath()
        updatePawDepth()
    }

    private func updateWhiskers() {
        let specs: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (-12, 0, -48, 8), (-12, -4, -50, -2), (-12, -8, -48, -12),
            (12, 0, 48, 8), (12, -4, 50, -2), (12, -8, 48, -12)
        ]
        for (index, spec) in specs.enumerated() {
            guard index < whiskers.count else { break }
            let (x1, y1, x2, y2) = spec
            let start = directed(x: x1, y: y1)
            let end = directed(x: x2, y: y2)
            whiskers[index].path = linePath(from: start, to: end)
        }
    }

    private func updateTailPath() {
        tail?.path = tailPath(facing: facingDirection)
    }

    private func updatePawDepth() {
        let nearZ = Pose.frontPawZ
        let farZ = Pose.frontPawZ - 4
        switch facingDirection {
        case .right:
            frontPawRight.zPosition = nearZ
            frontPawLeft.zPosition = farZ
            backPawRight.zPosition = farZ - 1
            backPawLeft.zPosition = -1
        case .left:
            frontPawLeft.zPosition = nearZ
            frontPawRight.zPosition = farZ
            backPawLeft.zPosition = farZ - 1
            backPawRight.zPosition = -1
        }
    }

    func showSpeechBubble(text: String, completion: @escaping () -> Void) {
        speechBubble?.removeAllActions()
        speechBubble?.removeFromParent()

        let bubble = SpeechBubbleNode()
        bubble.position = CGPoint(x: 0, y: characterBounds.maxY + 18)
        bubble.zPosition = 180
        addChild(bubble)
        speechBubble = bubble

        bubble.present(text: text) { [weak self] in
            self?.speechBubble?.removeFromParent()
            self?.speechBubble = nil
            completion()
        }
    }

    func applyBehavior(_ state: MochiBehaviorState) {
        guard !isPetting else { return }
        behaviorState = state
        clearStateAnimations()

        switch state {
        case .idle:
            applyIdlePose()
        case .walk:
            applyWalkPose()
        case .sit:
            applySitPose()
        case .stretch:
            applyStretchPose()
        case .groom:
            applyGroomPose()
        case .sleep:
            applySleepPose()
        }
    }

    // MARK: - Behavior poses

    private func applyIdlePose() {
        if beginIdleSpriteAnimation() {
            return
        }
        applyProceduralIdlePose()
    }

    private func applyProceduralIdlePose() {
        setProceduralVisualsHidden(false)
        applyBodyLayout(neutralBodyLayout(), animated: true, key: "behaviorPose")
        applyHeadFacingLayout()
        openEyes()
        resumeTailSway()
    }

    @discardableResult
    private func beginIdleSpriteAnimation() -> Bool {
        stopIdleSpriteAnimation()

        guard idleSpritePlayer.load() else { return false }
        // The sprite is bottom-anchored, so placing it on the authored feet line
        // stands it on the same ground as the procedural pose.
        guard idleSpritePlayer.attach(
            to: content,
            position: CGPoint(x: 0, y: authoredBounds.minY),
            zPosition: 10,
            characterHeight: idleSpriteCharacterHeight
        ) != nil else {
            return false
        }

        setProceduralVisualsHidden(true)
        pauseTailSway()
        idleSpritePlayer.applyFacing(facingDirection)
        idleSpritePlayer.play()
        isIdleSpriteActive = true
        refreshWorldCharacterClearance()
        return true
    }

    private func stopIdleSpriteAnimation() {
        guard isIdleSpriteActive else { return }

        idleSpritePlayer.stop()
        idleSpritePlayer.setHidden(true)
        idleSpritePlayer.applyHeadRotation(0)
        setProceduralVisualsHidden(false)
        isIdleSpriteActive = false
    }

    private func setProceduralVisualsHidden(_ hidden: Bool) {
        for child in content.children where child !== idleSpritePlayer.spriteNode {
            child.isHidden = hidden
        }
    }

    private func updateIdleSpriteFacing() {
        guard isIdleSpriteActive else { return }
        idleSpritePlayer.applyFacing(facingDirection)
    }

    private func applyWalkPose() {
        applyBodyLayout(neutralBodyLayout(), animated: false, key: "behaviorPose")
        applyHeadFacingLayout()
        startWalkCycle()
        startWalkAnimations()
    }

    private func applySitPose() {
        pauseTailSway()
        let d: TimeInterval = 0.45

        bodyNode.run(SKAction.group([
            SKAction.move(to: CGPoint(x: 0, y: -24), duration: d),
            SKAction.scaleY(to: 0.82, duration: d)
        ]), withKey: "behaviorPose")

        headGroup.run(SKAction.group([
            SKAction.move(to: CGPoint(x: 0, y: 14), duration: d),
            SKAction.scaleY(to: 0.94, duration: d)
        ]), withKey: "behaviorPose")

        let pawNear = directed(x: 5, y: -38)
        let pawFar = directed(x: -5, y: -38)
        frontPawLeft.run(SKAction.group([
            SKAction.move(to: facingDirection == .right ? pawFar : pawNear, duration: d),
            SKAction.scale(to: 1.05, duration: d)
        ]), withKey: "behaviorPose")
        frontPawRight.run(SKAction.group([
            SKAction.move(to: facingDirection == .right ? pawNear : pawFar, duration: d),
            SKAction.scale(to: 1.05, duration: d)
        ]), withKey: "behaviorPose")

        backPawLeft.run(SKAction.move(to: directed(x: -18, y: -32), duration: d), withKey: "behaviorPose")
        backPawRight.run(SKAction.move(to: directed(x: 18, y: -32), duration: d), withKey: "behaviorPose")
        toeBeanLeft.run(SKAction.move(to: directed(x: -5, y: -40), duration: d), withKey: "behaviorPose")
        toeBeanRight.run(SKAction.move(to: directed(x: 5, y: -40), duration: d), withKey: "behaviorPose")

        tail?.run(SKAction.group([
            SKAction.move(to: directed(x: 20, y: -18), duration: d),
            SKAction.rotate(toAngle: directedAngle(1.1), duration: d, shortestUnitArc: true)
        ]), withKey: "behaviorPose")
    }

    private func applyStretchPose() {
        pauseTailSway()
        let d: TimeInterval = 0.5

        bodyNode.run(SKAction.group([
            SKAction.scaleX(to: 1.06, duration: d),
            SKAction.scaleY(to: 1.28, duration: d),
            SKAction.move(to: CGPoint(x: 0, y: -10), duration: d)
        ]), withKey: "behaviorPose")

        headGroup.run(SKAction.move(to: CGPoint(x: 0, y: 34), duration: d), withKey: "behaviorPose")

        frontPawLeft.run(SKAction.group([
            SKAction.move(to: directed(x: -20, y: -54), duration: d),
            SKAction.scaleY(to: 1.2, duration: d)
        ]), withKey: "behaviorPose")
        frontPawRight.run(SKAction.group([
            SKAction.move(to: directed(x: 20, y: -54), duration: d),
            SKAction.scaleY(to: 1.2, duration: d)
        ]), withKey: "behaviorPose")

        toeBeanLeft.run(SKAction.move(to: directed(x: -20, y: -58), duration: d), withKey: "behaviorPose")
        toeBeanRight.run(SKAction.move(to: directed(x: 20, y: -58), duration: d), withKey: "behaviorPose")

        tail?.run(SKAction.group([
            SKAction.rotate(toAngle: directedAngle(-0.55), duration: d, shortestUnitArc: true),
            SKAction.move(to: directed(x: 30, y: 4), duration: d)
        ]), withKey: "behaviorPose")
    }

    private func applyGroomPose() {
        pauseTailSway()
        applyBodyLayout(neutralBodyLayout(), animated: false, key: "behaviorPose")
        applyHeadFacingLayout()

        let groomPaw = facingDirection == .right ? frontPawLeft : frontPawRight
        groomPaw?.zPosition = 20
        let raise = SKAction.move(to: directed(x: -8, y: 10), duration: 0.4)
        raise.timingMode = .easeOut
        groomPaw?.run(raise, withKey: "behaviorPose")

        let headGroom = SKAction.repeatForever(SKAction.sequence([
            SKAction.group([
                SKAction.rotate(toAngle: directedAngle(0.32), duration: 0.28, shortestUnitArc: true),
                SKAction.move(to: directed(x: -4, y: 28), duration: 0.28)
            ]),
            SKAction.wait(forDuration: 0.08),
            SKAction.group([
                SKAction.rotate(toAngle: directedAngle(0.14), duration: 0.28, shortestUnitArc: true),
                SKAction.move(to: CGPoint(x: 0, y: 26), duration: 0.28)
            ]),
            SKAction.wait(forDuration: 0.12)
        ]))
        headGroom.timingMode = .easeInEaseOut
        headGroup.run(headGroom, withKey: "behaviorPose")

        let pawGroom = SKAction.repeatForever(SKAction.sequence([
            SKAction.move(to: directed(x: -2, y: 18), duration: 0.28),
            SKAction.move(to: directed(x: -10, y: 8), duration: 0.28)
        ]))
        pawGroom.timingMode = .easeInEaseOut
        groomPaw?.run(pawGroom, withKey: "groomPaw")
    }

    private func applySleepPose() {
        isSleeping = true
        pauseTailSway()
        closeEyes()
        startSleepBreathing()

        let d: TimeInterval = 0.55
        content.run(SKAction.scale(to: 0.92, duration: d), withKey: "behaviorPose")

        bodyNode.run(SKAction.group([
            SKAction.move(to: directed(x: 4, y: -22), duration: d),
            SKAction.scaleX(to: 1.12, duration: d),
            SKAction.scaleY(to: 0.78, duration: d)
        ]), withKey: "behaviorPose")

        headGroup.run(SKAction.group([
            SKAction.move(to: directed(x: 10, y: 2), duration: d),
            SKAction.rotate(toAngle: directedAngle(0.55), duration: d, shortestUnitArc: true),
            SKAction.scale(to: 0.88, duration: d)
        ]), withKey: "behaviorPose")

        frontPawLeft.run(SKAction.move(to: directed(x: 8, y: -28), duration: d), withKey: "behaviorPose")
        frontPawRight.run(SKAction.move(to: directed(x: 16, y: -26), duration: d), withKey: "behaviorPose")
        backPawLeft.run(SKAction.move(to: directed(x: -8, y: -28), duration: d), withKey: "behaviorPose")
        backPawRight.run(SKAction.move(to: directed(x: 4, y: -30), duration: d), withKey: "behaviorPose")

        toeBeanLeft.isHidden = true
        toeBeanRight.isHidden = true

        tail?.run(SKAction.group([
            SKAction.move(to: directed(x: 8, y: -20), duration: d),
            SKAction.rotate(toAngle: directedAngle(1.45), duration: d, shortestUnitArc: true)
        ]), withKey: "behaviorPose")
    }

    // MARK: - Walk

    private func startWalkCycle() {
        guard let world else { return }
        removeAction(forKey: "walk")
        let bounds = world.walkableBounds
        beginWalkLeg(direction: .right, destinationX: bounds.maxX)
    }

    private func beginWalkLeg(
        direction: MochiFacingDirection,
        destinationX: CGFloat
    ) {
        guard physics != nil, world != nil else { return }
        turnToFace(direction) { [weak self] in
            guard let self, let physics = self.physics else { return }
            guard self.behaviorState == .walk else { return }

            physics.onArrivedAtTarget = { [weak self] in
                self?.handleWalkArrival(at: destinationX)
            }
            physics.setWalkTarget(x: destinationX)
        }
    }

    private func handleWalkArrival(at destinationX: CGFloat) {
        guard behaviorState == .walk, let world else { return }
        let bounds = world.walkableBounds

        run(SKAction.sequence([
            SKAction.wait(forDuration: 1.0),
            SKAction.run { [weak self] in
                guard let self, self.behaviorState == .walk else { return }
                if destinationX >= bounds.maxX - 1 {
                    self.beginWalkLeg(direction: .left, destinationX: bounds.minX)
                } else {
                    self.beginWalkLeg(direction: .right, destinationX: bounds.maxX)
                }
            }
        ]), withKey: "walk")
    }

    private func startWalkAnimations() {
        let step: TimeInterval = 0.22
        let bob = SKAction.repeatForever(SKAction.sequence([
            SKAction.moveBy(x: 0, y: 2.5, duration: step),
            SKAction.moveBy(x: 0, y: -2.5, duration: step)
        ]))
        bob.timingMode = .easeInEaseOut
        bodyNode.run(bob, withKey: "behaviorPose")

        switch facingDirection {
        case .right:
            animateWalkPaw(frontPawRight, lift: 6, step: step, delay: 0)
            animateWalkPaw(backPawLeft, lift: 5, step: step, delay: step)
            animateWalkPaw(frontPawLeft, lift: 6, step: step, delay: step * 2)
            animateWalkPaw(backPawRight, lift: 5, step: step, delay: step * 3)
        case .left:
            animateWalkPaw(frontPawLeft, lift: 6, step: step, delay: 0)
            animateWalkPaw(backPawRight, lift: 5, step: step, delay: step)
            animateWalkPaw(frontPawRight, lift: 6, step: step, delay: step * 2)
            animateWalkPaw(backPawLeft, lift: 5, step: step, delay: step * 3)
        }
    }

    private func animateWalkPaw(_ paw: SKShapeNode, lift: CGFloat, step: TimeInterval, delay: TimeInterval) {
        let cycle = SKAction.repeatForever(SKAction.sequence([
            SKAction.wait(forDuration: delay),
            SKAction.moveBy(x: 0, y: lift, duration: step),
            SKAction.moveBy(x: 0, y: -lift, duration: step),
            SKAction.wait(forDuration: step * 3)
        ]))
        cycle.timingMode = .easeInEaseOut
        paw.run(cycle, withKey: "behaviorPose")
    }

    // MARK: - Turn (pose interpolation, no mirroring, no vertical drift)

    private func turnToFace(_ direction: MochiFacingDirection, completion: @escaping () -> Void) {
        if facingDirection == direction {
            completion()
            return
        }
        let duration = Double.random(in: 0.25...0.4)
        animateTurn(to: direction, duration: duration, completion: completion)
    }

    private func animateTurn(to target: MochiFacingDirection, duration: TimeInterval, completion: @escaping () -> Void) {
        guard facingDirection != target else {
            completion()
            return
        }

        isTurning = true
        pauseTailSway()

        let from = bodyLayout(for: facingDirection)
        let to = bodyLayout(for: target)

        let headDuration = duration * 0.55
        let bodyDuration = duration * 0.85
        let tailDelay = duration * 0.18
        let tailMoveDuration = duration - tailDelay

        headGroup.removeAction(forKey: "turn")
        bodyNode.removeAction(forKey: "turn")
        tail?.removeAction(forKey: "turn")
        for paw in [backPawLeft, backPawRight, frontPawLeft, frontPawRight, toeBeanLeft, toeBeanRight] {
            paw?.removeAction(forKey: "turn")
        }

        headGroup.run(SKAction.group([
            SKAction.move(to: to.head, duration: headDuration),
            SKAction.rotate(toAngle: to.headRotation, duration: headDuration, shortestUnitArc: true)
        ]), withKey: "turn")

        let bodyParts: [(SKShapeNode?, CGPoint)] = [
            (bodyNode, to.body),
            (backPawLeft, to.backPawLeft),
            (backPawRight, to.backPawRight),
            (frontPawLeft, to.frontPawLeft),
            (frontPawRight, to.frontPawRight),
            (toeBeanLeft, to.toeBeanLeft),
            (toeBeanRight, to.toeBeanRight)
        ]
        for (node, point) in bodyParts {
            node?.run(SKAction.move(to: point, duration: bodyDuration), withKey: "turn")
        }

        tail?.run(SKAction.sequence([
            SKAction.wait(forDuration: tailDelay),
            SKAction.group([
                SKAction.move(to: to.tailPosition, duration: tailMoveDuration),
                SKAction.rotate(toAngle: to.tailAngle, duration: tailMoveDuration, shortestUnitArc: true)
            ])
        ]), withKey: "turn")

        run(SKAction.sequence([
            SKAction.wait(forDuration: duration),
            SKAction.run { [weak self] in
                guard let self else { return }
                self.facingDirection = target
                self.applyBodyLayout(to, animated: false, key: "turn")
                self.applyHeadFacingLayout()
                self.updateIdleSpriteFacing()
                self.isTurning = false
                if self.behaviorState == .walk || (self.behaviorState == .idle && !self.isIdleSpriteActive) {
                    self.resumeTailSway()
                }
                completion()
            }
        ]), withKey: "turnGate")
    }

    // MARK: - Pose reset

    private func clearStateAnimations() {
        stopIdleSpriteAnimation()

        physics?.stop()
        removeAction(forKey: "walk")
        removeAction(forKey: "turnGate")
        headGroup.removeAction(forKey: "turn")
        bodyNode.removeAction(forKey: "turn")
        tail?.removeAction(forKey: "turn")
        isTurning = false

        let nodes: [SKNode?] = [
            content, headGroup, bodyNode, tail,
            backPawLeft, backPawRight, frontPawLeft, frontPawRight,
            toeBeanLeft, toeBeanRight
        ]
        for node in nodes {
            node?.removeAction(forKey: "behaviorPose")
            node?.removeAction(forKey: "turn")
        }
        frontPawLeft?.removeAction(forKey: "groomPaw")
        frontPawRight?.removeAction(forKey: "groomPaw")

        if isSleeping {
            content.removeAction(forKey: "sleepBreath")
            startBreathing()
        }
        isSleeping = false
        toeBeanLeft.isHidden = false
        toeBeanRight.isHidden = false
    }

    private func pauseTailSway() {
        tail?.removeAction(forKey: "tailSway")
    }

    private func resumeTailSway() {
        startTailSway()
    }

    private func closeEyes() {
        eyes.forEach { $0.yScale = 0.1 }
    }

    private func closeEyesHappily() {
        eyes.forEach { eye in
            eye.removeAllActions()
            eye.yScale = 0.18
        }
    }

    private func openEyes() {
        eyes.forEach { eye in
            eye.removeAllActions()
            eye.yScale = 1.0
        }
    }

    private func showSmile(_ smiling: Bool) {
        mouthNode.path = smiling ? smileMouthPath() : mouthPath()
        mouthNode.lineWidth = smiling ? 2.0 : 1.6
    }

    private func faceCursorImmediately(at scenePoint: CGPoint) {
        updateCursorLook(at: scenePoint, deltaTime: lookTick)
        headGroup.zRotation = targetHeadAngle
        let earTilt = targetHeadAngle * earFollowRatio
        leftEar?.zRotation = earTilt
        rightEar?.zRotation = earTilt
        for pupil in pupils {
            pupil.position = targetPupilOffset
        }
    }

    private func startPurrVisual() {
        content.removeAction(forKey: "purr")

        let shake = SKAction.repeatForever(SKAction.sequence([
            SKAction.moveBy(x: 0.35, y: 0.25, duration: 0.06),
            SKAction.moveBy(x: -0.7, y: -0.5, duration: 0.12),
            SKAction.moveBy(x: 0.35, y: 0.25, duration: 0.06)
        ]))
        let breathe = SKAction.repeatForever(SKAction.sequence([
            SKAction.scaleY(to: 1.014, duration: 0.08),
            SKAction.scaleY(to: 0.992, duration: 0.08)
        ]))
        content.run(SKAction.group([shake, breathe]), withKey: "purr")

        let brown = SKColor(red: 0.42, green: 0.26, blue: 0.18, alpha: 1)
        for index in 0..<3 {
            let line = SKShapeNode(path: purrWavePath())
            line.strokeColor = brown.withAlphaComponent(0.4)
            line.lineWidth = 1.3
            line.lineCap = .round
            line.position = directed(x: 36 + CGFloat(index) * 5, y: CGFloat(index - 1) * 3)
            line.alpha = 0
            line.zPosition = 15
            content.addChild(line)
            purrLines.append(line)

            let baseX = line.position.x
            let baseY = line.position.y
            let loop = SKAction.repeatForever(SKAction.sequence([
                SKAction.wait(forDuration: Double(index) * 0.1),
                SKAction.fadeAlpha(to: 0.75, duration: 0.12),
                SKAction.group([
                    SKAction.moveBy(x: dirX(5), y: 1, duration: 0.3),
                    SKAction.fadeOut(withDuration: 0.3)
                ]),
                SKAction.run {
                    line.position = CGPoint(x: baseX, y: baseY)
                    line.alpha = 0
                }
            ]))
            line.run(loop)
        }
    }

    private func finishPettingVisuals() {
        isPetting = false
        removeAction(forKey: "petting")
        content.removeAction(forKey: "purr")
        content.position = groundContactOffset
        content.yScale = 1

        purrLines.forEach { $0.removeFromParent() }
        purrLines.removeAll()

        showSmile(false)
        openEyes()
    }

    private func emitHeart() {
        guard let scene else { return }

        let heart = SKShapeNode(path: heartPath())
        heart.fillColor = SKColor(red: 0.96, green: 0.58, blue: 0.62, alpha: 1)
        heart.strokeColor = .clear
        heart.setScale(0.42)
        heart.zPosition = 200

        let headTop = content.convert(CGPoint(x: 0, y: 64), to: scene)
        heart.position = headTop
        scene.addChild(heart)

        heart.run(SKAction.group([
            SKAction.moveBy(x: 0, y: 38, duration: 1.35),
            SKAction.fadeOut(withDuration: 1.35),
            SKAction.sequence([
                SKAction.scale(to: 0.52, duration: 0.45),
                SKAction.scale(to: 0.3, duration: 0.9)
            ])
        ])) {
            heart.removeFromParent()
        }
    }

    // MARK: - Cursor look

    private enum CursorAttention {
        case none
        case walkGlance
        case full

        var tracksHead: Bool {
            switch self {
            case .full: return true
            case .walkGlance, .none: return false
            }
        }

        var tracksEyes: Bool {
            switch self {
            case .none: return false
            case .walkGlance, .full: return true
            }
        }

        var headMayDriveRotation: Bool { tracksHead }
    }

    private func cursorAttention() -> CursorAttention {
        if isPetting { return .full }
        switch behaviorState {
        case .idle, .sit: return .full
        case .walk: return .walkGlance
        case .sleep, .groom, .stretch: return .none
        }
    }

    private var headLookBlockedByPose: Bool {
        if isTurning { return true }
        switch behaviorState {
        case .groom, .stretch, .sleep: return true
        default: return isSleeping
        }
    }

    func updateCursorLook(at scenePoint: CGPoint) {
        updateCursorLook(at: scenePoint, deltaTime: lookTick)
    }

    func contains(scenePoint: CGPoint) -> Bool {
        guard let scene else { return false }
        let local = convert(scenePoint, from: scene)
        return characterBounds.contains(local)
    }

    func beginPetting(at scenePoint: CGPoint, completion: @escaping () -> Void) {
        guard !isPetting else { return }
        isPetting = true

        clearStateAnimations()
        applyBodyLayout(neutralBodyLayout(), animated: false, key: "behaviorPose")
        applyHeadFacingLayout()
        pauseTailSway()

        faceCursorImmediately(at: scenePoint)
        closeEyesHappily()
        showSmile(true)
        startPurrVisual()
        emitHeart()

        run(SKAction.sequence([
            SKAction.wait(forDuration: 2.0),
            SKAction.run { [weak self] in
                self?.finishPettingVisuals()
                completion()
            }
        ]), withKey: "petting")
    }

    func updateCursorLook(at scenePoint: CGPoint, deltaTime: TimeInterval) {
        guard let scene else { return }

        let attention = cursorAttention()

        if attention == .none {
            targetHeadAngle = 0
            targetPupilOffset = neutralPupilOffset
            applySmoothLook(deltaTime: deltaTime, attention: attention)
            return
        }

        let headScene = content.convert(headGroup.position, to: scene)
        let dx = scenePoint.x - headScene.x
        let dy = scenePoint.y - headScene.y
        let distance = hypot(dx, dy)

        isCursorNear = distance <= lookRadius

        if isCursorNear {
            let worldAngle = atan2(dy, dx)
            let facing: CGFloat = facingDirection == .right ? 0 : .pi
            var relative = worldAngle - facing
            while relative > .pi { relative -= 2 * .pi }
            while relative < -.pi { relative += 2 * .pi }

            let headLimit = maxHeadTurn
            let pupilLimit = attention == .walkGlance ? maxPupilShift * walkEyeReachRatio : maxPupilShift

            targetHeadAngle = attention.tracksHead
                ? relative.clamped(to: -headLimit...headLimit)
                : 0

            let intensity = min(distance / lookRadius, 1)
            let pupilReach = min(abs(relative) / max(maxHeadTurn, 0.001), 1.15)
            targetPupilOffset = CGPoint(
                x: cos(relative) * pupilLimit * intensity * pupilReach,
                y: sin(relative) * pupilLimit * intensity * pupilReach - 1
            )
        } else {
            targetHeadAngle = 0
            targetPupilOffset = neutralPupilOffset
        }

        applySmoothLook(deltaTime: deltaTime, attention: attention)
    }

    private var neutralPupilOffset: CGPoint { CGPoint(x: 0, y: -1) }

    private func applySmoothLook(deltaTime: TimeInterval, attention: CursorAttention) {
        let tracking = isCursorNear && attention != .none
        let headResponse = tracking && attention.tracksHead ? trackHeadResponse : returnResponse
        let eyeResponse = tracking && attention.tracksEyes ? trackEyeResponse : returnResponse

        if attention.headMayDriveRotation, !headLookBlockedByPose {
            headGroup.zRotation = smooth(headGroup.zRotation, targetHeadAngle, deltaTime: deltaTime, response: headResponse)

            let earTilt = headGroup.zRotation * earFollowRatio
            leftEar?.zRotation = smooth(leftEar?.zRotation ?? 0, earTilt, deltaTime: deltaTime, response: headResponse * 1.1)
            rightEar?.zRotation = smooth(rightEar?.zRotation ?? 0, earTilt, deltaTime: deltaTime, response: headResponse * 1.1)

            if isIdleSpriteActive {
                idleSpritePlayer.applyHeadRotation(headGroup.zRotation)
            }
        } else if !headLookBlockedByPose {
            headGroup.zRotation = smooth(headGroup.zRotation, 0, deltaTime: deltaTime, response: returnResponse)
            leftEar?.zRotation = smooth(leftEar?.zRotation ?? 0, 0, deltaTime: deltaTime, response: returnResponse * 1.1)
            rightEar?.zRotation = smooth(rightEar?.zRotation ?? 0, 0, deltaTime: deltaTime, response: returnResponse * 1.1)
            if isIdleSpriteActive {
                idleSpritePlayer.applyHeadRotation(headGroup.zRotation)
            }
        }

        if attention.tracksEyes, !isSleeping {
            for pupil in pupils {
                let current = pupil.position
                pupil.position = CGPoint(
                    x: smooth(current.x, targetPupilOffset.x, deltaTime: deltaTime, response: eyeResponse),
                    y: smooth(current.y, targetPupilOffset.y, deltaTime: deltaTime, response: eyeResponse)
                )
            }
        } else if !isSleeping {
            for pupil in pupils {
                let current = pupil.position
                pupil.position = CGPoint(
                    x: smooth(current.x, neutralPupilOffset.x, deltaTime: deltaTime, response: returnResponse),
                    y: smooth(current.y, neutralPupilOffset.y, deltaTime: deltaTime, response: returnResponse)
                )
            }
        }
    }

    private func smooth(_ current: CGFloat, _ target: CGFloat, deltaTime: TimeInterval, response: TimeInterval) -> CGFloat {
        guard response > 0 else { return target }
        let factor = 1 - exp(-deltaTime / response)
        return current + (target - current) * CGFloat(factor)
    }

    @available(*, deprecated, message: "Use MochiBehaviorEngine with applyBehavior(.walk)")
    func startWalking(leftX: CGFloat, rightX: CGFloat, y: CGFloat) {
        _ = leftX
        _ = rightX
        _ = y
        applyWalkPose()
    }

    // MARK: - Build

    private func buildCat() {
        let cream = SKColor(red: 0.99, green: 0.94, blue: 0.88, alpha: 1)
        let creamLight = SKColor(red: 1.00, green: 0.97, blue: 0.93, alpha: 1)
        let orange = SKColor(red: 0.94, green: 0.58, blue: 0.32, alpha: 1)
        let brown = SKColor(red: 0.42, green: 0.26, blue: 0.18, alpha: 1)
        let pink = SKColor(red: 0.96, green: 0.58, blue: 0.62, alpha: 1)
        let pinkSoft = SKColor(red: 1.00, green: 0.72, blue: 0.76, alpha: 0.55)
        let pupilColor = SKColor(red: 0.14, green: 0.11, blue: 0.10, alpha: 1)

        headGroup.position = CGPoint(x: 0, y: Pose.headY)

        let tailNode = SKShapeNode(path: tailPath(facing: .right))
        tailNode.strokeColor = orange
        tailNode.lineWidth = 9
        tailNode.lineCap = .round
        tailNode.fillColor = .clear
        tailNode.position = directed(x: -Pose.tailBackX, y: Pose.tailY)
        tailNode.zPosition = -2
        content.addChild(tailNode)
        tail = tailNode

        backPawLeft = addPaw(at: Pose.backPawL, fill: cream, stroke: brown, z: -1, parent: content)
        backPawRight = addPaw(at: Pose.backPawR, fill: cream, stroke: brown, z: -1, parent: content)

        bodyNode = SKShapeNode(ellipseOf: CGSize(width: 58, height: 50))
        bodyNode.fillColor = cream
        bodyNode.strokeColor = brown
        bodyNode.lineWidth = 2.2
        bodyNode.position = Pose.body
        bodyNode.zPosition = 0
        content.addChild(bodyNode)

        let belly = SKShapeNode(ellipseOf: CGSize(width: 34, height: 28))
        belly.fillColor = creamLight
        belly.strokeColor = .clear
        belly.position = CGPoint(x: 0, y: -20)
        belly.zPosition = 1
        content.addChild(belly)

        let patch = SKShapeNode(ellipseOf: CGSize(width: 28, height: 18))
        patch.fillColor = orange.withAlphaComponent(0.45)
        patch.strokeColor = .clear
        patch.position = CGPoint(x: 0, y: -4)
        patch.zPosition = 1
        content.addChild(patch)

        frontPawLeft = addPaw(at: Pose.frontPawL, fill: cream, stroke: brown, z: Pose.frontPawZ, parent: content)
        frontPawRight = addPaw(at: Pose.frontPawR, fill: cream, stroke: brown, z: Pose.frontPawZ, parent: content)

        toeBeanLeft = SKShapeNode(circleOfRadius: 3)
        toeBeanLeft.fillColor = pink.withAlphaComponent(0.85)
        toeBeanLeft.strokeColor = .clear
        toeBeanLeft.position = Pose.toeBeanL
        toeBeanLeft.zPosition = 9
        content.addChild(toeBeanLeft)

        toeBeanRight = SKShapeNode(circleOfRadius: 3)
        toeBeanRight.fillColor = pink.withAlphaComponent(0.85)
        toeBeanRight.strokeColor = .clear
        toeBeanRight.position = Pose.toeBeanR
        toeBeanRight.zPosition = 9
        content.addChild(toeBeanRight)

        let head = SKShapeNode(circleOfRadius: 36)
        head.fillColor = cream
        head.strokeColor = brown
        head.lineWidth = 2.2
        head.zPosition = 2
        headGroup.addChild(head)

        let leftEarOuter = SKShapeNode(path: earPath(width: 24, height: 28))
        leftEarOuter.fillColor = orange
        leftEarOuter.strokeColor = brown
        leftEarOuter.lineWidth = 2
        leftEarOuter.position = directed(x: -24, y: 28)
        leftEarOuter.zPosition = 3
        headGroup.addChild(leftEarOuter)
        leftEar = leftEarOuter

        let rightEarOuter = SKShapeNode(path: earPath(width: 24, height: 28, flip: true))
        rightEarOuter.fillColor = orange
        rightEarOuter.strokeColor = brown
        rightEarOuter.lineWidth = 2
        rightEarOuter.position = directed(x: 24, y: 28)
        rightEarOuter.zPosition = 3
        headGroup.addChild(rightEarOuter)
        rightEar = rightEarOuter

        let leftEarInner = SKShapeNode(path: earPath(width: 12, height: 14, flip: false))
        leftEarInner.fillColor = pink
        leftEarInner.strokeColor = .clear
        leftEarInner.position = directed(x: -26, y: 32)
        leftEarInner.zPosition = 4
        headGroup.addChild(leftEarInner)
        self.leftEarInner = leftEarInner

        let rightEarInner = SKShapeNode(path: earPath(width: 12, height: 14, flip: true))
        rightEarInner.fillColor = pink
        rightEarInner.strokeColor = .clear
        rightEarInner.position = directed(x: 26, y: 32)
        rightEarInner.zPosition = 4
        headGroup.addChild(rightEarInner)
        self.rightEarInner = rightEarInner

        for xOffset in [-20, 20] {
            let blush = SKShapeNode(circleOfRadius: 7)
            blush.fillColor = pinkSoft
            blush.strokeColor = .clear
            blush.position = directed(x: CGFloat(xOffset), y: -8)
            blush.zPosition = 4
            headGroup.addChild(blush)
        }

        for xOffset in [-14, 14] {
            let (eye, pupil) = makeEye(at: directed(x: CGFloat(xOffset), y: 8), pupilColor: pupilColor)
            eye.zPosition = 5
            headGroup.addChild(eye)
            eyes.append(eye)
            pupils.append(pupil)
        }

        let nose = SKShapeNode(path: nosePath())
        nose.fillColor = pink
        nose.strokeColor = brown.withAlphaComponent(0.35)
        nose.lineWidth = 0.8
        nose.position = CGPoint(x: 0, y: -4)
        nose.zPosition = 6
        headGroup.addChild(nose)

        let mouth = SKShapeNode(path: mouthPath())
        mouth.strokeColor = brown.withAlphaComponent(0.7)
        mouth.lineWidth = 1.6
        mouth.lineCap = .round
        mouth.fillColor = .clear
        mouth.position = CGPoint(x: 0, y: -8)
        mouth.zPosition = 6
        headGroup.addChild(mouth)
        mouthNode = mouth

        let whiskerSpecs: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (-12, 0, -48, 8), (-12, -4, -50, -2), (-12, -8, -48, -12),
            (12, 0, 48, 8), (12, -4, 50, -2), (12, -8, 48, -12)
        ]
        for (x1, y1, x2, y2) in whiskerSpecs {
            let whisker = SKShapeNode(path: linePath(
                from: directed(x: x1, y: y1),
                to: directed(x: x2, y: y2)
            ))
            whisker.strokeColor = brown.withAlphaComponent(0.75)
            whisker.lineWidth = 1.3
            whisker.lineCap = .round
            whisker.zPosition = 7
            headGroup.addChild(whisker)
            whiskers.append(whisker)
        }

        updatePawDepth()
    }

    @discardableResult
    private func addPaw(at position: CGPoint, fill: SKColor, stroke: SKColor, z: CGFloat, parent: SKNode) -> SKShapeNode {
        let paw = SKShapeNode(ellipseOf: CGSize(width: 16, height: 12))
        paw.fillColor = fill
        paw.strokeColor = stroke
        paw.lineWidth = 1.8
        paw.position = position
        paw.zPosition = z
        parent.addChild(paw)
        return paw
    }

    private func makeEye(at position: CGPoint, pupilColor: SKColor) -> (SKNode, SKShapeNode) {
        let eyeGroup = SKNode()
        eyeGroup.position = position

        let white = SKShapeNode(ellipseOf: CGSize(width: 18, height: 20))
        white.fillColor = .white
        white.strokeColor = SKColor(red: 0.35, green: 0.22, blue: 0.16, alpha: 0.9)
        white.lineWidth = 1.4
        eyeGroup.addChild(white)

        let pupilNode = SKShapeNode(circleOfRadius: 4.5)
        pupilNode.fillColor = pupilColor
        pupilNode.strokeColor = .clear
        pupilNode.position = CGPoint(x: 0, y: -1)
        eyeGroup.addChild(pupilNode)

        let sparkle = SKShapeNode(circleOfRadius: 1.8)
        sparkle.fillColor = .white
        sparkle.strokeColor = .clear
        sparkle.position = CGPoint(x: 2.5, y: 3)
        pupilNode.addChild(sparkle)

        return (eyeGroup, pupilNode)
    }

    // MARK: - Ambient animation

    private func startBreathing() {
        content.removeAction(forKey: "breath")
        let inhale = SKAction.scaleY(to: 1.02, duration: 1.2)
        inhale.timingMode = .easeInEaseOut
        let exhale = SKAction.scaleY(to: 1.00, duration: 1.2)
        exhale.timingMode = .easeInEaseOut
        content.run(SKAction.repeatForever(SKAction.sequence([inhale, exhale])), withKey: "breath")
    }

    private func startSleepBreathing() {
        content.removeAction(forKey: "breath")
        let inhale = SKAction.scaleY(to: 0.94, duration: 2.2)
        inhale.timingMode = .easeInEaseOut
        let exhale = SKAction.scaleY(to: 0.88, duration: 2.2)
        exhale.timingMode = .easeInEaseOut
        content.run(SKAction.repeatForever(SKAction.sequence([inhale, exhale])), withKey: "sleepBreath")
    }

    private func scheduleBlink() {
        let delay = Double.random(in: 3...8)
        run(SKAction.sequence([
            SKAction.wait(forDuration: delay),
            SKAction.run { [weak self] in
                self?.blink()
                self?.scheduleBlink()
            }
        ]))
    }

    private func blink() {
        guard !isIdleSpriteActive, !isSleeping, !isPetting, cursorAttention().tracksEyes else { return }
        let close = SKAction.scaleY(to: 0.1, duration: 0.05)
        let hold = SKAction.wait(forDuration: 0.15)
        let open = SKAction.scaleY(to: 1.0, duration: 0.05)
        eyes.forEach { $0.run(SKAction.sequence([close, hold, open])) }
    }

    private func startTailSway() {
        guard let tail else { return }
        tail.removeAction(forKey: "tailSway")
        let swingA = SKAction.rotate(toAngle: directedAngle(0.28), duration: 1.0, shortestUnitArc: true)
        swingA.timingMode = .easeInEaseOut
        let swingB = SKAction.rotate(toAngle: directedAngle(-0.18), duration: 1.0, shortestUnitArc: true)
        swingB.timingMode = .easeInEaseOut
        tail.run(SKAction.repeatForever(SKAction.sequence([swingA, swingB])), withKey: "tailSway")
    }

    // MARK: - Paths

    private func earPath(width: CGFloat, height: CGFloat, flip: Bool = false) -> CGPath {
        let path = CGMutablePath()
        let sign: CGFloat = flip ? -1 : 1
        path.move(to: CGPoint(x: 0, y: height))
        path.addQuadCurve(
            to: CGPoint(x: sign * -width / 2, y: 0),
            control: CGPoint(x: sign * -width * 0.45, y: height * 0.55)
        )
        path.addQuadCurve(
            to: CGPoint(x: sign * width / 2, y: 0),
            control: CGPoint(x: 0, y: -height * 0.08)
        )
        path.addQuadCurve(
            to: CGPoint(x: 0, y: height),
            control: CGPoint(x: sign * width * 0.45, y: height * 0.55)
        )
        path.closeSubpath()
        return path
    }

    private func nosePath() -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 5))
        path.addQuadCurve(to: CGPoint(x: -4.5, y: 0), control: CGPoint(x: -5, y: 3))
        path.addQuadCurve(to: CGPoint(x: 0, y: -2), control: CGPoint(x: -2, y: -2))
        path.addQuadCurve(to: CGPoint(x: 4.5, y: 0), control: CGPoint(x: 2, y: -2))
        path.addQuadCurve(to: CGPoint(x: 0, y: 5), control: CGPoint(x: 5, y: 3))
        path.closeSubpath()
        return path
    }

    private func mouthPath() -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -5, y: 0))
        path.addQuadCurve(to: CGPoint(x: 0, y: -3), control: CGPoint(x: -3, y: -3))
        path.addQuadCurve(to: CGPoint(x: 5, y: 0), control: CGPoint(x: 3, y: -3))
        return path
    }

    private func smileMouthPath() -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -9, y: -1))
        path.addQuadCurve(to: CGPoint(x: 9, y: -1), control: CGPoint(x: 0, y: -9))
        return path
    }

    private func purrWavePath() -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addQuadCurve(to: CGPoint(x: 6, y: 4), control: CGPoint(x: 2, y: 6))
        path.addQuadCurve(to: CGPoint(x: 12, y: 0), control: CGPoint(x: 10, y: -2))
        return path
    }

    private func heartPath() -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: -4))
        path.addCurve(to: CGPoint(x: 0, y: 8), control1: CGPoint(x: -10, y: 2), control2: CGPoint(x: -10, y: 10))
        path.addCurve(to: CGPoint(x: 0, y: -4), control1: CGPoint(x: 10, y: 10), control2: CGPoint(x: 10, y: 2))
        path.closeSubpath()
        return path
    }

    private func linePath(from start: CGPoint, to end: CGPoint) -> CGPath {
        let path = CGMutablePath()
        path.move(to: start)
        path.addLine(to: end)
        return path
    }

    private func tailPath(facing: MochiFacingDirection) -> CGPath {
        let path = CGMutablePath()
        let sign: CGFloat = facing == .right ? -1 : 1
        path.move(to: .zero)
        path.addQuadCurve(to: CGPoint(x: sign * -14, y: 24), control: CGPoint(x: sign * -4, y: 10))
        path.addQuadCurve(to: CGPoint(x: sign * -32, y: 48), control: CGPoint(x: sign * -26, y: 34))
        return path
    }
}
