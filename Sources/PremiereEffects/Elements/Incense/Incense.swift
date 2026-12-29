import SwiftUI

/// A thread of smoke that rises from a point, folds and curls.
///
/// The smoke is woven from hundreds of soft filaments. They spread into a veil and shine where they gather.
/// Drag through it to stir the air.
/// It adds light to the views behind, so place it over something dark.
public struct Incense: View {
    private let tip: UnitPoint
    private let tint: Color
    private let breeze: Double
    private let isPaused: Bool

    /// Creates a thread of smoke.
    ///
    /// - Parameters:
    ///   - tip: Where the smoke rises from.
    ///   - tint: The color of the smoke.
    ///   - breeze: The wind from -1, a steady draft to the left, to 1. Zero is still air.
    ///   - isPaused: Whether the smoke holds still. A new view shows smoke that has already risen.
    public init(
        from tip: UnitPoint = UnitPoint(x: 0.5, y: 0.86), tint: Color = Color(red: 0.72, green: 0.74, blue: 1),
        breeze: Double = 0, isPaused: Bool = false
    ) {
        self.tip = tip
        self.tint = tint
        self.breeze = breeze
        self.isPaused = isPaused
    }

    @Environment(\.self) private var environment
    @GestureState private var finger: CGPoint?
    @State private var isVisible = false

    public var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let color = tint.resolve(in: environment)
            FluidView(
                size: size, tint: SIMD3(color.linearRed, color.linearGreen, color.linearBlue),
                isPaused: isPaused || !isVisible, holdsStill: isPaused && isVisible, script: SmolderingStick()
            ) { stick in
                stick.tip = SIMD2(Float(tip.x), Float(tip.y))
                stick.breeze = Float(breeze)
                stick.finger = finger.map {
                    SIMD2(Float($0.x / max(1, size.width)), Float($0.y / max(1, size.height)))
                }
            }
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0).updating($finger) { drag, finger, _ in
                    finger = drag.location
                })
        }
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Incense smoke", bundle: .module))
        .accessibilityAddTraits(.isImage)
    }
}
