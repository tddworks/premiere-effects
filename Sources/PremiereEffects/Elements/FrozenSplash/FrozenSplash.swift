import SwiftUI

/// Boiling water thrown into icy air, where it turns into a cloud before it lands.
///
/// Tap to throw a cup overhead, or swipe to throw it in a direction. Each droplet draws a streak of vapor,
/// the streaks merge into a drifting cloud, and what is left falls as glittering ice. The background is
/// transparent. Show one large splash at a time, since the simulation keeps the GPU busy until the cloud clears.
public struct FrozenSplash: View {
    private let floor: Double?
    private let autoplay: Bool

    /// Creates a view that throws water when touched and optionally repeats by itself.
    ///
    /// - Parameters:
    ///   - floor: Where the ground begins, from 0 at the top to 1 at the bottom of the view. Ice comes to rest on it.
    ///   - autoplay: Whether cups are thrown by themselves.
    public init(floor: Double? = nil, autoplay: Bool = false) {
        self.floor = floor
        self.autoplay = autoplay
    }

    @State private var touch: Touch?
    @State private var isVisible = false

    public var body: some View {
        GeometryReader { geometry in
            let size = SIMD2(Float(max(1, geometry.size.width)), Float(max(1, geometry.size.height)))
            FluidView(
                size: geometry.size, floor: floor.map { Float($0) }, isPaused: !isVisible,
                script: TouchedThrow(seen: touch)
            ) { script in
                script.throwing.autoplay = autoplay
                script.throwing.size = size
                script.receive(touch)
            }
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0).onEnded { drag in
                    let start = SIMD2(Float(drag.startLocation.x), Float(drag.startLocation.y))
                    toss(from: start / size, toward: Swipe.aim(from: drag.translation))
                })
        }
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Frozen splash", bundle: .module))
        .accessibilityHint(Text("Throws boiling water into icy air", bundle: .module))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { toss(from: [0.5, 0.6], toward: nil) }
    }

    private func toss(from point: SIMD2<Float>, toward direction: SIMD2<Float>?) {
        touch = Touch(count: (touch?.count ?? 0) + 1, point: point, direction: direction)
    }
}

/// Passes touches on, each one once.
struct TouchedThrow: FluidScript {
    static let look = Throw.look

    var throwing = Throw()
    private var last: Touch?

    /// A script that starts over, for example in a new style, ignores the touch that came before it.
    init(seen touch: Touch? = nil) {
        last = touch
    }

    var isResting: Bool { throwing.isResting }

    mutating func receive(_ touch: Touch?) {
        guard let touch, touch != last else { return }
        last = touch
        if let direction = touch.direction {
            throwing.toss(from: touch.point, toward: direction)
        } else {
            throwing.toss(from: touch.point)
        }
    }

    mutating func advance(dt: Float) -> FluidSource { throwing.advance(dt: dt) }
}
