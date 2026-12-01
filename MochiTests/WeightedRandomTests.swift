import Foundation

struct WeightedRandomTests {

    static func run() {
        var counts: [String: Int] = ["a": 0, "b": 0]
        for _ in 0..<1000 {
            if let pick = WeightedRandom.pick(from: ["a": 90, "b": 10]) {
                counts[pick, default: 0] += 1
            }
        }
        assert(counts["a"]! > counts["b"]!)
    }
}
