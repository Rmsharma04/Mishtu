import AppKit
import SpriteKit

/// Configuration for a horizontal sprite-sheet animation.
struct MochiSpriteSheetConfig {
    let resourceName: String
    let resourceSubdirectories: [String?]
    let framesPerSecond: Double

    init(
        resourceName: String,
        resourceSubdirectories: [String?] = ["Sprites", "Resources/Sprites", nil],
        framesPerSecond: Double = 8
    ) {
        self.resourceName = resourceName
        self.resourceSubdirectories = resourceSubdirectories
        self.framesPerSecond = framesPerSecond
    }
}

/// Loads and plays a looping horizontal sprite sheet on an `SKSpriteNode`.
/// Reusable for any future Mochi behavior state that adopts sprite animation.
final class MochiSpriteSheetPlayer {
    static let animationKey = "mochiSpriteSheet"

    private let config: MochiSpriteSheetConfig
    private(set) var spriteNode: SKSpriteNode?
    private var textures: [SKTexture] = []
    private var framePixelSize = CGSize.zero
    private var displayScale: CGFloat = 1

    init(config: MochiSpriteSheetConfig) {
        self.config = config
    }

    var isReady: Bool { !textures.isEmpty }

    /// Loads the sprite sheet from the app bundle. Returns `false` when missing or invalid.
    @discardableResult
    func load() -> Bool {
        if isReady { return true }

        guard let image = Self.loadImage(named: config.resourceName, subdirectories: config.resourceSubdirectories),
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return false
        }

        let pixelWidth = cgImage.width
        let pixelHeight = cgImage.height
        guard pixelWidth > 0, pixelHeight > 0 else { return false }

        let frameSide = pixelHeight
        let frameCount = pixelWidth / pixelHeight
        guard frameCount > 0 else { return false }

        let baseTexture = SKTexture(image: image)
        baseTexture.filteringMode = .linear
        _ = baseTexture.size()

        let totalWidth = CGFloat(pixelWidth)
        let side = CGFloat(frameSide)

        var frames: [SKTexture] = []
        frames.reserveCapacity(frameCount)

        for index in 0..<frameCount {
            let rect = CGRect(
                x: side * CGFloat(index) / totalWidth,
                y: 0,
                width: side / totalWidth,
                height: 1
            )
            let texture = SKTexture(rect: rect, in: baseTexture)
            texture.filteringMode = .linear
            _ = texture.size()
            frames.append(texture)
        }

        textures = frames
        framePixelSize = CGSize(width: frameSide, height: frameSide)
        return true
    }

    /// Attaches (or reuses) the sprite node on `parent`.
    @discardableResult
    func attach(to parent: SKNode, position: CGPoint, zPosition: CGFloat, targetHeight: CGFloat) -> SKSpriteNode? {
        guard load(), let firstTexture = textures.first else { return nil }

        let node: SKSpriteNode
        if let existing = spriteNode {
            node = existing
        } else {
            node = SKSpriteNode(texture: firstTexture)
            node.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            parent.addChild(node)
            spriteNode = node
        }

        node.position = position
        node.zPosition = zPosition
        node.isHidden = false

        displayScale = targetHeight / max(framePixelSize.height, 1)
        node.setScale(displayScale)
        return node
    }

    func play() {
        guard let node = spriteNode, !textures.isEmpty else { return }
        node.removeAction(forKey: Self.animationKey)

        let frameTime = 1.0 / config.framesPerSecond
        let animation = SKAction.animate(with: textures, timePerFrame: frameTime)
        node.run(SKAction.repeatForever(animation), withKey: Self.animationKey)
    }

    func stop() {
        spriteNode?.removeAction(forKey: Self.animationKey)
    }

    func setHidden(_ hidden: Bool) {
        spriteNode?.isHidden = hidden
    }

    func applyFacing(_ direction: MochiFacingDirection) {
        guard let node = spriteNode else { return }
        let magnitude = abs(displayScale)
        node.xScale = direction == .right ? magnitude : -magnitude
        node.yScale = magnitude
    }

    func applyHeadRotation(_ angle: CGFloat) {
        spriteNode?.zRotation = angle
    }

    // MARK: - Loading helpers

    private static func loadImage(named name: String, subdirectories: [String?]) -> NSImage? {
        for subdirectory in subdirectories {
            if let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: subdirectory),
               let image = NSImage(contentsOf: url) {
                return image
            }
        }
        return nil
    }
}
