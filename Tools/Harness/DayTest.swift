import Foundation
import CoreGraphics
import Metal
import simd

/// `harness day` checks the clock and the light without a GPU. `harness day shots folder [w h] [all] [world ...]` paints four worlds at five times (`all`: from every checkpoint),
/// `harness day sweep [folder]` renders whole days and looks for holes and jumps in the picture, `harness day cost` measures a sweep against standing light, `harness day night` the woodland by day and by night in turns,
/// `harness day hours folder [w h] [world] [hour ...]` paints one world at several hours from seven places.
enum DayTest {
    private static var failures = 0
    private static func check(_ ok: Bool, _ what: @autoclosure () -> String) { if !ok { failures += 1; print("  FAIL", what()) } }
    private static let names = ["wood", "city", "harbour", "peaks"]
    /// Checkpoints that show their world well.
    static let places = [1, 4, 20, 32]

    static func run(_ a: [String]) throws -> Bool {
        failures = 0
        switch a.first {
        case "shots": let n = a.dropFirst(2).compactMap { Int($0) }; try shots(a[1], size: n.count > 1 ? (n[0], n[1]) : (1434, 660), only: Set(a.dropFirst(2).filter { Int($0) == nil && $0 != "all" }), all: a.contains("all"))
        case "sweep": try sweep(a.dropFirst().first)
        case "hours": let v = a.dropFirst(2).compactMap(Float.init); try places(a[1], size: v.count > 1 ? (Int(v[0]), Int(v[1])) : (800, 368), world: v.count > 2 ? Int(v[2]) : 3, hours: v.count > 3 ? Array(v.dropFirst(3)) : [-1, 1, 7.2, 10, 13, 16.5, 19.3, 21])
        case "cost": try cost()
        case "night": try night()
        default: hours(); presses(); scenes()
        }
        print(failures == 0 ? "daytime clean" : "daytime: \(failures) failures"); return failures == 0
    }

    private static func luma(_ c: Vec3) -> Float { simd_dot(c, Vec3(0.21, 0.72, 0.07)) }
    /// What Renderer.encode calls a sudden change of light.
    private static func step(_ a: EnvironmentLook, _ b: EnvironmentLook) -> Float { let x = (a.sunColor + a.ambientSky).sum(), y = (b.sunColor + b.ambientSky).sum(); return abs(x - y) / max(x, y, 0.1) }
    private static func angle(_ a: EnvironmentLook, _ b: EnvironmentLook) -> Float { acos(clamp(simd_dot(a.sunDirection.unit, b.sunDirection.unit), -1, 1)) * 180 / .pi }
    private static func numbers(_ e: EnvironmentLook) -> [Float] {
        [e.sunDirection, e.sunColor, e.ambientSky, e.ambientGround, e.skyZenith, e.skyHorizon, e.fogColor, e.grade.shadows, e.grade.highlights].flatMap { [$0.x, $0.y, $0.z] } + [e.fogDensity, e.starAmount, e.exposure, e.rain, e.lamps, e.grade.saturation, e.grade.contrast]
    }
    private static func sound(_ e: EnvironmentLook, _ where_: @autoclosure () -> String) {
        check(numbers(e).allSatisfy { $0.isFinite && $0 >= 0 || $0 == e.sunDirection.x || $0 == e.sunDirection.z }, "numbers \(where_())"); check(abs(e.sunDirection.length - 1) < 0.001 && e.sunDirection.y > 0.15 && e.sunDirection.y < 0.98, "light above the ground \(where_()): \(e.sunDirection)")
        check(luma(e.sunColor) > 0.10 && luma(e.ambientSky) > 0.12, "never dark \(where_()): sun \(luma(e.sunColor)), sky \(luma(e.ambientSky))")
    }

    /// Every minute of the day in every world.
    private static func hours() {
        let level = LevelData.build()
        for r in 0..<4 {
            let told = level.regions[r].look; var last = DayLight.look(told, region: r, hour: 0), widest: Float = 0, sharpest: Float = 0
            for m in 1...1440 {
                let e = DayLight.look(told, region: r, hour: Float(m) / 60); sound(e, "\(names[r]) \(m / 60):\(m % 60)")
                widest = max(widest, angle(last, e)); sharpest = max(sharpest, step(last, e)); last = e
            }
            check(widest < 0.6, "\(names[r]) light turns by \(widest) degrees in a minute"); check(sharpest < 0.04, "\(names[r]) light changes by \(sharpest) in a minute")
            check(angle(DayLight.look(told, region: r, hour: DayLight.storyHour(r)), told) < 40, "\(names[r]) passes near the tale's own light")
            print(String(format: "  %@: turns %.2f degrees and changes %.1f%% a minute at most", names[r], widest, sharpest * 100))
        }
    }

    private static func world(_ checkpoint: Int, _ level: LevelData) -> World { var p = Progress(); p.checkpoint = checkpoint; return World(level: level, progress: p) }

    /// The button: a tap for each state, a hold that stops where it is let go, and two taps in a row, at 30 and 120 frames a second.
    private static func presses() {
        let level = LevelData.build()
        for (r, place) in places.enumerated() { for calm in [false, true] { for fps in [30, 120] {
            let w = world(place, level); w.daytime.calm = calm; var last = w.look, worst: Float = 0, turn: Float = 0
            let start = w.look
            func go(_ seconds: Float, held: Bool = false) { for _ in 0..<Int(seconds * Float(fps)) { var i = InputState(); i.timeHeld = held; w.step(dt: 1 / Float(fps), input: i); sound(w.look, "\(names[r]) during a sweep"); worst = max(worst, step(last, w.look)); turn = max(turn, angle(last, w.look) * Float(fps)); last = w.look } }
            go(0.5); check(numbers(w.look) == numbers(start), "\(names[r]) untouched until it is used")
            for t in TimeOfDay.allCases.dropFirst() + [.story] {
                let before = w.look; go(0.1, held: true); go(5.5); check(w.daytime.time == t, "one press goes on to \(t), not \(w.daytime.time)")
                check(angle(before, w.look) > 8 || step(before, w.look) > 0.08, "\(names[r]) \(t) looks different")
            }
            check(step(start, w.look) < 0.02 && angle(start, w.look) < 1, "\(names[r]) back in the tale's light")
            go(0.1, held: true); go(0.2); go(0.1, held: true); go(6); check(w.daytime.time == .day, "two quick taps go two on")
            go(2, held: true); let hour = w.daytime.hour; go(3); check(abs(w.daytime.hour - hour) < 0.05 && w.daytime.choice == w.daytime.hour && hour > 13.5, "a hold stops where it is let go: \(hour), \(w.daytime.hour)")
            go(13, held: true); go(1); sound(w.look, "after a long hold")
            check(worst < 0.25, "\(names[r]) at \(fps) fps would throw old frames away: \(worst)")
            if fps == 120 { print(String(format: "  %@%@: light changes %.1f%% a frame at most, turns %.0f degrees a second", names[r], calm ? " with reduced motion" : "", worst * 100, turn)) }
        } } }
    }

    /// A scene takes the tale's light at its first cut and gives the hour back; saved steps never notice.
    private static func scenes() {
        let level = LevelData.build(), w = world(1, level), other = world(1, level); w.cutscenes.enabled = true; other.cutscenes.enabled = true
        w.restore(hour: TimeOfDay.night.hour); check(w.daytime.time == .night && w.look.lamps > 1, "a remembered hour is there at once"); let night = w.look, told = other.look
        func go(_ s: Float) { for _ in 0..<Int(s * 60) { w.step(dt: 1 / 60, input: InputState()); other.step(dt: 1 / 60, input: InputState()) } }
        go(0.5); check(w.cutscenes.play(.lantern0, world: w) && other.cutscenes.play(.lantern0, world: other), "scene begins"); go(0.1)
        check(step(w.look, told) < 0.01 && angle(w.look, told) < 0.5, "the scene has the tale's light"); check(w.daytime.time == .night, "and the choice stays")
        var press = InputState(); press.timeHeld = true; for _ in 0..<6 { w.step(dt: 1 / 60, input: press) }; w.step(dt: 1 / 60, input: InputState()); other.step(dt: 7 / 60, input: InputState()); check(w.daytime.time == .night, "the button waits while a scene plays")
        w.skipCutscene(); other.skipCutscene(); var worst: Float = 0, last = w.look; for _ in 0..<360 { go(0.02); worst = max(worst, step(last, w.look)); last = w.look }
        check(step(w.look, night) < 0.02 && angle(w.look, night) < 1, "night is back after the scene"); check(worst < 0.25, "gently: \(worst)")
        w.progress.playTime = 0; other.progress.playTime = 0; check(w.progress == other.progress && simd_distance(w.player.position, other.player.position) < 0.01, "nothing but the light has changed")
        var end = Progress(); end.checkpoint = 30; end.litLanterns = [0, 1, 2, 3]; let won = World(level: level, progress: end), dawn = won.look
        won.restore(hour: TimeOfDay.morning.hour); check(step(won.look, dawn) < 0.02 && angle(won.look, dawn) < 1, "the morning over the last lantern is the dawn that was earned")
        won.restore(hour: TimeOfDay.night.hour); check(step(won.look, dawn) > 0.4, "and night still falls there"); won.finishGame(); for _ in 0..<240 { won.step(dt: 1 / 60, input: InputState()) }
        check(step(won.look, dawn) < 0.05, "the ending has its dawn whatever the hour"); check(won.daytime.time == .night, "and remembers the hour")
        won.restore(hour: .nan); check(won.daytime.time == .story, "nonsense is the tale's light")
    }

    // MARK: Pictures

    private static func painter(_ level: LevelData, size: (Int, Int)) throws -> (Renderer, MTLTexture) {
        let dev = MTLCreateSystemDefaultDevice()!, r = try Renderer(device: dev, shaderSource: shaderSource()); r.settings.dynamicResolution = false
        try r.load(meshes: MeshLibrary.build(), level: level, skinned: MeshLibrary.heroSkin(Outfit()))
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: size.0, height: size.1, mipmapped: false); d.usage = [.renderTarget, .shaderRead, .shaderWrite]; d.storageMode = .shared
        return (r, dev.makeTexture(descriptor: d)!)
    }
    private static func draw(_ s: FrameScene, _ r: Renderer, _ t: MTLTexture) { let cb = r.queue.makeCommandBuffer()!; r.encode(scene: s, to: t, commandBuffer: cb); cb.commit(); cb.waitUntilCompleted(); if let e = cb.error { failures += 1; print("GPU error:", e) } }

    private static func shots(_ folder: String, size: (Int, Int), only: Set<String>, all: Bool) throws {
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        let level = LevelData.build(), (r, t) = try painter(level, size: size)
        for (k, first) in places.enumerated() where only.isEmpty || only.contains(names[k]) { for place in all ? level.checkpoints.filter({ $0.region == k }).map(\.index) : [first] {
            var tiles: [(String, CGImage)] = []; let name = all ? "\(names[k])\(place)" : names[k]
            for time in TimeOfDay.allCases {
                let w = world(place, level); w.restore(hour: time.hour); for _ in 0..<40 { w.step(dt: 1 / 60, input: InputState()); draw(w.buildScene(), r, t) }
                let path = "\(folder)/\(name)-\(time.rawValue)-\(time).png"; writePNG(t, path); if let i = Tour.load(path) { tiles.append(("\(name) \(time)", i)) }
                print(path, String(format: "%.2f ms, %d draws, %dk triangles", r.stats.gpuMilliseconds, r.stats.drawCalls, (r.stats.triangles + r.stats.shadowTriangles) / 1000))
            }
            Tour.save(tiles, "\(folder)/\(name).png")
        } }
    }

    /// One world at several hours (-1: the tale's own light) from seven places on its road, one row for each place.
    private static func places(_ folder: String, size: (Int, Int), world region: Int, hours: [Float]) throws {
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        let level = LevelData.build(), (r, t) = try painter(level, size: size)
        for s in Budget.spots(level, every: 1000) where s.name.hasPrefix("w\(region)-") {
            var tiles: [(String, CGImage)] = [], line = s.name
            for h in hours {
                let w = World(level: level, progress: Budget.journey()); w.player.teleport(to: s.position + Vec3(0, 0.05, 0), yaw: s.yaws[0]); w.camera.snap(behind: w.player); w.restore(hour: h < 0 ? nil : h)
                for _ in 0..<40 { w.step(dt: 1 / 60, input: InputState()); draw(w.buildScene(), r, t) }
                let name = h < 0 ? "\(s.name) tale" : "\(s.name) \(h)", path = "\(folder)/\(name).png"; writePNG(t, path); if let i = Tour.load(path) { tiles.append((name, i)) }
                line += String(format: "  %@ %.3f", h < 0 ? "tale" : "\(h)", measure(t).mean)
            }
            print(line); Tour.save(tiles, "\(folder)/\(s.name).png"); for (name, _) in tiles { try? FileManager.default.removeItem(atPath: "\(folder)/\(name).png") }
        }
    }

    /// Mean brightness of the finished picture and the share of it that is black.
    private static func measure(_ t: MTLTexture) -> (mean: Float, black: Float) {
        var px = [UInt8](repeating: 0, count: t.width * t.height * 4); t.getBytes(&px, bytesPerRow: t.width * 4, from: MTLRegionMake2D(0, 0, t.width, t.height), mipmapLevel: 0)
        var sum = 0, dark = 0; for i in stride(from: 0, to: px.count, by: 4) { let l = Int(px[i]) + 6 * Int(px[i + 1]) + 3 * Int(px[i + 2]); sum += l; if l < 40 { dark += 1 } }
        let n = Float(t.width * t.height); return (Float(sum) / n / 2550, Float(dark) / n)
    }
    /// The button held through a whole day in every world, every frame drawn and measured.
    private static func sweep(_ folder: String?) throws {
        let level = LevelData.build(), (r, t) = try painter(level, size: (960, 442))
        for (k, place) in [1, 4, 20, 31].enumerated() {                                   // where no foe comes near
            let w = world(place, level); w.restore(hour: 12); for _ in 0..<30 { w.step(dt: 1 / 60, input: InputState()); draw(w.buildScene(), r, t) }
            var last = measure(t).mean, low: Float = 1, high: Float = 0, jump: Float = 0, black: Float = 0, resets = 0, look = w.look, tiles: [(String, CGImage)] = [], shown = -1
            for _ in 0..<(12 * 60) {
                var i = InputState(); i.timeHeld = true; w.step(dt: 1 / 60, input: i); draw(w.buildScene(), r, t); let m = measure(t)
                low = min(low, m.mean); high = max(high, m.mean); jump = max(jump, abs(m.mean - last)); black = max(black, m.black); last = m.mean; if step(look, w.look) > 0.25 { resets += 1 }; look = w.look
                if let folder, Int(w.daytime.hour / 2) != shown { shown = Int(w.daytime.hour / 2); let path = "\(folder)/sweep-\(names[k])-\(shown * 2).png"; writePNG(t, path); if let i = Tour.load(path) { tiles.append(("\(names[k]) \(shown * 2):00", i)) } }
            }
            if let folder { Tour.save(tiles, "\(folder)/sweep-\(names[k]).png"); for n in 0..<12 { try? FileManager.default.removeItem(atPath: "\(folder)/sweep-\(names[k])-\(n * 2).png") } }
            print(String(format: "  %@: brightness %.3f to %.3f, %.4f a frame at most, %.1f%% black at worst, %d resets", names[k], low, high, jump, black * 100, resets))
            check(low > 0.05, "\(names[k]) has a dark hole"); check(jump < 0.06, "\(names[k]) jumps")                 // the edge of a tall shadow may pass over open snow
           ; check(black < 0.25, "\(names[k]) goes black"); check(resets == 0, "\(names[k]) throws old frames away")
        }
    }
    /// Why a night costs what it costs: the same place in turns, pass by pass, the quietest and the middle of many rounds.
    private static func night() throws {
        let level = LevelData.build(), (r, t) = try painter(level, size: (2868, 1320)); r.settings.measuresPasses = true
        for k in [1, 4, 6, 9] where level.checkpoints.indices.contains(k) {
            let hours: [(String, Float?)] = [("tale", nil), ("day", TimeOfDay.day.hour), ("night", TimeOfDay.night.hour)]
            let kinds = hours.map { name, hour in let w = world(k, level); w.restore(hour: hour); for _ in 0..<60 { w.step(dt: 1 / 60, input: InputState()) }; return (name, w.buildScene()) }
            print("  checkpoint \(k)")
            var got = [[[Float]]](repeating: [], count: kinds.count)
            for _ in 0..<9 { for (n, x) in kinds.enumerated() { var f = x.1, low = [Float](repeating: 99, count: RenderPass.allCases.count); f.cameraCut = true
                for q in 0..<44 { draw(f, r, t); f.cameraCut = false; f.time += 1 / 60; if q > 24, r.stats.passes.count == low.count { low = zip(low, r.stats.passes).map(min) } }
                got[n].append(low) } }
            for (n, x) in kinds.enumerated() { let cols = RenderPass.allCases.indices.map { i in got[n].map { $0[i] }.sorted() }
                print("  ", x.0.padding(toLength: 11, withPad: " ", startingAt: 0), RenderPass.allCases.filter { $0 != .upscale && cols[$0.rawValue][0] > 0.004 }.map { "\($0) " + String(format: "%.2f/%.2f", cols[$0.rawValue][1], cols[$0.rawValue][4]) }.joined(separator: "  "),
                      String(format: "= %.2f", RenderPass.allCases.filter { $0 != .upscale }.reduce(Float(0)) { $0 + cols[$1.rawValue][1] })) }
        }
    }
    /// GPU time at the phone's size: standing in the tale's light, standing at night, and during a sweep, MetalFX left out.
    private static func cost() throws {
        let level = LevelData.build(), (r, t) = try painter(level, size: (2868, 1320)); r.settings.measuresPasses = true
        for (k, place) in places.enumerated() { for (name, hour, held) in [("story", nil, false), ("night", TimeOfDay.night.hour, false), ("sweep", 13, true)] {
            let w = world(place, level); w.restore(hour: hour); var ms: [Float] = [], draws = 0, tris = 0
            for n in 0..<150 { var i = InputState(); i.timeHeld = held; w.step(dt: 1 / 60, input: i); draw(w.buildScene(), r, t); if n > 40 { ms.append(r.stats.gpuMilliseconds - (r.stats.passes.isEmpty ? 0 : r.stats.passes[RenderPass.upscale.rawValue])); draws = max(draws, r.stats.drawCalls); tris = max(tris, r.stats.triangles + r.stats.shadowTriangles) } }
            ms.sort(); print(String(format: "  %@ %@: %.2f ms without MetalFX (worst tenth %.2f), %d draws, %dk triangles, %.0f MB", names[k], name, ms[ms.count / 2], ms[ms.count * 9 / 10], draws, tris / 1000, r.stats.allocatedMegabytes))
        } }
    }
}
