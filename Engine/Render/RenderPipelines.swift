import Foundation
import Metal

/// Compiles the shaders and owns every pipeline and depth state, none of which ever change.
final class RenderPipelines {
    nonisolated static let colorFormat = MTLPixelFormat.rgba16Float, motionFormat = MTLPixelFormat.rg16Float, reactiveFormat = MTLPixelFormat.r8Unorm, shareFormat = MTLPixelFormat.rg8Unorm
    nonisolated static let linearDepthFormat = MTLPixelFormat.r16Float, depthFormat = MTLPixelFormat.depth32Float, shadowFormat = MTLPixelFormat.depth16Unorm

    let mesh, meshDithered, skinned, skinnedDithered, grass, sky, shadow, skinnedShadow: MTLRenderPipelineState
    let finish, water, particles, hazeOver: MTLRenderPipelineState                      // the see-through pass
    let occlusion, occlusionBlur, haze, fxaa, upscale, bloomStart, bloomDown, bloomUp, rays, composite, copy: MTLRenderPipelineState
    let lensPrepare, lensGather, motionSpread, motionBlur: MTLRenderPipelineState
    let meter, lightSolids, bakeVolume, farthestDepth: MTLComputePipelineState
    let depthWrite, depthRead, depthAlways, depthSky, shadowDepth: MTLDepthStencilState
    let materials: MaterialTextures, outputFormat: MTLPixelFormat

    init(device: MTLDevice, queue: MTLCommandQueue, source: String, outputFormat: MTLPixelFormat) throws {
        self.outputFormat = outputFormat
        let library: MTLLibrary
        do { library = try device.makeLibrary(source: source, options: nil) } catch { throw RendererError.shader(error.localizedDescription) }

        let srgbTarget = [MTLPixelFormat.bgra8Unorm_srgb, .rgba8Unorm_srgb, .bgr10_xr_srgb, .bgra10_xr_srgb].contains(outputFormat)
        func function(_ name: String, dithered: Bool = false) throws -> MTLFunction {
            let c = MTLFunctionConstantValues(); var d = dithered, e = !srgbTarget
            c.setConstantValue(&d, type: .bool, index: 0); c.setConstantValue(&e, type: .bool, index: 1)
            do { return try library.makeFunction(name: name, constantValues: c) } catch { throw RendererError.shader("\(name): \(error.localizedDescription)") }
        }
        func build(_ d: MTLRenderPipelineDescriptor) throws -> MTLRenderPipelineState {
            do { return try device.makeRenderPipelineState(descriptor: d) } catch { throw RendererError.shader("\(d.label ?? "pipeline"): \(error.localizedDescription)") }
        }
        func kernel(_ name: String) throws -> MTLComputePipelineState {
            do { return try device.makeComputePipelineState(function: function(name)) } catch let e as RendererError { throw e } catch { throw RendererError.shader("\(name): \(error.localizedDescription)") }
        }
        func solid(_ vertex: String, _ fragment: String, dithered: Bool = false) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor(); d.label = vertex
            d.vertexFunction = try function(vertex); d.fragmentFunction = try function(fragment, dithered: dithered); d.depthAttachmentPixelFormat = Self.depthFormat
            for (i, f) in [Self.colorFormat, Self.motionFormat, Self.shareFormat, Self.linearDepthFormat].enumerated() { d.colorAttachments[i].pixelFormat = f }
            return try build(d)
        }
        enum Blend { case replace, water, particles, add }
        func blended(_ vertex: String, _ fragment: String, _ blend: Blend) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor(); d.label = fragment
            d.vertexFunction = try function(vertex); d.fragmentFunction = try function(fragment); d.depthAttachmentPixelFormat = Self.depthFormat
            guard let c = d.colorAttachments[0], let m = d.colorAttachments[1], let r = d.colorAttachments[2] else { throw RendererError.resource("attachments") }
            c.pixelFormat = Self.colorFormat; m.pixelFormat = Self.motionFormat; r.pixelFormat = Self.reactiveFormat
            if blend == .replace || blend == .add { m.writeMask = []; r.writeMask = [] }
            if blend != .replace {
                c.isBlendingEnabled = true
                c.sourceRGBBlendFactor = blend == .water ? .sourceAlpha : .one; c.destinationRGBBlendFactor = blend == .add ? .one : .oneMinusSourceAlpha
                c.sourceAlphaBlendFactor = .zero; c.destinationAlphaBlendFactor = .one
            }
            if blend == .particles {
                m.isBlendingEnabled = true; m.sourceRGBBlendFactor = .sourceAlpha; m.destinationRGBBlendFactor = .oneMinusSourceAlpha
                r.isBlendingEnabled = true; r.rgbBlendOperation = .max; r.sourceRGBBlendFactor = .one; r.destinationRGBBlendFactor = .one
            }
            return try build(d)
        }
        func screen(_ fragment: String, _ format: MTLPixelFormat, additive: Bool = false) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor(); d.label = fragment
            d.vertexFunction = try function("screenVertex"); d.fragmentFunction = try function(fragment)
            d.colorAttachments[0].pixelFormat = format
            if additive { d.colorAttachments[0].isBlendingEnabled = true; d.colorAttachments[0].sourceRGBBlendFactor = .one; d.colorAttachments[0].destinationRGBBlendFactor = .one }
            return try build(d)
        }
        func shadowPipeline(_ vertex: String) throws -> MTLRenderPipelineState {
            let s = MTLRenderPipelineDescriptor(); s.label = vertex; s.vertexFunction = try function(vertex); s.depthAttachmentPixelFormat = Self.shadowFormat; return try build(s)
        }
        mesh = try solid("meshVertex", "meshFragment"); meshDithered = try solid("meshVertex", "meshFragment", dithered: true)
        skinned = try solid("skinnedVertex", "meshFragment"); skinnedDithered = try solid("skinnedVertex", "meshFragment", dithered: true)
        grass = try solid("grassVertex", "grassFragment"); sky = try solid("screenVertex", "skyFragment")
        shadow = try shadowPipeline("shadowVertex"); skinnedShadow = try shadowPipeline("skinnedShadowVertex")
        finish = try blended("screenVertex", "finishFragment", .replace); water = try blended("meshVertex", "waterFragment", .water)
        particles = try blended("particleVertex", "particleFragment", .particles); hazeOver = try blended("screenVertex", "hazeOver", .add)
        occlusion = try screen("occlusionFragment", .rgba16Float); occlusionBlur = try screen("occlusionBlur", .rgba16Float); haze = try screen("hazeFragment", .rg11b10Float)
        fxaa = try screen("fxaaFragment", Self.colorFormat); upscale = try screen("upscaleFragment", Self.colorFormat)
        bloomStart = try screen("bloomStart", .rg11b10Float); bloomDown = try screen("bloomDown", .rg11b10Float); bloomUp = try screen("bloomUp", .rg11b10Float, additive: true)
        rays = try screen("raysFragment", .r16Float); composite = try screen("compositeFragment", outputFormat); copy = try screen("copyFragment", outputFormat)
        lensPrepare = try screen("lensPrepare", .rgba16Float); lensGather = try screen("lensGather", .rgba16Float)
        motionSpread = try screen("motionSpread", .rg16Float); motionBlur = try screen("motionBlur", Self.colorFormat)
        meter = try kernel("meterExposure"); lightSolids = try kernel("lightSolids"); bakeVolume = try kernel("bakeVolume"); farthestDepth = try kernel("farthestDepth")

        func depth(_ compare: MTLCompareFunction, write: Bool) throws -> MTLDepthStencilState {
            let d = MTLDepthStencilDescriptor(); d.depthCompareFunction = compare; d.isDepthWriteEnabled = write
            guard let state = device.makeDepthStencilState(descriptor: d) else { throw RendererError.resource("depth state") }
            return state
        }
        depthWrite = try depth(.greater, write: true); depthRead = try depth(.greater, write: false); depthAlways = try depth(.always, write: false)
        depthSky = try depth(.greaterEqual, write: false); shadowDepth = try depth(.less, write: true)
        materials = try MaterialTextures(device: device, queue: queue, kernel: kernel)
    }
}
