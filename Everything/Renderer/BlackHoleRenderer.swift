import MetalKit
import simd

struct BlackHoleUniformsSwift {
    var position: SIMD3<Float>
    var mass: Float
    var spinParameter: Float
    var accretionRate: Float
    var _padding0: Float = 0
    var _padding1: simd_float2 = simd_float2(0, 0)

    static let stride = MemoryLayout<BlackHoleUniformsSwift>.size
}

class BlackHoleRenderer {
    let device: MTLDevice
    var lensingPipeline: MTLRenderPipelineState?
    var accretionDiskPipeline: MTLRenderPipelineState?
    var quadVertexBuffer: MTLBuffer
    var diskVertexBuffer: MTLBuffer
    var diskIndexBuffer: MTLBuffer
    var diskIndexCount: Int

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat) {
        self.device = device

        let lensingVertFn = library.makeFunction(name: "blackhole_lensing_vertex")
        let lensingFragFn = library.makeFunction(name: "blackhole_lensing_fragment")

        let lensingDesc = MTLRenderPipelineDescriptor()
        lensingDesc.vertexFunction = lensingVertFn
        lensingDesc.fragmentFunction = lensingFragFn
        lensingDesc.colorAttachments[0].pixelFormat = colorPixelFormat
        lensingDesc.depthAttachmentPixelFormat = .depth32Float // drawn inside the HDR pass, which has a depth target
        lensingDesc.colorAttachments[0].isBlendingEnabled = true
        lensingDesc.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        lensingDesc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha

        do {
            lensingPipeline = try device.makeRenderPipelineState(descriptor: lensingDesc)
        } catch {
            print("⚠️ BlackHole lensing pipeline init failed: \(error) — pass disabled")
        }

        let diskVertFn = library.makeFunction(name: "accretion_disk_vertex")
        let diskFragFn = library.makeFunction(name: "accretion_disk_fragment")

        let diskDesc = MTLRenderPipelineDescriptor()
        diskDesc.vertexFunction = diskVertFn
        diskDesc.fragmentFunction = diskFragFn
        diskDesc.colorAttachments[0].pixelFormat = colorPixelFormat
        diskDesc.depthAttachmentPixelFormat = .depth32Float // drawn inside the HDR pass, which has a depth target
        diskDesc.colorAttachments[0].isBlendingEnabled = true
        diskDesc.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        diskDesc.colorAttachments[0].destinationRGBBlendFactor = .one
        diskDesc.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        diskDesc.colorAttachments[0].destinationAlphaBlendFactor = .one

        do {
            accretionDiskPipeline = try device.makeRenderPipelineState(descriptor: diskDesc)
        } catch {
            print("⚠️ BlackHole accretion disk pipeline init failed: \(error) — pass disabled")
        }

        let quadVertices: [SIMD4<Float>] = [
            SIMD4<Float>(-1, -1, 0, 1),
            SIMD4<Float>( 1, -1, 0, 1),
            SIMD4<Float>(-1,  1, 0, 1),
            SIMD4<Float>( 1,  1, 0, 1),
        ]
        quadVertexBuffer = device.makeBuffer(bytes: quadVertices, length: MemoryLayout<SIMD4<Float>>.stride * 4, options: [])!

        let innerRadius: Float = 3.0
        let outerRadius: Float = 10.0
        let segments = 128
        let rings = 16
        var diskVertices: [SIMD4<Float>] = []
        var diskIndices: [UInt32] = []
        for r in 0...rings {
            let t = Float(r) / Float(rings)
            let radius = innerRadius + (outerRadius - innerRadius) * t
            for s in 0...segments {
                let angle = Float(s) / Float(segments) * 2 * .pi
                let x = radius * cos(angle)
                let z = radius * sin(angle)
                diskVertices.append(SIMD4<Float>(x, 0, z, t))
            }
        }
        for r in 0..<rings {
            for s in 0..<segments {
                let tl = UInt32(r * (segments + 1) + s)
                let tr = UInt32(r * (segments + 1) + s + 1)
                let bl = UInt32((r + 1) * (segments + 1) + s)
                let br = UInt32((r + 1) * (segments + 1) + s + 1)
                diskIndices.append(tl); diskIndices.append(bl); diskIndices.append(tr)
                diskIndices.append(tr); diskIndices.append(bl); diskIndices.append(br)
            }
        }
        diskVertexBuffer = device.makeBuffer(bytes: diskVertices, length: MemoryLayout<SIMD4<Float>>.stride * diskVertices.count, options: [])!
        diskIndexBuffer = device.makeBuffer(bytes: diskIndices, length: MemoryLayout<UInt32>.stride * diskIndices.count, options: [])!
        diskIndexCount = diskIndices.count
    }

    func render(encoder: MTLRenderCommandEncoder, blackHole: BlackHoleUniformsSwift, uniforms: Uniforms) {
        guard let lensingPipe = lensingPipeline else { return }
        encoder.setRenderPipelineState(lensingPipe)
        encoder.setVertexBuffer(quadVertexBuffer, offset: 0, index: 0)

        var bhData = blackHole
        encoder.setFragmentBytes(&bhData, length: MemoryLayout<BlackHoleUniformsSwift>.stride, index: 1)

        var uniformData = uniforms
        encoder.setFragmentBytes(&uniformData, length: MemoryLayout<Uniforms>.stride, index: 2)

        encoder.setDepthStencilState(nil)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)

        guard let accretionPipe = accretionDiskPipeline else { return }
        encoder.setRenderPipelineState(accretionPipe)
        var modelMatrix = float4x4.translation(blackHole.position)
        encoder.setVertexBytes(&modelMatrix, length: MemoryLayout<float4x4>.stride, index: 2)
        encoder.setVertexBuffer(diskVertexBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&uniformData, length: MemoryLayout<Uniforms>.stride, index: 1)
        encoder.setFragmentBytes(&bhData, length: MemoryLayout<BlackHoleUniformsSwift>.stride, index: 0)
        encoder.setFragmentBytes(&uniformData, length: MemoryLayout<Uniforms>.stride, index: 1)
        encoder.drawIndexedPrimitives(type: .triangle, indexCount: diskIndexCount, indexType: .uint32, indexBuffer: diskIndexBuffer, indexBufferOffset: 0)
    }
}