import SpriteKit

/// Procedural cat built entirely from SKShapeNodes — no images, sprites, or physics.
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
    private var tail: SKShapeNode?
    private var leftEar: SKNode?
    private var rightEar: SKNode?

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

    private var walkBounds: (left: CGFloat, right: CGFloat, y: CGFloat)?
    private var isSleeping = false
    private var isPetting = false

    private var mouthNode: SKShapeNode!
    private var purrLines: [SKShapeNode] = []

    // MARK: - Default pose anchors

    private enum Pose {
        static let head = CGPoint(x: 0, y: 26)
        static let body = CGPoint(x: 0, y: -16)
        static let backPawL = CGPoint(x: -22, y: -36)
        static let backPawR = CGPoint(x: 22, y: -36)
        static let frontPawL = CGPoint(x: -16, y: -42)
        static let frontPawR = CGPoint(x: 16, y: -42)
        static let toeBeanL = CGPoint(x: -16, y: -44)
        static let toeBeanR = CGPoint(x: 16, y: -44)
        static let tailPos = CGPoint(x: -34, y: -6)
        static let tailAngle: CGFloat = 0
        static let frontPawZ: CGFloat = 8
    }

    override init() {
        super.init()
        addChild(content)
        content.addChild(headGroup)
        buildCat()
        startBreathing()
        scheduleBlink()
        startTailSway()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configureWalkBounds(leftX: CGFloat, rightX: CGFloat, y: CGFloat) {
        walkBounds = (leftX, rightX, y)
        position = CGPoint(x: leftX, y: y)
        content.xScale = 1
    }

    var isPettingActive: Bool { isPetting }

    func applyBehavior(_ state: MochiBehaviorState) {
        guard !isPetting else { return }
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
        restoreNeutralPose(animated: true)
        resumeTailSway()
    }

    private func applyWalkPose() {
        restoreNeutralPose(animated: false)
        resumeTailSway()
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

        // Front paws together
        let pawTogether = CGPoint(x: -5, y: -38)
        frontPawLeft.run(SKAction.group([
            SKAction.move(to: pawTogether, duration: d),
            SKAction.scale(to: 1.05, duration: d)
        ]), withKey: "behaviorPose")
        frontPawRight.run(SKAction.group([
            SKAction.move(to: CGPoint(x: 5, y: -38), duration: d),
            SKAction.scale(to: 1.05, duration: d)
        ]), withKey: "behaviorPose")

        backPawLeft.run(SKAction.move(to: CGPoint(x: -18, y: -32), duration: d), withKey: "behaviorPose")
        backPawRight.run(SKAction.move(to: CGPoint(x: 18, y: -32), duration: d), withKey: "behaviorPose")

        toeBeanLeft.run(SKAction.move(to: CGPoint(x: -5, y: -40), duration: d), withKey: "behaviorPose")
        toeBeanRight.run(SKAction.move(to: CGPoint(x: 5, y: -40), duration: d), withKey: "behaviorPose")

        // Tail wraps around body
        tail?.run(SKAction.group([
            SKAction.move(to: CGPoint(x: -20, y: -18), duration: d),
            SKAction.rotate(toAngle: 1.1, duration: d, shortestUnitArc: true)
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

        // Front paws extend forward
        frontPawLeft.run(SKAction.group([
            SKAction.move(to: CGPoint(x: -20, y: -54), duration: d),
            SKAction.scaleY(to: 1.2, duration: d)
        ]), withKey: "behaviorPose")
        frontPawRight.run(SKAction.group([
            SKAction.move(to: CGPoint(x: 20, y: -54), duration: d),
            SKAction.scaleY(to: 1.2, duration: d)
        ]), withKey: "behaviorPose")

        toeBeanLeft.run(SKAction.move(to: CGPoint(x: -20, y: -58), duration: d), withKey: "behaviorPose")
        toeBeanRight.run(SKAction.move(to: CGPoint(x: 20, y: -58), duration: d), withKey: "behaviorPose")

        tail?.run(SKAction.group([
            SKAction.rotate(toAngle: -0.55, duration: d, shortestUnitArc: true),
            SKAction.move(to: CGPoint(x: -30, y: 4), duration: d)
        ]), withKey: "behaviorPose")
    }

    private func applyGroomPose() {
        pauseTailSway()
        restoreNeutralPose(animated: false)

        frontPawLeft.zPosition = 20
        let raise = SKAction.move(to: CGPoint(x: -8, y: 10), duration: 0.4)
        raise.timingMode = .easeOut
        frontPawLeft.run(raise, withKey: "behaviorPose")

        // Head leans toward paw + repeat grooming motion
        let headGroom = SKAction.repeatForever(SKAction.sequence([
            SKAction.group([
                SKAction.rotate(toAngle: 0.32, duration: 0.28, shortestUnitArc: true),
                SKAction.move(to: CGPoint(x: -4, y: 28), duration: 0.28)
            ]),
            SKAction.wait(forDuration: 0.08),
            SKAction.group([
                SKAction.rotate(toAngle: 0.14, duration: 0.28, shortestUnitArc: true),
                SKAction.move(to: CGPoint(x: 0, y: 26), duration: 0.28)
            ]),
            SKAction.wait(forDuration: 0.12)
        ]))
        headGroom.timingMode = .easeInEaseOut
        headGroup.run(headGroom, withKey: "behaviorPose")

        let pawGroom = SKAction.repeatForever(SKAction.sequence([
            SKAction.move(to: CGPoint(x: -2, y: 18), duration: 0.28),
            SKAction.move(to: CGPoint(x: -10, y: 8), duration: 0.28)
        ]))
        pawGroom.timingMode = .easeInEaseOut
        frontPawLeft.run(pawGroom, withKey: "groomPaw")
    }

    private func applySleepPose() {
        isSleeping = true
        pauseTailSway()
        closeEyes()
        startSleepBreathing()

        let d: TimeInterval = 0.55

        // Curl into a ball
        content.run(SKAction.scale(to: 0.92, duration: d), withKey: "behaviorPose")

        bodyNode.run(SKAction.group([
            SKAction.move(to: CGPoint(x: 4, y: -22), duration: d),
            SKAction.scaleX(to: 1.12, duration: d),
            SKAction.scaleY(to: 0.78, duration: d)
        ]), withKey: "behaviorPose")

        headGroup.run(SKAction.group([
            SKAction.move(to: CGPoint(x: 10, y: 2), duration: d),
            SKAction.rotate(toAngle: 0.55, duration: d, shortestUnitArc: true),
            SKAction.scale(to: 0.88, duration: d)
        ]), withKey: "behaviorPose")

        frontPawLeft.run(SKAction.move(to: CGPoint(x: 8, y: -28), duration: d), withKey: "behaviorPose")
        frontPawRight.run(SKAction.move(to: CGPoint(x: 16, y: -26), duration: d), withKey: "behaviorPose")
        backPawLeft.run(SKAction.move(to: CGPoint(x: -8, y: -28), duration: d), withKey: "behaviorPose")
        backPawRight.run(SKAction.move(to: CGPoint(x: 4, y: -30), duration: d), withKey: "behaviorPose")

        toeBeanLeft.isHidden = true
        toeBeanRight.isHidden = true

        tail?.run(SKAction.group([
            SKAction.move(to: CGPoint(x: -8, y: -20), duration: d),
            SKAction.rotate(toAngle: 1.45, duration: d, shortestUnitArc: true)
        ]), withKey: "behaviorPose")
    }

    // MARK: - Walk

    private func startWalkCycle() {
        guard let bounds = walkBounds else { return }

        let walkDuration: TimeInterval = 4.0
        let stopDuration: TimeInterval = 1.0

        let faceRight = SKAction.run { [weak self] in self?.content.xScale = 1 }
        let faceLeft = SKAction.run { [weak self] in self?.content.xScale = -1 }

        let walkRight = SKAction.move(to: CGPoint(x: bounds.right, y: bounds.y), duration: walkDuration)
        walkRight.timingMode = .easeInEaseOut

        let walkLeft = SKAction.move(to: CGPoint(x: bounds.left, y: bounds.y), duration: walkDuration)
        walkLeft.timingMode = .easeInEaseOut

        let stop = SKAction.wait(forDuration: stopDuration)

        run(SKAction.repeatForever(SKAction.sequence([
            faceRight, walkRight, stop,
            faceLeft, walkLeft, stop
        ])), withKey: "walk")
    }

    private func startWalkAnimations() {
        let step: TimeInterval = 0.22

        // Small body bob
        let bob = SKAction.repeatForever(SKAction.sequence([
            SKAction.moveBy(x: 0, y: 2.5, duration: step),
            SKAction.moveBy(x: 0, y: -2.5, duration: step)
        ]))
        bob.timingMode = .easeInEaseOut
        bodyNode.run(bob, withKey: "behaviorPose")

        // Alternate front and back paws
        animateWalkPaw(frontPawLeft, lift: 6, step: step, delay: 0)
        animateWalkPaw(backPawRight, lift: 5, step: step, delay: step)
        animateWalkPaw(frontPawRight, lift: 6, step: step, delay: step * 2)
        animateWalkPaw(backPawLeft, lift: 5, step: step, delay: step * 3)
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

    // MARK: - Pose reset

    private func clearStateAnimations() {
        removeAction(forKey: "walk")

        let nodes: [SKNode?] = [
            content, headGroup, bodyNode, tail,
            backPawLeft, backPawRight, frontPawLeft, frontPawRight,
            toeBeanLeft, toeBeanRight
        ]
        for node in nodes {
            node?.removeAction(forKey: "behaviorPose")
        }
        frontPawLeft?.removeAction(forKey: "groomPaw")

        if isSleeping {
            content.removeAction(forKey: "sleepBreath")
            startBreathing()
        }
        isSleeping = false
        toeBeanLeft.isHidden = false
        toeBeanRight.isHidden = false
    }

    private func restoreNeutralPose(animated: Bool) {
        let d = animated ? 0.35 : 0.0

        content.run(SKAction.scale(to: 1.0, duration: d), withKey: "behaviorPose")

        headGroup.run(SKAction.group([
            SKAction.move(to: Pose.head, duration: d),
            SKAction.rotate(toAngle: 0, duration: d, shortestUnitArc: true),
            SKAction.scale(to: 1.0, duration: d)
        ]), withKey: "behaviorPose")

        bodyNode.run(SKAction.group([
            SKAction.move(to: Pose.body, duration: d),
            SKAction.scale(to: 1.0, duration: d)
        ]), withKey: "behaviorPose")

        backPawLeft.run(SKAction.group([
            SKAction.move(to: Pose.backPawL, duration: d),
            SKAction.scale(to: 1.0, duration: d)
        ]), withKey: "behaviorPose")
        backPawRight.run(SKAction.group([
            SKAction.move(to: Pose.backPawR, duration: d),
            SKAction.scale(to: 1.0, duration: d)
        ]), withKey: "behaviorPose")

        frontPawLeft.zPosition = Pose.frontPawZ
        frontPawLeft.run(SKAction.group([
            SKAction.move(to: Pose.frontPawL, duration: d),
            SKAction.scale(to: 1.0, duration: d)
        ]), withKey: "behaviorPose")
        frontPawRight.run(SKAction.group([
            SKAction.move(to: Pose.frontPawR, duration: d),
            SKAction.scale(to: 1.0, duration: d)
        ]), withKey: "behaviorPose")

        toeBeanLeft.run(SKAction.move(to: Pose.toeBeanL, duration: d), withKey: "behaviorPose")
        toeBeanRight.run(SKAction.move(to: Pose.toeBeanR, duration: d), withKey: "behaviorPose")

        tail?.run(SKAction.group([
            SKAction.move(to: Pose.tailPos, duration: d),
            SKAction.rotate(toAngle: Pose.tailAngle, duration: d, shortestUnitArc: true)
        ]), withKey: "behaviorPose")

        openEyes()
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
            line.position = CGPoint(x: 36 + CGFloat(index) * 5, y: CGFloat(index - 1) * 3)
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
                    SKAction.moveBy(x: 5, y: 1, duration: 0.3),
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

        let facing = content.xScale >= 0 ? CGFloat(1) : CGFloat(-1)
        content.position = .zero
        content.xScale = facing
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

    // MARK: - Cursor look (unchanged)

    func updateCursorLook(at scenePoint: CGPoint) {
        updateCursorLook(at: scenePoint, deltaTime: lookTick)
    }

    func contains(scenePoint: CGPoint) -> Bool {
        guard let scene else { return false }
        let local = convert(scenePoint, from: scene)
        return CGRect(x: -52, y: -58, width: 104, height: 118).contains(local)
    }

    func beginPetting(at scenePoint: CGPoint, completion: @escaping () -> Void) {
        guard !isPetting else { return }
        isPetting = true

        clearStateAnimations()
        restoreNeutralPose(animated: false)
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

        let headScene = content.convert(headGroup.position, to: scene)
        let dx = scenePoint.x - headScene.x
        let dy = scenePoint.y - headScene.y
        let distance = hypot(dx, dy)

        isCursorNear = distance <= lookRadius

        if isCursorNear {
            let worldAngle = atan2(dy, dx)
            let facing: CGFloat = content.xScale >= 0 ? 0 : .pi
            var relative = worldAngle - facing
            while relative > .pi { relative -= 2 * .pi }
            while relative < -.pi { relative += 2 * .pi }

            targetHeadAngle = relative.clamped(to: -maxHeadTurn...maxHeadTurn)

            let intensity = min(distance / lookRadius, 1)
            let pupilReach = min(abs(relative) / maxHeadTurn, 1.15)
            targetPupilOffset = CGPoint(
                x: cos(relative) * maxPupilShift * intensity * pupilReach,
                y: sin(relative) * maxPupilShift * intensity * pupilReach - 1
            )
        } else {
            targetHeadAngle = 0
            targetPupilOffset = CGPoint(x: 0, y: -1)
        }

        applySmoothLook(deltaTime: deltaTime)
    }

    private func applySmoothLook(deltaTime: TimeInterval) {
        let headResponse = isCursorNear ? trackHeadResponse : returnResponse
        let eyeResponse = isCursorNear ? trackEyeResponse : returnResponse

        headGroup.zRotation = smooth(headGroup.zRotation, targetHeadAngle, deltaTime: deltaTime, response: headResponse)

        let earTilt = headGroup.zRotation * earFollowRatio
        leftEar?.zRotation = smooth(leftEar?.zRotation ?? 0, earTilt, deltaTime: deltaTime, response: headResponse * 1.1)
        rightEar?.zRotation = smooth(rightEar?.zRotation ?? 0, earTilt, deltaTime: deltaTime, response: headResponse * 1.1)

        for pupil in pupils {
            let current = pupil.position
            pupil.position = CGPoint(
                x: smooth(current.x, targetPupilOffset.x, deltaTime: deltaTime, response: eyeResponse),
                y: smooth(current.y, targetPupilOffset.y, deltaTime: deltaTime, response: eyeResponse)
            )
        }
    }

    private func smooth(_ current: CGFloat, _ target: CGFloat, deltaTime: TimeInterval, response: TimeInterval) -> CGFloat {
        guard response > 0 else { return target }
        let factor = 1 - exp(-deltaTime / response)
        return current + (target - current) * CGFloat(factor)
    }

    @available(*, deprecated, message: "Use MochiBehaviorEngine with applyBehavior(.walk)")
    func startWalking(leftX: CGFloat, rightX: CGFloat, y: CGFloat) {
        configureWalkBounds(leftX: leftX, rightX: rightX, y: y)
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

        headGroup.position = Pose.head

        let tailNode = SKShapeNode(path: tailPath())
        tailNode.strokeColor = orange
        tailNode.lineWidth = 9
        tailNode.lineCap = .round
        tailNode.fillColor = .clear
        tailNode.position = Pose.tailPos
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

        for xOffset in [-24, 24] {
            let outer = SKShapeNode(path: earPath(width: 24, height: 28))
            outer.fillColor = orange
            outer.strokeColor = brown
            outer.lineWidth = 2
            outer.position = CGPoint(x: CGFloat(xOffset), y: 28)
            outer.zPosition = 3
            if xOffset > 0 { outer.xScale = -1 }
            headGroup.addChild(outer)
            if xOffset < 0 { leftEar = outer } else { rightEar = outer }

            let inner = SKShapeNode(path: earPath(width: 12, height: 14))
            inner.fillColor = pink
            inner.strokeColor = .clear
            inner.position = CGPoint(x: CGFloat(xOffset) + (xOffset > 0 ? -2 : 2), y: 32)
            inner.zPosition = 4
            if xOffset > 0 { inner.xScale = -1 }
            headGroup.addChild(inner)
        }

        for xOffset in [-20, 20] {
            let blush = SKShapeNode(circleOfRadius: 7)
            blush.fillColor = pinkSoft
            blush.strokeColor = .clear
            blush.position = CGPoint(x: CGFloat(xOffset), y: -8)
            blush.zPosition = 4
            headGroup.addChild(blush)
        }

        for xOffset in [-14, 14] {
            let (eye, pupil) = makeEye(at: CGPoint(x: CGFloat(xOffset), y: 8), pupilColor: pupilColor)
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
            let whisker = SKShapeNode(path: linePath(from: CGPoint(x: x1, y: y1), to: CGPoint(x: x2, y: y2)))
            whisker.strokeColor = brown.withAlphaComponent(0.75)
            whisker.lineWidth = 1.3
            whisker.lineCap = .round
            whisker.zPosition = 7
            headGroup.addChild(whisker)
        }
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
        guard !isSleeping, !isPetting else { return }
        let close = SKAction.scaleY(to: 0.1, duration: 0.05)
        let hold = SKAction.wait(forDuration: 0.15)
        let open = SKAction.scaleY(to: 1.0, duration: 0.05)
        eyes.forEach { $0.run(SKAction.sequence([close, hold, open])) }
    }

    private func startTailSway() {
        guard let tail else { return }
        tail.removeAction(forKey: "tailSway")
        let swingLeft = SKAction.rotate(toAngle: 0.28, duration: 1.0, shortestUnitArc: true)
        swingLeft.timingMode = .easeInEaseOut
        let swingRight = SKAction.rotate(toAngle: -0.18, duration: 1.0, shortestUnitArc: true)
        swingRight.timingMode = .easeInEaseOut
        tail.run(SKAction.repeatForever(SKAction.sequence([swingLeft, swingRight])), withKey: "tailSway")
    }

    // MARK: - Paths

    private func earPath(width: CGFloat, height: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: height))
        path.addQuadCurve(to: CGPoint(x: -width / 2, y: 0), control: CGPoint(x: -width * 0.45, y: height * 0.55))
        path.addQuadCurve(to: CGPoint(x: width / 2, y: 0), control: CGPoint(x: 0, y: -height * 0.08))
        path.addQuadCurve(to: CGPoint(x: 0, y: height), control: CGPoint(x: width * 0.45, y: height * 0.55))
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

    private func tailPath() -> CGPath {
        let path = CGMutablePath()
        path.move(to: .zero)
        path.addQuadCurve(to: CGPoint(x: -14, y: 24), control: CGPoint(x: -4, y: 10))
        path.addQuadCurve(to: CGPoint(x: -32, y: 48), control: CGPoint(x: -26, y: 34))
        return path
    }
}
