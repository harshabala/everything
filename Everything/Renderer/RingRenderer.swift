import MetalKit
import simd

class RingRenderer {
    var pipelineState: MTLRenderPipelineState?
    var ringTexture: MTLTexture?

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat = .rgba16Float) {
        let vertexFunction = library.makeFunction(name: "ring_vertex")!
        let fragmentFunction = library.makeFunction(name: "ring_fragment")!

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
        vertexDescriptor.attributes[1].format = .float2
        vertexDescriptor.attributes[1].offset = 16
        vertexDescriptor.attributes[1].bufferIndex = 0
        vertexDescriptor.layouts[0].stride = 24
        vertexDescriptor.layouts[0].stepFunction = .perVertex

        descriptor.vertexDescriptor = vertexDescriptor

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            print("⚠️ Ring pipeline init failed: \(error) — pass disabled")
        }

        ringTexture = generateProceduralRingTexture(device: device)
    }

    func createRingMesh(innerRadius: Float, outerRadius: Float, segments: Int = 256, device: MTLDevice) -> (vertexBuffer: MTLBuffer, indexBuffer: MTLBuffer, indexCount: Int) {
        var vertices = [Float]()
        var indices = [UInt32]()

        for i in 0...segments {
            let angle = 2.0 * Float.pi * Float(i) / Float(segments)
            let cosA = cos(angle)
            let sinA = sin(angle)

            vertices.append(innerRadius * cosA)
            vertices.append(0.0)
            vertices.append(innerRadius * sinA)
            vertices.append(1.0)
            vertices.append(Float(i) / Float(segments))
            vertices.append(0.0)

            vertices.append(outerRadius * cosA)
            vertices.append(0.0)
            vertices.append(outerRadius * sinA)
            vertices.append(1.0)
            vertices.append(Float(i) / Float(segments))
            vertices.append(1.0)
        }

        for i in 0..<segments {
            let innerLeft = UInt32(i * 2)
            let outerLeft = UInt32(i * 2 + 1)
            let innerRight = UInt32((i + 1) * 2)
            let outerRight = UInt32((i + 1) * 2 + 1)

            indices.append(innerLeft)
            indices.append(outerLeft)
            indices.append(innerRight)

            indices.append(innerRight)
            indices.append(outerLeft)
            indices.append(outerRight)
        }

        let vertexBuffer = device.makeBuffer(bytes: vertices, length: vertices.count * MemoryLayout<Float>.size, options: .storageModeShared)!
        let indexBuffer = device.makeBuffer(bytes: indices, length: indices.count * MemoryLayout<UInt32>.size, options: .storageModeShared)!

        return (vertexBuffer: vertexBuffer, indexBuffer: indexBuffer, indexCount: indices.count)
    }

    func generateProceduralRingTexture(device: MTLDevice) -> MTLTexture {
        let width = 2048
        var pixels = [Float](repeating: 0, count: width * 4)

        for i in 0..<width {
            let t: Float = Float(i) / Float(width)

            let r: Float
            let g: Float
            let b: Float
            let a: Float

            if t < 0.12 {
                let dC: Float = 0.09
                let w: Float = 0.06
                let bandA: Float = 0.15 + 0.1 * cos((t - dC) / w * Float.pi)
                r = 0.55; g = 0.5; b = 0.45; a = bandA
            } else if t < 0.2 {
                let dC: Float = 0.16
                let w: Float = 0.04
                let bandA: Float = 0.35 + 0.15 * cos((t - dC) / w * Float.pi)
                r = 0.65; g = 0.6; b = 0.5; a = bandA
            } else if t < 0.35 {
                let dC: Float = 0.275
                let w: Float = 0.075
                let bandA: Float = 0.55 + 0.2 * cos((t - dC) / w * Float.pi)
                r = 0.75; g = 0.7; b = 0.6; a = bandA
            } else if t < 0.43 {
                let dC: Float = 0.39
                let w: Float = 0.04
                let dist: Float = abs(t - dC)
                let fade: Float = dist < w ? 1.0 - dist / w : 0.0
                let bandA: Float = 0.85 + 0.1 * fade
                r = 0.85; g = 0.82; b = 0.75; a = bandA
            } else if t < 0.48 {
                r = 0.65; g = 0.62; b = 0.55; a = 0.05
            } else if t < 0.52 {
                r = 0.5; g = 0.48; b = 0.42; a = 0.02
            } else if t < 0.6 {
                let dC: Float = 0.56
                let w: Float = 0.04
                let dist: Float = abs(t - dC)
                let fade: Float = dist < w ? 1.0 - dist / w : 0.0
                let bandA: Float = 0.7 + 0.15 * max(0, fade)
                r = 0.8; g = 0.75; b = 0.65; a = bandA
            } else if t < 0.75 {
                let dC: Float = 0.675
                let w: Float = 0.075
                let bandA: Float = 0.9 + 0.08 * cos((t - dC) / w * Float.pi)
                r = 0.88; g = 0.84; b = 0.76; a = bandA
            } else if t < 0.88 {
                let dC: Float = 0.815
                let w: Float = 0.065
                let bandA: Float = 0.5 + 0.2 * cos((t - dC) / w * Float.pi)
                r = 0.72; g = 0.68; b = 0.6; a = bandA
            } else {
                let fade: Float = 1.0 - (t - 0.88) / 0.12
                r = 0.6; g = 0.55; b = 0.48; a = 0.2 * max(0, fade)
            }

            let idx = i * 4
            pixels[idx] = r
            pixels[idx + 1] = g
            pixels[idx + 2] = b
            pixels[idx + 3] = a
        }

        let textureDescriptor = MTLTextureDescriptor()
        textureDescriptor.textureType = .type2D
        textureDescriptor.pixelFormat = .rgba32Float
        textureDescriptor.width = width
        textureDescriptor.height = 1
        textureDescriptor.usage = .shaderRead
        textureDescriptor.storageMode = .shared

        let texture = device.makeTexture(descriptor: textureDescriptor)!
        let region = MTLRegionMake2D(0, 0, width, 1)
        texture.replace(region: region, mipmapLevel: 0, withBytes: pixels, bytesPerRow: width * 4 * MemoryLayout<Float>.size)

        return texture
    }

    func render(encoder: MTLRenderCommandEncoder, innerRadius: Float, outerRadius: Float, position: SIMD3<Float>, sunPosition: SIMD3<Float>, planetPosition: SIMD3<Float>, planetRadius: Float, uniforms: Uniforms) {
        guard let pipeline = pipelineState else { return }
        let device = pipeline.device
        let mesh = createRingMesh(innerRadius: innerRadius, outerRadius: outerRadius, segments: 256, device: device)

        var uniformsData = uniforms
        let modelMatrix = float4x4.translation(position)
        uniformsData.modelMatrix = modelMatrix
        uniformsData.normalMatrix = modelMatrix.transpose.inverse

        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBuffer(mesh.vertexBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 1)

        encoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 0)

        var sunDir = sunPosition
        var planetPos = planetPosition
        encoder.setFragmentBytes(&sunDir, length: MemoryLayout<SIMD3<Float>>.stride, index: 2)
        encoder.setFragmentBytes(&planetPos, length: MemoryLayout<SIMD3<Float>>.stride, index: 3)
        var planetRadiusValue = planetRadius
        encoder.setFragmentBytes(&planetRadiusValue, length: MemoryLayout<Float>.stride, index: 4)

        if let texture = ringTexture {
            encoder.setFragmentTexture(texture, index: 0)
        }

        encoder.drawIndexedPrimitives(type: .triangle, indexCount: mesh.indexCount, indexType: .uint32, indexBuffer: mesh.indexBuffer, indexBufferOffset: 0)
    }
}