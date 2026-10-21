import MetalKit
import simd

struct AtmosphereParams {
    var atmosphereHeight: Float
    var rayleighCoefficients: SIMD3<Float>
    var mieCoefficient: Float
    var planetRadius: Float

    static let earth = AtmosphereParams(
        atmosphereHeight: 0.0157,
        rayleighCoefficients: SIMD3<Float>(5.8e-6, 13.5e-6, 33.1e-6),
        mieCoefficient: 0.002,
        planetRadius: 6.371e6
    )

    static let venus = AtmosphereParams(
        atmosphereHeight: 0.06,
        rayleighCoefficients: SIMD3<Float>(15e-6, 15e-6, 12e-6),
        mieCoefficient: 0.008,
        planetRadius: 6.052e6
    )

    static let mars = AtmosphereParams(
        atmosphereHeight: 0.008,
        rayleighCoefficients: SIMD3<Float>(20e-6, 3e-6, 1e-6),
        mieCoefficient: 0.001,
        planetRadius: 3.39e6
    )

    static let jupiter = AtmosphereParams(
        atmosphereHeight: 0.05,
        rayleighCoefficients: SIMD3<Float>(10e-6, 8e-6, 5e-6),
        mieCoefficient: 0.004,
        planetRadius: 6.991e7
    )

    static let saturn = AtmosphereParams(
        atmosphereHeight: 0.04,
        rayleighCoefficients: SIMD3<Float>(12e-6, 10e-6, 6e-6),
        mieCoefficient: 0.003,
        planetRadius: 5.823e7
    )

    static let titan = AtmosphereParams(
        atmosphereHeight: 0.08,
        rayleighCoefficients: SIMD3<Float>(8e-6, 6e-6, 3e-6),
        mieCoefficient: 0.005,
        planetRadius: 2.575e6
    )
}

class AtmosphereRenderer {
    var pipelineState: MTLRenderPipelineState?
    var sphereMesh: (vertexBuffer: MTLBuffer, indexBuffer: MTLBuffer, indexCount: Int)

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat = .bgra8Unorm_srgb) {
        let vertexFunction = library.makeFunction(name: "atmosphere_vertex")!
        let fragmentFunction = library.makeFunction(name: "atmosphere_fragment")!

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
        vertexDescriptor.attributes[2].format = .float2
        vertexDescriptor.attributes[2].offset = 32
        vertexDescriptor.attributes[2].bufferIndex = 0
        vertexDescriptor.attributes[3].format = .float3
        vertexDescriptor.attributes[3].offset = 40
        vertexDescriptor.attributes[3].bufferIndex = 0
        vertexDescriptor.layouts[0].stride = 56
        vertexDescriptor.layouts[0].stepFunction = .perVertex

        descriptor.vertexDescriptor = vertexDescriptor

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            print("⚠️ Atmosphere pipeline init failed: \(error) — pass disabled")
        }

        sphereMesh = CelestialBodyRenderer.createSphereMesh(device: device, segments: 64)
    }

    func render(encoder: MTLRenderCommandEncoder, position: SIMD3<Float>, radius: Float, params: AtmosphereParams, uniforms: Uniforms) {
        guard let pipeline = pipelineState else { return }
        
        let atmosphereRadius = radius * (1.0 + params.atmosphereHeight / (params.planetRadius > 0 ? params.planetRadius : 1.0))
        let scale = max(atmosphereRadius, radius * 1.025)

        let modelMatrix = float4x4.translation(position) * float4x4.scale(SIMD3<Float>(scale, scale, scale))
        let normalMatrix = modelMatrix.transpose.inverse

        var uniformsData = uniforms
        uniformsData.modelMatrix = modelMatrix
        uniformsData.normalMatrix = normalMatrix

        struct AtmosphereUniforms {
            var modelMatrix: simd_float4x4
            var viewMatrix: simd_float4x4
            var projectionMatrix: simd_float4x4
            var normalMatrix: simd_float4x4
            var time: Float
            var exposure: Float
            var bloomIntensity: Float
            var starTwinkleSpeed: Float
            var planetRadius: Float
            var atmosphereRadius: Float
            var rayleighR: Float
            var rayleighG: Float
            var rayleighB: Float
            var mieCoefficient: Float
            var sunDirection: simd_float3
            var pad1: Float
            var cameraPosition: simd_float3
            var pad2: Float
        }

        let sunDir = normalize(SIMD3<Float>(1.0, 0.3, 0.5))
        let invView = uniforms.viewMatrix.inverse
        let worldCamPos = invView * SIMD4<Float>(0, 0, 0, 1)

        var atmoUniforms = AtmosphereUniforms(
            modelMatrix: modelMatrix,
            viewMatrix: uniforms.viewMatrix,
            projectionMatrix: uniforms.projectionMatrix,
            normalMatrix: normalMatrix,
            time: uniforms.time,
            exposure: uniforms.exposure,
            bloomIntensity: uniforms.bloomIntensity,
            starTwinkleSpeed: uniforms.starTwinkleSpeed,
            planetRadius: radius,
            atmosphereRadius: scale,
            rayleighR: params.rayleighCoefficients.x,
            rayleighG: params.rayleighCoefficients.y,
            rayleighB: params.rayleighCoefficients.z,
            mieCoefficient: params.mieCoefficient,
            sunDirection: sunDir,
            pad1: 0,
            cameraPosition: SIMD3<Float>(worldCamPos.x, worldCamPos.y, worldCamPos.z),
            pad2: 0
        )

        encoder.setRenderPipelineState(pipeline)
        encoder.setFrontFacing(.counterClockwise)
        encoder.setCullMode(.front)

        encoder.setVertexBuffer(sphereMesh.vertexBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&atmoUniforms, length: MemoryLayout<AtmosphereUniforms>.stride, index: 1)
        encoder.setFragmentBytes(&atmoUniforms, length: MemoryLayout<AtmosphereUniforms>.stride, index: 0)

        encoder.drawIndexedPrimitives(type: .triangle, indexCount: sphereMesh.indexCount, indexType: .uint32, indexBuffer: sphereMesh.indexBuffer, indexBufferOffset: 0)

        encoder.setCullMode(.none)
    }
}