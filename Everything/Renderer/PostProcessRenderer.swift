import MetalKit
import simd

class PostProcessRenderer {
    let device: MTLDevice

    var brightnessExtractPipeline: MTLRenderPipelineState?
    var gaussianBlurPipeline: MTLRenderPipelineState?
    var anamorphicBlurPipeline: MTLRenderPipelineState?
    var bloomCompositePipeline: MTLRenderPipelineState?
    var tonemapPipeline: MTLRenderPipelineState?

    var hdrRenderTarget: MTLTexture?
    var depthTexture: MTLTexture?
    var brightnessTexture: MTLTexture?
    var blurTempA: MTLTexture?
    var blurTightResult: MTLTexture?
    var blurWideResult: MTLTexture?
    var blurUltraResult: MTLTexture?
    var blurAnamorphicResult: MTLTexture?
    var compositeTexture: MTLTexture?

    var exposure: Float = 1.0
    var bloomIntensity: Float = 0.5
    var currentSize: CGSize = .zero

    init(device: MTLDevice, library: MTLLibrary) {
        self.device = device

        func makePipeline(vertexName: String, fragmentName: String, pixelFormat: MTLPixelFormat = .rgba16Float) -> MTLRenderPipelineState? {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: vertexName)
            descriptor.fragmentFunction = library.makeFunction(name: fragmentName)
            guard let _ = descriptor.vertexFunction,
                  let _ = descriptor.fragmentFunction else {
                print("⚠️ Shader functions not found for \(fragmentName) — pass disabled")
                return nil
            }
            descriptor.colorAttachments[0].pixelFormat = pixelFormat
            do {
                return try device.makeRenderPipelineState(descriptor: descriptor)
            } catch {
                print("⚠️ Post-process pipeline init failed for \(fragmentName): \(error) — pass disabled")
                return nil
            }
        }

        brightnessExtractPipeline = makePipeline(vertexName: "postprocess_quad_vertex", fragmentName: "brightnessExtract_fragment")
        gaussianBlurPipeline = makePipeline(vertexName: "postprocess_quad_vertex", fragmentName: "gaussianBlur_fragment")
        anamorphicBlurPipeline = makePipeline(vertexName: "postprocess_quad_vertex", fragmentName: "anamorphicBlur_fragment")
        bloomCompositePipeline = makePipeline(vertexName: "postprocess_quad_vertex", fragmentName: "bloomComposite_fragment")
        tonemapPipeline = makePipeline(vertexName: "postprocess_quad_vertex", fragmentName: "tonemap_fragment", pixelFormat: .bgra8Unorm_srgb)
    }

    func ensureRenderTargets(size: CGSize, device: MTLDevice) {
        let width = Int(size.width)
        let height = Int(size.height)
        guard width > 0 && height > 0 else { return }

        if currentSize == size { return }
        currentSize = size

        func makeTexture(pixelFormat: MTLPixelFormat, width: Int, height: Int, usage: MTLTextureUsage = [.shaderRead, .renderTarget]) -> MTLTexture {
            let desc = MTLTextureDescriptor()
            desc.pixelFormat = pixelFormat
            desc.width = width
            desc.height = height
            desc.usage = usage
            desc.storageMode = .private
            return device.makeTexture(descriptor: desc)!
        }

        hdrRenderTarget = makeTexture(pixelFormat: .rgba16Float, width: width, height: height)
        depthTexture = makeTexture(pixelFormat: .depth32Float, width: width, height: height, usage: .renderTarget)
        brightnessTexture = makeTexture(pixelFormat: .rgba16Float, width: width, height: height)
        blurTempA = makeTexture(pixelFormat: .rgba16Float, width: width, height: height)
        blurTightResult = makeTexture(pixelFormat: .rgba16Float, width: width, height: height)
        blurWideResult = makeTexture(pixelFormat: .rgba16Float, width: width, height: height)
        blurUltraResult = makeTexture(pixelFormat: .rgba16Float, width: width, height: height)
        blurAnamorphicResult = makeTexture(pixelFormat: .rgba16Float, width: width, height: height)
        compositeTexture = makeTexture(pixelFormat: .rgba16Float, width: width, height: height)
    }

    private func makeRenderPassDescriptor(target: MTLTexture, clearColor: MTLClearColor? = nil) -> MTLRenderPassDescriptor {
        let desc = MTLRenderPassDescriptor()
        desc.colorAttachments[0].texture = target
        if let clearColor = clearColor {
            desc.colorAttachments[0].clearColor = clearColor
            desc.colorAttachments[0].loadAction = .clear
        } else {
            desc.colorAttachments[0].loadAction = .dontCare
        }
        desc.colorAttachments[0].storeAction = .store
        return desc
    }

    private func fullscreenPass(commandBuffer: MTLCommandBuffer,
                                pipeline: MTLRenderPipelineState,
                                targetTexture: MTLTexture,
                                sourceTexture: MTLTexture,
                                fragmentBuffers: [(UnsafeRawPointer, Int, Int)],
                                additionalTextures: [(MTLTexture, Int)]) {
        let passDesc = makeRenderPassDescriptor(target: targetTexture)
        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDesc) else { return }
        encoder.setRenderPipelineState(pipeline)
        for (data, length, index) in fragmentBuffers {
            encoder.setFragmentBytes(data, length: length, index: index)
        }
        encoder.setFragmentTexture(sourceTexture, index: 0)
        for (texture, index) in additionalTextures {
            encoder.setFragmentTexture(texture, index: index)
        }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        encoder.endEncoding()
    }

    func renderBloom(commandBuffer: MTLCommandBuffer, sourceTexture: MTLTexture, uniforms: Uniforms) -> MTLTexture? {
        guard let brightnessTexture = brightnessTexture,
              let blurTempA = blurTempA,
              let blurTightResult = blurTightResult,
              let blurWideResult = blurWideResult,
              let blurUltraResult = blurUltraResult,
              let blurAnamorphicResult = blurAnamorphicResult,
              let compositeTexture = compositeTexture else { return nil }

        var uniformsData = uniforms

        // 1. Brightness extract
        guard let brightnessExtractPipeline = brightnessExtractPipeline,
              let gaussianBlurPipeline = gaussianBlurPipeline,
              let anamorphicBlurPipeline = anamorphicBlurPipeline,
              let bloomCompositePipeline = bloomCompositePipeline else { return nil }

        let brightPass = makeRenderPassDescriptor(target: brightnessTexture, clearColor: MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1))
        guard let brightEncoder = commandBuffer.makeRenderCommandEncoder(descriptor: brightPass) else { return nil }
        brightEncoder.setRenderPipelineState(brightnessExtractPipeline)
        brightEncoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 0)
        brightEncoder.setFragmentTexture(sourceTexture, index: 0)
        brightEncoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        brightEncoder.endEncoding()

        // Helper for separable gaussian blur
        func blurPass(input: MTLTexture, output: MTLTexture, direction: SIMD2<Float>, radius: Float) {
            var blurDir = direction
            var blurRadius = radius
            let passDesc = makeRenderPassDescriptor(target: output)
            guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDesc) else { return }
            encoder.setRenderPipelineState(gaussianBlurPipeline)
            encoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 0)
            encoder.setFragmentBytes(&blurRadius, length: MemoryLayout<Float>.stride, index: 1)
            encoder.setFragmentBytes(&blurDir, length: MemoryLayout<SIMD2<Float>>.size, index: 2)
            encoder.setFragmentTexture(input, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
            encoder.endEncoding()
        }

        // 2. Tight blur (radius 4px)
        blurPass(input: brightnessTexture, output: blurTempA, direction: SIMD2<Float>(1, 0), radius: 4.0)
        blurPass(input: blurTempA, output: blurTightResult, direction: SIMD2<Float>(0, 1), radius: 4.0)

        // 3. Wide blur (radius 16px)
        blurPass(input: brightnessTexture, output: blurTempA, direction: SIMD2<Float>(1, 0), radius: 16.0)
        blurPass(input: blurTempA, output: blurWideResult, direction: SIMD2<Float>(0, 1), radius: 16.0)

        // 4. Ultra-wide blur (radius 64px)
        blurPass(input: brightnessTexture, output: blurTempA, direction: SIMD2<Float>(1, 0), radius: 64.0)
        blurPass(input: blurTempA, output: blurUltraResult, direction: SIMD2<Float>(0, 1), radius: 64.0)

        // 5. Anamorphic streak (horizontal-only, 128px)
        let anamorphicPass = makeRenderPassDescriptor(target: blurAnamorphicResult)
        var anamorphicRadius: Float = 128.0
        guard let anamorphicEncoder = commandBuffer.makeRenderCommandEncoder(descriptor: anamorphicPass) else { return nil }
        anamorphicEncoder.setRenderPipelineState(anamorphicBlurPipeline)
        anamorphicEncoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 0)
        anamorphicEncoder.setFragmentBytes(&anamorphicRadius, length: MemoryLayout<Float>.stride, index: 1)
        anamorphicEncoder.setFragmentTexture(brightnessTexture, index: 0)
        anamorphicEncoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        anamorphicEncoder.endEncoding()

        // 6. Composite: source + all bloom layers
        let compositePassDesc = makeRenderPassDescriptor(target: compositeTexture)
        guard let compositeEncoder = commandBuffer.makeRenderCommandEncoder(descriptor: compositePassDesc) else { return nil }
        compositeEncoder.setRenderPipelineState(bloomCompositePipeline)
        compositeEncoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 0)
        compositeEncoder.setFragmentTexture(sourceTexture, index: 0)
        compositeEncoder.setFragmentTexture(blurTightResult, index: 1)
        compositeEncoder.setFragmentTexture(blurWideResult, index: 2)
        compositeEncoder.setFragmentTexture(blurUltraResult, index: 3)
        compositeEncoder.setFragmentTexture(blurAnamorphicResult, index: 4)
        compositeEncoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        compositeEncoder.endEncoding()

        return compositeTexture
    }

    func tonemap(commandBuffer: MTLCommandBuffer, sourceTexture: MTLTexture, drawableTexture: MTLTexture, uniforms: Uniforms) {
        let passDesc = MTLRenderPassDescriptor()
        passDesc.colorAttachments[0].texture = drawableTexture
        passDesc.colorAttachments[0].loadAction = .dontCare
        passDesc.colorAttachments[0].storeAction = .store

        guard let tonemapPipeline = tonemapPipeline,
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDesc) else { return }
        var uniformsData = uniforms
        encoder.setRenderPipelineState(tonemapPipeline)
        encoder.setFragmentBytes(&uniformsData, length: MemoryLayout<Uniforms>.stride, index: 0)
        encoder.setFragmentTexture(sourceTexture, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        encoder.endEncoding()
    }
}