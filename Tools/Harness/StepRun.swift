import Foundation
import simd

/// `harness steps`: plays the route the way `bot` does, and the Snuffer the way `fight boss` does,
/// three times on the same seed. A frame counts only at its fastest of the three, so a hiccup that
/// belongs to some other program on this Mac is not treated as the game's.
enum StepRun {
    private static let runs = 3
    private static let bossNames = ["Keeper of the Wood Gate", "The Voice of a Thousand Loudspeakers", "The Kite That Lost Its String", "The Snuffer"]
    private static let guardActs = ["asleep", "intro", "think", "marks", "volley", "stomp", "summon", "gale", "open", "closing", "shift", "freeing", "free"]
    private static let snufferActs = ["dormant", "intro", "think", "slam", "sweep", "volley", "summon", "inhale", "toll", "exposed", "closing", "shift", "dying", "gone"]
    private static let porch = Anchor.hearthCenter + Vec3(0, -4, 48.4)

    static func run() {
        let rec = Recorder()
        World.sceneMeter = { _, ns in rec.sceneNs = ns }
        World.stepMeter = { world, ns in
            rec.sceneNs = 0
            let scene = world.buildScene()
            rec.add(world, step: ns, scene: rec.sceneNs, instances: scene.instances.count, sprites: scene.particles.count, lamps: scene.lights.count)
        }
        defer { World.stepMeter = nil; World.sceneMeter = nil }
        let began = ContinuousClock.now
        for pass in 0..<runs {
            rec.begin(.route, pass: pass)
            let t = ContinuousClock.now
            let r = RouteBot.run()
            print(String(format: "route %d/%d  %.0f s sim, %.1f s wall, %d frames, failures %d", pass + 1, runs, r.seconds, seconds(t), rec.cursor, r.failures.count))
            rec.finish()
        }
        for pass in 0..<runs {
            rec.begin(.snuffer, pass: pass)
            let t = ContinuousClock.now
            let w = hearth(), pilot = FightPilot(w, seed: 1, skill: .expert)
            let from = w.level.path.firstIndex { simd_distance($0.position, porch) < 0.5 } ?? 0
            _ = pilot.playRoute(from: from)
            let fought = pilot.beatBoss()
            let lit = pilot.lightLast()
            print(String(format: "snuffer %d/%d  fought %.0f s, lantern %@, %.1f s wall, %d frames", pass + 1, runs, fought, lit ? "lit" : "dark", seconds(t), rec.cursor))
            rec.finish()
        }
        print(String(format: "three runs in %.1f s wall. A step is its fastest of the three.", seconds(began)))
        if let n = rec.note { print(n) }
        for (name, n) in zip(["route", "snuffer"], [rec.routeLengths, rec.snufferLengths]) where Set(n).count > 1 { print("\(name) frame counts differ: \(n). Only frames present in every run are counted.") }
        print("")
        report("world", rec.route, world: true)
        report("boss", rec.route, world: false)
        report("boss", rec.snuffer, world: false)
        worst(rec)
    }

    /// Same porch the fight bot starts from, with the same satchel.
    private static func hearth() -> World {
        var g = Progress()
        g.tools = Set(ToolKind.allCases); g.activeTool = .emberToss; g.litLanterns = [0, 1, 2]; g.beatenGuardians = Set(Guardian.allCases); g.maxHealth = 6
        let w = World(level: LevelData.build(), progress: g), path = w.level.path
        let n = path.firstIndex { simd_distance($0.position, porch) < 0.5 } ?? max(path.count - 8, 0)
        w.player.teleport(to: path[n].position, yaw: 0); w.camera.snap(behind: w.player)
        return w
    }

    private static func seconds(_ t: ContinuousClock.Instant) -> Double { let d = ContinuousClock.now - t; return Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18 }

    private static func report(_ kind: String, _ frames: [Frame], world: Bool) {
        let names: [Int: String]
        if world {
            var s: [Int: String] = [:]
            for f in frames where f.hits == runs { s[Int(f.region)] = f.regionName }
            names = s
        } else {
            var s: [Int: String] = [:]
            for f in frames where f.hits == runs && f.boss >= 0 { s[Int(f.boss)] = bossNames[Int(f.boss)] }
            names = s
        }
        for key in names.keys.sorted() {
            let rows = frames.filter { $0.hits == runs && (world ? Int($0.region) == key : Int($0.boss) == key) }
            guard !rows.isEmpty else { continue }
            line(names[key] ?? "\(key)", rows)
        }
    }

    private static func line(_ name: String, _ rows: [Frame]) {
        func column(_ value: (Frame) -> UInt64) -> (median: Double, p99: Double, worst: Double, at: Frame) {
            var best = rows[0], top = value(rows[0])
            var xs = [Double](); xs.reserveCapacity(rows.count)
            for f in rows {
                let v = value(f); xs.append(Double(v) / 1e6)
                if v > top { top = v; best = f }
            }
            xs.sort()
            return (rank(xs, 0.5), rank(xs, 0.99), xs.last ?? 0, best)
        }
        let both = column { $0.both }, update = column { $0.step }, scene = column { $0.scene }
        print(String(format: "%-36@ n=%-6d step median %6.3f  p99 %6.3f  worst %6.3f ms", name as NSString, rows.count, both.median, both.p99, both.worst))
        print(String(format: "  update median %6.3f  p99 %6.3f  worst %6.3f ms   %@", update.median, update.p99, update.worst, place(update.at) as NSString))
        print(String(format: "  scene  median %6.3f  p99 %6.3f  worst %6.3f ms   %@", scene.median, scene.p99, scene.worst, place(scene.at) as NSString))
        print(String(format: "  worst step %@  update %.3f  scene %.3f", place(both.at) as NSString, Double(both.at.stepBoth) / 1e6, Double(both.at.sceneBoth) / 1e6))
    }

    /// Nearest rank. `p` is 0...1.
    private static func rank(_ sorted: [Double], _ p: Double) -> Double {
        guard !sorted.isEmpty else { return 0 }
        let i = min(sorted.count - 1, max(0, Int((Double(sorted.count) * p).rounded(.up)) - 1))
        return sorted[i]
    }

    private static func place(_ f: Frame) -> String {
        String(format: "%.1f %.1f %.1f  t=%.2fs  %@", f.x, f.y, f.z, f.t, going(f) as NSString)
    }

    private static func going(_ f: Frame) -> String {
        var bits: [String] = []
        switch f.phase { case 1: bits.append("fallen"); case 2: bits.append("victory"); default: bits.append("playing") }
        if f.flags & 1 != 0 { bits.append("cutscene") }
        if f.flags & 2 != 0 { bits.append("hit-stop") }
        if f.flags & 4 != 0 { bits.append("riding \(f.ride)") }
        if f.flags & 8 != 0 { bits.append("dashing") }
        if f.move != 0 { bits.append(moveName(f.move)) }
        if f.boss >= 0 { bits.append("\(bossNames[Int(f.boss)]) \(f.boss == 3 ? (snufferActs.indices.contains(Int(f.act)) ? snufferActs[Int(f.act)] : "?") : (guardActs.indices.contains(Int(f.act)) ? guardActs[Int(f.act)] : "?"))") }
        switch f.cause {
        case 1: bits.append("footfall")
        case 2: bits.append("attack")
        case 3: bits.append("hurt")
        case 4: bits.append("banner")
        case 5: bits.append("checkpoint")
        default: break
        }
        if f.regionEntered { bits.append("entered \(f.regionName)") }
        if f.near > 0 { bits.append("\(f.near) gloams within 30 m") }
        bits.append("\(f.instances) instances \(f.sprites) sprites \(f.lamps) lamps")
        return bits.joined(separator: ", ")
    }

    private static func moveName(_ m: Int8) -> String {
        switch m {
        case 1: "chain"; case 2: "launcher"; case 3: "big spin"; case 4: "aerial"; case 5: "slam"; case 6: "dash strike"; case 7: "counter"; case 8: "riposte"; case 9: "flare"; default: "move \(m)"
        }
    }

    /// The slowest frames that were slow every run, so the cause is visible without another pass.
    private static func worst(_ rec: Recorder) {
        let all = (rec.route + rec.snuffer).filter { $0.hits == runs }
        let top = all.sorted { $0.both > $1.both }.prefix(12)
        guard let first = top.first, Double(first.both) / 1e6 >= 0.25 else { print("no repeatable step at or over 0.25 ms"); return }
        print("slowest repeatable steps (fastest of the three runs):")
        for f in top where Double(f.both) / 1e6 >= 0.25 {
            print(String(format: "  %6.3f ms  %-14@  %@", Double(f.both) / 1e6, f.regionName as NSString, place(f) as NSString))
        }
    }

    private enum Tape { case route, snuffer }

    private struct Frame {
        var step, scene, both, stepBoth, sceneBoth: UInt64
        var hits: Int
        var x, y, z, t: Float
        var region: Int8
        var regionName: String
        var boss: Int8
        var act: Int8
        var move: Int8
        var ride: String
        var phase: Int8
        var flags: UInt8
        var cause: UInt8
        var regionEntered: Bool
        var near: Int
        var instances, sprites, lamps: Int
    }

    private final class Recorder {
        var sceneNs: UInt64 = 0
        var route: [Frame] = [], snuffer: [Frame] = []
        var routeLengths: [Int] = [], snufferLengths: [Int] = []
        var note: String?
        private var tape = Tape.route
        private var pass = 0
        private(set) var cursor = 0
        private var seenRegion = false, lastRegion = -1

        func begin(_ tape: Tape, pass: Int) { self.tape = tape; self.pass = pass; cursor = 0; seenRegion = false; lastRegion = -1 }
        func finish() {
            if tape == .route { routeLengths.append(cursor) } else { snufferLengths.append(cursor) }
        }

        func add(_ w: World, step: UInt64, scene: UInt64, instances: Int, sprites: Int, lamps: Int) {
            if note == nil {
                let l = w.level
                note = "level on the route: objects \(l.objects.count), paved \(l.paved.count), pickups \(l.pickups.count), lights \(l.lights.count), props \(l.props.count), enemies kept \(l.enemies.count), regions \(l.regions.count)"
            }
            let both = step &+ scene
            func keep(_ list: inout [Frame]) {
                if pass == 0 { list.append(make(w, step: step, scene: scene, both: both, instances: instances, sprites: sprites, lamps: lamps)) }
                else if cursor < list.count {
                    if step < list[cursor].step { list[cursor].step = step }
                    if scene < list[cursor].scene { list[cursor].scene = scene }
                    if both < list[cursor].both { list[cursor].both = both; list[cursor].stepBoth = step; list[cursor].sceneBoth = scene }
                    list[cursor].hits += 1
                }
            }
            if tape == .route { keep(&route) } else { keep(&snuffer) }
            cursor += 1
        }

        private func make(_ w: World, step: UInt64, scene: UInt64, both: UInt64, instances: Int, sprites: Int, lamps: Int) -> Frame {
            let p = w.player.position
            var boss: Int8 = -1, act: Int8 = 0
            if let g = w.enemies.guardian { boss = Int8(g.who.rawValue); act = Self.guardAct(g.act) }
            else if let b = w.enemies.boss, b.status != nil { boss = 3; act = Self.snufferAct(b.act) }
            var flags: UInt8 = 0
            if w.cutscene != nil { flags |= 1 }
            if w.hitStop > 0 { flags |= 2 }
            if w.player.mount != nil { flags |= 4 }
            if w.player.isDashing { flags |= 8 }
            var cause: UInt8 = 0
            for e in w.events {
                switch e {
                case .checkpoint: cause = max(cause, 5)
                case .banner: cause = max(cause, 4)
                case .playerHurt: cause = max(cause, 3)
                case .sound(let c, _):
                    switch c {
                    case .swing, .spin, .hitEnemy, .stomp, .explosion, .bossSlam, .bossHurt, .bossRoar: cause = max(cause, 2)
                    case .footstep, .stepGrass, .stepWood, .stepStone, .stepSnow, .land, .landWood, .landStone, .landSnow: if cause < 2 { cause = 1 }
                    default: break
                    }
                default: break
                }
            }
            let entered = seenRegion && w.region != lastRegion
            seenRegion = true; lastRegion = w.region
            var near = 0
            let hero = w.player.position
            for e in w.enemies.enemies where e.alive && simd_distance_squared(e.position, hero) < 900 { near += 1 }
            let name = w.level.regions.indices.contains(w.region) ? w.level.regions[w.region].name : "nowhere"
            return Frame(step: step, scene: scene, both: both, stepBoth: step, sceneBoth: scene, hits: 1, x: p.x, y: p.y, z: p.z, t: w.time, region: Int8(w.region), regionName: name, boss: boss, act: act, move: Self.move(w.player.action.move), ride: w.player.mount.map { "\($0.kind)" } ?? "", phase: Self.phase(w.phase), flags: flags, cause: cause, regionEntered: entered, near: near, instances: instances, sprites: sprites, lamps: lamps)
        }

        private static func phase(_ p: World.Phase) -> Int8 { switch p { case .playing: 0; case .fallen: 1; case .victory: 2 } }
        private static func move(_ m: PlayerAction.Move) -> Int8 {
            switch m {
            case .none: 0; case .chain: 1; case .launcher: 2; case .bigSpin: 3; case .aerial: 4; case .slam: 5; case .throughStrike: 6; case .counter: 7; case .riposte: 8; case .flare: 9
            }
        }
        private static func guardAct(_ a: GateGuardian.Act) -> Int8 {
            switch a {
            case .asleep: 0; case .intro: 1; case .think: 2; case .marks: 3; case .volley: 4; case .stomp: 5; case .summon: 6; case .gale: 7; case .open: 8; case .closing: 9; case .shift: 10; case .freeing: 11; case .free: 12
            }
        }
        private static func snufferAct(_ a: BossSnuffer.Act) -> Int8 {
            switch a {
            case .dormant: 0; case .intro: 1; case .think: 2; case .slam: 3; case .sweep: 4; case .volley: 5; case .summon: 6; case .inhale: 7; case .toll: 8; case .exposed: 9; case .closing: 10; case .shift: 11; case .dying: 12; case .gone: 13
            }
        }
    }
}
