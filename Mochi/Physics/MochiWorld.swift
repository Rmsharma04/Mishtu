import CoreGraphics
import Foundation

/// Horizontal walk limits and floor line for one surface. Physics consumes this;
/// it never sees screens, docks, or windows.
struct MochiMovementConstraints: Equatable {
    let minX: CGFloat
    let maxX: CGFloat
    /// Scene Y of the floor line (feet contact).
    let groundY: CGFloat

    var width: CGFloat { maxX - minX }
}

/// How far Mishtu's drawn body extends past the feet origin, plus a safety margin.
///
/// Walkable feet limits are the surface edges inset by `inset`. Values come from
/// measured render bounds so a sprite resize or scale change updates the walls
/// automatically — nothing here is tied to a particular artwork size.
struct MochiCharacterClearance: Equatable {
    /// Positive distance from the feet origin to the farther left/right drawn edge.
    /// The larger of the two sides is used so either facing stays fully on-screen.
    let halfWidth: CGFloat
    /// Extra gap between the body and the surface edge, in points.
    let margin: CGFloat

    /// Default edge gap (within the requested 5–10 pt band).
    static let defaultMargin: CGFloat = 8

    /// Feet-position inset applied on each side of the surface.
    var inset: CGFloat { halfWidth + margin }

    static func fromBodyExtents(
        left: CGFloat,
        right: CGFloat,
        margin: CGFloat = defaultMargin
    ) -> MochiCharacterClearance {
        MochiCharacterClearance(
            halfWidth: max(0, max(left, right)),
            margin: max(0, margin)
        )
    }

    static func fromBodyWidth(
        _ width: CGFloat,
        margin: CGFloat = defaultMargin
    ) -> MochiCharacterClearance {
        MochiCharacterClearance(halfWidth: max(0, width) / 2, margin: max(0, margin))
    }
}

/// One walkable horizontal surface in the world.
///
/// v1 uses a single desktop floor. Later entries can represent other monitors,
/// window title bars, shelves, etc. without changing the physics API — Physics
/// only ever sees `MochiMovementConstraints` from `movementConstraints(forFeetAt:)`.
///
/// Surface `minX`/`maxX` are the **visible floor edges**. Character clearance is
/// applied on top when producing walkable feet bounds.
struct MochiWalkableSurface: Equatable, Identifiable {
    let id: String
    let groundY: CGFloat
    let minX: CGFloat
    let maxX: CGFloat

    var edgeConstraints: MochiMovementConstraints {
        MochiMovementConstraints(minX: minX, maxX: maxX, groundY: groundY)
    }
}

/// Environment owned separately from movement and behavior.
///
/// Physics queries this object for bounds and ground. Screen geometry, Dock
/// insets, and (later) multi-monitor / window surfaces are assembled here so
/// the physics controller stays free of AppKit and layout knowledge.
final class MochiWorld {
    private(set) var surfaces: [MochiWalkableSurface]
    private(set) var activeSurfaceID: String
    private(set) var characterClearance: MochiCharacterClearance

    init(
        surfaces: [MochiWalkableSurface],
        activeSurfaceID: String,
        characterClearance: MochiCharacterClearance
    ) {
        precondition(!surfaces.isEmpty, "MochiWorld requires at least one surface")
        precondition(
            surfaces.contains(where: { $0.id == activeSurfaceID }),
            "activeSurfaceID must match a surface"
        )
        self.surfaces = surfaces
        self.activeSurfaceID = activeSurfaceID
        self.characterClearance = characterClearance
    }

    var activeSurface: MochiWalkableSurface {
        surfaces.first(where: { $0.id == activeSurfaceID }) ?? surfaces[0]
    }

    /// Walkable span for the **feet origin**, inset so the full body stays visible.
    var walkableBounds: MochiMovementConstraints {
        let surface = activeSurface
        let inset = characterClearance.inset
        let minX = surface.minX + inset
        let maxX = surface.maxX - inset
        // Degenerate surfaces collapse to the midpoint rather than inverting.
        if minX <= maxX {
            return MochiMovementConstraints(minX: minX, maxX: maxX, groundY: surface.groundY)
        }
        let mid = (surface.minX + surface.maxX) / 2
        return MochiMovementConstraints(minX: mid, maxX: mid, groundY: surface.groundY)
    }

    /// Constraints Physics should apply for feet at `position`.
    ///
    /// v1 always returns the active surface. A future version can pick the
    /// surface under the feet, or the nearest ledge, without Physics changing.
    func movementConstraints(forFeetAt position: CGPoint) -> MochiMovementConstraints {
        _ = position
        return walkableBounds
    }

    /// Refresh clearance when the rendered body size changes (scale, sprite swap).
    func updateCharacterClearance(_ clearance: MochiCharacterClearance) {
        characterClearance = clearance
    }

    /// Builds the default single-monitor desktop floor from the Dock-aware ground.
    ///
    /// The surface spans the full scene width. Walk limits come from
    /// `characterClearance`, not a hardcoded horizontal padding.
    static func desktopCompanion(
        sceneSize: CGSize,
        screenFrame: CGRect,
        visibleFrame: CGRect,
        characterClearance: MochiCharacterClearance
    ) -> MochiWorld {
        let ground = MochiGround.bottomOfScreen(
            sceneSize: sceneSize,
            screenFrame: screenFrame,
            visibleFrame: visibleFrame,
            horizontalPadding: 0
        )
        let surface = MochiWalkableSurface(
            id: "primary-desktop",
            groundY: ground.groundY,
            minX: ground.walkLeftX,
            maxX: ground.walkRightX
        )
        return MochiWorld(
            surfaces: [surface],
            activeSurfaceID: surface.id,
            characterClearance: characterClearance
        )
    }
}
