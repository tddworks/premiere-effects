import Testing

@testable import PremiereEffects

struct FoilTests {
    @Test("Foil clamps the light position and intensity")
    func clamping() {
        let left = Foil(position: -0.2, intensity: 1.1)
        let right = Foil(position: 2, intensity: -2)
        #expect(left.position == 0)
        #expect(left.intensity == 1)
        #expect(right.position == 1)
        #expect(right.intensity == 0)
    }
}
