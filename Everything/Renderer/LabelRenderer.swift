import MetalKit
import simd
import Cocoa

class LabelRenderer {
    struct Label {
        var text: String
        var worldPosition: SIMD3<Double>
        var color: SIMD4<Float>
        var fadeDistance: Double
    }

    var labels: [Label] = []
    var pipelineState: MTLRenderPipelineState?
    var labelTextures: [String: MTLTexture] = [:]
    let device: MTLDevice

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat) {
        self.device = device

        let vertexFunction = library.makeFunction(name: "label_vertex")!
        let fragmentFunction = library.makeFunction(name: "label_fragment")!

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertexFunction
        descriptor.fragmentFunction = fragmentFunction
        descriptor.colorAttachments[0].pixelFormat = colorPixelFormat
        descriptor.depthAttachmentPixelFormat = .depth32Float // drawn inside the HDR pass, which has a depth target
        descriptor.colorAttachments[0].isBlendingEnabled = true
        descriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        descriptor.colorAttachments[0].destinationRGBBlendFactor = .one
        descriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        descriptor.colorAttachments[0].destinationAlphaBlendFactor = .one

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            print("⚠️ Label pipeline init failed: \(error) — pass disabled")
        }
    }

    func buildTexture(text: String, device: MTLDevice) -> MTLTexture? {
        let fontSize: CGFloat = 48
        let font = NSFont.systemFont(ofSize: fontSize, weight: .medium)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.white
        ]

        let attributedString = NSAttributedString(string: text, attributes: attributes)
        let textSize = attributedString.size()
        let padding: CGFloat = 4
        let width = Int(ceil(textSize.width + padding * 2))
        let height = Int(ceil(textSize.height + padding * 2))

        let texWidth = max(1, width)
        let texHeight = max(1, height)

        var pixels = [UInt8](repeating: 0, count: texWidth * texHeight * 4)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &pixels,
            width: texWidth,
            height: texHeight,
            bitsPerComponent: 8,
            bytesPerRow: texWidth * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            print("⚠️ CGContext creation failed for label - returning nil")
            return nil
        }

        context.clear(CGRect(x: 0, y: 0, width: CGFloat(texWidth), height: CGFloat(texHeight)))

        let textRect = CGRect(
            x: padding,
            y: padding,
            width: textSize.width,
            height: textSize.height
        )
        attributedString.draw(in: textRect)

        let textureDescriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm,
            width: texWidth,
            height: texHeight,
            mipmapped: false
        )
        textureDescriptor.usage = .shaderRead

        guard let texture = device.makeTexture(descriptor: textureDescriptor) else {
            print("⚠️ Texture creation failed for label - returning nil")
            return nil
        }

        texture.replace(
            region: MTLRegionMake2D(0, 0, texWidth, texHeight),
            mipmapLevel: 0,
            withBytes: pixels,
            bytesPerRow: texWidth * 4
        )

        return texture
    }

    func updateLabels(from sceneGraph: SceneGraph, settings: AppSettings, camera: Camera) {
    }

    func render(encoder: MTLRenderCommandEncoder, camera: Camera, uniforms: Uniforms, viewSize: CGSize) {
        guard !labels.isEmpty, let pipeline = pipelineState else { return }

        encoder.setRenderPipelineState(pipeline)
        var uniformsData = uniforms
        encoder.setVertexBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 1)
        encoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 0)

        let cameraPos = SIMD3<Float>(camera.position)

        for label in labels {
            let worldPos = SIMD4<Float>(SIMD3<Float>(label.worldPosition), 1.0)
            let viewPos = uniforms.viewMatrix * worldPos
            let clipPos = uniforms.projectionMatrix * viewPos

            if clipPos.z < 0 || clipPos.w < 0 { continue }

            let dist = length(cameraPos - SIMD3<Float>(label.worldPosition))
            let fadeAlpha = Float(min(1.0, max(0.0, 1.0 - dist / Float(label.fadeDistance))))
            if fadeAlpha <= 0 { continue }

            var texture: MTLTexture? = labelTextures[label.text]
            if texture == nil {
                texture = buildTexture(text: label.text, device: device)
                if let t = texture {
                    labelTextures[label.text] = t
                }
            }
            guard let tex = texture else { continue }

            let aspectRatio = Float(tex.width) / Float(tex.height)

            struct LabelData {
                var position: SIMD3<Float>
                var size: Float
                var color: SIMD4<Float>
                var alpha: Float
                var aspectRatio: Float
                var padding: SIMD2<Float>
            }

            var data = LabelData(
                position: SIMD3<Float>(label.worldPosition),
                size: 64.0,
                color: label.color,
                alpha: fadeAlpha,
                aspectRatio: aspectRatio,
                padding: SIMD2<Float>(0, 0)
            )

            encoder.setVertexBytes(&data, length: MemoryLayout<LabelData>.stride, index: 0)
            encoder.setFragmentBytes(&data, length: MemoryLayout<LabelData>.stride, index: 1)
            encoder.setFragmentTexture(texture, index: 0)

            encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: 1)
        }
    }
}