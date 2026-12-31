import Foundation
import simd

/// One small Gloam: body physics, senses and damage. What it *decides* per kind lives in EnemyBrain.swift.
final class Enemy {
    enum State { case patrol, alert, chase, windup, attack, recover, stagger, stunned, flipped, goHome, airborne }
    enum Obstacle { case none, wall, ledge }

    let id: Int, kind: GloamKind, traits: EnemyTraits, isMinion: Bool
    let spawnPoint: Vec3, leash: Float
    var home: Vec3
    var position: Vec3                       // feet for walkers, centre for the wispmoth
    var yaw: Float = 0
    var health: Int
    private(set) var alive = true
    private(set) var state = State.patrol
    var time: Float = 0                      // seconds in the current state
    // Motion
    var verticalSpeed: Float = 0
    var knock = Vec3.zero                    // decaying shove
    var grounded = false
    var blown = false                        // gust/burst may push it over a ledge, its own feet never do
    var groundNormal = Vec3.up
    var lastSafe: Vec3
    // Brain memory
    var goal: Vec3
    var rest: Float = 0                      // pause at a patrol point, or attack cooldown
    var blocked: Float = 0                   // seconds spent pushing against something
    var attackVelocity = Vec3.zero
    var travelled: Float = 0
    var landed = false                       // this attack already hit the player
    var stunLength: Float = 1.5
    var strafe: Float = 1
    var seesPlayer = false
    private var feeler = 0
    private var senseTimer: Float = 0, lostTimer: Float = 0
    private var hitGuard: Float = 0, lastSource: HitSource? = nil
    var steady: Float = 0                    // cannot be flipped again for this long
    var pace: Float = 1                      // length of this wind-up: longer when the hero cannot see it
    var waiting: Float = 0                   // seconds spent hoping for a turn to attack
    var courage: Float = 0                   // seconds a drizzle's rain keeps working: faster wind-ups, wounds close
    private var mending: Float = 0
    var guardBroken: Float = 0               // seconds until a lidling picks its lid up again
    var poise = Enemy.fullPoise              // a stovegut topples when it runs out
    static let fullPoise = 5
    // Burning and being thrown about
    private(set) var burn: Float = 0
    private var burnTick: Float = 0, flame: Float = 0
    private(set) var lean = Vec3.zero        // bent away from the last blow
    private var leanSpeed = Vec3.zero
    private(set) var roll: Float = 0, rollAxis = Vec3(1, 0, 0)               // head over heels while airborne
    private var bounced = false
    // Looks
    var flash: Float = 0, squash: Float = 0, squashSpeed: Float = 0, jolt = Jolt()
    var gait: Float = 0, stride: Float = 0, tumble: Float = 0, charge: Float = 0
    var trail: Float = 0
    private(set) var vanish: Float = 0       // tumbles on for a moment after defeat, then turns into light
    static let farewell: Float = 0.6

    init(id: Int, kind: GloamKind, at p: Vec3, leash: Float, minion: Bool = false) {
        self.id = id; self.kind = kind; self.leash = max(leash, 3); isMinion = minion
        traits = .of(kind); health = traits.health
        spawnPoint = p; home = p; goal = p; lastSafe = p
        position = kind.flies ? p + Vec3(0, 1.7, 0) : p
        yaw = wrapAngle(Float(id) * 2.4)     // neighbours do not all stare the same way
        gait = Float(id % 17); strafe = id % 2 == 0 ? 1 : -1
    }

    var chest: Vec3 { position + Vec3(0, traits.chest, 0) }
    var flies: Bool { kind.flies }
    /// 0 in the Meadow, up to 2 in the Cliffs: later Gloams rest less. Ids are region * 1000 + n.
    var tier: Int { isMinion ? 0 : min(id / 1000, 2) }
    var visible: Bool { alive || vanish > 0 }
    var forward: Vec3 { yawForward(yaw) }
    var helpless: Bool { state == .stunned || state == .flipped || state == .airborne }
    /// Thornback plates and a raised lid turn light staff blows from the front.
    var armoured: Bool {
        switch kind {
        case .thornback: !helpless
        case .lidling: hasLid && !helpless && state != .attack && state != .recover
        default: false
        }
    }
    var hasLid: Bool { kind == .lidling && guardBroken <= 0 }
    /// Its warning star is up and a counter would land.
    var warning: Bool { state == .windup && charge > 0.12 }
    var burning: Bool { burn > 0 }

    func enter(_ s: State) { state = s; time = 0; blocked = 0 }
    func kick(_ amount: Float) { squashSpeed += amount }

    func revive() {
        position = flies ? spawnPoint + Vec3(0, 1.7, 0) : spawnPoint
        home = spawnPoint; goal = spawnPoint; lastSafe = spawnPoint
        health = traits.health; alive = true; vanish = 0; verticalSpeed = 0; knock = .zero; grounded = false; blown = false
        flash = 0; squash = 0; squashSpeed = 0; tumble = 0; charge = 0; rest = 0; hitGuard = 0; steady = 0; seesPlayer = false; lostTimer = 0
        pace = 1; waiting = 0; courage = 0; guardBroken = 0; poise = Self.fullPoise; burn = 0; lean = .zero; leanSpeed = .zero; roll = 0; bounced = false; jolt = Jolt()
        enter(.patrol)
    }
    func markDefeated() { alive = false; vanish = 0 }

    // MARK: Frame

    func update(world: World, push: Vec3, dt: Float) {
        flash = max(0, flash - dt * 6); jolt.run(dt)
        squashSpeed += (-squash * 260 - squashSpeed * 15) * dt
        squash = clamp(squash + squashSpeed * dt, -0.6, 0.6)
        leanSpeed += (lean * -130 - leanSpeed * 11) * dt; lean += leanSpeed * dt
        if state == .airborne || !alive { roll += (4 + knock.length * 0.9) * dt } else if roll != 0 { roll = damp(roll, (roll / (2 * .pi)).rounded() * 2 * .pi, 14, dt); if abs(sin(roll / 2)) < 0.01 { roll = 0 } }
        guard alive else { fade(world: world, dt: dt); return }
        time += dt; hitGuard -= dt; steady -= dt; guardBroken = max(0, guardBroken - dt)
        suffer(world: world, dt: dt)
        guard alive else { return }
        sense(world: world, dt: dt)
        let want = think(world: world, dt: dt) + push
        knock *= exp(-(grounded || flies ? 5 : 0.9) * dt)
        let obstacle = flies ? fly(want + knock, world: world, dt: dt) : walk(want + knock, world: world, dt: dt)
        react(to: obstacle, world: world, dt: dt)
        let speed = want.flat.length
        stride = damp(stride, min(speed / 3, 1), 10, dt)
        gait += (flies ? 26 : 4 + speed * 2.6) * dt
        if gait > 200 * .pi { gait -= 200 * .pi }
        if position.y < home.y - 14 { fellOut(world: world) }
    }

    /// Fire and rain: what others left on it.
    private func suffer(world: World, dt: Float) {
        if burn > 0 {
            burn -= dt; burnTick -= dt; flame -= dt
            if flame <= 0 { flame = 0.07; world.particles.emit(.emberTrail, at: chest + Vec3(world.enemies.random(-0.3, 0.3), world.enemies.random(-0.1, 0.4), world.enemies.random(-0.3, 0.3)), scale: 1.3) }
            if burnTick <= 0 { burnTick = 1.05; health -= 1; flash = 0.7; if health <= 0 { defeat(world: world, dropAt: chest); return } }
        }
        if courage > 0 {
            courage -= dt; mending -= dt
            if mending <= 0 { mending = 1.6; if health < traits.health { health += 1; world.particles.emit(.seedFuse, at: chest, scale: 0.8, tint: Vec3(0.8, 0.5, 1.6)) } }
        }
    }
    /// Sets it alight. With enough practice the fire finds a neighbour by itself.
    func ignite(world: World, leap: Bool = true) {
        guard alive, !(kind == .stovegut) else { return }              // a stove likes it
        let level = world.progress.level(of: .ember)
        burn = level >= 1 ? 3.7 : 2.5; burnTick = 0.9
        if kind == .drizzle, state != .stunned { knock = Vec3(0, -2.5, 0); stunLength = 2.4; enter(.stunned) }            // so much for the parasol
        if leap, level >= 3 { world.enemies.spread(fireFrom: self, reach: 4.5, limit: 1, world: world) }
    }
    private func fade(world: World, dt: Float) {
        guard vanish > 0 else { return }
        vanish = max(0, vanish - dt)
        verticalSpeed -= Enemy.gravity * 0.6 * dt; position += (knock + Vec3(0, verticalSpeed, 0)) * dt
        if verticalSpeed < 0, let h = world.collision.raycast(origin: chest + Vec3(0, 0.4, 0), direction: Vec3(0, -1, 0), maxDistance: 0.4 + traits.chest) { position.y = max(position.y, h.point.y); verticalSpeed *= -0.45; knock *= 0.6 }
        if vanish == 0 {
            world.particles.emit(.enemyPoof, at: chest, scale: kind == .stovegut ? 2 : kind == .thornback ? 1.4 : 1)
            world.particles.emit(.glimmerPop, at: chest, scale: 1.4)
        }
    }

    private func fellOut(world: World) {
        if blown { defeat(world: world, dropAt: lastSafe + Vec3(0, 0.5, 0)) } else { let hp = health; revive(); health = hp }
    }

    // MARK: Senses

    private func sense(world: World, dt: Float) {
        senseTimer -= dt
        if senseTimer <= 0 {                 // the line-of-sight ray is staggered, five times a second
            senseTimer = 0.2
            let eye = chest + Vec3(0, 0.25, 0), to = world.player.chest - eye, d = to.length
            seesPlayer = d < traits.sight * 1.6 && (d < 0.5 || world.collision.raycast(origin: eye, direction: to / max(d, 1e-4), maxDistance: d - 0.3) == nil)
        }
        lostTimer = seesPlayer ? 0 : lostTimer + dt
    }
    func toPlayer(_ world: World) -> Vec3 { world.player.position - position }
    func playerActive(_ world: World) -> Bool { world.phase == .playing && !world.player.isDead }
    /// Close, visible and on this enemy's own ground: worth an alert.
    func notices(_ world: World) -> Bool {
        let d = toPlayer(world)
        return playerActive(world) && seesPlayer && d.flat.length < traits.sight && abs(d.y) < 4
            && (world.player.position - home).flat.length < leash + 3
    }
    /// Once hunting it is more stubborn than when it first noticed.
    func staysEngaged(_ world: World) -> Bool {
        playerActive(world) && lostTimer < 2.5 && abs(toPlayer(world).y) < 7 && (world.player.position - home).flat.length < leash + 6
    }
    func touchesPlayer(_ world: World, reach: Float = 0) -> Bool {
        world.enemies.playerDistance(from: chest, world: world) < traits.radius + Tuning.playerRadius + reach
    }

    // MARK: Motion

    /// Walkable ground near `p`, from a step above to a step below.
    func ground(at p: Vec3, world: World, down: Float = 0.75) -> RayHit? {
        guard let h = world.collision.raycast(origin: p + Vec3(0, 0.8, 0), direction: Vec3(0, -1, 0), maxDistance: 0.8 + down), h.normal.y > 0.55 else { return nil }
        return h
    }
    /// Shortens a planar move so the body stops at walls and slides along them.
    private func slide(_ d: Vec3, from p: Vec3, world: World) -> (move: Vec3, hit: Bool) {
        let dist = d.length
        guard dist > 1e-5 else { return (.zero, false) }
        let dir = d / dist
        guard let h = world.collision.raycast(origin: p, direction: dir, maxDistance: dist + traits.radius), flies || h.normal.y < 0.6 else { return (d, false) }
        let free = min(dist, max(0, h.distance - traits.radius))
        let n = (flies ? h.normal : h.normal.flat).unit
        var along = dir * (dist - free); along -= n * simd_dot(along, n)
        let l = along.length
        if l > 1e-5, world.collision.raycast(origin: p + dir * free, direction: along / l, maxDistance: l + traits.radius) != nil { along = .zero }
        return (dir * free + along, true)
    }

    private func walk(_ velocity: Vec3, world: World, dt: Float) -> Obstacle {
        var (d, hitWall) = slide(velocity.flat * dt, from: position + Vec3(0, max(0.4, traits.chest), 0), world: world)
        var result = hitWall ? Obstacle.wall : .none
        if !blown && d.length > 1e-5 && !hasFooting(position + d + d.unit * traits.radius * 0.6, world: world) { d = .zero; result = .ledge }
        position += d
        squeeze(world: world)
        if grounded && verticalSpeed <= 0 {
            if let g = ground(at: position, world: world) {
                position.y = g.point.y; groundNormal = damp(groundNormal, g.normal, 10, dt); verticalSpeed = 0
                if !blown { lastSafe = position } else if knock.length < 1.5 { blown = false }
            } else { grounded = false }
        } else {
            grounded = false
            verticalSpeed = max(verticalSpeed - Enemy.gravity * dt, -30)
            let fall = verticalSpeed * dt
            if fall <= 0, let h = world.collision.raycast(origin: position + Vec3(0, 0.5, 0), direction: Vec3(0, -1, 0), maxDistance: 0.5 - fall) {
                position.y = h.point.y
                if h.normal.y > 0.55 {
                    grounded = true; kick(verticalSpeed * 0.5); verticalSpeed = 0
                } else { verticalSpeed = max(verticalSpeed, -4); knock = damp(knock, h.normal.flat.unit * 4, 12, dt) }     // too steep to stand on: slide off
            } else { position.y += fall }
            groundNormal = damp(groundNormal, .up, 6, dt)
        }
        return result
    }
    static let gravity: Float = 26
    /// Feels round the body, one direction per step, and backs out of anything `slide` brushed past.
    private func squeeze(world: World) {
        feeler = (feeler + 3) % 8
        let d = yawForward(Float(feeler) * .pi / 4)
        guard let h = world.collision.raycast(origin: position + Vec3(0, flies ? 0 : max(0.4, traits.chest), 0), direction: d, maxDistance: traits.radius * 0.9), flies || h.normal.y < 0.6 else { return }
        let out = -d * (traits.radius * 0.9 - h.distance)
        if flies || ground(at: position + out, world: world, down: 1.5) != nil { position += out }
    }
    /// On foot: a walkable step ahead. In the air: anything to land on not far below take-off height.
    private func hasFooting(_ p: Vec3, world: World) -> Bool {
        if grounded { return ground(at: p, world: world) != nil }
        let reach = max(position.y - lastSafe.y, 0) + 2.5
        return world.collision.raycast(origin: p + Vec3(0, 0.5, 0), direction: Vec3(0, -1, 0), maxDistance: reach) != nil
    }

    private func fly(_ velocity: Vec3, world: World, dt: Float) -> Obstacle {
        let (d, hit) = slide(velocity * dt, from: position, world: world)
        position += d
        squeeze(world: world)
        return hit ? .wall : .none
    }

    // MARK: Being hit

    /// True when the hit did something to this enemy.
    func receive(_ hit: Hit, world: World) -> Bool {
        guard alive, simd_distance(hit.center, chest) < hit.radius + traits.radius else { return false }
        if hit.source == .gust { return blow(hit, world: world) }
        if hitGuard > 0 && lastSource == hit.source { return false }   // one swing sampled over many frames is one hit
        hitGuard = hit.source == .spin ? 0.3 : 0.18; lastSource = hit.source
        let from = (world.player.position - position).flat.unit
        if armoured, hit.source.isStaff, simd_dot(from, forward) > -0.2 {
            guard hit.source.isHeavy else {
                world.particles.emit(.hitSpark, at: chest + from * traits.radius + Vec3(0, 0.2, 0), direction: from, scale: 0.7, tint: Vec3(1, 0.9, 0.6))
                world.play(.denied, at: position)
                kick(1.5); lean = -from * 0.1; if kind == .lidling { knock = -from * 3 }
                if state == .patrol || state == .goHome { enter(.alert) }
                return false
            }
            breakGuard(world: world)
        }
        var shove = hit.knock
        if hit.source == .burst || shove.flat.length < 0.1 {
            let away = (chest - hit.center).flat.unit
            shove = (away == .zero ? -forward : away) * (hit.source == .burst ? 9 : 4) + Vec3(0, hit.source == .burst ? 8 : 0, 0)
            if hit.source == .burst { blown = true }
        }
        var amount = hit.damage
        if kind == .stovegut {
            poise -= hit.source.isHeavy ? 5 : 1
            if !helpless && state != .recover { amount = min(amount, hit.source.isHeavy ? 2 : 1) }     // a cast-iron belly
            if hit.source == .ember { amount = 0; world.play(.denied, at: position); world.particles.emit(.emberBurst, at: chest, scale: 0.6) }
            if poise <= 0, !helpless { daze(3, world: world) }
        }
        let caught = warning && hit.source == .counter
        damage(amount, shove: shove, by: hit.source, world: world)
        if hit.source == .ember { ignite(world: world) }
        if caught, alive { parried(world: world) }
        if hit.source != .stomp { world.player.credit(defeated: !alive) }
        return true
    }
    /// Its own attack turned against it.
    private func parried(world: World) {
        world.particles.emit(.stompBurst, at: chest, scale: 0.8)
        if kind == .thornback { flip(world: world, wind: .zero) } else if kind != .stovegut, !flies { daze(1.8, world: world) }
    }
    private func breakGuard(world: World) {
        world.play(.breakRock, at: position); world.particles.emit(.stompBurst, at: chest + forward * 0.4, direction: forward, scale: 0.8)
        if kind == .lidling { guardBroken = 7; daze(1.5, world: world) }
    }

    func damage(_ amount: Int, shove: Vec3, by source: HitSource? = nil, world: World) {
        guard alive else { return }
        health -= amount; flash = 1; kick(-7)
        let push = shove.flat, l = push.length
        jolt.strike(along: l > 0.1 ? push : chest - world.player.chest, force: (source?.isHeavy == true ? 1.35 : 1) / sqrt(traits.weight), calm: world.camera.reduceMotion)
        knock = (l > 13 ? push * (13 / l) : push) / traits.weight
        if l > 0.1 { leanSpeed += push / l * (6 / traits.weight) }
        world.particles.emit(.hitSpark, at: chest, direction: (push + .up).unit, scale: source?.isHeavy == true ? 1.6 : 1)
        world.play(.hitEnemy, at: position)
        if health <= 0 { verticalSpeed = max(3.5, shove.y * 0.7); knock *= 0.8; defeat(world: world, dropAt: chest); return }
        world.addHitStop(0.045)
        lostTimer = 0
        if kind == .stovegut { return }                                  // hardly noticed
        charge = 0
        if state == .airborne {                                          // juggled: every blow keeps it up, a slam sends it down
            if source == .slam { verticalSpeed = -16 } else { verticalSpeed = max(verticalSpeed, shove.y > 7 ? shove.y * 0.8 : 4.6); knock *= 0.5 }
            time = 0; return
        }
        if !flies, shove.y > 5 || source == .launch, kind != .thornback || helpless { toss(shove.y / traits.weight); return }
        switch state {
        case .stunned, .flipped: break                                   // stays open for the whole combo
        case .windup, .attack: if kind != .thornback { enter(.stagger) } // a charge has too much momentum to flinch
        default: enter(.stagger)
        }
    }
    /// Off its feet, head over heels.
    func toss(_ up: Float) {
        verticalSpeed = up; grounded = false; bounced = false; charge = 0
        let away = knock.flat.unit
        rollAxis = away == .zero ? yawRight(yaw) : simd_cross(.up, away)
        enter(.airborne)
    }
    /// Back on the floor after a throw: one bounce, then it lies there for a breath.
    func settleDown(world: World) {
        world.particles.emit(.landPuff, at: position, scale: 0.8); kick(-6)
        if !bounced, knock.length > 3.5 { bounced = true; verticalSpeed = 3.4; grounded = false; knock *= 0.6 } else { knock *= 0.4; enter(.stagger) }
    }

    private func blow(_ hit: Hit, world: World) -> Bool {
        let wind = hit.knock.length > 0.1 ? hit.knock : (chest - hit.center).unit * 8
        if burning, !flies, kind != .thornback, state != .airborne {     // the gale lifts what burns, and carries the fire along
            knock = wind.flat * 1.1; blown = true; toss(8.5)
            world.enemies.spread(fireFrom: self, reach: 3.2, limit: 3, world: world)
            world.particles.emit(.emberBurst, at: chest, direction: wind.unit, scale: 1.4)
            return true
        }
        switch kind {
        case .thornback:
            if state == .flipped { knock = wind.flat * 0.45; return true }
            guard steady <= 0 else { return false }
            flip(world: world, wind: wind)
        case .stovegut:
            if helpless { knock = wind.flat * 0.35 } else { lean = wind.flat.unit * 0.06; return false }
        case .lidling where hasLid:
            breakGuard(world: world); knock = wind.flat * 0.5
        case .drizzle, .wispmoth:
            knock = wind * 1.25 + Vec3(0, 1.5, 0); charge = 0; stunLength = 1.3
            if state != .stunned { enter(.stunned) } else { time = min(time, 0.4) }
        case .gloamb, .lidling:
            knock = wind.flat; blown = true; charge = 0
            if state != .stagger { verticalSpeed = 3; grounded = false; enter(.stagger) }
        }
        return true
    }

    private func flip(world: World, wind: Vec3) {
        enter(.flipped); stunLength = 3.2; verticalSpeed = 5.5; grounded = false; knock = wind.flat * 0.4; charge = 0
        world.play(.enemyAlert, at: position)
    }

    func defeat(world: World, dropAt p: Vec3) {
        guard alive else { return }
        alive = false; vanish = Self.farewell; flash = 1; health = 0; burn = 0
        let away = knock.flat.unit; rollAxis = away == .zero ? yawRight(yaw) : simd_cross(.up, away)
        world.particles.emit(.stompBurst, at: chest, scale: kind == .stovegut ? 1.6 : 0.8)
        world.play(.enemyDefeated, at: position)
        world.addHitStop(0.07)
        world.objects.drop(.glimmer, count: isMinion ? 1 : traits.glimmers, at: p)
        let missing = world.progress.maxHealth - world.player.health
        if missing > 0 && world.enemies.random(0, 1) < (missing >= 3 ? 0.6 : 0.3) { world.objects.drop(.petal, count: 1, at: p) }
        if !isMinion { world.progress.collected.insert(id) }
    }
}
