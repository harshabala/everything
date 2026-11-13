import Testing
import Foundation
import MetalKit
@testable import Everything

/// Opt-in: renders frames offscreen through the real Renderer and saves the last one as PNG.
/// Touches app singletons, so isolate the home directory:
/// CFFIXED_USER_HOME=/tmp/x EVERYTHING_RENDER_SMOKE=/tmp/frame.png scripts/test.sh
@MainActor
struct RenderSmokeTests {
    nonisolated static let output = ProcessInfo.processInfo.environment["EVERYTHING_RENDER_SMOKE"]

    @Test(.enabled(if: output != nil && MTLCreateSystemDefaultDevice() != nil))
    func rendersAFrameThatIsNotBlank() async throws {
        let view = MTKView(frame: CGRect(x: 0, y: 0, width: 960, height: 540), device: MTLCreateSystemDefaultDevice())
        view.colorPixelFormat = .bgra8Unorm_srgb
        view.depthStencilPixelFormat = .depth32Float
        view.framebufferOnly = false
        view.isPaused = true
        view.drawableSize = CGSize(width: 960, height: 540)
        let renderer = Renderer(metalView: view)
        renderer.mtkView(view, drawableSizeWillChange: view.drawableSize)

        let url = URL(fileURLWithPath: Self.output!)
        try? FileManager.default.removeItem(at: url)
        for frame in 0..<30 {
            if frame == 29 { renderer.pendingScreenshotURL = url }
            renderer.draw(in: view)
        }
        for _ in 0..<50 where !FileManager.default.fileExists(atPath: url.path) {
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        let data = try Data(contentsOf: url)
        let image = try #require(NSBitmapImageRep(data: data))
        var distinct = Set<UInt32>()
        for y in stride(from: 0, to: image.pixelsHigh, by: 7) {
            for x in stride(from: 0, to: image.pixelsWide, by: 7) {
                guard let c = image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                distinct.insert(UInt32(c.redComponent * 255) << 16 | UInt32(c.greenComponent * 255) << 8 | UInt32(c.blueComponent * 255))
            }
        }
        print("render smoke: \(distinct.count) distinct sampled colours")
        #expect(distinct.count > 20, "frame looks blank")
    }
}
