import Foundation
import Metal
import simd

/// The number of cells that fill a view. Cells are cubes, and the volume is a slab facing the viewer.
struct FluidGrid: Equatable {
    /// The part of the slab that extends past each pair of edges, so smoke drifts out of view before it is cut off.
    static let overscan: Float = 1.1

    let width, height, depth: Int

    init(size: CGSize) {
        let short = max(1, min(size.width, size.height))
        let long = max(short, max(size.width, size.height))
        // Small previews need fewer cells. Very long views lower the detail to limit memory.
        let detail = min(96, max(40, short / 3.6), 208 * short / long)
        // Threadgroups are 8 × 8 × 4, so whole groups cover the volume.
        func cells(_ length: CGFloat, _ group: Int) -> Int {
            max(group, Int((length / CGFloat(group)).rounded()) * group)
        }
        width = cells(detail * size.width / short, 8)
        height = cells(detail * size.height / short, 8)
        depth = cells(detail * 0.42, 4)
    }

    var cells: SIMD3<Float> { SIMD3(Float(width), Float(height), Float(depth)) }
    var visible: SIMD2<Float> { SIMD2(Float(width), Float(height)) / Self.overscan }

    /// Converts a point in unit coordinates to a cell. A z of zero lies on the middle plane.
    func cell(at unit: SIMD3<Float>) -> SIMD3<Float> {
        cells / 2 + SIMD3(unit.x - 0.5, unit.y - 0.5, unit.z) * SIMD3(visible, Float(depth))
    }
}

/// The fire that enters the air during one step. Positions are in unit coordinates of the view,
/// with z running from -0.5 at the front of the slab to 0.5 at the back.
struct FluidSource {
    var from = SIMD3<Float>(0.5, 0.5, 0)
    var to = SIMD3<Float>(0.5, 0.5, 0)
    /// The size of the fire, as a fraction of the short side of the view.
    var radius: Float = 0.062
    var strength: Float = 0
    /// How much the gas has left to burn. Orange fire stays bright until this runs out, so more fuel burns longer.
    var fuel: Float = 1.25
    /// How fast burning gas grows, per second.
    var expansion: Float = 0
    /// How strongly hot gas swirls.
    var churn: Float = 0
    /// Small pieces that burn on their own. At most four burn at once.
    var fragments: [Fragment] = []
    /// The chance that each idle ember is thrown into the air.
    var embers: Float = 0
    /// Boiling water that leaves a cup during this step, from `from` to `to`.
    var pour: Pour?
    /// The wind that vapor drifts with, in short sides of the view per second.
    var breeze = SIMD2<Float>(0, 0)
    /// Where a thread of smoke begins.
    var thread: SIMD3<Float>?

    struct Pour {
        /// Counts the cups, so that no two splashes look alike.
        var cup: Int
        /// How much of the cup was empty before and after the step.
        var from, to: Float
        /// The direction the water flies in at both ends of the step.
        var fromWay, toWay: SIMD2<Float>
    }

    struct Fragment {
        var from, to: SIMD3<Float>
        var radius: Float
    }
}

/// What fills the air, which decides how it is drawn.
enum Medium {
    /// Burning gas and its smoke.
    case fire
    /// Water that freezes into vapor and ice.
    case frost
    /// Silky strands of smoke.
    case silk

    /// The shaders this medium needs, unless the effect offers a choice.
    var variant: FluidPipelines.Variant? {
        switch self {
        case .fire: nil
        case .frost: .frost
        case .silk: .silk
        }
    }
}

/// How a fire colors its smoke and cools down.
struct FluidLook {
    /// Blue fire cools at a steady share per second. Orange fire burns this much fuel per second.
    let cooling: Float
    let blaze, lift, clearing: Float
    var medium = Medium.fire

    /// Blue fire with dense grey smoke.
    static let azure = FluidLook(cooling: 0.62, blaze: 0, lift: 1, clearing: 0.13)
    /// Orange fire with dark, thinning soot.
    static let blaze = FluidLook(cooling: 1, blaze: 1, lift: 0.7, clearing: 0.4)
}

extension FluidLook {
    /// White vapor that hangs in cold air.
    static let frost = FluidLook(cooling: 0.7, blaze: 0, lift: 0.9, clearing: 0.1, medium: .frost)
    /// Warm air that carries a thread of smoke. The solver only moves the air.
    static let silk = FluidLook(cooling: 1.5, blaze: 0, lift: 0.1, clearing: 0.9, medium: .silk)
}

/// Decides what burns as time passes.
protocol FluidScript {
    static var look: FluidLook { get }
    /// Whether nothing visible is left, so the simulation can stop.
    var isResting: Bool { get }
    mutating func advance(dt: Float) -> FluidSource
}

/// The layout matches `Fluid` in Fluid.metal.
private struct FluidUniforms {
    var grid, from, to, motion, view, burst, look, fire: SIMD4<Float>
}

/// The layout matches `Pour` in Fluid.metal.
private struct PourUniforms {
    var ways: SIMD4<Float> = .zero
    var progress: SIMD4<Float> = .zero
}

/// The layout matches `Carry` in Fluid.metal.
private struct CarryUniforms {
    var from, to, scale: SIMD4<Float>
}

/// The layout matches `Silk` in Fluid.metal.
private struct SilkUniforms {
    var tip: SIMD4<Float> = .zero
    var tint: SIMD4<Float> = .zero
    /// The newest row, rows, filaments, and whether the thread is burning.
    var rows: SIMD4<UInt32> = .zero
}

/// Kernels read the front texture while they write the back one.
private struct DoubleBuffer {
    var front, back: MTLTexture

    mutating func swap() {
        (front, back) = (back, front)
    }
}

/// Solves airflow in three dimensions and carries smoke and heat through it.
@MainActor
final class FluidSimulation {
    private static let emberCount = 1600
    private static let fragmentLimit = 4
    /// Filaments in the thread, and points along each. One row of points leaves the tip each step.
    private static let silkFilaments = 320
    private static let silkRows = 448
    private static let dropletCount = 3200
    /// The time until the last droplet of a cup has frozen and melted away.
    private static let dropletTime: Float = 7

    let grid: FluidGrid
    var device: MTLDevice { pipelines.device }
    /// Where the ground begins, from 0 at the top to 1 at the bottom of the view.
    var floor: Float?
    private let embers: MTLBuffer
    private let pipelines: FluidPipelines
    private var velocity, pressure, smoke, light: DoubleBuffer
    private let moved, curl, divergence: MTLTexture
    private var uniforms: FluidUniforms
    private var time: Float = 0
    private var isNew = true
    /// Droplets, and the vapor they leave in each cell during a step. Only frost needs them.
    private let droplets, vapor: MTLBuffer?
    private var lastPour: Float?
    /// The points along every filament of smoke. Only silk needs them.
    private let silk: MTLBuffer?
    private var silkUniforms = SilkUniforms()
    /// The linear color of silky smoke.
    var tint = SIMD3<Float>(1, 1, 1)
    /// Holds the smoke before its dither is blended away.
    private var canvas: MTLTexture?

    init?(grid: FluidGrid, look: FluidLook, pipelines: FluidPipelines) {
        func texture(_ format: MTLPixelFormat, scale: Int = 1) -> MTLTexture? {
            let descriptor = MTLTextureDescriptor()
            descriptor.textureType = .type3D
            descriptor.pixelFormat = format
            descriptor.width = grid.width * scale
            descriptor.height = grid.height * scale
            descriptor.depth = grid.depth * scale
            descriptor.usage = [.shaderRead, .shaderWrite]
            descriptor.storageMode = .private
            return pipelines.device.makeTexture(descriptor: descriptor)
        }
        guard let v0 = texture(.rgba16Float), let v1 = texture(.rgba16Float),
            let p0 = texture(.r16Float), let p1 = texture(.r16Float),
            let s0 = texture(.rg16Float, scale: 2), let s1 = texture(.rg16Float, scale: 2),
            let l0 = texture(.rg16Float), let l1 = texture(.rg16Float),
            let moved = texture(.rg16Float, scale: 2), let curl = texture(.rgba16Float),
            let divergence = texture(.r16Float),
            // Each ember holds two vectors. Zero means it is waiting for a blast.
            let embers = pipelines.device.makeBuffer(
                bytes: [SIMD4<Float>](repeating: .zero, count: 2 * Self.emberCount),
                length: 2 * Self.emberCount * MemoryLayout<SIMD4<Float>>.stride)
        else { return nil }
        self.grid = grid
        self.embers = embers
        if look.medium == .silk {
            let count = Self.silkRows * Self.silkFilaments
            guard
                let silk = pipelines.device.makeBuffer(
                    bytes: [SIMD4<Float>](repeating: .zero, count: count),
                    length: count * MemoryLayout<SIMD4<Float>>.stride)
            else { return nil }
            self.silk = silk
        } else {
            silk = nil
        }
        if look.medium == .frost {
            let cells = 8 * grid.width * grid.height * grid.depth
            guard
                let droplets = pipelines.device.makeBuffer(
                    bytes: [SIMD4<Float>](repeating: .zero, count: 2 * Self.dropletCount),
                    length: 2 * Self.dropletCount * MemoryLayout<SIMD4<Float>>.stride),
                let vapor = pipelines.device.makeBuffer(
                    length: cells * MemoryLayout<UInt32>.stride, options: .storageModePrivate)
            else { return nil }
            (self.droplets, self.vapor) = (droplets, vapor)
        } else {
            (droplets, vapor) = (nil, nil)
        }
        self.pipelines = pipelines
        (velocity, pressure, smoke, light) = (
            DoubleBuffer(front: v0, back: v1), DoubleBuffer(front: p0, back: p1),
            DoubleBuffer(front: s0, back: s1), DoubleBuffer(front: l0, back: l1)
        )
        (self.moved, self.curl, self.divergence) = (moved, curl, divergence)
        let visible = grid.visible
        uniforms = FluidUniforms(
            grid: SIMD4(grid.cells, 0), from: .zero, to: .zero, motion: .zero,
            view: SIMD4(visible.x, visible.y, 2, 0), burst: .zero,
            look: SIMD4(look.blaze, look.cooling, look.lift, look.clearing), fire: .zero)
    }

    /// Continues where another simulation of the same look stopped, around the middle of the view.
    func inherit(from old: FluidSimulation, in buffer: MTLCommandBuffer) {
        guard !old.isNew, let encoder = buffer.makeComputeCommandEncoder() else { return }
        let ratio = Float(min(grid.width, grid.height)) / Float(min(old.grid.width, old.grid.height))
        var carry = CarryUniforms(
            from: SIMD4(old.grid.cells, 0), to: SIMD4(grid.cells, 0), scale: SIMD4(ratio, ratio, 1, 0))
        encoder.setBytes(&carry, length: MemoryLayout<CarryUniforms>.stride, index: 5)
        run("fluidClear", [pressure.front], encoder)
        if let vapor {
            encoder.setBuffer(vapor, offset: 0, index: 3)
            run("fluidDry", [smoke.front], encoder)
        }
        run("fluidCarry", [old.smoke.front, smoke.front], encoder)
        // Velocity counts in cells, so it scales with them.
        carry.scale.z = ratio
        encoder.setBytes(&carry, length: MemoryLayout<CarryUniforms>.stride, index: 5)
        run("fluidCarry", [old.velocity.front, velocity.front], encoder)

        // Embers and droplets hold a position and a velocity. Points on a thread hold only a position.
        for (source, target, stride) in [(old.embers, embers, 2), (old.droplets, droplets, 2), (old.silk, silk, 1)] {
            guard let source, let target, let pipeline = pipelines.kernels["fluidCarryPoints"] else { continue }
            var stride = UInt32(stride)
            encoder.setComputePipelineState(pipeline)
            encoder.setBuffer(source, offset: 0, index: 0)
            encoder.setBuffer(target, offset: 0, index: 1)
            encoder.setBytes(&stride, length: MemoryLayout<UInt32>.stride, index: 2)
            encoder.dispatchThreadgroups(
                MTLSize(width: target.length / MemoryLayout<SIMD4<Float>>.stride / 32, height: 1, depth: 1),
                threadsPerThreadgroup: MTLSize(width: 32, height: 1, depth: 1))
        }
        encoder.endEncoding()
        (time, lastPour, silkUniforms, isNew) = (old.time, old.lastPour, old.silkUniforms, false)
    }

    /// Advances the air and smoke by a time step.
    func step(_ source: FluidSource, dt: Float, in buffer: MTLCommandBuffer) {
        guard let encoder = buffer.makeComputeCommandEncoder() else { return }
        time += dt
        let short = Float(min(grid.width, grid.height))
        let from = grid.cell(at: source.from)
        let to = grid.cell(at: source.to)
        uniforms.grid.w = dt
        uniforms.from = SIMD4(from, source.radius * short)
        uniforms.to = SIMD4(to, source.strength)
        uniforms.motion = SIMD4((to - from) / max(dt, 0.001), time)
        uniforms.burst = SIMD4(source.expansion, source.embers, short, source.churn)
        uniforms.view.z = floor ?? 2
        uniforms.fire = SIMD4(source.fuel, source.breeze.x * short, source.breeze.y * short, 0)

        let burning = source.fragments.prefix(Self.fragmentLimit)
        uniforms.view.w = Float(burning.count)
        var fragments = [SIMD4<Float>](repeating: .zero, count: 2 * Self.fragmentLimit)
        for (i, fragment) in burning.enumerated() {
            fragments[2 * i] = SIMD4(grid.cell(at: fragment.from), max(1, fragment.radius * short))
            fragments[2 * i + 1] = SIMD4(grid.cell(at: fragment.to), 0)
        }
        encoder.setBytes(&fragments, length: MemoryLayout<SIMD4<Float>>.stride * fragments.count, index: 2)

        if isNew {
            // Textures start with undefined contents.
            for texture in [velocity.front, pressure.front, smoke.front] { run("fluidClear", [texture], encoder) }
            if let vapor {
                encoder.setBuffer(vapor, offset: 0, index: 3)
                run("fluidDry", [smoke.front], encoder)
            }
            isNew = false
        }
        run("fluidCurl", [velocity.front, curl], encoder)
        run("fluidForces", [velocity.front, curl, smoke.front, velocity.back], encoder)
        run("fluidDivergence", [velocity.back, divergence], encoder)
        for _ in 0..<14 {
            run("fluidPressure", [pressure.front, divergence, pressure.back], encoder)
            pressure.swap()
        }
        run("fluidProject", [velocity.back, pressure.front, velocity.front], encoder)
        // A thread is light enough to follow the breeze by itself.
        if source.breeze != .zero && silk == nil {
            run("fluidBreeze", [velocity.front, smoke.front, velocity.back], encoder)
            velocity.swap()
        }
        if pipelines.isSmooth {
            run("fluidAverage", [velocity.front, curl], encoder)
            run("fluidUnweave", [curl, velocity.front], encoder)
        }
        run("fluidAdvect", [smoke.front, velocity.front, moved], encoder)
        run("fluidSharpen", [smoke.front, velocity.front, moved, smoke.back], encoder)
        smoke.swap()
        freeze(source.pour, encoder)
        if silk != nil {
            spin(source.thread, encoder)
            encoder.endEncoding()
            return
        }
        run("fluidLight", [smoke.front, light.front], encoder)
        for stride: Float in [7, 4.5, 3, 1.7] {
            var stride = stride
            encoder.setBytes(&stride, length: MemoryLayout<Float>.stride, index: 1)
            run("fluidGlow", [light.front, light.back], encoder)
            light.swap()
        }
        if uniforms.look.x > 0, let pipeline = pipelines.kernels["fluidEmbers"] {
            encoder.setComputePipelineState(pipeline)
            encoder.setTexture(velocity.front, index: 0)
            encoder.setBytes(&uniforms, length: MemoryLayout<FluidUniforms>.stride, index: 0)
            encoder.setBuffer(embers, offset: 0, index: 1)
            encoder.dispatchThreadgroups(
                MTLSize(width: Self.emberCount / 32, height: 1, depth: 1),
                threadsPerThreadgroup: MTLSize(width: 32, height: 1, depth: 1))
        }
        encoder.endEncoding()
    }

    /// Lets the filaments follow the air, and adds a new row of points at the tip.
    private func spin(_ thread: SIMD3<Float>?, _ encoder: MTLComputeCommandEncoder) {
        guard let silk, let pipeline = pipelines.kernels["fluidSilk"] else { return }
        let next = (silkUniforms.rows.x + 1) % UInt32(Self.silkRows)
        silkUniforms.rows = SIMD4(next, UInt32(Self.silkRows), UInt32(Self.silkFilaments), thread == nil ? 0 : 1)
        if let thread {
            silkUniforms.tip = SIMD4(grid.cell(at: thread), 0.006 * Float(min(grid.width, grid.height)))
        }
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(velocity.front, index: 0)
        encoder.setBytes(&uniforms, length: MemoryLayout<FluidUniforms>.stride, index: 0)
        encoder.setBuffer(silk, offset: 0, index: 1)
        encoder.setBytes(&silkUniforms, length: MemoryLayout<SilkUniforms>.stride, index: 4)
        encoder.dispatchThreadgroups(
            MTLSize(width: Self.silkRows * Self.silkFilaments / 64, height: 1, depth: 1),
            threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
    }

    private func drawSilk(_ silk: MTLBuffer, _ encoder: MTLRenderCommandEncoder) {
        silkUniforms.tint = SIMD4(tint, 0)
        encoder.setRenderPipelineState(pipelines.render)
        encoder.setVertexBytes(&uniforms, length: MemoryLayout<FluidUniforms>.stride, index: 0)
        encoder.setVertexBuffer(silk, offset: 0, index: 1)
        encoder.setVertexBytes(&silkUniforms, length: MemoryLayout<SilkUniforms>.stride, index: 4)
        encoder.drawPrimitives(
            type: .triangleStrip, vertexStart: 0, vertexCount: 4,
            instanceCount: (Self.silkRows - 2) * Self.silkFilaments)
    }

    /// Moves the droplets and adds the vapor they leave behind to the air.
    private func freeze(_ pour: FluidSource.Pour?, _ encoder: MTLComputeCommandEncoder) {
        guard let droplets, let vapor, let pipeline = pipelines.kernels["fluidDroplets"] else { return }
        if pour != nil { lastPour = time }
        guard let lastPour, time - lastPour < Self.dropletTime else { return }
        var uniform = PourUniforms()
        if let pour {
            uniform.ways = SIMD4(pour.fromWay.x, pour.fromWay.y, pour.toWay.x, pour.toWay.y)
            uniform.progress = SIMD4(pour.from, pour.to, Float(pour.cup), 1)
        }
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(velocity.front, index: 0)
        encoder.setBytes(&uniforms, length: MemoryLayout<FluidUniforms>.stride, index: 0)
        encoder.setBuffer(droplets, offset: 0, index: 1)
        encoder.setBuffer(vapor, offset: 0, index: 3)
        encoder.setBytes(&uniform, length: MemoryLayout<PourUniforms>.stride, index: 4)
        encoder.dispatchThreadgroups(
            MTLSize(width: Self.dropletCount / 32, height: 1, depth: 1),
            threadsPerThreadgroup: MTLSize(width: 32, height: 1, depth: 1))
        run("fluidCondense", [smoke.front, smoke.back], encoder)
        smoke.swap()
    }

    /// Draws the smoke with premultiplied alpha.
    func draw(_ pass: MTLRenderPassDescriptor, in buffer: MTLCommandBuffer) {
        guard !isNew, let resolve = pipelines.resolve, let screen = pass.colorAttachments[0].texture,
            let canvas = canvas(matching: screen)
        else {
            drawSmoke(pass, in: buffer, embers: true)
            return
        }
        let offscreen = MTLRenderPassDescriptor()
        offscreen.colorAttachments[0].texture = canvas
        offscreen.colorAttachments[0].loadAction = silk == nil ? .dontCare : .clear
        offscreen.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        offscreen.colorAttachments[0].storeAction = .store
        drawSmoke(offscreen, in: buffer, embers: false)
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.setRenderPipelineState(resolve)
        encoder.setFragmentTexture(canvas, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        drawEmbers(encoder)
        encoder.endEncoding()
    }

    private func canvas(matching screen: MTLTexture) -> MTLTexture? {
        if let canvas, canvas.width == screen.width, canvas.height == screen.height { return canvas }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: FluidPipelines.canvasFormat, width: screen.width, height: screen.height, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .private
        canvas = pipelines.device.makeTexture(descriptor: descriptor)
        return canvas
    }

    private func drawSmoke(_ pass: MTLRenderPassDescriptor, in buffer: MTLCommandBuffer, embers: Bool) {
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        if let silk, !isNew {
            drawSilk(silk, encoder)
        } else if !isNew {
            encoder.setRenderPipelineState(pipelines.render)
            encoder.setFragmentTextures([smoke.front, light.front], range: 0..<2)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<FluidUniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            if embers { drawEmbers(encoder) }
        }
        encoder.endEncoding()
    }

    private func drawEmbers(_ encoder: MTLRenderCommandEncoder) {
        if let droplets, let pipeline = pipelines.droplets {
            encoder.setRenderPipelineState(pipeline)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<FluidUniforms>.stride, index: 0)
            encoder.setVertexBuffer(droplets, offset: 0, index: 1)
            encoder.drawPrimitives(
                type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: Self.dropletCount)
        }
        guard uniforms.look.x > 0 else { return }
        encoder.setRenderPipelineState(pipelines.embers)
        encoder.setVertexBytes(&uniforms, length: MemoryLayout<FluidUniforms>.stride, index: 0)
        encoder.setVertexBuffer(embers, offset: 0, index: 1)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: Self.emberCount)
    }

    /// Runs a kernel over its last texture.
    private func run(_ kernel: String, _ textures: [MTLTexture], _ encoder: MTLComputeCommandEncoder) {
        guard let pipeline = pipelines.kernels[kernel], let output = textures.last else { return }
        encoder.setComputePipelineState(pipeline)
        encoder.setTextures(textures, range: 0..<textures.count)
        encoder.setBytes(&uniforms, length: MemoryLayout<FluidUniforms>.stride, index: 0)
        encoder.dispatchThreadgroups(
            MTLSize(width: output.width / 8, height: output.height / 8, depth: output.depth / 4),
            threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 4))
    }
}

/// Compiled shaders, shared by every size of the simulation.
struct FluidPipelines {
    static let pixelFormat = MTLPixelFormat.bgra8Unorm
    static let canvasFormat = MTLPixelFormat.rgba16Float

    let device: MTLDevice
    /// The names that special versions of a function end with, in order of preference.
    enum Variant {
        case original, smooth, frost, silk

        var suffixes: [String] {
            switch self {
            case .original: []
            case .smooth: ["Smooth"]
            case .frost: ["Frost", "Smooth"]
            case .silk: ["Silk", "Smooth"]
            }
        }
    }

    let variant: Variant
    /// Whether to remove traces of the simulation grid, at a higher cost.
    var isSmooth: Bool { variant != .original }
    let kernels: [String: MTLComputePipelineState]
    let render, embers: MTLRenderPipelineState
    let resolve, droplets: MTLRenderPipelineState?

    init(device: MTLDevice, library: MTLLibrary, variant: Variant = .original) throws {
        self.device = device
        self.variant = variant
        let isSmooth = variant != .original
        let functions = Set(library.functionNames)
        /// The special version of a function, where there is one.
        func function(_ name: String) -> MTLFunction? {
            let special = variant.suffixes.map { name + $0 }.first(where: functions.contains)
            return library.makeFunction(name: special ?? name)
        }

        var kernels = [String: MTLComputePipelineState]()
        for name in functions where name.hasPrefix("fluid") {
            guard !name.hasSuffix("Smooth"), !name.hasSuffix("Frost") else { continue }
            guard let function = function(name), function.functionType == .kernel else { continue }
            kernels[name] = try device.makeComputePipelineState(function: function)
        }
        self.kernels = kernels
        let descriptor = MTLRenderPipelineDescriptor()
        let isSilk = variant == .silk
        descriptor.vertexFunction = library.makeFunction(name: isSilk ? "silkVertex" : "fluidVertex")
        descriptor.fragmentFunction = isSilk ? library.makeFunction(name: "silkFragment") : function("fluidFragment")
        descriptor.colorAttachments[0].pixelFormat = isSmooth ? Self.canvasFormat : Self.pixelFormat
        // Filaments add up, whatever their order.
        descriptor.colorAttachments[0].isBlendingEnabled = isSilk
        descriptor.colorAttachments[0].destinationRGBBlendFactor = isSilk ? .one : .zero
        descriptor.colorAttachments[0].destinationAlphaBlendFactor = isSilk ? .one : .zero
        render = try device.makeRenderPipelineState(descriptor: descriptor)
        descriptor.vertexFunction = library.makeFunction(name: "fluidVertex")
        descriptor.colorAttachments[0].isBlendingEnabled = false

        descriptor.colorAttachments[0].pixelFormat = Self.pixelFormat
        descriptor.fragmentFunction = library.makeFunction(name: isSilk ? "silkResolve" : "fluidResolve")
        resolve = isSmooth ? try device.makeRenderPipelineState(descriptor: descriptor) : nil

        // Embers add light on top of the smoke.
        descriptor.vertexFunction = library.makeFunction(name: "emberVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "emberFragment")
        descriptor.colorAttachments[0].isBlendingEnabled = true
        descriptor.colorAttachments[0].destinationRGBBlendFactor = .one
        descriptor.colorAttachments[0].destinationAlphaBlendFactor = .one
        embers = try device.makeRenderPipelineState(descriptor: descriptor)

        descriptor.vertexFunction = library.makeFunction(name: "dropletVertex")
        droplets = variant == .frost ? try device.makeRenderPipelineState(descriptor: descriptor) : nil
    }
}
