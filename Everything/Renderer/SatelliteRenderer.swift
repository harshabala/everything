import MetalKit
import simd

struct SatelliteData {
    var position: SIMD3<Float>
    var inclination: Float
    var raan: Float
    var eccentricity: Float
    var argPerigee: Float
    var meanAnomaly: Float
    var meanMotion: Float
    var color: SIMD4<Float>
}

struct SatelliteInstance {
    var position: SIMD4<Float>
    var color: SIMD4<Float>
}

class SatelliteRenderer {
    let device: MTLDevice
    var pipelineState: MTLRenderPipelineState?
    var satellites: [SatelliteData] = []
    var instanceBuffer: MTLBuffer?
    private let sceneScale: Float = 6.0 / 6378.137

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat) {
        self.device = device

        let vertexFunction = library.makeFunction(name: "satellite_instanced_vertex")
        let fragmentFunction = library.makeFunction(name: "satellite_instanced_fragment")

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
            print("⚠️ Satellite pipeline init failed: \(error) — pass disabled")
        }
    }

    func loadTLEs(from url: URL) {
        guard let content = try? String(contentsOf: url) else { return }
        let lines = content.components(separatedBy: .newlines)
        var i = 0
        while i + 2 < lines.count {
            let name = lines[i].trimmingCharacters(in: .whitespaces)
            let line1 = lines[i + 1].trimmingCharacters(in: .whitespaces)
            let line2 = lines[i + 2].trimmingCharacters(in: .whitespaces)

            if line1.hasPrefix("1 ") && line2.hasPrefix("2 ") {
                if let sat = parseTLE(name: name, line1: line1, line2: line2) {
                    satellites.append(sat)
                }
            }
            i += 3
        }
        updateInstanceBuffer()
    }

    private func parseTLE(name: String, line1: String, line2: String) -> SatelliteData? {
        let fields2 = line2.split(separator: " ", omittingEmptySubsequences: true)
        guard fields2.count >= 8 else { return nil }

        let inclination = Float(fields2[2]) ?? 0
        let raan = Float(fields2[3]) ?? 0
        let eccentricity = Float("0." + fields2[4]) ?? 0
        let argPerigee = Float(fields2[5]) ?? 0
        let meanAnomaly = Float(fields2[6]) ?? 0
        let meanMotion = Float(fields2[7]) ?? 0

        var color = SIMD4<Float>(1, 1, 0.8, 1)
        if name.contains("GPS") || name.contains("NAVSTAR") {
            color = SIMD4<Float>(1, 1, 0, 1)
        } else if name.contains("STARLINK") || name.contains("IRIDIUM") {
            color = SIMD4<Float>(0.5, 1, 0.5, 1)
        }

        return SatelliteData(
            position: SIMD3<Float>(0, 0, 0),
            inclination: inclination * .pi / 180,
            raan: raan * .pi / 180,
            eccentricity: eccentricity,
            argPerigee: argPerigee * .pi / 180,
            meanAnomaly: meanAnomaly * .pi / 180,
            meanMotion: meanMotion,
            color: color
        )
    }

    func loadSatellites(from records: [TLERecord], at date: Date) {
        let propagator = SGP4Propagator()
        satellites.removeAll()

        for record in records {
            var color = SIMD4<Float>(1, 1, 0.8, 1)
            let name = record.name.uppercased()
            if name.contains("GPS") || name.contains("NAVSTAR") {
                color = SIMD4<Float>(1, 1, 0, 1)
            } else if name.contains("STARLINK") || name.contains("IRIDIUM") {
                color = SIMD4<Float>(0.5, 1, 0.5, 1)
            } else if name.contains("ISS") {
                color = SIMD4<Float>(1, 1, 1, 1)
            } else if name.contains("HUBBLE") {
                color = SIMD4<Float>(0.3, 0.7, 1, 1)
            }

            var position = SIMD3<Float>(0, 0, 0)
            if let result = propagator.propagate(tle: record, at: date) {
                position = SIMD3<Float>(result.position) * sceneScale
            }

            satellites.append(SatelliteData(
                position: position,
                inclination: Float(record.inclination * .pi / 180.0),
                raan: Float(record.raan * .pi / 180.0),
                eccentricity: Float(record.eccentricity),
                argPerigee: Float(record.argPerigee * .pi / 180.0),
                meanAnomaly: Float(record.meanAnomaly * .pi / 180.0),
                meanMotion: Float(record.meanMotion),
                color: color
            ))
        }

        updateInstanceBuffer()
        print("Loaded \(satellites.count) satellites from TLE records")
    }

    func updatePositions(at date: Date) {
        let j2000 = Date(timeIntervalSince1970: 946728000)
        let daysSinceJ2000 = Float(date.timeIntervalSince(j2000) / 86400)

        for i in 0..<satellites.count {
            let sat = satellites[i]
            let meanAnomaly = sat.meanAnomaly + sat.meanMotion * daysSinceJ2000 * 2 * .pi / 1440
            let trueAnomaly = solveKepler(meanAnomaly: meanAnomaly, eccentricity: sat.eccentricity)
            let r = 6371 * pow(1440 / sat.meanMotion, 2.0 / 3.0)
            let pos = computeOrbitalPosition(
                semiMajorAxis: r,
                inclination: sat.inclination,
                raan: sat.raan,
                eccentricity: sat.eccentricity,
                argPerigee: sat.argPerigee,
                trueAnomaly: trueAnomaly
            )
            satellites[i].position = pos * sceneScale
        }
        updateInstanceBuffer()
    }

    private func solveKepler(meanAnomaly: Float, eccentricity: Float) -> Float {
        var e = meanAnomaly
        for _ in 0..<10 {
            e = meanAnomaly + eccentricity * sin(e)
        }
        return e
    }

    private func computeOrbitalPosition(semiMajorAxis: Float, inclination: Float, raan: Float, eccentricity: Float, argPerigee: Float, trueAnomaly: Float) -> SIMD3<Float> {
        let r = semiMajorAxis * (1 - eccentricity * eccentricity) / (1 + eccentricity * cos(trueAnomaly))
        let xOrb = r * cos(trueAnomaly)
        let yOrb = r * sin(trueAnomaly)

        let cosO = cos(raan), sinO = sin(raan)
        let cosI = cos(inclination), sinI = sin(inclination)
        let cosW = cos(argPerigee), sinW = sin(argPerigee)

        let x = (cosO * cosW - sinO * sinW * cosI) * xOrb + (-cosO * sinW - sinO * cosW * cosI) * yOrb
        let y = (sinO * cosW + cosO * sinW * cosI) * xOrb + (-sinO * sinW + cosO * cosW * cosI) * yOrb
        let z = (sinW * sinI) * xOrb + (cosW * sinI) * yOrb

        return SIMD3<Float>(x, z, -y)
    }

    private func updateInstanceBuffer() {
        guard !satellites.isEmpty else { return }
        let instances = satellites.map { sat -> SatelliteInstance in
            SatelliteInstance(position: SIMD4<Float>(sat.position, 1), color: sat.color)
        }
        instanceBuffer = device.makeBuffer(bytes: instances, length: MemoryLayout<SatelliteInstance>.stride * instances.count, options: [])
    }

    func render(encoder: MTLRenderCommandEncoder, uniforms: Uniforms) {
        guard let instanceBuffer = instanceBuffer, !satellites.isEmpty,
              let pipeline = pipelineState else { return }

        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBuffer(instanceBuffer, offset: 0, index: 0)

        var uniformData = uniforms
        encoder.setVertexBytes(&uniformData, length: MemoryLayout<Uniforms>.stride, index: 1)

        encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: 1, instanceCount: satellites.count)
    }
}