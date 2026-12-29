import CoreGraphics
import Foundation
import ImageIO
import Metal
import simd

// Compiled together with the solver's sources by preview-blast.sh.
let arguments = CommandLine.arguments
let device = MTLCreateSystemDefaultDevice()!
let queue = device.makeCommandQueue()!
let source = try String(contentsOfFile: arguments[1], encoding: .utf8)
let pipelines = try FluidPipelines(device: device, library: device.makeLibrary(source: source, options: nil))

// Change these lines to preview another script, size or moment.
let size = CGSize(width: 956, height: 538)
let look = Blast.look
var script = Blast()
script.size = [956, 538]
script.detonate(at: [0.2, 0.62], toward: normalize([1, -0.16]))
let floor: Float? = 0.8
let moments = [4, 10, 20, 36, 55, 80, 110, 150, 210]

let simulation = FluidSimulation(grid: FluidGrid(size: size), look: look, pipelines: pipelines)!
simulation.floor = floor
let (width, height) = (Int(size.width * 1.25), Int(size.height * 1.25))
let descriptor = MTLTextureDescriptor.texture2DDescriptor(
    pixelFormat: FluidPipelines.pixelFormat, width: width, height: height, mipmapped: false)
descriptor.usage = .renderTarget
descriptor.storageMode = .shared
let texture = device.makeTexture(descriptor: descriptor)!
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func context(_ width: Int, _ height: Int, _ data: UnsafeMutableRawPointer?) -> CGContext {
    CGContext(
        data: data, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
}

let cell = CGSize(width: 800, height: (800 * size.height / size.width).rounded())
let sheet = context(2400, Int(cell.height) * 3, nil)
sheet.setFillColor(CGColor(srgbRed: 0.13, green: 0.14, blue: 0.13, alpha: 1))
sheet.fill(CGRect(x: 0, y: 0, width: 2400, height: cell.height * 3))
var seconds = 0.0
for frame in 0...moments.last! {
    let buffer = queue.makeCommandBuffer()!
    simulation.step(script.advance(dt: 1 / 60), dt: 1 / 60, in: buffer)
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = texture
    pass.colorAttachments[0].loadAction = .clear
    pass.colorAttachments[0].storeAction = .store
    pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
    simulation.draw(pass, in: buffer)
    buffer.commit()
    buffer.waitUntilCompleted()
    seconds += buffer.gpuEndTime - buffer.gpuStartTime
    guard let index = moments.firstIndex(of: frame) else { continue }
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    let image = pixels.withUnsafeMutableBytes { bytes in
        texture.getBytes(
            bytes.baseAddress!, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return context(width, height, bytes.baseAddress).makeImage()!
    }
    let origin = CGPoint(x: CGFloat(index % 3) * cell.width, y: CGFloat(2 - index / 3) * cell.height)
    sheet.draw(image, in: CGRect(origin: origin, size: cell))
}
let output = URL(fileURLWithPath: arguments[2])
let file = CGImageDestinationCreateWithURL(output as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(file, sheet.makeImage()!, nil)
guard CGImageDestinationFinalize(file) else { fatalError("Couldn't write \(output.path)") }
print(output.path, String(format: "%.1f ms of GPU time per frame", seconds / Double(moments.last! + 1) * 1000))
