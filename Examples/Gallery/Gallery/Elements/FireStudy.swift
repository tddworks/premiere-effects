import PremiereEffects
import SwiftUI

struct FireStudy: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var palette = FirePalette.spectrum
    @State private var isPaused = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black
            Fire(palette: palette, isPaused: isPaused)

            VStack(spacing: 20) {
                Label("Drag to blow on the flame", systemImage: "wind")
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.6), radius: 4)
                    .allowsHitTesting(false)

                HStack(spacing: 14) {
                    Picker("Flame palette", selection: $palette) {
                        Text("Spectrum").tag(FirePalette.spectrum)
                        Text("Ember").tag(FirePalette.ember)
                    }
                    .pickerStyle(.segmented)
                    .padding(6)
                    .glassEffect()
                    .frame(maxWidth: 236)

                    Button {
                        isPaused.toggle()
                    } label: {
                        Image(systemName: isPaused ? "play.fill" : "pause.fill")
                            .frame(width: 28, height: 34)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel(isPaused ? "Play flame" : "Pause flame")
                }
            }
            .padding(.bottom, 44)
        }
        .ignoresSafeArea()
        .onChange(of: reduceMotion, initial: true) { _, reduced in
            if reduced { isPaused = true }
        }
    }
}

#Preview { FireStudy() }
