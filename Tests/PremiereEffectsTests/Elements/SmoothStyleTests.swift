import CoreGraphics
import Metal
import Testing
import simd

@testable import PremiereEffects

/// Renders real frames, because the pixel patterns come from the shaders.
@Suite("Smooth style", .enabled(if: MTLCreateSystemDefaultDevice() != nil))
@MainActor
struct SmoothStyleTests {
    enum Effect: CaseIterable {
        case explosion, fireball
    }

    @Test(arguments: Effect.allCases)
    func `should show far less of a pixel pattern than the original style`(effect: Effect) throws {
        let original = try pattern(in: render(effect, .original))
        let smooth = try pattern(in: render(effect, .smooth))
        #expect(original > 0)
        #expect(smooth < original / 3)
    }

    @Test(arguments: Effect.allCases)
    func `should burn as brightly as the original style`(effect: Effect) throws {
        func brightness(_ image: [SIMD4<UInt8>]) -> Double {
            image.reduce(0) { $0 + Double(max($1.x, $1.z)) } / Double(image.count)
        }
        let original = try brightness(render(effect, .original))
        let smooth = try brightness(render(effect, .smooth))
        #expect(abs(smooth / original - 1) < 0.3)
    }

    private let width = 275
    private let height = 375

    /// How much the brighter of red and blue alternates from one pixel to the next, where smoke or fire is visible.
    private func pattern(in image: [SIMD4<UInt8>]) -> Double {
        func light(_ x: Int, _ y: Int) -> Double {
            let pixel = image[y * width + x]
            return Double(max(pixel.x, pixel.z))
        }
        var total = 0.0
        for y in 1..<height - 1 {
            for x in 1..<width - 1 {
                let corners = light(x - 1, y - 1) + light(x + 1, y - 1) + light(x - 1, y + 1) + light(x + 1, y + 1)
                let sides = light(x - 1, y) + light(x + 1, y) + light(x, y - 1) + light(x, y + 1)
                total += abs(4 * light(x, y) + corners - 2 * sides) / 16
            }
        }
        return total / Double(width * height)
    }

    private func render(_ effect: Effect, _ style: SmokeStyle) throws -> [SIMD4<UInt8>] {
        switch effect {
        case .explosion:
            var blast = Blast()
            blast.size = [220, 300]
            blast.detonate(at: [0.5, 0.6])
            return try render(blast, style)
        case .fireball:
            var ball = SwingingBall()
            ball.autoplay = true
            return try render(ball, style)
        }
    }

    /// Draws the effect while it burns, without embers, which are sharp on purpose.
    private func render<Script: FluidScript>(_ script: Script, _ style: SmokeStyle) throws -> [SIMD4<UInt8>] {
        var script = script
        let pipelines = try #require(FluidPipelines.shared(for: style.variant))
        let simulation = try #require(
            FluidSimulation(
                grid: FluidGrid(size: CGSize(width: 220, height: 300)), look: Script.look, pipelines: pipelines))
        let queue = try #require(pipelines.device.makeCommandQueue())
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: FluidPipelines.pixelFormat, width: width, height: height, mipmapped: false)
        descriptor.usage = .renderTarget
        descriptor.storageMode = .shared
        let texture = try #require(pipelines.device.makeTexture(descriptor: descriptor))

        for _ in 0..<70 {
            let buffer = try #require(queue.makeCommandBuffer())
            var source = script.advance(dt: 1 / 60)
            source.embers = 0
            simulation.step(source, dt: 1 / 60, in: buffer)
            buffer.commit()
        }
        let buffer = try #require(queue.makeCommandBuffer())
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        simulation.draw(pass, in: buffer)
        buffer.commit()
        buffer.waitUntilCompleted()

        var pixels = [SIMD4<UInt8>](repeating: .zero, count: width * height)
        texture.getBytes(
            &pixels, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return pixels
    }
}
