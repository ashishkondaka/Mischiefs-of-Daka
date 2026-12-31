import Foundation
import Metal
import simd

/// The shader files, joined into one program and compiled on the device at launch.
nonisolated enum ShaderSource {
    /// In this order: later files use what earlier ones define.
    static let files = ["Materials", "Shaders", "Screen", "Rays"]          // the last counts only in the library for ray tracing
    static func load(from folder: URL) throws -> String {
        try files.map { name in
            do { return try String(contentsOf: folder.appending(path: name + ".msl"), encoding: .utf8) } catch { throw RendererError.resource(name + ".msl") }
        }.joined(separator: "\n")
    }
    /// The copies inside the app.
    static func load(from bundle: Bundle) throws -> String {
        guard let folder = bundle.resourceURL else { throw RendererError.resource("shaders") }
        return try load(from: folder)
    }
}

/// The pictures painted by Materials.msl, in the order of its `paintMaterial` switch.
enum MaterialLayer: Int, CaseIterable {
    case turf, soil, rock, bark, planks, weave, leather, brass, mushroomSkin, leaf, plaster, hair
    case cobble                            // last, because it is only painted when its photograph is missing (see PhotoTextures)
    /// Height of the bumps as a share of the tile size, and how dark the crevices get.
    var relief: (height: Float, crevice: Float) {
        switch self {
        case .turf: (0.030, 1.5); case .soil: (0.034, 1.3); case .rock: (0.095, 1.2); case .bark: (0.060, 1.5); case .planks: (0.014, 1.0); case .weave: (0.022, 1.2)
        case .leather: (0.012, 1.1); case .brass: (0.012, 0.6); case .mushroomSkin: (0.022, 0.8); case .leaf: (0.055, 1.5); case .plaster: (0.016, 0.9); case .hair: (0.030, 1.2); case .cobble: (0.020, 1.2)
        }
    }
}

/// How a `Surface` is lit and which picture it wears. These numbers are the artist's knobs; the shader reads them every frame.
struct SurfaceStyle {
    var layer = MaterialLayer.plaster
    var tile: Float = 1                    // metres covered by one picture
    var roughness: Float = 0.8, metalness: Float = 0
    var bump: Float = 1                    // strength of the bumps
    var tint: Float = 1                    // how much the picture colours the paint, 0...1
    var wrap: Float = 0.3                  // light creeping round the edge into the shade, 0...1
    var rim: Float = 0.3                   // storybook edge light
    var scatter = Vec3.zero                // colour that light picks up inside: skin, leaves, mushrooms
    var translucency: Float = 0            // light shining through from behind
    var sheen: Float = 0                   // soft fuzz seen at grazing angles
    var coat: Float = 0                    // thin clear gloss on top: eyes, dew, glaze
    var crevice: Float = 1                 // strength of the crevice shading

    static func of(_ s: Surface) -> SurfaceStyle {
        switch s {
        case .matte: SurfaceStyle(layer: .plaster, tile: 0.9, roughness: 0.74, wrap: 0.30, rim: 0.30)
        case .grass: SurfaceStyle(layer: .turf, tile: 1.35, roughness: 0.70, bump: 0.9, wrap: 0.38, rim: 0.22, scatter: Vec3(0.24, 0.34, 0.03), translucency: 0.10, sheen: 0.25)
        case .foliage: SurfaceStyle(layer: .leaf, tile: 1.15, roughness: 0.52, bump: 0.95, wrap: 0.50, rim: 0.30, scatter: Vec3(0.34, 0.42, 0.04), translucency: 0.55)
        case .stone: SurfaceStyle(layer: .rock, tile: 2.6, roughness: 0.70, wrap: 0.20, rim: 0.22)
        case .wood: SurfaceStyle(layer: .planks, tile: 0.85, roughness: 0.58, wrap: 0.26, rim: 0.25)
        case .water: SurfaceStyle(layer: .plaster, roughness: 0.08)
        case .glow: SurfaceStyle(layer: .plaster, tile: 0.8, roughness: 0.5, bump: 0.2, tint: 0.2, wrap: 1, rim: 0.2, crevice: 0.2)
        case .crystal: SurfaceStyle(layer: .rock, tile: 1.4, roughness: 0.12, bump: 0.35, tint: 0.3, wrap: 0.55, rim: 0.5, scatter: Vec3(0.3, 0.3, 0.3), translucency: 0.8, coat: 0.6, crevice: 0.3)
        case .metal: SurfaceStyle(layer: .brass, tile: 0.55, roughness: 0.34, metalness: 1, bump: 0.8, wrap: 0.10, rim: 0.30)
        case .fabric: SurfaceStyle(layer: .weave, tile: 0.20, roughness: 0.86, bump: 0.8, wrap: 0.42, rim: 0.30, scatter: Vec3(0.05, 0.03, 0.02), translucency: 0.08, sheen: 0.55)
        case .mushroom: SurfaceStyle(layer: .mushroomSkin, tile: 1.3, roughness: 0.42, wrap: 0.55, rim: 0.40, scatter: Vec3(0.40, 0.22, 0.30), translucency: 0.55, coat: 0.25)
        case .cloud: SurfaceStyle(layer: .plaster, tile: 9, roughness: 1, bump: 0.3, tint: 0.1, wrap: 0.85, rim: 0.40, scatter: Vec3(0.2, 0.2, 0.2), translucency: 0.5, crevice: 0.1)
        case .skin: SurfaceStyle(layer: .plaster, tile: 0.22, roughness: 0.50, bump: 0.12, tint: 0.12, wrap: 0.42, rim: 0.35, scatter: Vec3(0.55, 0.16, 0.08), translucency: 0.16, sheen: 0.18, crevice: 0.2)
        case .hair: SurfaceStyle(layer: .hair, tile: 0.30, roughness: 0.66, bump: 0.30, wrap: 0.40, rim: 0.26, scatter: Vec3(0.12, 0.05, 0.02), translucency: 0.20)
        case .leather: SurfaceStyle(layer: .leather, tile: 0.30, roughness: 0.52, wrap: 0.22, rim: 0.28)
        case .bark: SurfaceStyle(layer: .bark, tile: 2.5, roughness: 0.84, wrap: 0.22, rim: 0.22)
        case .eye: SurfaceStyle(layer: .plaster, roughness: 0.30, bump: 0, tint: 0, wrap: 0.30, rim: 0.05, coat: 1, crevice: 0)
        case .snow: SurfaceStyle(layer: .plaster, tile: 2.4, roughness: 0.82, bump: 0.75, tint: 0.35, wrap: 0.48, rim: 0.34, scatter: Vec3(0.10, 0.17, 0.24), translucency: 0.10, sheen: 0.20, crevice: 0.6)
        case .ice: SurfaceStyle(layer: .plaster, tile: 3, roughness: 0.16, bump: 0.10, tint: 0.1, wrap: 0.45, rim: 0.5, scatter: Vec3(0.10, 0.22, 0.28), translucency: 0.35, coat: 0.5, crevice: 0.2)
        case .paving: SurfaceStyle(layer: .plaster, tile: 1.7, roughness: 0.62, bump: 0.28, tint: 0.7, wrap: 0.20, rim: 0.15)
        case .wet: SurfaceStyle(layer: .plaster, roughness: 0.05)
        case .neon: SurfaceStyle(layer: .plaster, roughness: 0.30, bump: 0, tint: 0, wrap: 1, rim: 0.1, crevice: 0)
        case .pane: SurfaceStyle(layer: .plaster, tile: 1.4, roughness: 0.40, bump: 0.15, tint: 0.2, wrap: 0.20, rim: 0.10, crevice: 0)
        case .holo: SurfaceStyle(layer: .plaster, roughness: 1, bump: 0, tint: 0, crevice: 0)
        case .cobble: SurfaceStyle(layer: .cobble, tile: 2.40625, roughness: 0.74, wrap: 0.20, rim: 0.15)      // seven rows of `TerrainKit.lane` make one picture
        }
    }
}

struct GPUSurface {
    var a, b, c, d: Vec4                   // layer, 1 / tile, roughness, metalness; bump, tint, wrap, rim; scatter, translucency; sheen, coat, crevice, -
    init(_ s: SurfaceStyle) {
        a = Vec4(Float(s.layer.rawValue), 1 / max(s.tile, 0.01), s.roughness, s.metalness); b = Vec4(s.bump, s.tint, s.wrap, s.rim)
        c = Vec4(s.scatter, s.translucency); d = Vec4(s.sheen, s.coat, s.crevice, 0)
    }
}

/// Paints every material once, with mip levels, so nothing shimmers in the distance.
struct MaterialTextures {
    let tint, detail: MTLTexture           // arrays, one slice per layer: colour factor + height; slope, roughness, openness
    let softNoise, cellNoise: MTLTexture
    let photos: PhotoTextures
    let surfaces: MTLBuffer
    static let size = 512

    init(device: MTLDevice, queue: MTLCommandQueue, photographs: PhotoFile? = .shipped, kernel: (String) throws -> MTLComputePipelineState) throws {
        func texture(_ label: String, _ format: MTLPixelFormat = .rgba8Unorm, layers: Int = 0, mips: Bool = true) throws -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: Self.size, height: Self.size, mipmapped: mips)
            if layers > 0 { d.textureType = .type2DArray; d.arrayLength = layers }
            d.usage = [.shaderRead, .shaderWrite]; d.storageMode = .private
            guard let t = device.makeTexture(descriptor: d) else { throw RendererError.resource(label) }
            t.label = label; return t
        }
        let layers = MaterialLayer.allCases.dropLast(), styles = Surface.allCases.map { GPUSurface(.of($0)) }
        tint = try texture("material tint", layers: layers.count); detail = try texture("material detail", layers: layers.count)
        softNoise = try texture("soft noise"); cellNoise = try texture("cell noise")
        let height = try texture("material height", .rg32Float, mips: false)
        let paint = try kernel("paintMaterial"), finish = try kernel("finishMaterial"), noise = try kernel("buildNoise")
        guard let table = device.makeBuffer(bytes: styles, length: styles.count * MemoryLayout<GPUSurface>.stride, options: .storageModeShared),
              let cb = queue.makeCommandBuffer(), let e = cb.makeComputeCommandEncoder() else { throw RendererError.resource("materials") }
        surfaces = table
        guard let first = queue.makeCommandBuffer(), let copy = first.makeBlitCommandEncoder() else { throw RendererError.resource("photographs") }
        photos = try PhotoTextures(device: device, file: photographs, blit: copy); copy.endEncoding(); first.commit()
        func run(_ k: MTLComputePipelineState, _ textures: [MTLTexture], _ u: Vec4? = nil) {
            e.setComputePipelineState(k)
            for (i, t) in textures.enumerated() { e.setTexture(t, index: i) }
            if let u { var p = (UInt32(u.x), u.y, u.z, UInt32(u.w)); e.setBytes(&p, length: 16, index: 0) }
            let w = k.threadExecutionWidth
            e.dispatchThreadgroups(MTLSize(width: (Self.size + w - 1) / w, height: Self.size / 8, depth: 1), threadsPerThreadgroup: MTLSize(width: w, height: 8, depth: 1))
        }
        run(noise, [softNoise, cellNoise])
        for l in layers {
            let u = Vec4(Float(l.rawValue), l.relief.height, l.relief.crevice, Float(l.rawValue))
            run(paint, [tint, height], u); run(finish, [height, detail], u)
        }
        if !photos.isPhotographed { for l in PhotoTextures.Layer.allCases {
            let m = l.painted, u = Vec4(Float(m.rawValue), m.relief.height, m.relief.crevice, Float(l.rawValue)); run(paint, [photos.tint, height], u); run(finish, [height, photos.detail], u)
        } }
        e.endEncoding()
        guard let b = cb.makeBlitCommandEncoder() else { throw RendererError.resource("material mips") }
        for t in [tint, detail, softNoise, cellNoise] + (photos.isPhotographed ? [] : [photos.tint, photos.detail]) { b.generateMipmaps(for: t) }
        b.endEncoding(); cb.commit()
    }
}
