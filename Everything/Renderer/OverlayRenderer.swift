import MetalKit
import simd

struct OverlayVertex {
    var position: SIMD2<Float>
    var color: SIMD4<Float>
}

class OverlayRenderer {
    var pipelineState: MTLRenderPipelineState?
    var scaleBarTextTexture: MTLTexture?
    let device: MTLDevice

    init(device: MTLDevice, library: MTLLibrary, colorPixelFormat: MTLPixelFormat) {
        self.device = device

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "overlay_vertex")
        descriptor.fragmentFunction = library.makeFunction(name: "overlay_fragment")
        descriptor.colorAttachments[0].pixelFormat = colorPixelFormat
        descriptor.colorAttachments[0].isBlendingEnabled = true
        descriptor.colorAttachments[0].rgbBlendOperation = .add
        descriptor.colorAttachments[0].alphaBlendOperation = .add
        descriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        descriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        descriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        descriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            print("⚠️ Overlay pipeline init failed: \(error) — pass disabled")
        }
    }

    func render(encoder: MTLRenderCommandEncoder, camera: Camera, viewSize: CGSize, uniforms: Uniforms) {
        guard let pipeline = pipelineState else { return }
        encoder.setRenderPipelineState(pipeline)
        encoder.setCullMode(.none)

        var vertices: [OverlayVertex] = []

        drawCrosshair(into: &vertices, viewSize: viewSize)
        drawScaleBar(into: &vertices, camera: camera, viewSize: viewSize)
        drawCompass(into: &vertices, camera: camera, viewSize: viewSize)

        guard !vertices.isEmpty else { return }

        encoder.setVertexBytes(vertices, length: vertices.count * MemoryLayout<OverlayVertex>.stride, index: 0)

        var viewSizeData = SIMD2<Float>(Float(viewSize.width), Float(viewSize.height))
        encoder.setVertexBytes(&viewSizeData, length: MemoryLayout<SIMD2<Float>>.size, index: 1)

        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: vertices.count)
    }

    private func drawCrosshair(into vertices: inout [OverlayVertex], viewSize: CGSize) {
        let cx = Float(viewSize.width) * 0.5
        let cy = Float(viewSize.height) * 0.5
        let r: Float = 2.0
        let color = SIMD4<Float>(1.0, 1.0, 1.0, 0.5)
        appendQuad(x0: cx - r, y0: cy - r, x1: cx + r, y1: cy + r, color: color, into: &vertices)
    }

    private func drawScaleBar(into vertices: inout [OverlayVertex], camera: Camera, viewSize: CGSize) {
        let w = Float(viewSize.width)
        let h = Float(viewSize.height)
        let barMaxWidth: Float = w * 0.2
        let marginX: Float = 30
        let marginBottom: Float = 40
        let barY = h - marginBottom
        let barLeft = marginX

        let scaleLevel = camera.currentScaleLevel
        let metersPerUnit = scaleMetersPerUnit(for: scaleLevel)
        let fov = camera.fov
        let aspect = camera.aspect

        let cameraDistance = Float(length(camera.position))
        let visibleWorldWidth: Float
        if cameraDistance < 1e3 {
            visibleWorldWidth = 2.0 * max(cameraDistance, 1.0) * tan(fov * 0.5) * aspect
        } else {
            visibleWorldWidth = 2.0 * cameraDistance * tan(fov * 0.5) * aspect
        }

        let pixelsPerMeter = w / max(visibleWorldWidth, 0.001)

        let rawMetersForBar = barMaxWidth / max(pixelsPerMeter, 0.001)
        let niceValueMeters = findNiceMeters(for: rawMetersForBar, scaleLevel: scaleLevel)
        let barPixelWidth = niceValueMeters * pixelsPerMeter

        if barPixelWidth < 20 || barPixelWidth > w * 0.5 { return }

        let barRight = barLeft + barPixelWidth
        let barTop = barY + 2
        let barBottom = barY - 2
        let tickH: Float = 6

        let lineColor = SIMD4<Float>(1.0, 1.0, 1.0, 0.8)

        appendQuad(x0: barLeft, y0: barBottom, x1: barRight, y1: barTop, color: lineColor, into: &vertices)
        appendQuad(x0: barLeft - 1, y0: barBottom - tickH, x1: barLeft + 1, y1: barTop + tickH, color: lineColor, into: &vertices)
        appendQuad(x0: barRight - 1, y0: barBottom - tickH, x1: barRight + 1, y1: barTop + tickH, color: lineColor, into: &vertices)

        let unitLabel = unitLabel(for: scaleLevel)
        let displayValue = niceValueMeters / metersPerUnit
        let labelText = formatScaleValue(displayValue) + " " + unitLabel

        let labelX = barLeft + barPixelWidth * 0.5
        let labelY = barTop + tickH + 14

        for char in labelText {
            if char == "-" || char == "." {
                appendQuad(x0: labelX - 2, y0: labelY - 1, x1: labelX + 2, y1: labelY + 1, color: lineColor, into: &vertices)
            }
        }
    }

    private func drawCompass(into vertices: inout [OverlayVertex], camera: Camera, viewSize: CGSize) {
        let w = Float(viewSize.width)
        let h = Float(viewSize.height)
        let cx = w - 50
        let cy = h - 50
        let arrowLen: Float = 25.0
        let headSize: Float = 6.0

        let northWorld = SIMD3<Float>(0, 1, 0)
        let viewMatrix = camera.viewMatrix
        let projectedN = viewMatrix * SIMD4<Float>(northWorld, 0.0)

        let screenNx = projectedN.x
        let screenNy = -projectedN.y
        let len = sqrt(screenNx * screenNx + screenNy * screenNy)
        guard len > 0.001 else { return }
        let dirX = screenNx / len
        let dirY = screenNy / len

        let tipX = cx + dirX * arrowLen
        let tipY = cy + dirY * arrowLen
        let baseX = cx - dirX * arrowLen * 0.3
        let baseY = cy - dirY * arrowLen * 0.3

        let compassColor = SIMD4<Float>(1.0, 0.9, 0.4, 0.9)

        let perpX = -dirY
        let perpY = dirX
        let headLeftX = tipX - dirX * headSize + perpX * headSize * 0.5
        let headLeftY = tipY - dirY * headSize + perpY * headSize * 0.5
        let headRightX = tipX - dirX * headSize - perpX * headSize * 0.5
        let headRightY = tipY - dirY * headSize - perpY * headSize * 0.5

        appendTriangle(ax: baseX, ay: baseY, bx: tipX, by: tipY, cx: headLeftX, cy: headLeftY, color: compassColor, into: &vertices)
        appendTriangle(ax: baseX, ay: baseY, bx: tipX, by: tipY, cx: headRightX, cy: headRightY, color: compassColor, into: &vertices)
        appendTriangle(ax: tipX, ay: tipY, bx: headLeftX, by: headLeftY, cx: headRightX, cy: headRightY, color: compassColor, into: &vertices)

        let thick: Float = 1.5
        let qx0 = min(baseX, tipX) - thick
        let qy0 = min(baseY, tipY) - thick
        let qx1 = max(baseX, tipX) + thick
        let qy1 = max(baseY, tipY) + thick
        let lineColor = SIMD4<Float>(1.0, 0.9, 0.4, 0.7)
        appendQuad(x0: qx0, y0: qy0, x1: qx1, y1: qy1, color: lineColor, into: &vertices)

        let nLabelX = cx + dirX * (arrowLen + 14)
        let nLabelY = cy + dirY * (arrowLen + 14)
        appendQuad(x0: nLabelX - 4, y0: nLabelY - 1, x1: nLabelX + 4, y1: nLabelY + 1, color: compassColor, into: &vertices)
        appendQuad(x0: nLabelX - 1, y0: nLabelY - 4, x1: nLabelX + 1, y1: nLabelY + 4, color: compassColor, into: &vertices)
    }

    private func appendQuad(x0: Float, y0: Float, x1: Float, y1: Float, color: SIMD4<Float>, into vertices: inout [OverlayVertex]) {
        vertices.append(OverlayVertex(position: SIMD2<Float>(x0, y0), color: color))
        vertices.append(OverlayVertex(position: SIMD2<Float>(x1, y0), color: color))
        vertices.append(OverlayVertex(position: SIMD2<Float>(x0, y1), color: color))
        vertices.append(OverlayVertex(position: SIMD2<Float>(x0, y1), color: color))
        vertices.append(OverlayVertex(position: SIMD2<Float>(x1, y0), color: color))
        vertices.append(OverlayVertex(position: SIMD2<Float>(x1, y1), color: color))
    }

    private func appendTriangle(ax: Float, ay: Float, bx: Float, by: Float, cx: Float, cy: Float, color: SIMD4<Float>, into vertices: inout [OverlayVertex]) {
        vertices.append(OverlayVertex(position: SIMD2<Float>(ax, ay), color: color))
        vertices.append(OverlayVertex(position: SIMD2<Float>(bx, by), color: color))
        vertices.append(OverlayVertex(position: SIMD2<Float>(cx, cy), color: color))
    }

    private func scaleMetersPerUnit(for level: Camera.ScaleLevel) -> Float {
        switch level {
        case .surface: return 1.0
        case .orbital: return 1000.0
        case .planetary: return 1e6
        case .stellar: return 1.496e11
        case .galactic: return 9.461e15
        case .intergalactic: return 3.0857e19
        case .cosmic: return 3.0857e22
        }
    }

    private func unitLabel(for level: Camera.ScaleLevel) -> String {
        switch level {
        case .surface: return "m"
        case .orbital: return "km"
        case .planetary: return "Mm"
        case .stellar: return "AU"
        case .galactic: return "ly"
        case .intergalactic: return "kpc"
        case .cosmic: return "Mpc"
        }
    }

    private func findNiceMeters(for rawMeters: Float, scaleLevel: Camera.ScaleLevel) -> Float {
        let mpu = scaleMetersPerUnit(for: scaleLevel)
        let rawUnits = rawMeters / mpu
        guard rawUnits > 0 else { return rawMeters }
        let magnitude = powf(10.0, floorf(log10f(rawUnits)))
        let residual = rawUnits / magnitude
        let nice: Float
        if residual <= 1.5 { nice = 1.0 }
        else if residual <= 3.5 { nice = 2.0 }
        else if residual <= 7.5 { nice = 5.0 }
        else { nice = 10.0 }
        return nice * magnitude * mpu
    }

    private func formatScaleValue(_ value: Float) -> String {
        if value >= 1000 { return String(format: "%.0f", value) }
        if value >= 100 { return String(format: "%.0f", value) }
        if value >= 10 { return String(format: "%.0f", value) }
        if value >= 1 { return String(format: "%.1f", value) }
        return String(format: "%.2f", value)
    }
}