import AppKit
import SpriteKit

/// SKView that forwards clicks on Mochi to the behavior engine for petting.
private final class MochiClickableSKView: SKView {
    weak var cat: CatNode?
    weak var sceneRef: SKScene?
    weak var behaviorEngine: MochiBehaviorEngine?

    override func mouseDown(with event: NSEvent) {
        guard let sceneRef, let cat, let behaviorEngine else { return }

        let viewPoint = convert(event.locationInWindow, from: nil)
        let scenePoint = sceneRef.convertPoint(fromView: viewPoint)
        guard cat.contains(scenePoint: scenePoint) else { return }

        behaviorEngine.handlePet(at: scenePoint)
    }
}

/// Owns the companion window and everything running inside it.
///
/// Every object and timer behind the on-screen cat hangs off this one place, so
/// `shutDown()` can release the whole graph deterministically. Nothing here is
/// kept alive by a global, which is what previously made the overlay impossible
/// to dismantle once it was on screen.
@MainActor
final class MochiCompanionSession {
    private var window: NSWindow?
    private var skView: MochiClickableSKView?
    private var scene: SKScene?
    private var cat: CatNode?
    private var behaviorEngine: MochiBehaviorEngine?
    private var speechBubbleController: MochiSpeechBubbleController?
    private var cursorTimer: Timer?

    private let windowSize = NSSize(width: 400, height: 400)
    private let cursorTick: TimeInterval = 0.05

    var isRunning: Bool { window != nil }

    func start() {
        guard window == nil else { return }
        guard let screen = NSScreen.main else {
            print("Window created — failed (no main screen)")
            return
        }

        let screenFrame = screen.frame
        let origin = NSPoint(
            x: screenFrame.midX - windowSize.width / 2,
            y: screenFrame.minY
        )

        let window = NSWindow(
            contentRect: NSRect(origin: origin, size: windowSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        // This session holds the only strong reference, so AppKit must not also
        // release the window on close.
        window.isReleasedWhenClosed = false
        // Mochi is an LSUIElement app, so it never becomes frontmost. A .normal
        // level window would stay behind whichever app is active.
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]

        let skView = MochiClickableSKView(frame: NSRect(origin: .zero, size: windowSize))
        skView.allowsTransparency = true

        let scene = SKScene(size: windowSize)
        scene.backgroundColor = .clear
        scene.scaleMode = .resizeFill

        let cat = CatNode()
        scene.addChild(cat)
        cat.configureGround(MochiGround.bottomOfScreen(
            sceneSize: windowSize,
            screenFrame: screen.frame,
            visibleFrame: screen.visibleFrame
        ))

        let behaviorEngine = MochiBehaviorEngine()
        behaviorEngine.start(with: cat)

        skView.cat = cat
        skView.sceneRef = scene
        skView.behaviorEngine = behaviorEngine

        let speechBubbleController = MochiSpeechBubbleController()
        speechBubbleController.start(cat: cat, behaviorEngine: behaviorEngine)

        skView.presentScene(scene)
        window.contentView = skView
        window.orderFrontRegardless()

        self.window = window
        self.skView = skView
        self.scene = scene
        self.cat = cat
        self.behaviorEngine = behaviorEngine
        self.speechBubbleController = speechBubbleController

        startCursorTracking()

        print("Companion session started")
    }

    /// Tears the session down completely. Safe to call more than once.
    func shutDown() {
        guard window != nil || cursorTimer != nil else { return }

        cursorTimer?.invalidate()
        cursorTimer = nil

        speechBubbleController?.stop()
        speechBubbleController = nil

        behaviorEngine?.stop()
        behaviorEngine = nil

        cat?.removeAllActions()
        cat?.removeFromParent()
        cat = nil

        scene?.removeAllActions()
        scene?.removeAllChildren()
        scene = nil

        skView?.cat = nil
        skView?.sceneRef = nil
        skView?.behaviorEngine = nil
        // Stops the SpriteKit render loop before the view goes away.
        skView?.presentScene(nil)
        skView?.isPaused = true
        skView = nil

        window?.orderOut(nil)
        window?.contentView = nil
        window?.close()
        window = nil

        print("Companion session shut down")
    }

    deinit {
        cursorTimer?.invalidate()
    }

    // MARK: - Cursor tracking

    private func startCursorTracking() {
        cursorTimer?.invalidate()

        // Captures only `self`, weakly. The previous timer captured the window,
        // view, scene and cat strongly and was never invalidated, which pinned
        // the entire overlay in memory for the life of the process.
        let timer = Timer(timeInterval: cursorTick, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateCursorLook()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        cursorTimer = timer
    }

    private func updateCursorLook() {
        guard let window, let skView, let scene, let cat else { return }

        let screenPoint = NSEvent.mouseLocation
        let windowPoint = window.convertPoint(fromScreen: screenPoint)
        let viewPoint = skView.convert(windowPoint, from: nil)
        let scenePoint = scene.convertPoint(fromView: viewPoint)
        cat.updateCursorLook(at: scenePoint)
    }
}
