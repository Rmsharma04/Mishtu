import AppKit
import SpriteKit

/// SKView that forwards clicks on Mochi to the behavior engine for petting.
private final class MochiClickableSKView: SKView {
    weak var cat: CatNode?
    weak var sceneRef: SKScene?
    var behaviorEngine: MochiBehaviorEngine?

    override func mouseDown(with event: NSEvent) {
        guard let sceneRef, let cat, let behaviorEngine else { return }

        let viewPoint = convert(event.locationInWindow, from: nil)
        let scenePoint = sceneRef.convertPoint(fromView: viewPoint)
        guard cat.contains(scenePoint: scenePoint) else { return }

        behaviorEngine.handlePet(at: scenePoint)
    }
}

/// Minimal window test — borderless, transparent 400×400 window with a centered red square.
enum RedWindowTest {
    @MainActor
    static func show() {
        guard let screen = NSScreen.main else {
            print("Window created — failed (no main screen)")
            return
        }

        let screenFrame = screen.frame
        let windowSize = NSSize(width: 400, height: 400)
        let origin = NSPoint(
            x: screenFrame.midX - windowSize.width / 2,
            y: screenFrame.midY - windowSize.height / 2
        )
        let contentRect = NSRect(origin: origin, size: windowSize)

        let window = NSWindow(
            contentRect: contentRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        print("Window created")

        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .normal

        let skView = MochiClickableSKView(frame: NSRect(origin: .zero, size: windowSize))
        skView.allowsTransparency = true
        print("SpriteKit loaded")

        let scene = SKScene(size: windowSize)
        scene.backgroundColor = .clear
        scene.scaleMode = .resizeFill

        let cat = CatNode()
        scene.addChild(cat)
        cat.configureWalkBounds(leftX: 90, rightX: 310, y: windowSize.height / 2)

        let behaviorEngine = MochiBehaviorEngine()
        behaviorEngine.start(with: cat)

        skView.cat = cat
        skView.sceneRef = scene
        skView.behaviorEngine = behaviorEngine

        let speechBubbleController = MochiSpeechBubbleController()
        speechBubbleController.start(cat: cat, behaviorEngine: behaviorEngine)
        print("Cat added")

        skView.presentScene(scene)
        print("Scene presented")

        window.contentView = skView

        window.makeKeyAndOrderFront(nil)

        // Cursor tracking — poll mouse position and update head look.
        Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
            Task { @MainActor in
                let screenPoint = NSEvent.mouseLocation
                let windowPoint = window.convertPoint(fromScreen: screenPoint)
                let viewPoint = skView.convert(windowPoint, from: nil)
                let scenePoint = scene.convertPoint(fromView: viewPoint)
                cat.updateCursorLook(at: scenePoint)
            }
        }

        print("Window shown")
        print("Window size: \(window.frame.size.width) x \(window.frame.size.height)")
        print("Screen size: \(screenFrame.size.width) x \(screenFrame.size.height)")
    }
}
