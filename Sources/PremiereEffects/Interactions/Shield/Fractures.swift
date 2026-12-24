import SwiftUI
import simd

struct Crack {
    let a, b: SIMD2<Float>
    let width: Float
    let brightness: Float
    let delay: Float

    // Grow on the tangent plane, then wrap every vertex onto the sphere.
    // Generate the fracture only once, so its branches stay fixed during the fade.
    static func pattern(at normal: SIMD3<Float>) -> [Crack] {
        let axis = abs(normal.x) < 0.9 ? SIMD3<Float>(1, 0, 0) : SIMD3<Float>(0, 1, 0)
        let u = normalize(cross(normal, axis))
        let v = cross(normal, u)
        func project(_ point: SIMD2<Float>) -> SIMD2<Float>? {
            let r = length(point)
            let surface = normal * cos(r) + (point.x * u + point.y * v) * (sin(r) / max(0.001, r))
            return surface.z >= 0 ? SIMD2(surface.x, surface.y) : nil
        }

        var segments = [Crack]()
        func grow(from start: SIMD2<Float>, angle: Float, span: Float, depth: Int) {
            var point = start
            var direction = angle
            let steps = depth == 0 ? 8 : 4
            for i in 0..<steps {
                direction += .random(in: -0.38...0.38)
                let step = span * .random(in: 0.55...1.45) / Float(steps)
                let end = point + SIMD2(cos(direction), sin(direction)) * step
                guard let a = project(point), let b = project(end) else { return }
                let taper = 1 - Float(i) / Float(steps)
                let width: Float = depth == 0 ? 0.0075 : 0.004
                segments.append(
                    Crack(
                        a: a, b: b, width: width * (0.18 + taper),
                        brightness: .random(in: 0.24...0.9), delay: length(point) * 0.23))
                if depth == 0 && i < 6 && Bool.random() {
                    let fork: Float = Bool.random() ? 0.8 : -0.8
                    grow(from: end, angle: direction + fork, span: span * .random(in: 0.15...0.48), depth: 1)
                }
                point = end
            }
        }

        for i in 0..<17 {
            let angle = (Float(i) + .random(in: -0.35...0.35)) * 2 * .pi / 17
            grow(from: .zero, angle: angle, span: .random(in: 0.22...1.08), depth: 0)
        }
        return segments
    }
}

struct Fractures: View {
    let impacts: [Impact]
    let now: Date

    var body: some View {
        Canvas { context, size in
            let radius = size.width / 2
            context.translateBy(x: radius, y: radius)
            context.scaleBy(x: radius, y: radius)
            context.blendMode = .plusLighter
            for hit in impacts {
                let t = Float(now.timeIntervalSince(hit.start))
                let fade = min(1, (1.35 - t) * 2.3)
                guard fade > 0 else { continue }
                for crack in hit.cracks where t > crack.delay {
                    let progress = min(1, (t - crack.delay) * 38)
                    let end = crack.a + (crack.b - crack.a) * progress
                    var path = Path()
                    path.move(to: CGPoint(crack.a))
                    path.addLine(to: CGPoint(end))
                    let shimmer = exp(-abs(t - crack.delay - 0.08) * 10)
                    let strength = Double((crack.brightness + shimmer) * fade)
                    let width = CGFloat(crack.width)
                    context.stroke(path, with: .color(.cyan.opacity(0.12 * strength)), lineWidth: width * 4)
                    context.stroke(path, with: .color(.white.opacity(min(1, strength))), lineWidth: width)
                    // A sliver of reflected light on one side of the fracture.
                    if crack.brightness > 0.6 {
                        let delta = end - crack.a
                        let facet = crack.a + 0.36 * delta + 0.23 * SIMD2(-delta.y, delta.x)
                        path.addLine(to: CGPoint(facet))
                        path.closeSubpath()
                        context.fill(path, with: .color(.cyan.opacity(strength * 0.14)))
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}

extension CGPoint {
    fileprivate init(_ point: SIMD2<Float>) {
        self.init(x: CGFloat(point.x), y: CGFloat(point.y))
    }
}
