import CoreGraphics

extension CGFloat {
    func clamped(to range: ClosedRange<CGFloat>) -> CGFloat {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }

    /// Linear interpolation toward `target` by fraction `t` (0...1).
    func interpolated(toward target: CGFloat, amount t: CGFloat) -> CGFloat {
        self + (target - self) * t
    }
}

extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
