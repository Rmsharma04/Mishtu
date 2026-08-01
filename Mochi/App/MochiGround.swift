import CoreGraphics

/// Single source of truth for where Mochi stands on the desktop.
///
/// `groundY` is the scene Y of the floor line itself. `CatNode` plants its feet
/// exactly on that line, so callers never need to know how tall Mochi is.
struct MochiGround {
    let groundY: CGFloat
    let walkLeftX: CGFloat
    let walkRightX: CGFloat

    /// Scene Y of the floor line. `visibleFrame.minY` is the top of a bottom Dock.
    /// A side Dock leaves this at the physical bottom of the display.
    static func floorY(screenFrame: CGRect, visibleFrame: CGRect) -> CGFloat {
        max(0, visibleFrame.minY - screenFrame.minY)
    }

    /// Places Mochi on the floor with horizontal walk bounds inset from the edges.
    static func bottomOfScreen(
        sceneSize: CGSize,
        screenFrame: CGRect,
        visibleFrame: CGRect,
        horizontalPadding: CGFloat = 90
    ) -> MochiGround {
        MochiGround(
            groundY: floorY(screenFrame: screenFrame, visibleFrame: visibleFrame),
            walkLeftX: horizontalPadding,
            walkRightX: sceneSize.width - horizontalPadding
        )
    }
}
