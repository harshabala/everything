import SwiftUI
import MetalKit

class MetalView: MTKView {
    var eventHandler: ((NSEvent) -> Void)?

    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) { eventHandler?(event) }
    override func mouseDragged(with event: NSEvent) { eventHandler?(event) }
    override func mouseUp(with event: NSEvent) { eventHandler?(event) }
    override func mouseMoved(with event: NSEvent) { eventHandler?(event) }
    override func scrollWheel(with event: NSEvent) { eventHandler?(event) }
    override func keyDown(with event: NSEvent) { eventHandler?(event) }
    override func keyUp(with event: NSEvent) { eventHandler?(event) }
}

struct ContentView: NSViewRepresentable {
    @ObservedObject private var coordinator: AppCoordinator

    init() {
        self.coordinator = AppCoordinator.shared
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> MTKView {
        let mtkView = MetalView()
        if let device = MTLCreateSystemDefaultDevice() {
            mtkView.device = device
        }
        mtkView.preferredFramesPerSecond = 60
        mtkView.colorPixelFormat = .bgra8Unorm_srgb
        mtkView.depthStencilPixelFormat = .depth32Float
        mtkView.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        mtkView.framebufferOnly = false // lets the renderer read back frames for screenshots
        mtkView.enableSetNeedsDisplay = false // draw continuously at preferredFramesPerSecond; true only redraws on invalidation
        mtkView.isPaused = false

        let renderer = Renderer(metalView: mtkView)
        context.coordinator.renderer = renderer
        mtkView.delegate = renderer
        mtkView.eventHandler = context.coordinator.handleEvent

        RendererBridge.shared.renderer = renderer
        RendererBridge.shared.bind(to: coordinator)

        return mtkView
    }

    func updateNSView(_ nsView: MTKView, context: Context) {}

    @MainActor
    class Coordinator {
        var renderer: Renderer?

        func handleEvent(_ event: NSEvent) {
            renderer?.handleEvent(event)
        }
    }
}
