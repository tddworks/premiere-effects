import CoreGraphics
import Foundation
import ImageIO
import Metal

// Renders the logo with Metal. Usage: render <Logo.metal> <output.png or folder> <size> [time] [clear] [frames]
struct Logo {
    var size: SIMD2<Float>
    var time: Float
    var strands: UInt32 = 360
    var steps: UInt32 = 900
    var hasBackdrop: UInt32
}

let arguments = CommandLine.arguments
guard arguments.count >= 4, let size = Int(arguments[3]) else {
    fatalError("usage: render <Logo.metal> <output.png or folder> <size> [time] [clear] [frames]")
}
let start = arguments.count > 4 ? Float(arguments[4]) ?? 0 : 0
let isClear = arguments.contains("clear")
let frames = arguments.count > 6 ? Int(arguments[6]) ?? 1 : 1

let device = MTLCreateSystemDefaultDevice()!
let queue = device.makeCommandQueue()!
let library = try device.makeLibrary(source: String(contentsOfFile: arguments[1], encoding: .utf8), options: nil)

func texture(_ format: MTLPixelFormat, _ mode: MTLStorageMode) -> MTLTexture {
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: format, width: size, height: size, mipmapped: false)
    descriptor.usage = [.renderTarget, .shaderRead]
    descriptor.storageMode = mode
    return device.makeTexture(descriptor: descriptor)!
}
func pipeline(_ vertex: String, _ fragment: String, _ format: MTLPixelFormat, adds: Bool) throws
    -> MTLRenderPipelineState
{
    let descriptor = MTLRenderPipelineDescriptor()
    descriptor.vertexFunction = library.makeFunction(name: vertex)
    descriptor.fragmentFunction = library.makeFunction(name: fragment)
    let target = descriptor.colorAttachments[0]!
    target.pixelFormat = format
    target.isBlendingEnabled = adds
    target.destinationRGBBlendFactor = adds ? .one : .zero
    target.destinationAlphaBlendFactor = adds ? .one : .zero
    return try device.makeRenderPipelineState(descriptor: descriptor)
}
let smoke = texture(.rgba16Float, .private)
let output = texture(.bgra8Unorm, .shared)
let blots = try pipeline("logoVertex", "logoFragment", .rgba16Float, adds: true)
let resolve = try pipeline("logoScreen", "logoResolve", .bgra8Unorm, adds: false)

for frame in 0..<frames {
    var logo = Logo(
        size: SIMD2(Float(size), Float(size)), time: start + Float(frame) / 60, hasBackdrop: isClear ? 0 : 1)
    let buffer = queue.makeCommandBuffer()!
    for (target, state, vertices, instances) in [
        (smoke, blots, 4, Int(logo.strands * logo.steps)), (output, resolve, 3, 1),
    ] {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        pass.colorAttachments[0].storeAction = .store
        let encoder = buffer.makeRenderCommandEncoder(descriptor: pass)!
        encoder.setRenderPipelineState(state)
        encoder.setVertexBytes(&logo, length: MemoryLayout<Logo>.stride, index: 0)
        encoder.setFragmentBytes(&logo, length: MemoryLayout<Logo>.stride, index: 0)
        encoder.setFragmentTexture(target === output ? smoke : nil, index: 0)
        encoder.drawPrimitives(
            type: vertices == 4 ? .triangleStrip : .triangle, vertexStart: 0, vertexCount: vertices,
            instanceCount: instances)
        encoder.endEncoding()
    }
    buffer.commit()
    buffer.waitUntilCompleted()

    var pixels = [UInt8](repeating: 0, count: size * size * 4)
    output.getBytes(&pixels, bytesPerRow: size * 4, from: MTLRegionMake2D(0, 0, size, size), mipmapLevel: 0)
    let context = CGContext(
        data: &pixels, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: (isClear ? CGImageAlphaInfo.premultipliedFirst : .noneSkipFirst).rawValue
            | CGBitmapInfo.byteOrder32Little.rawValue)!
    let path = frames == 1 ? arguments[2] : arguments[2] + String(format: "/%04d.png", frame)
    let file = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(file, context.makeImage()!, nil)
    guard CGImageDestinationFinalize(file) else { fatalError("Couldn't write \(path)") }
}
