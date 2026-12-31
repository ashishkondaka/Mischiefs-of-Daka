import Foundation
import Metal
import simd

/// Rides one of the level's roads with the game's own camera and paints it: `harness ridefilm outFolder road [w h] [side]`.
/// Prints what every stretch costs, the slowest frame and what the processor needs, at full speed.
enum RideFilm {
    static func run(_ a: [String]) throws {
        let folder = a[0], n = a.dropFirst().compactMap { Int($0) }, side = a.contains("side"), size = n.count > 2 ? (n[1], n[2]) : (1434, 660)
        let level = LevelData.build(), road = level.rides.roads[n.first ?? 0], line = road.line
        var p = Progress(); p.rides = Set(RideKind.allCases); p.rideLesson = 3; p.litLanterns = [0, 1, 2]; p.beatenGuardians = Set(Guardian.allCases); p.scenes = Set(CutsceneID.allCases.map(\.rawValue))
        let w = World(level: level, progress: p), dev = MTLCreateSystemDefaultDevice()!, r = try Renderer(device: dev, shaderSource: shaderSource())
        try r.load(meshes: Dictionary(uniqueKeysWithValues: MeshID.allCases.map { ($0, MeshLibrary.make($0)) }), level: level, skinned: MeshLibrary.heroSkin(Outfit()))
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: size.0, height: size.1, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared
        let t = dev.makeTexture(descriptor: d)!
        w.player.teleport(to: line[2], yaw: yawOf(line[4] - line[2])); w.camera.snap(behind: w.player)
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        var k = 4, i = 0, shots = 0, gpu: [Double] = [], cpu: [Double] = [], tris = 0, draws = 0, next: Float = 0, gone: Float = 0
        while k < line.count - 2, i < 60 * 40 {
            let at = w.player.position; while k < line.count - 2, (line[k] - at).flat.length < 8 { k += 1 }
            var s = InputState(); if i > 20 { RideTest.steer(w, (line[k] - at).flat.unit, &s) }; s.ridePressed = i == 10; s.dashPressed = i % 240 == 200
            let began = Date(); w.step(dt: 1 / 60, input: s); var scene = w.buildScene(); cpu.append(Date().timeIntervalSince(began) * 1000)
            if side { scene.camera.position = w.player.position + yawRight(w.player.yaw) * 5 + Vec3(0, 1.6, 0) + yawForward(w.player.yaw) * 1.5; scene.camera.target = w.player.position + Vec3(0, 0.8, 0); scene.camera.fovY = 0.75 }
            let cb = r.queue.makeCommandBuffer()!; r.encode(scene: scene, to: t, commandBuffer: cb); cb.commit(); cb.waitUntilCompleted()
            if i > 30 { gpu.append((cb.gpuEndTime - cb.gpuStartTime) * 1000); tris = max(tris, r.stats.triangles); draws = max(draws, r.stats.drawCalls) }
            gone += w.player.velocity.flat.length / 60
            if gone >= next { writePNG(t, "\(folder)/\(String(format: "%02d", shots)).png"); shots += 1; next += road.length / 8 }
            i += 1
        }
        for s in stride(from: 0, to: shots, by: 6) { Tour.save((s..<min(s + 6, shots)).compactMap { i in Tour.load("\(folder)/\(String(format: "%02d", i)).png").map { ("\(i)", $0) } }, "\(folder)/sheet\(s / 6).png") }
        func times(_ name: String, _ v: [Double]) -> String { let s = v.sorted(); return String(format: "%@ %.2f ms mean, %.2f at 95%%, %.2f worst", name, s.reduce(0, +) / Double(max(s.count, 1)), s[max(s.count * 95 / 100 - 1, 0)], s.last ?? 0) }
        print("road \(n.first ?? 0), \(Int(road.length)) m in \(i / 60) s, \(shots) pictures"); print(times("gpu", gpu)); print(times("cpu", cpu)); print("at most \(draws) draws, \(tris) triangles")
    }
}
