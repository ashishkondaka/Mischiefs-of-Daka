import Foundation
import Metal
import simd

/// Proof that the four worlds are one: `harness stream [m/s] [paced] [three]` follows the whole route at riding speed with the camera spinning, turns round at the end and
/// comes back, while the detail around the player loads and leaves. Then it jumps to every checkpoint, as after a fall. Without `paced` the frames come as fast as this machine
/// can make them, which leaves the loader several times less time per metre than a phone at 60 frames per second would. `three` allows three frames in flight, for comparison.
/// Fails if anything drawn was missing, a slice of streaming held up the main thread for 4 ms, or the pieces do not catch up within a second of a jump.
enum Stream {
    static func run(_ a: [String]) throws -> Bool {
        let speed = a.compactMap(Float.init).first ?? 17, paced = a.contains("paced"), dev = MTLCreateSystemDefaultDevice()!
        Pieces.waits = false
        let start = Date(); func since(_ t: Date) -> Double { Date().timeIntervalSince(t) * 1000 }
        let r = try Renderer(device: dev, shaderSource: shaderSource(), framesAtOnce: a.contains("three") ? 3 : FrameSync.depth); var level = LevelData.build()
        r.settings.dynamicResolution = false
        try autoreleasepool { try r.load(PreparedWorld(meshes: MeshFactory.build(), ground: level.chunks.map(\.mesh), props: level.props), level: level, skinned: MeshLibrary.heroSkin(Outfit()), start: Anchor.start) }
        level.chunks = []; level.props = []; level.grass = []; malloc_zone_pressure_relief(nil, 0)                      // as the game does
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: Budget.size.0, height: Budget.size.1, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .private
        let t = dev.makeTexture(descriptor: d)!, w = World(level: level, progress: Budget.journey()), scene = r.world!, pieces = scene.pieces
        var yaw: Float = 0, missing = 0, late: [Int] = [], memory = 0.0, metal: Float = 0, due = Date()
        /// Draws one frame with the player there. Returns what it cost altogether and without waiting for the GPU.
        func frame(at p: Vec3, cut: Bool) -> (whole: Double, work: Double) {
            autoreleasepool {
                if paced { let rest = due.timeIntervalSinceNow; if rest > 0 { Thread.sleep(forTimeInterval: rest) }; due = max(due, Date()) + 1 / 60 }
                let began = Date(); r.waitForSlot(); let free = Date()
                w.player.teleport(to: p, yaw: yaw); w.step(dt: 1 / 60, input: InputState()); yaw += 4 / 60                    // once round in a second and a half
                var s = w.buildScene(); s.focus = p; s.camera.target = p + Vec3(0, 1.2, 0); s.camera.position = s.camera.target - yawForward(yaw) * 6 + Vec3(0, 1.6, 0); s.cameraCut = cut
                let cb = r.queue.makeCommandBuffer()!; r.encode(scene: s, to: t, commandBuffer: cb); cb.commit()
                let cost = (since(began), since(free))
                for run in [r.draws.main, r.draws.near, r.draws.far].flatMap({ $0.ground.map(\.store) + $0.scenery.map(\.store) + ($0.props + $0.dynamics).map { scene.slices[$0.slice].store } }) where run < 0 || scene.stores[run] == nil { missing += 1 }
                return cost
            }
        }
        _ = frame(at: Anchor.start, cut: true); let last = r.queue.makeCommandBuffer()!; last.commit(); last.waitUntilCompleted(); let ready = since(start)
        for _ in 0..<30 { _ = frame(at: Anchor.start, cut: false) }                                                      // pipelines, MetalFX and caches are warm
        let warm = pieces.arrivals

        // There and back.
        let line = level.path.map(\.position); var costs: [(whole: Double, work: Double)] = [], gone: Float = 0; let ride = Date()
        for route in [line, line.reversed()] {
            var k = 0, p = route[0]
            while k < route.count - 1 {
                var step = speed / 60; while k < route.count - 1 { let l = simd_distance(route[k + 1], p); if l > step { p += (route[k + 1] - p) / l * step; break }; step -= l; k += 1; p = route[k] }
                gone += speed / 60; costs.append(frame(at: p, cut: false)); late.append(r.stats.latePieces)
                if costs.count % 60 == 0 { memory = max(memory, footprint()); metal = max(metal, r.stats.allocatedMegabytes) }
            }
        }
        for (i, c) in costs.enumerated() where a.contains("slow") && c.work > 5 { print("  slow frame", i, String(format: "%.1f ms", c.work)) }
        let seconds = since(ride) / 1000, whole = costs.map(\.whole).sorted(), work = costs.map(\.work).sorted(); func at(_ v: [Double], _ q: Double) -> Double { v[min(Int(Double(v.count) * q), v.count - 1)] }
        print(String(format: "first playable frame after %.0f ms, one step after another", ready))
        print(String(format: "%.0f m through four worlds and back at %.0f m/s: %d frames in %.0f s (%.0f per second)", gone, speed, costs.count, seconds, Double(costs.count) / seconds))
        print(String(format: "whole frame %.2f ms in the middle, %.2f at 99%%, %.2f worst; main thread %.2f, %.2f, %.2f", at(work.isEmpty ? [0] : whole, 0.5), at(whole, 0.99), whole.last ?? 0, at(work, 0.5), at(work, 0.99), work.last ?? 0))
        print(String(format: "streaming on the main thread: %.2f ms at worst; %d pieces arrived, %d left, %.0f MB of them at most", pieces.slowest, pieces.arrivals - warm, pieces.departures, Double(pieces.peakBytes) / 1_048_576))
        print(String(format: "drawn simpler than wanted: in %d of %d frames, %d things at most; missing: %d", late.count { $0 > 0 }, late.count, late.max() ?? 0, missing))
        print(String(format: "memory at most: %.0f MB for the process, %.0f MB of Metal", memory, metal))
        let slowest = pieces.slowest

        // After a fall one stands somewhere else at once.
        var settle: [Double] = []
        for c in level.checkpoints.reversed() {
            let began = Date(); var n = 0; r.prepare(at: c.position)
            repeat { _ = frame(at: c.position, cut: n == 0); n += 1 } while (n < 9 || pieces.pending > 0 || r.stats.latePieces > 0) && since(began) < 3000
            settle.append(since(began))
        }
        print(String(format: "%d jumps between checkpoints: full detail after %.0f ms in the middle, %.0f at worst; missing in all: %d", settle.count, at(settle.sorted(), 0.5), settle.max() ?? 0, missing))
        return missing == 0 && slowest < 4 && (settle.max() ?? 0) < 1000
    }
}
