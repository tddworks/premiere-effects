import MetalKit
import SwiftUI

#if os(macOS)
    private typealias PlatformViewRepresentable = NSViewRepresentable
#else
    private typealias PlatformViewRepresentable = UIViewRepresentable
#endif

/// Plays a script through the simulation, at a size chosen by SwiftUI.
struct FluidView<Script: FluidScript>: PlatformViewRepresentable {
    let size: CGSize
    /// Where the ground begins, from 0 at the top to 1 at the bottom.
    var floor: Float?
    /// The linear color of silky smoke.
    var tint = SIMD3<Float>(1, 1, 1)
    /// Stays the same for the life of the view.
    var style = SmokeStyle.original
    let isPaused: Bool
    /// Whether a paused view shows a developed picture instead of an empty one.
    var holdsStill = false
    let script: Script
    /// Passes the latest input to the running script.
    let update: (inout Script) -> Void

    func makeCoordinator() -> FluidRenderer<Script> {
        FluidRenderer(script: script, pipelines: .shared(for: Script.look.medium.variant ?? style.variant))
    }

    private func makeView(_ renderer: FluidRenderer<Script>) -> MTKView {
        let view = MTKView(frame: .zero, device: renderer.device)
        view.colorPixelFormat = FluidPipelines.pixelFormat
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        view.preferredFramesPerSecond = 60
        view.autoResizeDrawable = false
        view.delegate = renderer
        #if os(macOS)
            view.layer?.isOpaque = false
        #else
            view.isOpaque = false
            view.backgroundColor = .clear
        #endif
        return view
    }

    private func update(_ view: MTKView, _ renderer: FluidRenderer<Script>) {
        update(&renderer.script)
        renderer.resize(to: size)
        renderer.floor = floor
        renderer.tint = tint
        // Clouds are soft, so draw fewer pixels than the display has and let the layer enlarge them.
        let scale = Script.look.medium == .silk ? 1.6 : 1.25
        let pixels = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        if pixels.width > 0, pixels.height > 0, view.drawableSize != pixels { view.drawableSize = pixels }
        view.isPaused = isPaused
        if isPaused && holdsStill { renderer.drawStill(in: view) }
    }

    #if os(macOS)
        func makeNSView(context: Context) -> MTKView { makeView(context.coordinator) }
        func updateNSView(_ view: MTKView, context: Context) { update(view, context.coordinator) }
    #else
        func makeUIView(context: Context) -> MTKView { makeView(context.coordinator) }
        func updateUIView(_ view: MTKView, context: Context) { update(view, context.coordinator) }
    #endif
}

@MainActor
final class FluidRenderer<Script: FluidScript>: NSObject, MTKViewDelegate {
    var script: Script
    var floor: Float?
    var tint = SIMD3<Float>(1, 1, 1)
    var device: MTLDevice? { pipelines?.device }

    private let pipelines: FluidPipelines?
    private let queue: MTLCommandQueue?
    private var simulation: FluidSimulation?
    private var lastFrame: CFTimeInterval?
    /// Whether there is something to see.
    private var isDeveloped = false

    init(script: Script, pipelines: FluidPipelines?) {
        self.script = script
        self.pipelines = pipelines
        queue = pipelines?.device.makeCommandQueue()
    }

    func resize(to size: CGSize) {
        guard size.width > 0, size.height > 0, let pipelines else { return }
        let grid = FluidGrid(size: size)
        if simulation?.grid != grid {
            let old = simulation
            simulation = FluidSimulation(grid: grid, look: Script.look, pipelines: pipelines)
            // Keep the smoke when the view changes size, for example as the phone turns.
            if let old, let simulation, let buffer = queue?.makeCommandBuffer() {
                simulation.inherit(from: old, in: buffer)
                buffer.commit()
            }
            isDeveloped = old != nil && isDeveloped
        }
    }

    /// Draws a view that holds still. A new one skips ahead first, so that it doesn't stay empty.
    func drawStill(in view: MTKView) {
        guard !isDeveloped, let simulation, view.drawableSize.width > 0 else { return }
        isDeveloped = true
        simulation.tint = tint
        simulation.floor = floor
        for _ in 0..<12 {
            guard let buffer = queue?.makeCommandBuffer() else { return }
            for _ in 0..<15 { simulation.step(script.advance(dt: 1 / 30), dt: 1 / 30, in: buffer) }
            buffer.commit()
        }
        view.draw()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        // The last frame stays on screen while nothing burns.
        guard !script.isResting, let simulation, let buffer = queue?.makeCommandBuffer(),
            let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable
        else { return }
        let now = CACurrentMediaTime()
        // Slow the smoke down rather than take unstable leaps after a pause or a dropped frame.
        let dt = Float(min(max(now - (lastFrame ?? 0), 1.0 / 240), 1.0 / 30))
        lastFrame = now
        isDeveloped = true
        simulation.floor = floor
        simulation.tint = tint
        simulation.step(script.advance(dt: dt), dt: dt, in: buffer)
        simulation.draw(pass, in: buffer)
        buffer.present(drawable)
        buffer.commit()
    }
}

extension SmokeStyle {
    var variant: FluidPipelines.Variant { self == .smooth ? .smooth : .original }
}

extension FluidPipelines {
    /// Compiling the shaders takes a moment, so every effect shares them.
    @MainActor static func shared(for variant: Variant) -> FluidPipelines? {
        switch variant {
        case .original: original
        case .smooth: smooth
        case .frost: frost
        case .silk: silk
        }
    }

    @MainActor private static let original = compile(.original)
    @MainActor private static let smooth = compile(.smooth)
    @MainActor private static let frost = compile(.frost)
    @MainActor private static let silk = compile(.silk)

    private static func compile(_ variant: Variant) -> FluidPipelines? {
        guard let device = MTLCreateSystemDefaultDevice(), let library = library(for: device) else { return nil }
        return try? FluidPipelines(device: device, library: library, variant: variant)
    }

    private static func library(for device: MTLDevice) -> MTLLibrary? {
        if let library = try? device.makeDefaultLibrary(bundle: .module) { return library }
        // `swift build` before Swift 6.4 copies the shaders without compiling them.
        guard let url = Bundle.module.url(forResource: "Fluid", withExtension: "metal"),
            let source = try? String(contentsOf: url, encoding: .utf8)
        else { return nil }
        return try? device.makeLibrary(source: source, options: nil)
    }
}
