import MetalKit
import simd

enum NebulaType: Int32 {
    case emission = 0
    case planetary = 1
    case dark = 2
}

struct NebulaInstanceUniforms {
    var position: SIMD3<Float>
    var size: Float
    var nebulaType: Int32
    var pad0: Int32
    var pad1: Int32
    var pad2: Int32
}

class NebulaRenderer {
    var pipelineState: MTLRenderPipelineState?
    var quadVertexBuffer: MTLBuffer

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat) {
        let vertexFunction = library.makeFunction(name: "nebula_vertex")!
        let fragmentFunction = library.makeFunction(name: "nebula_fragment")!

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertexFunction
        descriptor.fragmentFunction = fragmentFunction
        descriptor.colorAttachments[0].pixelFormat = colorPixelFormat
        descriptor.depthAttachmentPixelFormat = .depth32Float // drawn inside the HDR pass, which has a depth target
        descriptor.colorAttachments[0].isBlendingEnabled = true
        descriptor.colorAttachments[0].sourceRGBBlendFactor = .one
        descriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        descriptor.colorAttachments[0].sourceAlphaBlendFactor = .one
        descriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            print("⚠️ Nebula pipeline init failed: \(error) — pass disabled")
        }

        let quadVertices: [Float] = [
            -1, -1,  1, -1, -1,  1,
            -1,  1,  1, -1,  1,  1,
        ]
        quadVertexBuffer = device.makeBuffer(bytes: quadVertices, length: quadVertices.count * MemoryLayout<Float>.size, options: .storageModeShared)!
    }

    func render(encoder: MTLRenderCommandEncoder, position: SIMD3<Float>, size: Float, nebulaType: NebulaType, uniforms: Uniforms) {
        guard let pipeline = pipelineState else { return }
        struct NebulaFragmentUniforms {
            var viewMatrix: simd_float4x4
            var projectionMatrix: simd_float4x4
            var invProjection: simd_float4x4
            var nebulaPosition: simd_float3
            var nebulaSize: Float
            var nebulaType: Int32
            var time: Float
            var pad0: Int32
            var pad1: Int32
        }

        let invProj = uniforms.projectionMatrix.inverse
        var fragUniforms = NebulaFragmentUniforms(
            viewMatrix: uniforms.viewMatrix,
            projectionMatrix: uniforms.projectionMatrix,
            invProjection: invProj,
            nebulaPosition: position,
            nebulaSize: size,
            nebulaType: nebulaType.rawValue,
            time: uniforms.time,
            pad0: 0,
            pad1: 0
        )

        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBuffer(quadVertexBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&fragUniforms, length: MemoryLayout<NebulaFragmentUniforms>.stride, index: 1)
        encoder.setFragmentBytes(&fragUniforms, length: MemoryLayout<NebulaFragmentUniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
    }
}