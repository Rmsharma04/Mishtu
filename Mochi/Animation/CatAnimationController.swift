import SpriteKit

/// Bridges behaviour actions to cat node animations and movement.
@MainActor
final class CatAnimationController {
    private let cat = ProceduralCatNode()
    private let movement = CatMovementController()
    private let physics = CatPhysicsController()

    var catNode: SKNode { cat }
    var onPositionChanged: ((CGRect) -> Void)?
    var onActionComplete: (() -> Void)?

    private var screenFrame: CGRect = .zero
    private var animationSpeed: Double = 1
    private var walkSpeed: CGFloat = 55

    func setup(in scene: SKScene, screenFrame: CGRect, startX: CGFloat) {
        self.screenFrame = CGRect(x: 0, y: 0, width: scene.size.width, height: scene.size.height)
        movement.positionX = startX > 0 ? startX : scene.size.width / 2
        scene.addChild(cat)
        physics.attach(to: cat)
        ProceduralAnimations.attach(to: cat)
        updateLayout(in: scene)
    }

    func updateScreenFrame(_ frame: CGRect) {
        screenFrame = CGRect(x: 0, y: 0, width: frame.width, height: frame.height)
    }

    func updateSettings(scale: Double, speed: Double) {
        cat.setScaleFactor(CGFloat(scale))
        animationSpeed = speed
        walkSpeed = CGFloat(55 * speed)
    }

    func perform(action: CatAction, state: CatState) {
        switch action {
        case .walk, .followCursor:
            let target = movement.randomWalkTarget(in: screenFrame, catWidth: cat.hitBounds.width)
            cat.apply(state: state, speed: animationSpeed)
            movement.walk(
                to: target,
                speed: walkSpeed,
                catWidth: cat.hitBounds.width,
                screenFrame: screenFrame,
                onStep: { [weak self] x, facingRight in
                    guard let self else { return }
                    self.movement.positionX = x
                    self.cat.setFacingRight(facingRight)
                    self.cat.apply(state: state, speed: self.animationSpeed)
                    self.updateLayout(in: self.cat.scene)
                },
                onComplete: { [weak self] in
                    self?.onActionComplete?()
                }
            )
        case .jump, .pounce, .hugeJump:
            cat.apply(state: .jump, speed: animationSpeed)
            let height: CGFloat = action == .hugeJump ? 90 : 55
            physics.performJump(
                height: height,
                horizontal: action == .pounce ? 80 : 40,
                facingRight: movement.facingRight
            ) { [weak self] in
                self?.cat.landSquash()
                self?.onActionComplete?()
            }
        case .zoomies:
            runZoomies()
        case .happy:
            cat.apply(state: .happy, speed: animationSpeed)
            ParticleEffects.emitHearts(from: cat)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                self?.cat.apply(state: .idle, speed: self?.animationSpeed ?? 1)
                self?.onActionComplete?()
            }
        default:
            cat.apply(state: state, speed: animationSpeed)
            if state == .sleep {
                scheduleSleepZzz()
            }
            let duration = duration(for: state)
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
                self?.cat.apply(state: .idle, speed: self?.animationSpeed ?? 1)
                self?.onActionComplete?()
            }
        }
    }

    func lookAtCursor(_ point: CGPoint) {
        let catPos = cat.position
        let dx = point.x - catPos.x
        let dy = point.y - catPos.y
        let angle = atan2(dy, dx) * 0.15
        cat.lookAt(angle: angle)
    }

    func handleClick() {
        perform(action: .happy, state: .happy)
    }

    func pause(_ paused: Bool) {
        cat.isPaused = paused
    }

    private func updateLayout(in scene: SKScene?) {
        guard let scene else { return }
        let y = movement.baselinePosition(in: scene.size).y
        cat.position = CGPoint(x: movement.positionX, y: y)
        let localFrame = CGRect(x: 0, y: 0, width: scene.size.width, height: scene.size.height)
        movement.clampPosition(catWidth: cat.hitBounds.width, in: localFrame)
        onPositionChanged?(cat.calculateAccumulatedFrame())
    }

    private func duration(for state: CatState) -> TimeInterval {
        switch state {
        case .stretch, .groom: return 2.0 / animationSpeed
        case .lookAround, .curious: return 1.8 / animationSpeed
        case .sleep: return 6.0 / animationSpeed
        case .sit: return 3.0 / animationSpeed
        default: return 2.5 / animationSpeed
        }
    }

    private func scheduleSleepZzz() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, self.cat.currentState == .sleep else { return }
            ParticleEffects.emitZzz(from: self.cat)
            self.scheduleSleepZzz()
        }
    }

    private func runZoomies() {
        cat.apply(state: .run, speed: animationSpeed)
        movement.walk(
            to: movement.randomWalkTarget(in: screenFrame, catWidth: cat.hitBounds.width),
            speed: walkSpeed * 2,
            catWidth: cat.hitBounds.width,
            screenFrame: screenFrame,
            onStep: { [weak self] x, facingRight in
                guard let self else { return }
                self.movement.positionX = x
                self.cat.setFacingRight(facingRight)
                self.updateLayout(in: self.cat.scene)
            },
            onComplete: { [weak self] in
                self?.onActionComplete?()
            }
        )
    }
}
