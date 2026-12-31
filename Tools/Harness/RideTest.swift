import Foundation
import simd

/// `harness ride` measures every ride on a test track and proves riding on the real level; `harness ride numbers` only measures.
enum RideTest {
    private(set) static var failed = 0, passed = 0
    static let rates: [Float] = [1 / 30, 1 / 60, 1 / 120]
    static func check(_ ok: Bool, _ what: String) { if ok { passed += 1 } else { failed += 1; print("  FAILED: \(what)") } }

    static func run(_ a: [String]) -> Bool {
        numbers()
        if !a.contains("numbers") { route(); rules(); guide(); saves() }
        print("ride: \(passed) passed, \(failed) failed"); return failed == 0
    }

    // MARK: Track

    /// A wide plate in the world of `kind`, with lanes of slopes, gaps and steps to the side.
    final class Track {
        let world: World, kind: RideKind, dt: Float
        init(_ kind: RideKind, dt: Float, rides: RideMap = RideMap(), _ more: (inout MeshData) -> Void = { _ in }) {
            var l = LevelData(), m = MeshData()
            Self.plate(&m, Vec3(-200, 0, 60), Vec3(200, 0, -400)); more(&m)
            l.addSolid(m)
            for i in 0..<4 { let o = Vec3(i == kind.rawValue ? 0 : Float(i + 1) * 5000, 0, 0); l.regions.append(RegionInfo(name: "", subtitle: "", min: o + Vec3(-900, -80, -900), max: o + Vec3(900, 200, 900), look: EnvironmentLook(), killY: -40, ambientParticle: .soft, ambientColor: .one)) }
            l.checkpoints = [CheckpointInfo(index: 0, position: .zero, yaw: 0, region: 0)]; l.rides = rides
            var p = Progress(); p.rides = Set(RideKind.allCases); p.rideLesson = 3
            world = World(level: l, progress: p, guarding: []); world.cutscenes.enabled = false; self.kind = kind; self.dt = dt
            for _ in 0..<10 { step() }
        }
        /// Counter-clockwise from above between two corners; `rise` lifts the far side.
        static func plate(_ m: inout MeshData, _ a: Vec3, _ b: Vec3, rise: Float = 0) {
            let s = UInt32(m.vertices.count), c = [a, Vec3(b.x, a.y, a.z), Vec3(b.x, a.y + rise, b.z), Vec3(a.x, a.y + rise, b.z)]
            let n = simd_cross(c[1] - c[0], c[2] - c[0]).unit
            for p in c { m.vertices.append(MeshBuilder.vertex(p, n, .init(Vec3(0.5, 0.5, 0.5), .stone))) }
            m.indices += [s, s + 1, s + 2, s, s + 2, s + 3]
        }
        var p: Player { world.player }
        var speed: Float { world.player.velocity.flat.length }
        func step(_ wish: Vec3 = .zero, _ tune: (inout InputState) -> Void = { _ in }) {
            var i = InputState(); steer(world, wish, &i); tune(&i); world.step(dt: dt, input: i)
        }
        func place(_ at: Vec3, yaw: Float = 0, speed: Float = 0) {
            if p.mount != nil { p.dismount(world) }
            p.teleport(to: at, yaw: yaw); world.camera.snap(behind: p); for _ in 0..<Int(0.7 / dt) { step() }
            step { $0.ridePressed = true }
            let f = yawForward(yaw)
            while p.mount != nil, self.speed < speed - 0.2 { step(f) }
        }
    }
    static func steer(_ w: World, _ dir: Vec3, _ i: inout InputState) { let y = w.camera.yaw; i.move = Vec2(simd_dot(dir, yawRight(y)), simd_dot(dir, yawForward(y))) }

    // MARK: Numbers

    static func numbers() {
        for kind in RideKind.allCases {
            var rows: [[Float]] = [], f = Vec3(0, 0, -1)
            let feel = RideFeel.of(kind)
            for dt in rates {
                var row: [Float] = []
                let t = Track(kind, dt: dt) { m in
                    for (i, s) in [Float(0.3), 0.45, 0.6, 0.75, 0.9].enumerated() { let x = 230 + Float(i) * 20; Track.plate(&m, Vec3(x, 0, 60), Vec3(x + 16, 0, 0)); Track.plate(&m, Vec3(x, 0, 0), Vec3(x + 16, 0, -40), rise: 40 * s) }
                    Track.plate(&m, Vec3(400, 60, 100), Vec3(440, 0, -100), rise: -60)                    // downhill at 0.3
                    Track.plate(&m, Vec3(500, 12, 100), Vec3(540, 0, 0)); Track.plate(&m, Vec3(500, 0, 0), Vec3(540, 0, -300))   // a cliff of 12 m
                }
                // Start, cruise, stop.
                t.place(.zero); check(t.p.mount?.kind == kind, "\(kind) mounts at \(dt)")
                var c: Float = 0; while t.speed < 11, c < 5 { t.step(f); c += dt }; row.append(c)
                for _ in 0..<Int(3 / dt) { t.step(f) }; row.append(t.speed)
                var z = t.p.position; c = 0; while t.speed > 4, c < 5 { t.step(-f); c += dt }; row.append((t.p.position - z).length)
                // Boost.
                t.place(.zero, speed: feel.cruise); z = t.p.position; t.step(f) { $0.dashPressed = true }; var top: Float = 0; c = 0
                while c < 1.2 { t.step(f); top = max(top, t.speed); c += dt }; row.append(top)
                // Tightest circle at cruising speed, and what sideways room a right angle needs.
                t.place(Vec3(0, 0, -100), speed: feel.cruise); var turned: Float = 0, h = t.p.mount!.heading, go: Float = 0; c = 0
                while c < 2.5 { t.step(yawForward(t.p.mount!.heading + 1.1)); let q = t.p.mount!.heading; if c > 0.7 { turned += wrapAngle(q - h); go += t.speed * dt }; h = q; c += dt }
                row.append(go / max(turned, 0.01))
                t.place(Vec3(0, 0, 40), speed: feel.cruise); z = t.p.position; let left = Vec3(-1, 0, 0); c = 0
                while abs(wrapAngle(yawOf(t.p.velocity) - .pi / 2)) > 0.15, c < 5 { t.step(left); c += dt }; row.append((t.p.position - z).flat.length)
                // Hops: a tap at cruising speed, held, boosted, charged.
                func hop(_ held: Float, boost: Bool = false, glide: Bool = true, from: Vec3 = Vec3(0, 0, 40)) -> (long: Float, high: Float) {
                    t.place(from, speed: feel.cruise)
                    if boost { t.step(f) { $0.dashPressed = true }; for _ in 0..<Int(0.35 / dt) { t.step(f) } }
                    t.step(f) { $0.jumpPressed = true; $0.jumpHeld = true }; var a: Float = 0
                    while a < held { t.step(f) { $0.jumpHeld = true }; a += dt }
                    if kind == .hoverboard { t.step(f) }
                    let s = t.p.position; var top: Float = 0, n = 0
                    while !t.p.grounded, n < 4000 { t.step(f) { $0.jumpHeld = glide }; top = max(top, t.p.position.y - s.y); n += 1 }
                    return ((t.p.position - s).flat.length, top)
                }
                let tap = hop(0, glide: false), full = hop(kind == .hoverboard ? 0.6 : 0), fast = hop(kind == .hoverboard ? 0.6 : 0, boost: true); row += [tap.long, full.long, full.high, fast.long]
                // From a cliff of 12 m without a hop.
                t.place(Vec3(520, 12, 60), speed: feel.cruise); while t.p.grounded { t.step(f) }
                z = t.p.position; while !t.p.grounded { t.step(f) { $0.jumpHeld = true } }; row.append((t.p.position - z).flat.length)
                // Slopes.
                var steep: Float = 0
                for (i, s) in [Float(0.3), 0.45, 0.6, 0.75, 0.9].enumerated() { t.place(Vec3(238 + Float(i) * 20, 0, 30), speed: 5); c = 0; while c < 9, t.p.position.z > -34 { t.step(f); c += dt }; if t.p.position.y > 32 * s, t.p.mount != nil { steep = s } }
                row.append(steep)
                t.place(Vec3(420, 57, 90)); top = 0; while t.p.position.z > -90, t.p.mount != nil { t.step(f); top = max(top, t.speed) }; row.append(top)
                rows.append(row)
            }
            let names = ["0-11 m/s s", "cruise m/s", "brake m", "boost m/s", "radius m", "corner m", "tap hop m", "full hop m", "hop height m", "boosted hop m", "12 m drop m", "slope up", "downhill m/s"]
            print("\(kind) at 30, 60 and 120 Hz")
            for (i, n) in names.enumerated() {
                let v = rows.map { $0[i] }; print(String(format: "  %-14@ %6.2f %6.2f %6.2f", n as NSString, v[0], v[1], v[2]))
                check(v.max()! - v.min()! < max(v[1] * 0.10, 0.25), "\(kind) \(n) depends on the frame rate: \(v)")
            }
        }
    }
    // MARK: The real level

    private static let level = LevelData.build()
    private static func rider(_ p0: Progress = Progress()) -> World {
        var l = level; l.enemies.removeAll { $0.kind != .boss }
        var p = p0; p.rides = Set(RideKind.allCases); p.rideLesson = 3; p.litLanterns.formUnion([0, 1, 2]); p.beatenGuardians = Set(Guardian.allCases); p.scenes = Set(CutsceneID.allCases.map(\.rawValue))
        return World(level: l, progress: p)
    }
    private static func put(_ w: World, _ at: Vec3, yaw: Float = 0) {
        if w.player.mount != nil { w.player.dismount(w) }
        w.player.teleport(to: at, yaw: yaw); w.camera.snap(behind: w.player); for _ in 0..<45 { w.step(dt: 1 / 60, input: InputState()) }
    }
    private static func press(_ w: World, _ tune: (inout InputState) -> Void = { $0.ridePressed = true }) { var i = InputState(); tune(&i); w.step(dt: 1 / 60, input: i) }

    /// Every road both ways, at every frame rate, and getting on and off at every step of the route.
    static func route() {
        for (n, r) in level.rides.roads.enumerated() { for back in [false, true] {
            let line = back ? Array(r.line.reversed()) : r.line, start = line[2], yaw = yawOf(line[4] - line[2]); var times: [Float] = []
            for dt in rates {
                let w = rider(); put(w, start, yaw: yaw); press(w)
                var t: Float = 0, k = 4, wide: Float = 0, off = 0
                while k < line.count - 2, t < 60 {
                    let p = w.player.position; while k < line.count - 2, (line[k] - p).flat.length < 7 { k += 1 }
                    var i = InputState(); steer(w, (line[k] - p).flat.unit, &i); w.step(dt: dt, input: i); t += dt
                    if w.phase == .fallen { off += 1; while w.phase == .fallen { w.step(dt: dt, input: InputState()) } }
                    if let near = w.rides.index.road(at: w.player.position, reach: 9) { wide = max(wide, near.near.distance) }
                }
                times.append(t)
                check(k >= line.count - 2 && off == 0 && w.player.mount != nil, "road \(n)\(back ? " back" : "") at \(Int(1 / dt)) Hz: reached \(k) of \(line.count), \(off) falls")
                check(wide < r.width * 0.5 + 0.6, "road \(n)\(back ? " back" : "") at \(Int(1 / dt)) Hz: \(wide) m from the middle of \(r.width) m")
            }
            print(String(format: "road %d %@ %.0f m: %.1f, %.1f, %.1f s at 30, 60, 120 Hz, %.1f m/s", n, back ? "back" : "out ", r.length, times[0], times[1], times[2], r.length / times[1]))
            check(times.max()! - times.min()! < times[1] * 0.06, "road \(n) takes as long at every frame rate: \(times)")
        } }
        let w = rider(); var on = 0, no = 0
        for (i, node) in level.path.enumerated() {
            switch node.move { case .ride, .waitFor: continue; default: break }
            put(w, node.position + Vec3(0, 0.05, 0)); let quiet = w.rides.isQuiet(w.player.position, w)
            press(w)
            if w.player.mount == nil { no += 1; check(quiet || !w.rides.canCall(w), "node \(i): the ride does not come"); continue }
            on += 1; check(!quiet, "node \(i): rides where it should be quiet")
            for _ in 0..<20 { press(w) { _ in } }
            press(w); var wait = 0; while w.player.mount != nil, wait < 24 { press(w) { _ in }; wait += 1 }
            check(w.player.mount == nil && w.phase == .playing && (w.player.position - node.position).length < 2.5, "node \(i): steps off within 0.4 s (\(wait) steps, \((w.player.position - node.position).length) m away)")
        }
        print("route: rides from \(on) steps, on foot at \(no) ladders, arenas and doorsteps"); check(on > no, "most of the route can be ridden")
    }

    // MARK: Rules

    static func rules() {
        let road = level.rides.roads[0], start = road.line[20], yaw = yawOf(road.line[22] - road.line[20])
        do { // over the edge
            let w = rider(); put(w, start, yaw: yaw); press(w); let health = w.player.health, side = yawRight(yaw); for _ in 0..<40 { press(w) { steer(w, yawForward(yaw), &$0) } }
            var fell = false, t: Float = 0
            while t < 8, !fell { press(w) { steer(w, side, &$0) }; t += 1 / 60; fell = w.phase == .fallen }
            check(fell, "rides off the edge when steered over it"); t = 0
            while w.phase == .fallen, t < 5 { press(w) { _ in }; t += 1 / 60 }
            check(t < 0.7 && w.player.mount != nil && w.player.health == health, "a fall costs no health and ends on the ride (\(t) s)")
            for _ in 0..<60 { press(w) { _ in } }; check(w.phase == .playing && w.player.grounded && w.rides.index.road(at: w.player.position, reach: 3) != nil, "back on the road")
        }
        do { // struck while riding
            let w = rider(); put(w, start, yaw: yaw); press(w); for _ in 0..<60 { press(w) { steer(w, yawForward(yaw), &$0) } }
            let h = w.player.health, v = w.player.velocity.length; w.player.takeDamage(1, from: w.player.position + yawForward(yaw), world: w)
            check(w.player.health == h && w.player.mount != nil && w.player.velocity.length < v * 0.8, "a blow costs speed, not health")
        }
        do { // a scene takes the rider off, and leaves nothing behind
            let w = rider(); w.progress.scenes.remove(CutsceneID.allCases[0].rawValue); w.cutscenes.enabled = true; put(w, start, yaw: yaw); w.skipCutscene(); press(w); w.progress.scenes.remove(CutsceneID.allCases[0].rawValue)
            check(w.player.mount != nil, "rides before the scene"); w.cutscenes.play(CutsceneID.allCases[0], world: w); press(w) { _ in }
            check(w.cutscenes.isPlaying && w.player.mount == nil, "a scene is watched on foot"); press(w); check(w.player.mount == nil, "nobody mounts in a scene")
            w.skipCutscene(); for _ in 0..<30 { press(w) { _ in } }; press(w); check(w.player.mount != nil, "and rides on afterwards")
        }
        do { // the last fight
            let w = rider(); w.progress.checkpoint = 30; put(w, Anchor.hearthCenter + Vec3(0, 0.1, 8)); for _ in 0..<240 { w.skipCutscene(); press(w) { _ in } }
            check(w.enemies.bossStatus != nil, "the Snuffer is awake"); press(w); check(w.player.mount == nil && w.rides.status(w)?.usable == false, "no riding in the last fight")
        }
        do { // a guardian that is awake
            var p = Progress(); p.litLanterns = [0]; let l = level
            let w = World(level: l, progress: { p.rides = [.bike]; p.scenes = Set(CutsceneID.allCases.map(\.rawValue)); return p }()); put(w, road.line[road.line.count - 14], yaw: 0); press(w)
            check(w.player.mount != nil, "rides towards the gate"); var t: Float = 0
            while w.player.mount != nil, t < 6 { let to = Anchor.gate(0) - w.player.position; press(w) { steer(w, to.flat.unit, &$0) }; t += 1 / 60 }
            check(w.player.mount == nil && (w.player.position - Anchor.gate(0)).flat.length > 10, "steps off before the arena, \((w.player.position - Anchor.gate(0)).flat.length) m from the gate")
        }
        do { // defeat
            let w = rider(); put(w, start, yaw: yaw); press(w); w.player.health = 0; for _ in 0..<200 { press(w) { _ in } }
            check(w.phase == .playing && w.player.health > 0 && w.player.mount == nil, "defeat ends at the lamp post, on foot")
        }
        do { // the border between two worlds
            for owned in [true, false] {
                let w = rider(); if !owned { w.progress.rides = [.bike] }
                put(w, Anchor.meadowToGrotto + Vec3(0, 0.1, 1), yaw: 0); press(w); var t: Float = 0
                while t < 3, w.regionIndex(at: w.player.position) == 0 { press(w) { steer(w, Vec3(0, 0, -1), &$0) }; t += 1 / 60 }
                for _ in 0..<3 { press(w) { _ in } }
                check(w.player.mount?.kind == (owned ? .hoverboard : nil), "over the border: \(String(describing: w.player.mount?.kind)), owns the board \(owned)")
            }
        }
        do { // gifts
            for s in level.rides.stands where s.gift {
                let w = rider(); w.progress.rides = []; put(w, s.position + Vec3(1.8, 0.4, 0.6)); check(w.progress.rides == [s.kind], "the \(s.kind) is given at its stand: \(w.progress.rides)")
            }
        }
        // Rails, water, wind, tricks and goals, on the plate.
        for dt in rates {
            var m = RideMap(); m.rails = [RideRail(line: [Vec3(0, 1.2, -40), Vec3(0, 3, -70), Vec3(8, 3, -100)])]; m.goals = [StuntGoal(id: 950, kind: .ring(yaw: 0, radius: 1.8), position: Vec3(100, 1.8, -20)), StuntGoal(id: 951, kind: .land(radius: 6), position: Vec3(100, 0, -28))]
            m.trials = [RideTrial(id: 980, name: "Lap", gates: [Vec3(-100, 0, 0), Vec3(-100, 0, -40), Vec3(-100, 0, -80)], par: 20)]
            let t = Track(.hoverboard, dt: dt, rides: m), f = Vec3(0, 0, -1)
            t.place(Vec3(0, 0, 20), speed: 15); while t.p.position.z > -34 { t.step(f) }
            var c: Float = 0; while c < 0.5 { t.step(f) { $0.jumpPressed = c == 0; $0.jumpHeld = true }; c += dt }
            var caught = false, high: Float = 0; c = 0; while c < 6, t.p.mount != nil { t.step(f); c += dt; if t.p.mount?.rail != nil { caught = true; high = max(high, t.p.position.y) } else if caught { break } }
            check(caught && high > 2.9 && t.p.position.z < -96, "locks onto a rail and rides it to its end at \(Int(1 / dt)) Hz (caught \(caught), height \(high), z \(t.p.position.z))")
            t.place(Vec3(-100, 0, 20), speed: 14); while t.p.position.z > -84, t.p.mount != nil { t.step(f) }
            check(t.world.progress.trials[980].map { $0 > 4 && $0 < 7 } ?? false && t.world.progress.collected.contains(980), "a trial is timed and paid: \(String(describing: t.world.progress.trials))")
            let b = Track(.bike, dt: dt, rides: m); b.place(Vec3(100, 0, 20), speed: 14); while b.p.position.z > -16 { b.step(f) }
            b.step(f) { $0.jumpPressed = true; $0.jumpHeld = true }; c = 0; var spun = false
            repeat { b.step(f) { $0.jumpHeld = true; if c > 0.25, !spun { $0.jumpPressed = true; spun = true } }; c += dt } while !b.p.grounded && c < 3
            check(b.world.progress.collected.isSuperset(of: [950, 951]), "through the hoop and onto the mark: \(b.world.progress.collected)"); check(b.p.mount?.tricks == 1 && b.p.mount!.boosting > 0, "a trick pays with a push")
        }
        do { // water and wind
            var m = RideMap(); m.water = [RideArea(line: [Vec3(0, -3, -400), Vec3(0, -3, -500)], radius: 30, level: -1)]
            for k in [RideKind.hoverboard, .bike] {
                let t = Track(k, dt: 1 / 60, rides: m), f = Vec3(0, 0, -1); t.place(Vec3(0, 0, -340), speed: 14); var c: Float = 0, wet = false
                while c < 7, t.world.phase == .playing { t.step(f); c += 1 / 60; wet = wet || t.p.mount?.onWater == true }
                check(wet == (k == .hoverboard), "the \(k) \(wet ? "crosses" : "does not cross") water")
            }
            m = RideMap(); m.wind = [RideArea(line: [Vec3(0, 0, 50), Vec3(0, 0, -300)], radius: 8, speed: 8)]
            let t = Track(.skiff, dt: 1 / 60, rides: m); t.place(Vec3(0, 0, 40), speed: 14); for _ in 0..<150 { t.step(Vec3(0, 0, -1)) }
            check(t.speed > 21, "the wind carries the skiff (\(t.speed) m/s)")
        }
    }

    // MARK: Guide

    /// The long way offers the ride, three short lessons follow, and the lights spread out for a rider.
    static func guide() {
        var p = Progress(); p.rides = [.bike]; p.scenes = Set(CutsceneID.allCases.map(\.rawValue)); p.litLanterns = [0]; p.beatenGuardians = [.meadow]
        var l = level; l.enemies = []
        let w = World(level: l, progress: p), g = Guide(level: l), road = level.rides.roads[0]; put(w, road.line[8], yaw: yawOf(road.line[10] - road.line[8]))
        func look() -> String { g.update(world: w, dt: 0.25); return g.step?.title ?? "nothing" }
        check(look() == "Hop on the bike" && g.step?.target != nil, "a long way offers the bike: \(look()), \(g.distance) m"); let near = g.trail.count > 1 ? simd_distance(g.trail[0], g.trail[1]) : 0
        press(w); check(look() == "Ride along", "first lesson: \(look())")
        var k = 9
        func on(_ frames: Int, _ tune: (inout InputState) -> Void = { _ in }) { for i in 0..<frames { while k < road.line.count - 3, (road.line[k] - w.player.position).flat.length < 7 { k += 1 }; press(w) { steer(w, (road.line[k] - w.player.position).flat.unit, &$0); if i == 0 { tune(&$0) } } } }
        on(70); check(look() == "Hop", "second lesson: \(look())")
        on(50) { $0.jumpPressed = true; $0.jumpHeld = true }; check(look() == "Boost", "third lesson: \(look())")
        on(100); on(20) { $0.dashPressed = true }; check(w.progress.rideLesson == 3 && look() == "Go through the gate", "and back to the road: \(look())")
        let far = g.trail.count > 1 ? simd_distance(g.trail[0], g.trail[1]) : 0
        check(far > near * 1.7, "lights \(near) m apart on foot, \(far) m on the bike")
    }

    // MARK: Saves

    static func saves() {
        var p = Progress(); p.rides = [.bike, .skiff]; p.trials = [980: 21.5]; p.rideLesson = 2
        if let d = try? JSONEncoder().encode(p), let q = try? JSONDecoder().decode(Progress.self, from: d) { check(q.rides == p.rides && q.trials == p.trials && q.rideLesson == 2, "rides, times and the lesson are saved") } else { check(false, "progress can be saved") }
        let firsts = level.checkpoints.reduce(into: [Int: Int]()) { if $0[$1.region] == nil { $0[$1.region] = $1.index } }.sorted { $0.key < $1.key }
        for (region, cp) in firsts {
            var old = Progress(); old.checkpoint = cp; let w = World(level: level, progress: old)
            check(w.progress.rides.isSuperset(of: RideKind.allCases.filter { $0.rawValue < region }) && w.progress.rides.allSatisfy { $0.rawValue <= region }, "a journey from before the rides, now in world \(region), owns \(w.progress.rides.map(\.name).sorted())")
        }
        for cp in level.checkpoints { var old = Progress(); old.checkpoint = cp.index; print("  lamp post \(cp.index) in world \(cp.region) owns", World(level: level, progress: old).progress.rides.map(\.rawValue).sorted()) }
        let w = rider(); put(w, level.rides.roads[0].line[20]); press(w); check(w.player.mount != nil, "rides before saving")
        let again = World(level: level, progress: w.progress); check(again.player.mount == nil && again.progress.rides == w.progress.rides, "a journey is taken up on foot with every ride")
    }
}
