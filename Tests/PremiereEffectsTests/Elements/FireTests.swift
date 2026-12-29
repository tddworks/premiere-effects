import Foundation
import Testing

@testable import PremiereEffects

@Suite("Fire")
struct FireTests {
    private let start = Date(timeIntervalSinceReferenceDate: 100)

    @Test func `should continue from the same shape when a paused flame resumes`() {
        var clock = FireClock()
        let initial = clock.time(at: start)
        clock.resume(at: start)
        clock.pause(at: start + 3)
        #expect(clock.time(at: start + 50) == initial + 3)
        clock.resume(at: start + 60)
        #expect(clock.time(at: start + 61) == initial + 4)
    }

    @Test func `should keep burning steadily when resumed twice`() {
        var clock = FireClock()
        let initial = clock.time(at: start)
        clock.resume(at: start)
        clock.resume(at: start + 5)
        #expect(clock.time(at: start + 6) == initial + 6)
    }

    @Test func `should bend with the drag without exceeding full wind`() {
        let size = CGSize(width: 200, height: 400)
        #expect(CGSize.wind(from: .zero, in: size) == .zero)
        #expect(
            CGSize.wind(from: CGSize(width: 50, height: -100), in: size) == CGSize(width: 0.5, height: 0.5))
        #expect(
            CGSize.wind(from: CGSize(width: -900, height: 900), in: size) == CGSize(width: -1, height: -1))
        #expect(CGSize.wind(from: CGSize(width: 9, height: 0), in: .zero).width == 1)
    }
}
