import Metal
import simd

/// Everything the passes of one frame share.
struct FrameJob {
    let cb: MTLCommandBuffer, world: StaticScene, targets: RenderTargets, target: MTLTexture
    let scene: FrameScene, view: Renderer.ViewSetup, plan: EffectPlan, content: SIMD2<Int>, sun: Vec3, temporal, reset: Bool
    let buffer: MTLBuffer, frame, lights, particles: Int, volume: [MTLTexture], rays: RayTracer.Frame?
}

extension Renderer {
    private func count(_ triangles: Int) { stats.drawCalls += 1; stats.triangles += triangles }

    // MARK: Geometry

    private func draw(_ e: MTLRenderCommandEncoder, _ g: GeometryStore, _ range: Range<Int>, baseVertex: Int = 0, instances: Int = 1, firstID: Int = 0) {
        guard !range.isEmpty, instances > 0 else { return }
        e.drawIndexedPrimitives(type: .triangle, indexCount: range.count, indexType: g.indexType, indexBuffer: g.buffer, indexBufferOffset: g.offset(range.lowerBound), instanceCount: instances, baseVertex: baseVertex, baseInstance: firstID)
        count(range.count / 3 * instances)
    }
    private func draw(_ e: MTLRenderCommandEncoder, _ world: StaticScene, runs: [DrawRun], culls: Bool, where wanted: (DrawRun) -> Bool = { _ in true }) {
        var bound = -1
        for r in runs where wanted(r) {
            let s = world.slices[r.slice]; guard s.store >= 0, let g = world.stores[s.store] else { continue }
            if s.store != bound { bound = s.store; e.setVertexBuffer(g.buffer, offset: 0, index: 0) }
            if culls { e.setCullMode(s.twoSided ? .none : .back); e.setFrontFacing(r.mirrored ? .clockwise : .counterClockwise) }
            draw(e, g, s.solid, baseVertex: s.baseVertex, instances: r.count, firstID: r.firstID); draw(e, g, s.water, baseVertex: s.baseVertex, instances: r.count, firstID: r.firstID)
        }
    }
    private func draw(_ e: MTLRenderCommandEncoder, _ world: StaticScene, ground: [GroundRun], where wanted: (GroundRun) -> Bool = { _ in true }) {
        var bound = -1
        for r in ground where wanted(r) {
            guard let g = world.stores[r.store] else { continue }
            if r.store != bound { bound = r.store; e.setVertexBuffer(g.buffer, offset: 0, index: 0) }
            draw(e, g, r.indices, firstID: r.firstID)
        }
    }
    private func draw(_ e: MTLRenderCommandEncoder, _ j: FrameJob, bodies: [SkinnedScene.Run]) {
        guard !bodies.isEmpty else { return }
        e.setVertexBuffer(j.buffer, offset: characters.characterOffset, index: 2); e.setVertexBuffer(j.buffer, offset: characters.boneOffset, index: 7)
        for r in bodies {
            guard let m = characters.models[r.mesh] else { continue }
            e.setVertexBuffer(m.vertices, offset: 0, index: 0); e.setVertexBuffer(m.skin, offset: 0, index: 6); e.setVertexBuffer(m.morphs ?? m.skin, offset: 0, index: 8)
            e.setCullMode(m.twoSided ? .none : .back)
            draw(e, GeometryStore(buffer: m.indices, indexStart: 0, wide: true), 0..<m.indexCount, instances: r.count, firstID: r.first)
        }
    }

    func encodeShadow(_ j: FrameJob, slice: Int, runs: DrawListBuilder.View, bodies: [SkinnedScene.Run], light: simd_float4x4, continues: Bool = false) {
        let d = MTLRenderPassDescriptor()
        d.depthAttachment.texture = shadowMap; d.depthAttachment.slice = slice; d.depthAttachment.loadAction = continues ? .load : .clear; d.depthAttachment.clearDepth = 1; d.depthAttachment.storeAction = .store
        timer.measure(d, .shadows, screen: false)
        guard let e = j.cb.makeRenderCommandEncoder(descriptor: d) else { return }
        e.label = "shadow cascade \(slice)"
        e.setRenderPipelineState(pipelines.shadow); e.setDepthStencilState(pipelines.shadowDepth); e.setDepthClipMode(.clamp); e.setDepthBias(1.5, slopeScale: 1.8, clamp: 0.004)
        var m = light
        e.setVertexBuffer(j.buffer, offset: j.frame, index: 1); e.setVertexBuffer(j.buffer, offset: draws.idOffset, index: 3)
        e.setVertexBytes(&m, length: MemoryLayout<simd_float4x4>.stride, index: 4); e.setCullMode(.none)
        e.setVertexBuffer(j.world.props, offset: 0, index: 2)
        draw(e, j.world, ground: runs.ground)
        draw(e, j.world, runs: runs.props, culls: false); draw(e, j.world, ground: runs.scenery)
        if !runs.dynamics.isEmpty { e.setVertexBuffer(j.buffer, offset: draws.instanceOffset, index: 2); draw(e, j.world, runs: runs.dynamics, culls: false) }
        if !bodies.isEmpty { e.setRenderPipelineState(pipelines.skinnedShadow); draw(e, j, bodies: bodies) }
        e.endEncoding()
    }

    private func view(_ e: MTLRenderCommandEncoder, _ size: SIMD2<Int>) {
        e.setViewport(MTLViewport(originX: 0, originY: 0, width: Double(size.x), height: Double(size.y), znear: 0, zfar: 1)); e.setScissorRect(MTLScissorRect(x: 0, y: 0, width: size.x, height: size.y))
    }
    private func bindScene(_ e: MTLRenderCommandEncoder, _ j: FrameJob) {
        e.setVertexBuffer(j.buffer, offset: j.frame, index: 1); e.setFragmentBuffer(j.buffer, offset: j.frame, index: 1); e.setVertexBuffer(j.buffer, offset: j.lights, index: 5); e.setFragmentBuffer(j.buffer, offset: j.lights, index: 5)
        let m = pipelines.materials
        for (i, t) in ([m.softNoise, m.cellNoise, shadowMap, m.tint, m.detail] + j.volume).enumerated() { e.setFragmentTexture(t, index: i); if i != 3 && i != 4 { e.setVertexTexture(t, index: i) } }
        e.setFragmentTexture(m.photos.tint, index: 10); e.setFragmentTexture(m.photos.detail, index: 11)
        e.setFragmentBuffer(m.surfaces, offset: 0, index: 6); e.setFrontFacing(.counterClockwise)
    }

    /// Terrain, scenery, characters, grass and sky.
    func encodeSolid(_ j: FrameJob) {
        let d = MTLRenderPassDescriptor(), t = j.targets
        // The sky covers every pixel, so nothing needs clearing but the depth.
        for (i, x) in [t.solid, t.motion, t.share, t.linearDepth].enumerated() { d.colorAttachments[i].texture = x; d.colorAttachments[i].loadAction = .dontCare; d.colorAttachments[i].storeAction = .store }
        j.rays?.attach(d)
        d.depthAttachment.texture = t.depth; d.depthAttachment.loadAction = .clear; d.depthAttachment.clearDepth = 0; d.depthAttachment.storeAction = .store
        timer.measure(d, .world, screen: false)
        guard let e = j.cb.makeRenderCommandEncoder(descriptor: d) else { return }
        e.label = "world"; view(e, j.content); bindScene(e, j); j.rays?.bind(e); let solids = j.rays?.pipelines.solids ?? pipelines.solids; e.setDepthStencilState(pipelines.depthWrite)
        e.setVertexBuffer(j.buffer, offset: draws.idOffset, index: 3)
        // Solid things first, then whatever is see-through or dissolving between levels of detail (its shader discards, which costs early depth tests).
        for dithered in [false, true] {
            e.setFrontFacing(.counterClockwise)
            if characters.main.contains(where: { $0.dithered == dithered }) { e.setRenderPipelineState(dithered ? solids.skinnedDithered : solids.skinned); draw(e, j, bodies: characters.main.filter { $0.dithered == dithered }) }
            e.setRenderPipelineState(dithered ? solids.meshDithered : solids.mesh)
            if !draws.main.dynamics.isEmpty { e.setVertexBuffer(j.buffer, offset: draws.instanceOffset, index: 2); draw(e, j.world, runs: draws.main.dynamics, culls: true) { $0.dithered == dithered } }
            e.setVertexBuffer(j.world.props, offset: 0, index: 2); e.setCullMode(.back); e.setFrontFacing(.counterClockwise)
            draw(e, j.world, ground: draws.main.ground) { $0.dithered == dithered }
            draw(e, j.world, runs: draws.main.props, culls: true) { $0.dithered == dithered }
            e.setCullMode(.none); e.setFrontFacing(.counterClockwise); draw(e, j.world, ground: draws.main.scenery) { $0.dithered == dithered }
        }
        encodeGrass(e, j.world, solids.grass)
        e.setCullMode(.none); e.setRenderPipelineState(solids.sky); e.setDepthStencilState(pipelines.depthSky)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); count(1)
        e.endEncoding()
    }

    private func encodeGrass(_ e: MTLRenderCommandEncoder, _ world: StaticScene, _ pipeline: MTLRenderPipelineState) {
        guard let blades = world.grass, !draws.grass.isEmpty else { return }
        e.setRenderPipelineState(pipeline); e.setCullMode(.none); e.setVertexBuffer(blades, offset: 0, index: 0)
        for g in draws.grass {
            var lod = Vec4(Float(g.segments), DrawListBuilder.grassReach, grassDensity * 1.09, 0); e.setVertexBytes(&lod, length: 16, index: 4)
            e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: (g.segments * 2 + 3) * g.blades, instanceCount: g.count, baseInstance: g.firstID)
            count((g.segments * 2 - 1) * g.blades * g.count); stats.grassTriangles += (g.segments * 2 - 1) * g.blades * g.count
        }
    }

    /// Crevice shade and contact shadows, then light in the haze.
    func encodeAir(_ j: FrameJob) {
        let t = j.targets, p = j.plan
        if p.usesOcclusion {
            var u = Vec4(p.occlusionSlices, p.occlusionSteps, p.contactSteps, 1.1); let half = (j.content &+ 1) / 2
            screenPass(j, .occlusion, pipelines.occlusion, to: t.occlusion[0], size: half, textures: [t.depth]) { $0.setFragmentBytes(&u, length: 16, index: 0); $0.setFragmentBuffer(j.buffer, offset: j.frame, index: 1) }
            screenPass(j, .occlusion, pipelines.occlusionBlur, to: t.occlusion[1], size: half, textures: [t.occlusion[0]]) { $0.setFragmentBuffer(j.buffer, offset: j.frame, index: 1) }
        }
        if p.hazeSteps > 0 {
            var u = Vec4(settings.shadows ? p.hazeSteps : 0, 1, 1, 0); let quarter = (j.content &+ 3) / 4
            screenPass(j, .haze, pipelines.haze, to: t.haze, size: quarter, textures: [pipelines.materials.softNoise, black, shadowMap, t.depth]) {
                $0.setFragmentBytes(&u, length: 16, index: 0); $0.setFragmentBuffer(j.buffer, offset: j.frame, index: 1); $0.setFragmentBuffer(j.buffer, offset: j.lights, index: 5)
            }
        }
    }

    /// The shaded picture, then water, sparks and haze over it.
    func encodeBlended(_ j: FrameJob) {
        let d = MTLRenderPassDescriptor(), t = j.targets
        d.colorAttachments[0].texture = t.color; d.colorAttachments[0].loadAction = .dontCare; d.colorAttachments[0].storeAction = .store
        d.colorAttachments[1].texture = t.motion; d.colorAttachments[1].loadAction = .load; d.colorAttachments[1].storeAction = .store
        d.colorAttachments[2].texture = t.reactive; d.colorAttachments[2].loadAction = .clear; d.colorAttachments[2].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0); d.colorAttachments[2].storeAction = j.temporal ? .store : .dontCare
        d.depthAttachment.texture = t.depth; d.depthAttachment.loadAction = .load; d.depthAttachment.storeAction = .store
        timer.measure(d, .blended, screen: true)
        guard let e = j.cb.makeRenderCommandEncoder(descriptor: d) else { return }
        e.label = "water and sparks"; view(e, j.content); bindScene(e, j); e.setCullMode(.none); j.rays?.bindLight(e)
        for (i, x) in [t.solid, t.linearDepth, t.share, t.occlusion[1], t.haze].enumerated() { e.setFragmentTexture(x, index: 8 + i) }
        var u = Vec4(j.plan.usesOcclusion ? 1 : 0, j.plan.contactSteps > 0 ? 1 : 0, 0, 0)
        e.setRenderPipelineState(j.rays?.pipelines.finish ?? pipelines.finish); e.setDepthStencilState(pipelines.depthAlways); e.setFragmentBytes(&u, length: 16, index: 0)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); count(1)
        if !draws.main.water.isEmpty {
            e.setRenderPipelineState(j.rays?.pipelines.water ?? pipelines.water); e.setDepthStencilState(pipelines.depthWrite)
            e.setVertexBuffer(j.world.props, offset: 0, index: 2); e.setVertexBuffer(j.buffer, offset: draws.idOffset, index: 3)
            draw(e, j.world, ground: draws.main.water)
        }
        if !j.scene.particles.isEmpty {
            e.setRenderPipelineState(pipelines.particles); e.setDepthStencilState(pipelines.depthRead); e.setVertexBuffer(j.buffer, offset: j.particles, index: 0)
            e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: j.scene.particles.count); count(2 * j.scene.particles.count)
        }
        if j.plan.hazeSteps > 0 {
            e.setRenderPipelineState(pipelines.hazeOver); e.setDepthStencilState(pipelines.depthAlways); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); count(1)
        }
        e.endEncoding()
    }

    // MARK: Picture

    private func screenPass(_ j: FrameJob, _ pass: RenderPass, _ pipeline: MTLRenderPipelineState, to target: MTLTexture, load: MTLLoadAction = .dontCare, size: SIMD2<Int>? = nil, textures: [MTLTexture],
                            bytes: ((MTLRenderCommandEncoder) -> Void)? = nil) {
        let d = MTLRenderPassDescriptor()
        d.colorAttachments[0].texture = target; d.colorAttachments[0].loadAction = load; d.colorAttachments[0].storeAction = .store
        timer.measure(d, pass, screen: true)
        guard let e = j.cb.makeRenderCommandEncoder(descriptor: d) else { return }
        e.label = pipeline.label ?? pass.title; e.setRenderPipelineState(pipeline)
        if let size { view(e, size) }
        for (i, t) in textures.enumerated() { e.setFragmentTexture(t, index: i) }
        bytes?(e)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); e.endEncoding(); count(1)
    }

    func encodeUpscale(_ j: FrameJob) {
        let t = j.targets
        var inputs = UpscaleInputs(color: t.color, depth: t.depth, motion: t.motion, reactive: t.reactive, output: t.upscaled, content: j.content, jitter: j.view.jitter, reset: j.reset)
        if t.mode == .metalFXTemporal { t.upscaler?.encode(inputs, j.cb); return }
        // Without temporal accumulation: edge anti-aliasing at internal size, then MetalFX spatial or Catmull-Rom.
        guard let aa = t.antialiased else { return }
        let texel = Vec2(1 / Float(aa.width), 1 / Float(aa.height)), used = Vec2(Float(j.content.x), Float(j.content.y)) * texel
        var u = Vec4(texel.x, texel.y, used.x, used.y)
        screenPass(j, .upscale, pipelines.fxaa, to: aa, size: j.content, textures: [t.color]) { $0.setFragmentBytes(&u, length: 16, index: 0) }
        inputs.color = aa
        if let up = t.upscaler { up.encode(inputs, j.cb) } else { screenPass(j, .upscale, pipelines.upscale, to: t.upscaled, textures: [aa]) { $0.setFragmentBytes(&u, length: 16, index: 0) } }
    }

    func encodePost(_ j: FrameJob, meter: MTLBuffer) {
        let t = j.targets, out = Vec2(Float(t.key.output.x), Float(t.key.output.y)), look = j.scene.look, aspect = out.x / out.y, lens = j.scene.lens
        let used = Vec2(Float(j.content.x) / Float(t.depth.width), Float(j.content.y) / Float(t.depth.height)); var picture = t.upscaled

        if settings.autoExposure, let e = j.cb.makeComputeCommandEncoder() {
            // What a well-lit view of this place measures; the meter corrects half of the difference.
            let usual = simd_dot(look.sunColor * 0.125 + look.ambientSky * 0.25, Vec3(0.21, 0.72, 0.07))
            var u = Vec4(max(usual, 0.02), 1 - exp(-1.6 * j.scene.dt), 0.38, j.reset ? 1 : 0)
            e.label = "meter"; e.setComputePipelineState(pipelines.meter); e.setTexture(t.upscaled, index: 0); e.setBuffer(meter, offset: 0, index: 0); e.setBytes(&u, length: 16, index: 1)
            e.setThreadgroupMemoryLength(2048, index: 0); e.dispatchThreadgroups(MTLSize(width: 1, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 16, height: 16, depth: 1)); e.endEncoding()
        }

        // Lens
        let sharp = !settings.lens || lens.aperture < 0.01, still = !settings.lens || lens.motionBlur < 0.01, extra = t.prepareLens(wanted: !sharp || !still)
        if let extra {
            var u = GPULens(focus: Vec4(max(lens.focusDistance, 0.2), 2.4 * lens.aperture, 0.020, aspect), content: Vec4(used.x, used.y, 1 / out.x, 1 / out.y),
                            blur: Vec4(clamp(lens.motionBlur, 0, 1) * clamp((1 / 24) / max(j.scene.dt, 1e-3), 0.2, 2.5), 0, 0, 0))
            func bytes(_ e: MTLRenderCommandEncoder) { e.setFragmentBytes(&u, length: MemoryLayout<GPULens>.stride, index: 0) }
            if !still {
                screenPass(j, .lens, pipelines.motionSpread, to: extra.spread, textures: [t.motion], bytes: bytes)
                screenPass(j, .lens, pipelines.motionBlur, to: extra.moved, textures: [picture, t.motion, extra.spread], bytes: bytes); picture = extra.moved
            }
            if !sharp {
                screenPass(j, .lens, pipelines.lensPrepare, to: extra.prepared, textures: [picture, t.linearDepth], bytes: bytes)
                screenPass(j, .lens, pipelines.lensGather, to: extra.gathered, textures: [extra.prepared], bytes: bytes)
            }
        }

        if settings.bloom {
            var u = Vec4(1 / out.x, 1 / out.y, look.exposure, 0)
            screenPass(j, .post, pipelines.bloomStart, to: t.bloom[0], textures: [picture]) { $0.setFragmentBytes(&u, length: 16, index: 0) }
            let levels = min(t.bloom.count, Int(bloomLevels.rounded(.up)))
            for i in 1..<max(levels, 1) { screenPass(j, .post, pipelines.bloomDown, to: t.bloom[i], textures: [t.bloom[i - 1]]) }
            for i in (1..<max(levels, 1)).reversed() {
                var weight = min(bloomLevels - Float(i), 1)                    // the widest glow fades out before its passes stop
                screenPass(j, .post, pipelines.bloomUp, to: t.bloom[i - 1], load: .load, textures: [t.bloom[i]]) { $0.setFragmentBytes(&weight, length: 4, index: 0) }
            }
        }
        // God rays only while the sun is on screen or close to its edge.
        var rayStrength: Float = 0; let clip = j.view.clean * Vec4(j.view.eye + j.sun * 1000, 1)
        if settings.godRays && clip.w > 1 {
            let ndc = Vec2(clip.x, clip.y) / clip.w, outside = max(abs(ndc.x), abs(ndc.y))
            rayStrength = 0.24 * (1 - smoothstep01((outside - 0.95) / 0.75)) * (1 - 0.6 * look.starAmount)
            if rayStrength > 0.002 {
                var u = (Vec4(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5, 1, aspect), Vec4(used.x, used.y, 0, 0))
                screenPass(j, .post, pipelines.rays, to: t.rays, textures: [t.depth]) { $0.setFragmentBytes(&u, length: 32, index: 0) }
            } else { rayStrength = 0 }
        }
        let scale = Float(j.content.x) / out.x, sharpen: Float = t.mode == .metalFXTemporal ? lerp(0.85, 0.45, scale) : (t.mode == .metalFXSpatial ? 0 : 0.6)
        /// A hint of a colour's hue, brightness removed.
        func hue(_ c: Vec3, _ amount: Float) -> Vec3 { lerp(Vec3(1, 1, 1), simd_clamp(c / max(simd_dot(c, Vec3(0.21, 0.72, 0.07)), 0.01), Vec3(repeating: 0.4), Vec3(repeating: 2)), amount) }
        var u = GPUPost(a: Vec4(look.exposure, settings.bloom ? 0.10 : 0, rayStrength, sharpen), sun: Vec4(look.sunColor, aspect), b: Vec4(Float(frame % 16) * 5.588, 1 / out.x, 1 / out.y, settings.vivid ? 1 : 0),
                        lens: Vec4(clamp(lens.letterbox, 0, 1), clamp(lens.desaturation, 0, 1), sharp || extra == nil ? 0 : 1, 0.22),
                        shadows: Vec4(look.grade.shadows * hue(look.ambientSky, 0.10), look.grade.saturation), highlights: Vec4(look.grade.highlights * hue(look.sunColor, 0.025), look.grade.contrast))
        let making = between.isWanted(settings), inputs = [picture, settings.bloom ? t.bloom[0] : black, rayStrength > 0 ? t.rays : black, extra?.gathered ?? black]
        t.prepareFinished(wanted: making, format: pipelines.outputFormat, usage: between.colorUsage)
        let final = making && !t.finished.isEmpty ? t.finished[frame % 2] : j.target
        screenPass(j, .post, pipelines.composite, to: final, textures: inputs) { $0.setFragmentBytes(&u, length: MemoryLayout<GPUPost>.stride, index: 0); $0.setFragmentBuffer(meter, offset: 0, index: 1) }
        if final !== j.target {
            screenPass(j, .post, pipelines.copy, to: j.target, textures: [final])
            between.remember(FrameInterpolation.Pair(color: final, previous: t.finished[(frame + 1) % 2], depth: t.depth, motion: t.motion, content: j.content, jitter: j.view.jitter, fovY: 2 * atan(j.view.tanY), dt: j.scene.dt, reset: j.reset))
        } else { between.remember(nil) }
    }
}
