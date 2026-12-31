import Foundation
import simd

struct BossStatus { var name: String; var health: Int; var maxHealth: Int; var phase: Int }

/// Owns every Gloam, their orbs, the gate guardians and the boss. Behaviour lives in EnemyBrain.swift, GateGuardian.swift and BossSnuffer.swift.
final class EnemySystem {
    private(set) var bossStatus: BossStatus? = nil     // non-nil while the fight is on
    private(set) var enemies: [Enemy] = []             // level spawns first, summoned minions after `spawnCount`
    private(set) var boss: BossSnuffer? = nil
    private(set) var guardians: [GateGuardian] = []    // one per gate, also those already freed
    let shots = EnemyShots(), hazards = Hazards()
    private var breath: Float = 0                      // what is left of the moment after a perfect dodge
    private var sinceGrant: Float = 0                  // spacing between two attacks, whoever makes them
    private static let breathLength: Float = 1.5
    private let spawnCount: Int
    private var nextMinion = 0
    private var near: [Enemy] = []                     // reused every step
    private var rng = SeededRandom(0x61_0A_3B)
    static let activeRange: Float = 70
    /// Summoned gloambs borrow spawn ids no region uses (regions own r*1000 + n, r = 0...3).
    static let minionIDs = 4000..<4032

    init(level: LevelData, progress: Progress) {
        enemies = level.enemies.filter { $0.kind != .boss }.map { Enemy(id: $0.id, kind: Roster.kind(of: $0), at: $0.position, leash: $0.leash) }
        spawnCount = enemies.count
        for e in enemies where progress.collected.contains(e.id) { e.markDefeated() }
        boss = level.enemies.first { $0.kind == .boss }.map { BossSnuffer(spawn: $0, defeated: progress.collected.contains($0.id)) }
        guardians = level.objects.compactMap { o in
            guard case .gate(let r) = o.kind, let g = Guardian(rawValue: r) else { return nil }
            return GateGuardian(g, gate: o.position, yaw: o.yaw)
        }
        near.reserveCapacity(enemies.count + 8)
    }

    // MARK: Frame

    func update(world: World, dt real: Float) {
        // `real` already carries the world's slow motion; on top of it the foes hold still while the hero has his moment.
        breath = max(0, breath - real)
        let dt = real * lerp(1, 0.32, smoothstep01(breath / 0.3))
        let hero = world.player.position
        near.removeAll(keepingCapacity: true); sinceGrant += dt
        for e in enemies where e.visible && simd_distance_squared(e.position, hero) < Self.activeRange * Self.activeRange { near.append(e) }
        for e in near { e.update(world: world, push: separation(of: e, hero: world.player), dt: dt) }
        for g in guardians { g.update(world: world, dt: dt) }
        boss?.update(world: world, dt: dt)
        bossStatus = boss?.status ?? guardian?.status
        shots.update(world: world, dt: dt); hazards.update(world: world, dt: dt)
        if enemies.count > spawnCount { enemies.removeAll { $0.isMinion && !$0.visible } }
    }
    /// The guardians that stand in this world; each one's gate waits for it.
    var gatekeepers: Set<Guardian> { Set(guardians.map(\.who)) }
    /// The gate guardian being fought right now.
    var guardian: GateGuardian? { guardians.first { $0.engaged } }
    /// Where the camera should look during a boss fight.
    var bossPoint: Vec3? { boss?.status != nil ? boss?.position : guardian?.framing }

    /// Soft push away from neighbours and from the hero, so nothing stands inside anything else.
    private func separation(of e: Enemy, hero: Player) -> Vec3 {
        guard e.alive, e.state != .attack, e.state != .airborne else { return .zero }
        var push = Vec3.zero
        func away(from p: Vec3, reach: Float) {
            let d = (e.position - p).flat, l = d.length
            guard l < reach else { return }
            push += (l > 1e-3 ? d / l : yawForward(Float(e.id))) * (reach - l) * 7
        }
        for o in near where o !== e && o.alive && abs(o.position.y - e.position.y) < 1.2 { away(from: o.position, reach: e.traits.radius + o.traits.radius + 0.1) }
        if abs(hero.position.y - e.position.y) < 1 { away(from: hero.position, reach: e.traits.radius + Tuning.playerRadius) }
        let l = push.length
        return l > 4 ? push * (4 / l) : push
    }

    // MARK: Taking turns

    /// May this one attack now? Returns how much longer than usual its warning has to be, nil when it must wait.
    /// Only a few press in at once, never twice in the same breath, and whoever stands outside the picture waits longer and warns longer.
    func grant(_ e: Enemy, world: World) -> Float? {
        let hero = world.player
        guard sinceGrant > [0.85, 0.6, 0.45][e.tier], hero.invulnerable < 0.35, breath == 0, hero.action.move != .flare else { return nil }
        let busy = near.reduce(0) { $0 + ($1 !== e && $1.alive && ($1.state == .windup || $1.state == .attack) ? 1 : 0) }
        guard busy < (e.tier == 0 || bossStatus != nil ? 1 : 2) else { return nil }
        let seen = world.camera.sees(e.chest)
        guard seen || e.waiting > 1.2 else { return nil }
        sinceGrant = 0
        return seen ? 1 : 1.5
    }
    /// -1...1: which way round the hero has more room for `e`.
    func crowding(_ e: Enemy, side: Vec3, hero: Vec3, world: World) -> Float {
        var way: Float = 0
        for o in near where o !== e && o.alive && !o.flies && o.state != .patrol {
            let a = (e.position - hero).flat.unit, b = (o.position - hero).flat, l = b.length
            guard l < 6, l > 0.1 else { continue }
            let close = simd_dot(a, b / l)
            if close > 0.1 { way += (simd_dot(side, b) > 0 ? -1 : 1) * close }
        }
        return clamp(way, -1, 1)
    }
    /// The nearest foe a drizzle would shelter behind.
    func friend(of e: Enemy) -> Enemy? {
        near.filter { $0 !== e && $0.alive && $0.kind != .drizzle && $0.state != .patrol && $0.state != .goHome && simd_distance($0.position, e.position) < 11 }
            .min { simd_distance($0.position, e.position) + $0.courage < simd_distance($1.position, e.position) + $1.courage }
    }
    func spread(fireFrom e: Enemy, reach: Float, limit: Int, world: World) {
        var left = limit
        for o in near.sorted(by: { simd_distance($0.chest, e.chest) < simd_distance($1.chest, e.chest) }) where left > 0 && o !== e && o.alive && !o.burning && simd_distance(o.chest, e.chest) < reach {
            for k in 1...4 { world.particles.emit(.emberTrail, at: lerp(e.chest, o.chest, Float(k) / 4), scale: 1.4) }
            o.ignite(world: world, leap: false); left -= 1
        }
    }

    /// A fully charged swing was let go: in front of a gate keeper the region's key item answers it.
    func useKeyItem(world: World) { guardian?.useKeyItem(world: world) }

    // MARK: Lock-on and answers

    /// 0...1 of the held breath after a perfect dodge.
    var focus: Float { breath / Self.breathLength }
    func holdBreath() { breath = Self.breathLength }

    private func eachTarget(_ body: (CombatTarget) -> Void) {
        for e in near where e.alive {
            body(CombatTarget(id: e.id, chest: e.chest, radius: e.traits.radius, dazed: e.state == .stunned || e.state == .flipped, airborne: e.state == .airborne || e.flies, warning: e.warning))
        }
        guardian?.lockOns(body); boss?.lockOns(body)
    }
    /// The foe a blow should go for: where the stick points, else what he faces, with a preference for the one already being fought.
    func lock(from p: Vec3, stick: Vec3?, facing: Vec3, range: Float, current: Int?, airborne: Bool = false) -> CombatTarget? {
        var best: CombatTarget?, score = Float.infinity
        eachTarget { t in
            let to = t.chest - p, d = to.flat.length - t.radius
            guard d < range, abs(to.y) < (airborne ? 3.2 : 1.9) else { return }
            let along = simd_dot(to.flat.unit, stick ?? facing)
            guard along > (stick != nil ? 0.35 : d < 1.6 ? -0.4 : 0.1) else { return }
            var s = max(d, 0) + (1 - along) * (stick != nil ? 5 : 2.4)
            if t.id == current { s -= stick == nil ? 2 : 0.7 }
            if t.dazed { s -= 0.5 }
            if airborne, t.airborne { s -= 1.5 }
            if s < score { score = s; best = t }
        }
        return best
    }
    func target(_ id: Int) -> CombatTarget? {
        var found: CombatTarget?
        eachTarget { if $0.id == id { found = $0 } }
        return found
    }
    /// A foe whose warning star is up and close enough to be answered with a counter.
    func counterable(from p: Vec3, range: Float) -> CombatTarget? {
        var best: CombatTarget?, near = range
        eachTarget { t in let d = (t.chest - p).flat.length - t.radius; if t.warning, d < near, abs(t.chest.y - p.y) < 2.2 { near = d; best = t } }
        return best
    }
    /// The middle of the small Gloams currently hunting the hero, for the camera.
    func scuffle(near p: Vec3) -> Vec3? {
        var sum = Vec3.zero, n: Float = 0
        for e in near where e.alive && e.state != .patrol && e.state != .goHome && simd_distance(e.position, p) < 9 { sum += e.position; n += 1 }
        return n > 0 ? sum / n : nil
    }

    /// Has anybody seen him? Then this is no time for a sprint.
    func isHunting(near p: Vec3, reach: Float = 14) -> Bool {
        bossStatus != nil || near.contains { $0.alive && $0.state != .patrol && $0.state != .goHome && abs($0.position.y - p.y) < 6 && (($0.position - p).flat.length < reach) }
    }
    /// Is anybody close, whether he has seen him or not?
    func isClose(to p: Vec3, reach: Float = 7) -> Bool { near.contains { $0.alive && abs($0.position.y - p.y) < 4 && ($0.position - p).flat.length < reach } }

    func random(_ a: Float, _ b: Float) -> Float { rng.range(a, b) }

    // MARK: Hits

    /// Returns number of enemies damaged/affected.
    @discardableResult func receive(_ hit: Hit, world: World) -> Int {
        var n = shots.reflect(hit, world: world)
        for e in enemies where e.alive && e.receive(hit, world: world) { n += 1 }
        if let g = guardian, g.receive(hit, world: world) { n += 1; world.player.credit() }
        if let boss, boss.receive(hit, world: world) { n += 1; world.player.credit() }
        return n
    }

    /// Does a small moving thing (an ember) touch any living enemy?
    func touches(_ p: Vec3, radius: Float) -> Bool {
        enemies.contains { $0.alive && simd_distance($0.chest, p) < $0.traits.radius + radius } || guardian?.touches(p, radius: radius) == true || boss?.touches(p, radius: radius) == true
    }

    /// A batted orb hits harder than a staff and rings the boss's closed bell.
    func strikeWithOrb(at p: Vec3, radius: Float, direction: Vec3, world: World) -> Bool {
        for e in enemies where e.alive && simd_distance(e.chest, p) < e.traits.radius + radius {
            e.damage(2, shove: direction.flat.unit * 7, world: world)
            return true
        }
        return guardian?.strikeWithOrb(at: p, radius: radius, world: world) == true || boss?.strikeWithOrb(at: p, radius: radius, world: world) == true
    }
    func shotOwnerPoint(_ id: Int) -> Vec3? {
        if let boss, boss.id == id { return boss.orbTarget }
        if let g = guardians.first(where: { $0.id == id }) { return g.framing }
        return enemies.first { $0.id == id && $0.alive }?.chest
    }

    /// Nearest living enemy within range & cone of `dir`, for soft aim. Returns its chest point.
    func nearestTarget(from p: Vec3, direction: Vec3, range: Float) -> Vec3? {
        let dir = direction.flat.unit
        var best: Vec3?, score = Float.infinity
        func consider(_ c: Vec3) {
            let to = c - p, d = to.length
            guard d < range, d > 0.05 else { return }
            let facing = simd_dot(to.flat.unit, dir)
            guard facing > 0.6, abs(to.y) < max(2.5, d * 0.8) else { return }
            let s = d * (2.2 - facing)
            if s < score { score = s; best = c }
        }
        for e in enemies where e.alive { consider(e.chest) }
        guardian?.lockOns { consider($0.chest) }
        boss?.targets(consider)
        return best
    }

    /// If the falling player's feet touch a stompable enemy: damage it and return true (player then bounces).
    func tryStomp(feet: Vec3, radius: Float, world: World) -> Bool {
        for e in enemies where e.alive {
            let top = e.position.y + e.traits.top
            guard feet.y < top + 0.15, feet.y > top - 0.6, (feet - e.position).flat.length < radius + e.traits.radius else { continue }
            if e.kind == .thornback && e.state != .flipped && e.state != .airborne {
                world.player.takeDamage(1, from: e.position, world: world)      // spikes
                return false
            }
            world.particles.emit(.stompBurst, at: Vec3(e.position.x, top, e.position.z))
            if e.kind == .stovegut { e.damage(1, shove: .zero, world: world) } else { e.damage(2, shove: .zero, world: world) }
            world.player.credit(defeated: !e.alive)
            return true
        }
        return boss?.tryStomp(feet: feet, radius: radius, world: world) == true
    }

    /// Distance from `p` to the hero's body axis; compare with playerRadius + your own radius.
    func playerDistance(from p: Vec3, world: World) -> Float {
        let f = world.player.position, y = clamp(p.y, f.y + Tuning.playerRadius, f.y + Tuning.playerHeight - Tuning.playerRadius)
        return simd_distance(p, Vec3(f.x, y, f.z))
    }

    var aliveCount: Int { enemies.reduce(into: 0) { $0 += $1.alive ? 1 : 0 } + (boss?.isDefeated == false ? 1 : 0) }
    /// Inward tug of the boss's breath at `p`, zero when it is not inhaling. Seeds feel it too.
    func inhale(at p: Vec3) -> Vec3 { boss?.inhale(at: p) ?? .zero }
    /// True when `p` is deep enough in the breath to be swallowed.
    func swallows(_ p: Vec3) -> Bool { boss?.swallows(p) == true }

    // MARK: Minions

    var minionCount: Int { enemies.reduce(into: 0) { $0 += $1.isMinion && $1.alive ? 1 : 0 } }
    func summon(at p: Vec3, leash: Float, world: World) {
        let id = Self.minionIDs.lowerBound + nextMinion % Self.minionIDs.count
        nextMinion += 1
        guard !enemies.contains(where: { $0.id == id }) else { return }
        let e = Enemy(id: id, kind: .gloamb, at: p, leash: leash, minion: true)
        enemies.append(e); e.startAlert(world: world)
        world.particles.emit(.enemyPoof, at: p + Vec3(0, 0.4, 0))
    }
    /// Any kind, anywhere, for scenes and tests. It does not come back once defeated.
    @discardableResult func place(_ kind: GloamKind, at p: Vec3, leash: Float = 12) -> Enemy {
        nextMinion += 1
        let e = Enemy(id: Self.minionIDs.lowerBound + (nextMinion - 1) % Self.minionIDs.count, kind: kind, at: p, leash: leash, minion: true)
        enemies.removeAll { $0.id == e.id }; enemies.append(e); return e
    }
    func dismissMinions(world: World) {
        for e in enemies where e.isMinion && e.alive { world.particles.emit(.enemyPoof, at: e.chest); e.markDefeated() }
    }

    /// The hero was defeated: every small Gloam returns, and an unfinished boss fight starts over.
    func respawnReset(world: World) {
        enemies.removeAll { $0.isMinion }
        for e in enemies { world.progress.collected.remove(e.id); e.revive() }
        shots.clear(); hazards.clear(); breath = 0
        for g in guardians { g.reset(world: world) }
        boss?.reset(world: world); bossStatus = boss?.status
    }

    func emit(into scene: inout FrameScene, world: World) {
        let hero = world.player.position
        for e in enemies where e.visible {
            let d = simd_distance(e.position, hero)
            if d < Self.activeRange { e.emit(into: &scene, nearby: d < 30) }
        }
        for e in near where e.alive && e.state == .windup && !world.camera.sees(e.chest) {      // a hot star at the hero's side points to danger behind him
            let c = world.player.chest, d = (e.chest - c).flat, beat = 1 + 0.15 * sin(e.time * 40)
            scene.sprite(.star, at: c + d.unit * 1.05 + Vec3(0, 0.35, 0), size: (0.2 + 0.26 * e.charge) * beat, color: Vec3(1.6, 0.05, 0.1), angle: e.time * 3, additive: 0)
            scene.sprite(.star, at: c + d.unit * 1.05 + Vec3(0, 0.35, 0), size: (0.1 + 0.14 * e.charge) * beat, color: Vec3(7, 4.5, 1.4), angle: e.time * 3, additive: 0)
        }
        for g in guardians { g.emit(into: &scene, world: world) }
        hazards.emit(into: &scene)
        shots.emit(into: &scene, time: world.time)
        boss?.emit(into: &scene, world: world)
    }
}
