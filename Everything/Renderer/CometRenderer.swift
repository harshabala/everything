import MetalKit
import simd

struct CometParticle {
    var position: SIMD3<Float>
    var velocity: SIMD3<Float>
    var lifetime: Float
    var maxLifetime: Float
    var type: Int32
    var _padding: SIMD3<Float> = SIMD3<Float>(0, 0, 0)
}

class CometRenderer {
    let device: MTLDevice
    var pipelineState: MTLRenderPipelineState?
    var computePipeline: MTLComputePipelineState?
    var particleBuffer: MTLBuffer?
    let particleCount: Int = 10000

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat) {
        self.device = device

        let vertexFunction = library.makeFunction(name: "comet_particle_vertex")
        let fragmentFunction = library.makeFunction(name: "comet_particle_fragment")

        let pipelineDescriptor = MTLRenderPipelineDescriptor()
        pipelineDescriptor.vertexFunction = vertexFunction
        pipelineDescriptor.fragmentFunction = fragmentFunction
        pipelineDescriptor.colorAttachments[0].pixelFormat = colorPixelFormat
        pipelineDescriptor.depthAttachmentPixelFormat = .depth32Float // drawn inside the HDR pass, which has a depth target
        pipelineDescriptor.colorAttachments[0].isBlendingEnabled = true
        pipelineDescriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        pipelineDescriptor.colorAttachments[0].destinationRGBBlendFactor = .one
        pipelineDescriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        pipelineDescriptor.colorAttachments[0].destinationAlphaBlendFactor = .one

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: pipelineDescriptor)
        } catch {
            print("⚠️ Comet pipeline init failed: \(error) — pass disabled")
        }

        guard let computeFunction = library.makeFunction(name: "comet_update_particles") else {
            print("⚠️ comet_update_particles function not found — compute pass disabled")
            return
        }
        do {
            computePipeline = try device.makeComputePipelineState(function: computeFunction)
        } catch {
            print("⚠️ Comet compute pipeline init failed: \(error) — pass disabled")
        }

        initializeParticles(cometPosition: SIMD3<Float>(10, 0, 0))
    }

    private func initializeParticles(cometPosition: SIMD3<Float>) {
        var particles = [CometParticle]()
        particles.reserveCapacity(particleCount)

        for i in 0..<particleCount {
            let theta = Float.random(in: 0...2 * .pi)
            let phi = Float.random(in: 0...2 * .pi)
            let spread = Float.random(in: 0...0.5)
            let type: Int32 = (i % 3 == 0) ? 1 : 0
            let mass = type == 0 ? 1.0 : 100.0

            let dx = spread * cos(theta) * sin(phi)
            let dy = spread * cos(phi)
            let dz = spread * sin(theta) * sin(phi)

            let lifetime = Float.random(in: 1...5)
            particles.append(CometParticle(
                position: cometPosition + SIMD3<Float>(dx, dy, dz),
                velocity: SIMD3<Float>(0, 0, 0),
                lifetime: lifetime,
                maxLifetime: Float(mass),
                type: type,
                _padding: SIMD3<Float>(0, 0, 0)
            ))
        }

        particleBuffer = device.makeBuffer(bytes: particles, length: MemoryLayout<CometParticle>.stride * particleCount, options: [.storageModeShared])
    }

    func updateParticles(commandBuffer: MTLCommandBuffer, cometPosition: SIMD3<Float>, sunPosition: SIMD3<Float>, dt: Float) {
        guard let particleBuffer = particleBuffer,
              let computePipe = computePipeline,
              let encoder = commandBuffer.makeComputeCommandEncoder() else { return }

        encoder.setComputePipelineState(computePipe)
        encoder.setBuffer(particleBuffer, offset: 0, index: 0)

        var pos = cometPosition
        encoder.setBytes(&pos, length: MemoryLayout<SIMD3<Float>>.size, index: 1)
        var sun = sunPosition
        encoder.setBytes(&sun, length: MemoryLayout<SIMD3<Float>>.size, index: 2)
        var deltaTime = dt
        encoder.setBytes(&deltaTime, length: MemoryLayout<Float>.size, index: 3)
        var count = UInt32(particleCount)
        encoder.setBytes(&count, length: MemoryLayout<UInt32>.size, index: 4)

        let threadgroupSize = MTLSize(width: 256, height: 1, depth: 1)
        let gridSize = MTLSize(width: (particleCount + 255) / 256, height: 1, depth: 1)
        encoder.dispatchThreadgroups(gridSize, threadsPerThreadgroup: threadgroupSize)
        encoder.endEncoding()
    }

    func render(encoder: MTLRenderCommandEncoder, cometPosition: SIMD3<Float>, uniforms: Uniforms) {
        guard let particleBuffer = particleBuffer,
              let pipeline = pipelineState else { return }

        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBuffer(particleBuffer, offset: 0, index: 0)

        var uniformData = uniforms
        encoder.setVertexBytes(&uniformData, length: MemoryLayout<Uniforms>.stride, index: 1)

        var pos = cometPosition
        encoder.setVertexBytes(&pos, length: MemoryLayout<SIMD3<Float>>.size, index: 2)

        encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: particleCount)
    }
}