import Foundation
import simd

/// A cup of boiling water that swings overhead in an arch and empties on the way.
struct Throw: FluidScript {
    static let look = FluidLook.frost
    private static let swingTime: Float = 0.36
    private static let clearTime: Float = 14
    private static let demoInterval: Float = 7
    /// How far the cup turns to each side of the aim, and the length of the arm as a fraction of the short side.
    private static let turn: Float = 1.75
    private static let arm: Float = 0.17
    private static let demo: [(point: SIMD2<Float>, direction: SIMD2<Float>)] = [
        ([0.5, 0.62], [0, -1]), ([0.3, 0.64], [0.55, -0.835]), ([0.68, 0.62], [-0.45, -0.893]),
    ]

    var autoplay = false
    /// The size of the view, so that water travels equally far in every direction.
    var size = SIMD2<Float>(1, 1)
    private var point = SIMD2<Float>(0.5, 0.5)
    private var direction = SIMD2<Float>(0, -1)
    private var age: Float?
    private var cups = 0

    var isResting: Bool {
        !autoplay && (age ?? .infinity) > Self.clearTime
    }

    /// Throws a cup of water around a point. The middle of the swing faces the given direction.
    mutating func toss(from point: SIMD2<Float>, toward direction: SIMD2<Float> = [0, -1]) {
        self.point = point
        self.direction = direction
        age = 0
        cups += 1
    }

    mutating func advance(dt: Float) -> FluidSource {
        if autoplay && (age ?? .infinity) > Self.demoInterval {
            let next = Self.demo[cups % Self.demo.count]
            toss(from: next.point, toward: next.direction)
        }
        var source = FluidSource()
        guard let elapsed = age else { return source }
        age = elapsed + dt
        // Fresh steam is warm, so it rises and rolls until it has mixed with the cold air.
        source.fuel = 0.5
        source.churn = 0.25 + 2.4 * exp(-1.1 * elapsed)
        // Still air shows off the streaks. Then a light breeze carries the cloud away, with slow gusts.
        let calm = exp(-0.7 * elapsed)
        source.breeze = SIMD2(0.13 * (1 - calm) * (1 + 0.3 * sin(1.3 * elapsed)), -0.012 * (1 - calm))
        guard elapsed < Self.swingTime else { return source }

        let start = elapsed / Self.swingTime
        let end = min(1, (elapsed + dt) / Self.swingTime)
        source.from = cup(at: start)
        source.to = cup(at: end)
        source.radius = 0.06
        source.strength = 0.8
        source.pour = FluidSource.Pour(
            cup: cups, from: start, to: end, fromWay: way(at: start), toWay: way(at: end))
        return source
    }

    /// The direction of the arm, from one side of the aim to the other.
    private func way(at progress: Float) -> SIMD2<Float> {
        let angle = Self.turn * (2 * progress - 1)
        return SIMD2(
            direction.x * cos(angle) - direction.y * sin(angle), direction.x * sin(angle) + direction.y * cos(angle))
    }

    private func cup(at progress: Float) -> SIMD3<Float> {
        SIMD3(point + way(at: progress) * Self.arm * (min(size.x, size.y) / size), 0)
    }
}
