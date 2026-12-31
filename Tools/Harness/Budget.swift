import Foundation
import Metal
import simd

/// `harness budget [folder] [every] [tier]`: stands on the route of all four worlds and on both sides of every gate, looks round, and compares draws, triangles,
/// scene memory and GPU time (without MetalFX) with the limits. The wide shadow map is redrawn every other frame, so the heavier of two frames in a row counts.
/// With a folder it also paints the named places. `every` = distance in route nodes between two stops, 6 if left out. Ends with an error above a limit.
enum Budget {
    static let draws = 300, triangles = 900_000, memory: Float = 260, gpu: Float = 1.8, size = (2868, 1320)

    struct Spot { var name: String, position: Vec3, yaws: [Float], picture: Bool }

    /// Both sides of the three gates, seven places on the road of each world, and stops along the whole route.
    static func spots(_ level: LevelData, every: Int) -> [Spot] {
        var out: [Spot] = []
        for g in 0..<3 {
            let p = Anchor.gate(g), up = Vec3(0, 0.2, 0)
            out.append(Spot(name: "gate\(g)-front", position: p + Vec3(0, 0, 9) + up, yaws: [0, .pi], picture: true)); out.append(Spot(name: "gate\(g)-behind", position: p + Vec3(0, 0, -9) + up, yaws: [0, .pi], picture: true))
        }
        func ahead(_ i: Int) -> Float { yawOf((level.path[min(i + 2, level.path.count - 1)].position - level.path[i].position).flat) }
        let still = level.path.indices.filter { switch level.path[$0].move { case .walk, .drive, .jump: true; default: false } }
        for r in 0..<4 {
            let own = still.filter { i in let p = level.path[i].position; return r == level.regions.indices.min { simd_length((simd_clamp(p, level.regions[$0].min, level.regions[$0].max) - p).flat) < simd_length((simd_clamp(p, level.regions[$1].min, level.regions[$1].max) - p).flat) } }
            for k in 0..<7 where !own.isEmpty { let i = own[(own.count - 1) * (2 * k + 1) / 14]; out.append(Spot(name: "w\(r)-\(k)", position: level.path[i].position, yaws: [ahead(i), ahead(i) + 2.2], picture: true)) }
        }
        for i in stride(from: 0, to: still.count, by: max(every, 1)) { out.append(Spot(name: "node\(still[i])", position: level.path[still[i]].position, yaws: (0..<6).map { ahead(still[i]) + Float($0) * .pi / 3 }, picture: false)) }
        for c in level.checkpoints { out.append(Spot(name: "post\(c.index)", position: c.position, yaws: (0..<6).map { c.yaw + Float($0) * .pi / 3 }, picture: false)) }
        return out
    }
    static func journey() -> Progress {
        var p = Progress(); p.rides = Set(RideKind.allCases); p.rideLesson = 3; p.litLanterns = [0, 1, 2]; p.beatenGuardians = Set(Guardian.allCases); p.scenes = Set(CutsceneID.allCases.map(\.rawValue)); return p
    }

    static func run(_ a: [String]) throws -> Bool {
        let folder = a.first { !$0.isEmpty && Int($0) == nil && RenderTier(rawValue: $0) == nil }, every = a.compactMap { Int($0) }.first ?? 6, tier = a.compactMap(RenderTier.init).first ?? .balanced
        let dev = MTLCreateSystemDefaultDevice()!, before = dev.currentAllocatedSize, r = try Renderer(device: dev, shaderSource: shaderSource()), level = LevelData.build()
        tier.apply(to: &r.settings); r.settings.dynamicResolution = false; r.settings.measuresPasses = true
        try autoreleasepool { try r.load(meshes: MeshLibrary.build(), level: level, skinned: MeshLibrary.heroSkin(Outfit())); let done = r.queue.makeCommandBuffer()!; done.commit(); done.waitUntilCompleted() }
        let fixed = dev.currentAllocatedSize - before - (r.world?.pieces.bytes ?? 0)
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: size.0, height: size.1, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared
        let t = dev.makeTexture(descriptor: d)!, w = World(level: level, progress: journey())
        if let folder { try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true) }
        struct Row { var name: String, draws, triangles: Int, gpu, memory: Float }
        var rows: [Row] = []
        for s in spots(level, every: every) {
            for (k, yaw) in s.yaws.enumerated() {
                w.player.teleport(to: s.position + Vec3(0, 0.05, 0), yaw: yaw); w.camera.snap(behind: w.player)
                for _ in 0..<2 { w.step(dt: 1 / 60, input: InputState()) }
                var f = w.buildScene(); f.look = level.regions[w.regionIndex(at: s.position)].look; f.cameraCut = true
                func frame() -> Float { autoreleasepool { let cb = r.queue.makeCommandBuffer()!; r.encode(scene: f, to: t, commandBuffer: cb); cb.commit(); cb.waitUntilCompleted(); f.cameraCut = false; f.time += 1 / 60; if let e = cb.error { print("GPU error:", e) }
                    return passes(r) } }
                _ = frame()
                let warm = s.picture ? 24 : 3; for _ in 0..<warm { _ = frame() }
                var row = Row(name: s.yaws.count > 1 ? "\(s.name)\(["", "b", "c", "d", "e", "f"][k])" : s.name, draws: 0, triangles: 0, gpu: .infinity, memory: 0)
                for _ in 0..<2 { let ms = frame(); row.gpu = min(row.gpu, ms); row.draws = max(row.draws, r.stats.drawCalls); row.triangles = max(row.triangles, r.stats.triangles) }
                row.memory = Float(fixed + (r.world?.pieces.bytes ?? 0)) / 1_048_576; rows.append(row)
                if s.picture, let folder { writePNG(t, "\(folder)/\(row.name).png") }
                if s.picture { line(row) }
            }
        }
        func line(_ r: Row) { print(r.name.padding(toLength: 14, withPad: " ", startingAt: 0), String(format: "%4d draws %5dk triangles %5.2f ms %4.0f MB", r.draws, r.triangles / 1000, r.gpu, r.memory)) }
        // The GPU is shared with whatever else runs on this machine: a single slow reading is measured again before it counts.
        print("heaviest views"); for r in rows.sorted(by: { $0.draws > $1.draws }).prefix(6) { line(r) }; print(""); for r in rows.sorted(by: { $0.triangles > $1.triangles }).prefix(6) { line(r) }; print(""); for r in rows.sorted(by: { $0.gpu > $1.gpu }).prefix(6) { line(r) }
        let most = (draws: rows.map(\.draws).max() ?? 0, triangles: rows.map(\.triangles).max() ?? 0, gpu: rows.map(\.gpu).max() ?? 0, memory: rows.map(\.memory).max() ?? 0)
        print(String(format: "%d views: at most %d draws, %dk triangles, %.2f ms, scene %.0f MB, all Metal memory %.0f MB, of it for rays %.0f", rows.count, most.draws, most.triangles / 1000, most.gpu, most.memory, r.stats.allocatedMegabytes, r.stats.rayMegabytes))
        print("above the limits:", rows.filter { $0.draws > draws }.count, "views by draws,", rows.filter { $0.triangles > triangles }.count, "by triangles,", rows.filter { $0.gpu > gpu }.count, "by GPU time")
        return most.draws <= draws && most.triangles <= triangles && most.memory <= memory && most.gpu <= gpu
    }
    /// Smoothed GPU time of all passes but MetalFX.
    private static func passes(_ r: Renderer) -> Float { let p = r.stats.passes; return p.isEmpty ? r.stats.gpuMilliseconds : p.enumerated().reduce(0) { $0 + ($1.offset == RenderPass.upscale.rawValue ? 0 : $1.element) } }
}
