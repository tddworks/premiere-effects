import Foundation
import simd

/// The course of an explosion: a short burst of fuel, then fire and smoke that burn out by themselves.
struct Blast: FluidScript {
    static let look = FluidLook.blaze
    private static let burnTime: Float = 0.24
    private static let clearTime: Float = 12
    private static let demoInterval: Float = 5
    private static let demo: [(point: SIMD2<Float>, direction: SIMD2<Float>)] = [
        ([0.24, 0.56], [0.97, -0.24]), ([0.76, 0.5], [-0.94, -0.34]), ([0.5, 0.62], [0, -1]),
    ]

    var autoplay = false
    /// The size of the view, so that fire travels equally far in every direction.
    var size = SIMD2<Float>(1, 1)
    private var point = SIMD2<Float>(0.5, 0.5)
    private var direction = SIMD2<Float>(0, -1)
    private var age: Float?
    private var demoCount = 0

    var isResting: Bool {
        !autoplay && (age ?? .infinity) > Self.clearTime
    }

    /// Sets off a blast. The fire surges in the given direction, with y pointing down.
    mutating func detonate(at point: SIMD2<Float>, toward direction: SIMD2<Float> = [0, -1]) {
        self.point = point
        self.direction = direction
        age = 0
    }

    mutating func advance(dt: Float) -> FluidSource {
        if autoplay && (age ?? .infinity) > Self.demoInterval {
            let next = Self.demo[demoCount % Self.demo.count]
            detonate(at: next.point, toward: next.direction)
            demoCount += 1
        }
        guard let elapsed = age else { return FluidSource() }
        age = elapsed + dt

        var source = FluidSource(from: place(surge(at: elapsed)), to: place(surge(at: elapsed + dt)))
        // Swirl hard at first, then let the smoke settle.
        source.churn = 0.4 + 3.4 * exp(-2 * elapsed)
        source.fragments = Self.debris.compactMap { $0.fragment(of: self, at: elapsed, dt: dt) }
        guard elapsed < Self.burnTime else { return source }
        let progress = elapsed / Self.burnTime
        source.radius = 0.055 + 0.05 * progress
        source.strength = 1
        // The trail burns out quickly and leaves soot. The front keeps rolling as a fireball.
        source.fuel = 0.75 + 3.4 * progress * progress
        source.expansion = 36 * (1 - progress)
        source.embers = 0.045
        return source
    }

    /// The path of the burning core, relative to the start. Distances are fractions of the short side.
    private func surge(at time: Float) -> SIMD2<Float> {
        direction * 0.74 * (1 - exp(-6 * time))
    }

    private func place(_ offset: SIMD2<Float>, depth: Float = 0) -> SIMD3<Float> {
        SIMD3(point + offset * (min(size.x, size.y) / size), depth)
    }

    /// A piece of burning wreckage that flies ahead of the fire and trails smoke.
    private struct Debris {
        let angle, speed, life, radius, depth: Float

        func fragment(of blast: Blast, at time: Float, dt: Float) -> FluidSource.Fragment? {
            guard time < life else { return nil }
            let way = blast.direction
            let heading = SIMD2(way.x * cos(angle) - way.y * sin(angle), way.x * sin(angle) + way.y * cos(angle))
            func offset(_ time: Float) -> SIMD2<Float> {
                heading * speed * (1 - exp(-2.6 * time)) / 2.6 + SIMD2(0, 0.16 * time * time)
            }
            return FluidSource.Fragment(
                from: blast.place(offset(time), depth: depth), to: blast.place(offset(time + dt), depth: depth),
                radius: radius * (1 - 0.65 * time / life))
        }
    }

    private static let debris = [
        Debris(angle: -0.34, speed: 3.0, life: 0.85, radius: 0.032, depth: -0.1),
        Debris(angle: -0.12, speed: 3.7, life: 0.65, radius: 0.023, depth: 0.12),
        Debris(angle: 0.16, speed: 2.9, life: 0.95, radius: 0.036, depth: 0.05),
        Debris(angle: 0.5, speed: 2.2, life: 0.7, radius: 0.026, depth: -0.05),
    ]
}
