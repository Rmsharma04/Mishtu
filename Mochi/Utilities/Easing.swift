import Foundation

/// Common easing curves for natural movement.
enum Easing {
    static func easeInOut(_ t: Double) -> Double {
        t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
    }

    static func easeOut(_ t: Double) -> Double {
        1 - pow(1 - t, 3)
    }

    static func easeIn(_ t: Double) -> Double {
        t * t * t
    }

    static func lerp(_ a: CGFloat, _ b: CGFloat, t: CGFloat) -> CGFloat {
        a + (b - a) * t
    }
}
