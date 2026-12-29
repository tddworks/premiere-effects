import CoreGraphics
import Metal
import Testing
import simd

@testable import PremiereEffects

/// Renders real frames before and after a view changes size, such as when a phone turns.
@Suite("Resizing", .enabled(if: MTLCreateSystemDefaultDevice() != nil))
@MainActor
struct ResizeTests {
    @Test func `should keep the smoke of a blast when the view changes size`() throws {
        var blast = Blast()
        blast.size = [220, 300]
        blast.detonate(at: [0.5, 0.5])
        // Fire rises, so turn while all of it is still in the picture.
        try expectSmokeToSurvive(blast, .smooth, after: 20)
    }

    @Test func `should keep the cloud of a frozen splash when the view changes size`() throws {
        var throwing = Throw()
        throwing.size = [220, 300]
        throwing.toss(from: [0.5, 0.6])
        try expectSmokeToSurvive(throwing, .frost)
    }

    @Test func `should keep the thread of incense when the view changes size`() throws {
        try expectSmokeToSurvive(SmolderingStick(), .silk)
    }

    private func expectSmokeToSurvive<Script: FluidScript>(
        _ script: Script, _ variant: FluidPipelines.Variant, after frames: Int = 60
    ) throws {
        var script = script
        let pipelines = try #require(FluidPipelines.shared(for: variant))
        let queue = try #require(pipelines.device.makeCommandQueue())
        let tall = try #require(
            FluidSimulation(
                grid: FluidGrid(size: CGSize(width: 220, height: 300)), look: Script.look, pipelines: pipelines))
        for _ in 0..<frames { try step(tall, &script, queue) }
        let before = try light(tall, CGSize(width: 220, height: 300), queue)

        let wide = try #require(
            FluidSimulation(
                grid: FluidGrid(size: CGSize(width: 300, height: 220)), look: Script.look, pipelines: pipelines))
        let buffer = try #require(queue.makeCommandBuffer())
        wide.inherit(from: tall, in: buffer)
        buffer.commit()
        try step(wide, &script, queue)
        let after = try light(wide, CGSize(width: 300, height: 220), queue)
        #expect(before > 0)
        #expect(after > 0.6 * before && after < 1.5 * before)
    }

    private func step<Script: FluidScript>(
        _ simulation: FluidSimulation, _ script: inout Script, _ queue: MTLCommandQueue
    ) throws {
        let buffer = try #require(queue.makeCommandBuffer())
        simulation.step(script.advance(dt: 1 / 60), dt: 1 / 60, in: buffer)
        buffer.commit()
    }

    /// How much of the picture is covered.
    private func light(_ simulation: FluidSimulation, _ size: CGSize, _ queue: MTLCommandQueue) throws -> Double {
        let (width, height) = (Int(size.width), Int(size.height))
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: FluidPipelines.pixelFormat, width: width, height: height, mipmapped: false)
        descriptor.usage = .renderTarget
        descriptor.storageMode = .shared
        let texture = try #require(simulation.device.makeTexture(descriptor: descriptor))
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        let buffer = try #require(queue.makeCommandBuffer())
        simulation.draw(pass, in: buffer)
        buffer.commit()
        buffer.waitUntilCompleted()
        var pixels = [SIMD4<UInt8>](repeating: .zero, count: width * height)
        texture.getBytes(&pixels, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return pixels.reduce(0) { $0 + Double($1.w) }
    }
}
