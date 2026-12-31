import Foundation
import simd

/// The three tools and their projectiles. Staff attacks live in Player.
final class ToolSystem {
    /// 0...1 recharge of the active tool (1 = ready), for the HUD ring.
    private(set) var charge: Float = 1
    /// True while the bellows are blowing under an airborne player: Player limits fall speed to 2.2 m/s.
    private(set) var hovering = false
    private(set) var isBlowing = false

    private struct Ember { var position: Vec3, velocity: Vec3, life: Float = 2.5, trail: Float = 0, serial: Int }
    private struct Seed { var position: Vec3, velocity: Vec3, fuse: Float = ToolSystem.fuse, spin: Float = 0, spark: Float = 0, serial: Int, small = false }
    private var embers: [Ember] = [], seeds: [Seed] = []
    private var serial = 0
    private var emberReady: Float = 1, seedReady: Float = 1        // 0...1
    private(set) var air: Float = 1                                // bellows breath, refilled by standing
    private var gustTimer: Float = 0, gustSound: Float = 0, puff: Float = 0, deniedHold = false, hurry = false

    private static let emberReload: Float = 0.45, seedReload: Float = 1.6, airTime: Float = 1.6, fuse: Float = 1.2
    private static let emberGravity: Float = 14, seedGravity: Float = 20, blastRadius: Float = 3.2, maxSeeds = 3

    // MARK: Frame

    func update(world: World, input: InputState, dt: Float) {
        chooseTool(world: world, input: input)
        let player = world.player, tool = world.progress.activeTool
        emberReady = min(1, emberReady + dt / Self.emberReload)
        seedReady = min(1, seedReady + dt / Self.seedReload)
        if player.grounded { air = 1 }
        hurry = input.toolHeld && tool == .burstSeed && world.progress.level(of: .seed) >= 2

        let canAct = !player.controlLocked && !player.isDead && world.phase == .playing
        isBlowing = false; hovering = false
        if canAct {
            if input.toolPressed { press(tool, world: world) }
            if input.toolHeld, tool == .gustBellows { blow(world: world, dt: dt) }
            else if air > 0, player.wantsGlide, world.progress.tools.contains(.gustBellows) { blow(world: world, dt: dt) }      // Dash kept down in a fall
        }
        if !input.toolHeld { deniedHold = false }
        if !isBlowing { gustTimer = 0; gustSound = 0 }

        updateEmbers(world: world, dt: dt)
        updateSeeds(world: world, dt: dt)
        charge = switch tool { case .emberToss: emberReady; case .burstSeed: seedReady; case .gustBellows: air; case nil: 0 }
    }

    private func chooseTool(world: World, input: InputState) {
        let owned = world.progress.tools
        if let t = world.progress.activeTool, owned.contains(t) {} else {
            let first = ToolKind.allCases.first { owned.contains($0) }
            if world.progress.activeTool != first { world.progress.activeTool = first }
        }
        guard input.cycleTool != 0, let now = world.progress.activeTool else { return }
        let all = ToolKind.allCases, n = all.count, direction = input.cycleTool > 0 ? 1 : n - 1
        for step in 1..<n {
            let next = all[(now.rawValue + direction * step) % n]
            if owned.contains(next) { world.progress.activeTool = next; world.play(.toolSwitch); return }
        }
        world.play(.denied)                                        // nothing else to switch to
    }

    private func press(_ tool: ToolKind?, world: World) {
        switch tool {
        case .emberToss where emberReady >= 1: throwEmber(world: world)
        case .burstSeed where seedReady >= 1 && seeds.count(where: { !$0.small }) < Self.maxSeeds: throwSeed(world: world)
        case .gustBellows where world.player.grounded || air > 0: break      // blow() takes over while held
        default: world.play(.denied); deniedHold = true
        }
    }

    /// Velocity that carries something from `a` to `b` in `t` seconds.
    private func lob(from a: Vec3, to b: Vec3, in t: Float, gravity: Float) -> Vec3 { (b - a) / t + Vec3(0, 0.5 * gravity * t, 0) }

    // MARK: Ember toss

    private func throwEmber(world: World) {
        emberReady = 0; serial += 1
        let p = world.player, aim = p.toolAim, from = muzzle(p, reach: 0.55, height: 0.25, world: world)
        let velocity: Vec3
        if let t = world.enemies.nearestTarget(from: p.chest, direction: aim, range: 15) {
            velocity = lob(from: from, to: t, in: clamp((t - from).length / 16, 0.18, 0.9), gravity: Self.emberGravity)
        } else {
            velocity = aim * 13.5 + Vec3(0, 3.4, 0)
        }
        embers.append(Ember(position: from, velocity: velocity, serial: serial))
        if world.progress.level(of: .ember) >= 2 { serial += 1; embers.append(Ember(position: from, velocity: simd_float4x4.rotY(0.16).direction(velocity) * 0.97 + Vec3(0, 0.5, 0), serial: serial)) }
        world.play(.ember, at: from)
        world.particles.emit(.emberBurst, at: from, direction: aim, scale: 0.35)
    }

    /// Launch point in front of the hero, pulled back when a wall is in the way.
    private func muzzle(_ p: Player, reach: Float, height: Float, world: World) -> Vec3 {
        let start = p.chest + Vec3(0, height, 0)
        let free = world.collision.raycast(origin: start, direction: p.toolAim, maxDistance: reach + 0.2).map { max(0, $0.distance - 0.2) } ?? reach
        return start + p.toolAim * min(free, reach)
    }

    private func updateEmbers(world: World, dt: Float) {
        var i = 0
        while i < embers.count {
            if flyEmber(&embers[i], world: world, dt: dt) { i += 1 } else { embers.swapAt(i, embers.count - 1); embers.removeLast() }
        }
    }
    private func flyEmber(_ e: inout Ember, world: World, dt: Float) -> Bool {
        e.life -= dt; e.trail -= dt
        let d = e.velocity * dt + Vec3(0, -0.5 * Self.emberGravity * dt * dt, 0), l = d.length
        e.velocity.y -= Self.emberGravity * dt
        if l > 1e-6, let h = world.collision.raycast(origin: e.position, direction: d / l, maxDistance: l + 0.12) {
            burst(at: h.point + h.normal * 0.15, direction: h.normal, world: world)
            return false
        }
        e.position += d
        if e.trail <= 0 { e.trail = 0.025; world.particles.emit(.emberTrail, at: e.position, direction: -e.velocity.unit) }
        if world.enemies.touches(e.position, radius: 0.2) { burst(at: e.position, direction: -e.velocity.unit, world: world); return false }
        // Braziers, lanterns and the like may have no collider in the ember's way.
        if world.objects.receive(Hit(center: e.position, radius: 0.35, damage: 1, knock: e.velocity.unit * 5, source: .ember), world: world) > 0 {
            showBurst(at: e.position, direction: .up, world: world)
            return false
        }
        return e.life > 0
    }
    private func burst(at p: Vec3, direction: Vec3, world: World) {
        world.applyHit(Hit(center: p, radius: 1.0, damage: 1, knock: .zero, source: .ember))
        showBurst(at: p, direction: direction, world: world)
    }
    private func showBurst(at p: Vec3, direction: Vec3, world: World) {
        world.particles.emit(.emberBurst, at: p, direction: direction)
    }

    // MARK: Gust bellows

    private func blow(world: World, dt: Float) {
        let p = world.player
        if !p.grounded {
            guard air > 0 else {
                if !deniedHold { deniedHold = true; world.play(.denied) }
                return
            }
            air = max(0, air - dt / (world.progress.level(of: .bellows) >= 2 ? 2.4 : Self.airTime))
            hovering = true
        }
        isBlowing = true
        let aim = p.toolAim, nozzle = p.chest + aim * 0.6
        gustTimer -= dt; gustSound -= dt; puff -= dt
        if gustTimer <= 0 {
            gustTimer += 0.15
            if gustTimer <= 0 { gustTimer = 0.15 }
            let strong = world.progress.level(of: .bellows) >= 1
            world.applyHit(Hit(center: p.chest + aim * (strong ? 3 : 2.7), radius: strong ? 2.6 : 2.3, damage: 0, knock: aim * (strong ? 12 : 9), source: .gust))
        }
        if gustSound <= 0 { gustSound = 0.42; world.play(.gust, at: nozzle) }
        if puff <= 0 {
            puff = 0.045
            world.particles.emit(.gust, at: nozzle, direction: aim)
            if hovering { world.particles.emit(.gust, at: p.position, direction: Vec3(0, -1, 0), scale: 0.6) }
        }
    }

    // MARK: Burst seed

    private func throwSeed(world: World) {
        seedReady = 0; serial += 1
        let p = world.player, aim = p.toolAim, from = muzzle(p, reach: 0.6, height: 0.3, world: world)
        var velocity = aim * 9 + Vec3(0, 6, 0)
        if let t = world.enemies.nearestTarget(from: p.chest, direction: aim, range: 10) {
            velocity = lob(from: from, to: t - aim * 0.4, in: clamp((t - from).length / 8, 0.4, 0.95), gravity: Self.seedGravity)
        }
        seeds.append(Seed(position: from, velocity: velocity, serial: serial))
        world.play(.seedThrow, at: from)
    }

    private func updateSeeds(world: World, dt: Float) {
        var i = 0
        while i < seeds.count {
            if rollSeed(&seeds[i], world: world, dt: dt) { i += 1; continue }
            let p = seeds[i].position, small = seeds[i].small
            seeds.swapAt(i, seeds.count - 1); seeds.removeLast()
            explode(at: p, small: small, world: world)
        }
    }
    /// False when it is time to go off.
    private func rollSeed(_ s: inout Seed, world: World, dt: Float) -> Bool {
        s.fuse -= dt * (hurry && !s.small ? 2.2 : 1); s.spark -= dt
        s.velocity.y -= Self.seedGravity * dt
        let breath = world.enemies.inhale(at: s.position)
        if breath != .zero { s.velocity = damp(s.velocity, breath * 2.4, 6, dt) }
        if world.enemies.swallows(s.position) { return false }
        bounce(&s, world: world, dt: dt)
        s.spin += s.velocity.flat.length / 0.22 * dt
        if s.spark <= 0 {
            s.spark = 0.05
            world.particles.emit(.seedFuse, at: s.position + Vec3(0, 0.28, 0), scale: 0.6 + (1 - max(s.fuse, 0) / Self.fuse) * 0.6)
        }
        return s.fuse > 0
    }
    private func bounce(_ s: inout Seed, world: World, dt: Float) {
        let r: Float = 0.2
        var left = dt
        for _ in 0..<3 where left > 1e-5 {
            let d = s.velocity * left, l = d.length
            guard l > 1e-6 else { return }
            guard let h = world.collision.raycast(origin: s.position, direction: d / l, maxDistance: l + r) else { s.position += d; return }
            let go = max(0, h.distance - r)
            s.position += d / l * go; left *= 1 - min(go / l, 1)
            let into = simd_dot(s.velocity, h.normal)
            if into >= 0 { return }
            let slow = into > -1.4                                 // settles and rolls instead of jittering
            let along = s.velocity - h.normal * into
            s.velocity = along * (slow ? exp(-1.8 * dt) : 0.5) - h.normal * (slow ? 0 : into * 0.45)
        }
    }

    private func explode(at p: Vec3, small: Bool, world: World) {
        let level = world.progress.level(of: .seed), radius: Float = small ? 2 : level >= 1 ? 4 : Self.blastRadius
        world.particles.emit(.explosion, at: p, scale: radius / Self.blastRadius); world.play(.explosion, at: p)
        world.shake(small ? 0.2 : 0.5); if !small { world.addHitStop(0.06) }
        world.applyHit(Hit(center: p, radius: radius, damage: small ? 2 : level >= 1 ? 5 : 4, knock: .up * 6, source: .burst))
        if !small, level >= 3 {
            let turn = world.enemies.random(0, 2)
            for i in 0..<3 { serial += 1; seeds.append(Seed(position: p + Vec3(0, 0.3, 0), velocity: yawForward(turn + Float(i) * 2.09) * 4.2 + Vec3(0, 5.5, 0), fuse: 0.6 + 0.12 * Float(i), serial: serial, small: true)) }
        }
        if world.phase == .playing, world.enemies.playerDistance(from: p, world: world) < 1.2 { world.player.takeDamage(1, from: p, world: world) }
    }

    func respawnReset() {
        embers.removeAll(keepingCapacity: true); seeds.removeAll(keepingCapacity: true)
        emberReady = 1; seedReady = 1; air = 1; isBlowing = false; hovering = false; deniedHold = false
    }

    // MARK: Drawing (instance keys 5_000...6_999)

    func emit(into scene: inout FrameScene, world: World) {
        if isBlowing {                                       // hoops of air rolling out of the nozzle, legible against bright grass
            let p = world.player
            for i in 0..<4 {
                let u = (world.time * 2.2 + Float(i) / 4).truncatingRemainder(dividingBy: 1)
                scene.sprite(.ring, at: p.chest + p.toolAim * (0.7 + u * 4), size: 0.25 + u * 1.1, color: Vec3(1.5, 1.9, 2), alpha: 0.6 * (1 - u) * min(u * 6, 1), additive: 0.2)
            }
        }
        for e in embers {
            let face = simd_float4x4.rotY(yawOf(e.velocity))
            scene.instances.append(RenderInstance(mesh: .emberShot, transform: .translation(e.position) * face * .rotX(-e.life * 14) * .scale(1.35), key: UInt64(5_100 + e.serial % 400), glow: 1.5))
            scene.sprite(.soft, at: e.position, size: 0.5, color: Vec3(2.6, 0.75, 0.1), alpha: 0.55, additive: 0.5)
            scene.lights.append(PointLight(position: e.position, radius: 6, color: Vec3(3.2, 1.5, 0.45)))
        }
        for s in seeds {
            let urgency = 1 - max(s.fuse, 0) / Self.fuse
            let blink = 0.5 + 0.5 * sin(urgency * urgency * 55)
            let size = (1 + urgency * 0.25 * blink) * (s.small ? 0.55 : 1)
            scene.instances.append(RenderInstance(mesh: .burstSeed, transform: .translation(s.position) * .rotY(yawOf(s.velocity)) * .rotX(-s.spin) * .scale(size), key: UInt64(5_600 + s.serial % 400),
                                                  flash: blink * urgency * 0.8, glow: blink * 1.5))
            scene.lights.append(PointLight(position: s.position, radius: 4, color: Vec3(2.4, 1.0, 0.3) * blink))
        }
    }
}
