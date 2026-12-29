import SwiftUI
import Testing

@testable import PremiereEffects

/// How lenses stretch light and frame the picture.
@Suite("Flares")
struct FlareTests {
    @Test func `should stretch streaks across the same share of any picture`() {
        for width in [200.0, 400, 1200] {
            let strides = LightStreak(angle: .zero, reach: 0.75).strides(in: width)
            // Eight samples per pass cover the gap that the next pass leaves.
            #expect(strides.count == 3)
            #expect(zip(strides, strides.dropFirst()).allSatisfy { abs($1 / $0 - 8) < 0.001 })
            #expect(abs(strides[2] * 8 / width - 0.75) < 0.001)
        }
    }

    @Test func `should keep the strength of the lens in range`() {
        #expect(AnamorphicFlare(amount: -1).amount == 0)
        #expect(AnamorphicFlare(amount: 4).amount == 1)
    }

    @Test func `should frame a picture as wide as a movie`() {
        let bars = MovieBars(amount: 1).height(in: CGSize(width: 1600, height: 900))
        #expect(abs(1600 / (900 - 2 * bars) - 2.39) < 0.001)
    }

    @Test func `should slide the bars in as the lens is turned up`() {
        let size = CGSize(width: 1600, height: 900)
        let half = MovieBars(amount: 0.5).height(in: size)
        #expect(MovieBars(amount: 0).height(in: size) == 0)
        #expect(half == MovieBars(amount: 1).height(in: size) / 2)
    }

    @Test func `should leave out the bars when the picture is already wide enough`() {
        #expect(MovieBars(amount: 1).height(in: CGSize(width: 3000, height: 900)) == 0)
    }

    @Test func `should cover only the top and bottom edges with bars`() {
        let rect = CGRect(x: 10, y: 20, width: 1600, height: 900)
        let path = MovieBars(amount: 1).path(in: rect)
        #expect(path.contains(CGPoint(x: 800, y: 25)))
        #expect(path.contains(CGPoint(x: 800, y: 915)))
        #expect(!path.contains(CGPoint(x: 800, y: 470)))
    }

    @Test func `should spread the rays of a star evenly`() {
        let star = StreakFlare(amount: 1, rays: 6, angle: .degrees(10))
        #expect(star.streaks.map { $0.angle.degrees.rounded() } == [10, 70, 130])
    }

    @Test func `should draw a ray to both sides of a light`() {
        // One streak passes through the light, so it makes two rays.
        #expect(StreakFlare(amount: 1, rays: 2).streaks.count == 1)
        #expect(StreakFlare(amount: 1, rays: 5).streaks.count == 3)
        #expect(StreakFlare(amount: 1, rays: 0).streaks.count == 1)
        #expect(StreakFlare(amount: 1, rays: 99).streaks.count == 4)
    }

    @Test func `should follow the angle of a streak`() {
        let step = LightStreak(angle: .degrees(90), reach: 0.5).step(2)
        #expect(abs(step.width) < 0.001 && abs(step.height - 2) < 0.001)
    }
}
