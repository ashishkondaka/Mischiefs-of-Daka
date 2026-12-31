import Foundation
import Metal

/// The shaders once more with ray tracing in them. A library of its own, so devices without it never see it and everybody else compiles it after the game is up.
nonisolated final class RayPipelines: @unchecked Sendable {            // immutable, and Metal's pipeline objects may be used from any thread
    let solids: SolidPipelines, finish, water: MTLRenderPipelineState
    let shadows, shadowsJoin, shadowsSmooth, ambient, ambientJoin, ambientSmooth, skin: MTLComputePipelineState
    static let lightFormat = MTLPixelFormat.rg11b10Float

    init(device: MTLDevice, source: String) throws {
        let o = MTLCompileOptions(); o.preprocessorMacros = ["RAYS": NSNumber(value: 1)]; o.languageVersion = .version3_1
        let library: MTLLibrary; do { library = try device.makeLibrary(source: source, options: o) } catch { throw RendererError.shader("rays: \(error.localizedDescription)") }
        func function(_ name: String, dithered: Bool = false) throws -> MTLFunction {
            let c = MTLFunctionConstantValues(); var d = dithered, e = false; c.setConstantValue(&d, type: .bool, index: 0); c.setConstantValue(&e, type: .bool, index: 1)
            return try library.makeFunction(name: name, constantValues: c)
        }
        func solid(_ vertex: String, _ fragment: String, dithered: Bool = false) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor(); d.label = "\(vertex), rays"; d.vertexFunction = try function(vertex); d.fragmentFunction = try function(fragment, dithered: dithered); d.depthAttachmentPixelFormat = RenderPipelines.depthFormat
            for (i, f) in ([RenderPipelines.colorFormat, RenderPipelines.motionFormat, RenderPipelines.shareFormat, RenderPipelines.linearDepthFormat, Self.lightFormat, Self.lightFormat]).enumerated() { d.colorAttachments[i].pixelFormat = f }
            return try device.makeRenderPipelineState(descriptor: d)
        }
        func blended(_ vertex: String, _ fragment: String, water: Bool) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor(); d.label = "\(fragment), rays"; d.vertexFunction = try function(vertex); d.fragmentFunction = try function(fragment); d.depthAttachmentPixelFormat = RenderPipelines.depthFormat
            for (i, f) in [RenderPipelines.colorFormat, RenderPipelines.motionFormat, RenderPipelines.reactiveFormat].enumerated() { d.colorAttachments[i].pixelFormat = f; if !water, i > 0 { d.colorAttachments[i].writeMask = [] } }
            if water, let c = d.colorAttachments[0] { c.isBlendingEnabled = true; c.sourceRGBBlendFactor = .sourceAlpha; c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.sourceAlphaBlendFactor = .zero; c.destinationAlphaBlendFactor = .one }
            return try device.makeRenderPipelineState(descriptor: d)
        }
        func kernel(_ name: String) throws -> MTLComputePipelineState { try device.makeComputePipelineState(function: function(name)) }
        solids = SolidPipelines(mesh: try solid("meshVertex", "meshFragment"), meshDithered: try solid("meshVertex", "meshFragment", dithered: true), skinned: try solid("skinnedVertex", "meshFragment"),
                                skinnedDithered: try solid("skinnedVertex", "meshFragment", dithered: true), grass: try solid("grassVertex", "grassFragment"), sky: try solid("screenVertex", "skyFragment"))
        finish = try blended("screenVertex", "finishFragment", water: false); water = try blended("meshVertex", "waterFragment", water: true)
        shadows = try kernel("rayShadows"); shadowsJoin = try kernel("rayShadowsJoin"); shadowsSmooth = try kernel("rayShadowsSmooth")
        ambient = try kernel("rayAmbient"); ambientJoin = try kernel("rayAmbientJoin"); ambientSmooth = try kernel("rayAmbientSmooth"); skin = try kernel("raySkin")
    }
}

/// What the pass that draws the solid world switches between.
nonisolated struct SolidPipelines { let mesh, meshDithered, skinned, skinnedDithered, grass, sky: MTLRenderPipelineState }
extension RenderPipelines {
    var solids: SolidPipelines { SolidPipelines(mesh: mesh, meshDithered: meshDithered, skinned: skinned, skinnedDithered: skinnedDithered, grass: grass, sky: sky) }
}
