import SwiftUI

extension View {
    /// Shows a view as if it was filmed with an anamorphic movie lens.
    ///
    /// Bright lights stretch into long horizontal streaks and leave faint oval ghosts, the edges bend and fringe,
    /// and bars frame the picture as wide as a movie. The lens finds the lights itself, so it works on photos and
    /// moving scenes alike. It draws the view a few times, so avoid views that keep their own state
    /// or have a transparent background.
    ///
    /// - Parameters:
    ///   - amount: The strength of the lens, from 0 to 1. Animate it to turn the lens up or down.
    ///   - tint: The color of the streaks.
    ///   - hasBars: Whether to frame the picture with black bars.
    public func anamorphicFlare(
        amount: Double = 1, tint: Color = Color(red: 0.16, green: 0.42, blue: 1), hasBars: Bool = true
    ) -> some View {
        modifier(AnamorphicFlare(amount: amount, tint: tint, hasBars: hasBars))
    }
}

struct AnamorphicFlare: Animatable {
    var amount: Double
    var tint: Color
    var hasBars: Bool

    init(amount: Double, tint: Color = .blue, hasBars: Bool = true) {
        self.amount = min(max(amount, 0), 1)
        self.tint = tint
        self.hasBars = hasBars
    }

    var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }
}

extension AnamorphicFlare: ViewModifier {
    func body(content: Content) -> some View {
        content
            .overlay {
                // The glass bends the whole picture. At three pixels per point, that is too slow for a phone.
                SmallCopy(content: content, detail: 1.75) { small in
                    small.visualEffect { [amount] view, proxy in
                        view.layerEffect(
                            ShaderLibrary.bundle(.module).anamorphicGlass(.float2(proxy.size), .float(amount)),
                            maxSampleOffset: CGSize(width: proxy.size.width * 0.018, height: proxy.size.height * 0.011))
                    }
                }
            }
            .overlay {
                // Ghosts come from anywhere in the picture and are very soft, so a tiny copy is enough.
                SmallCopy(content: content, detail: 0.4) { small in
                    small.visualEffect { [amount, tint] view, proxy in
                        view.layerEffect(
                            ShaderLibrary.bundle(.module).anamorphicGhosts(
                                .float2(proxy.size), .color(tint), .float(amount)),
                            maxSampleOffset: proxy.size)
                    }
                }
                .blendMode(.plusLighter)
            }
            .overlay {
                SmallCopy(content: content) { small in
                    small.lightStreaks(
                        LightStreak(angle: .zero, reach: 0.75), tint: tint, tinting: 0.85, strength: amount)
                }
                .blendMode(.plusLighter)
            }
            .overlay {
                if hasBars { MovieBars(amount: amount).fill(.black).allowsHitTesting(false) }
            }
            .clipped()
    }
}

/// Black bars that crop a picture to 2.39:1.
struct MovieBars: Shape {
    var amount: Double

    var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }

    func height(in size: CGSize) -> CGFloat {
        max(0, (size.height - size.width / 2.39) / 2) * amount
    }

    func path(in rect: CGRect) -> Path {
        let height = height(in: rect.size)
        var path = Path()
        path.addRect(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: height))
        path.addRect(CGRect(x: rect.minX, y: rect.maxY - height, width: rect.width, height: height))
        return path
    }
}
