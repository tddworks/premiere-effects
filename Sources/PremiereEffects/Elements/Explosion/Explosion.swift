import SwiftUI

/// An explosion that goes off wherever you touch.
///
/// Tap for a burst that rises, or swipe to throw the fire in a direction. Burning fragments and embers fly out,
/// then smoke thins and drifts away. The background is transparent. Show one large explosion at a time,
/// since the simulation keeps the GPU busy until the smoke clears.
public struct Explosion: View {
    private let style: SmokeStyle
    private let floor: Double?
    private let autoplay: Bool

    /// Creates a view that explodes when touched and optionally repeats by itself.
    ///
    /// - Parameters:
    ///   - style: How smoke and fire are rendered.
    ///   - floor: Where the ground begins, from 0 at the top to 1 at the bottom of the view. Fire lights the
    ///     ground and embers come to rest on it. Leave it out for an explosion in open air.
    ///   - autoplay: Whether blasts go off by themselves.
    public init(style: SmokeStyle = .original, floor: Double? = nil, autoplay: Bool = false) {
        self.style = style
        self.floor = floor
        self.autoplay = autoplay
    }

    @State private var touch: Touch?
    @State private var isVisible = false

    public var body: some View {
        GeometryReader { geometry in
            let size = SIMD2(Float(max(1, geometry.size.width)), Float(max(1, geometry.size.height)))
            FluidView(
                size: geometry.size, floor: floor.map { Float($0) }, style: style, isPaused: !isVisible,
                script: TouchedBlast(seen: touch)
            ) { script in
                script.blast.autoplay = autoplay
                script.blast.size = size
                script.receive(touch)
            }
            .id(style)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0).onEnded { drag in
                    let start = SIMD2(Float(drag.startLocation.x), Float(drag.startLocation.y))
                    detonate(at: start / size, toward: Swipe.aim(from: drag.translation))
                })
        }
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Explosion", bundle: .module))
        .accessibilityHint(Text("Sets off an explosion in the center", bundle: .module))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { detonate(at: [0.5, 0.5], toward: nil) }
    }

    private func detonate(at point: SIMD2<Float>, toward direction: SIMD2<Float>?) {
        touch = Touch(count: (touch?.count ?? 0) + 1, point: point, direction: direction)
    }
}

/// Passes touches on, each one once.
struct TouchedBlast: FluidScript {
    static let look = Blast.look

    var blast = Blast()
    private var last: Touch?

    /// A script that starts over, for example in a new style, ignores the touch that came before it.
    init(seen touch: Touch? = nil) {
        last = touch
    }

    var isResting: Bool { blast.isResting }

    mutating func receive(_ touch: Touch?) {
        guard let touch, touch != last else { return }
        last = touch
        if let direction = touch.direction {
            blast.detonate(at: touch.point, toward: direction)
        } else {
            blast.detonate(at: touch.point)
        }
    }

    mutating func advance(dt: Float) -> FluidSource { blast.advance(dt: dt) }
}
