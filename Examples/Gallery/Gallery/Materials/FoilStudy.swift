import PremiereEffects
import SwiftUI

struct FoilStudy: View {
    @State private var position = 0.44

    var body: some View {
        VStack(spacing: 48) {
            FoilCard(position: position)
                .rotation3DEffect(.degrees((position - 0.5) * 32), axis: (0, 1, 0))
                .overlay {
                    GeometryReader { geo in
                        Color.clear.contentShape(.rect)
                            .gesture(
                                DragGesture(minimumDistance: 0).onChanged { gesture in
                                    position = min(1, max(0, gesture.location.x / geo.size.width))
                                })
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Light position")
                .accessibilityValue(position.formatted(.percent))
                .accessibilityAdjustableAction { direction in
                    position = min(1, max(0, position + (direction == .increment ? 0.1 : -0.1)))
                }
            Label("Drag across the card", systemImage: "hand.draw")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: 460)
        .padding(30)
    }
}

struct FoilCard: View {
    let position: Double

    var body: some View {
        GeometryReader { geo in
            let unit = geo.size.width / 16
            RoundedRectangle(cornerRadius: unit)
                .fill(.gray)
                .foil(position: position)
                .overlay(alignment: .topLeading) {
                    VStack(alignment: .leading) {
                        HStack {
                            Image(systemName: "sparkles").font(.system(size: unit * 1.8))
                            Spacer()
                            Text("01 / 03").font(.system(size: unit * 0.66, design: .monospaced))
                        }
                        Spacer()
                        Text("Premiere").font(.system(size: unit * 1.8, weight: .bold, design: .rounded))
                        Text("ALL ACCESS").font(.system(size: unit * 0.56, weight: .medium)).tracking(unit * 0.2)
                    }
                    .foregroundStyle(.black.opacity(0.83))
                    .padding(unit)
                }
        }
        .aspectRatio(1.58, contentMode: .fit)
    }
}
