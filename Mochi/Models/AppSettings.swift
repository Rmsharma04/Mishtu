import Foundation

/// User-configurable app settings persisted via UserDefaults.
struct AppSettings: Equatable, Sendable {
    var motivationQuotesEnabled: Bool
    var quoteIntervalMinutes: Double
    var launchAtLogin: Bool
    var catScale: Double
    var animationSpeed: Double
    var personality: Personality
    var volume: Double
    var soundsEnabled: Bool
    var catVisible: Bool

    static let defaults = AppSettings(
        motivationQuotesEnabled: true,
        quoteIntervalMinutes: 15,
        launchAtLogin: false,
        catScale: 1.0,
        animationSpeed: 1.0,
        personality: .lazy,
        volume: 0.5,
        soundsEnabled: true,
        catVisible: true
    )
}
