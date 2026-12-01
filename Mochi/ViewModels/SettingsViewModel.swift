import SwiftUI

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var settings: AppSettings

    init(settingsManager: SettingsManager = .shared) {
        settings = settingsManager.settings
    }

    func bind(to settingsManager: SettingsManager) {
        settings = settingsManager.settings
    }

    func update(_ transform: (inout AppSettings) -> Void) {
        SettingsManager.shared.update(transform)
        settings = SettingsManager.shared.settings
    }

    func resetPersonality() {
        SettingsManager.shared.resetPersonality()
        settings = SettingsManager.shared.settings
    }
}
