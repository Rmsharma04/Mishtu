import Foundation
import Combine

/// Persists and publishes user settings.
@MainActor
final class SettingsManager: ObservableObject {
    static let shared = SettingsManager()

    @Published private(set) var settings: AppSettings

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        // Assign personality once per install.
        if !defaults.bool(forKey: SettingsKeys.personalityAssigned) {
            let personality = Personality.random()
            defaults.set(personality.rawValue, forKey: SettingsKeys.personality)
            defaults.set(true, forKey: SettingsKeys.personalityAssigned)
        }

        self.settings = Self.loadSettings(from: defaults)
    }

    func update(_ transform: (inout AppSettings) -> Void) {
        var next = settings
        transform(&next)
        settings = next
        persist(next)
    }

    func resetPersonality() {
        let personality = Personality.random()
        update { $0.personality = personality }
    }

    private func persist(_ settings: AppSettings) {
        defaults.set(settings.motivationQuotesEnabled, forKey: SettingsKeys.motivationQuotesEnabled)
        defaults.set(settings.quoteIntervalMinutes, forKey: SettingsKeys.quoteIntervalMinutes)
        defaults.set(settings.launchAtLogin, forKey: SettingsKeys.launchAtLogin)
        defaults.set(settings.catScale, forKey: SettingsKeys.catScale)
        defaults.set(settings.animationSpeed, forKey: SettingsKeys.animationSpeed)
        defaults.set(settings.personality.rawValue, forKey: SettingsKeys.personality)
        defaults.set(settings.volume, forKey: SettingsKeys.volume)
        defaults.set(settings.soundsEnabled, forKey: SettingsKeys.soundsEnabled)
        defaults.set(settings.catVisible, forKey: SettingsKeys.catVisible)
    }

    private static func loadSettings(from defaults: UserDefaults) -> AppSettings {
        let personalityRaw = defaults.string(forKey: SettingsKeys.personality) ?? Personality.lazy.rawValue
        let personality = Personality(rawValue: personalityRaw) ?? .lazy

        return AppSettings(
            motivationQuotesEnabled: defaults.object(forKey: SettingsKeys.motivationQuotesEnabled) as? Bool ?? true,
            quoteIntervalMinutes: defaults.object(forKey: SettingsKeys.quoteIntervalMinutes) as? Double ?? 15,
            launchAtLogin: defaults.bool(forKey: SettingsKeys.launchAtLogin),
            catScale: defaults.object(forKey: SettingsKeys.catScale) as? Double ?? 1.0,
            animationSpeed: defaults.object(forKey: SettingsKeys.animationSpeed) as? Double ?? 1.0,
            personality: personality,
            volume: defaults.object(forKey: SettingsKeys.volume) as? Double ?? 0.5,
            soundsEnabled: defaults.object(forKey: SettingsKeys.soundsEnabled) as? Bool ?? true,
            catVisible: defaults.object(forKey: SettingsKeys.catVisible) as? Bool ?? true
        )
    }
}
