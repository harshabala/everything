import MetalKit
import simd

struct DeepSkySprite {
    var position: SIMD3<Float>
    var size: Float
    var color: SIMD4<Float>
    var typeCode: Int32
    var magnitude: Float
}

class DeepSkyRenderer {
    var spriteBuffer: MTLBuffer?
    var pipelineState: MTLRenderPipelineState?
    var objects: [NGCObject] = []
    let device: MTLDevice

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat) {
        self.device = device

        let vertexFunction = library.makeFunction(name: "deep_sky_vertex")!
        let fragmentFunction = library.makeFunction(name: "deep_sky_fragment")!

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
            print("⚠️ DeepSky pipeline init failed: \(error) — pass disabled")
        }
    }

    func loadObjects(_ objects: [NGCObject]) {
        self.objects = objects

        var sprites: [DeepSkySprite] = []
        sprites.reserveCapacity(objects.count)

        for obj in objects {
            let pos = SIMD3<Float>(obj.position)
            let mag = Float(obj.magnitude ?? 10.0)
            let typeCode: Int32
            switch obj.type {
            case .galaxy: typeCode = 0
            case .nebula: typeCode = 1
            case .cluster, .openCluster, .globularCluster: typeCode = 2
            case .planetaryNebula: typeCode = 3
            default: typeCode = 0
            }

            let color: SIMD4<Float>
            switch obj.type {
            case .galaxy: color = SIMD4<Float>(0.8, 0.7, 0.5, 0.9)
            case .nebula: color = SIMD4<Float>(0.6, 0.3, 0.7, 0.8)
            case .cluster, .openCluster: color = SIMD4<Float>(0.9, 0.85, 0.6, 0.8)
            case .globularCluster: color = SIMD4<Float>(0.9, 0.8, 0.5, 0.7)
            case .planetaryNebula: color = SIMD4<Float>(0.3, 0.7, 0.9, 0.85)
            default: color = SIMD4<Float>(0.7, 0.7, 0.7, 0.6)
            }

            let sizeFactor = max(2.0, 12.0 - mag)
            let size: Float = typeCode == 2 ? sizeFactor * 1.5 : sizeFactor

            sprites.append(DeepSkySprite(
                position: pos,
                size: size,
                color: color,
                typeCode: typeCode,
                magnitude: mag
            ))
        }

        if sprites.isEmpty { return }

        spriteBuffer = device.makeBuffer(
            bytes: sprites,
            length: MemoryLayout<DeepSkySprite>.stride * sprites.count,
            options: .storageModeShared
        )
    }

    func render(encoder: MTLRenderCommandEncoder, uniforms: Uniforms) {
        guard !objects.isEmpty, let buffer = spriteBuffer,
              let pipeline = pipelineState else { return }

        var uniformsData = uniforms
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBuffer(buffer, offset: 0, index: 0)
        encoder.setVertexBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 1)
        encoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: objects.count)
    }
}