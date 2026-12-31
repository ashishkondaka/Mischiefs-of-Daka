import Metal
import os
import simd
#if canImport(MetalFX)
import MetalFX
#endif

/// What one upscale needs, whatever the technique.
struct UpscaleInputs {
    var color, depth, motion, reactive, output: MTLTexture
    var content: SIMD2<Int>             // rendered part of the input textures
    var jitter: Vec2                    // subpixel sample position in input pixels, +y down
    var reset: Bool
}

/// Wraps the MetalFX scalers. `make` returns nil when neither can run, and the renderer then uses its own Catmull-Rom pass.
final class Upscaler {
    let mode: UpscalerMode
    let colorUsage, depthUsage, motionUsage, reactiveUsage, outputUsage: MTLTextureUsage
    let minimumContentScale: Float      // smallest fraction of the input size the scaler accepts, per axis
    private let run: (UpscaleInputs, MTLCommandBuffer) -> Void

    private init(mode: UpscalerMode, usages: [MTLTextureUsage], minimumContentScale: Float, run: @escaping (UpscaleInputs, MTLCommandBuffer) -> Void) {
        self.mode = mode; colorUsage = usages[0]; depthUsage = usages[1]; motionUsage = usages[2]; reactiveUsage = usages[3]; outputUsage = usages[4]
        self.minimumContentScale = minimumContentScale; self.run = run
    }
    func encode(_ i: UpscaleInputs, _ cb: MTLCommandBuffer) { run(i, cb) }

    static func make(_ requested: UpscalerMode, device: MTLDevice, input: SIMD2<Int>, output: SIMD2<Int>, shelf: UpscalerShelf) -> Upscaler? {
        #if canImport(MetalFX)
        guard min(input.x, input.y) >= 64 else { return nil }       // MetalFX rejects thumbnail sizes
        switch requested {
        case .metalFXTemporal: return shelf.ready(input, output) ?? spatial(device, input, output)
        case .metalFXSpatial: return spatial(device, input, output)
        case .off: return nil
        }
        #else
        return nil
        #endif
    }

    #if canImport(MetalFX)
    fileprivate static func order(_ device: MTLDevice, _ input: SIMD2<Int>, _ output: SIMD2<Int>) -> (Parcel<MTLFXTemporalScalerDescriptor>, Float)? {
        guard MTLFXTemporalScalerDescriptor.supportsDevice(device) else { return nil }
        let d = MTLFXTemporalScalerDescriptor()
        d.colorTextureFormat = RenderPipelines.colorFormat; d.depthTextureFormat = RenderPipelines.depthFormat
        d.motionTextureFormat = RenderPipelines.motionFormat; d.outputTextureFormat = RenderPipelines.colorFormat
        d.inputWidth = input.x; d.inputHeight = input.y; d.outputWidth = output.x; d.outputHeight = output.y
        d.isAutoExposureEnabled = false
        // The content scale is output over input: 1 = native, larger = more upscaling.
        let allocated = Float(output.x) / Float(input.x), least = MTLFXTemporalScalerDescriptor.supportedInputContentMinScale(device: device)
        let most = MTLFXTemporalScalerDescriptor.supportedInputContentMaxScale(device: device)
        guard allocated >= least - 0.01, allocated <= most else { return nil }
        d.isInputContentPropertiesEnabled = true; d.inputContentMinScale = max(min(allocated, Float(output.y) / Float(input.y)), least); d.inputContentMaxScale = most
        if #available(iOS 17.4, macOS 14.4, *) { d.isReactiveMaskTextureEnabled = true; d.reactiveMaskTextureFormat = RenderPipelines.reactiveFormat }
        return (Parcel(d), allocated / most)
    }
    /// Metal's objects may cross threads as long as one thread uses them at a time.
    nonisolated fileprivate struct Parcel<T>: @unchecked Sendable { let item: T; init(_ item: T) { self.item = item } }
    @concurrent nonisolated fileprivate static func make(_ order: Parcel<MTLFXTemporalScalerDescriptor>, _ device: MTLDevice) async -> Parcel<any MTLFXTemporalScaler>? {
        order.item.makeTemporalScaler(device: device).map { Parcel($0) }
    }
    fileprivate static func temporal(_ s: any MTLFXTemporalScaler, least: Float) -> Upscaler {
        s.isDepthReversed = true; s.preExposure = 1       // colour is scene-linear; exposure is applied when compositing
        var reactive: MTLTextureUsage = .shaderRead
        if #available(iOS 17.4, macOS 14.4, *) { reactive = s.reactiveTextureUsage }
        return Upscaler(mode: .metalFXTemporal, usages: [s.colorTextureUsage, s.depthTextureUsage, s.motionTextureUsage, reactive, s.outputTextureUsage],
                        minimumContentScale: least) { i, cb in
            s.colorTexture = i.color; s.depthTexture = i.depth; s.motionTexture = i.motion; s.outputTexture = i.output
            if #available(iOS 17.4, macOS 14.4, *) { s.reactiveMaskTexture = i.reactive }
            s.inputContentWidth = i.content.x; s.inputContentHeight = i.content.y
            s.motionVectorScaleX = Float(i.content.x); s.motionVectorScaleY = Float(i.content.y)       // our vectors are in UV units
            s.jitterOffsetX = i.jitter.x; s.jitterOffsetY = i.jitter.y; s.reset = i.reset
            s.encode(commandBuffer: cb)
            s.colorTexture = nil; s.depthTexture = nil; s.motionTexture = nil; s.outputTexture = nil     // the scaler outlives them
            if #available(iOS 17.4, macOS 14.4, *) { s.reactiveMaskTexture = nil }
        }
    }
    private static func spatial(_ device: MTLDevice, _ input: SIMD2<Int>, _ output: SIMD2<Int>) -> Upscaler? {
        guard MTLFXSpatialScalerDescriptor.supportsDevice(device), input.x <= output.x, input.y <= output.y else { return nil }
        let d = MTLFXSpatialScalerDescriptor()
        d.colorTextureFormat = RenderPipelines.colorFormat; d.outputTextureFormat = RenderPipelines.colorFormat; d.colorProcessingMode = .hdr
        d.inputWidth = input.x; d.inputHeight = input.y; d.outputWidth = output.x; d.outputHeight = output.y
        guard let s = d.makeSpatialScaler(device: device) else { return nil }
        return Upscaler(mode: .metalFXSpatial, usages: [s.colorTextureUsage, .shaderRead, .shaderRead, .shaderRead, s.outputTextureUsage], minimumContentScale: 0.5) { i, cb in
            s.colorTexture = i.color; s.outputTexture = i.output; s.inputContentWidth = i.content.x; s.inputContentHeight = i.content.y
            s.encode(commandBuffer: cb)
        }
    }
    #endif
}

/// Making a temporal scaler takes MetalFX up to a second, and its memory never comes back. So each is made once, on another thread once a size has settled, and kept.
/// Until it is there, and for sizes beyond the shelf's room, the spatial scaler does the work: a phone that folds or a window that is dragged never waits.
final class UpscalerShelf {
    var blocks = true                                       // wait for the scaler: right for single pictures and loading, wrong while somebody plays
    private struct Size: Hashable { var input, output: SIMD2<Int> }
    private static let room = 17_500_000, calm = 20         // pixels of output on the shelf (a folding phone has two screens both ways up, 17.1 million in all); frames before a new size counts
    private var made: [Size: Upscaler] = [:], refused: Set<Size> = [], wanted: Size?, seen = 0, busy = false

    fileprivate func ready(_ input: SIMD2<Int>, _ output: SIMD2<Int>) -> Upscaler? { made[Size(input: input, output: output)] }

    /// Call every frame with the size in use. True when its temporal scaler is ready.
    func prepare(_ device: MTLDevice, input: SIMD2<Int>, output: SIMD2<Int>) -> Bool {
        let size = Size(input: input, output: output)
        if made[size] != nil { return true }
        seen = wanted == size ? seen + 1 : 0; wanted = size
        #if canImport(MetalFX)
        guard !refused.contains(size), min(input.x, input.y) >= 64 else { return false }
        guard blocks || made.keys.reduce(output.x * output.y, { $0 + $1.output.x * $1.output.y }) <= Self.room else { return false }
        guard let (order, least) = Upscaler.order(device, input, output) else { refused.insert(size); return false }
        if blocks {
            guard let s = order.item.makeTemporalScaler(device: device) else { refused.insert(size); return false }
            made[size] = Upscaler.temporal(s, least: least); return true
        }
        guard !busy, made.isEmpty || seen >= Self.calm else { return false }
        #if os(iOS)
        guard made.isEmpty || os_proc_available_memory() > 900 << 20 else { return false }      // a second one must never cost the app its life
        #endif
        busy = true
        Task {
            if let s = await Upscaler.make(order, device) { made[size] = Upscaler.temporal(s.item, least: least) } else { refused.insert(size) }
            busy = false
        }
        #endif
        return false
    }
}
