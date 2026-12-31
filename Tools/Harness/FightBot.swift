import Foundation
import Metal
import simd

/// `harness fight [route|kinds|guardians|boss|deaths|soak|all|poses outDir [sheet]] [-v]`
enum FightBot {
    static func run(_ args: [String]) {
        let mode = args.first { !$0.hasPrefix("-") } ?? "all", verbose = args.contains("-v")
        if let n = args.compactMap({ Int($0) }).first {                            // `fight boss 24 [novice]`: many seeds, to tell a change from luck
            for k in [FightPilot.Skill.average, .expert, .novice] where args.count < 3 || args.contains(k.name) {
                if mode == "route" { route(k, seeds: n, verbose: verbose) }; if mode == "boss" { boss(k, seeds: n, verbose: verbose) }
                if mode == "guardians" { for g in Guardian.allCases { guardian(g, k, seeds: n, verbose: verbose) } }
            }
            return
        }
        if mode == "route" || mode == "all" { for (k, n) in [(FightPilot.Skill.average, 16), (.expert, 3), (.novice, 3)] { route(k, seeds: n, verbose: verbose) } }
        if mode == "kinds" || mode == "all" { kinds(verbose: verbose) }
        if mode == "guardians" || mode == "all" {
            for (k, n) in [(FightPilot.Skill.average, 8), (.expert, 4), (.novice, 4)] { for g in Guardian.allCases { guardian(g, k, seeds: n, verbose: verbose) } }
            for g in Guardian.allCases { unprepared(g); setbacks(g) }
        }
        if mode == "boss" || mode == "all" { for (k, n) in [(FightPilot.Skill.average, 8), (.expert, 4), (.novice, 4)] { boss(k, seeds: n, verbose: verbose) } }
        if mode == "deaths" || mode == "all" { deaths() }
        if mode == "poses" { let rest = args.filter { !$0.hasPrefix("-") }; do { try poses(to: rest.count > 1 ? rest[1] : "build/poses", only: rest.count > 2 ? rest[2] : nil) } catch { print("poses failed:", error) } }
        if mode == "soak" || mode == "all" { for s: UInt64 in [2024, 7, 99] { soak(seed: s) } }
    }
    private static func tally(_ h: [FightPilot.Hurt]) -> String {
        Dictionary(grouping: h, by: \.cause).map { ($0.key, $0.value.count) }.sorted { $0.1 > $1.1 }.map { "\($0.0) x\($0.1)" }.joined(separator: ", ")
    }

    static func route(_ skill: FightPilot.Skill, seeds: Int, verbose: Bool) {
        var per = [Float](repeating: 0, count: 4), causes: [FightPilot.Hurt] = [], arrive: Float = 0, falls = 0, deaths = 0, kills = 0, skipped = 0, fight: Float = 0, boss = 0, defeats = 0, wins = 0
        for s in 1...seeds {
            let w = World(level: LevelData.build()), b = FightPilot(w, seed: UInt64(s), skill: skill); b.verbose = verbose
            let gaveUp = b.playRoute(); skipped += gaveUp.count; arrive += w.time; falls += b.falls.count; deaths += b.deaths.count; kills += b.kills
            for h in b.hurts { per[clamp(h.region)] += 1 }
            causes += b.hurts
            let n = b.hurts.count, d = b.deaths.count
            fight += b.beatBoss(); boss += b.hurts.count - n; defeats += b.deaths.count - d
            if b.lightLast() { wins += 1 }
            if verbose { print("seed \(s): skipped \(gaveUp), lanterns \(w.progress.litLanterns.sorted()), health \(w.player.health)/\(w.progress.maxHealth)") }
        }
        let k = Float(seeds)
        print(String(format: "%@ x%d: arena after %.0f s, damage per region %.1f / %.1f / %.1f, kills %.0f, falls %.1f, defeats %.1f, nodes skipped %d | boss %.0f s, %.1f damage, %.1f defeats | victories %d/%d",
                     skill.name, seeds, arrive / k, per[0] / k, per[1] / k, per[2] / k, Float(kills) / k, Float(falls) / k, Float(deaths) / k, skipped, fight / k, Float(boss) / k, Float(defeats) / k, wins, seeds))
        print("   hurt by:", tally(causes))
    }
    private static func clamp(_ r: Int) -> Int { min(max(r, 0), 3) }

    /// Starts on the Skyhearth porch with everything a real player owns by then.
    private static func hearth(from node: Int? = nil) -> World {
        var g = Progress(); g.tools = Set(ToolKind.allCases); g.activeTool = .emberToss; g.litLanterns = [0, 1, 2]; g.beatenGuardians = Set(Guardian.allCases); g.maxHealth = 6
        let w = World(level: LevelData.build(), progress: g), path = w.level.path
        let n = path.firstIndex { simd_distance($0.position, porch) < 0.5 } ?? path.count - 8
        w.player.teleport(to: path[n].position, yaw: 0); w.camera.snap(behind: w.player)
        return w
    }
    static func boss(_ skill: FightPilot.Skill, seeds: Int, verbose: Bool) {
        var spent: [Int] = [], hurts: [FightPilot.Hurt] = [], defeats: [Int] = [], wins = 0, afoot = 0
        for s in 1...seeds {
            let w = hearth(), b = FightPilot(w, seed: UInt64(s), skill: skill); b.verbose = verbose
            if b.playRoute(from: w.level.path.firstIndex { simd_distance($0.position, porch) < 0.5 } ?? 0).isEmpty, w.enemies.boss?.status != nil { afoot += 1 }
            spent.append(Int(b.beatBoss())); hurts += b.hurts; defeats.append(b.deaths.count)
            if b.lightLast() { wins += 1 }
        }
        print("boss, \(skill.name) x\(seeds): walked in \(afoot), seconds of fighting \(spent), defeats \(defeats), damage \(hurts.count / seeds) each, victories \(wins)")
        print("   hurt by:", tally(hurts))
    }
    private static let porch = Anchor.hearthCenter + Vec3(0, -4, 48.4)

    // MARK: One enemy at a time

    static func kinds(verbose: Bool) {
        for kind in [GloamKind.gloamb, .thornback, .wispmoth, .lidling, .drizzle, .stovegut] {
            for style in [FightPilot.Style.staff, .dash, .ember, .bellows, .seed] {
                var time: Float = 0, hurt = 0, lost = 0, n = 0, resets = 0
                for spawn in LevelData.build().enemies where spawn.kind != .boss && Roster.kind(of: spawn) == kind && n < 6 {
                    n += 1
                    var level = LevelData.build(); level.enemies = [spawn]
                    var g = Progress(); g.tools = Set(ToolKind.allCases); g.activeTool = .emberToss
                    let w = World(level: level, progress: g), b = FightPilot(w, seed: UInt64(n)); b.style = style
                    let e = w.enemies.enemies[0]
                    var at = spawn.position, found = false
                    for a in 0..<12 where !found { for r: Float in [6, 4.5, 3] where !found {
                        let q = spawn.position + yawForward(Float(a) * 0.52) * r
                        guard let h = w.collision.raycast(origin: q + Vec3(0, 1, 0), direction: Vec3(0, -1, 0), maxDistance: 3), h.normal.y > 0.9 else { continue }
                        at = h.point; w.player.teleport(to: at, yaw: yawOf(spawn.position - at)); found = b.walkable(to: spawn.position)
                    } }
                    guard found else { n -= 1; continue }
                    w.camera.snap(behind: w.player)
                    let t0 = w.time
                    var rested = w.player.position, since = w.time
                    while e.alive, w.time - t0 < 40 {
                        if simd_distance(rested, w.player.position) > 0.5 { rested = w.player.position; since = w.time }
                        if w.phase == .playing, w.time - since > 5 || simd_distance(w.player.position, e.position) > 25 {      // a ledge between them, or back at the start: step up to it again
                            w.player.teleport(to: e.position + e.forward * 3 + Vec3(0, 0.6, 0), yaw: e.yaw + .pi); since = w.time; resets += 1; if verbose { print("  reset \(kind) \(spawn.id) \(style) \(e.state) \(e.time) sees \(e.seesPlayer) at \(e.position) hero \(rested) walkable \(b.walkable(to: e.position))") }
                        }
                        b.step(w.phase == .playing ? b.threat().map(b.fight) ?? InputState() : InputState())
                    }
                    time += w.time - t0; hurt += b.hurts.count; if e.alive { lost += 1; if verbose { print("  \(kind) \(style) \(spawn.id): \(e.state) hp \(e.health) at \(e.position), home \(e.home), hero \(w.player.position)") } }
                }
                print(String(format: "%-10@ %-8@ %d fights: %.1f s each, %.1f damage each, unfinished %d, repositioned %d", "\(kind)" as NSString, "\(style)" as NSString, n, time / Float(n), Float(hurt) / Float(n), lost, resets))
            }
        }
    }

    // MARK: Gate guardians

    /// In front of a region's gate with its lantern lit and the tools and hearts of that point in the journey.
    static func gateway(_ who: Guardian) -> World {
        let r = who.rawValue
        var level = LevelData.build(); level.enemies.removeAll { $0.kind != .boss }
        var g = Progress(); g.tools = Set(ToolKind.allCases.prefix(r + 1)); g.activeTool = .emberToss; g.litLanterns = Set(0...r); g.beatenGuardians = Set(Guardian.allCases.prefix(r)); g.maxHealth = 5 + min(r, 1)
        g.checkpoint = level.checkpoints.filter { $0.region == r }.map(\.index).max() ?? 0
        let w = World(level: level, progress: g), path = level.path, gate = w.enemies.guardians[r].gate
        let n = path.indices.min { simd_distance(path[$0].position, gate) < simd_distance(path[$1].position, gate) }!
        let start = path[...n].lastIndex { simd_distance($0.position, gate) > 13 } ?? n
        w.player.teleport(to: path[start].position + Vec3(0, 0.05, 0), yaw: yawOf(gate - path[start].position)); w.camera.snap(behind: w.player)
        return w
    }
    /// Plays until the keeper is free. Seconds of fighting.
    @discardableResult private static func free(_ g: GateGuardian, _ b: FightPilot, limit: Float = 900) -> Float {
        var spent: Float = 0; let t0 = b.w.time
        var said = false
        while !g.isFreed, b.w.time - t0 < limit {
            if b.verbose, !said, b.w.time - t0 > 200 { said = true; print("  200 s: \(g.act) step \(g.step) health \(g.health) answer \(g.answer) at \(g.position), hero \(b.p) health \(b.w.player.health), phase \(b.w.phase), tool \(String(describing: b.w.progress.activeTool)) locked \(b.w.player.controlLocked), arena \(g.arena.center) r \(g.arena.radius), checkpoint \(b.w.progress.checkpoint)") }
            if g.engaged { spent += FightPilot.dt; b.step(b.battle(g)) } else if b.w.phase == .playing { b.approach(g) } else { b.step(InputState()) }
        }
        return spent
    }
    static func guardian(_ who: Guardian, _ skill: FightPilot.Skill, seeds: Int, verbose: Bool) {
        var spent: [Int] = [], hurts: [FightPilot.Hurt] = [], defeats: [Int] = [], open = 0
        for s in 1...seeds {
            let w = gateway(who), b = FightPilot(w, seed: UInt64(s), skill: skill), g = w.enemies.guardians[who.rawValue]; b.verbose = verbose
            b.prepare(for: who, upgrades: [1, 3, 6][who.rawValue])
            spent.append(Int(free(g, b))); hurts += b.hurts; defeats.append(b.deaths.count)
            for _ in 0..<360 { b.step(InputState()) }
            let ahead = g.gate - g.out * 2 + Vec3(0, 1, 0)                                            // and now simply walk through
            for _ in 0..<400 where simd_dot(w.player.position - g.gate, g.out) > -1 { var i = InputState(); b.steer((ahead - w.player.position).flat.unit, &i); b.step(i) }
            if simd_dot(w.player.position - g.gate, g.out) < 0 { open += 1 }
        }
        if skill.name == "average" { let g = gateway(who).enemies.guardians[who.rawValue]; let w = gateway(who); let b = FightPilot(w); while !w.enemies.guardians[who.rawValue].engaged { b.approach(w.enemies.guardians[who.rawValue]) }; let a = w.enemies.guardians[who.rawValue].arena; print("\(who) arena: centre \(a.center), \(Int(a.radius * 10)) dm, \(a.cells.count) m2, gate \(g.gate)") }
        print("\(who), \(skill.name) x\(seeds): seconds of fighting \(spent), defeats \(defeats), damage \(String(format: "%.1f", Float(hurts.count) / Float(seeds))) each, walked through the gate \(open)")
        print("   hurt by:", tally(hurts))
    }
    /// Without its key items: nothing may hurt it, it must say what is missing, and he must be able to leave.
    private static func unprepared(_ who: Guardian) {
        let w = gateway(who), b = FightPilot(w, seed: 3, skill: .expert), g = w.enemies.guardians[who.rawValue]
        var said = Set<String>(), t: Float = 0
        while !g.engaged, t < 60 { b.approach(g); t += FightPilot.dt }
        let full = g.health
        for n in 0..<3600 { w.player.health = 5; w.step(dt: FightPilot.dt, input: n % 90 == 0 && g.engaged ? { var i = InputState(); i.attackPressed = true; return i }() : g.engaged ? b.battle(g) : InputState()); for case .message(let s, let text) in w.drainEvents() { said.insert("\(s): \(text)") } }
        let kept = g.health == full
        let post = w.level.checkpoints.min { simd_distance($0.position, g.gate) < simd_distance($1.position, g.gate) }!.position
        w.player.teleport(to: post, yaw: 0); w.camera.snap(behind: w.player)
        for _ in 0..<150 { b.step(InputState()) }
        print("\(who) without items: unhurt \(kept), lets him leave \(!g.engaged && w.enemies.bossStatus == nil && !w.player.controlLocked), says:")
        for s in said.sorted() { print("   -", s) }
    }
    /// Defeat, falling, leaving and reloading in the middle of the fight.
    private static func setbacks(_ who: Guardian) {
        var w = gateway(who), b = FightPilot(w, seed: 5), g = w.enemies.guardians[who.rawValue], notes: [String] = []
        b.prepare(for: who)
        func clean() -> Bool { !g.engaged && w.enemies.bossStatus == nil && !w.player.controlLocked && w.enemies.minionCount == 0 && w.enemies.shots.shots.isEmpty && w.enemies.hazards.rings.isEmpty && w.enemies.hazards.marks.isEmpty }
        func fight(until done: () -> Bool) { let t0 = w.time; while !done(), w.time - t0 < 400 { w.player.health = max(w.player.health, 3); if g.engaged { b.step(b.battle(g)) } else if w.phase == .playing { b.approach(g) } else { b.step(InputState()) } } }
        for phase in 1...3 {
            fight { g.phase >= phase && g.act == .think }
            var t: Float = 0; let n = b.deaths.count
            while b.deaths.count == n, t < 120 { b.step(InputState()); if !g.engaged, w.phase == .playing { w.player.teleport(to: g.arena.center + Vec3(0, 0.1, 0), yaw: 0) }; t += FightPilot.dt }
            while w.phase == .fallen { b.step(InputState()) }
            for _ in 0..<30 { b.step(InputState()) }
            notes.append("idle defeat in phase \(phase) after \(Int(t)) s: \(b.deaths.count > n ? "ok" : "NEVER"), clean \(clean()), phase kept \(g.phase == phase)")
        }
        fight { g.isOpen }
        w.player.teleport(to: g.arena.center + g.out * 40 + Vec3(0, -30, 0), yaw: 0); b.step(InputState()); while w.phase == .fallen { b.step(InputState()) }     // over the edge
        for _ in 0..<90 { b.step(InputState()) }
        notes.append("fell: clean \(clean())")
        fight { g.isOpen }
        let saved = w.progress; w = World(level: w.level, progress: saved); b = FightPilot(w, seed: 6); g = w.enemies.guardians[who.rawValue]             // quit and load
        for _ in 0..<60 { b.step(InputState()) }
        notes.append("reloaded: clean \(clean()), checkpoint \(saved.checkpoint)")
        let spent = free(g, b)
        notes.append("then freed in \(Int(spent)) s: \(g.isFreed && w.progress.beatenGuardians.contains(who))")
        w = World(level: w.level, progress: w.progress); g = w.enemies.guardians[who.rawValue]; w.player.teleport(to: g.arena.center == .zero ? g.seat : g.arena.center, yaw: 0)
        for _ in 0..<120 { w.step(dt: FightPilot.dt, input: InputState()) }
        notes.append("stays free after another load: \(g.act == .free && !g.engaged)")
        print("\(who) setbacks:"); for n in notes { print("   -", n) }
    }

    // MARK: Losing on purpose

    static func deaths() {
        let w = hearth(), b = FightPilot(w, seed: 9), s = w.enemies.boss!
        b.playRoute(from: w.level.path.firstIndex { simd_distance($0.position, porch) < 0.5 } ?? 0)
        for phase in 1...3 {                                                     // stand still and take it
            b.beatBoss(limit: 400) { $0.phase >= phase && $0.act == .think || $0.isDefeated }
            w.player.teleport(to: Anchor.hearthCenter + Vec3(0, 0.1, 9), yaw: 0)
            let was = s.phase, act = s.act, n = b.deaths.count
            var t: Float = 0
            while b.deaths.count == n, t < 150 {
                if (w.player.position - Anchor.hearthCenter).flat.length > 14 { w.player.teleport(to: Anchor.hearthCenter + Vec3(0, 0.1, 9), yaw: 0) }
                b.step(InputState()); t += FightPilot.dt
            }
            while w.phase == .fallen { b.step(InputState()) }
            for _ in 0..<30 { b.step(InputState()) }
            let clean = s.health == BossSnuffer.maxHealth * (4 - was) / 3 && s.act == .dormant && !w.player.controlLocked && w.enemies.minionCount == 0 && w.enemies.shots.shots.isEmpty && s.rings.isEmpty && w.enemies.bossStatus == nil && w.player.health == w.progress.maxHealth
            print("defeat in phase \(was) (from \(act)) after \(Int(t)) s idle: \(b.deaths.count > n ? "defeated" : "NEVER DEFEATED"), fresh fight \(clean)")
            if b.deaths.count == n { print("   health \(w.player.health), hero \(w.player.position), boss \(s.act) at \(s.position), last hurt \(b.hurts.last.map { "\($0)" } ?? "")") }
        }
        let spent = b.beatBoss(), won = b.lightLast()
        print("retry after three defeats: \(Int(spent)) s, victory \(won)")
    }

    // MARK: Ten minutes of nonsense

    static func soak(minutes: Float = 10, seed: UInt64 = 2024) {
        var g = Progress(); g.tools = Set(ToolKind.allCases); g.activeTool = .emberToss; g.maxHealth = 8
        let level = LevelData.build(), w = World(level: level, progress: g)
        var rng = SeededRandom(seed), problems: [String: Int] = [:], first: [String: [String]] = [:]
        var input = InputState(), hold = 0, locked: Float = 0, buried: [Int: Float] = [:], still: [Int: (at: Vec3, since: Float, state: String)] = [:], visited = Set<Int>(), gates = Set<Int>()
        func report(_ kind: String, _ detail: @autoclosure () -> String) { problems[kind, default: 0] += 1; if problems[kind]! < 5 { first[kind, default: []].append(detail()) } }
        func bad(_ v: Vec3) -> Bool { !(v.x.isFinite && v.y.isFinite && v.z.isFinite) }
        let spots = level.enemies.filter { $0.kind != .boss }.map(\.position), dt: Float = 1 / 60
        for f in 0..<Int(minutes * 3600) {
            if f % 600 == 0 {
                let turn = f / 600, keeper = turn % 5 == 3 ? Guardian(rawValue: turn / 5 % 3) : nil
                if let k = keeper {                                                // a gate, its lantern just lit; now and then without the finds
                    w.progress.litLanterns = [k.rawValue]; w.progress.beatenGuardians = []; w.progress.keyItems = turn % 2 == 0 ? Set(k.needs) : []
                    w.progress.checkpoint = level.checkpoints.first { $0.region == k.rawValue }!.index
                }
                let s = keeper.map { let g = w.enemies.guardians[$0.rawValue]; return g.gate + g.out * 6 } ?? (turn % 5 == 4 ? Anchor.hearthCenter : spots[(turn - turn / 5) % spots.count]), r = keeper == nil ? rng.range(2, 5) : rng.range(0, 1), a = rng.range(-.pi, .pi)
                w.player.teleport(to: s + yawForward(a) * r + Vec3(0, 1, 0), yaw: a + .pi); w.camera.snap(behind: w.player); w.player.health = 8
            }
            if hold == 0 {
                hold = Int(rng.range(4, 40)); let a = rng.range(-.pi, .pi), m = rng.unit() < 0.8 ? Float(1) : 0
                input = InputState(); input.move = Vec2(cos(a), sin(a)) * m; input.jumpPressed = rng.unit() < 0.3; input.jumpHeld = input.jumpPressed; input.attackPressed = rng.unit() < 0.5; input.attackHeld = rng.unit() < 0.2
                input.dashPressed = rng.unit() < 0.2; input.toolPressed = rng.unit() < 0.4; input.toolHeld = rng.unit() < 0.3; input.cycleTool = rng.unit() < 0.15 ? 1 : 0; input.interactPressed = rng.unit() < 0.1
                input.look = rng.unit() < 0.2 ? Vec2(rng.range(-0.3, 0.3), rng.range(-0.1, 0.1)) : .zero
            } else { hold -= 1; input.clearEdges() }
            w.step(dt: f % 7 == 0 ? 1 / 30 : dt, input: input); _ = w.drainEvents(); visited.insert(w.region)

            if bad(w.player.position) || bad(w.player.velocity) || bad(w.camera.state.position) { report("NaN player/camera", "frame \(f)"); break }
            locked = w.player.controlLocked ? locked + dt : 0
            if locked > 8 { report("control locked", "frame \(f), boss \(String(describing: w.enemies.boss?.act))"); locked = 0 }
            for (id, _) in still where !w.enemies.enemies.contains(where: { $0.id == id && $0.alive && simd_distance($0.position, w.player.position) < 60 }) { still[id] = nil; buried[id] = nil }
            for e in w.enemies.enemies where e.alive && simd_distance(e.position, w.player.position) < 60 {
                if bad(e.position) || bad(e.knock) || !e.yaw.isFinite || !e.squash.isFinite { report("NaN enemy", "\(e.kind) \(e.id)") }
                let under = w.collision.sphereOverlaps(center: e.chest + Vec3(0, 0.1, 0), radius: 0.12) || (!e.flies && e.position.y < e.home.y - 9 && !e.blown)
                buried[e.id] = under ? (buried[e.id] ?? 0) + dt : 0
                if buried[e.id]! > 0.6 { report("inside geometry", "\(e.kind) \(e.id) \(e.state) at \(e.position), home \(e.home)"); buried[e.id] = -5 }
                let s = "\(e.state)", old = still[e.id]
                if old == nil || old!.state != s || (e.state == .chase || e.state == .goHome) && simd_distance(old!.at, e.position) > 0.6 { still[e.id] = (e.position, w.time, s) }
                else if e.state != .patrol, w.time - old!.since > (e.state == .chase ? 9 : 6) {
                    report("stuck \(s)", "\(e.kind) \(e.id) at \(e.position), home \(e.home), blocked \(e.blocked), grounded \(e.grounded), hero \((e.position - w.player.position).length) m away"); still[e.id]!.since = w.time + 20
                }
            }
            for g in w.enemies.guardians where g.engaged {
                gates.insert(g.who.rawValue)
                if bad(g.position) || g.echoes.contains(where: { bad($0.position) }) { report("NaN guardian", "\(g.act)") }
                if (g.position - g.gate).flat.length > 24 { report("guardian strayed", "\(g.who) \(g.position)") }
            }
            if let b = w.enemies.boss {
                if bad(b.position) || b.hands.contains(where: { bad($0.position) }) { report("NaN boss", "\(b.act)") }
                if (b.position - Anchor.hearthCenter).flat.length > 14 { report("boss strayed", "\(b.position)") }
            }
            if f % 5 == 0 {
                let scene = w.buildScene(); var seen = Set<String>()
                for i in scene.instances {
                    if i.key != 0, !seen.insert("\(i.key)/\(i.mesh)").inserted { report("duplicate key", "\(i.mesh) \(i.key)") }
                    if bad(i.transform.position) || !simd_determinant(i.transform).isFinite { report("NaN instance", "\(i.mesh)") }
                }
                if scene.particles.contains(where: { bad($0.positionSize.xyz) }) { report("NaN particle", "") }
            }
        }
        print("soak \(minutes) min, seed \(seed), over regions \(visited.sorted()), guardians \(gates.sorted()): \(problems.isEmpty ? "clean" : "\(problems)")")
        for (k, v) in first.sorted(by: { $0.key < $1.key }) { for d in v { print("   \(k): \(d)") } }
    }

    // MARK: Pictures of the moments that matter

    private struct Pose { var name: String, world: () -> World, eye: Vec3?, play: (World, Float) -> InputState, until: (World) -> Bool }      // eye = offset from the subject, nil = the real camera

    /// Contact sheets, nine moments each, frozen at the frame a condition first holds.
    static func poses(to dir: String, only: String?) throws {
        let base = LevelData.build(), dev = MTLCreateSystemDefaultDevice()!, r = try Renderer(device: dev, shaderSource: shaderSource())
        r.settings.dynamicResolution = false; try r.load(meshes: MeshLibrary.build(), level: base, skinned: MeshLibrary.heroSkin(Outfit()))
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let w = 640, h = 380
        func texture(_ w: Int, _ h: Int) -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: w, height: h, mipmapped: false)
            d.usage = [.renderTarget, .shaderRead, .shaderWrite]; d.storageMode = .shared
            return dev.makeTexture(descriptor: d)!
        }
        let shot = texture(w, h)
        for (sheet, list) in gallery(base) where only == nil || sheet == only {
            let rows = (list.count + 2) / 3, page = texture(w * 3, h * rows)
            for (n, pose) in list.enumerated() {
                let world = pose.world(); var t: Float = 0
                while !pose.until(world), t < 90 { world.step(dt: 1 / 60, input: pose.play(world, t)); _ = world.drainEvents(); t += 1 / 60 }
                var scene = world.buildScene()
                if let eye = pose.eye {
                    let target = subject(world); scene.camera.position = target + eye; scene.camera.target = target; scene.camera.roll = 0; scene.camera.fovY = 0.8
                }
                scene.dt = 1e-4
                for k in 0..<14 {
                    scene.cameraCut = k == 0
                    let cb = r.queue.makeCommandBuffer()!; r.encode(scene: scene, to: shot, commandBuffer: cb); cb.commit(); cb.waitUntilCompleted()
                }
                var px = [UInt8](repeating: 0, count: w * h * 4)
                shot.getBytes(&px, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
                page.replace(region: MTLRegionMake2D(n % 3 * w, n / 3 * h, w, h), mipmapLevel: 0, withBytes: px, bytesPerRow: w * 4)
                print("  \(sheet) \(n + 1): \(pose.name)\(t >= 90 ? "  NEVER HAPPENED" : String(format: " at %.2f s", t))")
            }
            writePNG(page, "\(dir)/\(sheet).png")
        }
    }
    private static func subject(_ w: World) -> Vec3 {
        if let b = w.enemies.boss, w.level.enemies.contains(where: { $0.kind == .boss }), (b.position - w.player.position).length < 40 { return b.position + Vec3(0, b.act == .gone ? 0.6 : 1.8, 0) }
        if let g = w.enemies.guardians.first(where: { ($0.gate - w.player.position).length < 26 }) { return g.position + Vec3(0, g.who == .cliffs ? 0 : 1.3, 0) }
        return w.enemies.enemies.first.map { $0.position + Vec3(0, $0.flies ? 0 : 0.5, 0) } ?? w.player.chest
    }

    private static func gallery(_ base: LevelData) -> [(String, [Pose])] {
        let still = { (_: World, _: Float) in InputState() }
        func lone(_ kind: GloamKind, away d: Float = 4, friends: Int = 0) -> () -> World {
            { var l = base; l.enemies = []; var g = Progress(); g.tools = Set(ToolKind.allCases); g.activeTool = .emberToss; g.maxHealth = 8
              let w = World(level: l, progress: g), spot = Anchor.start
              w.player.teleport(to: spot + Vec3(0, 0.05, 2), yaw: 0); w.camera.snap(behind: w.player)
              w.enemies.place(kind, at: spot + Vec3(0, 0, 2 - d)); for n in 0..<friends { w.enemies.place(.gloamb, at: spot + Vec3(n % 2 == 0 ? 1.6 : -1.6, 0, 2.4 - d)) }
              return w }
        }
        func gate(_ who: Guardian, _ name: String, _ eye: Vec3?, phase: Int = 1, _ until: @escaping (GateGuardian, World) -> Bool) -> Pose {
            var pilot: FightPilot?
            return Pose(name: name, world: { let w = gateway(who), b = FightPilot(w, seed: 3, skill: .expert), g = w.enemies.guardians[who.rawValue]; pilot = b; b.prepare(for: who)
                var t = 0; while !g.engaged || g.phase < phase, !g.isFreed, t < 30_000 { t += 1; w.player.health = w.progress.maxHealth; if g.engaged { b.step(b.battle(g)) } else { b.approach(g) } }
                return w }, eye: eye, play: { w, _ in w.player.health = w.progress.maxHealth; let g = w.enemies.guardians[who.rawValue]; if !g.engaged, !g.isFreed, w.phase == .playing { w.player.teleport(to: g.arena.center + Vec3(0, 0.1, 0), yaw: 0) }; return w.enemies.guardian.map { pilot!.battle($0) } ?? InputState() }) { until($0.enemies.guardians[who.rawValue], $0) }
        }
        func act(_ name: String, _ make: @escaping () -> World, _ inputs: @escaping (World, Float) -> InputState, eye: Vec3? = nil, _ until: @escaping (PlayerAction) -> Bool) -> Pose { Pose(name: name, world: make, eye: eye, play: inputs) { until($0.player.action) } }
        /// One creature in front of the hero on a flat disc.
        func pen(_ kind: EnemyKind, away d: Float = 4, at spot: Vec3 = Anchor.start, _ tool: ToolKind = .emberToss, count: Int = 1) -> () -> World {
            { var l = base; let z = spot + Vec3(0, 0, -d + 2)
              l.enemies = (0..<count).map { EnemySpawn(id: 2 + $0, kind: kind, position: z + Vec3(Float($0) * 1.3 * ($0 % 2 == 0 ? 1 : -1), 0, 0)) }
              var g = Progress(); g.tools = Set(ToolKind.allCases); g.activeTool = tool
              let w = World(level: l, progress: g); w.player.teleport(to: spot + Vec3(0, 0.05, 2), yaw: 0); w.camera.snap(behind: w.player); return w }
        }
        func small(_ name: String, _ make: @escaping () -> World, _ eye: Vec3? = Vec3(1.6, 0.7, 2.6), play: ((World, Float) -> InputState)? = nil, _ until: @escaping (Enemy) -> Bool) -> Pose {
            Pose(name: name, world: make, eye: eye, play: play ?? still) { $0.enemies.enemies.first.map(until) ?? false }
        }
        func use(after t0: Float, hold: Bool = false, jump: Bool = false) -> (World, Float) -> InputState {
            { _, t in var i = InputState(); i.toolPressed = t > t0 && t < t0 + 0.02; i.toolHeld = hold && t > t0; i.jumpPressed = jump && t > 0.3 && t < 0.32; i.jumpHeld = jump; return i }
        }
        func attack(_ times: [Float]) -> (World, Float) -> InputState { { _, t in var i = InputState(); i.attackPressed = times.contains { t >= $0 && t < $0 + 0.017 }; return i } }
        let g = pen(.gloamb), th = pen(.thornback, away: 6), m = pen(.wispmoth, away: 5), dark = Anchor.meadowToGrotto + Vec3(35, 7.1, -47)
        /// The arena with the fight pushed on to a given moment by the pilot.
        func boss(_ name: String, _ eye: Vec3?, phase: Int = 1, play: ((World, Float) -> InputState)? = nil, _ until: @escaping (BossSnuffer, World) -> Bool) -> Pose {
            var pilot: FightPilot?
            return Pose(name: name, world: { let w = hearth(); w.player.teleport(to: Anchor.hearthCenter + Vec3(0, 0.05, 14), yaw: 0); w.camera.snap(behind: w.player)
                let b = FightPilot(w, seed: 3, skill: .expert); pilot = b
                if phase > 1 { b.beatBoss(limit: 300) { $0.phase >= phase || $0.isDefeated } }
                return w }, eye: eye, play: { w, t in w.player.health = w.progress.maxHealth
                    if let play { return play(w, t) }
                    return w.enemies.boss.map { $0.act == .dormant || $0.act == .gone || w.player.controlLocked ? InputState() : pilot!.duel($0) } ?? InputState() }) { w in w.enemies.boss.map { until($0, w) } ?? false }
        }
        let wide = Vec3(6, 3.5, 11), near3 = Vec3(1.5, 0.7, 2.8), side = Vec3(5.5, 2.2, 4.5)
        /// The same moment as the blow itself, or `frames` later while the freeze-frame lasts.
        func struck(_ pose: Pose, _ frames: Int) -> Pose { var n = 0; return Pose(name: "\(pose.name), \(frames) frames on", world: pose.world, eye: pose.eye, play: pose.play) { w in n = w.hitStop > 0 ? n + 1 : 0; return n > frames && pose.until(w) } }
        let hold = { (t0: Float, t1: Float) in { (_: World, t: Float) -> InputState in var i = InputState(); i.attackPressed = t >= t0 && t < t0 + 0.017; i.attackHeld = t >= t0 && t < t1; return i } }
        return [
            ("kinds", [
                small("lidling", lone(.lidling, away: 3.4), near3) { $0.time > 0.4 }, small("lidling windup", lone(.lidling), near3) { $0.state == .windup && $0.time > 0.4 }, small("lidling attack", lone(.lidling), near3) { $0.state == .attack && $0.time > 0.15 },
                small("drizzle", lone(.drizzle, away: 7, friends: 2), near3) { $0.time > 0.6 }, small("drizzle and friends, play", lone(.drizzle, away: 7, friends: 2), nil) { $0.time > 0.3 && $0.state != .patrol }, small("drizzle hit", lone(.drizzle, away: 2.2), nil, play: attack([0.8, 1.1])) { $0.health < 2 },
                small("stovegut", lone(.stovegut, away: 7), Vec3(2.2, 0.9, 3.6)) { $0.time > 0.3 }, small("stovegut windup", lone(.stovegut), Vec3(2.2, 0.9, 3.6)) { $0.state == .windup && $0.time > 0.6 }, small("stovegut slam, play", lone(.stovegut), nil) { $0.state == .recover && $0.time > 0.12 }]),
            ("struck", [0, 1, 2].flatMap { k in [struck(small("gloamb", pen(.gloamb, away: 1.9), near3, play: attack([0.4])) { _ in true }, k), struck(small("stovegut", lone(.stovegut, away: 2), Vec3(2.6, 0.9, 3), play: attack([0.4])) { _ in true }, k)] }
                + [0, 2].flatMap { k in [struck(gate(.meadow, "hedge heart", side) { g, _ in g.isOpen && g.flash > 0.9 }, k), struck(boss("bell core", side) { b, _ in b.act == .exposed }, k)] }),
            ("runon", [Float(0.17), 0.2, 0.23, 0.27, 0.32, 0.4].map { late in                          // out of a blow and on
                var since: Float = -1
                return Pose(name: "run on, \(late) s", world: { since = -1; return pen(.gloamb, away: 9)() }, eye: nil, play: { _, t in var i = InputState(); i.attackPressed = t >= 0.4 && t < 0.412; i.move.x = t > 0.42 ? 1 : 0; return i },
                            until: { w in if since < 0 { if w.player.action.move == .chain(0) { since = 0 } } else { since += 1 / 60 }; return since >= late }) }),
            ("hedge", [
                gate(.meadow, "wakes", side) { g, _ in g.act == .intro && g.time > 1.4 }, gate(.meadow, "roots", nil) { g, _ in g.act == .marks && g.time > 1.0 }, gate(.meadow, "stomp", side) { g, _ in g.act == .stomp && g.count == 0 && g.time > 0.7 },
                gate(.meadow, "ring", nil) { _, w in w.enemies.hazards.rings.first.map { $0.radius > 3 } ?? false }, gate(.meadow, "thorns burning", side) { g, _ in g.roots.isEmpty && g.thorns == 1 }, gate(.meadow, "beam", nil) { g, _ in g.beam != nil },
                gate(.meadow, "heart", side) { g, _ in g.isOpen && g.time > 0.6 }, gate(.meadow, "phase three", nil, phase: 3) { g, _ in g.act == .stomp && g.count > 1 }, gate(.meadow, "freed", side, phase: 3) { g, _ in g.act == .free }]),
            ("choir", [
                gate(.grotto, "wakes", side) { g, _ in g.act == .intro && g.time > 1.4 }, gate(.grotto, "choir", nil) { g, _ in g.act == .volley && g.time > 0.5 }, gate(.grotto, "note", nil) { g, _ in g.revealed > 6 },
                gate(.grotto, "spores", nil, phase: 2) { g, _ in g.act == .marks && g.time > 1.1 }, gate(.grotto, "the true one", side) { g, _ in g.revealed > 3 && g.revealed < 5.5 }, gate(.grotto, "veil going", side) { g, _ in g.veil < 0.5 },
                gate(.grotto, "heart", side) { g, _ in g.isOpen && g.time > 0.6 }, gate(.grotto, "phase three", nil, phase: 3) { g, _ in g.act == .stomp && g.count > 1 }, gate(.grotto, "freed", side, phase: 3) { g, _ in g.act == .free }]),
            ("kite", [
                gate(.cliffs, "wakes", side) { g, _ in g.act == .intro && g.time > 1.4 }, gate(.cliffs, "bolts", nil) { g, _ in g.act == .marks && g.time > 1.1 }, gate(.cliffs, "gale", nil) { g, _ in g.act == .gale && g.time > 2 },
                gate(.cliffs, "turned", nil) { g, _ in g.lowered > 0 && g.lowered < 6 }, gate(.cliffs, "volley", side, phase: 2) { g, _ in g.act == .volley && g.count > 0 }, gate(.cliffs, "dive", nil, phase: 2) { g, _ in g.act == .stomp && g.pulse == 1 && g.time > 1.1 },
                gate(.cliffs, "heart", side) { g, _ in g.isOpen && g.time > 0.6 }, gate(.cliffs, "phase three", nil, phase: 3) { g, _ in g.act == .marks && g.time > 1.2 }, gate(.cliffs, "freed", side, phase: 3) { g, _ in g.act == .free }]),
            ("hero", [
                act("first blow", pen(.gloamb, away: 1.9), attack([0.4]), eye: nil) { $0.move == .chain(0) && $0.phase > 0.35 }, act("last blow", pen(.thornback, away: 2.1), attack([0.4, 0.62, 0.84, 1.06, 1.3])) { $0.move == .chain(3) && $0.phase > 0.35 }, act("charged", pen(.gloamb, away: 4.2, count: 3), hold(0.4, 1.35)) { $0.move == .bigSpin && $0.phase > 0.3 },
                Pose(name: "charging", world: pen(.gloamb, away: 7, count: 1), eye: nil, play: hold(0.4, 9)) { $0.player.chargeLevel >= 1 }, act("counter", lone(.lidling), { w, _ in var i = InputState(); i.attackPressed = w.enemies.enemies.first.map { $0.state == .windup && $0.warning && $0.time > 0.35 } ?? false; return i }) { $0.move == .counter && $0.struck },
                act("flare", { let w = lone(.stovegut, away: 3, friends: 2)(); w.player.kindle(1); return w }, { _, t in var i = InputState(); i.attackHeld = t > 0.3; i.toolHeld = t > 0.3; i.attackPressed = t > 0.3 && t < 0.32; return i }) { $0.move == .flare && $0.struck }]),
            ("trail", (0..<3).flatMap { n in [Float(0.2), 0.28, 0.34].map { u in act("blow \(n + 1) at \(u)", pen(.thornback, away: 2.1), attack([0.4, 0.62, 0.84]), eye: Vec3(0.6, 1.1, 3.4)) { $0.move == .chain(n) && $0.phase > u } } }),
            ("mercy", [
                boss("toll", nil, phase: 2) { b, _ in b.act == .toll && b.rings.count > 1 }, boss("tide", wide, phase: 3) { b, _ in b.dry < 10.6 && b.act == .think }, boss("tide, play", nil, phase: 3) { b, _ in b.dry < 10.6 && b.act == .sweep && b.time > 0.5 },
                boss("lets go", nil, phase: 3) { b, _ in b.act == .dying && b.time > 1.4 }, boss("shrinks", wide, phase: 3) { b, _ in b.act == .dying && b.time > 2.7 }, boss("nearly", side, phase: 3) { b, _ in b.act == .dying && b.time > 3.7 },
                Pose(name: "Hush", world: { let w = hearth(); let b = FightPilot(w, seed: 3, skill: .expert); w.player.teleport(to: Anchor.hearthCenter + Vec3(0, 0.05, 14), yaw: 0); b.beatBoss(limit: 400); while w.enemies.boss!.hush == nil { w.step(dt: 1 / 60, input: InputState()) }; for _ in 0..<40 { w.step(dt: 1 / 60, input: InputState()) }; return w }, eye: Vec3(0.4, 0.35, -2.3), play: still) { _ in true }]),
            ("small", [
                small("gloamb idle", pen(.gloamb, away: 6)) { $0.time > 0.1 }, small("gloamb windup", g) { $0.state == .windup && $0.time > 0.45 }, small("gloamb pounce", g) { $0.state == .attack && $0.time > 0.2 },
                small("gloamb recover", g) { $0.state == .recover && $0.time > 0.1 }, small("thornback windup", th, Vec3(2, 0.9, 3)) { $0.state == .windup && $0.time > 0.7 }, small("thornback charge", th, Vec3(2, 0.9, 3)) { $0.state == .attack && $0.time > 0.2 },
                small("thornback winded", th, Vec3(2, 0.9, 3), play: { _, t in var i = InputState(); i.move.x = t > 1.35 ? 1 : 0; i.dashPressed = t > 1.5 && t < 1.52; return i }) { $0.state == .stunned && $0.time > 0.6 }, small("thornback flipped", pen(.thornback, away: 3.5, .gustBellows), Vec3(2, 0.9, 3), play: use(after: 0.3, hold: true)) { $0.state == .flipped && $0.time > 0.7 }, small("wispmoth windup", m, Vec3(1.2, 0.2, 2.4)) { $0.state == .windup && $0.time > 0.7 }]),
            ("play", [
                small("gloamb windup, play camera", g, nil) { $0.state == .windup && $0.time > 0.45 }, small("gloamb windup, grotto", pen(.gloamb, at: dark), nil) { $0.state == .windup && $0.time > 0.45 }, small("thornback windup, play camera", th, nil) { $0.state == .windup && $0.time > 0.7 },
                small("wispmoth orb, play camera", m, nil) { $0.state == .recover && $0.time > 0.25 }, small("staff hit", pen(.gloamb, away: 1.9), nil, play: attack([0.4])) { $0.health < 2 }, small("spin defeat", pen(.gloamb, away: 1.9, count: 3), nil, play: attack([0.4, 0.62, 0.84])) { !$0.alive },
                Pose(name: "ember in flight", world: pen(.wispmoth, away: 7, count: 2), eye: nil, play: use(after: 0.4)) { $0.time > 0.5 }, Pose(name: "gale", world: pen(.gloamb, away: 3, .gustBellows, count: 3), eye: nil, play: use(after: 0.4, hold: true)) { $0.time > 0.9 }, Pose(name: "seed fuse", world: pen(.gloamb, away: 5, .burstSeed, count: 3), eye: nil, play: use(after: 0.2)) { $0.time > 1.1 }, Pose(name: "seed burst", world: pen(.gloamb, away: 5, .burstSeed, count: 3), eye: nil, play: use(after: 0.2)) { w in w.enemies.enemies.contains { !$0.alive } }, Pose(name: "bellows hover", world: pen(.gloamb, away: 6, .gustBellows), eye: nil, play: use(after: 0.6, hold: true, jump: true)) { $0.time > 1 }, Pose(name: "orb batted back", world: pen(.wispmoth, away: 5), eye: nil, play: { w, _ in var i = InputState(); i.attackPressed = w.enemies.shots.shots.contains { simd_distance($0.position, w.player.chest) < 2 }; return i }) { w in w.enemies.shots.shots.contains { $0.reflected && $0.life < 2.42 } }]),
            ("boss1", [
                boss("asleep", wide, play: { _, _ in InputState() }) { b, w in b.act == .dormant || b.act == .intro }, boss("roar", wide) { b, _ in b.act == .intro && b.time > 1.2 }, boss("slam hold", nil) { b, _ in b.act == .slam && b.stage == .hold && b.time > 0.3 },
                boss("slam ring", nil) { b, _ in b.rings.first.map { $0.radius > 3 } ?? false }, boss("volley windup", nil) { b, _ in b.act == .volley && b.time > 0.8 }, boss("volley orbs", nil) { b, w in b.act == .volley && w.enemies.shots.shots.count >= 3 && b.time > 1.2 },
                boss("inhale", nil) { b, _ in b.act == .inhale && b.time > 2 }, boss("open core", nil) { b, _ in b.act == .exposed && b.time > 0.9 }, boss("bell about to drop", nil) { b, _ in b.act == .closing && b.time > 0.5 }]),
            ("boss2", [
                boss("sweep windup", nil, phase: 2) { b, _ in b.act == .sweep && b.stage != .drop && b.time > 0.8 }, boss("sweep", nil, phase: 2) { b, _ in b.act == .sweep && b.stage == .drop && b.time > 0.2 }, boss("summon", nil, phase: 2) { b, _ in b.act == .summon && b.time > 1.2 },
                boss("phase change", wide, phase: 2) { b, _ in b.act == .shift && b.time > 0.6 }, boss("dying", wide, phase: 3) { b, _ in b.act == .dying && b.time > 2 }, boss("ring far", nil) { b, _ in b.rings.first.map { $0.radius > 7 } ?? false }])]
    }
}
