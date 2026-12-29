import simd

/// The tip of an incense stick, and the finger that disturbs the air around it.
struct SmolderingStick: FluidScript {
    static let look = FluidLook.silk

    /// The tip in unit coordinates of the view.
    var tip = SIMD2<Float>(0.5, 0.86)
    /// The wind from -1, a steady draft to the left, to 1.
    var breeze: Float = 0
    var finger: SIMD2<Float>? {
        didSet {
            // The next touch may land before the smoke moves again.
            if finger == nil { lastFinger = nil }
        }
    }
    let isResting = false
    private var lastFinger: SIMD2<Float>?

    mutating func advance(dt: Float) -> FluidSource {
        let ember = SIMD3(tip, 0)
        var source = FluidSource()
        source.thread = ember
        source.fragments = [
            FluidSource.Fragment(from: ember, to: ember - SIMD3(0, 0.45 * dt, 0), radius: 0.02)
        ]
        source.breeze = SIMD2(0.24 * min(max(breeze, -1), 1), 0)
        // A hand moves the air but adds no warmth.
        source.fuel = 0
        if let finger, let lastFinger, finger != lastFinger {
            source.from = SIMD3(lastFinger, 0)
            source.to = SIMD3(finger, 0)
            source.radius = 0.07
            source.strength = 0.5
        }
        lastFinger = finger
        return source
    }
}
