import AppKit
import SpriteKit

/// SpriteKit scene hosting the procedural cat on the desktop strip.
final class CatScene: SKScene {
    weak var viewModel: CatSceneViewModel?

    private let animationController = CatAnimationController()
    private var isConfigured = false

    override func didMove(to view: SKView) {
        backgroundColor = .clear
        scaleMode = .resizeFill
        configureIfNeeded()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        configureIfNeeded()
    }

    func perform(action: CatAction, state: CatState) {
        animationController.perform(action: action, state: state)
    }

    func lookAtCursor(_ point: CGPoint) {
        animationController.lookAtCursor(point)
    }

    func handleClick(at location: CGPoint) {
        guard let catNode = animationController.catNode as? ProceduralCatNode else { return }
        if catNode.hitBounds.contains(convert(location, to: catNode)) {
            animationController.handleClick()
            viewModel?.handleCatClick()
        }
    }

    func updateSettings(scale: Double, speed: Double) {
        animationController.updateSettings(scale: scale, speed: speed)
    }

    func setPaused(_ paused: Bool) {
        animationController.pause(paused)
        isPaused = paused
    }

    private func configureIfNeeded() {
        guard let viewModel, size.width > 0 else { return }

        let screenFrame = NSScreen.main?.catWalkableFrame ?? CGRect(x: 0, y: 0, width: size.width, height: 100)
        if !isConfigured {
            let startX = size.width / 2
            animationController.setup(in: self, screenFrame: screenFrame, startX: startX)
            animationController.onPositionChanged = { [weak viewModel] frame in
                viewModel?.updateCatFrame(frame)
            }
            animationController.onActionComplete = { [weak viewModel] in
                viewModel?.behaviourEngineReadyForNext()
            }
            isConfigured = true
        } else {
            animationController.updateScreenFrame(screenFrame)
        }
    }
}
