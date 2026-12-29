import Testing

@testable import PremiereEffects

@Suite("Foil")
struct FoilTests {
    @Test func `should keep the light on the foil when it is moved too far`() {
        let left = Foil(position: -0.2, intensity: 1.1)
        let right = Foil(position: 2, intensity: -2)
        #expect(left.position == 0)
        #expect(left.intensity == 1)
        #expect(right.position == 1)
        #expect(right.intensity == 0)
    }
}
