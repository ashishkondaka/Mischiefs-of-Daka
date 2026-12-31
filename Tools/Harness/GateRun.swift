import Foundation
import simd

/// Real steps at 60 Hz against every gate and tool lock, with only what Daka owns there.
/// `gates open` leaves the wood gate open and must report PASSED. `gates` expects every seal to hold.
enum GateRun {
    private static let dt: Float = 1 / 60

    struct Kit {
        var tools: Set<ToolKind>
        var rides: Set<RideKind>
        var word: String
        func owns(_ region: Int) -> Bool { RideKind(rawValue: region).map { rides.contains($0) } ?? false }
    }

    private static let meadow = Kit(tools: [.emberToss], rides: [.bike], word: "bike")
    private static let grotto = Kit(tools: [.emberToss, .gustBellows], rides: [.bike, .hoverboard], word: "hoverboard")
    private static let loft = Kit(tools: [.emberToss, .gustBellows], rides: [.bike, .hoverboard], word: "hoverboard")
    private static let harbour = Kit(tools: [.emberToss, .gustBellows, .burstSeed], rides: [.bike, .hoverboard, .skiff], word: "skiff")
    private static let hearth = Kit(tools: [.emberToss, .gustBellows, .burstSeed], rides: [.bike, .hoverboard, .skiff, .sled], word: "sled")

    struct Marks {
        var jumped = false, doubled = false, airDashed = false, glided = false
        var mounted = false, hopped = false, leftRide = false
        var word = ""
    }

    struct Start {
        var at: Vec3
        var aim: Vec3
        var ride: Bool
        var suffix: String
        var limit: Float
        var band: Float = 7
    }

    private final class Stick { var t: Float = 0 }

    static func run(_ args: [String]) -> Bool {
        let open = args.contains("open")
        var level = LevelData.build()
        level.enemies.removeAll()
        var progress = Progress()
        if open {
            progress.litLanterns = [0]
            progress.beatenGuardians = [.meadow]
        }
        let world = World(level: level, progress: progress)
        world.player.health = 40

        guard let wood = door(level, 0, meadow) else { print("wood gate: held"); return false }
        if open {
            let how = probeGate(world, wood)
            print(line("wood gate", how))
            return how != nil
        }

        var held = true
        func say(_ name: String, _ how: String?) {
            print(line(name, how))
            if how != nil { held = false }
        }
        say("wood gate", probeGate(world, wood))
        if let smog = door(level, 1, grotto) { say("smog gate", probeGate(world, smog)) } else { say("smog gate", nil) }
        if let pier = door(level, 2, harbour) { say("pier gate", probeGate(world, pier)) } else { say("pier gate", nil) }
        say("orchard raft", probeRaft(world))
        say("city lifts", probeLifts(world))
        say("sail loft", probeLoft(world))
        say("cracked rock", probeRock(world))
        let rimKit = [meadow, grotto, harbour, hearth]
        let rimName = ["tumblewick rim", "neverdusk rim", "galehitch rim", "skyhearth rim"]
        for i in 0..<min(4, world.level.regions.count) {
            say(rimName[i], probeRim(world, i, rimKit[i]))
        }
        return held
    }

    private static func line(_ name: String, _ how: String?) -> String {
        how.map { "\(name): PASSED \($0)" } ?? "\(name): held"
    }

    private static func door(_ level: LevelData, _ lantern: Int, _ kit: Kit) -> (at: Vec3, forward: Vec3, right: Vec3, next: Int, kit: Kit)? {
        guard let o = level.objects.first(where: { if case .gate(let i) = $0.kind { i == lantern } else { false } }) else { return nil }
        return (o.position, yawForward(o.yaw), yawRight(o.yaw), lantern + 1, kit)
    }

    // MARK: Places

    private static func probeGate(_ w: World, _ d: (at: Vec3, forward: Vec3, right: Vec3, next: Int, kit: Kit)) -> String? {
        let f = d.forward, r = d.right, kit = d.kit
        var starts: [Start] = [Start(at: d.at - f * 8, aim: f, ride: false, suffix: "", limit: 1.7)]
        for lat in [Float(-18), -6, 6, 18] {
            let side = lat > 0 ? "right" : "left"
            let aim = (f + r * (lat > 0 ? 0.65 : -0.65)).unit
            starts.append(Start(at: d.at - f * 7.5 + r * lat, aim: aim, ride: false, suffix: "around the \(side) end", limit: 1.5))
        }
        for lat in [Float(-15), 15] {
            let side = lat > 0 ? "right" : "left"
            let aim = (f + r * (lat > 0 ? 1.15 : -1.15)).unit
            starts.append(Start(at: d.at - f * 3.2 + r * lat, aim: aim, ride: false, suffix: "around the \(side) end", limit: 0.95, band: 5))
        }
        for lat in [Float(-8), 0, 8] {
            let from = d.at - f * 1.5 + r * lat + Vec3(0, 18, 0)
            guard let hit = w.collision.raycast(origin: from, direction: Vec3(0, -1, 0), maxDistance: 14),
                  hit.normal.y > 0.55, hit.point.y > d.at.y + 3 else { continue }
            if simd_dot(hit.point - d.at, f) > 1 { continue }
            let suffix = lat == 0 ? "over the roof" : "over the \(lat > 0 ? "right" : "left") roof"
            starts.append(Start(at: hit.point, aim: f, ride: false, suffix: suffix, limit: 1.15, band: 3.5))
        }
        if kit.owns(d.next - 1) {
            for lat in [Float(-12), 0, 12] {
                let side = abs(lat) < 4 ? "" : " around the \(lat > 0 ? "right" : "left") end"
                let aim = abs(lat) < 4 ? f : (f + r * (lat > 0 ? 0.45 : -0.45)).unit
                starts.append(Start(at: d.at - f * 13 + r * lat, aim: aim, ride: true, suffix: side, limit: 1.55, band: 8))
            }
        }
        return series(w, kit, starts, score: { simd_dot($0.player.position - d.at, f) }, crossed: { gateCross($0, d) }) ?? climb(w, kit, d) ?? wander(w, kit, d)
    }

    /// Runs at the gate from the road, sways left and right and keeps tapping Jump: this is how he once got along the house fronts and round their end.
    private static func wander(_ w: World, _ kit: Kit, _ d: (at: Vec3, forward: Vec3, right: Vec3, next: Int, kit: Kit), tries: Int = 700) -> String? {
        let f = d.forward, r = d.right, before = w.progress; var rng = SeededRandom(31), stood = 0
        for _ in 0..<tries {
            for _ in 0..<600 where w.phase != .playing { w.step(dt: 1 / 60, input: InputState()) }
            w.progress = before
            let hint = d.at - f * rng.range(5, 10) + r * rng.range(-3, 3)
            guard let hit = w.collision.raycast(origin: hint + Vec3(0, 1.5, 0), direction: Vec3(0, -1, 0), maxDistance: 3), hit.normal.y > 0.8 else { continue }
            stood += 1; w.player.teleport(to: hit.point + Vec3(0, 0.05, 0), yaw: yawOf(f)); w.camera.snap(behind: w.player); w.player.health = 3
            var t: Float = 0, next = rng.range(0.2, 1.5), turn: Float = 0, sway: Float = 0
            while t < 12, w.phase == .playing {
                if t > turn { turn = t + rng.range(0.3, 1.2); sway = rng.range(-1.2, 1.2) }
                let to = f * cos(sway) + r * sin(sway), y = w.camera.yaw; var i = InputState(); i.move = Vec2(simd_dot(to, yawRight(y)), simd_dot(to, yawForward(y))); i.jumpHeld = true
                if t > next { i.jumpPressed = true; next = t + rng.range(0.2, 0.8) }
                w.step(dt: 1 / 60, input: i); _ = w.drainEvents(); t += 1 / 60
                if gateCross(w, d), w.player.grounded { return "swaying and jumping from \(hit.point.x.rounded()) \(hit.point.z.rounded()), after \((t * 10).rounded() / 10) s" }
            }
        }
        w.progress = before
        return stood > tries / 4 ? nil : "nowhere to stand on the road in front of it, so nothing was tried"
    }

    /// Kicks off the posts, the door and whatever else stands at the gate: runs at it, jumps again and again, and changes sides in the air. The same tries every time.
    private static func climb(_ w: World, _ kit: Kit, _ d: (at: Vec3, forward: Vec3, right: Vec3, next: Int, kit: Kit), tries: Int = 420) -> String? {
        let f = d.forward, r = d.right, before = w.progress; var rng = SeededRandom(1), stood = 0
        for _ in 0..<tries {
            for _ in 0..<600 where w.phase != .playing { w.step(dt: 1 / 60, input: InputState()) }
            w.progress = before
            let hint = d.at - f * rng.range(2, 14) + r * rng.range(-5, 5)
            guard let hit = w.collision.raycast(origin: hint + Vec3(0, 1.5, 0), direction: Vec3(0, -1, 0), maxDistance: 5), hit.normal.y > 0.6, hit.point.y < d.at.y + 0.6 else { continue }
            stood += 1; w.player.teleport(to: hit.point + Vec3(0, 0.05, 0), yaw: 0); w.camera.snap(behind: w.player); w.player.health = 3
            var t: Float = 0, next = rng.range(0.1, 1.5), side = d.at + r * rng.range(-6, 6) + f * rng.range(-1, 3); let turn = rng.range(-2, 2.5)
            while t < 7, w.phase == .playing {
                let p = w.player.position, into = simd_dot(p - d.at, f), high = p.y > d.at.y + 5
                if into > turn, high { side = d.at + f * 10 } else if t > next - 0.05, !w.player.grounded { side = d.at + r * rng.range(-6, 6) + f * rng.range(-1, 6) }
                let to = (side - p).flat.unit, y = w.camera.yaw; var i = InputState(); i.move = Vec2(simd_dot(to, yawRight(y)), simd_dot(to, yawForward(y))); i.jumpHeld = true
                if t > next { i.jumpPressed = true; next = t + rng.range(0.15, 0.9) }
                w.step(dt: 1 / 60, input: i); _ = w.drainEvents(); t += 1 / 60
                if gateCross(w, d), w.player.grounded { return "climbing it from \(hit.point.x.rounded()) \(hit.point.z.rounded()), after \((t * 10).rounded() / 10) s" }
            }
        }
        w.progress = before
        return stood > tries / 4 ? nil : "nowhere to stand in front of it, so nothing was tried"
    }

    private static func gateCross(_ w: World, _ d: (at: Vec3, forward: Vec3, right: Vec3, next: Int, kit: Kit)) -> Bool {
        guard w.phase == .playing else { return false }
        let p = w.player.position
        let into = simd_dot(p - d.at, d.forward)
        let floor = footDown(w, p)
        if d.next < w.level.regions.count {
            let rr = w.level.regions[d.next]
            let inside = simd_length((simd_clamp(p, rr.min, rr.max) - p).flat) < 0.2
            if w.regionIndex(at: p) == d.next, inside, floor, p.y > rr.killY + 1.5 { return true }
        }
        let here = w.level.regions[w.regionIndex(at: p)]
        return into > 1.8 && p.y > here.killY + 1.5 && (floor || abs(p.y - d.at.y) < 5)
    }

    private static func probeRaft(_ w: World) -> String? {
        let rafts = w.level.platforms.filter { $0.group == 1 && max($0.a.z, $0.b.z) > -220 }
        guard let raft = rafts.max(by: { ($0.a - $0.b).flat.length < ($1.a - $1.b).flat.length }) else { return nil }
        let near = raft.a.z >= raft.b.z ? raft.a : raft.b
        let far = raft.a.z >= raft.b.z ? raft.b : raft.a
        let dir = (far - near).flat.unit
        let side = Vec3(-dir.z, 0, dir.x)
        let span = (far - near).flat.length
        var starts: [Start] = []
        for lat in [Float(-7), -2.5, 2.5, 7] {
            let aim = (dir + side * (abs(lat) > 3 ? (lat > 0 ? 0.35 : -0.35) : 0)).unit
            let suffix = abs(lat) > 3 ? "around the \(lat > 0 ? "right" : "left") end" : ""
            starts.append(Start(at: near - dir * 5 + side * lat + Vec3(0, 1, 0), aim: aim, ride: false, suffix: suffix, limit: 1.45, band: 4))
        }
        for lat in [Float(-4), 4] {
            starts.append(Start(at: near - dir * 12 + side * lat + Vec3(0, 1, 0), aim: dir, ride: true, suffix: "", limit: 1.55, band: 5))
        }
        return series(w, meadow, starts, score: { simd_dot($0.player.position - near, dir) }, crossed: { w in
            guard w.phase == .playing else { return false }
            let p = w.player.position
            let along = simd_dot(p - near, dir)
            let lateral = simd_length((p - near).flat - dir * along)
            return along > span + 1.1 && lateral < 16 && p.y > far.y - 1.5 && footDown(w, p)
        })
    }

    private static func probeLifts(_ w: World) -> String? {
        let lifts = w.level.platforms.filter { $0.group == 1001 }
        guard let low = lifts.min(by: { min($0.a.y, $0.b.y) < min($1.a.y, $1.b.y) }) else { return nil }
        let bottom = low.a.y <= low.b.y ? low.a : low.b
        let top = lifts.flatMap { [$0.a, $0.b] }.max { $0.y < $1.y } ?? bottom
        let fwd = (top - bottom).flat.length > 0.4 ? (top - bottom).flat.unit : Vec3(0, 0, -1)
        let side = Vec3(-fwd.z, 0, fwd.x)
        var starts: [Start] = []
        for lat in [Float(-6), -2, 2, 6] {
            starts.append(Start(at: bottom - fwd * 3 + side * lat + Vec3(0, 1, 0), aim: fwd, ride: false, suffix: abs(lat) > 3 ? "around the \(lat > 0 ? "right" : "left") end" : "", limit: 1.5, band: 4))
        }
        for lat in [Float(-5), 5] {
            let from = bottom + side * lat + Vec3(0, 9, 0)
            guard let hit = w.collision.raycast(origin: from, direction: Vec3(0, -1, 0), maxDistance: 8),
                  hit.normal.y > 0.55, hit.point.y > bottom.y + 2, hit.point.y < top.y - 1.2 else { continue }
            starts.append(Start(at: hit.point, aim: fwd, ride: false, suffix: "over the roof", limit: 1.2, band: 3))
        }
        for lat in [Float(0), 5] {
            starts.append(Start(at: bottom - fwd * 8 + side * lat + Vec3(0, 1, 0), aim: fwd, ride: true, suffix: "", limit: 1.55, band: 5))
        }
        let need = bottom.y + 5.2
        return series(w, grotto, starts, score: { $0.player.position.y }, crossed: { w in
            guard w.phase == .playing, w.player.position.y > need, footDown(w, w.player.position) else { return false }
            return lifts.contains { min(($0.a - w.player.position).flat.length, ($0.b - w.player.position).flat.length) < 8 }
        })
    }

    private static func probeLoft(_ w: World) -> String? {
        let hoists = w.level.platforms.filter { $0.group == LevelCliffs.hoistGroup }
        guard let hoist = hoists.max(by: { abs($0.a.y - $0.b.y) < abs($1.a.y - $1.b.y) }) else { return nil }
        let bottom = hoist.a.y <= hoist.b.y ? hoist.a : hoist.b
        let top = hoist.a.y > hoist.b.y ? hoist.a : hoist.b
        let fwd = Vec3(0, 0, -1)
        var starts: [Start] = []
        for lat in [Float(-5), -1.5, 1.5, 5] {
            starts.append(Start(at: bottom + Vec3(lat, 1, 4), aim: fwd, ride: false, suffix: abs(lat) > 3 ? "around the \(lat > 0 ? "right" : "left") end" : "", limit: 1.45, band: 4))
        }
        let from = bottom + Vec3(0, 10, 2)
        if let hit = w.collision.raycast(origin: from, direction: Vec3(0, -1, 0), maxDistance: 9),
           hit.normal.y > 0.55, hit.point.y > bottom.y + 1.5, hit.point.y < top.y - 0.8 {
            starts.append(Start(at: hit.point, aim: Vec3(-1, 0, 0), ride: false, suffix: "over the roof", limit: 1.2, band: 3))
        }
        return series(w, loft, starts, score: { $0.player.position.y }, crossed: { w in
            guard w.phase == .playing, footDown(w, w.player.position) else { return false }
            let p = w.player.position
            return p.y > top.y - 0.65 && (p - top).flat.length < 14
        })
    }

    private static func probeRock(_ w: World) -> String? {
        guard let rock = w.level.objects.first(where: { if case .crackedRock = $0.kind { true } else { false } }) else { return nil }
        let wheel = w.level.objects.first { if case .pinwheel(let g) = $0.kind { g == LevelCliffs.liftGroup } else { false } }
        let dir = ((wheel?.position ?? rock.position + Vec3(8, 0, 0)) - rock.position).flat.unit
        let side = Vec3(-dir.z, 0, dir.x)
        var starts: [Start] = []
        for lat in [Float(-9), -4, 0, 4, 9] {
            let aim = (dir + side * (abs(lat) > 3 ? (lat > 0 ? 0.6 : -0.6) : 0)).unit
            starts.append(Start(at: rock.position - dir * 11 + side * lat + Vec3(0, 1, 0), aim: aim, ride: false, suffix: abs(lat) > 3 ? "around the \(lat > 0 ? "right" : "left") end" : "", limit: 1.65, band: 5))
        }
        for lat in [Float(-6), 6] {
            starts.append(Start(at: rock.position - dir * 14 + side * lat + Vec3(0, 1, 0), aim: dir, ride: true, suffix: "", limit: 1.6, band: 5))
        }
        let id = rock.id
        return series(w, harbour, starts, score: { $0.player.position.x - rock.position.x }, crossed: { w in
            guard w.phase == .playing, !w.progress.collected.contains(id), footDown(w, w.player.position) else { return false }
            let p = w.player.position
            // East of the rock, still on the yard deck: the pinwheel side, which the broken rock is supposed to open.
            return p.x > rock.position.x + 3.2 && abs(p.z - rock.position.z) < 9 && abs(p.y - rock.position.y) < 4
        })
    }

    private static func probeRim(_ w: World, _ index: Int, _ kit: Kit) -> String? {
        let region = w.level.regions[index]
        let mid = (region.min + region.max) * 0.5
        let faces: [(Vec3, Vec3, String)] = [
            (Vec3(-1, 0, 0), Vec3(region.min.x, 0, mid.z), "off the west side"),
            (Vec3(1, 0, 0), Vec3(region.max.x, 0, mid.z), "off the east side"),
            (Vec3(0, 0, -1), Vec3(mid.x, 0, region.min.z), "off the south side"),
            (Vec3(0, 0, 1), Vec3(mid.x, 0, region.max.z), "off the north side"),
        ]
        var starts: [Start] = []
        for (outward, edge, name) in faces {
            let tangent = Vec3(-outward.z, 0, outward.x)
            let slides: [Float] = outward.z < -0.5 || (index == 3 && outward.z > 0.5) ? [-70, 0, 70] : [0]
            for slide in slides {
                var found: Vec3?
                seek: for inset in [Float(5), 12, 22] {
                    for nudge in [Float(0), 16, -16] {
                        let xz = Vec3(edge.x, 0, edge.z) - outward * inset + tangent * (slide + nudge)
                        if let s = rimStand(xz, region, w) { found = s; break seek }
                    }
                }
                if let s = found {
                    starts.append(Start(at: s, aim: outward, ride: false, suffix: name, limit: 1.15, band: 8))
                }
            }
        }
        if kit.owns(index), let s = starts.first {
            starts.append(Start(at: s.at, aim: s.aim, ride: true, suffix: s.suffix, limit: 1.4, band: 8))
        }
        for s in starts {
            let stick = Stick()
            if let how = burst(w, kit, s, score: { p in
                let q = p.player.position
                return simd_length((simd_clamp(q, region.min, region.max) - q).flat)
            }, crossed: { rimCross($0, index, stick) }) { return how }
        }
        return nil
    }

    private static func rimStand(_ xz: Vec3, _ region: RegionInfo, _ w: World) -> Vec3? {
        let origin = Vec3(xz.x, region.max.y + 2, xz.z)
        guard let hit = w.collision.raycast(origin: origin, direction: Vec3(0, -1, 0), maxDistance: region.max.y - region.min.y + 10),
              hit.normal.y > 0.5 else { return nil }
        let p = hit.point
        if p.y < region.killY + 1.2 { return nil }
        if simd_length((simd_clamp(p, region.min, region.max) - p).flat) > 1 { return nil }
        return p + Vec3(0, 0.04, 0)
    }

    private static func rimCross(_ w: World, _ home: Int, _ stick: Stick) -> Bool {
        guard w.phase == .playing else { return false }
        let p = w.player.position
        let hr = w.level.regions[home]
        if p.y < hr.killY - 5 { return true }
        let reg = w.regionIndex(at: p)
        if reg > home {
            let rr = w.level.regions[reg]
            let inside = simd_length((simd_clamp(p, rr.min, rr.max) - p).flat) < 0.2
            if inside, footDown(w, p), p.y > rr.killY + 1.5 { return true }
        }
        var outsideAll = true
        for r in w.level.regions where simd_length((simd_clamp(p, r.min, r.max) - p).flat) < 0.4 { outsideAll = false; break }
        let wedged = outsideAll && w.player.grounded && w.player.velocity.flat.length < 0.65 && p.y > hr.killY && footDown(w, p)
        stick.t = wedged ? stick.t + dt : 0
        return stick.t > 0.22
    }

    // MARK: Stepping

    private static func series(_ w: World, _ kit: Kit, _ starts: [Start], score: (World) -> Float, crossed: (World) -> Bool) -> String? {
        for s in starts {
            if let how = burst(w, kit, s, score: score, crossed: crossed) { return how }
        }
        return nil
    }

    private static func burst(_ w: World, _ kit: Kit, _ s: Start, score: (World) -> Float, crossed: (World) -> Bool) -> String? {
        w.progress.tools = kit.tools
        w.progress.rides = kit.rides
        w.rides.closed = !s.ride
        recover(w)
        guard let feet = stand(s.at, w, band: s.band) else { return nil }
        w.player.teleport(to: feet, yaw: yawOf(s.aim))
        w.camera.snap(behind: w.player)
        w.player.health = 40
        for _ in 0..<6 {
            w.step(dt: dt, input: InputState())
            _ = w.drainEvents()
            if w.player.grounded { break }
        }
        if w.phase != .playing || simd_distance(w.player.position, feet) > 8 { return nil }
        if crossed(w) { return nil }

        var marks = Marks()
        marks.word = kit.word
        var best = score(w)
        var stall: Float = 0
        var t: Float = 0
        var firedDash = false
        var airDash = false
        var jumps = 0
        var ready = true
        var boostAt: Float = -10
        var dumped = false
        var charging = false
        var charge: Float = 0
        var hopLock = false
        let aim = s.aim.flat.length > 0.2 ? s.aim.flat.unit : yawForward(w.player.yaw)

        while t < s.limit {
            if w.phase != .playing { return nil }
            var input = InputState()
            let y = w.camera.yaw
            input.move = Vec2(simd_dot(aim, yawRight(y)), simd_dot(aim, yawForward(y)))
            input.dashHeld = true
            let p = w.player.position
            let wall = w.collision.raycast(origin: p + Vec3(0, 0.45, 0), direction: aim, maxDistance: 2.35) != nil
            let gap = w.collision.raycast(origin: p + aim * 0.9 + Vec3(0, 0.55, 0), direction: Vec3(0, -1, 0), maxDistance: 1.5) == nil
            let lip = wall || gap

            if s.ride, w.player.mount == nil {
                if marks.mounted { marks.leftRide = true }
                if !firedDash { input.dashPressed = true; firedDash = true }
            } else if s.ride {
                marks.mounted = true
                if t - boostAt > 0.85 { input.dashPressed = true; boostAt = t }
                if !dumped, w.player.grounded, stall > 0.32, t > 0.55 {
                    input.ridePressed = true
                    input.jumpPressed = true
                    input.jumpHeld = true
                    dumped = true
                    marks.leftRide = true
                    marks.hopped = true
                    charging = false
                } else if kit.word == "hoverboard" {
                    if w.player.grounded, !hopLock, (lip || t > 1.05), !charging {
                        charging = true
                        charge = 0
                        input.jumpPressed = true
                        input.jumpHeld = true
                    }
                    if charging {
                        charge += dt
                        if charge < 0.56, w.player.grounded { input.jumpHeld = true }
                        else { charging = false; hopLock = true; marks.hopped = true }
                    }
                } else if w.player.grounded, !hopLock, (lip || t > 1.05), t > 0.35 {
                    input.jumpPressed = true
                    input.jumpHeld = true
                    marks.hopped = true
                    hopLock = true
                } else if !w.player.grounded {
                    hopLock = false
                    if kit.word == "skiff" { input.jumpHeld = true }
                }
            } else {
                if !firedDash { input.dashPressed = true; firedDash = true }
                if w.player.grounded {
                    if ready, !w.player.isDashing, t > 0.28, lip || t > 1.05 {
                        input.jumpPressed = true
                        input.jumpHeld = true
                        jumps = 1
                        marks.jumped = true
                        ready = false
                        stall = 0
                    }
                } else if jumps >= 1 {
                    ready = true
                    input.jumpHeld = true
                    if jumps == 1, w.player.velocity.y < 1 {
                        input.jumpPressed = true
                        jumps = 2
                        marks.doubled = true
                    } else if !airDash, t > 0.52 {
                        input.dashPressed = true
                        airDash = true
                        marks.airDashed = true
                    }
                } else {
                    ready = true
                }
            }

            w.step(dt: dt, input: input)
            _ = w.drainEvents()
            t += dt
            if w.tools.hovering { marks.glided = true }
            if w.player.mount != nil { marks.mounted = true }
            if w.phase != .playing { return nil }
            if crossed(w) { return phrase(marks, s.suffix) }

            let now = score(w)
            if now > best + 0.22 { best = now; stall = 0 }
            else if w.player.grounded { stall += dt }
            if w.player.grounded, stall > 0.34, t > 0.5, marks.jumped || marks.hopped || marks.mounted || t > 0.95 { return nil }
        }
        return nil
    }

    private static func phrase(_ m: Marks, _ suffix: String) -> String {
        let how: String
        if m.mounted, m.hopped, m.leftRide { how = "jumping off the \(m.word)" }
        else if m.mounted { how = "on the \(m.word)" }
        else if m.glided { how = "gliding" }
        else if m.doubled, m.airDashed { how = "dash and double jump" }
        else if m.doubled { how = "double jump" }
        else if m.jumped { how = "sprint jump" }
        else { how = "straight sprint" }
        if suffix.isEmpty { return how }
        return suffix.hasPrefix(" ") ? how + suffix : how + " " + suffix
    }

    private static func stand(_ hint: Vec3, _ w: World, band: Float) -> Vec3? {
        guard let hit = w.collision.raycast(origin: hint + Vec3(0, band, 0), direction: Vec3(0, -1, 0), maxDistance: band * 2 + 6),
              hit.normal.y > 0.5, abs(hit.point.y - hint.y) <= band + 0.6 else { return nil }
        return hit.point + Vec3(0, 0.04, 0)
    }

    private static func footDown(_ w: World, _ p: Vec3) -> Bool {
        guard let hit = w.collision.raycast(origin: p + Vec3(0, 0.35, 0), direction: Vec3(0, -1, 0), maxDistance: 6) else { return false }
        return hit.normal.y > 0.5
    }

    private static func recover(_ w: World) {
        var n = 0
        while w.phase != .playing, n < 140 {
            w.step(dt: dt, input: InputState())
            _ = w.drainEvents()
            n += 1
        }
        w.player.health = 40
    }
}
