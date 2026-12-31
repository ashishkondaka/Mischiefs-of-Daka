import Foundation
import Metal
import simd

struct GPURays { var amount = Vec4.zero, lamp = Vec4.zero, lampColor = Vec4.zero, detail = Vec4.zero, reset = Vec4.zero }

/// Ray tracing: what water, wet streets, ice, brass and glass mirror, the sun's shadows, and in story scenes also bounced light and the shadows of the most important lamp.
/// Decides how much of it runs, blends it in and out, and owns its memory. With an amount of zero the renderer draws exactly as it does without this file.
final class RayTracer {
    /// Reflections, sun, ambient light and lamp, each 0...1.
    struct Share: Equatable {
        var mirrors: Float = 0, sun: Float = 0, ambient: Float = 0, lamp: Float = 0
        var vector: Vec4 { Vec4(mirrors, sun, ambient, lamp) }
        /// `scene` is how much of a story scene this is, `level` what the device can carry: 0 nothing, 1 the light version, 2 everything.
        static func wanted(_ mode: RayTracing, scene: Float, level: Int, shadows: Bool) -> Share {
            guard mode != .off, level > 0 else { return Share() }
            let s = clamp(scene, 0, 1), light = max(mode == .full ? 1 : 0, s), extra = level > 1 ? s : 0; return Share(mirrors: light, sun: shadows ? light : 0, ambient: extra, lamp: shadows ? extra : 0)
        }
    }
    /// Gives way before the picture loses sharpness, one level at a time, and waits long before it comes back.
    struct Temper {
        private(set) var level = 2
        private var busy = 0, calm = 0, patience = 1200, sinceReturn = 100_000, seen = 0
        /// `load` is the share of the frame's time that was used; `extras` says whether more than the light version runs. True when a level went.
        mutating func step(load: Float, measured: Int, active: Bool, extras: Bool) -> Bool {
            guard active || level < 2, measured != seen else { return false }
            seen = measured; sinceReturn += 1; busy = load > 0.86 && active ? busy + 1 : 0; calm = load > 0 && load < 0.55 ? calm + 1 : 0
            if busy > 4, level > 0 {
                if sinceReturn < 1800 { patience = min(patience * 2, 36_000) }
                level -= 1; if level == 1, !extras { level = 0 }                // the light version is what was running already
                busy = 0; calm = 0; return true
            }
            if calm > patience { level = min(level + 1, 2); calm = 0; sinceReturn = 0 }
            return false
        }
    }
    struct Plan { var amount: Vec4, content: SIMD2<Int>, reset: Bool }
    /// What the passes of one frame need.
    struct Frame {
        let plan: Plan, pipelines: RayPipelines, structures: RayStructures, targets: Targets, buffer: MTLBuffer, rays: Int, frame: Int
        var history: Int { frame % 2 }

        func attach(_ d: MTLRenderPassDescriptor) {
            for (i, t) in [targets.sun, targets.lamp].enumerated() {
                d.colorAttachments[4 + i].texture = t; d.colorAttachments[4 + i].loadAction = .dontCare; d.colorAttachments[4 + i].storeAction = i == 0 || plan.amount.w > 0 ? .store : .dontCare
            }
        }
        func bind(_ e: MTLRenderCommandEncoder) { structures.bind(e, rays: rays, buffer) }
        func bindLight(_ e: MTLRenderCommandEncoder) { bind(e); for (i, t) in [targets.sun, targets.lamp, targets.lit, targets.ambient[3]].enumerated() { e.setFragmentTexture(t, index: 13 + i) } }
    }
    /// Pictures the size of what is drawn, there only while rays are.
    struct Targets {
        let size: SIMD2<Int>, sun, lamp, marks, lit, distance: MTLTexture, shadows, ambient: [MTLTexture]          // ambient: traced, two for the past, smoothed
        init?(_ device: MTLDevice, _ size: SIMD2<Int>) {
            let half = (size &+ 1) / 2; self.size = size
            func make(_ label: String, _ f: MTLPixelFormat, _ s: SIMD2<Int>) -> MTLTexture? { try? RenderTargets.texture(device, label, f, s, .shaderWrite) }
            guard let a = try? RenderTargets.texture(device, "sun waiting for shadows", RayPipelines.lightFormat, size), let b = try? RenderTargets.texture(device, "lamp waiting for shadows", RayPipelines.lightFormat, size),
                  let c = make("shadow rays", .rg8Unorm, size), let d = make("traced shadows", .rg8Unorm, size), let e = make("distance before", .r16Float, half) else { return nil }
            sun = a; lamp = b; marks = c; lit = d; distance = e
            shadows = (0..<2).compactMap { make("shadow history \($0)", .rgba8Unorm, size) }; ambient = (0..<4).compactMap { make("bounced light \($0)", .rg11b10Float, half) }
            if shadows.count < 2 || ambient.count < 4 { return nil }
        }
        var all: [MTLTexture] { [sun, lamp, marks, lit, distance] + shadows + ambient }
        var bytes: Int { all.reduce(0) { $0 + $1.allocatedSize } }
    }

    /// Set before the world is prepared: whether its plain shapes for rays are made at all.
    nonisolated static let isWanted: Bool = MTLCreateSystemDefaultDevice().map(isSupported) ?? false
    /// Chips that trace rays in software could do it, but not within a frame.
    nonisolated static func isSupported(_ d: MTLDevice) -> Bool { d.supportsRaytracing && d.supportsRaytracingFromRender && d.supportsFamily(.apple9) }

    private let device: MTLDevice, queue: MTLCommandQueue, source: String
    private enum Compiled { case no, coming, failed, ready(RayPipelines) }
    private var compiled = Compiled.no, shapes = RayShapes(), arenas: [FrameArena] = [], targets: Targets?, idle = 0, before = SIMD2<Int>.zero
    private(set) var structures: RayStructures?
    private(set) var share = Share(), temper = Temper()
    private var mode = RayTracing.off
    private var lamp = Vec4.zero, lampColor = Vec3.zero, lampShare: Float = 0
    /// For measuring: one effect at a time, and a story scene without its black bars.
    var only: Vec4?, staged: Float?

    init(device: MTLDevice, queue: MTLCommandQueue, source: String) { self.device = device; self.queue = queue; self.source = source }
    func load(_ s: RayShapes) { shapes = s; structures = nil; targets = nil }
    /// Lets go of everything that can be made again; the shapes stay, because they lie in a file. The GPU keeps what a running frame still reads.
    func dropCaches() { structures = nil; targets = nil; arenas = []; share = Share() }
    var isActive: Bool { share != Share() }
    var megabytes: Float { Float((structures?.total ?? 0) + (targets?.bytes ?? 0) + arenas.reduce(0) { $0 + $1.buffer.length }) / 1_048_576 }

    // MARK: How much

    /// True when the cost of a frame is changing for this reason.
    func ease(load: Float, measured: Int) -> Bool { temper.step(load: load, measured: measured, active: isActive, extras: share.ambient > 0) }

    /// The share of this frame, or nil when nothing of it shows. Compiles, builds and frees what is needed as a matter of course.
    func begin(_ scene: FrameScene, _ s: RenderSettings, world: StaticScene, eye: Vec3, frame: Int, content: SIMD2<Int>, temporal: Bool, spared: Bool, reset: Bool) -> Plan? {
        if s.rayTracing != mode { mode = s.rayTracing; temper = Temper() }
        guard mode != .off || isActive else { structures = nil; targets = nil; arenas = []; return nil }
        compile(wait: Pieces.waits)
        if structures == nil { structures = RayStructures(device: device, queue: queue, shapes: shapes) }
        if isActive || frame % 8 == 0 || reset || structures?.isReady != true { structures?.stream(world, moving: scene.instances, eye: eye, frame: frame, wait: Pieces.waits) }
        guard case .ready = compiled, temporal else { share = Share(); return nil }
        let complete = structures?.isReady == true; if reset, !complete { share = Share() }
        let story = clamp(staged ?? scene.lens.letterbox, 0, 1), goal = Share.wanted(mode, scene: story, level: spared && (complete || isActive) ? temper.level : 0, shadows: s.shadows)
        func toward(_ a: Float, _ b: Float) -> Float { if reset { return b }; let d = b - a, step = scene.dt / (d < 0 ? 0.25 : 0.5); return abs(d) <= step ? b : a + (d < 0 ? -step : step) }
        share = Share(mirrors: toward(share.mirrors, goal.mirrors), sun: toward(share.sun, goal.sun), ambient: toward(share.ambient, goal.ambient), lamp: toward(share.lamp, goal.lamp))
        guard isActive else { idle += 1; if idle > 120 { targets = nil }; return nil }
        // Rounded up, so that a small step of the resolution does not throw the past away.
        let room = SIMD2(min((content.x + 63) & ~63, 16_384), min((content.y + 63) & ~63, 16_384)); var fresh = reset || idle > 0 || content != before; idle = 0; before = content
        if targets == nil || targets.map({ $0.size.x < content.x || $0.size.y < content.y || $0.size.x > room.x + 256 }) == true { targets = nil; targets = Targets(device, room); fresh = true }
        guard targets != nil else { share = Share(); return nil }
        var v = share.vector; if let only { v *= only }
        return Plan(amount: v, content: content, reset: fresh)
    }

    private func compile(wait: Bool) {
        guard case .no = compiled else { return }
        if wait { do { compiled = .ready(try RayPipelines(device: device, source: source)) } catch { print(error); compiled = .failed }; return }
        compiled = .coming; let device = device, source = source
        Task { [weak self] in let made = await Self.make(device, source); self?.compiled = made.map(Compiled.ready) ?? .failed }
    }
    @concurrent nonisolated private static func make(_ device: MTLDevice, _ source: String) async -> RayPipelines? { try? RayPipelines(device: device, source: source) }

    // MARK: One frame

    func prepare(_ p: Plan, _ cb: MTLCommandBuffer, scene: FrameScene, world: StaticScene, models: [SkinnedMeshID: SkinnedModel], eye: Vec3, lights: UnsafeBufferPointer<GPULight>, frame: Int, timer: PassTimer) -> Frame? {
        guard case .ready(let pipelines) = compiled, let structures, let targets else { return nil }
        if arenas.isEmpty { arenas = (0..<FrameSync.depth).compactMap { _ in try? FrameArena(device: device, capacity: 1 << 19) } }
        guard arenas.count == FrameSync.depth else { return nil }
        let arena = arenas[frame % arenas.count]; guard arena.begin(bytes: 256 + RayStructures.bytesNeeded(scene, world)) else { return nil }
        chooseLamp(scene, lights, cut: p.reset, dt: scene.dt)
        let u = arena.allocate(GPURays.self, count: 1); var amount = p.amount; amount.w *= lampShare
        u.pointer[0] = GPURays(amount: amount, lamp: lamp, lampColor: Vec4(lampColor, 0.10), detail: Vec4(0.011, 90, 0.30, Float(frame % 256)), reset: Vec4(p.reset ? 1 : 0, 1, 42, 58))
        structures.update(cb, scene: scene, world: world, models: models, eye: eye, arena: arena, frame: frame, pipelines: pipelines, timer: timer)
        guard structures.instances > 0 else { return nil }
        return Frame(plan: Plan(amount: amount, content: p.content, reset: p.reset), pipelines: pipelines, structures: structures, targets: targets, buffer: arena.buffer, rays: u.offset, frame: frame)
    }

    /// The lamp that does most for what the camera looks at. It hands over through darkness, never with a jump.
    private func chooseLamp(_ scene: FrameScene, _ lights: UnsafeBufferPointer<GPULight>, cut: Bool, dt: Float) {
        func worth(_ l: GPULight) -> Float { let d = min(simd_distance_squared(l.positionRadius.xyz, scene.focus), simd_distance_squared(l.positionRadius.xyz, scene.camera.target)), r = l.positionRadius.w; return max(1 - d / (r * r), 0) * simd_dot(l.color.xyz, Vec3(0.21, 0.72, 0.07)) / (1 + d * 0.2) }
        guard let best = lights.max(by: { worth($0) < worth($1) }), worth(best) > 0 else { lampShare = cut ? 0 : max(lampShare - dt * 3, 0); return }
        let mine = lights.first { simd_distance($0.positionRadius.xyz, lamp.xyz) < 0.5 }
        if cut || lampShare <= 0 { lamp = best.positionRadius; lampColor = best.color.xyz; lampShare = cut ? 1 : 0.001; return }
        if let mine { lamp = mine.positionRadius; lampColor = mine.color.xyz }
        lampShare = clamp(lampShare + (mine.map { worth($0) * 1.6 >= worth(best) } == true ? dt : -dt) * 3, 0, 1)
    }
}

extension Renderer {
    /// Shadow rays, bounced light, and what takes their noise away. Runs between the solid world and the pass that puts the picture together.
    func encodeRays(_ j: FrameJob) {
        guard let r = j.rays, r.plan.amount.y > 0 || r.plan.amount.z > 0 || r.plan.amount.w > 0, let e = timer.compute(j.cb, .rays) else { return }
        let p = r.pipelines, t = r.targets, s = j.targets, now = r.history, old = 1 - now, full = MTLSize(width: j.content.x, height: j.content.y, depth: 1), half = MTLSize(width: (j.content.x + 1) / 2, height: (j.content.y + 1) / 2, depth: 1)
        e.label = "rays"; r.structures.bind(e, rays: r.rays, r.buffer); e.setBuffer(j.buffer, offset: j.frame, index: 1); e.setBuffer(j.buffer, offset: j.lights, index: 5)
        func run(_ k: MTLComputePipelineState, _ size: MTLSize, _ textures: [MTLTexture]) { e.setComputePipelineState(k); e.setTextures(textures, range: 0..<textures.count); e.dispatchThreads(size, threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1)) }
        if r.plan.amount.z > 0 {
            run(p.ambient, half, [pipelines.materials.softNoise, black, shadowMap, black, black] + j.volume + [s.depth, t.ambient[0]])
            run(p.ambientJoin, half, [t.ambient[0], t.ambient[1 + old], s.linearDepth, t.distance, s.motion, t.ambient[1 + now]])
            var gap: Int32 = 1; e.setBytes(&gap, length: 4, index: 0); run(p.ambientSmooth, half, [t.ambient[1 + now], s.linearDepth, t.ambient[0]])
            gap = 3; e.setBytes(&gap, length: 4, index: 0); run(p.ambientSmooth, half, [t.ambient[0], s.linearDepth, t.ambient[3]])
        }
        run(p.shadows, full, [s.depth, t.sun, t.lamp, t.marks, shadowMap]); run(p.shadowsJoin, full, [t.marks, t.shadows[old], s.linearDepth, t.distance, s.motion, t.shadows[now]]); run(p.shadowsSmooth, full, [t.shadows[now], s.linearDepth, t.lit, t.distance])
        e.endEncoding()
    }
}
