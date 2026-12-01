import AppKit
import SwiftUI

/// Borderless transparent window hosting the cat on the desktop layer.
final class DesktopCompanionWindow: NSWindow {
    init(viewModel: CatSceneViewModel) {
        let initialSize = NSSize(width: 800, height: 180)
        super.init(
            contentRect: NSRect(origin: .zero, size: initialSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        configureAsDesktopCompanion()
        contentView = PassThroughHostingView(rootView: CatDesktopView(viewModel: viewModel))
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
