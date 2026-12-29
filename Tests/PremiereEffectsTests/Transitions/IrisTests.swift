import SwiftUI
import Testing

@testable import PremiereEffects

@Suite("Iris")
struct IrisTests {
    private let rect = CGRect(x: 11, y: 37, width: 320, height: 180)

    @Test func `should hide everything when the iris is closed`() {
        #expect(IrisMask(origin: .center, progress: 0).path(in: rect).isEmpty)
    }

    @Test func `should open from the chosen point until every corner is visible`() {
        for origin in [UnitPoint.center, .topLeading, .bottomTrailing, UnitPoint(x: 0.8, y: 0.1)] {
            let path = IrisMask(origin: origin, progress: 1).path(in: rect)
            #expect(abs(path.boundingRect.midX - (rect.minX + origin.x * rect.width)) < 0.001)
            #expect(abs(path.boundingRect.midY - (rect.minY + origin.y * rect.height)) < 0.001)
            for x in [rect.minX + 0.1, rect.maxX - 0.1] {
                for y in [rect.minY + 0.1, rect.maxY - 0.1] {
                    #expect(path.contains(CGPoint(x: x, y: y)))
                }
            }
        }
    }
}
