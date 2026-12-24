import Foundation
import simd

struct ImpactField {
    // The shader accepts three simultaneous wave fronts, oldest first.
    private(set) var impacts: [Impact] = []

    mutating func strike(_ point: SIMD2<Float>, material: ShieldMaterial) {
        if impacts.count == 3 { impacts.removeFirst() }
        impacts.append(Impact(point: point, material: material))
    }
}

struct Impact {
    let start = Date()
    let normal: SIMD3<Float>
    let cracks: [Crack]

    init(point: SIMD2<Float>, material: ShieldMaterial) {
        normal = normalize(SIMD3(point, sqrt(max(0, 1 - length_squared(point)))))
        cracks = material == .glass ? Crack.pattern(at: normal) : []
    }
}
