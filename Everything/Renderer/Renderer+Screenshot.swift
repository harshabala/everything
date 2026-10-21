@preconcurrency import MetalKit
import ImageIO
import UniformTypeIdentifiers

extension Renderer {
    /// Listens for screenshot requests (radial menu) and, in debug builds, for the
    /// `-EverythingCaptureFrame <path>` launch argument, which saves one frame after a few seconds.
    func setupScreenshotHandling() {
        NotificationCenter.default.addObserver(forName: .screenshotRequested, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.pendingScreenshotURL = Renderer.defaultScreenshotURL()
            }
        }
        #if DEBUG
        if let path = UserDefaults.standard.string(forKey: "EverythingCaptureFrame") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
                self?.pendingScreenshotURL = URL(fileURLWithPath: path)
            }
        }
        #endif
    }

    static func defaultScreenshotURL() -> URL {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let folder = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return folder.appendingPathComponent("Everything_Screenshot_\(formatter.string(from: Date())).png")
    }

    /// Copies the finished frame into a CPU-readable buffer and writes it as PNG once the GPU is done.
    /// The view must have `framebufferOnly = false` so the drawable can be blitted.
    func encodeScreenshotIfRequested(commandBuffer: MTLCommandBuffer, texture: MTLTexture) {
        guard let url = pendingScreenshotURL else { return }
        pendingScreenshotURL = nil
        guard !texture.isFramebufferOnly else {
            print("Screenshot skipped: drawable is framebuffer-only")
            return
        }

        let width = texture.width, height = texture.height
        let bytesPerRow = width * 4
        guard let buffer = device.makeBuffer(length: bytesPerRow * height, options: .storageModeShared),
              let blit = commandBuffer.makeBlitCommandEncoder() else { return }
        blit.copy(from: texture, sourceSlice: 0, sourceLevel: 0,
                  sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0), sourceSize: MTLSize(width: width, height: height, depth: 1),
                  to: buffer, destinationOffset: 0, destinationBytesPerRow: bytesPerRow, destinationBytesPerImage: bytesPerRow * height)
        blit.endEncoding()

        commandBuffer.addCompletedHandler { _ in
            let saved = Renderer.writePNG(bgra: buffer, width: width, height: height, bytesPerRow: bytesPerRow, to: url)
            DispatchQueue.main.async {
                if saved {
                    EventSystem.post(.screenshotSaved, userInfo: ["filename": url.lastPathComponent])
                } else {
                    print("Failed to save screenshot to \(url.path)")
                }
            }
        }
    }

    nonisolated static func writePNG(bgra buffer: MTLBuffer, width: Int, height: Int, bytesPerRow: Int, to url: URL) -> Bool {
        let data = Data(bytes: buffer.contents(), count: bytesPerRow * height)
        guard let provider = CGDataProvider(data: data as CFData),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: bytesPerRow,
                                  space: colorSpace,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
              let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            return false
        }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination)
    }
}
