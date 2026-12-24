import SwiftUI

/// The way a shield responds to a tap.
public enum ShieldMaterial: Sendable {
    /// A traveling wave that refracts the enclosed view.
    case liquid
    /// Branching fractures that fade after the impact.
    case glass
}

/// An interactive spherical shield around a SwiftUI view.
///
/// The content is clipped to the shield. Leave a little space around it
/// to make the transparent rim visible.
public struct ProtectionShield<Content: View>: View {
    private let material: ShieldMaterial
    private let autoplay: Bool
    private let content: Content

    /// Creates a shield that reacts to taps and optionally plays a two-hit demo.
    public init(
        material: ShieldMaterial = .liquid,
        autoplay: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.material = material
        self.autoplay = autoplay
        self.content = content()
    }

    @State private var field = ImpactField()
    private var impacts: [Impact] { field.impacts }
    @State private var lastTap: Date?

    public var body: some View {
        GeometryReader { geometry in
            let side = geometry.size.width
            TimelineView(.animation(paused: impacts.isEmpty)) { timeline in
                let now = timeline.date
                let offset = side * 0.06
                content
                    .frame(width: side, height: side)
                    // Keep the layer full-size even when the protected view has transparent margins.
                    .background(.cyan.opacity(0.025))
                    .layerEffect(
                        ShaderLibrary.bundle(.module).shieldSurface(
                            .float(side), .float(material == .liquid ? 1 : 0),
                            sample(0, at: now), sample(1, at: now), sample(2, at: now)
                        ), maxSampleOffset: CGSize(width: offset, height: offset)
                    )
                    .overlay {
                        if material == .glass {
                            Fractures(impacts: impacts, now: now)
                        }
                    }
                    .clipShape(.circle)
            }
            .contentShape(.circle)
            .onTapGesture { point in
                strike(SIMD2(Float(2 * point.x / side - 1), Float(2 * point.y / side - 1)))
                lastTap = .now
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Shield", bundle: .module))
            .accessibilityHint(Text("Triggers an impact at the center", bundle: .module))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                strike(.zero)
                lastTap = .now
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .onChange(of: material) { field = ImpactField() }
        .task(id: impacts.last?.start) {
            guard !impacts.isEmpty else { return }
            try? await Task.sleep(for: .seconds(1.4))
            if !Task.isCancelled { field = ImpactField() }
        }
        .task(id: Demo(playing: autoplay, material: material, lastTap: lastTap)) {
            guard autoplay else { return }
            let resume = lastTap?.addingTimeInterval(1.8)
            let delay = max(0.2, resume?.timeIntervalSinceNow ?? 0)
            try? await Task.sleep(for: .seconds(delay))
            while !Task.isCancelled {
                strike([-0.86, 0.02])
                try? await Task.sleep(for: .seconds(0.47))
                guard !Task.isCancelled else { return }
                strike([-0.46, -0.72])
                try? await Task.sleep(for: .seconds(1.45))
            }
        }
    }

    private struct Demo: Equatable {
        let playing: Bool
        let material: ShieldMaterial
        let lastTap: Date?
    }

    private func strike(_ point: SIMD2<Float>) {
        field.strike(point, material: material)
    }

    private func sample(_ index: Int, at now: Date) -> Shader.Argument {
        guard index < impacts.count else { return .float4(0, 0, 0, -1) }
        let hit = impacts[index]
        return .float4(hit.normal.x, hit.normal.y, hit.normal.z, Float(max(0, now.timeIntervalSince(hit.start))))
    }
}
