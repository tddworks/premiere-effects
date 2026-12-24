import PremiereEffects
import SwiftUI

struct ShieldStudy: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var material = ShieldMaterial.liquid
    @State private var autoplay = true

    var body: some View {
        ZStack {
            StudioBackdrop().ignoresSafeArea()

            ProtectionShield(material: material, autoplay: autoplay) {
                Circle()
                    .fill(.white)
                    .colorEffect(ShaderLibrary.shieldCore(.boundingRect))
                    .scaleEffect(0.74)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 54)
            .frame(maxWidth: 620)

            VStack(spacing: 20) {
                Spacer()
                Label("Tap anywhere on the shield", systemImage: "hand.tap")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.72))
                    .allowsHitTesting(false)

                HStack(spacing: 14) {
                    Picker("Shield material", selection: $material) {
                        Text("Liquid").tag(ShieldMaterial.liquid)
                        Text("Glass").tag(ShieldMaterial.glass)
                    }
                    .pickerStyle(.segmented)
                    .padding(6)
                    .glassEffect()
                    .frame(maxWidth: 236)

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
            }
            .padding(.bottom, 22)
        }
        .onChange(of: reduceMotion, initial: true) { _, reduced in
            if reduced { autoplay = false }
        }
    }
}

private struct StudioBackdrop: View {
    var body: some View {
        Canvas { context, size in
            let width = size.width
            let height = size.height
            let unit = min(width, height)
            let center = CGPoint(x: width / 2, y: height / 2)
            let bounds = Path(CGRect(origin: .zero, size: size))
            context.fill(
                bounds,
                with: .radialGradient(
                    Gradient(colors: [
                        Color(red: 0.19, green: 0.26, blue: 0.38),
                        Color(red: 0.085, green: 0.13, blue: 0.21),
                        Color(red: 0.025, green: 0.042, blue: 0.08),
                    ]), center: center, startRadius: 0, endRadius: unit * 1.1))

            // A receding floor makes the transparency of the outer shell visible.
            var tiles = Path()
            let count = Int(ceil(width / unit * 8))
            func corner(_ x: Int, _ y: Int) -> CGPoint {
                let depth = pow(1.105, Double(y))
                return CGPoint(
                    x: center.x + (Double(x) - 0.5) * unit * 0.22 * depth,
                    y: center.y + (depth - 1) * unit * 0.97)
            }
            for y in -14...10 {
                for x in -count...count where (x + y).isMultiple(of: 2) {
                    tiles.addLines([corner(x, y), corner(x + 1, y), corner(x + 1, y + 1), corner(x, y + 1)])
                    tiles.closeSubpath()
                }
            }
            context.fill(
                tiles,
                with: .radialGradient(
                    Gradient(colors: [.black.opacity(0.25), .clear]),
                    center: center, startRadius: unit * 0.2, endRadius: unit * 0.9))
        }
    }
}

#Preview { ShieldStudy() }
