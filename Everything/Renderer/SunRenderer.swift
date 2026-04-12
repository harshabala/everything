import MetalKit
import simd
import Combine
import AppKit

struct SunUniformsSwift {
    var position: SIMD3<Float>
    var sunRadius: Float
    var coronaIntensity: Float
    var granulationScale: Float
    var prominenceActivity: Float
    var solarCyclePhase: Float
}

struct ProminenceParticle {
    var position: SIMD3<Float>
    var pad0: Float
    var velocity: SIMD3<Float>
    var pad1: Float
    var lifetime: Float
    var maxLifetime: Float
    var size: Float
    var pad2: Float
}

class SunRenderer {
    let device: MTLDevice
    var sunSurfacePipeline: MTLRenderPipelineState?
    var coronaPipeline: MTLRenderPipelineState?
    var prominencePipeline: MTLRenderPipelineState?
    var subsurfacePipeline: MTLRenderPipelineState?
    let sphereMesh: (vertexBuffer: MTLBuffer, indexBuffer: MTLBuffer, indexCount: Int)
    let quadVertexBuffer: MTLBuffer

    var sunUniforms: SunUniformsSwift
    var prominenceParticleBuffer: MTLBuffer?
    var prominenceParticleCount: Int = 0
    var particles: [ProminenceParticle] = []
    var lastEmitTime: Float = 0
    
    var sdoTexture: MTLTexture?
    private nonisolated(unsafe) var cancellables = Set<AnyCancellable>()

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat = .bgra8Unorm_srgb) {
        self.device = device

        sphereMesh = CelestialBodyRenderer.createSphereMesh(device: device, segments: 128)

        let quadVertices: [Float] = [
            -1, -1,  1, -1, -1,  1,
            -1,  1,  1, -1,  1,  1,
        ]
        quadVertexBuffer = device.makeBuffer(bytes: quadVertices, length: quadVertices.count * MemoryLayout<Float>.size, options: .storageModeShared)!

        sunUniforms = SunUniformsSwift(
            position: SIMD3<Float>(100, 0, 0),
            sunRadius: 6.0,
            coronaIntensity: 1.0,
            granulationScale: 1.0,
            prominenceActivity: 0.5,
            solarCyclePhase: 0.0
        )

        func makePipeline(
            vertexName: String,
            fragmentName: String,
            isBlending: Bool = false,
            blendSourceRGB: MTLBlendFactor = .sourceAlpha,
            blendDestRGB: MTLBlendFactor = .oneMinusSourceAlpha,
            blendSourceAlpha: MTLBlendFactor = .sourceAlpha,
            blendDestAlpha: MTLBlendFactor = .oneMinusSourceAlpha,
            hasDepth: Bool = true,
            vertexDescriptor: MTLVertexDescriptor? = nil
        ) -> MTLRenderPipelineState? {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: vertexName)
            descriptor.fragmentFunction = library.makeFunction(name: fragmentName)
            guard let vertFn = descriptor.vertexFunction,
                  let fragFn = descriptor.fragmentFunction else {
                print("⚠️ Sun shader functions not found for \(vertexName) — pass disabled")
                return nil
            }
            descriptor.vertexFunction = vertFn
            descriptor.fragmentFunction = fragFn
            descriptor.colorAttachments[0].pixelFormat = colorPixelFormat
            if isBlending {
                descriptor.colorAttachments[0].isBlendingEnabled = true
                descriptor.colorAttachments[0].sourceRGBBlendFactor = blendSourceRGB
                descriptor.colorAttachments[0].destinationRGBBlendFactor = blendDestRGB
                descriptor.colorAttachments[0].sourceAlphaBlendFactor = blendSourceAlpha
                descriptor.colorAttachments[0].destinationAlphaBlendFactor = blendDestAlpha
            }
            if hasDepth {
                descriptor.depthAttachmentPixelFormat = .depth32Float
            }
            if let vd = vertexDescriptor {
                descriptor.vertexDescriptor = vd
            }
            do {
                return try device.makeRenderPipelineState(descriptor: descriptor)
            } catch {
                print("⚠️ Sun pipeline init failed for \(vertexName): \(error) — pass disabled")
                return nil
            }
        }

        let sphereVertexDescriptor = MTLVertexDescriptor()
        sphereVertexDescriptor.attributes[0].format = .float4
        sphereVertexDescriptor.attributes[0].offset = 0
        sphereVertexDescriptor.attributes[0].bufferIndex = 0
        sphereVertexDescriptor.attributes[1].format = .float4
        sphereVertexDescriptor.attributes[1].offset = 16
        sphereVertexDescriptor.attributes[1].bufferIndex = 0
        sphereVertexDescriptor.attributes[2].format = .float2
        sphereVertexDescriptor.attributes[2].offset = 32
        sphereVertexDescriptor.attributes[2].bufferIndex = 0
        sphereVertexDescriptor.attributes[3].format = .float3
        sphereVertexDescriptor.attributes[3].offset = 40
        sphereVertexDescriptor.attributes[3].bufferIndex = 0
        sphereVertexDescriptor.layouts[0].stride = 56
        sphereVertexDescriptor.layouts[0].stepFunction = .perVertex

        sunSurfacePipeline = makePipeline(
            vertexName: "sun_surface_vertex",
            fragmentName: "sun_surface_fragment",
            isBlending: false,
            hasDepth: true,
            vertexDescriptor: sphereVertexDescriptor
        )

        coronaPipeline = makePipeline(
            vertexName: "sun_corona_vertex",
            fragmentName: "sun_corona_fragment",
            isBlending: true,
            blendSourceRGB: .sourceAlpha,
            blendDestRGB: .one,
            blendSourceAlpha: .sourceAlpha,
            blendDestAlpha: .one,
            hasDepth: false
        )

        prominencePipeline = makePipeline(
            vertexName: "sun_prominence_vertex",
            fragmentName: "sun_prominence_fragment",
            isBlending: true,
            blendSourceRGB: .sourceAlpha,
            blendDestRGB: .one,
            blendSourceAlpha: .sourceAlpha,
            blendDestAlpha: .one,
            hasDepth: true
        )

        subsurfacePipeline = makePipeline(
            vertexName: "sun_subsurface_vertex",
            fragmentName: "sun_subsurface_fragment",
            isBlending: true,
            blendSourceRGB: .sourceAlpha,
            blendDestRGB: .one,
            blendSourceAlpha: .sourceAlpha,
            blendDestAlpha: .one,
            hasDepth: true,
            vertexDescriptor: sphereVertexDescriptor
        )

        initializeProminenceParticles()
    }

    func initializeProminenceParticles() {
        let maxParticles = 500
        particles = []
        for _ in 0..<maxParticles {
            particles.append(createParticle())
        }
        prominenceParticleCount = maxParticles
        updateParticleBuffer()
    }

    func createParticle() -> ProminenceParticle {
        let theta = Float.random(in: 0..<2.0 * .pi)
        let phi = Float.random(in: -0.3...0.3)
        let r = sunUniforms.sunRadius
        let pos = SIMD3<Float>(
            r * cos(phi) * cos(theta),
            r * sin(phi),
            r * cos(phi) * sin(theta)
        )

        let speed: Float = Float.random(in: 0.5...2.0)
        let outward = normalize(pos)
        let tangential = normalize(cross(outward, SIMD3<Float>(0, 1, 0)))
        let arcDir = normalize(outward * 0.7 + tangential * Float.random(in: -0.3...0.3) + SIMD3<Float>(0, Float.random(in: -0.2...0.2), 0))
        let vel = arcDir * speed

        let maxLife: Float = Float.random(in: 2.0...6.0)
        return ProminenceParticle(
            position: pos,
            pad0: 0,
            velocity: vel,
            pad1: 0,
            lifetime: Float.random(in: 0...maxLife),
            maxLifetime: maxLife,
            size: Float.random(in: 0.1...0.3),
            pad2: 0
        )
    }

    func updateParticleBuffer() {
        guard !particles.isEmpty else { return }
        prominenceParticleBuffer = device.makeBuffer(bytes: particles, length: MemoryLayout<ProminenceParticle>.stride * particles.count, options: .storageModeShared)
    }

    func updateParticles(dt: Float) {
        let sunPos = sunUniforms.position
        let sunR = sunUniforms.sunRadius
        let gravity: Float = 50.0

        for i in 0..<particles.count {
            particles[i].lifetime += dt
            if particles[i].lifetime >= particles[i].maxLifetime {
                particles[i] = createParticle()
                particles[i].lifetime = 0
                continue
            }

            let toSun = sunPos - particles[i].position
            let dist = length(toSun)
            let sunDist = max(dist, 0.01)
            let gravAccel = normalize(toSun) * gravity / max(sunDist * sunDist, 0.1)

            let lifecycle = particles[i].lifetime / particles[i].maxLifetime
            let magneticArc = normalize(cross(normalize(particles[i].position - sunPos), SIMD3<Float>(0, 1, 0))) * cos(lifecycle * .pi) * 0.3

            particles[i].velocity += (gravAccel + magneticArc) * dt
            particles[i].position += particles[i].velocity * dt

            let surfaceDist = dist - sunR
            if surfaceDist < 0.1 {
                let pushDir = normalize(particles[i].position - sunPos)
                particles[i].position = sunPos + pushDir * (sunR + 0.11)
                let dotProd = dot(particles[i].velocity, pushDir)
                if dotProd < 0 {
                    particles[i].velocity -= pushDir * dotProd * 1.5
                }
            }

            let maxDist = sunR * 3.0
            if dist > maxDist {
                particles[i] = createParticle()
                particles[i].lifetime = 0
            }
        }
        updateParticleBuffer()
    }

    func render(encoder: MTLRenderCommandEncoder, uniforms: Uniforms) {
        renderSurface(into: encoder, sunUniforms: sunUniforms, uniforms: uniforms)
        renderSubsurface(into: encoder, sunUniforms: sunUniforms, uniforms: uniforms)
        renderCorona(into: encoder, sunUniforms: sunUniforms, uniforms: uniforms)
        renderProminences(into: encoder, sunUniforms: sunUniforms, uniforms: uniforms)
    }

    func renderSurface(into encoder: MTLRenderCommandEncoder, sunUniforms: SunUniformsSwift, uniforms: Uniforms) {
        let modelMatrix = float4x4.translation(sunUniforms.position) * float4x4.scale(SIMD3<Float>(sunUniforms.sunRadius, sunUniforms.sunRadius, sunUniforms.sunRadius))
        let normalMatrix = modelMatrix.transpose.inverse

        var uniformsData = uniforms
        uniformsData.modelMatrix = modelMatrix
        uniformsData.normalMatrix = normalMatrix

        struct SunSurfaceFragmentUniforms {
            var position: simd_float3
            var sunRadius: Float
            var coronaIntensity: Float
            var granulationScale: Float
            var prominenceActivity: Float
            var solarCyclePhase: Float
            var time: Float
            var pad0: Float
            var pad1: Float
            var pad2: Float
        }

        var fragUniforms = SunSurfaceFragmentUniforms(
            position: sunUniforms.position,
            sunRadius: sunUniforms.sunRadius,
            coronaIntensity: sunUniforms.coronaIntensity,
            granulationScale: sunUniforms.granulationScale,
            prominenceActivity: sunUniforms.prominenceActivity,
            solarCyclePhase: sunUniforms.solarCyclePhase,
            time: uniforms.time,
            pad0: 0, pad1: 0, pad2: 0
        )
        
        let hasSDO: Int32 = sdoTexture != nil ? 1 : 0
        var hasSDOVal = hasSDO

        guard let sunSurfacePipeline = sunSurfacePipeline else { return }
        encoder.setRenderPipelineState(sunSurfacePipeline)
        encoder.setVertexBuffer(sphereMesh.vertexBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&uniformsData, length: MemoryLayout<Uniforms>.size, index: 1)
        encoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.size, index: 0)
        encoder.setFragmentBytes(&fragUniforms, length: MemoryLayout<SunSurfaceFragmentUniforms>.size, index: 1)
        if let sdoTexture = sdoTexture {
            encoder.setFragmentTexture(sdoTexture, index: 0)
        }
        encoder.setFragmentBytes(&hasSDOVal, length: MemoryLayout<Int32>.size, index: 2)
        encoder.drawIndexedPrimitives(type: .triangle, indexCount: sphereMesh.indexCount, indexType: .uint32, indexBuffer: sphereMesh.indexBuffer, indexBufferOffset: 0)
    }

    func renderSubsurface(into encoder: MTLRenderCommandEncoder, sunUniforms: SunUniformsSwift, uniforms: Uniforms) {
        let subsurfaceScale = sunUniforms.sunRadius * 0.98
        let modelMatrix = float4x4.translation(sunUniforms.position) * float4x4.scale(SIMD3<Float>(subsurfaceScale, subsurfaceScale, subsurfaceScale))
        let normalMatrix = modelMatrix.transpose.inverse

        var uniformsData = uniforms
        uniformsData.modelMatrix = modelMatrix
        uniformsData.normalMatrix = normalMatrix

        struct SunSurfaceFragmentUniforms {
            var position: simd_float3
            var sunRadius: Float
            var coronaIntensity: Float
            var granulationScale: Float
            var prominenceActivity: Float
            var solarCyclePhase: Float
            var time: Float
            var pad0: Float
            var pad1: Float
            var pad2: Float
        }

        var fragUniforms = SunSurfaceFragmentUniforms(
            position: sunUniforms.position,
            sunRadius: sunUniforms.sunRadius,
            coronaIntensity: sunUniforms.coronaIntensity,
            granulationScale: sunUniforms.granulationScale,
            prominenceActivity: sunUniforms.prominenceActivity,
            solarCyclePhase: sunUniforms.solarCyclePhase,
            time: uniforms.time,
            pad0: 0, pad1: 0, pad2: 0
        )

        guard let subsurfacePipeline = subsurfacePipeline else { return }
        encoder.setRenderPipelineState(subsurfacePipeline)
        encoder.setVertexBuffer(sphereMesh.vertexBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&uniformsData, length: MemoryLayout<Uniforms>.size, index: 1)
        encoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.size, index: 0)
        encoder.setFragmentBytes(&fragUniforms, length: MemoryLayout<SunSurfaceFragmentUniforms>.size, index: 1)
        encoder.drawIndexedPrimitives(type: .triangle, indexCount: sphereMesh.indexCount, indexType: .uint32, indexBuffer: sphereMesh.indexBuffer, indexBufferOffset: 0)
    }

    func renderCorona(into encoder: MTLRenderCommandEncoder, sunUniforms: SunUniformsSwift, uniforms: Uniforms) {
        struct CoronaUniforms {
            var viewMatrix: simd_float4x4
            var projectionMatrix: simd_float4x4
            var invProjection: simd_float4x4
            var sunPosition: simd_float3
            var sunRadius: Float
            var coronaIntensity: Float
            var time: Float
            var pad0: Float
            var pad1: Float
        }

        let invProj = uniforms.projectionMatrix.inverse
        var coronaUniforms = CoronaUniforms(
            viewMatrix: uniforms.viewMatrix,
            projectionMatrix: uniforms.projectionMatrix,
            invProjection: invProj,
            sunPosition: sunUniforms.position,
            sunRadius: sunUniforms.sunRadius,
            coronaIntensity: sunUniforms.coronaIntensity,
            time: uniforms.time,
            pad0: 0,
            pad1: 0
        )

        guard let coronaPipeline = coronaPipeline else { return }
        encoder.setRenderPipelineState(coronaPipeline)
        encoder.setVertexBuffer(quadVertexBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&coronaUniforms, length: MemoryLayout<CoronaUniforms>.size, index: 1)
        encoder.setFragmentBytes(&coronaUniforms, length: MemoryLayout<CoronaUniforms>.size, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
    }

    func renderProminences(into encoder: MTLRenderCommandEncoder, sunUniforms: SunUniformsSwift, uniforms: Uniforms) {
        guard prominenceParticleCount > 0, let buffer = prominenceParticleBuffer else { return }

        struct ProminenceUniforms {
            var viewMatrix: simd_float4x4
            var projectionMatrix: simd_float4x4
            var sunPosition: simd_float3
            var sunRadius: Float
            var time: Float
        }

        var promUniforms = ProminenceUniforms(
            viewMatrix: uniforms.viewMatrix,
            projectionMatrix: uniforms.projectionMatrix,
            sunPosition: sunUniforms.position,
            sunRadius: sunUniforms.sunRadius,
            time: uniforms.time
        )

        guard let prominencePipeline = prominencePipeline else { return }
        encoder.setRenderPipelineState(prominencePipeline)
        encoder.setVertexBuffer(buffer, offset: 0, index: 0)
        encoder.setVertexBytes(&promUniforms, length: MemoryLayout<ProminenceUniforms>.size, index: 1)
        encoder.setFragmentBytes(&promUniforms, length: MemoryLayout<ProminenceUniforms>.size, index: 0)
        encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: prominenceParticleCount)
    }
    
    @MainActor func startSDOListener(liveData: LiveDataManager) {
        liveData.$sdoImagery
            .receive(on: DispatchQueue.main)
            .compactMap { $0 }
            .sink { [weak self] (imageSet: SDOImageSet) in
                if let imageData = imageSet.images["0304"] {
                    self?.updateSDOTexture(from: imageData)
                }
            }
            .store(in: &cancellables)
    }
    
    func updateSDOTexture(from imageData: Data) {
        guard let imageSource = CGImageSourceCreateWithData(imageData as CFData, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(imageSource, 0, nil) else {
            return
        }
        
        let textureLoader = MTKTextureLoader(device: device)
        do {
            sdoTexture = try textureLoader.newTexture(cgImage: cgImage, options: [
                .textureUsage: MTLTextureUsage.shaderRead.rawValue,
                .textureStorageMode: MTLStorageMode.private.rawValue,
                .generateMipmaps: false
            ])
        } catch {
            print("Failed to create SDO texture: \(error)")
        }
    }
    
    func loadSDOImage(urlString: String) {
        guard let url = URL(string: urlString) else { return }
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                await MainActor.run {
                    self.updateSDOTexture(from: data)
                }
            } catch {
                print("Failed to load SDO image: \(error)")
            }
        }
    }
}