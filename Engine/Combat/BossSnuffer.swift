import Foundation
import simd

/// "The Snuffer": a giant candle-snuffer bell that drinks light, with two floating hands.
/// Closed, the bell is hard. Its core hangs out in the open when it is out of breath, when a hand is beaten numb,
/// when one of its own orbs is batted back into the bell, when it swallows a burst seed, or when it has rung itself dizzy.
/// From the second phase on, stolen night creeps in over the rim and the dry floor shrinks.
/// It is not destroyed: the light goes home, and what is left is a small brass bell called Hush.
final class BossSnuffer {
    enum Act { case dormant, intro, think, slam, sweep, volley, summon, inhale, toll, exposed, closing, shift, dying, gone }
    enum Stage { case raise, hold, drop, stuck }
    struct Hand {
        var side: Float, position: Vec3
        var yaw: Float = 0, pitch: Float = 0, roll: Float = 0
        var flash: Float = 0, grip = BossSnuffer.fullGrip, guardTime: Float = 0, falling: Float = 0, jolt = Jolt()
    }
    /// Expanding shockwave crest: jump over it.
    struct Ring { var center: Vec3, radius: Float, speed: Float, limit: Float, serial: Int, age: Float = 0, hit = false }

    let id: Int
    static let maxHealth = 48, fullGrip = 4
    private static let share = maxHealth / 3
    let center: Vec3
    private let arena: Float
    private var floorY: Float
    private(set) var health = BossSnuffer.maxHealth
    private(set) var act = Act.dormant
    private(set) var time: Float = 0         // seconds in the current act or stage
    private var clock: Float = 0
    private(set) var position: Vec3
    private var yaw: Float = 0
    private(set) var hands: [Hand]
    private(set) var rings: [Ring] = []
    private var ringSerial = 0
    private var step = 0                     // place in the attack pattern
    private(set) var stage = Stage.raise, active = 0            // slam / wave / sweep bookkeeping
    private var count = 0
    private var cooldownBias: Float = 0
    private var sweepAngle: Float = 0, sweepRadius: Float = 6, sweepDirection: Float = 1
    private var openLength: Float = 0, openDamage = 0           // one opening takes about `patience` damage before the bell comes down
    private var defeats = 0                  // of the hero; each one makes the openings more generous
    private var patience: Int { 7 + min(defeats, 3) }
    private(set) var dry: Float = 24         // radius of the floor the night has not reached
    private var soaked: Float = 0
    /// False once somebody else shows Hush (the story's own scene and the feast).
    var hushStays = true
    private var away: Float = 0, metBefore = false
    private var bellGuard: Float = 0, coreGuard: Float = 0, coreSource: HitSource? = nil
    private var lockedPlayer = false
    private var pulse: Float = 0             // shared timer for repeated particles
    // Pose
    private var lift: Float = 0, pitch: Float = 0, squash: Float = 0, squashSpeed: Float = 0
    private var flash: Float = 0, coreFlash: Float = 0, glow: Float = 0, tremble: Float = 0, jolt = Jolt()

    init(spawn: EnemySpawn, defeated: Bool) {
        id = spawn.id; center = spawn.position; position = spawn.position; floorY = spawn.position.y
        arena = spawn.leash > 12 ? spawn.leash : 20        // the default leash means "the usual 22 m disc"
        hands = [-1, 1].map { Hand(side: $0, position: spawn.position + Vec3($0 * 2.6, 0.5, 0)) }
        rings.reserveCapacity(4)
        if defeated { act = .gone }
    }

    // MARK: Facts others need

    var phase: Int { health > Self.share * 2 ? 1 : (health > Self.share ? 2 : 3) }
    var isDefeated: Bool { act == .dying || act == .gone }
    var status: BossStatus? {
        act == .dormant || act == .gone ? nil : BossStatus(name: "The Snuffer", health: health, maxHealth: Self.maxHealth, phase: phase)
    }
    var isOpen: Bool { act == .exposed }
    var corePoint: Vec3 { position + Vec3(0, isOpen ? 1.15 + sin(clock * 2.4) * 0.08 : 1.6, 0) }
    var orbTarget: Vec3 { isOpen ? corePoint : position + Vec3(0, 1.7, 0) }
    private var forward: Vec3 { yawForward(yaw) }
    private var mouth: Vec3 { position + forward * 1.5 + Vec3(0, 1.1, 0) }
    var fighting: Bool { act != .dormant && act != .gone && act != .dying }

    /// Soft-aim candidates: the open core, otherwise a hand that is within reach.
    func targets(_ consider: (Vec3) -> Void) {
        guard fighting, act != .intro else { return }
        if isOpen { consider(corePoint); return }
        for h in hands where h.position.y < floorY + 2.4 { consider(h.position) }
        if act == .inhale { consider(mouth) }
    }
    /// The same places for the staff's lock-on.
    func lockOns(_ body: (CombatTarget) -> Void) {
        guard fighting, act != .intro, act != .shift else { return }
        if isOpen { body(CombatTarget(id: 960_000, chest: corePoint, radius: 0.85, dazed: true)); return }
        for (i, h) in hands.enumerated() where h.position.y < floorY + 1.8 { body(CombatTarget(id: 960_001 + i, chest: h.position, radius: 0.7)) }
    }
    func touches(_ p: Vec3, radius r: Float) -> Bool {
        guard fighting else { return false }
        return (isOpen && simd_distance(p, corePoint) < 0.85 + r) || hitsBell(p, r) || hands.contains { simd_distance($0.position, p) < 0.8 + r }
    }
    private func hitsBell(_ p: Vec3, _ r: Float) -> Bool {
        let bottom = position.y + lift
        return p.y + r > bottom && p.y - r < bottom + 4.2 && (p - position).flat.length < lerp(1.7, 0.7, clamp((p.y - bottom) / 4.2, 0, 1)) + r
    }

    // MARK: Being hit

    func receive(_ hit: Hit, world: World) -> Bool {
        guard fighting, act != .intro, act != .shift else { return false }
        if act == .inhale, hit.source == .burst, simd_distance(hit.center, mouth) < hit.radius + 1.2 {
            swallowSeed(hit.damage, world: world)
            return true
        }
        guard hit.source != .gust else { return false }
        if isOpen, simd_distance(hit.center, corePoint) < hit.radius + 0.85 {
            guard coreGuard <= 0 || coreSource != hit.source else { return false }
            coreGuard = hit.source == .spin ? 0.4 : 0.22; coreSource = hit.source
            hurtCore(hit.damage, world: world)
            return true
        }
        for i in hands.indices where simd_distance(hit.center, hands[i].position) < hit.radius + 0.8 && !isOpen {
            guard hands[i].guardTime <= 0 else { continue }
            hands[i].guardTime = 0.25
            numb(i, by: hit.source == .burst ? 3 : max(1, hit.damage), world: world)
            return true
        }
        if !isOpen, bellGuard <= 0, hitsBell(hit.center, hit.radius) {
            bellGuard = 0.3; squashSpeed += 1.2                         // clang: tells the player this is not the way
            world.play(.denied, at: position)
            world.particles.emit(.hitSpark, at: lerp(hit.center, position + Vec3(0, 1.5, 0), 0.4), scale: 0.7, tint: Vec3(1, 0.85, 0.5))
        }
        return false
    }

    /// A batted orb rings the closed bell like a gong and stuns it.
    func strikeWithOrb(at p: Vec3, radius: Float, world: World) -> Bool {
        guard fighting, act != .intro else { return false }
        if isOpen, simd_distance(p, corePoint) < 0.85 + radius { hurtCore(2, world: world); return true }
        for i in hands.indices where !isOpen && act != .shift && simd_distance(p, hands[i].position) < 0.8 + radius { numb(i, by: 2, world: world); return true }
        guard hitsBell(p, radius) else { return false }
        if !isOpen && act != .shift && act != .closing { flash = 0.6; squashSpeed += 5; world.shake(0.2); open(for: 3.4, world: world) }
        return true
    }

    func tryStomp(feet: Vec3, radius: Float, world: World) -> Bool {
        guard fighting, act != .intro, act != .shift, !isOpen else { return false }
        for i in hands.indices {
            let h = hands[i].position
            guard feet.y < h.y + 0.75, feet.y > h.y - 0.3, (feet - h).flat.length < radius + 0.75, h.y < floorY + 1.2 else { continue }
            world.particles.emit(.stompBurst, at: h + Vec3(0, 0.5, 0))
            numb(i, by: 2, world: world)
            return true
        }
        return false
    }

    private func numb(_ i: Int, by n: Int, world: World) {
        hands[i].grip -= n; hands[i].flash = 1; hands[i].jolt.strike(along: hands[i].position - world.player.position, force: 1.2, calm: world.camera.reduceMotion)
        world.play(.hitEnemy, at: hands[i].position); world.addHitStop(0.04)
        world.particles.emit(.hitSpark, at: hands[i].position)
        if hands[i].grip <= 0 { world.particles.emit(.stompBurst, at: hands[i].position); open(for: 4.2, world: world) }
    }

    func shiver(_ dt: Float) { jolt.hold(dt); for i in hands.indices { hands[i].jolt.hold(dt) } }

    private func swallowSeed(_ damage: Int, world: World) {
        world.shake(0.5); squashSpeed += 7
        open(for: 5.5, world: world)
        hurtCore(max(3, damage), world: world)
    }

    private func open(for seconds: Float, world: World) {
        openLength = seconds; openDamage = 0; enter(.exposed); world.play(.bossHurt, at: position)
        world.particles.emit(.bossCharge, at: corePoint, scale: 1.4, tint: Vec3(1.5, 0.8, 0.4))
        for i in hands.indices { hands[i].falling = 0 }
    }

    private func hurtCore(_ damage: Int, world: World) {
        guard fighting, damage > 0 else { return }
        let before = phase, was = health
        // One blow never skips a phase, so every act of the fight gets played.
        health = max(health - damage, Self.share * (3 - before))
        openDamage += was - health
        if openDamage >= patience, openLength > time + 0.35 {
            openLength = time + 0.35
            if world.progress.maxHealth - world.player.health > 1 { dropPetal(world) }        // a full opening shakes some stolen light loose
        }
        coreFlash = 1; flash = 0.35; squashSpeed -= 3; jolt.strike(along: position - world.player.position, force: 1, calm: world.camera.reduceMotion)
        world.play(.bossHurt, at: position); world.shake(0.12); world.addHitStop(0.06)
        world.particles.emit(.hitSpark, at: corePoint, scale: 1.4, tint: Vec3(1.6, 0.9, 0.4))
        if health <= 0 { beginDying(world: world) } else if phase != before { enter(.shift); step = 0; world.play(.bossRoar, at: position) }
    }

    private func dropPetal(_ world: World) { world.objects.drop(.petal, count: 1, at: position + forward * 2.4 + Vec3(0, 1, 0)) }

    // MARK: Fight flow

    private func enter(_ a: Act) { act = a; time = 0; count = 0; stage = .raise; pulse = 0 }

    func update(world: World, dt: Float) {
        let hero = world.player.position
        if act == .gone || act == .dying { yaw = wrapAngle(dampAngle(yaw, yawOf((hero - position).flat), 2, dt)); if act == .gone { squash = damp(squash, 0, 6, dt) }; if hushIsMine(world) { nudge(world) } }        // it cannot help looking at him
        guard act != .gone, (hero - center).length < EnemySystem.activeRange else {
            if lockedPlayer { release(world) }
            if fighting { stepAway(world: world) } else if act == .dying { act = .gone }
            return
        }
        time += dt; clock += dt; bellGuard -= dt; coreGuard -= dt
        jolt.run(dt); flash = max(0, flash - dt * 5); coreFlash = max(0, coreFlash - dt * 6)
        squashSpeed += (-squash * 180 - squashSpeed * 9) * dt; squash = clamp(squash + squashSpeed * dt, -0.4, 0.4)
        for i in hands.indices { hands[i].flash = max(0, hands[i].flash - dt * 6); hands[i].guardTime -= dt; hands[i].jolt.run(dt) }
        updateRings(world: world, dt: dt); updateTide(world: world, dt: dt)

        let planar = (hero - center).flat.length, level = hero.y - center.y
        if act == .dormant {
            if world.phase == .playing, !world.player.isDead, planar < arena - 3, level > -2, level < 6 { begin(world: world) }
        } else if act != .dying {
            away = planar > arena + 6 || level < -5 || level > 14 ? away + dt : 0
            if away > 1 { stepAway(world: world); return }
        }

        if act != .dormant && act != .dying && act != .exposed {
            yaw = wrapAngle(dampAngle(yaw, yawOf((hero - position).flat), act == .inhale || act == .sweep ? 1.4 : 4, dt))
        }
        var pose = Pose()
        switch act {
        case .dormant: pose.lift = 0.05; pose.handHeight = 0.45; pose.handSpread = 2.3
        case .intro: updateIntro(&pose, world: world, dt: dt)
        case .think: updateThink(&pose, world: world, dt: dt)
        case .slam: updateSlam(&pose, world: world, dt: dt)
        case .sweep: updateSweep(&pose, world: world, dt: dt)
        case .volley: updateVolley(&pose, world: world, dt: dt)
        case .summon: updateSummon(&pose, world: world, dt: dt)
        case .inhale: updateInhale(&pose, world: world, dt: dt)
        case .toll: updateToll(&pose, world: world, dt: dt)
        case .exposed: updateExposed(&pose, world: world, dt: dt)
        case .closing: updateClosing(&pose, world: world, dt: dt)
        case .shift: updateShift(&pose, world: world, dt: dt)
        case .dying: updateDying(&pose, world: world, dt: dt)
        case .gone: return
        }
        apply(pose, dt: dt)
        bump(world: world)
    }

    /// Where the bell and the free hands want to be this frame; attacks take over single hands.
    private struct Pose {
        var lift: Float = 0.35, pitch: Float = 0, glow: Float = 0, tremble: Float = 0
        var handHeight: Float = 2.1, handSpread: Float = 3.1, handForward: Float = 0.9, handPitch: Float = 0, liftRate: Float = 5
        var busy = [false, false]
    }
    private func apply(_ p: Pose, dt: Float) {
        lift = damp(lift, p.lift, p.liftRate, dt); pitch = damp(pitch, p.pitch, 6, dt)
        glow = damp(glow, p.glow, 8, dt); tremble = p.tremble
        for i in hands.indices where !p.busy[i] {
            let s = hands[i].side
            let rest = position + yawRight(yaw) * s * p.handSpread + forward * p.handForward + Vec3(0, p.handHeight + sin(clock * 1.7 + s) * 0.14, 0)
            hands[i].position = damp(hands[i].position, rest, 6, dt)
            hands[i].yaw = wrapAngle(dampAngle(hands[i].yaw, yaw + s * 0.25, 8, dt))
            hands[i].pitch = damp(hands[i].pitch, p.handPitch, 8, dt); hands[i].roll = damp(hands[i].roll, s * 0.25, 8, dt)
        }
    }

    private func begin(world: World) {
        if let h = world.collision.raycast(origin: center + Vec3(0, 2, 0), direction: Vec3(0, -1, 0), maxDistance: 5) { floorY = h.point.y }
        position.y = floorY; away = 0
        // A hero who strolled past the last post still comes back beside the arena, not a region away.
        if let post = world.level.checkpoints.min(by: { simd_distance($0.position, center) < simd_distance($1.position, center) }), world.level.isFurther(post.index, than: world.progress.checkpoint) {
            world.progress.checkpoint = post.index; world.events.append(.checkpoint)
        }
        if metBefore { enter(.shift); step = 0; world.play(.bossRoar, at: position); return }       // came back after a fall: no second cutscene
        metBefore = true; enter(.intro)
        world.player.controlLocked = true; lockedPlayer = true
        world.camera.focus(on: position + Vec3(0, 2.8, 0), seconds: 2.8)
        world.play(.gust, at: position)
    }
    private func release(_ world: World) { if lockedPlayer { world.player.controlLocked = false; lockedPlayer = false } }

    /// The hero left the arena: rest, keep the wounds, and pick up again on return.
    private func stepAway(world: World) {
        release(world); away = 0; rings.removeAll(keepingCapacity: true)
        world.enemies.shots.clear(); world.enemies.dismissMinions(world: world)
        for i in hands.indices { hands[i].grip = Self.fullGrip }
        enter(.dormant)
    }

    /// The hero was defeated: the fight starts over from the phase it had reached. A finished one stays finished.
    func reset(world: World) {
        release(world); rings.removeAll(keepingCapacity: true)
        if isDefeated { act = .gone; return }
        if act != .dormant || metBefore { defeats += 1 }
        health = Self.maxHealth - (phase - 1) * Self.share; dry = 24; soaked = 0; position = Vec3(center.x, floorY, center.z); yaw = 0; step = 0; away = 0
        for i in hands.indices { hands[i] = Hand(side: hands[i].side, position: position + Vec3(hands[i].side * 2.6, 0.5, 0)) }
        metBefore = false; lift = 0; pitch = 0; squash = 0; squashSpeed = 0; glow = 0; flash = 0; coreFlash = 0
        enter(.dormant)
    }

    private func updateIntro(_ pose: inout Pose, world: World, dt: Float) {
        let wake = smoothstep01(time / 0.9)
        pose.lift = 1.1 * wake; pose.handHeight = 0.5 + 2.8 * wake; pose.handSpread = 2.4 + 1.6 * wake; pose.glow = wake; pose.handPitch = 0.6 * wake
        if count == 0 && time > 0.95 {
            count = 1; squashSpeed += 6
            world.play(.bossRoar, at: position); world.shake(0.7)
            world.particles.emit(.bossSlam, at: position + Vec3(0, 0.2, 0), scale: 1.6)
            world.events.append(.banner(title: "The Snuffer", subtitle: "Drinker of Lanterns"))
        }
        pose.tremble = count == 1 && time < 2 ? 1 : 0
        if time > 2.8 { release(world); enter(.think) }
    }

    private func updateThink(_ pose: inout Pose, world: World, dt: Float) {
        drift(world: world, dt: dt)
        guard time > [1.0, 0.7, 0.45][phase - 1], world.phase == .playing, !world.player.isDead else { return }
        let pattern: [Act] = switch phase {
        case 1: [.slam, .volley, .slam, .inhale]
        case 2: [.toll, .summon, .sweep, .slam, .volley, .inhale]
        default: [.toll, .sweep, .slam, .volley, .inhale, .summon, .slam]
        }
        let next = pattern[step % pattern.count]; step += 1
        enter(next)
        if next == .sweep || next == .slam { active = nearerHand(to: world.player.position) }
        if next == .slam { hands[active].falling = 0 }
        if next == .sweep { aimSweep(world: world) }
    }
    private func nearerHand(to p: Vec3) -> Int { simd_dot(p - position, yawRight(yaw)) < 0 ? 0 : 1 }

    /// Glide to keep the hero at a comfortable fighting distance, never far from the arena's middle.
    private func drift(world: World, dt: Float) {
        let hero = world.player.position, back = (position - hero).flat
        var want = (hero + (back.length > 0.1 ? back.unit : forward) * 7 - center).flat
        if want.length > arena * 0.35 { want = want.unit * arena * 0.35 }
        let to = (center + want - position).flat, l = to.length
        if l > 0.2 { position += to / l * min(l * 1.5, 2.6) * dt }
    }

    // MARK: Slam: a hand hovers over the hero, stops, drops, and a crest of shadow rolls out

    private func updateSlam(_ pose: inout Pose, world: World, dt: Float) {
        pose.busy[active] = true; pose.glow = 0.4
        let total = phase, raise: Float = phase == 3 ? 0.65 : 0.85
        let mark = arenaPoint(world.player.position)
        switch stage {
        case .raise:
            let above = mark + Vec3(0, 4.2, 0)
            hands[active].position = damp(hands[active].position, above, 7, dt)
            settle(active, pitch: 0, roll: 0, dt: dt)
            if time > raise { stage = .hold; time = 0; world.play(.enemyAlert, at: hands[active].position) }
        case .hold:                                                     // the aim is now fixed: half a second to get out
            hands[active].position.y += dt * 1.2
            if time > 0.48 { stage = .drop; time = 0; hands[active].falling = 6 }
        case .drop:
            hands[active].falling += 150 * dt
            hands[active].position.y -= hands[active].falling * dt
            if hands[active].position.y <= floorY + 0.5 { land(world: world) }
        case .stuck:
            let last = count >= total
            hands[active].position.y = floorY + 0.5 + (last && time > 1.4 ? sin(time * 50) * 0.04 : 0)
            if time > (last ? 1.8 : 0.4) {
                if last { enter(.think) } else { stage = .raise; time = 0; active = 1 - active }
            }
        }
    }
    private func land(world: World) {
        hands[active].position.y = floorY + 0.5; hands[active].falling = 0; stage = .stuck; time = 0; count += 1
        let p = hands[active].position
        world.play(.bossSlam, at: p); world.shake(0.45); world.particles.emit(.bossSlam, at: Vec3(p.x, floorY, p.z))
        if world.phase == .playing, (world.player.position - p).flat.length < 1.45, world.player.position.y < floorY + 1.5 { world.player.takeDamage(1, from: p, world: world) }
        addRing(at: Vec3(p.x, floorY, p.z), speed: phase == 3 ? 9.5 : 8)
    }
    private func settle(_ i: Int, pitch: Float, roll: Float, dt: Float) {
        hands[i].yaw = wrapAngle(dampAngle(hands[i].yaw, yaw, 10, dt))
        hands[i].pitch = damp(hands[i].pitch, pitch, 12, dt); hands[i].roll = damp(hands[i].roll, roll, 12, dt)
    }
    /// `p` on the arena floor, kept inside it.
    private func arenaPoint(_ p: Vec3) -> Vec3 {
        var d = (p - center).flat
        if d.length > arena - 1 { d = d.unit * (arena - 1) }
        return Vec3(center.x + d.x, floorY, center.z + d.z)
    }

    private func addRing(at p: Vec3, speed: Float, limit: Float = 12) {
        ringSerial += 1
        if rings.count >= 4 { rings.removeFirst() }
        rings.append(Ring(center: p, radius: 1.2, speed: speed, limit: limit, serial: ringSerial))
    }
    private func updateRings(world: World, dt: Float) {
        let hero = world.player.position
        for i in rings.indices {
            rings[i].age += dt                                          // gathers pace, so standing near the impact is survivable
            let pace = rings[i].speed * lerp(0.35, 1, smoothstep01(rings[i].age / 0.6))
            rings[i].radius += pace * dt
            let r = rings[i], d = (hero - r.center).flat.length
            if !r.hit, world.phase == .playing, abs(d - r.radius) < 0.35 + pace * dt * 0.5, hero.y < r.center.y + 0.55, hero.y > r.center.y - 1 {
                rings[i].hit = world.player.takeDamage(1, from: r.center, world: world)
            }
        }
        rings.removeAll { $0.radius > $0.limit }
    }

    // MARK: Sweep: a hand scythes round the bell at the hero's distance; jump it

    private func aimSweep(world: World) {
        let to = (world.player.position - position).flat
        sweepRadius = clamp(to.length, 4.2, 11); sweepDirection = hands[active].side
        sweepAngle = yawOf(to)
    }
    private func updateSweep(_ pose: inout Pose, world: World, dt: Float) {
        pose.busy[active] = true; pose.glow = 0.5; pose.lift = 0.6
        let speed: Float = phase == 3 ? 15.5 : 13, arc = min(3.4, 22 / sweepRadius)
        // The right hand (+1) starts clockwise of the hero and sweeps counter-clockwise, the left one mirrors it.
        func place(_ a: Float, _ height: Float) -> Vec3 {
            let p = position + yawForward(a) * sweepRadius
            return Vec3(p.x, floorY + height, p.z)
        }
        switch stage {
        case .raise, .hold:
            let start = sweepAngle - sweepDirection * arc * 0.55
            let shake: Float = time > 0.6 ? sin(time * 60) * 0.05 : 0
            hands[active].position = damp(hands[active].position, place(start, 0.7), 8, dt) + Vec3(0, shake, 0)
            orient(active, radial: start, dt: dt)
            if time > 0.95 { stage = .drop; time = 0; hands[active].position = place(start, 0.7); world.play(.gust, at: hands[active].position) }
        case .drop:
            let turned = time * speed / sweepRadius
            let a = sweepAngle + sweepDirection * (turned - arc * 0.55)
            hands[active].position = place(a, 0.7); orient(active, radial: a, dt: dt)
            pulse -= dt
            if pulse <= 0 { pulse = 0.05; world.particles.emit(.dust, at: hands[active].position - Vec3(0, 0.5, 0), scale: 1.6) }
            if world.phase == .playing, world.enemies.playerDistance(from: hands[active].position, world: world) < 0.7 + Tuning.playerRadius {
                world.player.takeDamage(1, from: hands[active].position, world: world)
            }
            if turned > arc { stage = .stuck; time = 0; count += 1 }
        case .stuck:
            settle(active, pitch: 0, roll: 0, dt: dt)
            if count < phase - 1 {
                if time > 0.15 { active = 1 - active; stage = .raise; time = 0; aimSweep(world: world) }
            } else if time > 1.1 { enter(.think) }
        }
    }
    private func orient(_ i: Int, radial a: Float, dt: Float) {
        hands[i].yaw = wrapAngle(dampAngle(hands[i].yaw, a, 14, dt)); hands[i].pitch = damp(hands[i].pitch, 0, 12, dt)
        hands[i].roll = damp(hands[i].roll, -sweepDirection * .pi / 2, 12, dt)      // palm leads
    }

    // MARK: Toll: the whole bell tolls, and every stroke rolls a crest across the floor

    private func updateToll(_ pose: inout Pose, world: World, dt: Float) {
        let first: Float = 1.15, gap: Float = phase == 3 ? 0.92 : 1.1
        pose.handHeight = 3.4; pose.handSpread = 4.2; pose.handPitch = 0.9; pose.glow = 1.1
        let home = (center - position).flat
        if home.length > 0.1 { position += home * min(dt * 2.2, 1) }
        if count < phase {
            let next = first + Float(count) * gap
            if stage == .raise {
                pose.lift = 2.7; pose.tremble = clamp(1 - (next - time) / 0.4, 0, 1); pose.pitch = sin(time * 9) * 0.05
                if time > next - 0.1 { stage = .drop; world.play(.enemyAlert, at: position) }
            } else {
                pose.lift = 0; pose.liftRate = 30
                if lift < 0.3 {
                    count += 1; stage = .raise; squashSpeed -= 7
                    world.play(.bossSlam, at: position); world.play(.gate, at: position); world.shake(0.55); world.camera.kick(0.6)
                    world.particles.emit(.bossSlam, at: Vec3(position.x, floorY, position.z), scale: 1.6)
                    addRing(at: Vec3(position.x, floorY, position.z), speed: 9.5, limit: arena)
                    if world.phase == .playing, (world.player.position - position).flat.length < 2.1, world.player.position.y < floorY + 2 { world.player.takeDamage(1, from: position, world: world) }
                }
            }
        } else {
            pose.pitch = sin(time * 6) * 0.12
            if time > first + Float(phase) * gap + 0.35 { open(for: 3.2, world: world) }        // rung itself dizzy
        }
    }

    // MARK: The night coming in over the rim

    private func updateTide(world: World, dt: Float) {
        let goal: Float = fighting && act != .intro ? [24, 14.5, 10.5][phase - 1] : 24
        dry += clamp(goal - dry, act == .dying ? 0 : -1.7 * dt, 9 * dt)
        let hero = world.player, d = (hero.position - center).flat
        guard fighting, world.phase == .playing, hero.grounded, hero.position.y < floorY + 0.3, d.length > dry + 0.5, d.length < arena + 3 else { soaked = max(0, soaked - dt); return }
        soaked += dt
        if soaked > 0.65 { soaked = -0.9; hero.takeDamage(1, from: hero.position + d.unit, world: world) }        // always thrown back to dry floor
        else if Int(soaked * 9) != Int((soaked - dt) * 9) { world.particles.emit(.dust, at: hero.position, scale: 1.4, tint: Vec3(0.4, 0.25, 0.7)) }
    }

    // MARK: Volley: fans of slow orbs; bat one back to ring the bell

    private func updateVolley(_ pose: inout Pose, world: World, dt: Float) {
        let waves = phase == 3 ? 3 : 2, fan = phase == 1 ? 3 : 5, first: Float = 0.9, gap: Float = 0.8
        let next = first + Float(count) * gap
        pose.lift = 1.3; pose.pitch = 0.32; pose.handSpread = 3.8; pose.handPitch = -0.5
        pose.glow = count < waves ? clamp(1 - (next - time) / 0.8, 0, 1) * 1.6 : 0
        pose.tremble = pose.glow > 0.8 ? 0.4 : 0
        gather(world: world, dt: dt, scale: pose.glow)
        if count < waves && time > next {
            count += 1; squashSpeed += 4
            let from = mouth + forward * 0.5, aim = (world.player.chest - from).unit, base = yawOf(aim)
            for i in 0..<fan {
                let a = base + (Float(i) - Float(fan - 1) / 2) * 0.3
                let flat = yawForward(a) * max(aim.flat.length, 0.5)
                world.enemies.shots.fire(from: from, velocity: Vec3(flat.x, aim.y, flat.z).unit * (phase == 3 ? 8.5 : 7.2), owner: id, world: world)
            }
        }
        if count >= waves && time > first + Float(waves) * gap + 0.5 { enter(.think) }
    }
    private func gather(world: World, dt: Float, scale: Float) {
        pulse -= dt
        if pulse <= 0 && scale > 0.05 { pulse = 0.07; world.particles.emit(.bossCharge, at: mouth, direction: forward, scale: scale) }
    }

    // MARK: Summon

    private func updateSummon(_ pose: inout Pose, world: World, dt: Float) {
        pose.handHeight = 3.9; pose.handSpread = 3.6; pose.handPitch = 0.9; pose.glow = 0.8; pose.lift = 0.9; pose.tremble = 0.3
        if count == 0 && time > 1.0 {
            count = 1; squashSpeed += 4; world.play(.bossRoar, at: position)
            let n = min(phase - 1, max(0, 2 - world.enemies.minionCount))
            for i in 0..<n {
                let a = yaw + (Float(i) - Float(n - 1) / 2) * 1.5
                let p = arenaPoint(position + yawForward(a) * 5)
                if let g = world.collision.raycast(origin: p + Vec3(0, 1.5, 0), direction: Vec3(0, -1, 0), maxDistance: 3) { world.enemies.summon(at: g.point, leash: arena, world: world) }
            }
        }
        if time > 2 { enter(.think) }
    }

    // MARK: Inhale: drags the hero in; feed it a seed, or outlast it and it gasps

    private var inhaling: Bool { act == .inhale && time > 0.9 && time < 4.3 }
    func inhale(at p: Vec3) -> Vec3 {
        guard inhaling, p.y < floorY + 5 else { return .zero }
        let to = mouth - p, d = to.flat.length
        guard d < 17, simd_dot(-to.flat.unit, forward) > -0.3 || d < 3 else { return .zero }
        return to.unit * lerp(5.6, 3.6, clamp(d / 17, 0, 1))
    }
    func swallows(_ p: Vec3) -> Bool { inhaling && simd_distance(p, mouth) < 1.5 }

    private func updateInhale(_ pose: inout Pose, world: World, dt: Float) {
        pose.lift = 1.0; pose.pitch = 0.75; pose.handSpread = 3.4; pose.handForward = -0.6; pose.handHeight = 1.4
        pose.glow = time < 0.9 ? time : 1.5; pose.tremble = inhaling ? 0.5 : 0
        if count == 0 { count = 1; world.play(.enemyAlert, at: position) }
        if inhaling {
            pulse -= dt
            if pulse <= 0 {
                pulse = 0.06
                let a = yaw + world.enemies.random(-0.9, 0.9), p = position + yawForward(a) * world.enemies.random(4, 12) + Vec3(0, world.enemies.random(0.2, 2.2), 0)
                world.particles.emit(.gust, at: p, direction: (mouth - p).unit, scale: 0.8, tint: Vec3(0.6, 0.5, 0.9))
            }
            if time - dt <= 0.9 || (time.truncatingRemainder(dividingBy: 0.6) < dt) { world.play(.gust, at: position) }
            let hero = world.player
            if world.phase == .playing && !hero.isDead {
                let pull = inhale(at: hero.position).flat * dt
                if pull.length > 1e-6 {                                 // through the collision world, so it never drags anyone into a wall
                    var feet = hero.position, velocity = hero.velocity
                    _ = world.collision.moveCapsule(feet: &feet, radius: Tuning.playerRadius, height: Tuning.playerHeight, delta: pull, velocity: &velocity, stepHeight: 0.3, snap: hero.grounded ? 0.3 : 0)
                    hero.position = feet
                }
                if (hero.position - position).flat.length < 2.2 && hero.position.y < floorY + 2.4 { hero.takeDamage(1, from: position, world: world) }
            }
        }
        if time > 4.6 { open(for: 3.4, world: world) }                   // out of breath
    }

    // MARK: Open core, and the bell coming back down

    private func updateExposed(_ pose: inout Pose, world: World, dt: Float) {
        pose.lift = 2.35 + sin(clock * 2.4) * 0.08; pose.pitch = sin(clock * 1.9) * 0.07; pose.glow = 0.2; pose.busy = [true, true]
        for i in hands.indices {                                         // limp on the floor
            let s = hands[i].side
            let slump = position + yawRight(yaw) * s * 3 + forward * 0.3
            let x = damp(hands[i].position, slump, 2, dt)
            hands[i].falling += 25 * dt
            hands[i].position = Vec3(x.x, max(floorY + 0.4, hands[i].position.y - hands[i].falling * dt), x.z)
            hands[i].pitch = damp(hands[i].pitch, -0.25, 6, dt); hands[i].roll = damp(hands[i].roll, s * 2.7, 6, dt)
        }
        pulse -= dt
        if pulse <= 0 { pulse = 0.12; world.particles.emit(.emberTrail, at: corePoint, scale: 1.2, tint: Vec3(1.6, 0.8, 0.4)) }
        if time > openLength { enter(.closing) }
    }
    private func updateClosing(_ pose: inout Pose, world: World, dt: Float) {
        pose.busy = [time < 0.3, time < 0.3]
        if time < 0.7 { pose.lift = 2.9; pose.tremble = 1; pose.glow = 0.8; if count == 0 { count = 1; world.play(.enemyAlert, at: position) } } else {
            pose.lift = 0; pose.liftRate = 30
            if count == 1 && lift < 0.35 {
                count = 2; squashSpeed -= 6
                world.play(.bossSlam, at: position); world.shake(0.4); world.particles.emit(.bossSlam, at: position)
                if world.phase == .playing, (world.player.position - position).flat.length < 2.1, world.player.position.y < floorY + 2 { world.player.takeDamage(1, from: position, world: world) }
                if phase > 1 { addRing(at: position, speed: 8.5) }
                for i in hands.indices { hands[i].grip = Self.fullGrip }
            }
            if time > 1.25 { enter(.think) }
        }
    }

    private func updateShift(_ pose: inout Pose, world: World, dt: Float) {
        pose.lift = 1.4; pose.handHeight = 3.6; pose.handSpread = 4; pose.handPitch = 0.9; pose.glow = 1.6; pose.tremble = 1
        if count == 0 && time > 0.4 {
            count = 1; world.shake(0.6); squashSpeed += 6
            world.particles.emit(.bossSlam, at: position + Vec3(0, 0.2, 0), scale: 1.5)
            for i in hands.indices { hands[i].grip = Self.fullGrip }
            if world.player.health < world.progress.maxHealth { dropPetal(world) }
        }
        gather(world: world, dt: dt, scale: 1.2)
        if time > 1.7 { enter(.think) }
    }

    /// Bumping into the closed bell hurts; under the raised one you are safe.
    private func bump(world: World) {
        guard act == .think || act == .slam || act == .sweep || act == .volley || act == .summon, lift < 1.6, world.phase == .playing else { return }
        let hero = world.player.position
        if (hero - position).flat.length < 1.55 + Tuning.playerRadius, hero.y < position.y + lift + 3.4 { world.player.takeDamage(1, from: position, world: world) }
    }

    /// Keeps the hero at arm's length from the little bell.
    private func nudge(_ world: World) {
        let hero = world.player, d = (hero.position - position).flat, reach: Float = act == .dying ? lerp(2, 1.15, shrink) : 1.15
        guard d.length < reach, hero.position.y < position.y + 1.4 else { return }
        let out = d.length > 0.01 ? d.unit : Vec3(0, 0, 1), side = Vec3(-out.z, 0, out.x), walk = hero.velocity.flat
        let around = simd_dot(walk, out) < -0.5 ? side * (simd_dot(walk, side) < 0 ? -1 : 1) * 0.05 : Vec3(0, 0, 0)       // walking at it slides past it
        var feet = hero.position, v = hero.velocity
        _ = world.collision.moveCapsule(feet: &feet, radius: Tuning.playerRadius, height: Tuning.playerHeight, delta: out * (reach - d.length) * 0.25 + around, velocity: &v, stepHeight: 0.3, snap: hero.grounded ? 0.3 : 0)
        hero.position = feet
    }

    // MARK: Defeat

    /// How far it has shrunk back into the bell it was.
    private var shrink: Float { act == .dying ? smoothstep01((time - 1.3) / 2.6) : 0 }

    private func beginDying(world: World) {
        enter(.dying); rings.removeAll(keepingCapacity: true); release(world)
        world.progress.collected.insert(id)                              // recorded at once, so the win survives anything that follows
        world.enemies.shots.clear(world: world); world.enemies.hazards.clear(); world.enemies.dismissMinions(world: world)
        world.player.invulnerable = max(world.player.invulnerable, 5)
        world.camera.focus(on: position + Vec3(0, 1.9, 0), seconds: 5.4)
        world.play(.bossRoar, at: position); world.addHitStop(0.12); world.shake(0.7); world.slowMotion(scale: 0.3, seconds: 0.9)
    }
    /// Nothing breaks. It lets go of the light it was holding, a flame at a time, and gets smaller and smaller.
    private func updateDying(_ pose: inout Pose, world: World, dt: Float) {
        let k = shrink
        pose.lift = 1.7 * (1 - k); pose.pitch = sin(time * 2.2) * 0.12 * (1 - k); pose.tremble = 0.7 * (1 - k) + 0.15; pose.glow = 3.2 * (1 - k)
        pose.handSpread = 3 * (1 - k) + 0.4; pose.handHeight = lerp(0.9, 0.4, k); pose.handPitch = -0.3
        pulse -= dt
        if pulse <= 0, time < 4 {
            pulse = lerp(0.24, 0.12, k); count += 1
            let p = corePoint + Vec3(world.enemies.random(-1.4, 1.4), world.enemies.random(-0.4, 2.2), world.enemies.random(-1.4, 1.4)) * (1 - k * 0.8)
            world.particles.emit(count % 4 == 0 ? .lanternIgnite : .glimmerPop, at: p, scale: 0.9 - k * 0.5)
            if count % 4 == 0 { world.play(.petal, at: p); flash = 0.3 }
        }
        if stage == .raise, time > 1.5 { stage = .drop; for h in hands { world.particles.emit(.enemyPoof, at: h.position, scale: 1.8, tint: Vec3(1.4, 1.0, 0.5)) } }       // the hands were only shadow
        if stage == .drop, time > 3.9 {
            stage = .stuck; squashSpeed -= 5; position.y = floorY
            let c = position + Vec3(0, 0.6, 0)
            world.particles.emit(.lanternIgnite, at: c, scale: 0.9); world.play(.lantern, at: c)
            world.objects.drop(.glimmer, count: 24, at: c); world.objects.drop(.petal, count: 3, at: c)
        }
        guard time > 5 else { return }
        world.events.append(.banner(title: "Hush", subtitle: "Only an old brass bell, shivering in the cold"))
        act = .gone
    }
    /// Where Hush sits once the shadow has let go, for whoever takes the story from here.
    var hush: Vec3? { act == .gone ? position : nil }

    // MARK: Drawing (instance parts: 0 bell, 1 core, 2-3 hands, 4-5 landing marks, 6 breath)

    func emit(into scene: inout FrameScene, world: World) {
        guard simd_distance(world.player.position, position) < EnemySystem.activeRange else { return }
        let key = UInt64(10_000 + id * 16)
        if act == .gone || act == .dying && shrink >= 1 {
            if hushIsMine(world) { emitHush(into: &scene, cold: !world.progress.litLanterns.contains(3)) }
            if act == .dying { emitFreedLight(into: &scene) }
            return
        }
        emitTide(into: &scene)
        if act == .dying { emitFreedLight(into: &scene) }
        let small = lerp(1, Self.hushScale, shrink)
        let jitter = Vec3(sin(clock * 71), sin(clock * 83) * 0.5, sin(clock * 67)) * 0.05 * tremble
        let bob = sin(clock * 1.3) * (act == .dormant ? 0.02 : 0.1), squash = jolt.squash(squash), shift = jolt.shift
        // Tips about its waist, so an open mouth swings toward the hero.
        let bell = simd_float4x4.translation(position + jitter + shift + Vec3(0, lift + max(bob, -lift), 0)) * .rotY(yaw) * .translation(Vec3(0, 1.8 * small, 0)) * .rotX(pitch) * .translation(Vec3(0, -1.8 * small, 0))
        scene.instances.append(RenderInstance(mesh: .bossBody, transform: bell * .scale(Vec3(1 - squash * 0.4, 1 + squash, 1 - squash * 0.4) * small), key: key, flash: flash, glow: glow * 0.35))
        if act != .dormant {
            let open = isOpen || act == .dying || (act == .closing && time < 0.7)
            let at = act == .dying ? bell.point(Vec3(0, 1.0 * small, 0)) : open ? corePoint + jitter + shift : bell.point(Vec3(0, 1.1, 0))
            let size = (open ? 1 : 0.7) * (1 + sin(clock * 7) * 0.05 + coreFlash * 0.2) * (act == .dying ? small * (1 - shrink * 0.8) : 1)
            scene.instances.append(RenderInstance(mesh: .bossCore, transform: .translation(at) * .rotY(clock) * .scale(size), key: key + 1, flash: coreFlash, glow: (open ? 1.2 : 0.4) + glow * 0.5))
            scene.lights.append(PointLight(position: at, radius: open ? 11 : 7, color: Vec3(2.6, 1.3, 0.6) * ((open ? 1 : 0.35) + glow * 0.3)))
        }
        for (i, h) in hands.enumerated() where act != .dying || stage == .raise {
            let numbness = Float(Self.fullGrip - max(0, h.grip)) / Float(Self.fullGrip)
            let wobble = act == .exposed ? 0 : sin(clock * 40) * 0.05 * numbness
            let flat = h.jolt.squash(0)
            let m = simd_float4x4.translation(h.position + jitter + h.jolt.shift) * .rotY(h.yaw + wobble) * .rotX(h.pitch) * .rotZ(h.roll) * .scale(Vec3(h.side * (1 - flat * 0.5), 1 + flat, 1 - flat * 0.5))
            let hot = busyGlow(i)
            let tint = Vec4(lerp(Vec3(1, 1, 1), Vec3(1.5, 0.5, 0.75), hot), 1)
            scene.instances.append(RenderInstance(mesh: .bossHand, transform: m, key: key + 2 + UInt64(i), tint: tint, flash: h.flash, glow: hot * 0.55 + numbness * 0.4))
            if hot > 0 { scene.lights.append(PointLight(position: h.position, radius: 5, color: Vec3(2.4, 0.6, 0.9))) }
        }
        if act == .slam && (stage == .raise || stage == .hold || stage == .drop) {   // growing ink stain where the hand will land
            let grow = (stage == .raise ? smoothstep01(time / 0.8) * 0.8 : 1) * 9.6, p = hands[active].position
            scene.instances.append(RenderInstance(mesh: .gloamShot, transform: .translation(Vec3(p.x, floorY + 0.04, p.z)) * .scale(Vec3(grow + 0.01, 0.12, grow + 0.01)), key: key + 4 + UInt64(active),
                                                  tint: stage == .raise ? Vec4(0.7, 0.35, 0.9, 1) : Vec4(1.6, 0.45, 0.7, 1), glow: stage == .raise ? 0.3 : 1.2))
        }
        if act == .sweep && stage != .stuck {                       // a dotted path where the hand will scythe
            let arc = min(3.4, 22 / sweepRadius), n = 14, show = stage == .drop ? 1 : smoothstep01(time / 0.5)
            for i in 0..<n {
                let u = (Float(i) + 0.5) / Float(n), p = position + yawForward(sweepAngle + sweepDirection * arc * (u - 0.55)) * sweepRadius
                let s = 2.2 * smoothstep01(show * 2 - u) + 0.01
                scene.instances.append(RenderInstance(mesh: .gloamShot, transform: .translation(Vec3(p.x, floorY + 0.04, p.z)) * .scale(Vec3(s, 0.12, s)), key: UInt64(8_040 + i), tint: Vec4(1.6, 0.45, 0.7, 1), glow: 1))
            }
        }
        for r in rings { emitRing(r, into: &scene) }
    }
    // MARK: What the shadow was hiding

    private static let hushScale: Float = 0.3
    private func emitHush(into scene: inout FrameScene, cold: Bool) {
        let t = scene.time, shiver = cold ? sin(t * 47) * 0.012 * (0.6 + 0.4 * sin(t * 1.7)) : 0
        QuestSystem.drawHush(at: position + Vec3(shiver, 0, 0), yaw: yaw, motion: .rotZ(shiver * 1.6) * .scale(Vec3(1 - squash * 0.5, 1 + squash, 1 - squash * 0.5)), into: &scene)
    }
    /// Here from the end of the fight until the tale leads him to his own corner.
    private func hushIsMine(_ world: World) -> Bool { hushStays && !world.cutscenes.isPlaying && !world.quests.hushIsHere(world) }
    /// The stolen flames spiral out and up, every one of them on its way home.
    private func emitFreedLight(into scene: inout FrameScene) {
        for i in 0..<70 {
            let u = (time - 0.4 - Float(i) * 0.048) / 1.9
            guard u > 0, u < 1 else { continue }
            let a = Float(i) * 2.4 + u * 2.6
            let p = position + yawForward(a) * (0.6 + u * u * 15) + Vec3(0, 1.4 + sin(u * 2.2) * 3.4 + Float(i % 5) * 0.25, 0), fade = min(u * 6, (1 - u) * 3, 1)
            scene.sprite(.soft, at: p, size: 0.38 * fade + 0.05, color: Vec3(2.2, 1.2, 0.4), alpha: 0.55 * fade)
            scene.sprite(.soft, at: p, size: 0.13 * fade + 0.02, color: Vec3(6, 4.4, 2.2), alpha: fade)
        }
    }
    /// Two rows of slow black swell, lit along the lip, from the dry floor out to the rim.
    private func emitTide(into scene: inout FrameScene) {
        guard dry < 22 else { return }
        var key: UInt64 = 7_600
        for (row, size) in [Float(2.1), 3.4].enumerated() {
            let r = dry + (row == 0 ? 1.7 : 5.6), n = Int(2 * .pi * r / (size * 1.25))
            for i in 0..<n {
                let a = Float(i) / Float(n) * 2 * .pi + (row == 0 ? 0.05 : -0.03) * clock, swell = sin(clock * 1.3 + Float(i) * 1.9)
                let p = center + yawForward(a) * (r + swell * 0.25)
                guard (p - center).flat.length < arena + 1.4 else { continue }
                scene.instances.append(RenderInstance(mesh: .inkTide, transform: .translation(Vec3(p.x, floorY + 0.01 + Float(row) * 0.012, p.z)) * .rotY(a * 3 + Float(i)) * .scale(Vec3(size + swell * 0.12, 2.2 + swell, size - swell * 0.12)), key: key, glow: 0.25))
                key += 1
            }
        }
    }

    private func busyGlow(_ i: Int) -> Float { (act == .slam || act == .sweep) && i == active && stage != .stuck ? 1 : 0 }

    private func emitRing(_ r: Ring, into scene: inout FrameScene) {
        let n = 40, fade = smoothstep01((r.limit - r.radius) / 3), width = 2 * .pi * r.radius / Float(n)
        let base = UInt64(8_000 + (r.serial % 16) * 64)
        for i in 0..<n {
            let a = Float(i) / Float(n) * 2 * .pi, d = yawForward(a)
            let wave = 0.8 + 0.2 * sin(clock * 18 + Float(i) * 1.7)
            let m = simd_float4x4.translation(r.center + d * r.radius + Vec3(0, 0.02, 0)) * .rotY(a) * .scale(Vec3(width * 1.04, wave * fade + 0.03, smoothstep01(r.radius / 1.6)))
            scene.instances.append(RenderInstance(mesh: .crestWave, transform: m, key: base + UInt64(i), tint: Vec4(1.5, 0.45, 0.8, 1), glow: 0.15))
        }
    }
}
