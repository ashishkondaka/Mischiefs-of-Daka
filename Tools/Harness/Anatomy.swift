import Foundation
import Metal
import simd

/// What the draws and triangles of a view are made of: `harness anatomy 12 270 383` (route nodes), all round in six steps, then the scenery that costs most.
enum Anatomy {
    static func run(_ nodes: [Int]) throws {
        let dev = MTLCreateSystemDefaultDevice()!, r = try Renderer(device: dev, shaderSource: shaderSource()), level = LevelData.build()
        r.settings.dynamicResolution = false; r.settings.renderScale = 0.6
        try autoreleasepool { try r.load(meshes: MeshLibrary.build(), level: level, skinned: MeshLibrary.heroSkin(Outfit())) }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: 2868, height: 1320, mipmapped: false); d.usage = [.renderTarget, .shaderRead]
        let t = dev.makeTexture(descriptor: d)!, w = World(level: level, progress: Budget.journey()), s = r.world!
        func size(_ n: DrawRun) -> Int { (s.slices[n.slice].solid.count + s.slices[n.slice].water.count) / 3 * n.count }
        func line(_ name: String, _ draws: Int, _ triangles: Int) -> String { "\(name) \(draws)/\(triangles / 1000)k  " }
        for n in nodes { for k in 0..<6 {
            let p = level.path[n].position, q = level.path[min(n + 2, level.path.count - 1)].position
            w.player.teleport(to: p + Vec3(0, 0.05, 0), yaw: yawOf((q - p).flat) + Float(k) * .pi / 3); w.camera.snap(behind: w.player); for _ in 0..<2 { w.step(dt: 1 / 60, input: InputState()) }
            var f = w.buildScene(); f.look = level.regions[w.regionIndex(at: p)].look; var text = "", total = 0, cost: [String: (Int, Int)] = [:]
            for i in 0..<6 {
                let cb = r.queue.makeCommandBuffer()!; r.encode(scene: f, to: t, commandBuffer: cb); cb.commit(); cb.waitUntilCompleted(); f.cameraCut = false
                guard i > 3, r.stats.triangles > total else { continue }
                total = r.stats.triangles; text = ""; cost = [:]
                for (name, v) in [("main", r.draws.main), ("near", r.draws.near), ("far", r.draws.far)] {
                    text += name + ": "; for (kind, g) in [("ground", v.ground), ("tiles", v.scenery)] where !g.isEmpty { text += line(kind, g.count, g.reduce(0) { $0 + $1.indices.count / 3 }) }
                    for (kind, g) in [("props", v.props), ("moving", v.dynamics)] { text += line(kind, g.count, g.reduce(0) { $0 + size($1) }) }
                    for g in s.propGroups { let own = v.props.filter { s.slices[g.slice].chain.contains($0.slice) }; let sum = own.reduce(0) { $0 + size($1) }; if sum > 0 { cost["\(name) \(g.mesh)"] = (own.count, sum) } }
                }
                text += "= \(r.stats.drawCalls)/\(total / 1000)k, grass \(r.stats.grassTriangles / 1000)k, hidden \(r.stats.hidden)"
            }
            print("node", n, k, text); print("    ", cost.sorted { $0.value.1 > $1.value.1 }.prefix(12).map { "\($0.key) \($0.value.0)/\($0.value.1 / 1000)k" }.joined(separator: ", "))
        } }
    }
}
