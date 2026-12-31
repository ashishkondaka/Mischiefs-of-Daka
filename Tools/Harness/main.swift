import Foundation
import Metal
import CoreGraphics
import ImageIO
import simd

// Headless driver: `harness shot out.png x y z yaw [frames] [w h]`, `harness bot [startNode] [-v]`, `harness fight ...` (see FightBot), `harness load [upscaler] [grass and detail]`, `harness check`, `harness skin [out.png]` (bones, faces, motion vectors, mesh swaps), `harness hero out.png sheet` (see HeroLab), `harness motion sheet ...` (see MotionLab), `harness` (level numbers).
let args = CommandLine.arguments
func shaderSource() -> String { (try? ShaderSource.load(from: URL(filePath: "Engine/Shaders"))) ?? "" }

/// Memory the system counts against the process, in MB.
func footprint() -> Double {
    var info = task_vm_info_data_t(), count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    _ = withUnsafeMutablePointer(to: &info) { p in p.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
    return Double(info.phys_footprint) / 1_048_576
}

func writePNG(_ tex: MTLTexture, _ path: String) {
    let w = tex.width, h = tex.height
    var px = [UInt8](repeating: 0, count: w * h * 4)
    tex.getBytes(&px, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
    let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
    let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info)!
    let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(dst, ctx.makeImage()!, nil); CGImageDestinationFinalize(dst)
}

func render(_ scenes: () -> FrameScene, frames: Int, level: LevelData, size: (Int, Int), to path: String, configure: (inout RenderSettings) -> Void = { _ in }) throws {
    let dev = MTLCreateSystemDefaultDevice()!
    let r = try Renderer(device: dev, shaderSource: shaderSource())
    r.settings.dynamicResolution = false; configure(&r.settings)
    try r.load(meshes: MeshLibrary.build(), level: level, skinned: MeshLibrary.heroSkin(Outfit()))
    let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: size.0, height: size.1, mipmapped: false)
    d.usage = [.renderTarget, .shaderRead, .shaderWrite]; d.storageMode = .shared
    let t = dev.makeTexture(descriptor: d)!
    for _ in 0..<frames {
        let cb = r.queue.makeCommandBuffer()!
        r.encode(scene: scenes(), to: t, commandBuffer: cb); cb.commit(); cb.waitUntilCompleted()
        if let e = cb.error { print("GPU error:", e) }
    }
    writePNG(t, path); print("wrote", path, r.stats)
}

/// Bends and pulls faces on a little three-jointed post and compares distance and motion vectors with what the bones say, then swaps meshes between frames.
func testSkinning(_ picture: String?) throws {
    let rings = 13, sides = 24; var m = SkinnedMesh(), nose: [Vec3] = []
    for r in 0..<rings { for s in 0...sides {
        let y = Float(r) / Float(rings - 1) * 2, a = Float(s) / Float(sides) * 2 * .pi, n = Vec3(sin(a), 0, cos(a)), t = clamp(y - 0.5, 0, 1)
        m.mesh.vertices.append(Vertex(position: Vec4(n * 0.3 + Vec3(0, y, 0), Float(Surface.fabric.rawValue)), normal: Vec4(n, 0), color: Vec4(0.7, 0.3, 0.1, 0)))
        m.skin.append(SkinVertex(joints: SIMD4(0, 1, 2, 0), weights: y < 1 ? Vec4(1 - t, t, 0, 0) : Vec4(0, 1.5 - t, t - 0.5, 0))); nose.append(Vec3(0, 0, 0.2))
    } }
    for r in 0..<(rings - 1) { for s in 0..<sides { let a = UInt32(r * (sides + 1) + s), b = a + 1, c = a + UInt32(sides + 1); m.mesh.indices += [a, b, c, b, c + 1, c] } }
    m.moves = FaceMove.allCases.map { $0 == .open ? nose : [Vec3](repeating: .zero, count: nose.count) }
    let dev = MTLCreateSystemDefaultDevice()!, r = try Renderer(device: dev, shaderSource: shaderSource()), size = (800, 480)
    r.settings.dynamicResolution = false; r.settings.renderScale = 1; r.settings.upscaler = .off
    try r.load(meshes: [.heroBody: MeshLibrary.make(.heroBody)], level: LevelData(), skinned: [.hero: m])
    let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: size.0, height: size.1, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared
    let t = dev.makeTexture(descriptor: d)!; var failures = 0, scene = FrameScene(); scene.camera.position = Vec3(0, 1, 6); scene.camera.target = Vec3(0, 1, 0); scene.camera.fovY = 0.8
    scene.look.fogDensity = 0
    func expect(_ name: String, _ got: Float, _ want: Float, _ slack: Float) { let ok = abs(got - want) <= slack; if !ok { failures += 1 }; print(String(format: "  %@ %@: %.5f, expected %.5f", ok ? "ok  " : "FAIL", name, got, want)) }
    /// Picture position (0...1) of a point, then what the renderer stored there.
    func uv(_ p: Vec3) -> Vec2 { let f = 1 / tan(scene.camera.fovY * 0.5), q = p - scene.camera.position; return Vec2(0.5 + 0.5 * f * Float(size.1) / Float(size.0) * q.x / -q.z, 0.5 - 0.5 * f * q.y / -q.z) }
    func frame(_ bones: [simd_float4x4], _ expression: FaceExpression = .init(), at points: [Vec3]) -> [(motion: Vec2, distance: Float)] {
        scene.skinned = [SkinnedInstance(mesh: .hero, bones: bones, key: 7, expression: expression)]
        let cb = r.queue.makeCommandBuffer()!; r.encode(scene: scene, to: t, commandBuffer: cb)
        let rows = size.0 * 4, a = dev.makeBuffer(length: rows * size.1)!, b = dev.makeBuffer(length: rows * size.1)!, blit = cb.makeBlitCommandEncoder()!
        for (x, to, bytes) in [(r.targets!.motion, a, 4), (r.targets!.linearDepth, b, 2)] {
            blit.copy(from: x, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(), sourceSize: MTLSize(width: size.0, height: size.1, depth: 1), to: to, destinationOffset: 0, destinationBytesPerRow: size.0 * bytes, destinationBytesPerImage: size.0 * bytes * size.1)
        }
        blit.endEncoding(); cb.commit(); cb.waitUntilCompleted(); if let e = cb.error { failures += 1; print("GPU error:", e) }
        let motion = a.contents().bindMemory(to: Float16.self, capacity: size.0 * size.1 * 2), distance = b.contents().bindMemory(to: Float16.self, capacity: size.0 * size.1)
        return points.map { let q = uv($0), i = Int(q.y * Float(size.1)) * size.0 + Int(q.x * Float(size.0)); return (Vec2(Float(motion[i * 2]), Float(motion[i * 2 + 1])), Float(distance[i])) }
    }
    let rest = [simd_float4x4](repeating: .identity, count: 3), foot = Vec3(0, 0.2, 0.3), tip = Vec3(0.1, 1.9, 0.3), tipOfNose = Vec3(0.1, 1.9, 0.5)
    _ = frame(rest, at: []); let still = frame(rest, at: [foot])[0]
    expect("distance at rest", still.distance, 5.7, 0.02); expect("motion at rest", still.motion.x, 0, 1e-5)
    let bent = [rest[0], rest[1], .translation(Vec3(0.1, 0, 0))], moved = frame(bent, at: [foot, tip])
    expect("foot keeps still", moved[0].motion.x, 0, 1e-5); expect("tip moves half as far as its bone", moved[1].motion.x, uv(Vec3(0.05, 1.9, 0.3)).x - uv(tip).x, 5e-5)
    let face = frame(bent, FaceExpression([.open: 1]), at: [tipOfNose])[0]
    expect("face comes forward", face.distance, 5.5, 0.02); expect("and is seen to move", face.motion.y, uv(Vec3(0.1, 1.9, 0.3)).y - uv(tipOfNose).y, 1e-4); expect("bones at rest again", frame(bent, FaceExpression([.open: 1]), at: [tipOfNose])[0].motion.y, 0, 1e-5)
    var small = m; small.mesh.indices.removeLast(small.mesh.indices.count / 2); r.replace(skinned: [.hero: small])         // only the lower half is left
    let gone = frame(rest, at: [foot, tip]); expect("new outfit, foot", gone[0].distance, 5.7, 0.02); expect("new outfit, no tip", gone[1].distance, 2000, 10)
    scene.instances = [RenderInstance(mesh: .heroBody, transform: .translation(Vec3(1.5, 1, 0)), key: 9)]; let chest = Vec3(1.5, 1.1, 0); _ = frame(rest, at: [])
    let before = frame(rest, at: [chest])[0].distance; r.replace(meshes: [.heroBody: MeshLibrary.make(.rockLarge)]); let after = frame(rest, at: [chest])[0].distance; r.replace(meshes: [.heroBody: MeshData()])
    expect("swapped mesh is nearer", after < before - 0.3 ? 1 : 0, 1, 0); expect("empty mesh hides", frame(rest, at: [chest])[0].distance, 2000, 10)
    if let picture { r.replace(skinned: [.hero: m]); scene.instances = []; _ = frame([rest[0], .rotZ(0.25), .rotZ(0.7)], FaceExpression([.open: 1]), at: []); writePNG(t, picture) }
    print(failures == 0 ? "skinning clean" : "\(failures) failures")
}

Pieces.waits = true                                                         // pictures always show full detail; only `stream` plays like the game
switch args.dropFirst().first {
case "shot":
    let v = args.dropFirst(3).compactMap(Float.init)
    let level = LevelData.build(), world = World(level: level)
    if v.count >= 4 { world.player.teleport(to: Vec3(v[0], v[1], v[2]), yaw: v[3]); world.camera.snap(behind: world.player) }
    let size = v.count >= 7 ? (Int(v[5]), Int(v[6])) : (1600, 900)
    try render({
        world.step(dt: 1 / 60, input: InputState()); var s = world.buildScene()
        if v.count >= 13 { s.camera.position = Vec3(v[7], v[8], v[9]); s.camera.target = Vec3(v[10], v[11], v[12]) }      // a free camera
        return s
    }, frames: v.count >= 5 ? Int(v[4]) : 40, level: level, size: size, to: args[2])
case "tour":
    let n = args.dropFirst(4).compactMap { Int($0) }
    try Tour.run(args[2], to: args[3], frames: n.first ?? 24, size: n.count >= 3 ? (n[1], n[2]) : (1912, 880), tier: args.last.flatMap(RenderTier.init) ?? .balanced)
case "rays": try RayLab.run(Array(args.dropFirst(2)))
case "weights": Tour.weights()
case "anatomy": try Anatomy.run(args.dropFirst(2).compactMap { Int($0) })
case "budget": exit(try Budget.run(Array(args.dropFirst(2))) ? 0 : 1)
case "stream": exit(try Stream.run(Array(args.dropFirst(2))) ? 0 : 1)
case "memory": exit(try Memory.run(Array(args.dropFirst(2))) ? 0 : 1)
case "sounds": try SoundLab.dump(args[2])
case "mix": try await SoundLab.mix(args[2], seconds: Int(args.last ?? "") ?? 30)
case "steps": StepRun.run()
case "camera":
    for style in CameraStyle.allCases { print(style.rawValue + ":", CameraTest.run(region: args.count > 2 ? Int(args[2]) ?? 1 : 1) { $0.camera.style = style }.report) }
case "day": exit(try DayTest.run(Array(args.dropFirst(2))) ? 0 : 1)
case "guide": try GuideTest.run(args.dropFirst(2).first, only: Set(args.dropFirst(3)))
case "bot":
    let start = args.count > 2 ? Int(args[2]) ?? 0 : 0
    let r = RouteBot.run(verbose: args.contains("-v"), startNode: start, onFoot: args.contains("foot"))
    print("route finished in \(r.seconds) s, victory \(r.world.phase == .victory), lanterns \(r.world.progress.litLanterns.sorted()), tools \(r.world.progress.tools.count), failures \(r.failures.count)")
    for f in r.failures { print("  node \(f.node) \(f.move) \(f.reason): from \(f.from) to \(f.to), ended at \(f.at)") }
case "feel": exit(FeelCheck.run() ? 0 : 1)
case "gates": exit(GateRun.run(Array(args.dropFirst(2))) ? 0 : 1)
case "pace": exit(PaceCheck.run() ? 0 : 1)
case "fight": FightBot.run(Array(args.dropFirst(2)))
case "load":
    // What the app does behind the loading screen, step by step, then the first frames.
    func timed<T>(_ name: String, _ body: () throws -> T) rethrows -> T { let t = Date(); defer { print(String(format: "%-14@ %7.1f ms %7.0f MB", name as NSString, Date().timeIntervalSince(t) * 1000, footprint())) }; return try body() }
    let dev = MTLCreateSystemDefaultDevice()!
    let r = try timed("shaders") { try Renderer(device: dev, shaderSource: shaderSource()) }
    var level = LevelData()
    timed("meadow") { LevelMeadow.build(&level) }; timed("grotto") { LevelGrotto.build(&level) }; timed("cliffs") { LevelCliffs.build(&level) }; timed("hearth") { LevelHearth.build(&level) }
    let meshes = timed("meshes") { MeshLibrary.build() }, prepared = timed("prepare") { PreparedWorld(meshes: meshes, ground: level.chunks.map(\.mesh), props: level.props) }
    try timed("upload") { try autoreleasepool { try r.load(prepared, level: level, skinned: MeshLibrary.heroSkin(Outfit()), start: Anchor.start); let done = r.queue.makeCommandBuffer()!; done.commit(); done.waitUntilCompleted() } }
    let world = timed("world") { World(level: level) }
    let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: 2556, height: 1179, mipmapped: false); d.usage = .renderTarget; d.storageMode = .private
    let t = dev.makeTexture(descriptor: d)!
    print(String(format: "scene on the GPU %.0f MB", Double(dev.currentAllocatedSize) / 1_048_576))
    if let w = r.world { print("  " + ([w.stores.first??.buffer, w.props, w.grass].compactMap { $0 }.map { "\($0.label ?? "?") \($0.length >> 20)" } + ["pieces \(w.pieces.bytes >> 20)"]).joined(separator: ", ") + " MB") }
    if let mode = args.dropFirst(2).first.flatMap(UpscalerMode.init) { r.settings.upscaler = mode }
    if let amount = args.dropFirst(3).first.flatMap(Float.init) { r.settings.grassDensity = amount; r.settings.detail = amount }
    defer { print(String(format: "with targets and upscaler %.0f MB", Double(dev.currentAllocatedSize) / 1_048_576), r.stats) }
    for i in 0..<4 {
        try timed("frame \(i)") { let cb = r.queue.makeCommandBuffer()!; world.step(dt: 1 / 60, input: InputState()); r.encode(scene: world.buildScene(), to: t, commandBuffer: cb); cb.commit(); cb.waitUntilCompleted(); if let e = cb.error { throw e } }
    }
case "path":
    // Route nodes near a point: `harness path x z radius`.
    let v = args.dropFirst(2).compactMap(Float.init), level = LevelData.build()
    for (i, n) in level.path.enumerated() where v.count < 3 || simd_distance(n.position.xz, Vec2(v[0], v[1])) < v[2] { print(i, String(format: "%.1f %.1f %.1f", n.position.x, n.position.y, n.position.z), n.move) }
case "hero": try HeroLab.run(Array(args.dropFirst(2)))
case "motion": try MotionLab.run(Array(args.dropFirst(2)))
case "harbour": exit(HarbourTest.run() ? 0 : 1)
case "ride": exit(RideTest.run(Array(args.dropFirst(2))) ? 0 : 1)
case "ridefilm": try RideFilm.run(Array(args.dropFirst(2)))
case "rides": try RideLab.run(Array(args.dropFirst(2)))
case "skin": try testSkinning(args.dropFirst(2).first)
case "check":
    let level = LevelData.build(), problems = LevelValidator.problems(in: level)
    for c in level.checkpoints { print(String(format: "checkpoint %d in region %d: %.1f %.1f %.1f %.2f", c.index, c.region, c.position.x, c.position.y, c.position.z, c.yaw)) }
    print("\(problems.count) problems"); problems.forEach { print($0) }
case "tale": exit(TaleRun.run(verbose: args.contains("-v")) ? 0 : 1)
case "saves": exit(SaveRun.run() ? 0 : 1)
case "still": try TaleRun.still(args[2], args[3], Float(args[4]) ?? 1, size: args.count > 6 ? (Int(args[5]) ?? 1600, Int(args[6]) ?? 740) : (1600, 740))
case "props": try TaleRun.props(args[2], args.dropFirst(3).compactMap(Float.init))
case "cast":
    let v = args.dropFirst(5).compactMap(Float.init), n = Array(v)
    try TaleRun.cast(args[2], args[3], Int(args[4]) ?? 1, size: n.count > 1 ? (Int(n[0]), Int(n[1])) : (1800, 900), spacing: n.count > 2 ? n[2] : 0.95, distance: n.count > 3 ? n[3] : 7, at: n.count > 6 ? Vec3(n[4], n[5], n[6]) : nil)
case "glimmers": TaleTest.glimmers(near: Vec3(Float(args[2]) ?? 0, Float(args[3]) ?? 0, Float(args[4]) ?? 0))
case "sizes":                                                          // `harness sizes [count]`: the heaviest meshes
    let all = MeshID.allCases.map { id in let m = MeshLibrary.make(id); return (id, m.vertices.count, m.indices.count / 3) }.sorted { $0.1 > $1.1 }
    all.prefix(args.count > 2 ? Int(args[2]) ?? 30 : 30).forEach { print("\($0.0): \($0.1) vertices, \($0.2) triangles") }; print("all: \(all.reduce(0) { $0 + $1.1 }) vertices, \(all.reduce(0) { $0 + $1.2 }) triangles")
case "clashes": TaleTest.clashes()
case "ears": exit(TaleTest.ears() ? 0 : 1)
case "found": try TaleRun.found(args[2], Int(args[3]) ?? 0, Float(args[4]) ?? 1)
case "layout": TaleTest.layout()
case "plan": PlanTest.run(Array(args.dropFirst(2)))
case "ground": TaleTest.ground(args.dropFirst(2).compactMap(Float.init))
default:
    let t0 = Date(), level = LevelData.build()
    print("level built in \(Date().timeIntervalSince(t0)) s; chunks \(level.chunks.count) tris \(level.collision.indices.count / 3) props \(level.props.count) grass \(level.grass.count) enemies \(level.enemies.count) pickups \(level.pickups.count) path \(level.path.count)")
}
