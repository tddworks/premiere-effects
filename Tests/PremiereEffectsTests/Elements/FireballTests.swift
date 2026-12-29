import CoreGraphics
import Testing
import simd

@testable import PremiereEffects

@Suite("Fireball")
struct FireballTests {
    @Test(
        arguments: [
            CGSize(width: 440, height: 956), CGSize(width: 956, height: 440), CGSize(width: 110, height: 110),
            CGSize(width: 20, height: 3000), CGSize(width: 1, height: 1),
        ])
    func `should fill a view of any size with smoke`(size: CGSize) {
        let grid = FluidGrid(size: size)
        #expect(grid.width > 0 && grid.width.isMultiple(of: 8))
        #expect(grid.height > 0 && grid.height.isMultiple(of: 8))
        #expect(grid.depth > 0 && grid.depth.isMultiple(of: 4))
        #expect(grid.width * grid.height * grid.depth <= 1_000_000)
    }

    @Test func `should let smoke drift past the edges of the view`() {
        let grid = FluidGrid(size: CGSize(width: 440, height: 956))
        #expect(grid.cell(at: [0.5, 0.5, 0]) == grid.cells / 2)
        let corner = grid.cell(at: [1, 1, 0])
        #expect(corner.x < grid.cells.x && corner.y < grid.cells.y)
        #expect(abs(corner.x - grid.cells.x / 2 - grid.visible.x / 2) < 0.001)
    }

    @Test func `should light under the finger and then trail behind it`() {
        var emitter = Emitter()
        emitter.follow([0.1, 0.2], dt: 1 / 60)
        #expect(emitter.isBurning)
        #expect(emitter.position == [0.1, 0.2] && emitter.previous == emitter.position)
        emitter.follow([0.9, 0.2], dt: 1 / 60)
        #expect(emitter.previous.x == 0.1)
        #expect(emitter.position.x > 0.1 && emitter.position.x < 0.9)
    }

    @Test func `should go out when the finger lifts`() {
        var emitter = Emitter()
        emitter.follow([0.3, 0.3], dt: 1 / 60)
        emitter.follow(nil, dt: 1 / 60)
        #expect(!emitter.isBurning)
        #expect(emitter.previous == emitter.position)
    }

    @Test func `should stay in view when swinging by itself`() {
        for i in 0..<500 {
            let point = Emitter.swing(at: Float(i) * 0.1)
            #expect((0.1...0.9).contains(point.x) && (0.1...0.9).contains(point.y))
        }
    }

    @Test func `should rest until it is touched`() {
        var ball = SwingingBall()
        #expect(ball.isResting)
        ball.target = [0.5, 0.5]
        #expect(!ball.isResting)
    }

    @Test func `should rest only when the last smoke has cleared`() {
        var ball = SwingingBall()
        ball.target = [0.5, 0.5]
        _ = ball.advance(dt: 1 / 60)
        ball.target = nil
        for _ in 0..<300 { _ = ball.advance(dt: 1 / 60) }
        #expect(!ball.isResting)
        for _ in 0..<900 { _ = ball.advance(dt: 1 / 60) }
        #expect(ball.isResting)
    }

    @Test func `should never rest while it swings by itself`() {
        var ball = SwingingBall()
        ball.autoplay = true
        #expect(!ball.isResting)
    }
}
