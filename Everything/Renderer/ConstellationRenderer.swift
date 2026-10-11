import MetalKit
import simd

class ConstellationRenderer {
    var pipelineState: MTLRenderPipelineState?
    var lineBuffer: MTLBuffer?
    var lineCount: Int = 0
    let device: MTLDevice

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat) {
        self.device = device

        let vertexFunction = library.makeFunction(name: "constellation_line_vertex")!
        let fragmentFunction = library.makeFunction(name: "constellation_line_fragment")!

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertexFunction
        descriptor.fragmentFunction = fragmentFunction
        descriptor.colorAttachments[0].pixelFormat = colorPixelFormat
        descriptor.colorAttachments[0].isBlendingEnabled = true
        descriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        descriptor.colorAttachments[0].destinationRGBBlendFactor = .one
        descriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        descriptor.colorAttachments[0].destinationAlphaBlendFactor = .one
        descriptor.depthAttachmentPixelFormat = .depth32Float

        let vertexDescriptor = MTLVertexDescriptor()
        vertexDescriptor.attributes[0].format = .float4
        vertexDescriptor.attributes[0].offset = 0
        vertexDescriptor.attributes[0].bufferIndex = 0
        vertexDescriptor.attributes[1].format = .float4
        vertexDescriptor.attributes[1].offset = 16
        vertexDescriptor.attributes[1].bufferIndex = 0
        vertexDescriptor.layouts[0].stride = 32
        vertexDescriptor.layouts[0].stepFunction = .perVertex

        descriptor.vertexDescriptor = vertexDescriptor

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            print("⚠️ Constellation pipeline init failed: \(error) — pass disabled")
        }
    }

    func buildLines(from catalog: ConstellationCatalog, stars: [HYGStar]) {
        var vertices: [Float] = []
        vertices.reserveCapacity(catalog.catalog.count * 20 * 7)

        let lineColor = SIMD4<Float>(0.3, 0.5, 0.8, 0.25)

        for constellation in catalog.catalog {
            for (hip1, hip2) in constellation.lines {
                guard let s1 = stars.first(where: { $0.hip == hip1 }),
                      let s2 = stars.first(where: { $0.hip == hip2 }) else {
                    continue
                }

                let p1 = SIMD3<Float>(s1.position)
                let p2 = SIMD3<Float>(s2.position)

                vertices.append(p1.x)
                vertices.append(p1.y)
                vertices.append(p1.z)
                vertices.append(1.0)
                vertices.append(lineColor.x)
                vertices.append(lineColor.y)
                vertices.append(lineColor.z)
                vertices.append(lineColor.w)

                vertices.append(p2.x)
                vertices.append(p2.y)
                vertices.append(p2.z)
                vertices.append(1.0)
                vertices.append(lineColor.x)
                vertices.append(lineColor.y)
                vertices.append(lineColor.z)
                vertices.append(lineColor.w)
            }
        }

        lineCount = vertices.count / 8
        guard lineCount > 0 else { return }

        lineBuffer = device.makeBuffer(
            bytes: vertices,
            length: vertices.count * MemoryLayout<Float>.size,
            options: .storageModeShared
        )
    }

    func render(encoder: MTLRenderCommandEncoder, uniforms: Uniforms, enabled: Bool) {
        guard enabled, lineCount > 0, let buffer = lineBuffer,
              let pipeline = pipelineState else { return }

        var uniformsData = uniforms
        uniformsData.modelMatrix = matrix_identity_float4x4

        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBuffer(buffer, offset: 0, index: 0)
        encoder.setVertexBytes(&uniformsData, length: MemoryLayout<Uniforms>.size, index: 1)
        encoder.drawPrimitives(type: .line, vertexStart: 0, vertexCount: lineCount)
    }
}