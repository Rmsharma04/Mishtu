import AppKit

/// AppKit lifecycle owner for the desktop companion.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let session = MochiCompanionSession()
    private var statusItem: NSStatusItem?
    private var terminationSignalSource: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        retireOtherInstances()
        installTerminationSignalHandler()
        installStatusItem()
        session.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        session.shutDown()

        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
        }
        statusItem = nil

        terminationSignalSource?.cancel()
        terminationSignalSource = nil
    }

    /// Closing the overlay should end the process rather than leave an invisible
    /// accessory app behind.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    // MARK: - Lifecycle plumbing

    /// Mochi is an `LSUIElement` app, so it has no Dock icon and no entry in the
    /// app switcher. An instance left over from an earlier launch is therefore
    /// invisible while still floating above every window and swallowing clicks on
    /// the cat. Ask any such instance to quit before putting a new cat on screen.
    private func retireOtherInstances() {
        let current = NSRunningApplication.current
        let stale = NSWorkspace.shared.runningApplications.filter {
            $0.bundleIdentifier == current.bundleIdentifier
                && $0.processIdentifier != current.processIdentifier
        }

        for instance in stale {
            // Requests a normal quit, so the other instance runs its own
            // applicationWillTerminate and closes its window properly.
            instance.terminate()
            print("Asked stale Mochi instance \(instance.processIdentifier) to quit")
        }
    }

    /// `SIGTERM` otherwise kills the process outright and skips
    /// `applicationWillTerminate`, leaving the teardown above unrun.
    private func installTerminationSignalHandler() {
        signal(SIGTERM, SIG_IGN)

        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler {
            NSApp.terminate(nil)
        }
        source.resume()
        terminationSignalSource = source
    }

    /// A menu bar item is the only way to quit an app that has no Dock icon and
    /// no windows the user can close.
    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(
            systemSymbolName: "cat.fill",
            accessibilityDescription: "Mochi"
        )

        let menu = NSMenu()
        let quitItem = NSMenuItem(
            title: "Quit Mochi",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        statusItem = item
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
