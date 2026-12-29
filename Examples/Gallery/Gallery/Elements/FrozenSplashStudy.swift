import PremiereEffects
import SwiftUI

struct FrozenSplashStudy: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var autoplay = true

    var body: some View {
        ZStack(alignment: .bottom) {
            WinterEvening()
            FrozenSplash(floor: 0.8, autoplay: autoplay)

            VStack(spacing: 20) {
                Label("Tap to throw boiling water, or swipe to aim", systemImage: "cup.and.saucer")
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.4), radius: 4)
                    .allowsHitTesting(false)
                Button {
                    autoplay.toggle()
                } label: {
                    Image(systemName: autoplay ? "pause.fill" : "play.fill")
                        .frame(width: 28, height: 34)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel(autoplay ? "Pause demo" : "Play demo")
            }
            .padding(.bottom, 44)
        }
        .ignoresSafeArea()
        .onChange(of: reduceMotion, initial: true) { _, reduced in
            if reduced { autoplay = false }
        }
    }
}

/// Snow, a line of spruces and the last light of the day.
struct WinterEvening: View {
    var body: some View {
        Canvas { context, size in
            let horizon = size.height * 0.8
            let bounds = Path(CGRect(origin: .zero, size: size))
            context.fill(
                bounds,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: Color(red: 0.09, green: 0.18, blue: 0.36), location: 0),
                        .init(color: Color(red: 0.24, green: 0.38, blue: 0.58), location: 0.5),
                        .init(color: Color(red: 0.62, green: 0.6, blue: 0.64), location: 0.8),
                        .init(color: Color(red: 0.95, green: 0.72, blue: 0.5), location: 1),
                    ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon)))
            context.fill(
                bounds,
                with: .radialGradient(
                    Gradient(colors: [Color(red: 1, green: 0.8, blue: 0.5).opacity(0.8), .clear]),
                    center: CGPoint(x: size.width * 0.84, y: horizon * 0.98), startRadius: 0,
                    endRadius: size.width * 0.7))

            for (row, shade) in [(0, 0.24), (1, 0.13)] {
                var trees = Path()
                let count = 17 + row * 4
                for i in -1...count {
                    let seed = Double((i + 3) * (37 + row * 14) % 23) / 23
                    let x = (Double(i) + seed * 0.7) * size.width / Double(count)
                    let height = size.height * (0.055 + 0.075 * seed) * (row == 0 ? 1.15 : 0.9)
                    addSpruce(to: &trees, x: x, base: horizon + 4, height: height)
                }
                context.fill(
                    trees, with: .color(Color(red: shade * 0.75, green: shade * 0.95, blue: shade * 1.25)))
            }

            let snow = CGRect(x: 0, y: horizon, width: size.width, height: size.height - horizon)
            context.fill(
                Path(snow),
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.62, green: 0.66, blue: 0.78), Color(red: 0.3, green: 0.37, blue: 0.54),
                    ]), startPoint: snow.origin, endPoint: CGPoint(x: 0, y: snow.maxY)))
        }
    }

    private func addSpruce(to path: inout Path, x: Double, base: Double, height: Double) {
        let layers = 6
        path.move(to: CGPoint(x: x, y: base - height))
        for side in [1.0, -1.0] {
            let steps = side > 0 ? Array(1...layers) : Array((1...layers).reversed())
            for step in steps {
                let y = base - height * (1 - Double(step) / Double(layers))
                let reach = height * 0.2 * Double(step) / Double(layers)
                let tip = CGPoint(x: x + side * reach, y: y)
                let notch = CGPoint(x: x + side * reach * 0.55, y: y - height * 0.02)
                for point in side > 0 ? [tip, notch] : [notch, tip] { path.addLine(to: point) }
            }
        }
        path.closeSubpath()
    }
}

#Preview { FrozenSplashStudy() }
