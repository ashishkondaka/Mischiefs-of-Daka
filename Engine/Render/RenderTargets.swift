import Metal
import simd

/// Every texture that depends on the output size or render scale. Rebuilt as a whole when either changes.
final class RenderTargets {
    struct Key: Equatable { var output: SIMD2<Int>; var internalSize: SIMD2<Int>; var mode: UpscalerMode }
    let key: Key
    let upscaler: Upscaler?
    let solid, share, linearDepth: MTLTexture           // the solid picture, what lights it, and its distance in metres
    let color, motion, reactive, depth, rays: MTLTexture
    let occlusion: [MTLTexture]                         // half size: measured, then smoothed
    let haze: MTLTexture                                // quarter size
    let antialiased: MTLTexture?                        // fallback modes only
    let upscaled: MTLTexture                            // output resolution, HDR
    let bloom: [MTLTexture]                             // 1/4, 1/8 ... of the output
    var mode: UpscalerMode { upscaler?.mode ?? .off }

    /// Only cutscenes and slow motion need these, so they come and go.
    struct Lens { var prepared, gathered, spread, moved: MTLTexture }
    private(set) var lens: Lens?
    private var lensIdle = 0
    /// Finished pictures for frame interpolation, this frame and the last.
    private(set) var finished: [MTLTexture] = []
    private let device: MTLDevice

    init(device: MTLDevice, key: Key, shelf: UpscalerShelf) throws {
        self.device = device; self.key = key
        let up = Upscaler.make(key.mode, device: device, input: key.internalSize, output: key.output, shelf: shelf)
        upscaler = up
        func texture(_ label: String, _ f: MTLPixelFormat, _ size: SIMD2<Int>, _ usage: MTLTextureUsage = []) throws -> MTLTexture { try Self.texture(device, label, f, size, usage) }
        let size = key.internalSize, temporal = up?.mode == .metalFXTemporal
        solid = try texture("solid colour", RenderPipelines.colorFormat, size); share = try texture("light share", RenderPipelines.shareFormat, size)
        linearDepth = try texture("distance", RenderPipelines.linearDepthFormat, size)
        color = try texture("scene colour", RenderPipelines.colorFormat, size, up?.colorUsage ?? [])
        motion = try texture("motion", RenderPipelines.motionFormat, size, up?.motionUsage ?? [])
        reactive = try texture("reactive mask", RenderPipelines.reactiveFormat, size, up?.reactiveUsage ?? [])
        depth = try texture("depth", RenderPipelines.depthFormat, size, up?.depthUsage ?? [])
        occlusion = try (0..<2).map { try texture("occlusion \($0)", .rgba16Float, (size &+ 1) / 2) }
        haze = try texture("haze", .rg11b10Float, (size &+ 3) / 4)
        antialiased = temporal ? nil : try texture("anti-aliased", RenderPipelines.colorFormat, size, up?.colorUsage ?? [])
        upscaled = try texture("upscaled", RenderPipelines.colorFormat, key.output, up?.outputUsage ?? [])
        var chain: [MTLTexture] = [], s = (key.output &+ 3) / 4
        while chain.count < 6, chain.isEmpty || min(s.x, s.y) >= 4 { chain.append(try texture("bloom \(chain.count)", .rg11b10Float, s)); s = (s &+ 1) / 2 }
        bloom = chain
        rays = try texture("god rays", .r16Float, (key.output &+ 3) / 4)
    }
    static func texture(_ device: MTLDevice, _ label: String, _ f: MTLPixelFormat, _ size: SIMD2<Int>, _ usage: MTLTextureUsage = []) throws -> MTLTexture {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: max(size.x, 1), height: max(size.y, 1), mipmapped: false)
        d.usage = usage.union([.renderTarget, .shaderRead]); d.storageMode = .private
        guard let t = device.makeTexture(descriptor: d) else { throw RendererError.resource(label) }
        t.label = label; return t
    }

    /// Call every frame. The lens textures are freed two seconds after the last use.
    func prepareLens(wanted: Bool) -> Lens? {
        guard wanted else { lensIdle += 1; if lensIdle > 120 { lens = nil }; return nil }
        lensIdle = 0
        if lens == nil {
            let half = (key.output &+ 1) / 2
            guard let a = try? Self.texture(device, "lens prepared", .rgba16Float, half), let b = try? Self.texture(device, "lens gathered", .rgba16Float, half),
                  let c = try? Self.texture(device, "motion spread", .rg16Float, (key.internalSize &+ 15) / 16), let d = try? Self.texture(device, "motion blurred", RenderPipelines.colorFormat, key.output) else { return nil }
            lens = Lens(prepared: a, gathered: b, spread: c, moved: d)
        }
        return lens
    }
    /// Pictures for effects that come and go. Whoever wants one again gets a new one.
    func dropSpares() { lens = nil; finished = [] }
    /// Two pictures to interpolate between, or none.
    func prepareFinished(wanted: Bool, format: MTLPixelFormat, usage: MTLTextureUsage) {
        if !wanted { finished = [] } else if finished.isEmpty { finished = (0..<2).compactMap { try? Self.texture(device, "finished \($0)", format, key.output, usage) }; if finished.count < 2 { finished = [] } }
    }
}
