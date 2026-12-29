import Foundation
import simd

/// A burning ball that chases a target, in unit coordinates of the view.
struct Emitter {
    private(set) var position = SIMD2<Float>(0.5, 0.5)
    private(set) var previous = SIMD2<Float>(0.5, 0.5)
    private(set) var isBurning = false

    mutating func follow(_ target: SIMD2<Float>?, dt: Float) {
        guard let target else {
            previous = position
            isBurning = false
            return
        }
        // A new touch lights the ball in place instead of dragging it across the view.
        if !isBurning { position = target }
        previous = position
        position += (target - position) * (1 - exp(-14 * dt))
        isBurning = true
    }

    /// A looping swing for demos.
    static func swing(at time: Float) -> SIMD2<Float> {
        SIMD2(0.5 + 0.33 * sin(1.9 * time), 0.5 + 0.27 * sin(2.7 * time + 0.9))
    }
}

/// Drives the fire from a finger, or from the demo swing while nobody touches it.
struct SwingingBall: FluidScript {
    static let look = FluidLook.azure

    var target: SIMD2<Float>?
    var autoplay = false
    /// Smoke has thinned out completely by this time after the fire goes out.
    private static let clearTime: Float = 14
    /// How long nothing has burned. A new ball has no smoke to wait for.
    private var quiet = Self.clearTime
    var isResting: Bool { target == nil && !autoplay && quiet >= Self.clearTime }
    private var emitter = Emitter()
    private var time: Float = 0
    private var demoTime: Float = 0

    mutating func advance(dt: Float) -> FluidSource {
        // Sway in depth so that the trail loops around itself.
        func depth(_ time: Float) -> Float { 0.13 * sin(2.3 * time) }
        time += dt
        if target == nil && autoplay { demoTime += dt }
        emitter.follow(target ?? (autoplay ? Emitter.swing(at: demoTime) : nil), dt: dt)
        quiet = emitter.isBurning ? 0 : quiet + dt
        return FluidSource(
            from: SIMD3(emitter.previous, depth(time - dt)), to: SIMD3(emitter.position, depth(time)),
            strength: emitter.isBurning ? 1 : 0)
    }
}
