import CoreGraphics
import Testing
import simd

@testable import PremiereEffects

/// When a blast burns, throws embers and comes to rest.
@Suite("Explosion")
struct ExplosionTests {
    private let frame: Float = 1 / 60

    private func advance(_ blast: inout Blast, seconds: Float) {
        for _ in 0..<Int(seconds / frame) { _ = blast.advance(dt: frame) }
    }

    @Test func `should ignite where the view is tapped`() {
        var blast = Blast()
        blast.detonate(at: [0.2, 0.7])
        let source = blast.advance(dt: frame)
        #expect(source.strength > 0 && source.expansion > 0)
        #expect(source.from.x == 0.2 && source.from.y == 0.7)
    }

    @Test func `should stay quiet until it is tapped`() {
        var blast = Blast()
        #expect(blast.advance(dt: frame).strength == 0)
        #expect(blast.isResting)
    }

    @Test func `should throw embers and then stop feeding the fire when the blast is over`() {
        var blast = Blast()
        blast.detonate(at: [0.5, 0.5])
        #expect(blast.advance(dt: frame).embers > 0)
        advance(&blast, seconds: 1)
        let source = blast.advance(dt: frame)
        #expect(source.strength == 0 && source.expansion == 0 && source.embers == 0)
    }

    @Test func `should rest only when the smoke has cleared`() {
        var blast = Blast()
        blast.detonate(at: [0.5, 0.5])
        advance(&blast, seconds: 3)
        #expect(!blast.isResting)
        advance(&blast, seconds: 12)
        #expect(blast.isResting)
    }

    @Test func `should explode again when tapped during a blast`() {
        var blast = Blast()
        blast.detonate(at: [0.5, 0.5])
        advance(&blast, seconds: 2)
        blast.detonate(at: [0.1, 0.4])
        let source = blast.advance(dt: frame)
        #expect(source.strength > 0)
        #expect(source.from.x == 0.1)
    }

    @Test func `should keep exploding inside the view when playing by itself`() {
        var blast = Blast()
        blast.autoplay = true
        var ignitions = 0
        var wasBurning = false
        for _ in 0..<Int(20 / frame) {
            let source = blast.advance(dt: frame)
            if source.strength > 0 && !wasBurning {
                ignitions += 1
                #expect((0.1...0.9).contains(source.to.x) && (0.1...0.9).contains(source.to.y))
            }
            wasBurning = source.strength > 0
        }
        #expect(ignitions >= 3)
        #expect(!blast.isResting)
    }

    @Test func `should throw the fire along the swipe`() {
        var blast = Blast()
        blast.detonate(at: [0.3, 0.5], toward: [1, 0])
        let source = blast.advance(dt: frame)
        #expect(source.to.x > source.from.x)
        #expect(source.to.y == source.from.y)
    }

    @Test func `should burst upward when tapped without a swipe`() {
        var blast = Blast()
        blast.detonate(at: [0.5, 0.5])
        let source = blast.advance(dt: frame)
        #expect(source.to.x == source.from.x)
        #expect(source.to.y < source.from.y)
    }

    @Test func `should throw the fire equally far across and up in a tall view`() {
        func reach(_ direction: SIMD2<Float>) -> SIMD2<Float> {
            var blast = Blast()
            blast.size = [400, 800]
            blast.detonate(at: [0.5, 0.5], toward: direction)
            let source = blast.advance(dt: frame)
            return SIMD2(source.to.x - source.from.x, source.to.y - source.from.y) * blast.size
        }
        #expect(abs(reach([1, 0]).x + reach([0, -1]).y) < 0.01)
    }

    @Test func `should throw burning fragments ahead that burn out`() {
        var blast = Blast()
        blast.detonate(at: [0.2, 0.5], toward: [1, 0])
        advance(&blast, seconds: 0.4)
        let fragments = blast.advance(dt: frame).fragments
        #expect(!fragments.isEmpty)
        #expect(fragments.allSatisfy { $0.to.x > 0.2 && $0.radius > 0 })
        advance(&blast, seconds: 2)
        #expect(blast.advance(dt: frame).fragments.isEmpty)
    }

    @Test func `should aim along a swipe and ignore the wobble of a tap`() {
        #expect(Swipe.aim(from: CGSize(width: 90, height: 0)) == [1, 0])
        #expect(Swipe.aim(from: CGSize(width: 0, height: 300)) == [0, 1])
        #expect(Swipe.aim(from: CGSize(width: 4, height: -3)) == nil)
    }

    @Test func `should give the front of the blast the most fuel so a fireball outlasts the trail`() {
        var blast = Blast()
        blast.detonate(at: [0.2, 0.5], toward: [1, 0])
        let trail = blast.advance(dt: frame)
        var front = trail
        while case let source = blast.advance(dt: frame), source.strength > 0 { front = source }
        #expect(front.to.x > trail.to.x)
        #expect(front.fuel > 2 * trail.fuel)
    }

    @Test func `should not set off an old touch again when the style changes`() {
        let old = Touch(count: 1, point: [0.5, 0.5], direction: nil)
        // Changing the style starts over with a new script.
        var script = TouchedBlast(seen: old)
        script.receive(old)
        #expect(script.isResting)
        script.receive(Touch(count: 2, point: [0.5, 0.5], direction: nil))
        #expect(!script.isResting)
    }
}
