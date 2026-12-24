import Foundation
import Testing
import simd

@testable import PremiereEffects

@Suite("Shield")
struct ShieldTests {
    @Test("A central tap faces the viewer")
    func center() {
        let impact = Impact(point: .zero, material: .liquid)
        #expect(impact.normal == SIMD3<Float>(0, 0, 1))
        #expect(impact.cracks.isEmpty)
    }

    @Test(
        "Taps map to unit normals on the visible hemisphere",
        arguments: [
            SIMD2<Float>(0.6, -0.4), SIMD2<Float>(1, 0), SIMD2<Float>(-1.001, 0.01),
        ])
    func projection(point: SIMD2<Float>) {
        let hit = Impact(point: point, material: .liquid)
        #expect(abs(length(hit.normal) - 1) < 0.00001)
        #expect(hit.normal.z >= 0)
        #expect(hit.normal.x.sign == point.x.sign)
        #expect(hit.normal.y.sign == point.y.sign)
    }

    @Test("A fourth hit replaces the oldest shader input")
    func capacity() {
        var field = ImpactField()
        for x: Float in [0, 0.25, 0.5, 0.75] {
            field.strike([x, 0], material: .liquid)
        }
        #expect(field.impacts.count == 3)
        #expect(abs(field.impacts[0].normal.x - 0.25) < 0.00001)
        #expect(abs(field.impacts[2].normal.x - 0.75) < 0.00001)
    }

    @Test("Glass fragments stay inside the shield and start before the fade")
    func glass() {
        let hit = Impact(point: [-0.75, 0.2], material: .glass)
        #expect(!hit.cracks.isEmpty)
        #expect(
            hit.cracks.allSatisfy { crack in
                length_squared(crack.a) <= 1.00001 && length_squared(crack.b) <= 1.00001
                    && crack.width > 0 && (0..<1).contains(crack.delay)
            })
    }
}
