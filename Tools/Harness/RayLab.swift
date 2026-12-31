import CoreGraphics
import Foundation
import Metal
import simd

/// `harness rays views.txt outFolder [w h] [each]`: every view with ray tracing off, light and full, from the very same frames, as three pictures and one side by side, with GPU times without MetalFX.
/// Lines are those of `tour`, `name run x y z yaw` with the hero running, or `name still scene seconds` for a moment of a story scene. `each` also times every effect alone.
/// `harness rays run frames`: the light and the full version, on, off and resized while the hero runs, for Metal's API validation.
enum RayLab {
    static func run(_ a: [String]) throws {
        let dev = MTLCreateSystemDefaultDevice()!; guard RayTracer.isSupported(dev) else { return print("no ray tracing here") }
        let r = try Renderer(device: dev, shaderSource: shaderSource()), level = LevelData.build(), n = a.compactMap { Int($0) }
        r.settings.dynamicResolution = false; r.settings.measuresPasses = true; r.settings.rayTracing = .off
        try r.load(meshes: MeshLibrary.build(), level: level, skinned: MeshLibrary.heroSkin(Outfit()))
        func target(_ w: Int, _ h: Int) -> MTLTexture { let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: w, height: h, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared; return dev.makeTexture(descriptor: d)! }
        var busy: [Double] = []                                             // processor time to put a frame together
        func draw(_ s: FrameScene, _ t: MTLTexture) -> Float {
            let cb = r.queue.makeCommandBuffer()!, began = CFAbsoluteTimeGetCurrent(); r.encode(scene: s, to: t, commandBuffer: cb); busy.append((CFAbsoluteTimeGetCurrent() - began) * 1000); cb.commit(); cb.waitUntilCompleted(); if let e = cb.error { print("GPU error:", e) }
            return r.stats.passes.enumerated().reduce(0) { $0 + ($1.offset == RenderPass.upscale.rawValue ? 0 : $1.element) }
        }
        if a.first == "run" { return drill(r, level, n.first ?? 300, target, draw) }
        let views = try String(contentsOfFile: a[0], encoding: .utf8).split(separator: "\n").map { $0.split(separator: " ").map(String.init) }.filter { $0.count >= 4 && !$0[0].hasPrefix("#") }, out = a[1], size = n.count >= 2 ? (n[0], n[1]) : (1912, 880), t = target(size.0, size.1)
        try FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
        for v in views {
            let film = scenes(v, level), modes: [(String, RayTracing, Float?, Vec4?)] = [("off", .off, nil, nil), ("light", .full, 0, nil), ("full", .full, 1, nil)]
                + (a.contains("each") ? [("mirrors", .full, 1, Vec4(1, 0, 0, 0)), ("sun", .full, 1, Vec4(0, 1, 0, 0)), ("bounce", .full, 1, Vec4(0, 0, 1, 0)), ("lamp", .full, 1, Vec4(0, 0, 0, 1)), ("list", .full, 1, .zero)] : [])
            // Others use this GPU too: the modes take turns, and the quiet frames of the best round count.
            var tiles: [(String, CGImage)] = [], best = [Float](repeating: .infinity, count: modes.count), report = [String](repeating: "", count: modes.count)
            for round in 0..<(a.contains("each") ? 4 : 2) {
                for (m, (name, mode, staged, only)) in modes.enumerated() {
                    r.settings.rayTracing = mode; r.tracer?.staged = staged; r.tracer?.only = only; var times: [Float] = []; busy = []
                    for (i, s) in film.enumerated() { let ms = draw(s, t); if i > film.count - 32 { times.append(ms) } }
                    let ms = times.sorted()[times.count / 6]
                    if ms < best[m] { best[m] = ms; report[m] = String(format: "  %@ %.2f", name, ms) + (only == nil || name == "list" ? String(format: " (cpu %.2f, %.0f MB) [%@]", busy.sorted()[busy.count / 2], r.stats.rayMegabytes, r.stats.passReport) : "") }
                    guard only == nil, round == 0 else { continue }
                    let path = "\(out)/\(v[0])-\(name).png"; writePNG(t, path); if let image = Tour.load(path) { tiles.append((name, image)) }
                }
            }
            let line = v[0].padding(toLength: 16, withPad: " ", startingAt: 0) + report.joined()
            Tour.save(tiles, "\(out)/\(v[0]).png"); print(line)
        }
    }

    /// The frames of one view, stepped once and drawn in every mode.
    static func scenes(_ v: [String], _ level: LevelData, frames: Int = 54) -> [FrameScene] {
        if v[1] == "still", let id = CutsceneID.allCases.first(where: { "\($0)" == v[2] }) {
            return TaleRun.film(id, from: (Float(v[3]) ?? 1) - 0.9, frames: frames)
        }
        let n = v.dropFirst(2).compactMap(Float.init), free = v[1] == "free", at = free ? Vec3(n[3], n[4], n[5]) : Vec3(n[0], n[1], n[2]), world = World(level: level)
        world.player.teleport(to: at, yaw: free ? 0 : n[3]); world.camera.snap(behind: world.player); let look = level.regions[world.regionIndex(at: at)].look
        return (0..<frames).map { i in
            var input = InputState(); if v[1] == "run" { input.move = Vec2(0.7, 0.7) }
            world.step(dt: 1 / 60, input: input); var s = world.buildScene(); s.look = look; if i == 0 { s.cameraCut = true }
            if free { s.camera.position = Vec3(n[0], n[1], n[2]); s.camera.target = at; if n.count > 6 { s.camera.fovY = n[6] * .pi / 180 } }
            return s
        }
    }

    /// Runs, turns, changes clothes, folds the screen and switches modes, with two frames in flight as in the game.
    private static func drill(_ r: Renderer, _ level: LevelData, _ frames: Int, _ target: (Int, Int) -> MTLTexture, _ draw: (FrameScene, MTLTexture) -> Float) {
        r.settings.dynamicResolution = true
        let wide = target(1912, 880), square = target(1240, 1120), w = World(level: level), stops = [Anchor.start] + (0..<3).map { Anchor.gate($0) + Vec3(0, 0.3, 9) }; var most: Float = 0, traced = 0, last: MTLCommandBuffer?
        for i in 0..<frames {
            if i % 90 == 0 { w.player.teleport(to: stops[i / 90 % stops.count], yaw: 0); w.camera.snap(behind: w.player) }
            r.settings.rayTracing = i % 240 < 200 ? .full : .off; r.tracer?.staged = i % 120 > 60 ? 1 : 0
            if i % 70 == 35 { r.replace(skinned: MeshLibrary.heroSkin(Outfit())); r.replace(meshes: [.heroBody: MeshLibrary.make(.rockLarge)]) }
            Pieces.waits = i == 0                            // shaders first, then everything comes in as it does in the game
            var input = InputState(); input.move = Vec2(sin(Float(i) * 0.05), 1); w.step(dt: 1 / 60, input: input); var s = w.buildScene(); s.cameraCut = i % 90 == 0
            r.waitForSlot(); let cb = r.queue.makeCommandBuffer()!; r.encode(scene: s, to: i % 160 < 110 ? wide : square, commandBuffer: cb); cb.addCompletedHandler { @Sendable c in if let e = c.error { print("GPU error:", e) } }; cb.commit(); last = cb; most = max(most, r.stats.rayMegabytes); if r.tracer?.isActive == true { traced += 1 }
        }
        last?.waitUntilCompleted(); print("\(frames) frames, \(traced) with rays, at most", Int(most), "MB")
    }
}
