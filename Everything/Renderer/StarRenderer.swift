import MetalKit
import simd

enum LODTier {
    case near   // magnitude < 3.0 - bright named stars, 3D billboarded sprites
    case medium // magnitude 3.0-6.0 - naked-eye stars, colored point sprites
    case far    // magnitude > 6.0 - dim stars, handled by procedural background
}

struct StarData {
    var position: SIMD3<Float>
    var magnitude: Float
    var colorTemperature: Float
    var size: Float
}

struct MediumStarIn {
    var position: SIMD3<Float>
    var magnitude: Float
    var colorTemperature: Float
    var pad: Float = 0
}

class StarRenderer {
    var starBuffer: MTLBuffer?
    var pipelineState: MTLRenderPipelineState?
    
    var nearBuffer: MTLBuffer?
    var mediumBuffer: MTLBuffer?
    var farBuffer: MTLBuffer?
    
    var mediumPipeline: MTLRenderPipelineState?
    var starCount: Int = 0
    
    var nearCount: Int = 0
    var mediumCount: Int = 0
    var farCount: Int = 0
    
    var spatialEngine: SpatialEngine?
    private var filteredIndices: [Int] = []

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat = .bgra8Unorm_srgb) {
        let vertexFunction = library.makeFunction(name: "star_vertex_new")!
        let fragmentFunction = library.makeFunction(name: "star_fragment_new")!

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
        vertexDescriptor.attributes[0].format = .float3
        vertexDescriptor.attributes[0].offset = 0
        vertexDescriptor.attributes[0].bufferIndex = 0
        vertexDescriptor.attributes[1].format = .float
        vertexDescriptor.attributes[1].offset = 12
        vertexDescriptor.attributes[1].bufferIndex = 0
        vertexDescriptor.attributes[2].format = .float
        vertexDescriptor.attributes[2].offset = 16
        vertexDescriptor.attributes[2].bufferIndex = 0
        vertexDescriptor.attributes[3].format = .float
        vertexDescriptor.attributes[3].offset = 20
        vertexDescriptor.attributes[3].bufferIndex = 0
        vertexDescriptor.layouts[0].stride = 24
        vertexDescriptor.layouts[0].stepFunction = .perVertex

        descriptor.vertexDescriptor = vertexDescriptor

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            print("⚠️ Star pipeline init failed: \(error) — pass disabled")
        }
        
        // Medium star pipeline
        if let medVertex = library.makeFunction(name: "star_medium_vertex"),
           let medFragment = library.makeFunction(name: "star_medium_fragment") {
            let medDescriptor = MTLRenderPipelineDescriptor()
            medDescriptor.vertexFunction = medVertex
            medDescriptor.fragmentFunction = medFragment
            medDescriptor.colorAttachments[0].pixelFormat = colorPixelFormat
            medDescriptor.colorAttachments[0].isBlendingEnabled = true
            medDescriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
            medDescriptor.colorAttachments[0].destinationRGBBlendFactor = .one
            medDescriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
            medDescriptor.colorAttachments[0].destinationAlphaBlendFactor = .one
            medDescriptor.depthAttachmentPixelFormat = .depth32Float
            
            let medVertexDesc = MTLVertexDescriptor()
            medVertexDesc.attributes[0].format = .float3
            medVertexDesc.attributes[0].offset = 0
            medVertexDesc.attributes[0].bufferIndex = 0
            medVertexDesc.attributes[1].format = .float
            medVertexDesc.attributes[1].offset = 12
            medVertexDesc.attributes[1].bufferIndex = 0
            medVertexDesc.attributes[2].format = .float
            medVertexDesc.attributes[2].offset = 16
            medVertexDesc.attributes[2].bufferIndex = 0
            medVertexDesc.layouts[0].stride = 20
            medVertexDesc.layouts[0].stepFunction = .perVertex
            
            medDescriptor.vertexDescriptor = medVertexDesc
            
            do {
                mediumPipeline = try device.makeRenderPipelineState(descriptor: medDescriptor)
            } catch {
                print("Failed to create medium star pipeline: \(error)")
            }
        }
    }

    static func tierForMagnitude(_ mag: Float) -> LODTier {
        if mag < 3.0 {
            return .near
        } else if mag <= 6.0 {
            return .medium
        } else {
            return .far
        }
    }

    func generateStars(count: Int, device: MTLDevice) {
        var stars = [StarData]()
        stars.reserveCapacity(count)

        for _ in 0..<count {
            let theta = Float.random(in: 0 ..< .pi * 2)
            let phi = acos(Float.random(in: -1 ... 1))
            let radius: Float = 1000.0

            let x = radius * sin(phi) * cos(theta)
            let y = radius * sin(phi) * sin(theta)
            let z = radius * cos(phi)

            let u = Float.random(in: 0 ... 1)
            let magnitude: Float
            if u < 0.7 {
                magnitude = Float.random(in: 4.0 ... 6.5)
            } else if u < 0.95 {
                magnitude = Float.random(in: 2.0 ... 4.0)
            } else {
                magnitude = Float.random(in: -1.0 ... 2.0)
            }

            let spectralRandom = Float.random(in: 0 ... 1)
            let colorTemperature: Float
            if spectralRandom < 0.003 {
                colorTemperature = Float.random(in: 30000 ... 50000)
            } else if spectralRandom < 0.01 {
                colorTemperature = Float.random(in: 10000 ... 30000)
            } else if spectralRandom < 0.05 {
                colorTemperature = Float.random(in: 7500 ... 10000)
            } else if spectralRandom < 0.15 {
                colorTemperature = Float.random(in: 6000 ... 7500)
            } else if spectralRandom < 0.35 {
                colorTemperature = Float.random(in: 5200 ... 6000)
            } else if spectralRandom < 0.75 {
                colorTemperature = Float.random(in: 3700 ... 5200)
            } else {
                colorTemperature = Float.random(in: 2400 ... 3700)
            }

            let size: Float = 1.0

            stars.append(StarData(
                position: SIMD3<Float>(x, y, z),
                magnitude: magnitude,
                colorTemperature: colorTemperature,
                size: size
            ))
        }

        starCount = count
        starBuffer = device.makeBuffer(bytes: stars, length: MemoryLayout<StarData>.stride * count, options: .storageModeShared)
    }

    func loadStars(from url: URL) {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else {
            print("Failed to read star catalog from \(url)")
            return
        }

        var stars = [StarData]()
        let lines = content.split(separator: "\n", omittingEmptySubsequences: true)

        guard lines.count > 1 else { return }

        for line in lines.dropFirst() {
            let fields = line.split(separator: ",", omittingEmptySubsequences: true).map { String($0).trimmingCharacters(in: .whitespaces) }
            guard fields.count >= 9 else { continue }

            guard let raHours = Float(fields[7]),
                  let decDeg = Float(fields[8]),
                  let distPc = Float(fields[9]),
                  let mag = Float(fields[13]),
                  let colorIndex = Float(fields[16])
            else { continue }

            let raRad = raHours * (.pi / 12.0)
            let decRad = decDeg * (.pi / 180.0)

            let scale: Float = 1000.0
            let dist = max(distPc, 0.001)
            let x = scale * dist * cos(decRad) * cos(raRad)
            let y = scale * dist * cos(decRad) * sin(raRad)
            let z = scale * dist * sin(decRad)

            let bv = max(-0.4, min(2.0, colorIndex))
            let temperature = 4600.0 * (1.0 / (0.92 * bv + 1.7) + 1.0 / (0.92 * bv + 0.62))

            stars.append(StarData(
                position: SIMD3<Float>(x, y, z),
                magnitude: mag,
                colorTemperature: temperature,
                size: 1.0
            ))
        }

        starCount = stars.count
        let device = starBuffer?.device ?? MTLCreateSystemDefaultDevice()!
        starBuffer = device.makeBuffer(bytes: stars, length: MemoryLayout<StarData>.stride * stars.count, options: .storageModeShared)
        print("Loaded \(stars.count) stars from catalog")
    }

    func loadStars(stars: [HYGStar]) {
        var nearStars = [StarData]()
        var mediumStars = [MediumStarIn]()
        
        nearStars.reserveCapacity(stars.count / 10)
        mediumStars.reserveCapacity(stars.count)

        let scale: Float = 1000.0
        for star in stars {
            guard star.mag <= 8.0 else { continue }

            let pos = SIMD3<Float>(star.position) * scale
            let temp = Float(star.temperature)
            let colorTemp = temp > 0 ? temp : 5778.0
            let mag = Float(star.mag)

            switch StarRenderer.tierForMagnitude(mag) {
            case .near:
                nearStars.append(StarData(
                    position: pos,
                    magnitude: mag,
                    colorTemperature: colorTemp,
                    size: max(1.0, 8.0 - mag * 1.5)
                ))
            case .medium:
                mediumStars.append(MediumStarIn(
                    position: pos,
                    magnitude: mag,
                    colorTemperature: colorTemp,
                    pad: 0
                ))
            case .far:
                break
            }
        }

        let device = starBuffer?.device ?? MTLCreateSystemDefaultDevice()!
        
        if !nearStars.isEmpty {
            nearCount = nearStars.count
            nearBuffer = device.makeBuffer(
                bytes: nearStars,
                length: MemoryLayout<StarData>.stride * nearStars.count,
                options: .storageModeShared
            )
        }
        
        if !mediumStars.isEmpty {
            mediumCount = mediumStars.count
            mediumBuffer = device.makeBuffer(
                bytes: mediumStars,
                length: MemoryLayout<MediumStarIn>.stride * mediumStars.count,
                options: .storageModeShared
            )
        }

        starCount = nearStars.count + mediumStars.count
        print("LOD: \(nearStars.count) near, \(mediumStars.count) medium stars")
    }

    @MainActor
    func loadStarsSpatial(stars: [HYGStar], engine: SpatialEngine) {
        spatialEngine = engine
        engine.clear()

        for star in stars {
            guard star.mag <= 8.0 else { continue }
            engine.insert(position: star.position, radius: 0, type: .star)
        }

        loadStars(stars: stars)
    }

    func render(encoder: MTLRenderCommandEncoder, uniforms: Uniforms, cameraPosition: SIMD3<Double>? = nil) {
        var uniformsData = uniforms
        
        if let camPos = cameraPosition {
            uniformsData.cameraPosition = SIMD3<Float>(Float(camPos.x), Float(camPos.y), Float(camPos.z))
        }
        
        if nearCount > 0, let nearBuffer = nearBuffer, let pipeline = pipelineState {
            encoder.setRenderPipelineState(pipeline)
            encoder.setVertexBuffer(nearBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: nearCount)
        }
        
        if mediumCount > 0, let mediumBuffer = mediumBuffer, let mediumPipeline = mediumPipeline {
            encoder.setRenderPipelineState(mediumPipeline)
            encoder.setVertexBuffer(mediumBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: mediumCount)
        }
    }
}