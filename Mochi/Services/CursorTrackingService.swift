import AppKit

/// Tracks global cursor position when accessibility permission is granted.
final class CursorTrackingService {
    var onCursorMove: ((CGPoint) -> Void)?

    private var monitor: Any?
    private let throttle = Throttle(interval: 0.1)

    var isAuthorized: Bool {
        AXIsProcessTrusted()
    }

    func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged, .rightMouseDragged]) { [weak self] _ in
            guard let self, self.throttle.shouldFire() else { return }
            self.onCursorMove?(NSEvent.mouseLocation)
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }

    deinit {
        stop()
    }
}
