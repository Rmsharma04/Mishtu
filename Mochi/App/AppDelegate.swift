import AppKit

/// AppKit lifecycle owner for the desktop companion.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let session = MochiCompanionSession()
    private var statusItem: NSStatusItem?
    private var terminationSignalSource: DispatchSourceSignal?

    /// Delivers termination signals independently of main-thread load.
    private let signalQueue = DispatchQueue(label: "com.mochi.desktop.termination-signal")
    private let gracefulTerminationTimeout: TimeInterval = 2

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
    ///
    /// Intercepting it also disables the kernel's default kill, so the graceful
    /// path becomes the *only* way the signal can end the process. The handler
    /// therefore runs on its own queue rather than the main one — a busy or
    /// wedged main thread must never be able to turn a termination signal into an
    /// unkillable, click-stealing overlay — and the signal's default behaviour is
    /// restored if the graceful shutdown does not finish in time.
    private func installTerminationSignalHandler() {
        signal(SIGTERM, SIG_IGN)

        let queue = signalQueue
        let grace = gracefulTerminationTimeout

        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: queue)
        source.setEventHandler {
            DispatchQueue.main.async {
                NSApp.terminate(nil)
            }

            queue.asyncAfter(deadline: .now() + grace) {
                signal(SIGTERM, SIG_DFL)
                raise(SIGTERM)
            }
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
