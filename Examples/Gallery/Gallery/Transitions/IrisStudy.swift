import PremiereEffects
import SwiftUI

struct IrisStudy: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var night = false
    @State private var origin = UnitPoint.center

    var body: some View {
        VStack(spacing: 40) {
            GeometryReader { geo in
                ZStack {
                    Landscape(night: false)
                    if night {
                        Landscape(night: true)
                            .transition(reduceMotion ? .opacity : .iris(from: origin))
                    }
                }
                .clipShape(.rect(cornerRadius: 32))
                .onTapGesture { point in
                    toggle(at: UnitPoint(x: point.x / geo.size.width, y: point.y / geo.size.height))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(night ? "Switch to day" : "Switch to night")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { toggle(at: .center) }
            }
            .aspectRatio(0.82, contentMode: .fit)
            Label("Tap the sky to change the time", systemImage: "moon.stars")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: 460)
        .padding(24)
    }

    private func toggle(at point: UnitPoint) {
        origin = point
        withAnimation(.easeInOut(duration: reduceMotion ? 0.2 : 0.85)) { night.toggle() }
    }
}

struct Landscape: View {
    let night: Bool

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let sky: [Color] = night ? [Color(red: 0.04, green: 0.07, blue: 0.2), .indigo] : [.orange, .pink]
            let bounds = Path(CGRect(origin: .zero, size: size))
            context.fill(
                bounds,
                with: .linearGradient(
                    Gradient(colors: sky), startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: h)))
            let d = w * 0.26
            let sun = CGRect(x: w * 0.37, y: h * 0.28, width: d, height: d)
            context.fill(Path(ellipseIn: sun), with: .color(night ? .white : .yellow))
            if night {
                for i in 1...45 {
                    let x = Double(i * 79 % 101) * w / 101
                    let y = Double(i * i * 13 % 103) * h / 180
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.6, height: 1.6)), with: .color(.white))
                }
            }
            for i in 0..<4 {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: h))
                for j in 0...80 {
                    let x = CGFloat(j) / 80
                    let y = 0.59 + CGFloat(i) * 0.098 + 0.08 * sin(x * 5 + CGFloat(i) * 2.1) + 0.018 * sin(14 * x)
                    path.addLine(to: CGPoint(x: w * x, y: h * y))
                }
                path.addLine(to: CGPoint(x: w, y: h))
                path.closeSubpath()
                context.fill(path, with: .color((night ? Color.black : Color.indigo).opacity(0.32 + Double(i) * 0.17)))
            }
        }
    }
}
