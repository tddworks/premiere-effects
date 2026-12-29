import SwiftUI

/// A ball of blue fire that you swing around with a finger or pointer.
///
/// The air is simulated in three dimensions, so smoke curls, collides and drifts upward.
/// The background is transparent. Show one large fireball at a time, since the simulation
/// keeps the GPU busy while the view is on screen.
public struct Fireball: View {
    private let style: SmokeStyle
    private let autoplay: Bool

    /// Creates a fireball that follows drags and optionally swings by itself between them.
    ///
    /// - Parameters:
    ///   - style: How smoke and fire are rendered.
    ///   - autoplay: Whether the ball swings while nobody touches it.
    public init(style: SmokeStyle = .original, autoplay: Bool = false) {
        self.style = style
        self.autoplay = autoplay
    }

    @GestureState private var touch: CGPoint?
    @State private var isVisible = false

    public var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            FluidView(size: size, style: style, isPaused: !isVisible, script: SwingingBall()) { ball in
                ball.autoplay = autoplay
                ball.target = touch.map {
                    SIMD2(Float($0.x / max(1, size.width)), Float($0.y / max(1, size.height)))
                }
            }
            .id(style)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0).updating($touch) { drag, touch, _ in
                    touch = drag.location
                })
        }
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Fireball", bundle: .module))
        .accessibilityAddTraits(.isImage)
    }
}
