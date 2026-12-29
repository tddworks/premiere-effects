import SwiftUI

/// A line of light through every bright spot of a view.
struct LightStreak: Hashable {
    let angle: Angle
    /// How far a streak reaches to each side, as a fraction of the width of the view.
    let reach: Double

    /// The gap between samples in each pass. A pass takes eight samples to each side,
    /// so three passes go the whole way without skipping a light.
    func strides(in width: Double) -> [Double] {
        let last = reach * width / 8
        return [last / 64, last / 8, last]
    }

    func step(_ stride: Double) -> CGSize {
        CGSize(width: cos(angle.radians) * stride, height: sin(angle.radians) * stride)
    }
}

/// Runs an effect on a small copy of a view and enlarges the result. Light is soft, so nobody can tell,
/// and at one pixel per point a phone draws a ninth of the pixels.
struct SmallCopy<Content: View, Result: View>: View {
    let content: Content
    /// Pixels in the copy for each point of the view.
    var detail = 1.0
    @ViewBuilder let effect: (AnyView) -> Result
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let scale = max(1, displayScale / detail)
            let small =
                content
                .frame(width: size.width, height: size.height)
                .scaleEffect(1 / scale, anchor: .topLeading)
                .frame(width: size.width / scale, height: size.height / scale, alignment: .topLeading)
                .clipped()
                .drawingGroup()
            effect(AnyView(small))
                .drawingGroup()
                .scaleEffect(scale, anchor: .topLeading)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Replaces a view with the streaks of its lights.
    func lightStreaks(_ streak: LightStreak, tint: Color, tinting: Double, strength: Double) -> some View {
        visualEffect { view, proxy in
            let shaders = ShaderLibrary.bundle(.module)
            let size = proxy.size
            let strides = streak.strides(in: size.width)
            func margin(_ stride: Double) -> CGSize {
                let step = streak.step(8 * stride)
                return CGSize(width: abs(step.width) + 2, height: abs(step.height) + 2)
            }
            return
                view
                .layerEffect(
                    shaders.flareLights(.float2(size), .float2(streak.step(strides[0]))),
                    maxSampleOffset: CGSize(width: 0.1 * size.height, height: 0.1 * size.height)
                )
                .layerEffect(
                    shaders.flareStreak(.float2(streak.step(strides[1])), .float(1.0 / 8)),
                    maxSampleOffset: margin(strides[1])
                )
                .layerEffect(
                    shaders.flareStreak(.float2(streak.step(strides[2])), .float(1)),
                    maxSampleOffset: margin(strides[2])
                )
                .colorEffect(shaders.flareTint(.color(tint), .float(tinting), .float(strength)))
        }
    }
}
