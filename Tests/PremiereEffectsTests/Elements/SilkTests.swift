import CoreGraphics
import Metal
import Testing
import simd

@testable import PremiereEffects

/// Renders real frames, because smooth edges come from the shaders.
@Suite("Incense smoke", .enabled(if: MTLCreateSystemDefaultDevice() != nil))
@MainActor
struct SilkTests {
    private let width = 440
    private let height = 600

    @Test func `should melt into the dark without jagged edges`() throws {
        let image = try render(seconds: 6)
        var roughness = 0.0
        var light = 0.0
        for y in 1..<height - 1 {
            for x in 1..<width - 1 {
                let center = image[y * width + x]
                let around =
                    image[y * width + x - 1] + image[y * width + x + 1] + image[(y - 1) * width + x]
                    + image[(y + 1) * width + x]
                roughness += abs(center - around / 4)
                light += center
            }
        }
        #expect(light > 0)
        #expect(roughness / light < 0.02)
    }

    @Test func `should rise from the tip and leave the air below it clear`() throws {
        let image = try render(seconds: 3)
        let tip = Int(0.86 * Double(height))
        let above = image[..<((tip - 20) * width)].reduce(0, +)
        let below = image[((tip + 20) * width)...].reduce(0, +)
        #expect(above > 1000)
        #expect(below == 0)
    }

    @Test func `should keep an even thread when a frame arrives late`() throws {
        func stem(_ image: [Double]) -> [Double] {
            // The calm part of the thread, just above the tip.
            (Int(0.62 * Double(height))..<Int(0.8 * Double(height))).map { y in
                image[(y * width)..<((y + 1) * width)].reduce(0, +)
            }
        }
        let rows = try stem(render(seconds: 3, lateFrames: [150, 158, 166]))
        for (above, below) in zip(rows, rows.dropFirst(4)) { #expect(abs(above - below) < 0.12 * max(above, below)) }
    }

    /// The brightness of each pixel, from 0 to 255. Late frames take twice as long as the others.
    private func render(seconds: Double, lateFrames: Set<Int> = []) throws -> [Double] {
        let pipelines = try #require(FluidPipelines.shared(for: .silk))
        let size = CGSize(width: width / 2, height: height / 2)
        let simulation = try #require(
            FluidSimulation(grid: FluidGrid(size: size), look: .silk, pipelines: pipelines))
        let queue = try #require(pipelines.device.makeCommandQueue())
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: FluidPipelines.pixelFormat, width: width, height: height, mipmapped: false)
        descriptor.usage = .renderTarget
        descriptor.storageMode = .shared
        let texture = try #require(pipelines.device.makeTexture(descriptor: descriptor))

        var stick = SmolderingStick()
        for frame in 0..<Int(seconds * 60) {
            let buffer = try #require(queue.makeCommandBuffer())
            let dt: Float = lateFrames.contains(frame) ? 1 / 30 : 1 / 60
            simulation.step(stick.advance(dt: dt), dt: dt, in: buffer)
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
        texture.getBytes(&pixels, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return pixels.map { Double($0.w) }
    }
}
