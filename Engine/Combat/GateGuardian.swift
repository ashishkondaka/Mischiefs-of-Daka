import Foundation
import simd

/// The keeper of a gate road. Lighting the region's great lantern wakes it; it waits in front of its gate and holds the gate shut.
/// Every phase has the same shape: take its defence apart with what the region gave you, then strike the bared heart.
/// It cannot be hurt any other way, it never follows, and it is freed rather than killed.
/// Shared flow is here; what makes each one itself is in GuardianDefence.swift, how they look in GuardianLooks.swift.
final class GateGuardian {
    enum Act { case asleep, intro, think, marks, volley, stomp, summon, gale, open, closing, shift, freeing, free }
    /// What would help right now. Drives the hints and the test pilot.
    enum Answer { case none, strike(Vec3), ember(Vec3), gust(Vec3), seed(Vec3), charge }
    struct Root { var at: Vec3, health = 2, flash: Float = 0, age: Float = 0, jolt = Jolt() }
    struct Echo { var position: Vec3, yaw: Float = 0, fade: Float = 1 }

    let who: Guardian, id: Int
    let gate: Vec3, out: Vec3, gateYaw: Float                 // `out` points from the gate into the arena
    private(set) var act = Act.asleep
    var time: Float = 0
    private(set) var phase = 1, defeats = 0
    var health: Int
    static let phases = 3
    var phaseHealth: Int { [17, 20, 24][who.rawValue] }
    var maxHealth: Int { phaseHealth * Self.phases }

    // Shared with the defence and drawing files
    var position: Vec3, yaw: Float, clock: Float = 0
    var arena = Arena()
    var step = 0                                               // how much of the defence has been taken apart
    var roots: [Root] = [], thorns = 0, thornsBurn: Float = 0, thornFlash: Float = 0
    var echoes: [Echo] = [], trueOne = 0, choirTurn: Float = 0, revealed: Float = 0, veil: Float = 1
    var lowered: Float = 0, wind = Vec3.zero, windStrength: Float = 0
    var beam: (from: Vec3, to: Vec3, age: Float)?, noteAge: Float = 10, noteAt = Vec3.zero
    var count = 0, pulse: Float = 0, flash: Float = 0, squash: Float = 0, squashSpeed: Float = 0, rage: Float = 0, arms: Float = 0, jolt = Jolt()
    private var pattern = 0, away: Float = 0, met = false, lockedPlayer = false, told: [String: Float] = [:], stepClock: Float = 0
    private var hitGuard: Float = 0, lastSource: HitSource?, openLength: Float = 0, bitten = 0
    var layers = 0                                             // veils or patches still to go before the heart is bare
    var verses = 0, need = 0                                   // attacks seen through since the last answer, and how many it takes
    var mendClock: Float = 0, fence: Float = 0, diveAt = Vec3.zero
    private(set) var hold: Float = 1                           // 1 while it grips the gate, sinks to 0 once freed
    private var sealed = false, roused: Float = -1, surveyed = false

    init(_ who: Guardian, gate: Vec3, yaw: Float) {
        self.who = who; self.gate = gate; gateYaw = yaw; out = -yawForward(yaw); id = 950_000 + who.rawValue * 100
        health = 0; position = gate; self.yaw = yawOf(-yawForward(yaw))
        health = maxHealth; position = seat
        if who == .cliffs { position.y += 0.9 }
    }

    // MARK: Facts others need

    var name: String { switch who { case .meadow: "The Hedgeward"; case .grotto: "The Murmur"; case .cliffs: "Old Bluster" } }
    var title: String { switch who { case .meadow: "Keeper of the Wood Gate"; case .grotto: "The Voice of a Thousand Loudspeakers"; case .cliffs: "The Kite That Lost Its String" } }
    var engaged: Bool { act != .asleep && act != .free }
    var isFreed: Bool { act == .freeing || act == .free }
    var fighting: Bool { engaged && act != .freeing && act != .intro }
    var isOpen: Bool { act == .open }
    var status: BossStatus? { engaged ? BossStatus(name: name, health: health, maxHealth: maxHealth, phase: phase) : nil }
    var seat: Vec3 { gate + out * (who == .meadow ? 2.1 : 2.6) }
    var facing: Vec3 { yawForward(yaw) }
    /// The one part that can be hurt, once it is bare.
    var heart: Vec3 { position + facing * (who == .meadow ? 1.05 : 0.5) + Vec3(0, who == .meadow ? 1.35 : who == .grotto ? 1.0 : 0.35, 0) }
    var framing: Vec3 { position + Vec3(0, who == .cliffs ? -0.4 : 1, 0) }
    /// Seconds a warning stays readable; every defeat and every earlier phase makes it more generous.
    var tempo: Float { [1, 0.88, 0.78][phase - 1] + Float(min(defeats, 3)) * 0.07 }

    /// Flat ground in front of the gate, found once by feeling for it, so an arena may be reshaped without telling anyone.
    struct Arena {
        var cells: [Vec3] = [], center = Vec3.zero, radius: Float = 6
        func nearest(_ p: Vec3) -> Vec3 { cells.min { simd_distance_squared($0, p) < simd_distance_squared($1, p) } ?? p }
        /// `n` places far from each other and from `keepOff`, between `lo` and `hi` metres from `p`.
        func spread(_ n: Int, round p: Vec3, from lo: Float, to hi: Float) -> [Vec3] {
            var pool = cells.filter { let d = simd_distance($0, p); return d > lo && d < hi }, picked: [Vec3] = []
            if pool.count < n { pool = cells }
            while picked.count < n, let far = pool.max(by: { a, b in score(a, picked, p) < score(b, picked, p) }) { picked.append(far) }
            return picked
        }
        private func score(_ c: Vec3, _ picked: [Vec3], _ p: Vec3) -> Float { (picked.map { simd_distance($0, c) }.min() ?? 9) + 0.2 * simd_distance(c, p) }
    }
    private func survey(_ world: World) {
        surveyed = true
        let side = yawRight(gateYaw), w = 33, h = 27, base = gate.y
        var y = [Float?](repeating: nil, count: w * h), reached = [Bool](repeating: false, count: w * h)
        for j in 0..<h { for i in 0..<w {
            let p = gate + side * Float(i - 16) + out * (Float(j) + 1.2)
            if let g = world.collision.raycast(origin: Vec3(p.x, base + 2.2, p.z), direction: Vec3(0, -1, 0), maxDistance: 3.6), g.normal.y > 0.85, abs(g.point.y - base) < 1.2 { y[j * w + i] = g.point.y }
        } }
        var queue = [w + 16]; reached[w + 16] = true
        while let k = queue.popLast() {
            for (di, dj) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                let i = k % w + di, j = k / w + dj
                guard i >= 0, i < w, j >= 0, j < h, !reached[j * w + i], let a = y[k], let b = y[j * w + i], abs(a - b) < 0.45 else { continue }
                reached[j * w + i] = true; queue.append(j * w + i)
            }
        }
        arena = Arena()
        // Open floor is where the ground goes on for two metres almost all round; that leaves out rims, and whatever lies beyond a bridge.
        func roomy(_ i: Int, _ j: Int, _ r: Int, _ need: Int) -> Bool {
            var n = 0
            for dj in -r...r { for di in -r...r where (0..<h).contains(j + dj) && (0..<w).contains(i + di) && reached[(j + dj) * w + i + di] { n += 1 } }
            return n >= need
        }
        var rim: [Vec3] = []
        for j in 0..<h { for i in 0..<w where reached[j * w + i] {
            let p = gate + side * Float(i - 16) + out * (Float(j) + 1.2), q = Vec3(p.x, y[j * w + i]!, p.z)
            if j > 11, world.rides.index.road(at: q, reach: 2) != nil { continue }                 // the road that leads here is not part of it
            if roomy(i, j, 2, j < 2 ? 15 : 22) { arena.cells.append(q) } else if roomy(i, j, 1, j < 1 ? 6 : 8) { rim.append(q) }
        } }
        if let first = arena.cells.min(by: { simd_distance_squared($0, seat) < simd_distance_squared($1, seat) }) {      // and whatever lies beyond a bridge
            var part = [first], rest = arena.cells.filter { $0 != first }, k = 0
            while k < part.count { let c = part[k]; k += 1; rest.removeAll { let near = simd_distance_squared($0, c) < 1.3; if near { part.append($0) }; return near } }
            arena.cells = part + rim.filter { r in part.contains { simd_distance_squared($0, r) < 1.3 } }
        } else { arena.cells = [seat + out * 2] }
        arena.center = arena.cells.reduce(.zero, +) / Float(arena.cells.count)
        arena.radius = (arena.cells.map { simd_distance($0, arena.center) }.max() ?? 5) + 0.8
    }

    // MARK: Frame

    /// Shuts the gate and feels the floor of the arena before anyone comes near. Touches nothing else.
    func prepare(world: World) {
        guard act == .asleep, !surveyed, !world.progress.beatenGuardians.contains(who), !world.progress.litLanterns.contains(who.rawValue + 1),
              (world.level.checkpoints.first { $0.index == world.progress.checkpoint }?.region ?? 0) <= who.rawValue else { return }
        keepGate(world, 0); survey(world)
    }

    func update(world: World, dt: Float) {
        if act == .asleep, world.progress.beatenGuardians.contains(who) { act = .free; hold = 0 }
        if act == .asleep, (world.level.checkpoints.first { $0.index == world.progress.checkpoint }?.region ?? 0) > who.rawValue || world.progress.litLanterns.contains(who.rawValue + 1) {      // a save from before the gates had keepers
            world.progress.beatenGuardians.insert(who); act = .free; hold = 0
        }
        keepGate(world, dt)
        let hero = world.player.position, distance = (hero - gate).length
        guard distance < EnemySystem.activeRange || engaged else { rouse(world, dt); return }
        clock += dt; time += dt; hitGuard -= dt; noteAge += dt
        jolt.run(dt); flash = max(0, flash - dt * 5); thornFlash = max(0, thornFlash - dt * 4)
        squashSpeed += (-squash * 170 - squashSpeed * 9) * dt; squash = clamp(squash + squashSpeed * dt, -0.35, 0.35)
        if beam != nil { beam!.age += dt; if beam!.age > 0.7 { beam = nil } }
        if act == .free { return }
        if !surveyed, distance < 45 { survey(world) }

        let planar = (hero - arena.center).flat.length, level = hero.y - arena.center.y
        if act == .asleep {
            rouse(world, dt)
            if surveyed, world.progress.litLanterns.contains(who.rawValue), world.phase == .playing, !world.player.isDead, planar < arena.radius - 0.3, level > -1, level < 4 { begin(world) }
            pose(world, dt); return
        }
        if engaged, level < -3.5, planar < arena.radius + 9, world.phase == .playing, !world.player.isDead {        // over the edge: the fight's own wind tosses him back, for one petal
            world.player.sweepBack(to: arena.nearest(hero) + Vec3(0, 2.2, 0), world: world)
            world.play(.gust, at: hero); world.particles.emit(.gust, at: hero, direction: .up, scale: 2)
            return
        }
        if act != .freeing {
            away = planar > arena.radius + (who == .cliffs ? 10 : 5) || level < -4 || level > 13 ? away + dt : 0
            if away > 0.9 { return stepAway(world) }
        }
        if fighting { stepClock += dt; hint(world) }
        run(world, dt)
        if act == .free { return }
        pose(world, dt); shoulder(world)
    }

    /// High enough that nobody gets over by kicking off the posts, and in the city wide enough that nobody runs along the house fronts and round their end.
    private var wall: Vec3 { Vec3([12, 44, 24][who.rawValue], 14, 0.8) }
    /// The gate stays shut with or without its door: roots, echoes or wind hold it until the keeper lets go.
    private func keepGate(_ world: World, _ dt: Float) {
        let key = id + 99
        if hold > 0.5, !sealed {
            sealed = true
            var b = MeshBuilder(); b.box(wall, bevel: 0, .init(.zero), .translation(Vec3(0, wall.y / 2 - 1, 0)))
            world.collision.setDynamic(id: key, mesh: b.mesh, transform: .trs(gate + out * 0.55, yaw: gateYaw))
        } else if hold <= 0.5, sealed { sealed = false; world.collision.setDynamic(id: key, mesh: nil, transform: .identity) }
        if who == .cliffs, hold > 0.5 {                          // nothing stands beside this gate, so the gale itself is the fence
            let to = world.player.position - gate, x = simd_dot(to, yawRight(gateYaw))
            fence -= dt
            if fence <= 0, abs(to.dotted(out)) < 7, abs(to.y) < 6 {
                fence = 0.07; let s: Float = Int(clock * 60) % 2 == 0 ? 1 : -1
                let q = clamp(x + world.enemies.random(-3, 3), -11, 11)
                if abs(q) > 2.3 { world.particles.emit(.gust, at: gate + out * 0.55 + yawRight(gateYaw) * q + Vec3(0, world.enemies.random(0.2, 3), 0), direction: yawRight(gateYaw) * s + Vec3(0, 0.5, 0), scale: 0.8) }
            }
        }
        if isFreed, act == .free || time > 1.4 { hold = max(0, hold - dt * 0.8) }
    }

    /// The lantern has just been lit, far away: tell the player what woke up.
    private func rouse(_ world: World, _ dt: Float) {
        guard act == .asleep, world.progress.litLanterns.contains(who.rawValue) else { roused = 0; return }
        guard roused >= 0 else { return }                       // it was awake already when this session began
        roused += dt
        if roused > 4.2 {
            roused = -1; world.play(.bossRoar, at: gate); world.shake(0.25)
            world.events.append(.banner(title: "\(name) Wakes", subtitle: "Something bars the gate road"))
        }
    }

    private func begin(_ world: World) {
        away = 0; pattern = 0; hold = 1
        if let post = world.level.checkpoints.min(by: { simd_distance($0.position, gate) < simd_distance($1.position, gate) }), world.level.isFurther(post.index, than: world.progress.checkpoint), (post.position - gate).dotted(out) > 0 {
            world.progress.checkpoint = post.index; world.events.append(.checkpoint)
        }
        rebuild(full: true, world)
        if met { enter(.shift); world.play(.bossRoar, at: position); return }
        met = true; enter(.intro)
        world.player.controlLocked = true; lockedPlayer = true
        world.camera.focus(on: position + Vec3(0, 1.8, 0), seconds: 2.6)
        world.play(.gust, at: position)
    }
    private func release(_ world: World) { if lockedPlayer { world.player.controlLocked = false; lockedPlayer = false } }

    /// The hero left: rest, catch a little breath, and pick up again on return.
    private func stepAway(_ world: World) {
        release(world); away = 0
        world.enemies.shots.clear(world: world); world.enemies.hazards.clear(); world.enemies.dismissMinions(world: world)
        health = min(health + phaseHealth / 4, phaseHealth * (Self.phases - phase + 1)); rest()
    }
    private func rest() {
        roots = []; echoes = []; thorns = 0; revealed = 0; lowered = 0; wind = .zero; windStrength = 0; beam = nil; step = 0; rage = 0
        position = seat + Vec3(0, who == .cliffs ? 0.9 : 0, 0); yaw = yawOf(out); act = .asleep; time = 0
    }
    /// The hero was defeated: the phase starts over with a little more patience. A freed keeper stays free.
    func reset(world: World) {
        release(world)
        if isFreed { act = .free; return }
        guard engaged || met else { return }
        if engaged { defeats += 1 }
        met = false; away = 0; health = phaseHealth * (Self.phases - phase + 1); rest()
    }

    // MARK: The fight

    func enter(_ a: Act) {
        if a == .think, [.marks, .volley, .stomp, .summon, .gale].contains(act) { verses += 1 }
        act = a; time = 0; count = 0; pulse = 0
    }
    /// It has had its say, so it can be answered: the fork finds the singer, the vane catches the wind.
    var spent: Bool { verses >= need }
    /// Interrupted: a moment of quiet before the next idea.
    func flinch(_ seconds: Float, world: World) { let v = verses; enter(.think); verses = v; time = -seconds; flash = 0.6; squashSpeed -= 4; world.play(.bossHurt, at: position) }

    private func run(_ world: World, _ dt: Float) {
        let hero = world.player.position
        if act != .open, act != .freeing { yaw = wrapAngle(dampAngle(yaw, yawOf((hero - position).flat), who == .meadow ? 2.2 : 4, dt)) }
        rage = damp(rage, act == .stomp || act == .volley || act == .marks || act == .gale || act == .summon ? 1 : 0, 6, dt)
        tendDefence(world, dt)
        switch act {
        case .asleep, .free: break
        case .intro:
            if count == 0, time > 0.9 {
                count = 1; squashSpeed += 6; world.play(.bossRoar, at: position); world.shake(0.6)
                world.particles.emit(.bossSlam, at: Vec3(position.x, gate.y + 0.1, position.z), scale: 1.2)
                world.events.append(.banner(title: name, subtitle: title))
            }
            if time > 2.6 { release(world); enter(.think); time = -0.4; warn(world) }
        case .think:
            guard time > [1.5, 1.3, 1.1][phase - 1], world.phase == .playing, !world.player.isDead else { return }
            enter(nextAct(world)); aim(world)
        case .marks: updateMarks(world)
        case .volley: updateVolley(world, dt)
        case .stomp: updateStomp(world, dt)
        case .summon:
            if count == 0, time > 0.9 {
                count = 1; squashSpeed += 4; world.play(.bossRoar, at: position)
                for p in arena.spread(phase == 3 ? 2 : 1, round: hero, from: 3, to: 9) { world.enemies.summon(at: p, leash: 14, world: world) }
            }
            if time > 1.6 { enter(.think) }
        case .gale: updateGale(world, dt)
        case .open:
            pulse -= dt
            if pulse <= 0 { pulse = 0.12; world.particles.emit(.emberTrail, at: heart, scale: 1.2, tint: Vec3(1.7, 1.0, 0.4)) }
            if time > openLength { enter(.closing) }
        case .closing:
            if count == 0 { count = 1; world.play(.enemyAlert, at: position) }
            if count == 1, time > 0.95 { count = 2; burstOut(world); rebuild(full: false, world) }
            if time > 1.3 { enter(.think) }
        case .shift:
            if count == 0, time > 0.45 {
                count = 1; world.shake(0.5); squashSpeed += 6; world.play(.bossRoar, at: position); burstOut(world)
                if world.player.health < world.progress.maxHealth { world.objects.drop(.petal, count: 1, at: position + facing * 2 + Vec3(0, 1, 0)) }
            }
            if time > 1.5 { enter(.think) }
        case .freeing: updateFreeing(world, dt)
        }
    }
    private func burstOut(_ world: World) {
        world.play(.bossSlam, at: position); world.shake(0.35); squashSpeed += 5
        let floor = Vec3(position.x, arena.center.y, position.z)
        world.particles.emit(.bossSlam, at: floor, scale: 1.1); world.enemies.hazards.ring(at: floor, speed: 7, limit: arena.radius * 1.6, style: style)
    }
    var style: Hazards.Style { switch who { case .meadow: .thorns; case .grotto: .spores; case .cliffs: .spark } }

    private func nextAct(_ world: World) -> Act {
        if revealed > 0 { return .marks }; if lowered > 0 { return .volley }          // dazzled: all it can do is flail
        let list: [Act] = switch (who, phase) {
        case (.meadow, 1): [.marks, .stomp, .volley]
        case (.meadow, 2): [.stomp, .summon, .marks, .volley]
        case (.meadow, _): [.stomp, .marks, .volley, .marks, .summon]
        case (.grotto, 1): [.stomp, .volley, .marks]
        case (.grotto, 2): [.volley, .stomp, .marks]
        case (.grotto, _): [.stomp, .marks, .volley, .stomp]
        case (.cliffs, 1): [.marks, .gale, .volley]
        case (.cliffs, 2): [.stomp, .gale, .marks, .volley]
        case (.cliffs, _): [.marks, .stomp, .gale, .volley, .stomp]
        }
        defer { pattern += 1 }
        let next = list[pattern % list.count]
        return next == .summon && world.enemies.minionCount > 0 ? .marks : next
    }

    // MARK: Attacks they share

    private func updateMarks(_ world: World) {
        let waves = revealed > 0 ? 1 : who == .meadow ? phase : min(phase, 2), gap: Float = (who == .meadow ? 2.1 : 1.3) * tempo, hero = world.player.position, floor = arena.center.y
        if count < waves, time > 0.45 + Float(count) * gap {
            count += 1; squashSpeed -= 3; world.play(.enemyAlert, at: position)
            func mark(_ p: Vec3, _ delay: Float, _ r: Float = 1.2) {
                let q = arena.nearest(Vec3(p.x, floor, p.z)); if (q - p).flat.length < 1.1 { world.enemies.hazards.mark(at: Vec3(p.x, q.y, p.z), radius: r, delay: delay * tempo, style: style) }
            }
            switch who {
            case .meadow:                                           // a row of thorns runs towards where he is heading, gapped so a step off the line is safe
                let v = world.player.velocity.flat, lead = v.length > 0.3 ? v.unit * min(v.length * 0.28, 2.2) : Vec3.zero
                let to = (hero + lead - position).flat, l = max(to.length, 1), spacing: Float = 2.65
                let n = Int(min(l + 0.4, 11) / spacing)
                for i in 1...max(n, 2) { mark(position + to / l * (1.9 + Float(i) * spacing), 0.52 + Float(i) * 0.21, 0.7) }
            case .grotto:                                           // spores under the hero and in a loose ring round him
                mark(hero, 0.95)
                let turn = world.enemies.random(0, 6.28)
                for i in 0..<(2 + phase) { mark(hero + yawForward(turn + Float(i) * 6.28 / Float(2 + phase)) * 2.9, 1.1) }
            case .cliffs:                                           // lightning follows his steps
                mark(hero, 0.95, 1.2); mark(hero + world.player.velocity.flat * 0.44, 1.2, 1.2)
            }
        }
        if count >= waves, time > 0.45 + Float(waves) * gap + 0.5 { enter(.think) }
    }

    private func updateVolley(_ world: World, _ dt: Float) {
        let waves = phase == 1 || who == .grotto && revealed <= 0 ? 1 : 2, first: Float = 0.95 * tempo
        pulse -= dt
        if pulse <= 0, count < waves { pulse = 0.08; world.particles.emit(.bossCharge, at: mouth, direction: facing, scale: 0.8) }
        if count < waves, time > first + Float(count) * 0.8 {
            count += 1; squashSpeed += 4
            let fan = who == .grotto ? 1 : phase == 3 ? 5 : 3
            for m in who == .grotto && revealed <= 0 ? echoes.filter({ simd_distance($0.position, world.player.position) > 3.2 }).prefix(phase == 1 ? 2 : 3).map({ $0.position + Vec3(0, 1.3, 0) }) : who == .grotto && simd_distance(position, world.player.position) < 3.2 ? [] : [mouth] {
                let aim = (world.player.chest - m).unit, base = yawOf(aim), flat = max(aim.flat.length, 0.5)
                for i in 0..<fan {
                    let d = yawForward(base + (Float(i) - Float(fan - 1) / 2) * 0.3) * flat
                    world.enemies.shots.fire(from: m, velocity: Vec3(d.x, aim.y, d.z).unit * (6.4 + Float(phase) * 0.5), owner: id, world: world)
                }
            }
        }
        if count >= waves, time > first + Float(waves) * 0.8 + 0.3 { enter(.think) }
    }
    var mouth: Vec3 { position + facing * 0.9 + Vec3(0, who == .cliffs ? 0.2 : who == .grotto ? 1.3 : 1.9, 0) }

    private func updateStomp(_ world: World, _ dt: Float) {
        if who == .cliffs { return updateDive(world, dt) }
        let total = who == .grotto ? phase == 3 ? 2 : 1 : min(phase, 2), first: Float = 0.95 * tempo, gap: Float = 0.95 * tempo
        if count < total, time > first + Float(count) * gap {
            let from = who == .grotto && !echoes.isEmpty ? echoes[(trueOne + count) % echoes.count].position : position + facing * 1.6
            count += 1; squashSpeed -= 6
            let floor = Vec3(from.x, arena.center.y, from.z)
            world.play(.bossSlam, at: floor); world.shake(0.3); world.particles.emit(.bossSlam, at: floor, scale: 0.9)
            world.enemies.hazards.ring(at: floor, speed: 6 + Float(phase) * 0.6, limit: arena.radius * 1.35, style: style)
            if world.phase == .playing, (world.player.position - floor).flat.length < 1.35, world.player.position.y < floor.y + 1.2 { world.player.takeDamage(1, from: position, world: world) }
        }
        if count >= total, time > first + Float(total) * gap + (who == .meadow ? 0.8 : 0.4) { enter(.think) }
    }
    /// Arms (or whatever it has) are up and it can still be stopped with a counter.
    var warning: Bool { act == .stomp && count == 0 && time > 0.25 }

    // MARK: Being hit

    /// Staff lock-on and soft aim: the piece that matters now first.
    func lockOns(_ body: (CombatTarget) -> Void) {
        guard fighting, act != .shift else { return }
        if isOpen { body(CombatTarget(id: id, chest: heart, radius: 0.8, dazed: true)); return }
        partTargets(body)
    }
    func touches(_ p: Vec3, radius r: Float) -> Bool {
        guard fighting else { return false }
        if isOpen { return simd_distance(p, heart) < 0.85 + r }
        return touchesBody(p, r)
    }
    func receive(_ hit: Hit, world: World) -> Bool {
        guard fighting, act != .shift else { return false }
        if isOpen {
            guard hit.source != .gust, simd_distance(hit.center, heart) < hit.radius + 0.85, hitGuard <= 0 || lastSource != hit.source else { return false }
            hitGuard = 0.18; lastSource = hit.source
            hurt(hit.damage, world); return true
        }
        guard defend(hit, world) else { return false }
        if hit.source != .gust, who != .meadow || !hit.source.isStaff || hit.source == .counter { recoil(world) }       // a cut root shivers by itself
        return true
    }
    /// Its own light thrown back in its face: no harm done, but it loses its thread.
    func strikeWithOrb(at p: Vec3, radius: Float, world: World) -> Bool {
        guard fighting, touches(p, radius: radius) else { return false }
        if isOpen { hurt(2, world) } else if act != .shift, act != .closing { flinch(0.9, world: world) }
        world.player.kindle(0.05)
        return true
    }
    private func recoil(_ world: World) { jolt.strike(along: position - world.player.position, force: 0.75, calm: world.camera.reduceMotion) }
    func shiver(_ dt: Float) { jolt.hold(dt); for i in roots.indices { roots[i].jolt.hold(dt) } }
    private func hurt(_ damage: Int, _ world: World) {
        guard damage > 0, act == .open else { return }
        recoil(world)
        let floor = phaseHealth * (Self.phases - phase)
        health = max(health - damage, floor); flash = 1; squashSpeed -= 3
        world.play(.bossHurt, at: position); world.shake(0.1); world.addHitStop(0.05)
        world.particles.emit(.hitSpark, at: heart, scale: 1.4, tint: Vec3(1.7, 1.1, 0.4))
        bitten += damage
        guard health == floor else {
            // it wrenches itself shut: every phase takes two good openings, the hedge's later ones three
            if bitten * (who == .meadow && phase > 1 ? 3 : 2) >= phaseHealth, act == .open, time < openLength - 0.25 {
                time = openLength - 0.25; bitten = 0
                if world.progress.maxHealth - world.player.health > 1 { world.objects.drop(.petal, count: 1, at: position + facing * 2.2 + .up) }      // some of the light it kept comes loose
            }
            return
        }
        world.slowMotion(scale: 0.35, seconds: 0.4); world.camera.kick(1)
        if health == 0 { beginFreeing(world) } else { phase += 1; pattern = 0; rebuild(full: true, world); enter(.shift) }
    }
    /// The defence is down: the heart is bare for a while.
    func openUp(_ world: World) {
        step = 9; stepClock = 0; openLength = 5.6 + Float(min(defeats, 3)) * 0.8; enter(.open); bitten = 0
        revealed = 0; lowered = 0; windStrength = 0; world.enemies.hazards.clear()
        world.play(.bossHurt, at: position); world.shake(0.4); world.slowMotion(scale: 0.4, seconds: 0.3); world.camera.kick(0.8)
        world.particles.emit(.bossCharge, at: heart, scale: 1.4, tint: Vec3(1.7, 1.0, 0.4))
    }

    // MARK: Words

    func advance(to s: Int) { if step != s { step = s; stepClock = 0 } }
    func say(_ speaker: String, _ text: String, every gap: Float, _ world: World) {
        guard clock - (told[text] ?? -999) > gap, world.phase == .playing else { return }
        told[text] = clock; world.events.append(.message(speaker: speaker, text: text))
    }
    /// Something is not in the satchel yet: say what, and that leaving is fine.
    private func warn(_ world: World) {
        let gone = who.missing(world.progress)
        guard !gone.isEmpty else { return }
        let list = gone.count == 1 ? gone[0] : gone.dropLast().joined(separator: ", ") + " and " + gone.last!
        say("Nib", "We cannot free it without the \(list). We can go and look. It will wait, it never leaves its gate.", every: 20, world)
    }
    func lacks(_ item: KeyItem, _ world: World) -> Bool {
        if world.progress.keyItems.contains(item) { return false }
        world.guardianShrugged(who); return true
    }
    private func hint(_ world: World) {
        guard stepClock > 9, act != .open, let h = stepHint(world) else { return }
        stepClock = -6; say(h.0, h.1, every: 14, world)
    }

    // MARK: Freed

    private func beginFreeing(_ world: World) {
        enter(.freeing); release(world); roots = []; thorns = 0; echoes = []
        world.progress.beatenGuardians.insert(who)               // recorded at once, so the win survives anything that follows
        world.enemies.shots.clear(world: world); world.enemies.hazards.clear(); world.enemies.dismissMinions(world: world)
        world.player.invulnerable = max(world.player.invulnerable, 3)
        world.camera.focus(on: position + Vec3(0, 1.4, 0), seconds: 3)
        world.play(.bossRoar, at: position); world.addHitStop(0.12); world.slowMotion(scale: 0.3, seconds: 0.8)
    }
    private func updateFreeing(_ world: World, _ dt: Float) {
        pulse -= dt
        if pulse <= 0 {
            pulse = 0.14
            let p = position + Vec3(world.enemies.random(-1.4, 1.4), world.enemies.random(0.3, 2.8), world.enemies.random(-1.4, 1.4))
            world.particles.emit(.glimmerPop, at: p, scale: 1.4); if time < 1.6 { world.particles.emit(.enemyPoof, at: p, scale: 0.8) }
        }
        if count == 0, time > 1.5 {
            count = 1; let c = position + Vec3(0, 1.4, 0)
            world.particles.emit(.lanternIgnite, at: c, scale: 1.6); world.play(.lantern, at: c); world.play(.gate, at: gate); world.shake(0.4)
            world.objects.drop(.glimmer, count: 12 + who.rawValue * 4, at: c); world.objects.drop(.petal, count: 2, at: c)
            world.events.append(.banner(title: "\(name) Is Free", subtitle: "The gate road is open"))
        }
        if time > 3.2 { act = .free; hold = 0 }
    }
    /// 0 while it is itself, 1 once only the small friendly thing it used to be is left.
    var shrink: Float { act == .free ? 1 : act == .freeing ? smoothstep01((time - 0.9) / 1.4) : 0 }

    // MARK: Body

    /// Nobody stands inside a keeper.
    private func shoulder(_ world: World) {
        guard who != .cliffs || act == .open, act != .freeing else { return }
        for (i, c) in (who == .grotto && !echoes.isEmpty && act != .open ? echoes.map(\.position) : [position]).enumerated() where who != .grotto || i == trueOne || act == .open {
            let hero = world.player, d = (hero.position - c).flat, reach: Float = who == .meadow ? 1.7 : 0.95
            guard d.length < reach, hero.position.y < c.y + 2.4 else { continue }
            var feet = hero.position, v = hero.velocity
            _ = world.collision.moveCapsule(feet: &feet, radius: Tuning.playerRadius, height: Tuning.playerHeight, delta: (d.length > 0.01 ? d.unit : out) * (reach - d.length) * 0.35, velocity: &v, stepHeight: 0.3, snap: hero.grounded ? 0.3 : 0)
            hero.position = feet
        }
    }
    private func pose(_ world: World, _ dt: Float) {
        arms = damp(arms, act == .stomp && count == 0 ? 1 : act == .shift || act == .summon ? 0.9 : act == .marks && time < 0.5 ? 0.6 : act == .open ? -0.35 : 0, act == .stomp ? 7 : 5, dt)
        moveBody(world, dt)
    }
}

extension Vec3 { func dotted(_ o: Vec3) -> Float { simd_dot(self, o) } }
