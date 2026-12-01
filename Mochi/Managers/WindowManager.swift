import AppKit
import Combine

/// Owns the transparent desktop companion window spanning the bottom of the screen.
@MainActor
final class WindowManager: ObservableObject {
    private var companionWindow: DesktopCompanionWindow?
    private var cancellables = Set<AnyCancellable>()

    weak var catViewModel: CatSceneViewModel?

    func setup(with viewModel: CatSceneViewModel) {
        catViewModel = viewModel

        guard companionWindow == nil else { return }
        let window = DesktopCompanionWindow(viewModel: viewModel)
        companionWindow = window
        repositionWindow(window)
        window.orderFrontRegardless()

        viewModel.$isVisible
            .sink { [weak window] visible in
                if visible {
                    window?.orderFrontRegardless()
                } else {
                    window?.orderOut(nil)
                }
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self, weak window] _ in
                guard let self, let window else { return }
                self.repositionWindow(window)
            }
            .store(in: &cancellables)
    }

    private func repositionWindow(_ window: NSWindow) {
        guard let screen = NSScreen.main else { return }
        let height: CGFloat = 180
        let frame = CGRect(
            x: screen.frame.minX,
            y: screen.visibleFrame.minY,
            width: screen.frame.width,
            height: height
        )
        window.setFrame(frame, display: true)
    }
}
