import SwiftUI

extension View {
    /// Makes rays shoot out of the bright lights in a view, like a star filter on a camera.
    ///
    /// Rays keep the color of their light. The filter finds the lights itself, so it works on photos and
    /// moving scenes alike. It draws the view a few times, so avoid views that keep their own state.
    ///
    /// - Parameters:
    ///   - amount: The strength of the rays, from 0 to 1.
    ///   - rays: The number of rays, from 2 to 8. An odd number is rounded up, since rays come in pairs.
    ///   - angle: The direction of the first ray. Animate it to turn the star.
    public func streakFlare(amount: Double = 1, rays: Int = 4, angle: Angle = .degrees(45)) -> some View {
        modifier(StreakFlare(amount: amount, rays: rays, angle: angle))
    }
}

struct StreakFlare: Animatable {
    var amount: Double
    var rays: Int
    var angle: Angle

    init(amount: Double, rays: Int, angle: Angle = .zero) {
        self.amount = min(max(amount, 0), 1)
        self.rays = min(max(rays, 2), 8)
        self.angle = angle
    }

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(amount, angle.radians) }
        set { (amount, angle) = (newValue.first, .radians(newValue.second)) }
    }

    /// One streak passes through a light and makes two rays.
    var streaks: [LightStreak] {
        let count = (rays + 1) / 2
        return (0..<count).map {
            LightStreak(angle: angle + .degrees(180 * Double($0) / Double(count)), reach: 0.34)
        }
    }
}

extension StreakFlare: ViewModifier {
    func body(content: Content) -> some View {
        content
            .overlay {
                SmallCopy(content: content) { small in
                    ZStack {
                        ForEach(Array(streaks.enumerated()), id: \.offset) { _, streak in
                            small.lightStreaks(streak, tint: .white, tinting: 0.1, strength: 0.8 * amount)
                                .blendMode(.plusLighter)
                        }
                    }
                }
                .blendMode(.plusLighter)
            }
            .clipped()
    }
}
