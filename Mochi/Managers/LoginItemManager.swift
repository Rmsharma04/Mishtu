import Foundation
import ServiceManagement

/// Registers or removes the app from macOS login items.
enum LoginItemManager {
    @MainActor
    static func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Mochi login item error: \(error.localizedDescription)")
        }
    }
}
