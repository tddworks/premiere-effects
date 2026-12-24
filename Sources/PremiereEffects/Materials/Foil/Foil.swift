import SwiftUI

extension View {
    /// Adds iridescent foil. Move the light from 0 to 1 using a drag or animation.
    public func foil(position: Double, intensity: Double = 0.85) -> some View {
        modifier(Foil(position: position, intensity: intensity))
    }
}

struct Foil: Animatable {
    var position: Double
    var intensity: Double

    init(position: Double, intensity: Double) {
        self.position = min(max(position, 0), 1)
        self.intensity = min(max(intensity, 0), 1)
    }

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(position, intensity) }
        set { (position, intensity) = (newValue.first, newValue.second) }
    }

}

extension Foil: ViewModifier {
    func body(content: Content) -> some View {
        content.colorEffect(
            ShaderLibrary.bundle(.module).foilSurface(
                .boundingRect, .float(position), .float(intensity)
            ))
    }
}
