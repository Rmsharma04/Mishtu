import AppKit
import SwiftUI

/// Menu bar status item and quick actions.
@MainActor
final class MenuBarController: ObservableObject {
    private var statusItem: NSStatusItem?
    private let windowManager = WindowManager()
    private let catViewModel = CatSceneViewModel()

    func setup() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "cat.fill", accessibilityDescription: "Mochi")
        }

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Show/Hide Mochi", action: #selector(toggleVisibility), keyEquivalent: "h"))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit Mochi", action: #selector(quit), keyEquivalent: "q"))

        menu.items.forEach { $0.target = self }
        item.menu = menu
        statusItem = item

        windowManager.setup(with: catViewModel)
    }

    @objc private func openSettings() {
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func toggleVisibility() {
        SettingsManager.shared.update { $0.catVisible.toggle() }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
