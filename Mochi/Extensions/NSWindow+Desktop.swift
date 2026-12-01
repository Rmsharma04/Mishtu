import AppKit

extension NSWindow {
    /// Positions a borderless companion window on the desktop layer.
    func configureAsDesktopCompanion() {
        styleMask = [.borderless]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // Desktop icon layer — keeps the cat above wallpaper, below normal windows.
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)))
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        isReleasedWhenClosed = false
    }
}

extension NSScreen {
    /// Visible frame where the cat walks (above dock, below menu bar).
    var catWalkableFrame: CGRect {
        visibleFrame.insetBy(dx: 80, dy: 0)
    }
}
