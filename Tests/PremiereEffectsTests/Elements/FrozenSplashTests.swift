import Testing
import simd

@testable import PremiereEffects

/// How a cup of boiling water swings, empties and leaves a cloud.
@Suite("Frozen splash")
struct FrozenSplashTests {
    private let frame: Float = 1 / 60

    /// Every step of a throw while water leaves the cup.
    private func pour(_ throwing: Throw, frames: [Float]? = nil) -> [(source: FluidSource, pour: FluidSource.Pour)] {
        var throwing = throwing
        return (frames ?? Array(repeating: frame, count: 60)).compactMap { dt in
            let source = throwing.advance(dt: dt)
            return source.pour.map { (source, $0) }
        }
    }

    private func toss(at point: SIMD2<Float> = [0.5, 0.6], toward direction: SIMD2<Float> = [0, -1]) -> Throw {
        var throwing = Throw()
        throwing.toss(from: point, toward: direction)
        return throwing
    }

    @Test func `should swing the cup in an arch above the point that is tapped`() throws {
        let steps = pour(toss())
        let first = try #require(steps.first)
        let last = try #require(steps.last)
        let top = try #require(steps.map(\.source.to.y).min())
        #expect(first.source.from.x < 0.5 && last.source.to.x > 0.5)
        #expect(top < 0.6 && top < first.source.from.y && top < last.source.to.y)
    }

    @Test func `should throw the water outward from the arch`() {
        for step in pour(toss()) {
            let arm = SIMD2(step.source.to.x - 0.5, step.source.to.y - 0.6)
            #expect(dot(arm, step.pour.toWay) > 0)
            #expect(abs(length(step.pour.toWay) - 1) < 0.001)
        }
    }

    @Test func `should pour the whole cup without gaps when frames are uneven`() throws {
        let steps = pour(toss(), frames: (0..<80).map { $0.isMultiple(of: 3) ? 1 / 30 : 1 / 120 })
        #expect(steps.first?.pour.from == 0)
        #expect(steps.last?.pour.to == 1)
        for (a, b) in zip(steps, steps.dropFirst()) { #expect(a.pour.to == b.pour.from) }
    }

    @Test func `should throw toward a swipe`() throws {
        let steps = pour(toss(toward: [1, 0]))
        let middle = steps[steps.count / 2]
        #expect(middle.pour.toWay.x > 0.8)
    }

    @Test func `should hold the water until it is thrown`() {
        var throwing = Throw()
        #expect(throwing.advance(dt: frame).pour == nil)
        #expect(throwing.isResting)
    }

    @Test func `should rest only when the cloud has drifted away`() {
        var throwing = toss()
        for _ in 0..<Int(5 / frame) { _ = throwing.advance(dt: frame) }
        #expect(!throwing.isResting)
        for _ in 0..<Int(12 / frame) { _ = throwing.advance(dt: frame) }
        #expect(throwing.isResting)
    }

    @Test func `should throw again and again when playing by itself`() {
        var throwing = Throw()
        throwing.autoplay = true
        var cups = Set<Int>()
        for _ in 0..<Int(30 / frame) {
            if let pour = throwing.advance(dt: frame).pour { cups.insert(pour.cup) }
        }
        #expect(cups.count >= 3)
        #expect(!throwing.isResting)
    }

    @Test func `should let a breeze pick up the cloud after the throw`() {
        var throwing = toss()
        let early = throwing.advance(dt: frame).breeze
        for _ in 0..<Int(4 / frame) { _ = throwing.advance(dt: frame) }
        let late = throwing.advance(dt: frame).breeze
        #expect(early.x < 0.02)
        #expect(late.x > 0.05 && late.x > 4 * abs(late.y))
    }
}
