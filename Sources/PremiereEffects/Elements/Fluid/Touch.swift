import CoreGraphics
import simd

/// A tap or swipe in unit coordinates. SwiftUI may update a view many times for one touch,
/// so scripts compare touches to act on each one once.
struct Touch: Equatable {
    let count: Int
    let point: SIMD2<Float>
    /// Missing for a tap.
    let direction: SIMD2<Float>?
}

enum Swipe {
    /// The direction of a swipe, or nothing when the finger barely moved.
    static func aim(from translation: CGSize) -> SIMD2<Float>? {
        let swipe = SIMD2(Float(translation.width), Float(translation.height))
        let distance = length(swipe)
        return distance < 16 ? nil : swipe / distance
    }
}
