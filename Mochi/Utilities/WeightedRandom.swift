import Foundation

/// Picks items from a weighted distribution.
struct WeightedRandom {
    /// Returns a key chosen by weight. Keys with weight <= 0 are ignored.
    static func pick<T: Hashable>(from weights: [T: Double]) -> T? {
        let valid = weights.filter { $0.value > 0 }
        guard !valid.isEmpty else { return nil }

        let total = valid.values.reduce(0, +)
        guard total > 0 else { return valid.keys.randomElement() }

        var roll = Double.random(in: 0..<total)
        for (key, weight) in valid {
            roll -= weight
            if roll <= 0 { return key }
        }
        return valid.keys.first
    }
}
