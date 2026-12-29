import PremiereEffects
import SwiftUI

@main
struct GalleryApp: App {
    var body: some Scene {
        WindowGroup {
            Gallery()
                .preferredColorScheme(.dark)
        }
    }
}

/// The groups match the folders of the package.
enum EffectGroup: CaseIterable {
    case interactions, elements, lenses, materials, transitions

    var name: LocalizedStringKey {
        switch self {
        case .interactions: "Interactions"
        case .elements: "Elements"
        case .lenses: "Lenses"
        case .materials: "Materials"
        case .transitions: "Transitions"
        }
    }

    var symbol: String {
        switch self {
        case .interactions: "hand.tap"
        case .elements: "flame"
        case .lenses: "camera.aperture"
        case .materials: "sparkles"
        case .transitions: "circle.lefthalf.filled"
        }
    }
}

struct Gallery: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Shows every group when nothing is selected.
    @State private var selection: EffectGroup?

    var body: some View {
        NavigationStack {
            ScrollView {
                // Live previews off screen go away and stop using the GPU.
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(EffectGroup.allCases, id: \.self) { group in
                        if selection == nil || selection == group {
                            Label(group.name, systemImage: group.symbol)
                                .font(.title3.bold())
                                .padding(.top, 14)
                                .accessibilityAddTraits(.isHeader)
                            samples(in: group)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom)
            }
            .safeAreaInset(edge: .top, spacing: 0) { GroupPicker(selection: $selection) }
            .navigationTitle("Premiere Effects")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    @ViewBuilder
    private func samples(in group: EffectGroup) -> some View {
        switch group {
        case .interactions:
            SampleLink("Shield", hint: "Liquid & glass") {
                ProtectionShield {
                    Circle().fill(.white).colorEffect(ShaderLibrary.shieldCore(.boundingRect))
                        .scaleEffect(0.74)
                }
            } destination: {
                ShieldStudy()
            }
        case .elements:
            Subheading("Fire & Smoke")
            SampleLink("Fire", hint: "Volumetric flame") {
                Fire(isPaused: true)
            } destination: {
                FireStudy()
            }
            SampleLink("Fireball", hint: "Swing it through live smoke") {
                Fireball(style: .smooth, autoplay: !reduceMotion)
            } destination: {
                FireballStudy()
            }
            SampleLink("Explosion", hint: "Fire, soot & embers") {
                Explosion(style: .smooth, autoplay: !reduceMotion)
            } destination: {
                ExplosionStudy()
            }
            SampleLink("Incense", hint: "A thread of curling smoke") {
                IncenseStick(tip: UnitPoint(x: 0.5, y: 0.85))
                    .overlay { Incense(from: UnitPoint(x: 0.5, y: 0.85), isPaused: reduceMotion) }
                    .background(.black)
                    .clipShape(.rect(cornerRadius: 16))
            } destination: {
                IncenseStudy()
            }
            Subheading("Ice")
            SampleLink("Frozen Splash", hint: "Boiling water in icy air") {
                WinterEvening()
                    .overlay { FrozenSplash(floor: 0.8, autoplay: !reduceMotion) }
                    .clipShape(.rect(cornerRadius: 16))
            } destination: {
                FrozenSplashStudy()
            }
        case .lenses:
            SampleLink("Anamorphic Flare", hint: "Blue streaks like a movie") {
                NightDrive(isPaused: true).anamorphicFlare(hasBars: false)
                    .clipShape(.rect(cornerRadius: 16))
            } destination: {
                FlareStudy(lens: .anamorphic)
            }
            SampleLink("Streak Flare", hint: "Rays from every light") {
                NightDrive(isPaused: true).streakFlare(rays: 6)
                    .clipShape(.rect(cornerRadius: 16))
            } destination: {
                FlareStudy(lens: .streak)
            }
        case .materials:
            SampleLink("Foil", hint: "Iridescent finish") {
                FoilCard(position: 0.55)
                    .rotationEffect(.degrees(-12))
            } destination: {
                FoilStudy()
            }
        case .transitions:
            SampleLink("Iris", hint: "Circular reveal") {
                Landscape(night: false)
                    .overlay { Landscape(night: true).offset(x: 48).clipShape(.circle) }
                    .clipShape(.circle)
            } destination: {
                IrisStudy()
            }
        }
    }
}

/// Filters the gallery by group. Tap the selected group again to show everything.
private struct GroupPicker: View {
    @Binding var selection: EffectGroup?

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                chip("All", symbol: "square.grid.2x2", isSelected: selection == nil) { selection = nil }
                ForEach(EffectGroup.allCases, id: \.self) { group in
                    chip(group.name, symbol: group.symbol, isSelected: selection == group) {
                        selection = selection == group ? nil : group
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
    }

    private func chip(
        _ title: LocalizedStringKey, symbol: String, isSelected: Bool, action: @escaping () -> Void
    ) -> some View {
        Button {
            withAnimation(.snappy) { action() }
        } label: {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .foregroundStyle(isSelected ? .black : .white)
                .background(isSelected ? .white : .clear, in: .capsule)
                .glassEffect(.regular.interactive(), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct Subheading: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct SampleLink<Preview: View, Destination: View>: View {
    let name: LocalizedStringKey
    let hint: LocalizedStringKey
    let preview: Preview
    let destination: () -> Destination

    init(
        _ name: LocalizedStringKey, hint: LocalizedStringKey,
        @ViewBuilder preview: () -> Preview, @ViewBuilder destination: @escaping () -> Destination
    ) {
        self.name = name
        self.hint = hint
        self.preview = preview()
        self.destination = destination
    }

    var body: some View {
        NavigationLink {
            destination()
                .navigationTitle(name)
                .navigationBarTitleDisplayMode(.inline)
        } label: {
            HStack(spacing: 14) {
                preview.frame(width: 110, height: 110)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(name).font(.title2.bold())
                    Text(hint).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(16)
            .background(.white.opacity(0.08), in: .rect(cornerRadius: 26))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

#Preview { Gallery() }
