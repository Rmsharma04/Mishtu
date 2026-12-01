import AppKit
import SpriteKit
import SwiftUI

/// NSViewRepresentable bridge for SpriteKit with click hit-testing on the cat.
struct CatSpriteView: NSViewRepresentable {
    @ObservedObject var viewModel: CatSceneViewModel

    func makeNSView(context: Context) -> CatSKContainerView {
        let view = CatSKContainerView()
        let scene = CatScene(size: view.bounds.size)
        scene.scaleMode = .resizeFill
        view.presentScene(scene, viewModel: viewModel)
        return view
    }

    func updateNSView(_ nsView: CatSKContainerView, context: Context) {
        nsView.updateSceneSize()
    }
}

/// SKView subclass that forwards clicks to the cat scene.
final class CatSKContainerView: SKView {
    private weak var catScene: CatScene?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        allowsTransparency = true
        ignoresSiblingOrder = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func presentScene(_ scene: CatScene, viewModel: CatSceneViewModel) {
        catScene = scene
        presentScene(scene)
        viewModel.attach(scene: scene, view: self)
    }

    func updateSceneSize() {
        catScene?.size = bounds.size
    }

    override func mouseDown(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        catScene?.handleClick(at: location)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let scene = catScene,
              let catNode = scene.children.first(where: { $0 is ProceduralCatNode }) as? ProceduralCatNode else {
            return nil
        }
        let location = convert(point, from: superview)
        let scenePoint = convert(location, to: scene)
        let local = scene.convert(scenePoint, to: catNode)
        if catNode.hitBounds.contains(local) {
            return self
        }
        return nil
    }
}
