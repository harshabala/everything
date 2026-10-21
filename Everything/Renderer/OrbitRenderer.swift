import MetalKit
import simd

class OrbitRenderer {
    var pipelineState: MTLRenderPipelineState?

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat = .rgba16Float) {
        let vertexFunction = library.makeFunction(name: "orbit_line_vertex")!
        let fragmentFunction = library.makeFunction(name: "orbit_line_fragment")!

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
        vertexDescriptor.attributes[0].format = .float3
        vertexDescriptor.attributes[0].offset = 0
        vertexDescriptor.attributes[0].bufferIndex = 0
        vertexDescriptor.attributes[1].format = .float4
        vertexDescriptor.attributes[1].offset = 12
        vertexDescriptor.attributes[1].bufferIndex = 0
        vertexDescriptor.layouts[0].stride = 28
        vertexDescriptor.layouts[0].stepFunction = .perVertex

        descriptor.vertexDescriptor = vertexDescriptor

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            print("⚠️ Orbit pipeline init failed: \(error) — pass disabled")
        }
    }

    func computeOrbitPoints(semiMajorAxis: Float, eccentricity: Float, inclination: Float, longitudeOfAscendingNode: Float, argumentOfPeriapsis: Float, meanAnomaly: Float = 0, segments: Int = 360) -> [SIMD3<Float>] {
        var points = [SIMD3<Float>]()
        points.reserveCapacity(segments)

        let cosOmega = cos(longitudeOfAscendingNode)
        let sinOmega = sin(longitudeOfAscendingNode)
        let cosI = cos(inclination)
        let sinI = sin(inclination)
        let cosW = cos(argumentOfPeriapsis)
        let sinW = sin(argumentOfPeriapsis)

        let pX = cosOmega * cosW - sinOmega * sinW * cosI
        let pY = sinOmega * cosW + cosOmega * sinW * cosI
        let pZ = sinW * sinI

        let qX = -cosOmega * sinW - sinOmega * cosW * cosI
        let qY = -sinOmega * sinW + cosOmega * cosW * cosI
        let qZ = cosW * sinI

        for i in 0..<segments {
            let M = 2.0 * Float.pi * Float(i) / Float(segments) + meanAnomaly

            var E = M
            for _ in 0..<20 {
                let dE = (E - eccentricity * sin(E) - M) / (1.0 - eccentricity * cos(E))
                E -= dE
                if abs(dE) < 1e-8 { break }
            }

            let cosE = cos(E)
            let sinE = sin(E)
            let denom = 1.0 - eccentricity * cosE
            let cosV = (cosE - eccentricity) / denom
            let sinV = sqrt(1.0 - eccentricity * eccentricity) * sinE / denom
            let trueAnomaly = atan2(sinV, cosV)

            let r = semiMajorAxis * (1.0 - eccentricity * eccentricity) / (1.0 + eccentricity * cos(trueAnomaly))

            let x = r * cos(trueAnomaly)
            let y = r * sin(trueAnomaly)

            let worldX = pX * x + qX * y
            let worldY = pY * x + qY * y
            let worldZ = pZ * x + qZ * y

            points.append(SIMD3<Float>(worldX, worldY, worldZ))
        }

        return points
    }

    func renderOrbitLine(encoder: MTLRenderCommandEncoder, positions: [SIMD3<Float>], color: SIMD4<Float>, uniforms: Uniforms) {
        guard positions.count >= 2,
              let pipeline = pipelineState else { return }
        let device = pipeline.device
        var vertexData = [Float]()
        vertexData.reserveCapacity(positions.count * 7)

        for i in 0..<positions.count {
            vertexData.append(positions[i].x)
            vertexData.append(positions[i].y)
            vertexData.append(positions[i].z)
            vertexData.append(color.x)
            vertexData.append(color.y)
            vertexData.append(color.z)
            vertexData.append(color.w)
        }

        guard let vertexBuffer = device.makeBuffer(bytes: vertexData, length: vertexData.count * MemoryLayout<Float>.size, options: .storageModeShared) else { return }

        var uniformsData = uniforms
        uniformsData.modelMatrix = matrix_identity_float4x4

        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 1)

        encoder.drawPrimitives(type: .line, vertexStart: 0, vertexCount: positions.count)
    }
}