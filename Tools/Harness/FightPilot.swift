import Foundation
import Metal
import simd

/// A human-like player for combat tests: it only presses buttons, reacts late, sometimes misses a warning,
/// picks up petals when hurt, and gets back up after falls and defeats.
final class FightPilot {
    /// Seconds before acting on a warning, share of warnings missed, seconds between swings, longest pause before the first swing.
    struct Skill {
        var name = "average", reaction: Float = 0.33, slips: Float = 0.33, cadence: Float = 0.32, dither: Float = 0.5
        static let average = Skill(), expert = Skill(name: "expert", reaction: 0.2, slips: 0.08, cadence: 0.22, dither: 0.1), novice = Skill(name: "novice", reaction: 0.45, slips: 0.55, cadence: 0.42, dither: 0.9)
    }
    struct Hurt { var region: Int, cause: String, at: Vec3, time: Float }
    enum Style { case staff, dash, ember, bellows, seed, mixed }

    let w: World, skill: Skill
    var style = Style.mixed, verbose = false
    private(set) var hurts: [Hurt] = [], falls: [Vec3] = [], deaths: [Vec3] = [], kills = 0, shakes = 0
    private(set) var bouts: [(who: Guardian, seconds: Float, hurts: Int, deaths: Int)] = []        // seconds fighting, and the tallies when it began
    private var meeting: Guardian?
    private(set) var sounds: [String: Int] = [:]
    private var rng: SeededRandom, minds: [Int: (since: Float, slip: Bool, last: Float)] = [:]
    private var lessons: [String: Int] = [:]
    private var lastPress: Float = -1, lastTool: Float = -1, petal: Vec3?, petalCheck: Float = 0
    private var ignored: [Int: Float] = [:], engaged: (id: Int, since: Float)?, inReach: Float?, pause: Float = 0, holding: Float?
    static let dt: Float = 1 / 60

    init(_ w: World, seed: UInt64 = 1, skill: Skill = .average) { self.w = w; self.skill = skill; rng = SeededRandom(seed) }
    var p: Vec3 { w.player.position }

    // MARK: Stepping and book-keeping

    func step(_ input: InputState) {
        let alive = w.enemies.enemies.reduce(0) { $0 + ($1.alive ? 1 : 0) }, cause = suspect(), was = w.phase
        w.step(dt: Self.dt, input: input)
        for e in w.drainEvents() {
            switch e {
            case .playerHurt where !(w.phase == .fallen && p.y < 200 && !w.player.isDead && was == .playing && w.player.velocity.y < -8):
                hurts.append(Hurt(region: w.region, cause: cause, at: p, time: w.time))
                if verbose { print(String(format: "  %.1f s hurt by %@ at %.1f %.1f %.1f, health %d", w.time, cause, p.x, p.y, p.z, w.player.health)) }
            case .sound(let s, _): sounds["\(s)", default: 0] += 1
            case .shake: shakes += 1
            default: break
            }
        }
        if was == .playing, w.phase == .fallen {
            if w.player.isDead { deaths.append(p); if verbose { print("  died at", p) } } else { falls.append(p); if verbose { print("  fell at", p) } }
        }
        kills += max(0, alive - w.enemies.enemies.reduce(0) { $0 + ($1.alive ? 1 : 0) })
        for (k, m) in minds where w.time - m.last > 0.15 { minds[k] = nil }
    }
    private func suspect() -> String {
        if let g = w.enemies.guardian {
            if w.enemies.shots.shots.contains(where: { !$0.reflected && simd_distance($0.position, w.player.chest) < 1.3 }) { return "\(g.who) orb" }
            if w.enemies.hazards.marks.contains(where: { $0.struck && (p - $0.center).flat.length < $0.radius + 0.5 }) { return "\(g.who) mark" }
            if w.enemies.hazards.rings.contains(where: { abs((p - $0.center).flat.length - $0.radius) < 0.9 }) { return "\(g.who) ring" }
            if let e = w.enemies.enemies.first(where: { $0.alive && simd_distance($0.position, p) < 2.2 }) { return "\(g.who)'s \(e.kind) \(e.state)" }
            if w.enemies.hazards.marks.contains(where: { $0.delay - $0.age < 0.03 && (p - $0.center).flat.length < $0.radius + 0.5 }) { return "\(g.who) mark" }
            return "\(g.who) \(g.act)"
        }
        if let b = w.enemies.boss, w.enemies.bossStatus != nil {
            if w.enemies.shots.shots.contains(where: { !$0.reflected && simd_distance($0.position, w.player.chest) < 1.3 }) { return "boss orb" }
            if w.enemies.enemies.contains(where: { $0.alive && $0.state == .attack && simd_distance($0.position, p) < 1.8 }) { return "minion" }
            if b.rings.contains(where: { abs((p - $0.center).flat.length - $0.radius) < 0.9 }) { return "ring" }
            return "boss \(b.act)"
        }
        if w.enemies.shots.shots.contains(where: { !$0.reflected && simd_distance($0.position, w.player.chest) < 1.3 }) { return "orb" }
        let near = w.enemies.enemies.filter { $0.alive && simd_distance($0.position, p) < 2.5 }.min { simd_distance($0.position, p) < simd_distance($1.position, p) }
        if let near { return "\(near.kind) \(near.state)" }
        return w.enemies.hazards.rings.isEmpty && w.enemies.hazards.marks.isEmpty ? "terrain" : "small Gloam's wave"
    }
    /// Has the player noticed this warning yet? Each warning is either missed for good or acted on after the reaction time.
    /// People learn: the tenth warning of a kind is missed about half as often as the first.
    private func reacts(_ key: Int, after extra: Float = 0, kind: String) -> Bool {
        if minds[key] == nil {
            let n = lessons[kind, default: 0]; lessons[kind] = n + 1
            minds[key] = (w.time, rng.unit() < skill.slips * (0.45 + 0.55 * exp(-Float(n) / 6)), w.time)
        }
        minds[key]!.last = w.time
        return !minds[key]!.slip && w.time - minds[key]!.since > skill.reaction + extra
    }

    // MARK: Moving safely

    func steer(_ d: Vec3, _ i: inout InputState) { let y = w.camera.yaw; i.move = Vec2(simd_dot(d, yawRight(y)), simd_dot(d, yawForward(y))) }
    private func floorHeight(_ q: Vec3, below: Float = 1.6) -> Float? { w.collision.raycast(origin: q + Vec3(0, 0.7, 0), direction: Vec3(0, -1, 0), maxDistance: 0.7 + below)?.point.y }
    /// Can one simply walk there?
    func walkable(to q: Vec3) -> Bool {
        let d = (q - p).flat, l = d.length, n = Int(l / 0.6)
        guard l > 0.6 else { return true }
        var y = p.y
        for k in 1...max(n, 1) {
            let s = Vec3(p.x, y, p.z) + d * (Float(k) / Float(max(n, 1)))
            guard let h = floorHeight(s, below: 0.6), abs(h - y) < 0.45 else { return false }
            y = h
        }
        return w.collision.raycast(origin: w.player.chest, direction: d.unit, maxDistance: l) == nil
    }
    /// The nearest direction to `d` that keeps floor under the feet.
    func safe(_ d: Vec3, look: Float = 1.3) -> Vec3 {
        guard d.length > 0.01 else { return .zero }
        for a: Float in [0, 0.5, -0.5, 1, -1, 1.6, -1.6, 2.3, -2.3] {
            let t = simd_float4x4.rotY(a).direction(d)
            if floorHeight(p + t.unit * look) != nil, floorHeight(p + t.unit * look * 0.5) != nil,
               w.collision.raycast(origin: w.player.chest, direction: t.unit, maxDistance: 0.9) == nil { return t }
        }
        return .zero
    }
    private func dashOK(_ d: Vec3) -> Bool { [1.5, 3, 4.5, 6].allSatisfy { floorHeight(p + d.unit * Float($0)) != nil } }
    private func press(every gap: Float) -> Bool { guard w.time - lastPress >= gap else { return false }; lastPress = w.time + rng.range(-0.04, 0.08); return true }

    /// Swap to a tool the way a player does, then use it facing `at`. True while busy with it.
    @discardableResult private func useTool(_ k: ToolKind, at: Vec3, _ i: inout InputState) -> Bool {
        guard w.progress.tools.contains(k) else { return false }
        if w.progress.activeTool != k { if w.time - lastTool > 0.2 { i.cycleTool = 1; lastTool = w.time }; return true }
        let d = (at - p).flat.unit, off = abs(wrapAngle(yawOf(d) - w.player.yaw))
        steer(d * (off > 0.25 ? 0.4 : 0.05), &i)
        if off < 0.35 {
            i.toolHeld = true
            if w.tools.charge >= 1, w.time - lastTool > 0.25 { i.toolPressed = true; lastTool = w.time }
        }
        return true
    }

    // MARK: Small Gloams

    /// The enemy a careful player would deal with now.
    func threat() -> Enemy? {
        var best: Enemy?, score: Float = 9.5
        for e in w.enemies.enemies where e.alive && (ignored[e.id] ?? -99) < w.time {
            let d = (e.position - p).flat.length + (e.state == .patrol || e.state == .goHome ? 2.5 : 0)
            guard d < score, abs(e.position.y - (e.flies ? 1.8 : 0) - p.y) < 2.2, e.flies || walkable(to: e.position) else { continue }
            best = e; score = d
        }
        guard let e = best else { engaged = nil; return nil }
        if engaged?.id != e.id { engaged = (e.id, w.time); inReach = nil }
        if w.time - engaged!.since > 25 { ignored[e.id] = w.time + 30; engaged = nil; return nil }          // life is short
        return e
    }

    func fight(_ e: Enemy) -> InputState {
        var i = InputState()
        let to = (e.position - p).flat, d = to.length, dir = to.unit, side = Vec3(-dir.z, 0, dir.x) * (e.id % 2 == 0 ? 1 : -1)
        if batOrb(&i) { return i }
        let open = e.state == .stunned || e.state == .flipped
        if e.kind != .thornback || open {                                          // tools first, when the style asks for them
            if style == .ember, d < 11 { useTool(.emberToss, at: e.position, &i); return i }
            if style == .bellows, d < 4, w.time.truncatingRemainder(dividingBy: 3) < 0.7 { useTool(.gustBellows, at: e.position, &i); return i }
        }
        if style == .seed, d < 8, d > 3.4 { useTool(.burstSeed, at: e.position, &i); return i }
        switch e.kind {
        case .gloamb, .lidling, .stovegut:
            if e.kind == .lidling, e.hasLid, !open, d < 2.6, e.state == .chase || e.state == .alert {       // round it, or a charged swing
                if w.progress.tools.contains(.gustBellows), style == .mixed { useTool(.gustBellows, at: e.position, &i); return i }
                return charged(toward: dir, &i)
            }
            if e.kind == .stovegut, e.state == .windup || e.state == .chase && d < 3.4 && e.rest < 0.2, reacts(e.id, kind: "slam") { steer(safe(d < 3.8 ? -dir : side), &i); return i }
            if e.state == .windup || e.state == .attack, d > 1.7, reacts(e.id, kind: "pounce") {
                steer(safe(side), &i)
                if e.state == .attack || style == .dash, dashOK(side) { i.dashPressed = press(every: 0.5) }
                return i
            }
            strike(dir, d, reach: 1.9, &i)
        case .thornback:
            if open { strike(dir, d, reach: 2, &i); return i }
            if e.state == .windup || e.state == .attack {
                guard reacts(e.id, after: e.state == .windup ? 0.15 : 0, kind: "charge") else { return i }
                steer(safe(side), &i)
                if e.state == .attack, d < 5, dashOK(side) { i.dashPressed = press(every: 0.5) }
                return i
            }
            if style == .bellows || style == .mixed, w.progress.tools.contains(.gustBellows) {
                if d < 3.6 { useTool(.gustBellows, at: e.position, &i) } else { steer(safe(dir), &i) }
            } else if style == .mixed, d < 8, d > 3.6, w.progress.tools.contains(.burstSeed) { useTool(.burstSeed, at: e.position, &i) }
            else { steer(d > 7 ? safe(dir) : d < 4.5 ? safe(-dir) : .zero, &i) }          // bait the charge
        case .wispmoth, .drizzle:
            if style == .mixed, w.progress.tools.contains(.emberToss), d > 2, d < 11 { useTool(.emberToss, at: e.position, &i); return i }
            strike(dir, d, reach: 1.6, &i)
        }
        return i
    }
    private func strike(_ dir: Vec3, _ d: Float, reach: Float, _ i: inout InputState) {
        if d > reach * 0.7 { steer(safe(dir) * (d > 2.5 ? 1 : 0.7), &i) } else { steer(dir * 0.25, &i) }
        if d < reach {
            if inReach == nil { inReach = w.time; pause = rng.range(0, skill.dither) }
            i.attackPressed = w.time - inReach! > pause && press(every: skill.cadence)
        } else if d > reach + 1.5 { inReach = nil }
        if d >= reach, style == .dash, d > 4, d < 6.5, dashOK(dir) { i.dashPressed = press(every: 0.8) }
    }
    /// Hold Attack from rest until the staff rings, then let go.
    @discardableResult private func charged(toward dir: Vec3, _ i: inout InputState) -> InputState {
        if holding == nil { guard w.time - lastPress > 0.75 else { return i }; holding = w.time; i.attackPressed = true }
        i.attackHeld = w.player.chargeLevel < 1 && w.time - holding! < 1.4
        if !i.attackHeld { holding = nil; lastPress = w.time }
        if dir.length > 0.01 { steer(dir * 0.06, &i) }
        return i
    }
    private func batOrb(_ i: inout InputState) -> Bool {
        let c = w.player.chest
        for s in w.enemies.shots.shots where !s.reflected {
            let to = c - s.position, d = to.length
            guard d < 6, simd_dot(to.unit, s.velocity.unit) > 0.9 else { continue }
            guard reacts(100_000 + s.serial, kind: "orb") else { continue }
            if d < 2.3 { steer((-to).flat.unit * 0.3, &i); i.attackPressed = press(every: skill.cadence); return true }
        }
        return false
    }

    // MARK: Healing

    /// Walk to a petal in sight when hurt.
    func heal() -> InputState? {
        guard w.player.health < w.progress.maxHealth - 1 else { petal = nil; return nil }
        if w.time > petalCheck {
            petalCheck = w.time + 0.5
            petal = w.buildScene().instances.filter { $0.mesh == .petal }.map(\.transform.position)
                .filter { simd_distance($0, p) < 11 && walkable(to: Vec3($0.x, p.y, $0.z)) }.min { simd_distance($0, p) < simd_distance($1, p) }
        }
        guard let q = petal else { return nil }
        var i = InputState(); steer(safe((q - p).flat.unit), &i)
        return i
    }

    // MARK: Gate guardians

    /// Puts what the level does not hold yet into the satchel, and spends glimmers the way a player might have by now.
    func prepare(for g: Guardian, items: Bool = true, upgrades: Int? = nil) {
        if items {
            for k in g.needs where !w.progress.keyItems.contains(k) {
                w.progress.keyItems.insert(k)
                if verbose { let placed = w.level.objects.contains { "\($0.kind)".contains("\(k)") }; print("  granted \(k.title)\(placed ? " (placed in the level, but walked past)" : " (not placed yet)")") }
            }
            if !w.progress.tools.contains(g.needsTool) { w.progress.tools.insert(g.needsTool) }
        }
        let cap = upgrades ?? [2, 5, 9][g.rawValue], order: [Upgrade] = [.staff, .kindle, .coat, .ember, .bellows, .seed]
        if upgrades != nil { w.progress.glimmers = max(w.progress.glimmers, w.progress.spentGlimmers + 600) }
        while w.progress.upgrades.values.reduce(0, +) < cap, let u = order.filter({ w.progress.price(of: $0) != nil }).min(by: { w.progress.price(of: $0)! < w.progress.price(of: $1)! }), w.progress.buy(u) {}
    }

    /// Reads the floor, dodges, and otherwise does what the opening asks for.
    func battle(_ g: GateGuardian) -> InputState {
        var i = InputState()
        guard !w.player.controlLocked, w.phase == .playing else { return i }
        let to = (g.position - p).flat, d = to.length, dir = to.unit, side = Vec3(-dir.z, 0, dir.x)
        for r in w.enemies.hazards.rings {
            let gap = (p - r.center).flat.length - r.radius
            if gap > 0, gap < 6, reacts(300_000 + r.serial, after: -0.1, kind: "ring"), gap < 0.5 + r.speed * 0.2, w.player.grounded { i.jumpPressed = true }
        }
        if !w.player.grounded { i.jumpHeld = true }
        if let m = w.enemies.hazards.marks.filter({ !$0.struck && (p - $0.center).flat.length < $0.radius + 0.6 }).min(by: { $0.delay - $0.age < $1.delay - $1.age }), reacts(310_000 + m.serial, kind: "mark") {
            let out = (p - m.center).flat
            steer(safe(out.length > 0.15 ? out.unit : side), &i); holding = nil
            if m.delay - m.age < 0.22, dashOK(out.unit) { i.dashPressed = press(every: 0.5) }
            return i
        }
        if batOrb(&i) { holding = nil; return i }
        if g.warning, reacts(320_000 + g.phase, kind: "stomp") {
            if d < 3.4, g.who == .meadow { i.attackPressed = press(every: 0.3); steer(dir * 0.2, &i); return i }
        }
        if let m = w.enemies.enemies.filter({ $0.alive && ($0.position - p).flat.length < 4 }).min(by: { simd_distance($0.position, p) < simd_distance($1.position, p) }), !g.isOpen { return merge(fight(m), jump: i) }
        if g.act == .closing, d < 3.5 { steer(safe(-dir), &i); return i }
        func within(_ q: Vec3, _ lo: Float, _ hi: Float) -> Bool {
            let t = (q - p).flat; if t.length > hi { steer(safe(t.unit), &i) } else if t.length < lo { steer(safe(-t.unit), &i) } else { return true }
            return false
        }
        switch g.answer {
        case .strike(let q): let t = (q - p).flat; strike(t.unit, t.length, reach: 2.4, &i)
        case .ember(let q): if within(q, 2.5, 9) { useTool(.emberToss, at: q, &i) }
        case .gust(let q): if within(q, 0, 3.6) { useTool(.gustBellows, at: q, &i) }
        case .seed(let q): if within(q, 2.2, 7) { useTool(.burstSeed, at: q, &i) }
        case .charge: if holding != nil || within(g.position, 2.4, 9) { charged(toward: dir, &i) }
        case .none:
            if let h = heal() { return merge(h, jump: i) }
            let home = (g.arena.center - p).flat
            steer(home.length > g.arena.radius - 1.5 ? safe(home.unit) : d < 4 ? safe(-dir) : safe(side) * 0.4, &i)
        }
        return i
    }

    // MARK: The Snuffer

    func duel(_ b: BossSnuffer) -> InputState {
        var i = InputState()
        let to = (b.position - p).flat, d = to.length, dir = to.unit, side = Vec3(-dir.z, 0, dir.x)
        for r in b.rings {
            let gap = (p - r.center).flat.length - r.radius
            if gap > 0, gap < 6, reacts(200_000 + r.serial, after: -0.1, kind: "ring"), gap < 2.1, w.player.grounded { i.jumpPressed = true }
        }
        if !w.player.grounded { i.jumpHeld = true }
        if (p - b.center).flat.length > b.dry - 0.8, !b.isOpen { steer((b.center - p).flat.unit, &i); return i }                       // out of the ink
        if batOrb(&i) { return i }
        func attack(_ q: Vec3, reach: Float) { let t = (q - p).flat; strike(t.unit, t.length, reach: reach, &i) }
        let minion = w.enemies.enemies.filter { $0.alive && (($0.position - p).flat.length < 5) }.min { simd_distance($0.position, p) < simd_distance($1.position, p) }
        switch b.act {
        case .exposed: attack(b.corePoint, reach: 2.1)
        case .closing: if reacts(1, kind: "closing") || d < 1 { steer(safe(d < 5 ? -dir : .zero), &i) }
        case .slam:
            let h = b.hands[b.active].position
            if b.stage == .stuck { if b.time > 0.25, (h - p).flat.length < 6 { attack(h, reach: 2.1) } }
            else if reacts(10 + b.active, kind: "slam") { let out = (p - h).flat; steer(safe((out.length > 0.4 ? out.unit : side) + side * 0.8 - dir * (d < 5 ? 0.8 : -0.2)), &i) }
        case .sweep:
            let h = b.hands[b.active].position
            if b.stage == .drop, reacts(20 + b.active, after: -0.2, kind: "sweep"), (h - p).flat.length < 4.6, w.player.grounded { i.jumpPressed = true }
            if b.stage != .drop { steer(d < 4.5 ? safe(-dir) : .zero, &i) }
            if b.stage == .stuck, b.time > 0.2, (h - p).flat.length < 5 { attack(h, reach: 2.1) }
        case .toll: steer(d < 6 ? safe(-dir) : .zero, &i)
        case .volley: if reacts(4, kind: "volley") { steer(d < 5 ? safe(-dir) : .zero, &i) }
        case .inhale:
            if w.progress.tools.contains(.burstSeed), b.time > 1, b.time < 3.6, d < 9.5, reacts(5, kind: "inhale") { useTool(.burstSeed, at: b.position, &i) }
            else { steer(safe(-dir), &i) }
        case .think, .summon, .shift:
            if let m = minion { return merge(fight(m), jump: i) }
            if let h = heal() { return merge(h, jump: i) }
            steer(d < 5 ? safe(-dir) : d > 8 ? safe(dir) : safe(side) * 0.4, &i)
        default: break
        }
        if let m = minion, b.act == .volley || b.act == .slam && b.stage == .stuck { return merge(fight(m), jump: i) }
        return i
    }
    private func merge(_ a: InputState, jump b: InputState) -> InputState { var r = a; r.jumpPressed = r.jumpPressed || b.jumpPressed; r.jumpHeld = r.jumpHeld || b.jumpHeld; return r }

    /// Plays the boss from wherever the hero stands until it is beaten. Returns seconds of actual fighting.
    @discardableResult func beatBoss(limit: Float = 600, until: (BossSnuffer) -> Bool = { $0.isDefeated }) -> Float {
        guard let b = w.enemies.boss else { return 0 }
        var spent: Float = 0, t: Float = 0
        while !until(b), t < limit {
            t += Self.dt
            if w.enemies.bossStatus != nil, w.phase == .playing { spent += Self.dt; step(w.player.controlLocked ? InputState() : duel(b)) }
            else if w.phase == .playing, p.z > porch.z + 6 {                       // sent back to an earlier checkpoint
                let was = w.time; playRoute(from: w.level.path.indices.min { simd_distance(w.level.path[$0].position, p) < simd_distance(w.level.path[$1].position, p) } ?? 0); t += w.time - was
            } else { step(walkIn()) }
        }
        return spent
    }
    /// From the porch checkpoint up the stairs into the arena.
    private var porch: Vec3 { w.level.checkpoints.min { simd_distance($0.position, Anchor.hearthCenter) < simd_distance($1.position, Anchor.hearthCenter) }!.position }
    private func walkIn() -> InputState {
        guard w.phase == .playing else { return InputState() }
        var i = InputState(); let hub = Anchor.hearthCenter
        steer(((p.z > hub.z + 21 && abs(p.x - hub.x) > 0.6 ? Vec3(hub.x, 0, p.z - 0.8) : hub) - p).flat.unit, &i)
        return i
    }
    /// After the win: walk round to the last lantern and light it.
    func lightLast() -> Bool {
        guard let l = w.level.objects.first(where: { if case .greatLantern(3) = $0.kind { true } else { false } }) else { return false }
        for n in 0..<2400 where w.phase != .victory {
            var i = InputState(); let to = (l.position - p).flat
            if to.length > 2.6 { steer(safe(to.unit), &i) } else { i.interactPressed = n % 40 == 0 }
            step(i)
        }
        return w.phase == .victory
    }
}

extension FightPilot {
    /// One frame of walking to a sleeping keeper's arena, along the route when far away.
    func approach(_ g: GateGuardian) {
        let goal = g.gate + g.out * 3
        if (p - goal).flat.length < 16, abs(p.y - goal.y) < 2.5, walkable(to: Vec3(goal.x, p.y, goal.z)) || (p - goal).flat.length < 5 { var i = InputState(); steer(safe((goal - p).flat.unit), &i); step(i); return }
        let l = w.level.path, was = w.time
        playRoute(from: l.indices.min { simd_distance(l[$0].position, p) < simd_distance(l[$1].position, p) }!, limit: 60, stopFor: g)
        if w.time == was { step(InputState()) }
    }

    // MARK: The whole route, with everything alive

    /// Follows LevelData.path from `start`, fighting on the way, until the arena wakes. Returns nodes given up on.
    @discardableResult func playRoute(from start: Int = 0, limit: Float = 1500, stopFor keeper: GateGuardian? = nil) -> [Int] {
        let path = w.level.path
        var i = start, skipped: [Int] = [], t: Float = 0, jumps = 0, dashed = false, began = w.time, deadEnds = 0
        var enter = 0
        func arrive(_ n: Int) { i = n; t = 0; jumps = 0; dashed = false }
        while i < path.count, w.time - began < limit {
            if let g = w.enemies.guardian {                                        // someone holds the gate
                if keeper != nil { break }
                if meeting != g.who { meeting = g.who; prepare(for: g.who); bouts.append((g.who, 0, hurts.count, deaths.count)) }
                bouts[bouts.count - 1].seconds += Self.dt; step(battle(g)); t = 0
                if w.enemies.guardian == nil, w.phase == .playing { arrive(path.indices.min { simd_distance(path[$0].position, p) < simd_distance(path[$1].position, p) } ?? i) }
                continue
            }
            if w.enemies.boss?.status != nil { break }
            if w.phase == .fallen {                                                // back at a checkpoint: pick the route up from there
                while w.phase == .fallen { step(InputState()) }
                let n = path.indices.filter { $0 <= max(i, enter) }.min { simd_distance(path[$0].position, p) < simd_distance(path[$1].position, p) } ?? i
                arrive(n); deadEnds += 1
                if deadEnds > 40 { break }
                continue
            }
            let node = path[i], riding: Bool = if case .ride = node.move { true } else { false }
            if w.player.grounded, !riding, jumps == 0 {
                if let e = threat() {
                    step(fight(e)); t = 0
                    if threat() == nil {                                           // wandered off while fighting
                        let back = (max(i - 6, 0)...i).last { n in
                            if case .ride = path[n].move { return false }
                            return abs(path[n].position.y - p.y) < 1.2 && walkable(to: path[n].position)
                        }
                        if let back { arrive(back) }
                    }
                    continue
                }
                if let h = heal() { step(h); t += Self.dt; if t < 6 { continue } }
            }
            let done = follow(node, dock: path[max(i - 1, 0)].position, t: t, jumps: &jumps, dashed: &dashed)
            t += Self.dt; enter = max(enter, i)
            if done { arrive(i + 1); continue }
            if t > 30 {
                skipped.append(i)
                if verbose { print("  gave up on node \(i) \(node.move) at \(p), wanted \(node.position)") }
                let n = min(riding ? i + 1 : i, path.count - 1)
                w.player.teleport(to: path[n].position + Vec3(0, 0.1, 0), yaw: w.player.yaw); w.camera.snap(behind: w.player); arrive(n + 1)
            }
        }
        began = 0
        return skipped
    }

    /// One frame of walking, hopping or riding toward a node. True on arrival.
    private func follow(_ node: PathNode, dock: Vec3, t: Float, jumps: inout Int, dashed: inout Bool) -> Bool {
        var i = InputState(), done = false, walk = true
        let to = node.position - p, flat = to.flat.length, grounded = w.player.grounded
        switch node.move {
        case .waitFor(let id):
            if let q = w.objects.platformPosition(id: id), (q - node.position).length < 1.2 { done = true }
            walk = grounded && flat > 0.3 && w.collision.raycast(origin: p + to.flat.unit * 0.8 + Vec3(0, 0.5, 0), direction: Vec3(0, -1, 0), maxDistance: 1.2) != nil
        case .ride(let id):
            walk = false
            if let q = w.objects.platformPosition(id: id) {
                let on = grounded && (p - q).flat.length < 1.9 && abs(p.y - q.y) < 0.5, d = (q - p).flat
                if on, (q - node.position).flat.length < 0.8, abs(q.y - node.position.y) < 0.6 { done = true }
                if !on, grounded, d.length > 3.4 { steer((dock - p).flat.length > 0.3 ? (dock - p).flat.unit * 0.6 : .zero, &i); step(i); return false }     // missed it: wait for the next one
                if d.length > 0.35 { steer(d.unit * min(1, d.length), &i) }
                if !on, grounded, q.y - p.y > 0.3 || d.length > 2.2 { i.jumpPressed = true }
                i.jumpHeld = !grounded || i.jumpPressed
            }
        default: break
        }
        if walk, flat > 0.12 {
            let want = to.flat - (grounded ? .zero : w.player.velocity.flat * 0.16)
            steer(want.unit * min(1, max(want.length / 0.8, grounded ? 0.35 : 0)), &i)
            let hops = switch node.move { case .jump: 1; case .doubleJump, .dashJump: 2; default: 0 }
            if hops > 0, flat > 0.5 {
                i.jumpHeld = true
                let ahead = w.collision.raycast(origin: p + to.flat.unit * 0.55 + Vec3(0, 0.5, 0), direction: Vec3(0, -1, 0), maxDistance: 1.4)
                let wall = w.collision.raycast(origin: p + Vec3(0, 0.4, 0), direction: to.flat.unit, maxDistance: 1)
                if grounded, jumps == 0, ahead == nil || wall != nil || flat < 3 || t > 1.5 { i.jumpPressed = true; jumps = 1 }
                else if !grounded, jumps == 1, hops == 2, w.player.velocity.y < 1 { i.jumpPressed = true; jumps = 2 }
                else if grounded, jumps > 0, t > 0.3, w.player.velocity.y <= 0 { jumps = 0; dashed = false }
                if case .dashJump = node.move, jumps == 2, !dashed, w.player.velocity.y < 1 { i.dashPressed = true; dashed = true }
            }
        }
        operate(&i); step(i)
        if case .ride = node.move { return done }
        if case .waitFor = node.move { return done }
        return (p - node.position).flat.length < 0.7 && abs(p.y - node.position.y) < 0.9 && w.player.grounded && chore(at: node.position) == nil
    }

    /// A lantern, chest, rock, pinwheel or brazier near `q` that still needs doing.
    private func chore(at q: Vec3) -> ObjectSpawn? {
        let g = w.progress
        return w.level.objects.first { o in
            let d = (o.position - q).flat.length
            guard d < 4, abs(o.position.y - q.y) < 4 else { return false }
            return switch o.kind {
            case .greatLantern(let n): d < 3.2 && n < 3 && !g.litLanterns.contains(n)
            case .chest(let k): d < 2.2 && !g.tools.contains(k)
            case .crackedRock: g.tools.contains(.burstSeed) && !g.collected.contains(o.id)
            case .pinwheel: d < 3 && g.tools.contains(.gustBellows) && !g.collected.contains(o.id)
            case .brazier: d < 3 && g.tools.contains(.emberToss) && !g.collected.contains(o.id)
            default: false
            }
        }
    }
    private func operate(_ i: inout InputState) {
        guard w.player.grounded, let o = chore(at: p) else { return }
        switch o.kind {
        case .crackedRock: i.move = .zero; useTool(.burstSeed, at: o.position, &i)
        case .pinwheel: i.move = .zero; useTool(.gustBellows, at: o.position, &i)
        case .brazier: i.move = .zero; useTool(.emberToss, at: o.position, &i)
        default: i.interactPressed = fmodf(w.time, 0.7) < Self.dt + 0.001
        }
    }
}
