import PremiereEffects
import SwiftUI

struct IncenseStudy: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var air = Air.still
    @State private var isPaused = false

    private enum Air: Hashable {
        case still, breeze
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black
            IncenseStick(tip: tip)
            Incense(from: tip, tint: tint, breeze: air == .breeze ? 0.8 : 0, isPaused: isPaused)
                .animation(nil, value: air)

            VStack(spacing: 20) {
                Label("Drag through the smoke", systemImage: "hand.draw")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                    .allowsHitTesting(false)
                HStack(spacing: 14) {
                    Picker("Air", selection: $air) {
                        Text("Still air").tag(Air.still)
                        Text("Breeze").tag(Air.breeze)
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
                    .accessibilityLabel(isPaused ? "Play smoke" : "Pause smoke")
                }
            }
            .padding(.bottom, 44)
        }
        .ignoresSafeArea()
        .task {
            // Let the smoke take shape before holding it still.
            guard reduceMotion else { return }
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled { isPaused = true }
        }
    }

    private var tip: UnitPoint { UnitPoint(x: air == .breeze ? 0.3 : 0.5, y: 0.74) }

    private var tint: Color {
        air == .breeze ? Color(red: 0.86, green: 0.6, blue: 1) : Color(red: 0.72, green: 0.75, blue: 1)
    }
}

/// A slim stick with a glowing end.
struct IncenseStick: View {
    let tip: UnitPoint

    var body: some View {
        Canvas { context, size in
            let end = CGPoint(x: size.width * tip.x, y: size.height * tip.y)
            let width = max(2, min(size.width, size.height) * 0.011)
            let stick = CGRect(x: end.x - width / 2, y: end.y, width: width, height: size.height - end.y)
            context.fill(
                Path(stick),
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.5, green: 0.36, blue: 0.22), Color(red: 0.12, green: 0.08, blue: 0.05), .clear,
                    ]), startPoint: end, endPoint: CGPoint(x: end.x, y: end.y + size.height * 0.2)))
            let ember = CGRect(x: end.x - width / 2, y: end.y - width * 0.6, width: width, height: width * 2.2)
            context.fill(
                Path(ellipseIn: ember.insetBy(dx: -width * 3, dy: -width * 3)),
                with: .radialGradient(
                    Gradient(colors: [.orange.opacity(0.35), .clear]), center: end, startRadius: 0,
                    endRadius: width * 4))
            context.fill(
                Path(roundedRect: ember, cornerRadius: width / 2),
                with: .linearGradient(
                    Gradient(colors: [Color(red: 1, green: 0.75, blue: 0.4), Color(red: 0.8, green: 0.2, blue: 0.05)]),
                    startPoint: ember.origin, endPoint: CGPoint(x: end.x, y: ember.maxY)))
        }
        .allowsHitTesting(false)
    }
}

#Preview { IncenseStudy() }
