import PremiereEffects
import SwiftUI

struct FireballStudy: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var autoplay = true
    @State private var style = SmokeStyle.smooth

    var body: some View {
        ZStack(alignment: .bottom) {
            RadialGradient(
                colors: [
                    Color(red: 0.44, green: 0.44, blue: 0.4),
                    Color(red: 0.17, green: 0.17, blue: 0.15),
                ], center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0, endRadius: 620)
            Fireball(style: style, autoplay: autoplay)

            VStack(spacing: 20) {
                Label("Drag to swing the fireball", systemImage: "hand.draw")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.8))
                    .allowsHitTesting(false)
                HStack(spacing: 14) {
                    Picker("Smoke style", selection: $style) {
                        Text("Smooth").tag(SmokeStyle.smooth)
                        Text("Original").tag(SmokeStyle.original)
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
            .padding(.bottom, 44)
        }
        .ignoresSafeArea()
        .onChange(of: reduceMotion, initial: true) { _, reduced in
            if reduced { autoplay = false }
        }
    }
}

#Preview { FireballStudy() }
