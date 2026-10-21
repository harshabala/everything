import MetalKit
import simd

class SkyboxRenderer {
    var cubeTexture: MTLTexture?
    var pipelineState: MTLRenderPipelineState?
    var vertexBuffer: MTLBuffer?
    var depthStateLessEqual: MTLDepthStencilState

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat = .bgra8Unorm_srgb) {
        let vertexFunction = library.makeFunction(name: "skybox_vertex")!
        let fragmentFunction = library.makeFunction(name: "skybox_fragment")!

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertexFunction
        descriptor.fragmentFunction = fragmentFunction
        descriptor.colorAttachments[0].pixelFormat = colorPixelFormat
        descriptor.depthAttachmentPixelFormat = .depth32Float
        descriptor.colorAttachments[0].isBlendingEnabled = false

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            print("⚠️ Skybox pipeline init failed: \(error) — pass disabled")
        }

        let depthDesc = MTLDepthStencilDescriptor()
        depthDesc.depthCompareFunction = .lessEqual
        depthDesc.isDepthWriteEnabled = false
        depthStateLessEqual = device.makeDepthStencilState(descriptor: depthDesc)!

        let cubeVertices: [Float] = [
            -1, -1,  1,  1, -1,  1,  1,  1,  1,  -1, -1,  1,  1,  1,  1, -1,  1,  1,
            -1, -1, -1, -1,  1, -1,  1,  1, -1,  -1, -1, -1,  1,  1, -1, -1,  1, -1,
            -1,  1, -1,  1,  1,  1,  1,  1, -1,  -1,  1, -1, -1,  1,  1, -1, -1,  1,
            -1, -1, -1,  1, -1, -1,  1, -1,  1,  -1, -1, -1,  1, -1,  1, -1,  1, -1,
             1, -1, -1, -1, -1, -1, -1, -1,  1,  1, -1, -1, -1, -1,  1,  1, -1,  1,
            -1,  1, -1,  1,  1, -1,  1,  1,  1,  -1,  1, -1,  1,  1,  1, -1, -1,  1,
        ]
        vertexBuffer = device.makeBuffer(bytes: cubeVertices, length: cubeVertices.count * MemoryLayout<Float>.size, options: .storageModeShared)

        generateProceduralSkybox(device: device)
    }

    func generateProceduralSkybox(device: MTLDevice) {
        let size = 512
        let textureDescriptor = MTLTextureDescriptor()
        textureDescriptor.textureType = .typeCube
        textureDescriptor.pixelFormat = .rgba16Float
        textureDescriptor.width = size
        textureDescriptor.height = size
        textureDescriptor.mipmapLevelCount = 1
        textureDescriptor.sampleCount = 1
        textureDescriptor.usage = .shaderRead

        guard let texture = device.makeTexture(descriptor: textureDescriptor) else {
            print("Failed to create skybox cubemap texture")
            return
        }

        var pixels = [Float16](repeating: 0, count: size * size * 4)

        let faceDirections: [(simd_float3, simd_float3, simd_float3)] = [
            (simd_float3(1, 0, 0), simd_float3(0, 1, 0), simd_float3(0, 0, -1)),
            (simd_float3(-1, 0, 0), simd_float3(0, 1, 0), simd_float3(0, 0, 1)),
            (simd_float3(0, 1, 0), simd_float3(0, 0, -1), simd_float3(1, 0, 0)),
            (simd_float3(0, -1, 0), simd_float3(0, 0, 1), simd_float3(1, 0, 0)),
            (simd_float3(0, 0, 1), simd_float3(0, 1, 0), simd_float3(-1, 0, 0)),
            (simd_float3(0, 0, -1), simd_float3(0, 1, 0), simd_float3(1, 0, 0)),
        ]

        let milkyWayThickness: Float = 0.15

        for faceIdx in 0..<6 {
            let (forward, up, right) = faceDirections[faceIdx]
            var rng = SeededRNG(state: UInt64(faceIdx * 7919 + 42))

            pixels = [Float16](repeating: 0, count: size * size * 4)

            for y in 0..<size {
                for x in 0..<size {
                    let u = (Float(x) + 0.5) / Float(size) * 2.0 - 1.0
                    let v = (Float(y) + 0.5) / Float(size) * 2.0 - 1.0

                    let dir = normalize(forward * u + up * v + right)

                    let lat = asin(dir.y)
                    let milkyWayInfluence = exp(-lat * lat / (2.0 * milkyWayThickness * milkyWayThickness))

                    var brightness: Float = 0.002

                    if rng.next() < 0.0008 {
                        brightness += rng.next() * 0.8 + 0.2
                    } else if rng.next() < 0.005 {
                        brightness += rng.next() * 0.15
                    } else if milkyWayInfluence > 0.05 {
                        brightness += milkyWayInfluence * 0.04 * (0.5 + 0.5 * rng.next())
                    }

                    let idx = (y * size + x) * 4
                    pixels[idx + 0] = Float16(brightness * 0.9)
                    pixels[idx + 1] = Float16(brightness * 0.92)
                    pixels[idx + 2] = Float16(brightness)
                    pixels[idx + 3] = Float16(1.0)
                }
            }

            let region = MTLRegion(origin: MTLOrigin(x: 0, y: 0, z: 0),
                                    size: MTLSize(width: size, height: size, depth: 1))
            texture.replace(region: region,
                           mipmapLevel: 0,
                           slice: faceIdx,
                           withBytes: pixels,
                           bytesPerRow: size * 4 * MemoryLayout<Float16>.size,
                           bytesPerImage: size * size * 4 * MemoryLayout<Float16>.size)
        }

        cubeTexture = texture
    }

    func render(encoder: MTLRenderCommandEncoder, uniforms: Uniforms) {
        guard let vertexBuffer = vertexBuffer,
              let pipeline = pipelineState else { return }

        var viewMatrix = uniforms.viewMatrix
        viewMatrix.columns.3 = SIMD4<Float>(0, 0, 0, 1)

        var skyboxUniforms = uniforms
        skyboxUniforms.viewMatrix = viewMatrix

        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(depthStateLessEqual)
        encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&skyboxUniforms, length: MemoryLayout<Uniforms>.stride, index: 1)

        if let cubeTexture = cubeTexture {
            encoder.setFragmentTexture(cubeTexture, index: 0)
        }

        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 36)
    }
}

/// Deterministic LCG for the procedural skybox. Returns values in [0, 1).
struct SeededRNG {
    var state: UInt64
    mutating func next() -> Float {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        // Use the unsigned value: converting to Int64 traps once the top bit is set.
        return Float(state % 1_000_000) / 1_000_000.0
    }
}
