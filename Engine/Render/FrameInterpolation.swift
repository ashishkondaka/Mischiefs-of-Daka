import Metal
import simd
#if canImport(MetalFX)
import MetalFX
#endif

/// Extra frames between the drawn ones, made by MetalFX (iOS and macOS 26, and only on GPUs that support it). Off unless `RenderSettings.frameInterpolation` is on.
///
/// How the app uses it, once per drawn frame: call `encode(scene:to:commandBuffer:)` for the real picture and then `encodeBetween(to:commandBuffer:)` for a second drawable.
/// If that returns true, present the second drawable first and the real one half a frame later (`present(at:)` or `present(afterMinimumDuration:)`);
/// if it returns false, present the real one alone. Interface layers go on top of both; neither picture contains any. It adds about half a frame of delay.
/// The cost shows up as "Extra frame" in `RenderStats.passes`. Switch it off when that plus the rest does not fit the budget, or it makes the game slower, not smoother.
final class FrameInterpolation {
    struct Pair { var color, previous, depth, motion: MTLTexture; var content: SIMD2<Int>, jitter: Vec2, fovY, dt: Float, reset: Bool }
    private var pair: Pair?, made: AnyObject?, output: MTLTexture?, key: [Int] = [], failed = false, seen = 0

    static func isSupported(_ device: MTLDevice) -> Bool {
        #if canImport(MetalFX) && !targetEnvironment(simulator)
        if #available(iOS 26, macOS 26, *) { return MTLFXFrameInterpolatorDescriptor.supportsDevice(device) }
        #endif
        return false
    }
    func isWanted(_ s: RenderSettings) -> Bool {
        if !s.frameInterpolation { pair = nil; made = nil; output = nil; key = []; failed = false }
        return s.frameInterpolation && !failed
    }
    var colorUsage: MTLTextureUsage { [.shaderRead, .renderTarget, .shaderWrite] }
    func remember(_ p: Pair?) { pair = p; if p == nil || p?.reset == true { seen = 0 }; if p != nil { seen += 1 } }

    /// The interpolated picture, or nil when there is nothing to interpolate (first frame, just after a cut, no support).
    fileprivate func encode(_ device: MTLDevice, _ cb: MTLCommandBuffer) -> MTLTexture? {
        guard let p = pair, seen > 1 else { return nil }
        #if canImport(MetalFX) && !targetEnvironment(simulator)
        guard #available(iOS 26, macOS 26, *) else { return nil }
        let now = [p.color.width, p.color.height, p.depth.width, p.depth.height, Int(p.color.pixelFormat.rawValue)], fresh = now != key
        if fresh {
            key = now; made = nil; output = nil
            let d = MTLFXFrameInterpolatorDescriptor()
            d.colorTextureFormat = p.color.pixelFormat; d.outputTextureFormat = p.color.pixelFormat; d.depthTextureFormat = p.depth.pixelFormat; d.motionTextureFormat = p.motion.pixelFormat
            d.inputWidth = p.depth.width; d.inputHeight = p.depth.height; d.outputWidth = p.color.width; d.outputHeight = p.color.height
            guard Self.isSupported(device), let i = d.makeFrameInterpolator(device: device) else { failed = true; return nil }
            i.motionVectorScaleX = Float(p.depth.width); i.motionVectorScaleY = Float(p.depth.height); i.isDepthReversed = true; i.nearPlane = 0.1; i.farPlane = 1500
            made = i; output = try? RenderTargets.texture(device, "between", p.color.pixelFormat, SIMD2(p.color.width, p.color.height), i.outputTextureUsage)
        }
        guard let i = made as? any MTLFXFrameInterpolator, let output else { return nil }
        i.colorTexture = p.color; i.prevColorTexture = p.previous; i.depthTexture = p.depth; i.motionTexture = p.motion; i.outputTexture = output
        i.deltaTime = p.dt; i.fieldOfView = p.fovY * 180 / .pi; i.aspectRatio = Float(p.color.width) / Float(p.color.height)
        i.jitterOffsetX = p.jitter.x; i.jitterOffsetY = p.jitter.y; i.shouldResetHistory = fresh || seen == 2
        i.encode(commandBuffer: cb); return output
        #else
        return nil
        #endif
    }
}

extension Renderer {
    /// Draws the picture halfway between the last two frames into `target`. Call right after `encode`, into the same command buffer. False = nothing was drawn.
    func encodeBetween(to target: MTLTexture, commandBuffer cb: MTLCommandBuffer) -> Bool {
        guard settings.frameInterpolation, let picture = between.encode(device, cb) else { return false }
        let d = MTLRenderPassDescriptor(); d.colorAttachments[0].texture = target; d.colorAttachments[0].loadAction = .dontCare; d.colorAttachments[0].storeAction = .store
        timer.measure(d, .interpolation, screen: true)
        guard let e = cb.makeRenderCommandEncoder(descriptor: d) else { return false }
        e.label = "extra frame"; e.setRenderPipelineState(pipelines.copy); e.setFragmentTexture(picture, index: 0); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); e.endEncoding()
        return true
    }
}
