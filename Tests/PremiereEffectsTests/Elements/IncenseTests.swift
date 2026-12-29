import Testing
import simd

@testable import PremiereEffects

/// How a stick smolders, leans with the breeze and answers a finger.
@Suite("Incense")
struct IncenseTests {
    private let frame: Float = 1 / 60

    @Test func `should send warm smoke up from the tip`() throws {
        var stick = SmolderingStick()
        stick.tip = [0.4, 0.8]
        let source = stick.advance(dt: frame)
        let ember = try #require(source.fragments.first)
        #expect(ember.from.x == 0.4 && ember.from.y == 0.8)
        #expect(ember.to.x == ember.from.x && ember.to.y < ember.from.y)
        #expect(source.thread == ember.from)
    }

    @Test func `should lean with the breeze and stay upright in still air`() {
        var stick = SmolderingStick()
        #expect(stick.advance(dt: frame).breeze == .zero)
        stick.breeze = 0.5
        let light = stick.advance(dt: frame).breeze
        stick.breeze = -40
        let strong = stick.advance(dt: frame).breeze
        #expect(light.x > 0)
        #expect(strong.x < 0 && abs(strong.x) == 2 * light.x)
    }

    @Test func `should stir the air where a finger moves`() {
        var stick = SmolderingStick()
        stick.finger = [0.3, 0.5]
        _ = stick.advance(dt: frame)
        stick.finger = [0.35, 0.5]
        let source = stick.advance(dt: frame)
        #expect(source.strength > 0)
        #expect(source.from.x == 0.3 && source.to.x == 0.35)
    }

    @Test func `should leave the air alone when a finger rests or lifts`() {
        var stick = SmolderingStick()
        stick.finger = [0.3, 0.5]
        #expect(stick.advance(dt: frame).strength == 0)
        #expect(stick.advance(dt: frame).strength == 0)
        stick.finger = nil
        #expect(stick.advance(dt: frame).strength == 0)
        // A new touch elsewhere must not sweep across the view.
        stick.finger = [0.9, 0.2]
        #expect(stick.advance(dt: frame).strength == 0)
    }

    @Test func `should keep smoldering`() {
        var stick = SmolderingStick()
        for _ in 0..<Int(60 / frame) { _ = stick.advance(dt: frame) }
        #expect(!stick.isResting)
        #expect(!stick.advance(dt: frame).fragments.isEmpty)
    }

    @Test func `should not push the smoke when a new touch follows a pause`() {
        var stick = SmolderingStick()
        stick.finger = [0.2, 0.5]
        _ = stick.advance(dt: frame)
        // The finger lifts and lands elsewhere while the smoke holds still.
        stick.finger = nil
        stick.finger = [0.9, 0.3]
        #expect(stick.advance(dt: frame).strength == 0)
    }
}
