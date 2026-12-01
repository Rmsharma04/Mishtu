import AppKit
import Combine
import SpriteKit
import SwiftUI

/// Central coordinator for cat state, behaviour, and desktop presentation.
@MainActor
final class CatSceneViewModel: ObservableObject {
    @Published var catWindowFrame: CGRect = CGRect(x: 0, y: 0, width: 80, height: 80)
    @Published var isVisible: Bool = true
    @Published var speechBubbleText: String?
    @Published var speechBubbleVisible: Bool = false

    let behaviourEngine = CatBehaviourEngine()
    private let quoteService = MotivationQuoteService()
    private let cursorService = CursorTrackingService()
    private let sleepService = ScreenSleepService()
    private let audioService = AudioService()
    private let performanceManager = PerformanceManager()

    private var scene: CatScene?
    private var settingsCancellable: AnyCancellable?
    private var isPaused = false

    init() {
        wireEngine()
        wireQuotes()
        wireCursor()
        wireSleep()
        applySettings(SettingsManager.shared.settings)
        observeSettings()
    }

    func attach(scene: CatScene, view: SKView) {
        self.scene = scene
        scene.viewModel = self
        performanceManager.attach(to: view)
        behaviourEngine.start()
        cursorService.start()
        sleepService.start()
        audioService.preload()
    }

    func updateCatFrame(_ frame: CGRect) {
        catWindowFrame = frame
    }

    func behaviourEngineReadyForNext() {
        // Engine schedules its own timer; this hook supports chained actions later.
    }

    func handleCatClick() {
        behaviourEngine.handleClick()
        let settings = SettingsManager.shared.settings
        audioService.play("purr_loop", loop: false, volume: settings.volume, enabled: settings.soundsEnabled)
    }

    func dismissSpeechBubble() {
        speechBubbleVisible = false
    }

    private func wireEngine() {
        behaviourEngine.onActionChosen = { [weak self] action, state in
            guard let self, !self.isPaused else { return }
            self.scene?.perform(action: action, state: state)
            self.performanceManager.update(for: state, isPaused: false)

            let settings = SettingsManager.shared.settings
            if action == .stretch {
                self.audioService.play("stretch", volume: settings.volume, enabled: settings.soundsEnabled)
            }
        }
    }

    private func wireQuotes() {
        quoteService.onQuote = { [weak self] quote in
            self?.showSpeechBubble(quote.text)
        }
    }

    private func wireCursor() {
        cursorService.onCursorMove = { [weak self] point in
            guard let self else { return }
            let catPoint = CGPoint(x: self.catWindowFrame.midX, y: self.catWindowFrame.midY)
            self.behaviourEngine.handleCursor(at: point, catPosition: catPoint)
            self.scene?.lookAtCursor(point)
        }
    }

    private func wireSleep() {
        sleepService.onSleep = { [weak self] in
            self?.isPaused = true
            self?.behaviourEngine.stop()
            self?.scene?.setPaused(true)
            self?.performanceManager.update(for: .idle, isPaused: true)
        }
        sleepService.onWake = { [weak self] in
            self?.isPaused = false
            self?.scene?.setPaused(false)
            self?.behaviourEngine.start()
            self?.performanceManager.update(for: .idle, isPaused: false)
        }
    }

    private func observeSettings() {
        settingsCancellable = SettingsManager.shared.$settings
            .sink { [weak self] settings in
                self?.applySettings(settings)
            }
    }

    private func applySettings(_ settings: AppSettings) {
        isVisible = settings.catVisible
        scene?.updateSettings(scale: settings.catScale, speed: settings.animationSpeed)

        behaviourEngine.configuration = CatBehaviourEngine.Configuration(
            personality: settings.personality,
            timeOfDay: .current(),
            animationSpeed: settings.animationSpeed
        )

        quoteService.start(enabled: settings.motivationQuotesEnabled, intervalMinutes: settings.quoteIntervalMinutes)
        LoginItemManager.setEnabled(settings.launchAtLogin)
    }

    private func showSpeechBubble(_ text: String) {
        speechBubbleText = text
        withAnimation(.easeIn(duration: 0.3)) {
            speechBubbleVisible = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            withAnimation(.easeOut(duration: 0.5)) {
                self?.speechBubbleVisible = false
            }
        }
    }
}
