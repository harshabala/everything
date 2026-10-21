import MetalKit
import simd

enum GalaxyParticleType: Int32 {
    case bulge = 0
    case arm = 1
    case dust = 2
}

struct GalaxyParticle {
    var position: SIMD3<Float>
    var velocity: SIMD3<Float>
    var color: SIMD4<Float>
    var size: Float
    var particleType: Int32
    var pad0: Int32
    var pad1: Int32
    var pad2: Int32
}

struct DistantGalaxy {
    var position: SIMD3<Float>
    var size: Float
    var color: SIMD3<Float>
    var rotation: Float
    var pad0: Float
    var pad1: Float
}

class GalaxyRenderer {
    var pipelineState: MTLRenderPipelineState?
    var billboardPipelineState: MTLRenderPipelineState?
    var particleBuffer: MTLBuffer?
    var particleCount: Int = 0
    var distantGalaxies: [DistantGalaxy] = []
    var distantGalaxyBuffer: MTLBuffer?

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat) {
        let vertexFunction = library.makeFunction(name: "galaxy_vertex")!
        let fragmentFunction = library.makeFunction(name: "galaxy_fragment")!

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
            print("⚠️ Galaxy pipeline init failed: \(error) — pass disabled")
        }

        let bbVertexFunction = library.makeFunction(name: "galaxy_billboard_vertex")!
        let bbFragmentFunction = library.makeFunction(name: "galaxy_billboard_fragment")!

        let bbDescriptor = MTLRenderPipelineDescriptor()
        bbDescriptor.vertexFunction = bbVertexFunction
        bbDescriptor.fragmentFunction = bbFragmentFunction
        bbDescriptor.colorAttachments[0].pixelFormat = colorPixelFormat
        bbDescriptor.depthAttachmentPixelFormat = .depth32Float // drawn inside the HDR pass, which has a depth target
        bbDescriptor.colorAttachments[0].isBlendingEnabled = true
        bbDescriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        bbDescriptor.colorAttachments[0].destinationRGBBlendFactor = .one
        bbDescriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        bbDescriptor.colorAttachments[0].destinationAlphaBlendFactor = .one

        do {
            billboardPipelineState = try device.makeRenderPipelineState(descriptor: bbDescriptor)
        } catch {
            print("⚠️ Galaxy billboard pipeline init failed: \(error) — pass disabled")
        }

        generateMilkyWay(device: device)
    }

    func generateDistantGalaxies(count: Int, device: MTLDevice) {
        var galaxies = [DistantGalaxy]()
        galaxies.reserveCapacity(count)

        for _ in 0..<count {
            let theta = Float.random(in: 0..<(2.0 * .pi))
            let phi = acos(Float.random(in: -1...1))
            let distance = Float.random(in: 500...2000)

            let x = distance * sin(phi) * cos(theta)
            let y = Float.random(in: -200...200)
            let z = distance * sin(phi) * sin(theta)

            let size = Float.random(in: 20...80)
            let colorTemp = Float.random(in: 3000...30000)
            let color = blackbodyColor(temperature: colorTemp)
            let rotation = Float.random(in: 0..<Float.pi)

            galaxies.append(DistantGalaxy(
                position: SIMD3<Float>(x, y, z),
                size: size,
                color: SIMD3<Float>(color.x, color.y, color.z),
                rotation: rotation,
                pad0: 0,
                pad1: 0
            ))
        }

        distantGalaxies = galaxies
        distantGalaxyBuffer = device.makeBuffer(bytes: galaxies, length: MemoryLayout<DistantGalaxy>.stride * galaxies.count, options: .storageModeShared)
    }

    func generateMilkyWay(device: MTLDevice) {
        var particles = [GalaxyParticle]()
        particles.reserveCapacity(80000)

        let numArms = 4
        let armParticles = 15000
        let bulgeParticles = 15000
        let dustParticles = 5000

        for i in 0..<armParticles {
            let armIndex = i % numArms
            let armOffset = Float(armIndex) * (2.0 * .pi / Float(numArms))
            let t = Float(i) / Float(armParticles)

            let spiralRadius = 2.0 + t * 18.0
            let spiralAngle = armOffset + log(max(spiralRadius, 0.1)) * 2.5

            let spreadX = Float.random(in: -1...1) * (0.3 + t * 1.5)
            let spreadZ = Float.random(in: -1...1) * (0.3 + t * 1.5)
            let spreadY = Float.random(in: -0.3...0.3) * (1.0 - t * 0.5)

            let x = spiralRadius * cos(spiralAngle) + spreadX
            let y = spreadY
            let z = spiralRadius * sin(spiralAngle) + spreadZ

            let _ = length(SIMD2<Float>(x, z))
            let temperature: Float = Float.random(in: 6000...30000)
            let color = blackbodyColor(temperature: temperature)
            let alpha: Float = max(0.3, 1.0 - t * 0.5)

            particles.append(GalaxyParticle(
                position: SIMD3<Float>(x, y, z),
                velocity: SIMD3<Float>(0, 0, 0),
                color: SIMD4<Float>(color.x * alpha, color.y * alpha, color.z * alpha, alpha),
                size: Float.random(in: 1.0...3.0),
                particleType: GalaxyParticleType.arm.rawValue,
                pad0: 0, pad1: 0, pad2: 0
            ))
        }

        for _ in 0..<bulgeParticles {
            let r = Float.random(in: 0...1)
            let radius = r * r * 3.0
            let theta = Float.random(in: 0..<2.0 * .pi)
            let phi = acos(Float.random(in: -1...1))

            let x = radius * sin(phi) * cos(theta)
            let y = radius * cos(phi) * 0.3
            let z = radius * sin(phi) * sin(theta)

            let temperature: Float = Float.random(in: 3000...5500)
            let color = blackbodyColor(temperature: temperature)
            let distFromCenter = radius
            let alpha: Float = max(0.4, 1.0 - distFromCenter / 5.0)

            particles.append(GalaxyParticle(
                position: SIMD3<Float>(x, y, z),
                velocity: SIMD3<Float>(0, 0, 0),
                color: SIMD4<Float>(color.x * alpha, color.y * alpha, color.z * alpha, alpha),
                size: Float.random(in: 1.5...3.5),
                particleType: GalaxyParticleType.bulge.rawValue,
                pad0: 0, pad1: 0, pad2: 0
            ))
        }

        for i in 0..<dustParticles {
            let armIndex = i % numArms
            let armOffset = Float(armIndex) * (2.0 * .pi / Float(numArms))
            let t = Float.random(in: 0.2...1.0)

            let spiralRadius = 2.0 + t * 18.0
            let spiralAngle = armOffset + log(max(spiralRadius, 0.1)) * 2.5 + 0.3

            let spreadX = Float.random(in: -1...1) * (0.5 + t * 1.0)
            let spreadZ = Float.random(in: -1...1) * (0.5 + t * 1.0)

            let x = spiralRadius * cos(spiralAngle) + spreadX
            let y = Float.random(in: -0.1...0.1)
            let z = spiralRadius * sin(spiralAngle) + spreadZ

            particles.append(GalaxyParticle(
                position: SIMD3<Float>(x, y, z),
                velocity: SIMD3<Float>(0, 0, 0),
                color: SIMD4<Float>(0.4, 0.15, 0.05, 0.15),
                size: Float.random(in: 3.0...8.0),
                particleType: GalaxyParticleType.dust.rawValue,
                pad0: 0, pad1: 0, pad2: 0
            ))
        }

        particleCount = particles.count
        particleBuffer = device.makeBuffer(bytes: particles, length: MemoryLayout<GalaxyParticle>.stride * particleCount, options: .storageModeShared)
    }

    func render(encoder: MTLRenderCommandEncoder, uniforms: Uniforms) {
        guard particleCount > 0, let particleBuffer = particleBuffer,
              let pipeline = pipelineState else { return }

        var uniformsData = uniforms
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBuffer(particleBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 1)
        encoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: particleCount)

        if !distantGalaxies.isEmpty, let galaxyBuffer = distantGalaxyBuffer,
           let billboardPipe = billboardPipelineState {
            encoder.setRenderPipelineState(billboardPipe)
            encoder.setVertexBuffer(galaxyBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: distantGalaxies.count)
        }
    }
}