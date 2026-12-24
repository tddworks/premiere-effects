import SwiftUI

extension AnyTransition {
    /// Reveals or conceals a view with a circle centered at a unit point.
    public static func iris(from origin: UnitPoint = .center) -> AnyTransition {
        .modifier(
            active: IrisClip(origin: origin, progress: 0),
            identity: IrisClip(origin: origin, progress: 1)
        )
    }
}

private struct IrisClip: ViewModifier {
    let origin: UnitPoint
    let progress: CGFloat

    func body(content: Content) -> some View {
        content.clipShape(IrisMask(origin: origin, progress: progress))
    }
}

struct IrisMask: Shape {
    let origin: UnitPoint
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard progress > 0 else { return Path() }
        let x = rect.minX + rect.width * origin.x
        let y = rect.minY + rect.height * origin.y
        let dx = max(rect.maxX - x, x - rect.minX)
        let dy = max(rect.maxY - y, y - rect.minY)
        let radius = hypot(dx, dy) * min(1, progress)
        return Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
    }
}
