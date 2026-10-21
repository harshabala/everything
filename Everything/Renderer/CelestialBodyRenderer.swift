import MetalKit
import simd

struct CelestialBodyDataSwift {
    var position: SIMD3<Float>
    var mass: Float
    var radius: Float
    var bodyType: Int32
    var surfaceColor: SIMD4<Float>
}

class CelestialBodyRenderer {
    var pipelineState: MTLRenderPipelineState?
    var sphereMesh: (vertexBuffer: MTLBuffer, indexBuffer: MTLBuffer, indexCount: Int)
    /// Bound when a body has no texture, so the slot never holds another pass's texture (e.g. the skybox cube).
    let placeholderTexture: MTLTexture?

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat = .bgra8Unorm_srgb) {
        let vertexFunction = library.makeFunction(name: "celestial_vertex")!
        let fragmentFunction = library.makeFunction(name: "celestial_fragment")!

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertexFunction
        descriptor.fragmentFunction = fragmentFunction
        descriptor.colorAttachments[0].pixelFormat = colorPixelFormat
        descriptor.colorAttachments[0].isBlendingEnabled = true
        descriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        descriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        descriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        descriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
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
            print("⚠️ CelestialBody pipeline init failed: \(error) — pass disabled")
        }

        sphereMesh = CelestialBodyRenderer.createSphereMesh(device: device, segments: 128)

        let placeholderDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 1, height: 1, mipmapped: false)
        placeholderTexture = device.makeTexture(descriptor: placeholderDesc)
        var white: [UInt8] = [255, 255, 255, 255]
        placeholderTexture?.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &white, bytesPerRow: 4)
    }

    static func createSphereMesh(device: MTLDevice, segments: Int = 128) -> (vertexBuffer: MTLBuffer, indexBuffer: MTLBuffer, indexCount: Int) {
        var vertices = [Float]()
        var indices = [UInt32]()

        let ringCount = segments
        let sectorCount = segments

        for ring in 0...ringCount {
            let phi = Float.pi * Float(ring) / Float(ringCount)
            for sector in 0...sectorCount {
                let theta = 2.0 * Float.pi * Float(sector) / Float(sectorCount)

                let x = sin(phi) * cos(theta)
                let y = cos(phi)
                let z = sin(phi) * sin(theta)

                let nx = x, ny = y, nz = z

                let u = Float(sector) / Float(sectorCount)
                let v = Float(ring) / Float(ringCount)

                vertices.append(x); vertices.append(y); vertices.append(z); vertices.append(1.0)
                vertices.append(0.8); vertices.append(0.8); vertices.append(0.8); vertices.append(1.0)
                vertices.append(u); vertices.append(v)
                vertices.append(nx); vertices.append(ny); vertices.append(nz)
            }
        }

        for ring in 0..<ringCount {
            for sector in 0..<sectorCount {
                let current = ring * (sectorCount + 1) + sector
                let next = current + sectorCount + 1

                indices.append(UInt32(current))
                indices.append(UInt32(next))
                indices.append(UInt32(current + 1))

                indices.append(UInt32(current + 1))
                indices.append(UInt32(next))
                indices.append(UInt32(next + 1))
            }
        }

        let vertexBuffer = device.makeBuffer(bytes: vertices, length: vertices.count * MemoryLayout<Float>.size, options: .storageModeShared)!
        let indexBuffer = device.makeBuffer(bytes: indices, length: indices.count * MemoryLayout<UInt32>.size, options: .storageModeShared)!

        return (vertexBuffer: vertexBuffer, indexBuffer: indexBuffer, indexCount: indices.count)
    }

    func render(encoder: MTLRenderCommandEncoder, body: CelestialBodyDataSwift, texture: MTLTexture?, uniforms: Uniforms) {
        guard let pipeline = pipelineState else { return }
        let modelMatrix = float4x4.translation(body.position) * float4x4.scale(SIMD3<Float>(body.radius, body.radius, body.radius))
        let normalMatrix = modelMatrix.transpose.inverse

        var uniformsData = uniforms
        uniformsData.modelMatrix = modelMatrix
        uniformsData.normalMatrix = normalMatrix

        var bodyData = body

        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBuffer(sphereMesh.vertexBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 1)
        encoder.setVertexBytes(&bodyData, length: MemoryLayout<CelestialBodyDataSwift>.stride, index: 2)
        encoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 0)
        encoder.setFragmentBytes(&bodyData, length: MemoryLayout<CelestialBodyDataSwift>.stride, index: 1)

        if let texture = texture {
            encoder.setFragmentTexture(texture, index: 0)
            var hasTexture: Int32 = 1
            encoder.setFragmentBytes(&hasTexture, length: MemoryLayout<Int32>.stride, index: 2)
        } else {
            encoder.setFragmentTexture(placeholderTexture, index: 0)
            var hasTexture: Int32 = 0
            encoder.setFragmentBytes(&hasTexture, length: MemoryLayout<Int32>.stride, index: 2)
        }

        var sunDirection = SIMD4<Float>(1.0, 0.3, 0.5, 0.0)
        encoder.setFragmentBytes(&sunDirection, length: MemoryLayout<SIMD4<Float>>.size, index: 3)

        encoder.drawIndexedPrimitives(type: .triangle, indexCount: sphereMesh.indexCount, indexType: .uint32, indexBuffer: sphereMesh.indexBuffer, indexBufferOffset: 0)
    }
}