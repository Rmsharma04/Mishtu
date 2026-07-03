import Foundation
import SpriteKit

// MARK: - Quote provider

/// Supplies motivational text for speech bubbles. Swap implementations to use a larger quote library later.
protocol MochiQuoteProviding: AnyObject {
    func nextQuote() -> String
}

/// Built-in starter quotes for the desktop companion test harness.
final class BuiltInMochiQuoteProvider: MochiQuoteProviding {
    static let defaultQuotes: [String] = [
        "You've got this. 🌱",
        "Drink some water.",
        "One step at a time.",
        "You're doing great.",
        "Take a deep breath.",
        "Keep going.",
        "Progress beats perfection.",
        "You made it this far.",
        "Tiny steps matter.",
        "You're stronger than you think."
    ]

    private let quotes: [String]
    private var lastQuote: String?

    init(quotes: [String] = BuiltInMochiQuoteProvider.defaultQuotes) {
        self.quotes = quotes
    }

    func nextQuote() -> String {
        var candidates = quotes
        if let lastQuote, candidates.count > 1 {
            candidates.removeAll { $0 == lastQuote }
        }
        let quote = candidates.randomElement() ?? quotes[0]
        lastQuote = quote
        return quote
    }
}

// MARK: - Scheduler

/// Fires a speech bubble every 15 minutes when Mochi is idle or sitting.
@MainActor
final class MochiSpeechBubbleController {
    private static var activeInstance: MochiSpeechBubbleController?

    private weak var cat: CatNode?
    private weak var behaviorEngine: MochiBehaviorEngine?
    private let quoteProvider: MochiQuoteProviding

    private var intervalTimer: Timer?
    private var isShowing = false
    private var quoteDue = false

    private let interval: TimeInterval = 15 * 60

    init(quoteProvider: MochiQuoteProviding = BuiltInMochiQuoteProvider()) {
        self.quoteProvider = quoteProvider
    }

    func start(cat: CatNode, behaviorEngine: MochiBehaviorEngine) {
        Self.activeInstance = self
        self.cat = cat
        self.behaviorEngine = behaviorEngine

        behaviorEngine.onStateDidChange = { [weak self] state in
            self?.handleStateChange(state)
        }

        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.quoteTimerFired()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        intervalTimer = timer
    }

    func stop() {
        intervalTimer?.invalidate()
        intervalTimer = nil
        if Self.activeInstance === self {
            Self.activeInstance = nil
        }
    }

    deinit {
        intervalTimer?.invalidate()
    }

    private func quoteTimerFired() {
        quoteDue = true
        tryShowQuote()
    }

    private func handleStateChange(_ state: MochiBehaviorState) {
        guard quoteDue else { return }
        tryShowQuote()
    }

    private func tryShowQuote() {
        guard quoteDue, !isShowing else { return }
        guard let behaviorEngine, let cat else { return }
        guard behaviorEngine.currentState.isSpeechBubbleEligible else { return }
        guard !cat.isPettingActive else { return }

        quoteDue = false
        isShowing = true

        let text = quoteProvider.nextQuote()

        cat.showSpeechBubble(text: text) { [weak self] in
            self?.isShowing = false
            self?.tryShowQuote()
        }
    }
}

// MARK: - Visual node

/// Rounded speech bubble with tail, shadow, and timed fade animation.
final class SpeechBubbleNode: SKNode {
    static let fadeInDuration: TimeInterval = 0.3
    static let displayDuration: TimeInterval = 8.0
    static let fadeOutDuration: TimeInterval = 0.3

    private static let textBrown = SKColor(red: 0.45, green: 0.28, blue: 0.18, alpha: 1)
    private static let bubbleWhite = SKColor(white: 1.0, alpha: 0.96)

    func present(text: String, completion: @escaping () -> Void) {
        let metrics = Self.measure(text: text)
        buildVisuals(text: text, metrics: metrics)

        alpha = 0
        run(SKAction.sequence([
            SKAction.fadeIn(withDuration: Self.fadeInDuration),
            SKAction.wait(forDuration: Self.displayDuration),
            SKAction.fadeOut(withDuration: Self.fadeOutDuration),
            SKAction.run { completion() }
        ]))
    }

    private func buildVisuals(text: String, metrics: TextMetrics) {
        let bodyWidth = metrics.width
        let bodyHeight = metrics.height
        let cornerRadius: CGFloat = 12
        let tailHeight: CGFloat = 8
        let tailHalfWidth: CGFloat = 7

        let shadow = SKShapeNode(path: Self.bubbleBodyPath(
            width: bodyWidth,
            height: bodyHeight,
            cornerRadius: cornerRadius
        ))
        shadow.fillColor = SKColor.black.withAlphaComponent(0.12)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 2, y: tailHeight - 3)
        shadow.zPosition = 0
        addChild(shadow)

        let background = SKShapeNode(path: Self.bubbleBodyPath(
            width: bodyWidth,
            height: bodyHeight,
            cornerRadius: cornerRadius
        ))
        background.fillColor = Self.bubbleWhite
        background.strokeColor = SKColor.black.withAlphaComponent(0.06)
        background.lineWidth = 0.8
        background.position = CGPoint(x: 0, y: tailHeight)
        background.zPosition = 1
        addChild(background)

        let tail = SKShapeNode(path: Self.tailPath(halfWidth: tailHalfWidth, height: tailHeight))
        tail.fillColor = Self.bubbleWhite
        tail.strokeColor = .clear
        tail.zPosition = 1
        addChild(tail)

        let label = SKLabelNode(fontNamed: "HelveticaNeue-Medium")
        label.text = text
        label.fontSize = 13
        label.fontColor = Self.textBrown
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        label.position = CGPoint(x: 0, y: tailHeight + bodyHeight / 2)
        label.zPosition = 2
        addChild(label)
    }

    private struct TextMetrics {
        let width: CGFloat
        let height: CGFloat
    }

    private static func measure(text: String) -> TextMetrics {
        let font = NSFont.systemFont(ofSize: 13, weight: .medium)
        let maxWidth: CGFloat = 200
        let paddingX: CGFloat = 28
        let paddingY: CGFloat = 20
        let rect = (text as NSString).boundingRect(
            with: CGSize(width: maxWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font]
        )
        return TextMetrics(
            width: max(ceil(rect.width) + paddingX, 88),
            height: max(ceil(rect.height) + paddingY, 36)
        )
    }

    private static func bubbleBodyPath(width: CGFloat, height: CGFloat, cornerRadius: CGFloat) -> CGPath {
        CGRect(
            x: -width / 2,
            y: 0,
            width: width,
            height: height
        ).cgPath(roundedRectCorners: cornerRadius)
    }

    private static func tailPath(halfWidth: CGFloat, height: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -halfWidth, y: height))
        path.addLine(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: halfWidth, y: height))
        path.closeSubpath()
        return path
    }
}

private extension CGRect {
    func cgPath(roundedRectCorners radius: CGFloat) -> CGPath {
        CGPath(roundedRect: self, cornerWidth: radius, cornerHeight: radius, transform: nil)
    }
}
