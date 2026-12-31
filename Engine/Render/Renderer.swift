import Foundation
import Metal
import simd

/// Forward HDR renderer. One frame: two shadow cascades, the solid world, crevice shade and contact shadows, haze, water and sparks on top,
/// MetalFX (or a fallback) up to the output, then lens, glow and grade. The passes themselves are in RenderPasses.swift.
final class Renderer {
    let device: MTLDevice
    let queue: MTLCommandQueue
    var settings = RenderSettings()
    var stats = RenderStats()

    let pipelines: RenderPipelines, timer: PassTimer
    let shadowMap: MTLTexture, black: MTLTexture
    let meter: MTLBuffer                                                    // two floats: the eased exposure and the measured brightness
    private let noVolume: MTLTexture, noMeter: MTLBuffer
    let sync: FrameSync; private var hasSlot = false
    private var arenas: [FrameArena]
    private(set) var world: StaticScene?
    private(set) var targets: RenderTargets?
    private var volume: LightVolume?
    private var governor = ResolutionGovernor(), shedder = LoadShedder(), shedFor: ShedKey?
    private struct ShedKey: Equatable { var output: SIMD2<Int>, mode: UpscalerMode, scale, fps: Float, dynamic: Bool }
    var draws = DrawListBuilder(), characters = SkinnedScene()
    let culler: OcclusionCuller; var hidesCovered = true                     // leaves out what stands behind other things; off only for measuring
    private(set) var tracer: RayTracer?                                      // nil where the hardware cannot do it
    let between = FrameInterpolation(), scalers = UpscalerShelf()

    // Temporal state
    private(set) var frame = 0
    private var needsReset = true
    private var previousViewProj = simd_float4x4.identity, previousFocus = Vec3.zero, previousTime: Float = 0, previousLight: Float = 0
    private var fogBase: Float = 0, velocity = Vec3.zero
    private(set) var grassDensity: Float = 1, bloomLevels: Float = 6
    private var far = FarShadow()
    private var particleOrder: [UInt32] = [], particleDepth: [Float] = []

    private static let shadowSize = 2048, maxLights = 12
    private static let nearRadius: Float = 17, farRadius: Float = 68, shadowReach: Float = 140
    private static let toUV = simd_float4x4(columns: (Vec4(0.5, 0, 0, 0), Vec4(0, -0.5, 0, 0), Vec4(0, 0, 1, 0), Vec4(0.5, 0.5, 0, 1)))

    /// `shaderSource` comes from `ShaderSource.load`, compiled at launch (keeps the project building without Xcode's optional Metal Toolchain download).
    init(device: MTLDevice, shaderSource: String, outputFormat: MTLPixelFormat = .bgra8Unorm_srgb, framesAtOnce: Int = FrameSync.depth) throws {
        guard let q = device.makeCommandQueue() else { throw RendererError.noDevice }
        self.device = device; queue = q
        pipelines = try RenderPipelines(device: device, queue: q, source: shaderSource, outputFormat: outputFormat)
        timer = PassTimer(device: device); culler = try OcclusionCuller(device: device)
        sync = FrameSync(depth: framesAtOnce); arenas = try (0..<framesAtOnce).map { _ in try FrameArena(device: device, capacity: 1 << 20) }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: RenderPipelines.shadowFormat, width: Self.shadowSize, height: Self.shadowSize, mipmapped: false)
        d.textureType = .type2DArray; d.arrayLength = 3; d.usage = [.renderTarget, .shaderRead]; d.storageMode = .private
        let b = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 1, height: 1, mipmapped: false)
        b.storageMode = .shared
        let c = MTLTextureDescriptor(); c.textureType = .type3D; c.pixelFormat = .rgba8Unorm; c.width = 1; c.height = 1; c.depth = 1; c.storageMode = .shared
        guard let map = device.makeTexture(descriptor: d), let dark = device.makeTexture(descriptor: b), let cube = device.makeTexture(descriptor: c),
              let m0 = device.makeBuffer(length: 16, options: .storageModeShared), let m1 = device.makeBuffer(length: 16, options: .storageModeShared) else { throw RendererError.resource("shadow map") }
        memset(m0.contents(), 0, 16); memset(m1.contents(), 0, 16); noMeter = m0; meter = m1; meter.label = "exposure"
        cube.replace(region: MTLRegionMake3D(0, 0, 0, 1, 1, 1), mipmapLevel: 0, slice: 0, withBytes: [UInt32(0)], bytesPerRow: 4, bytesPerImage: 4); noVolume = cube
        map.label = "shadow cascades"; shadowMap = map
        if RayTracer.isSupported(device) { tracer = RayTracer(device: device, queue: queue, source: shaderSource) }
        dark.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: [UInt32(0)], bytesPerRow: 4); black = dark
    }

    /// Builds and uploads the static world in one go. Characters can also come later through `replace(skinned:)`.
    func load(meshes: [MeshID: MeshData], level: LevelData, skinned: [SkinnedMeshID: SkinnedMesh] = [:]) throws {
        try load(PreparedWorld(meshes: meshes, ground: level.chunks.map(\.mesh), props: level.props), level: level, skinned: skinned)
    }
    /// The quick part, once `PreparedWorld` has done the work. `start` is where the player will appear: only that area has its full detail before the first frame.
    func load(_ prepared: PreparedWorld, level: LevelData, skinned: [SkinnedMeshID: SkinnedMesh] = [:], start: Vec3? = nil) throws {
        let w = try StaticScene(device: device, prepared: prepared.geometry, blades: level.grass)
        volume = try LightVolume(device: device, queue: queue, pipelines: pipelines, grid: prepared.light, regions: level.regions, lights: level.lights)
        world = w; draws.reset(for: w); characters.forget(); replace(skinned: skinned); needsReset = true
        if let start { w.pieces.fetch(w, around: start) }
        w.pieces.tidy(); tracer?.load(prepared.geometry.rays)
    }

    /// Fetches the full detail around a place the player is about to appear at. Costs nothing but a glance; the pieces arrive over the next moments.
    func prepare(at place: Vec3) { if let world { world.pieces.update(world, eye: place, hero: place, velocity: .zero, everything: true) } }

    /// The system is short of memory: gives back what can be made again. Scalers stay, because MetalFX keeps their memory even when they are gone.
    func dropCaches() { tracer?.dropCaches(); targets?.dropSpares() }

    /// Waits until the GPU can take another frame. Call it before input is read, so that the picture shows the newest input; `encode` then goes straight ahead.
    /// A slot that no picture came of is kept for the next frame. A lost completion must not freeze the game: after a second the frame is skipped instead (false).
    @discardableResult func waitForSlot() -> Bool {
        if !hasSlot { hasSlot = sync.slots.wait(timeout: .now() + 1) == .success }
        return hasSlot
    }
    /// Encodes the full frame into `target` (any size; internal targets are recreated when it changes).
    func encode(scene: FrameScene, to target: MTLTexture, commandBuffer cb: MTLCommandBuffer) {
        guard let world, let t = prepareTargets(for: target) else { clear(target, scene.look, cb); return }
        guard waitForSlot() else { return }
        hasSlot = false; cb.addCompletedHandler { @Sendable [sync] done in sync.finished(start: done.gpuStartTime, end: done.gpuEndTime) }

        let temporal = t.mode == .metalFXTemporal
        // Old frames are useless after a cut or a sudden change of light (temporal history would keep the previous time of day for a while).
        let light = simd_dot(scene.look.sunColor + scene.look.ambientSky, Vec3(1, 1, 1)), jump = abs(light - previousLight) > 0.25 * max(light, previousLight, 0.1)
        let reset = needsReset || scene.cameraCut || jump
        previousLight = light
        let content = contentSize(t), view = makeView(scene, content: content, output: t.key.output, temporal: temporal)
        let arena = arenas[frame % arenas.count]
        let lights = min(scene.lights.count, Self.maxLights)
        // Savings ease in and out over about a second.
        let rays = tracer?.begin(scene, settings, world: world, eye: view.eye, frame: frame, content: content, temporal: temporal, spared: shedder.step == 0, reset: reset)
        let plan = EffectPlan(settings, savings: shedder.step)
        let grassGoal = clamp(settings.grassDensity, 0, 1) * plan.grass
        grassDensity = reset || abs(grassGoal - grassDensity) < 0.004 ? grassGoal : damp(grassDensity, grassGoal, 2.5, scene.dt)
        bloomLevels = reset || abs(plan.bloomLevels - bloomLevels) < 0.01 ? plan.bloomLevels : damp(bloomLevels, plan.bloomLevels, 2.5, scene.dt)
        // Detail comes and goes with the player before anything is chosen for drawing.
        let pace = reset || scene.dt <= 0 ? .zero : (scene.focus - previousFocus) / scene.dt; velocity = reset ? .zero : damp(velocity, pace.length < 40 ? pace : .zero, 5, scene.dt)
        world.pieces.update(world, eye: view.eye, hero: scene.focus, velocity: velocity, everything: reset, moving: scene.instances)
        culler.begin(eye: view.eye, frame: frame, reset: reset || !hidesCovered)
        draws.planGrass(world: world, eye: view.eye, frustum: view.frustum, density: min(grassDensity * 1.09, 1), culler: culler)
        let bytes = FrameArena.padded(MemoryLayout<GPUFrame>.stride) + FrameArena.padded(Self.maxLights * MemoryLayout<GPULight>.stride)
            + FrameArena.padded(scene.particles.count * MemoryLayout<ParticleInstance>.stride) + draws.bytesNeeded(world: world, scene: scene) + SkinnedScene.bytesNeeded(scene)
        guard arena.begin(bytes: bytes) else { return }

        // Uniforms
        var f = GPUFrame(); let look = scene.look, time = scene.time, sun = look.sunDirection.unit
        if reset { previousViewProj = view.clean; previousFocus = scene.focus; previousTime = time; fogBase = scene.focus.y - 3 }
        fogBase = damp(fogBase, scene.focus.y - 3, 0.8, scene.dt)
        f.viewProj = view.jittered; f.viewProjClean = view.clean; f.prevViewProj = previousViewProj; f.invViewProj = view.jittered.inverse
        f.camera = Vec4(view.eye, time); f.cameraRight = Vec4(view.right, previousTime)
        f.cameraUp = Vec4(view.up, 2 * view.tanY / Float(content.y))
        f.focus = Vec4(scene.focus, scene.dt); f.prevFocus = Vec4(previousFocus, fogBase)
        f.sunDir = Vec4(sun, settings.shadows ? 1 : 0)
        f.ambientSky = Vec4(look.ambientSky, look.starAmount); f.ambientGround = Vec4(look.ambientGround, clamp(settings.detail, 0, 1))
        f.skyZenith = Vec4(look.skyZenith, temporal ? log2(Float(content.x) / Float(t.key.output.x)) : 0)
        f.skyHorizon = Vec4(look.skyHorizon, temporal ? (Float(frame % 64) * 0.618034).truncatingRemainder(dividingBy: 1) : 0)
        f.fogColor = Vec4(look.fogColor, look.fogDensity); f.blob = scene.blobShadow ?? .zero
        if let volume { f.volumeMin = Vec4(volume.corner, look.rain); f.volumeScale = Vec4(1 / volume.size, max(look.lamps, 0.01)) }
        f.quality = Vec4(plan.shadowSamples, plan.reflectionSteps, plan.picturePlanes, 0)
        f.shadowScale = Vec4(0.5 / Self.nearRadius, 0.5 / Self.farRadius, 2 * Self.shadowReach, 0.05)
        f.screen = Vec4(Float(content.x), Float(content.y), 1 / Float(t.color.width), 1 / Float(t.color.height)); f.air.x = look.clear
        let lightSlice = arena.allocate(GPULight.self, count: Self.maxLights)
        let used = lights == 0 ? 0 : chooseLights(scene, view.frustum, into: lightSlice.pointer)
        f.sunColor = Vec4(look.sunColor, Float(used))

        let near = Self.cascade(center: scene.focus + view.forward.flat.unit * 5, radius: Self.nearRadius, sun: sun)
        // The wide cascade changes slowly: every few frames is enough, unless the sun is on its way.
        far.step(frame: frame, interval: plan.farShadowInterval, reset: reset, sun: sun) { Self.cascade(center: scene.focus + view.forward.flat.unit * 26, radius: Self.farRadius, sun: sun) }
        let farLight = settings.shadows && !far.halves.isEmpty ? far.light : nil; f.quality.w = Float(far.layer)
        f.shadow0 = Self.toUV * near; f.shadow1 = Self.toUV * far.matrix
        let frameSlice = arena.allocate(GPUFrame.self, count: 1); frameSlice.pointer[0] = f

        draws.build(world: world, scene: scene, eye: view.eye, frustum: view.frustum, near: settings.shadows ? near : nil,
                    far: farLight, halves: far.halves, reset: reset, arena: arena, culler: culler)
        let particles = arena.allocate(ParticleInstance.self, count: scene.particles.count)
        sortParticles(scene.particles, eye: view.eye, forward: view.forward, into: particles.pointer)

        characters.build(scene, frustum: view.frustum, near: settings.shadows ? near : nil, far: far.halves.contains(1) ? farLight : nil, reset: reset, arena: arena)

        stats.drawCalls = 0; stats.triangles = 0; stats.shadowTriangles = 0; stats.grassTriangles = 0
        timer.begin(settings.measuresPasses, frame: frame, cb)
        let job = FrameJob(cb: cb, world: world, targets: t, target: target, scene: scene, view: view, plan: plan, content: content, sun: sun, temporal: temporal, reset: reset,
                           buffer: arena.buffer, frame: frameSlice.offset, lights: lightSlice.offset, particles: particles.offset, volume: volume?.textures ?? [noVolume, noVolume, noVolume],
                           rays: rays.flatMap { tracer?.prepare($0, cb, scene: scene, world: world, models: characters.models, eye: view.eye, lights: UnsafeBufferPointer(rebasing: lightSlice.pointer[..<used]), frame: frame, timer: timer) })
        if settings.shadows {
            encodeShadow(job, slice: 0, runs: draws.near, bodies: characters.near, light: near)
            if let farLight { encodeShadow(job, slice: far.target, runs: draws.far, bodies: characters.far, light: farLight, continues: !far.halves.contains(0)) }
        }
        stats.shadowTriangles = stats.triangles
        encodeSolid(job)
        culler.encode(cb, depth: t.depth, content: content, view: view, aspect: Float(t.key.output.x) / Float(max(t.key.output.y, 1)), frame: frame, pipeline: pipelines.farthestDepth)
        encodeRays(job); encodeAir(job); encodeBlended(job); encodeUpscale(job)
        encodePost(job, meter: settings.autoExposure ? meter : noMeter)

        previousViewProj = view.clean; previousFocus = scene.focus; previousTime = time; needsReset = false; frame += 1
        stats.activeUpscaler = t.mode; stats.internalSize = content; stats.outputSize = t.key.output; stats.gpuMilliseconds = sync.last.ms; stats.savings = shedder.step
        stats.allocatedMegabytes = Float(device.currentAllocatedSize) / 1_048_576; stats.passes = timer.smoothed; stats.latePieces = draws.late; stats.hidden = culler.hidden
        stats.rays = rays.map { max($0.amount.x, $0.amount.y) } ?? 0; stats.rayMegabytes = tracer?.megabytes ?? 0
    }

    // MARK: Resolution

    /// Frame interpolation reads whole textures, so the drawn part may not shrink while it runs.
    private var dynamic: Bool { settings.dynamicResolution && !settings.frameInterpolation }

    private func prepareTargets(for target: MTLTexture) -> RenderTargets? {
        let output = SIMD2(target.width, target.height), scale = clamp(settings.renderScale, 0.34, 1)
        let allocated = dynamic ? min(scale * 1.25, 1) : scale          // head-room to sharpen when the GPU is idle
        func side(_ n: Int) -> Int { min(max(Int((Float(n) * allocated * 0.5).rounded()) * 2, 2), max(n, 1)) }
        let wanted = ShedKey(output: output, mode: settings.upscaler, scale: scale, fps: settings.targetFPS, dynamic: dynamic)
        if shedFor != wanted { shedFor = wanted; shedder = LoadShedder() }
        let inner = SIMD2(side(output.x), side(output.y)), temporal = settings.upscaler == .metalFXTemporal && shedder.step < LoadShedder.last
        let mode: UpscalerMode = settings.upscaler != .metalFXTemporal ? settings.upscaler : temporal && scalers.prepare(device, input: inner, output: output) ? .metalFXTemporal : .metalFXSpatial
        let key = RenderTargets.Key(output: output, internalSize: inner, mode: mode)
        if let t = targets, t.key == key { return t }
        let sameSize = targets?.key.internalSize == key.internalSize && targets?.key.output == key.output
        targets = nil                                                                      // free the old set before allocating
        guard let t = try? RenderTargets(device: device, key: key, shelf: scalers) else { return nil }
        targets = t; needsReset = true
        if sameSize { governor.settle() } else { governor.reset(to: scale / allocated) }
        return t
    }
    private func contentSize(_ t: RenderTargets) -> SIMD2<Int> {
        let full = t.key.internalSize
        let floorScale = max(0.42 * Float(t.key.output.x) / Float(full.x), t.upscaler?.minimumContentScale ?? 0.4) + 0.01
        let last = sync.last, minimum = dynamic ? min(floorScale, 1) : 1
        // Ray tracing gives way first. On the way back, the savings go first and resolution grows last.
        if tracer?.ease(load: governor.load, measured: last.frame) == true { governor.settle() }
        if governor.update(ms: last.ms, frame: last.frame, budget: 1000 / max(settings.targetFPS, 1), minimum: minimum, mayGrow: (shedder.step == 0 || shedder.step == LoadShedder.last) && tracer?.isActive != true),
           shedder.update(load: governor.load, scale: governor.scale, minimum: minimum, temporal: t.mode == .metalFXTemporal), shedder.step < LoadShedder.last { governor.settle() }
        let share = max(governor.scale, minimum)
        func side(_ n: Int) -> Int { min(max(Int((Float(n) * share * 0.5).rounded()) * 2, 2), n) }
        return SIMD2(side(full.x), side(full.y))
    }

    // MARK: Camera, cascades, lights, particles

    struct ViewSetup { var clean, jittered: simd_float4x4; var eye, right, up, forward: Vec3; var tanY: Float; var jitter: Vec2; var frustum: ViewFrustum }

    /// Landscape keeps the designed vertical field of view; square and portrait widen it so enough stays visible at the sides.
    static func halfHeight(fovY: Float, aspect: Float) -> Float {
        let t = tan(clamp(fovY, 0.2, 2.4) * 0.5)
        return aspect >= 1.5 ? t : min(t * (1.5 / max(aspect, 0.2)).squareRoot(), max(t, 1.1))
    }
    private func makeView(_ scene: FrameScene, content: SIMD2<Int>, output: SIMD2<Int>, temporal: Bool) -> ViewSetup {
        let c = scene.camera, aspect = Float(output.x) / Float(max(output.y, 1)), tanY = Self.halfHeight(fovY: c.fovY, aspect: aspect)
        var forward = (c.target - c.position).unit; if forward == .zero { forward = Vec3(0, 0, -1) }
        let up = abs(forward.y) > 0.999 ? Vec3(0, 0, 1) : Vec3.up
        let view = simd_float4x4.rotZ(c.roll) * .lookAt(eye: c.position, target: c.position + forward, up: up)
        var p = simd_float4x4.perspectiveReverseZ(fovY: 2 * atan(tanY), aspect: aspect, near: 0.1, far: 1500)
        let clean = p * view, jitter = temporal ? JitterSequence.offset(frame) : .zero
        p.columns.2.x -= 2 * jitter.x / Float(content.x); p.columns.2.y += 2 * jitter.y / Float(content.y)      // moves the image by `jitter` pixels, +y down
        let r = view.transpose
        return ViewSetup(clean: clean, jittered: p * view, eye: c.position, right: r.columns.0.xyz, up: r.columns.1.xyz, forward: -r.columns.2.xyz, tanY: tanY, jitter: jitter, frustum: ViewFrustum(clean))
    }

    /// Orthographic cascade whose origin only moves in whole texels, so shadow edges never crawl.
    private static func cascade(center: Vec3, radius: Float, sun: Vec3) -> simd_float4x4 {
        let rotation = simd_float4x4.lookAt(eye: sun, target: .zero, up: abs(sun.y) > 0.98 ? Vec3(1, 0, 0) : .up)
        var c = rotation.point(center); let texel = 2 * radius / Float(shadowSize)
        c.x = (c.x / texel).rounded() * texel; c.y = (c.y / texel).rounded() * texel; c.z = (c.z / 4).rounded() * 4
        return .ortho(halfWidth: radius, halfHeight: radius, near: -shadowReach, far: shadowReach) * .translation(-c) * rotation
    }

    /// The nearest lights to the camera target that can touch the view; the last ones fade so swaps never pop.
    private func chooseLights(_ scene: FrameScene, _ frustum: ViewFrustum, into out: UnsafeMutableBufferPointer<GPULight>) -> Int {
        var best = (0..<0).map { _ in (distance: Float(0), index: 0) }; best.reserveCapacity(Self.maxLights + 2)
        for (i, l) in scene.lights.enumerated() where l.radius > 0 && frustum.contains(BoundingSphere(center: l.position, radius: l.radius)) {
            let d = max(simd_distance(l.position, scene.camera.target) - l.radius, 0)
            if best.count > Self.maxLights, let last = best.last, d >= last.distance { continue }
            best.insert((d, i), at: best.firstIndex { $0.distance > d } ?? best.count)
            if best.count > Self.maxLights + 1 { best.removeLast() }
        }
        let cutoff = best.count > Self.maxLights ? best[Self.maxLights].distance : .infinity, count = min(best.count, Self.maxLights)
        for k in 0..<count {
            let l = scene.lights[best[k].index], fade = cutoff.isFinite ? clamp((cutoff - best[k].distance) / max(cutoff * 0.25, 0.5), 0, 1) : 1
            out[k] = GPULight(positionRadius: Vec4(l.position, l.radius), color: Vec4(l.color * fade, 0))
        }
        return count
    }

    private func sortParticles(_ p: [ParticleInstance], eye: Vec3, forward: Vec3, into out: UnsafeMutableBufferPointer<ParticleInstance>) {
        particleOrder.removeAll(keepingCapacity: true); particleDepth.removeAll(keepingCapacity: true)
        for (i, x) in p.enumerated() { particleOrder.append(UInt32(i)); particleDepth.append(simd_dot(x.positionSize.xyz - eye, forward)) }
        particleOrder.sort { particleDepth[Int($0)] > particleDepth[Int($1)] }
        for (k, i) in particleOrder.enumerated() { out[k] = p[Int(i)] }
    }

    /// Nothing loaded yet (or no memory): show a plain sky colour rather than garbage.
    private func clear(_ target: MTLTexture, _ look: EnvironmentLook, _ cb: MTLCommandBuffer) {
        let d = MTLRenderPassDescriptor(), c = simd_clamp(look.skyHorizon, .zero, Vec3(repeating: 1))
        d.colorAttachments[0].texture = target; d.colorAttachments[0].loadAction = .clear; d.colorAttachments[0].storeAction = .store
        d.colorAttachments[0].clearColor = MTLClearColor(red: Double(c.x), green: Double(c.y), blue: Double(c.z), alpha: 1)
        cb.makeRenderCommandEncoder(descriptor: d)?.endEncoding()
    }
}
