import Foundation

/// Future-ready abstraction for multiple companion creatures.
protocol CompanionCreature: AnyObject {
    var creatureID: String { get }
    var displayName: String { get }
}

/// Future-ready theme and seasonal outfit hooks.
protocol ThemeProvider {
    func accentColorName() -> String
}
