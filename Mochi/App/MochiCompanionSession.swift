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
    private var scene: MochiCompanionScene?
    private var cat: CatNode?
    private var world: MochiWorld?
    private var physics: MochiPhysicsController?
    private var debugOverlay: MochiPhysicsDebugOverlay?
    private var behaviorEngine: MochiBehaviorEngine?
    private var speechBubbleController: MochiSpeechBubbleController?
    private var cursorTimer: Timer?

    /// Companion strip size. Wider than the original 400pt test window so walks
    /// have more room, but nowhere near the full-screen harness used while debugging.
    private let windowSize = NSSize(width: 560, height: 400)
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

        // Measure the cat before building the World so walk walls use real body width.
        let cat = CatNode()
        let world = MochiWorld.desktopCompanion(
            sceneSize: windowSize,
            screenFrame: screen.frame,
            visibleFrame: screen.visibleFrame,
            characterClearance: cat.characterClearance()
        )
        let bounds = world.walkableBounds
        let physics = MochiPhysicsController(
            position: CGPoint(x: bounds.minX, y: bounds.groundY)
        )

        let scene = MochiCompanionScene(size: windowSize)
        scene.backgroundColor = .clear
        scene.scaleMode = .resizeFill
        scene.world = world
        scene.physics = physics

        scene.addChild(cat)
        cat.attach(world: world, physics: physics)
        cat.syncRenderPosition(from: physics)

        let debugOverlay = MochiPhysicsDebugOverlay()
        scene.addChild(debugOverlay)
        scene.debugOverlay = debugOverlay

        let behaviorEngine = MochiBehaviorEngine()
        scene.cat = cat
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
        self.world = world
        self.physics = physics
        self.debugOverlay = debugOverlay
        self.behaviorEngine = behaviorEngine
        self.speechBubbleController = speechBubbleController

        startCursorTracking()

        print("Companion session started")
    }

    /// Tears the session down completely. Safe to call more than once.
    func shutDown() {
        guard window != nil || cursorTimer != nil else { return }

        // Stop the render loop and the physics tick before anything else, so no
        // frame can run against objects that are being released, and nothing can
        // schedule fresh actions behind the teardown.
        skView?.isPaused = true
        scene?.isPaused = true
        scene?.teardown()

        cursorTimer?.invalidate()
        cursorTimer = nil

        speechBubbleController?.stop()
        speechBubbleController = nil

        behaviorEngine?.stop()
        behaviorEngine = nil

        physics?.stop()
        physics = nil
        world = nil

        debugOverlay?.teardown()
        debugOverlay = nil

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
