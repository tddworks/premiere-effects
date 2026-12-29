import PhotosUI
import PremiereEffects
import SwiftUI

struct FlareStudy: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let lens: Lens
    @State private var rays = 6
    @State private var amount = 1.0
    @State private var spin = Angle.degrees(45)
    @State private var choice: PhotosPickerItem?
    @State private var photo: Image?

    enum Lens: Hashable {
        case anamorphic, streak
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black
            GeometryReader { geometry in
                picture(hasBars: geometry.size.width > geometry.size.height)
                    .contentShape(.rect)
                    .gesture(
                        DragGesture(minimumDistance: 0).onChanged { drag in
                            withAnimation(.interactiveSpring) {
                                amount = min(1, max(0, drag.location.x / geometry.size.width * 1.15))
                                spin = .degrees(45 + 90 * (drag.location.y / geometry.size.height - 0.5))
                            }
                        }
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Strength of the lens")
                    .accessibilityValue(amount.formatted(.percent.precision(.fractionLength(0))))
                    .accessibilityAdjustableAction { direction in
                        amount = min(1, max(0, amount + (direction == .increment ? 0.1 : -0.1)))
                    }
            }

            VStack(spacing: 20) {
                Label(
                    lens == .anamorphic ? "Drag sideways to turn the lens up" : "Drag to turn the star",
                    systemImage: "camera.aperture"
                )
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
                .allowsHitTesting(false)
                HStack(spacing: 14) {
                    if lens == .streak {
                        Picker("Number of rays", selection: $rays) {
                            ForEach([2, 4, 6, 8], id: \.self) { Text("\($0)").tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .padding(6)
                        .glassEffect()
                        .frame(maxWidth: 236)
                    }

                    PhotosPicker(selection: $choice, matching: .images) {
                        Image(systemName: "photo").frame(width: 28, height: 34)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Choose a photo")
                }
            }
            .padding(.bottom, 44)
        }
        .ignoresSafeArea()
        .task(id: choice) {
            if let data = try? await choice?.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                photo = Image(uiImage: image)
            }
        }
    }

    @ViewBuilder
    private func picture(hasBars: Bool) -> some View {
        switch lens {
        case .anamorphic: scene.anamorphicFlare(amount: amount, hasBars: hasBars)
        case .streak: scene.streakFlare(amount: max(0.15, amount), rays: rays, angle: spin)
        }
    }

    @ViewBuilder
    private var scene: some View {
        if let photo {
            Color.clear.overlay { photo.resizable().scaledToFill() }.clipped()
        } else {
            NightDrive(isPaused: reduceMotion)
        }
    }
}

/// Headlights, street lamps and wet asphalt.
struct NightDrive: View {
    var isPaused = false
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: isPaused)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000)
            GeometryReader { geometry in
                // The scene is soft and its shader is slow, so draw fewer pixels and enlarge them.
                let scale = max(1, displayScale / 1.25)
                Rectangle().fill(.white)
                    .frame(width: geometry.size.width / scale, height: geometry.size.height / scale)
                    .colorEffect(ShaderLibrary.nightDrive(.boundingRect, .float(isPaused ? 3 : time)))
                    .drawingGroup()
                    .scaleEffect(scale, anchor: .topLeading)
            }
        }
    }
}

#Preview { FlareStudy(lens: .anamorphic) }
