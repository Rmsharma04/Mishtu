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
    /// Point size of one trimmed frame, i.e. of the drawn character itself.
    /// Texture points track the image's DPI, so this is not the pixel count.
    private var characterPointSize = CGSize.zero
    private var displayScale: CGFloat = 1

    init(config: MochiSpriteSheetConfig) {
        self.config = config
    }

    var isReady: Bool { !textures.isEmpty }

    /// Trimmed frame size in texture points after a successful `load()`.
    var loadedCharacterPointSize: CGSize? {
        guard characterPointSize.width > 0, characterPointSize.height > 0 else { return nil }
        return characterPointSize
    }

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

        // Artwork rarely fills its frame. Trimming the transparent rows below the
        // character makes the sprite's bottom edge coincide with its feet, so the
        // node's position can be the ground contact point. Rows are trimmed as a
        // union across all frames, never per frame, so vertical motion that is
        // part of the animation survives.
        let opaqueRows = Self.opaqueRowSpan(in: cgImage) ?? 0..<frameSide
        let rowsBelowCharacter = frameSide - opaqueRows.upperBound

        let baseTexture = SKTexture(image: image)
        baseTexture.filteringMode = .linear
        _ = baseTexture.size()

        let totalWidth = CGFloat(pixelWidth)
        let side = CGFloat(frameSide)

        var frames: [SKTexture] = []
        frames.reserveCapacity(frameCount)

        for index in 0..<frameCount {
            // Width is left untrimmed so horizontal centring is unaffected.
            let rect = CGRect(
                x: side * CGFloat(index) / totalWidth,
                y: CGFloat(rowsBelowCharacter) / side,
                width: side / totalWidth,
                height: CGFloat(opaqueRows.count) / side
            )
            let texture = SKTexture(rect: rect, in: baseTexture)
            texture.filteringMode = .linear
            _ = texture.size()
            frames.append(texture)
        }

        textures = frames
        characterPointSize = frames.first?.size() ?? .zero
        return true
    }

    /// Attaches (or reuses) the sprite node on `parent`.
    ///
    /// The node is anchored at its bottom edge, so `position` is where the
    /// character's feet land. `characterHeight` is the drawn height of the cat in
    /// points, measured after trimming, so it stays stable if the artwork's
    /// padding or DPI changes.
    @discardableResult
    func attach(to parent: SKNode, position: CGPoint, zPosition: CGFloat, characterHeight: CGFloat) -> SKSpriteNode? {
        guard load(), let firstTexture = textures.first else { return nil }

        let node: SKSpriteNode
        if let existing = spriteNode {
            node = existing
        } else {
            node = SKSpriteNode(texture: firstTexture)
            parent.addChild(node)
            spriteNode = node
        }

        node.anchorPoint = CGPoint(x: 0.5, y: 0)
        node.position = position
        node.zPosition = zPosition
        node.isHidden = false

        displayScale = characterHeight / max(characterPointSize.height, 1)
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

    /// Rows of `cgImage`, measured from the top, that contain any non-transparent
    /// pixel. Returns `nil` for a fully transparent image.
    private static func opaqueRowSpan(in cgImage: CGImage, alphaThreshold: UInt8 = 8) -> Range<Int>? {
        let width = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0 else { return nil }

        // Redraw into a known RGBA8 layout so the source's own format can't
        // change where the alpha byte sits. Row 0 of the buffer is the top row.
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        let redrawn = pixels.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(
                data: raw.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard redrawn else { return nil }

        var firstOpaque: Int?
        var lastOpaque: Int?
        for row in 0..<height {
            let rowStart = row * bytesPerRow
            var alphaIndex = rowStart + 3
            var isOpaque = false
            while alphaIndex < rowStart + bytesPerRow {
                if pixels[alphaIndex] > alphaThreshold {
                    isOpaque = true
                    break
                }
                alphaIndex += 4
            }
            if isOpaque {
                if firstOpaque == nil { firstOpaque = row }
                lastOpaque = row
            }
        }

        guard let firstOpaque, let lastOpaque else { return nil }
        return firstOpaque..<(lastOpaque + 1)
    }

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
