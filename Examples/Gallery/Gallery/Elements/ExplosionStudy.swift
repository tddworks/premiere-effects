import PremiereEffects
import SwiftUI

struct ExplosionStudy: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var autoplay = true
    @State private var style = SmokeStyle.smooth

    var body: some View {
        ZStack(alignment: .bottom) {
            Dusk()
            Explosion(style: style, floor: 0.77, autoplay: autoplay)

            VStack(spacing: 20) {
                Label("Tap for a blast, or swipe to throw it", systemImage: "hand.draw")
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

/// A dark plain after sunset.
private struct Dusk: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: Color(red: 0.1, green: 0.14, blue: 0.17), location: 0),
                .init(color: Color(red: 0.17, green: 0.19, blue: 0.16), location: 0.4),
                .init(color: Color(red: 0.27, green: 0.2, blue: 0.08), location: 0.68),
                .init(color: Color(red: 0.08, green: 0.055, blue: 0.03), location: 0.77),
                .init(color: Color(red: 0.12, green: 0.105, blue: 0.09), location: 0.8),
                .init(color: Color(red: 0.05, green: 0.05, blue: 0.05), location: 1),
            ], startPoint: .top, endPoint: .bottom)
    }
}

#Preview { ExplosionStudy() }
