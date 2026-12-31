import Foundation
import simd

/// Behaviour per kind. `think` returns the velocity the creature wants; Enemy.swift turns that into safe motion.
extension Enemy {
    func think(world: World, dt: Float) -> Vec3 {
        let to = toPlayer(world), flat = to.flat, dist = flat.length
        switch state {
        case .patrol:
            if notices(world) { startAlert(world: world); return .zero }
            return wander(world: world, dt: dt)
        case .alert:
            face(flat, rate: 12, dt: dt)
            if time > 0.5 { rest = 0.15; enter(.chase) }
            return hover(world: world, over: 1.9)
        case .goHome:
            if time > 1.5 && notices(world) { startAlert(world: world); return .zero }
            let back = (home - position).flat
            if back.length < 1 { enter(.patrol); goal = home; return .zero }
            face(back, rate: 6, dt: dt)
            return back.unit * traits.patrolSpeed * 2 + hover(world: world, over: 1.7)
        case .stagger:
            if time > 0.4 && (grounded || flies) { enter(.chase) }
            return .zero
        case .airborne:
            if grounded, time > 0.06 { settleDown(world: world) } else if time > 3 { enter(.stagger) }
            return .zero
        case .chase where !staysEngaged(world):
            charge = 0; enter(.goHome)
            return .zero
        case .stunned, .flipped:
            return dazed(world: world, dt: dt)
        default:
            switch kind {
            case .gloamb: return gloamb(world: world, flat: flat, dist: dist, dt: dt)
            case .thornback: return thornback(world: world, flat: flat, dist: dist, dt: dt)
            case .wispmoth: return wispmoth(world: world, flat: flat, dist: dist, dt: dt)
            case .lidling: return lidling(world: world, flat: flat, dist: dist, dt: dt)
            case .drizzle: return drizzle(world: world, flat: flat, dist: dist, dt: dt)
            case .stovegut: return stovegut(world: world, flat: flat, dist: dist, dt: dt)
            }
        }
    }

    func startAlert(world: World) {
        enter(.alert); kick(4)
        if !flies { verticalSpeed = 4.6; grounded = false } else { knock += Vec3(0, 3, 0) }
        world.play(.enemyAlert, at: position)
    }

    /// Asks for a turn to attack; the length of the warning comes with the answer.
    private func turnGranted(_ world: World, _ dt: Float) -> Bool {
        guard let scale = world.enemies.grant(self, world: world) else { waiting += dt; return false }
        waiting = 0; pace = scale * (courage > 0 ? 0.82 : 1)
        return true
    }
    /// Waiting for a turn: spread out round the hero instead of queueing up in front of him.
    private func flank(world: World, flat: Vec3, dist: Float, at range: Float) -> Vec3 {
        let out = -flat.unit, side = Vec3(-out.z, 0, out.x)
        let way = world.enemies.crowding(self, side: side, hero: world.player.position, world: world)
        if blocked > 0.4 { strafe = -strafe; blocked = 0 }
        return side * (abs(way) > 0.05 ? way * 2.2 : strafe * 0.8) + out * clamp((range - dist) * 1.5, -traits.chaseSpeed, 1.8)
    }

    private func face(_ dir: Vec3, rate: Float, dt: Float) { if dir.length > 0.05 { yaw = wrapAngle(dampAngle(yaw, yawOf(dir), rate, dt)) } }

    private func wander(world: World, dt: Float) -> Vec3 {
        rest -= dt
        let to = (goal - position).flat, float = hover(world: world, over: 1.7)
        if rest > 0 { return float }
        if to.length < 0.4 || blocked > 0.5 || time > 9 {
            let a = world.enemies.random(-.pi, .pi), r = leash * 0.65 * world.enemies.random(0.2, 1).squareRoot()
            goal = home + yawForward(a) * r
            rest = world.enemies.random(0.8, 2.4); time = 0; blocked = 0
            return float
        }
        face(to, rate: 5, dt: dt)
        return to.unit * traits.patrolSpeed + float
    }

    private func dazed(world: World, dt: Float) -> Vec3 {
        trail -= dt
        if trail <= 0 && kind == .thornback { trail = 0.25; world.particles.emit(.seedFuse, at: position + Vec3(0, 1.15, 0), scale: 0.6, tint: Vec3(1, 0.85, 0.35)) }
        tumble = damp(tumble, state == .flipped ? 1 : 0, 10, dt)
        if flies { tumble = max(0, 1 - time / stunLength) }
        guard time > stunLength, grounded || flies else { return .zero }
        if state == .flipped { verticalSpeed = 5; grounded = false; steady = 1.6 }
        poise = Enemy.fullPoise
        rest = 0.6; enter(.chase)
        return .zero
    }

    // MARK: Gloamb: scurry close, crouch, pounce, lie flat for a moment

    private func gloamb(world: World, flat: Vec3, dist: Float, dt: Float) -> Vec3 {
        tumble = 0
        switch state {
        case .chase:
            rest -= dt; face(flat, rate: 9, dt: dt)
            if dist < 5.2 && rest <= 0 && grounded && seesPlayer {
                if turnGranted(world, dt) { enter(.windup); return .zero }
                return flank(world: world, flat: flat, dist: dist, at: 3.4)
            }
            if blocked > 2.5 { enter(.goHome); return .zero }
            return dist > 2.6 ? flat.unit * traits.chaseSpeed : (dist < 1.6 ? flat.unit * -1.6 : .zero)
        case .windup:                         // crouches and glows; aim follows until the last moment
            charge = min(time / (0.55 * pace), 1)
            squash = damp(squash, -0.34, 14, dt); squashSpeed = 0
            if time < 0.42 * pace { face(flat, rate: 10, dt: dt) }
            if time > 0.55 * pace { pounce(world: world, distance: dist) }
            return .zero
        case .attack:
            charge = max(0, charge - dt * 3)
            if !landed && touchesPlayer(world) && playerActive(world) {
                landed = world.player.takeDamage(1, from: position, world: world)
                if landed { attackVelocity *= -0.35 }
            }
            if (grounded && time > 0.12) || time > 1.6 {
                world.particles.emit(.landPuff, at: position, scale: 0.7)
                kick(-5); enter(.recover)
                return .zero
            }
            return attackVelocity
        default:
            charge = 0
            if time > 0.95 { rest = world.enemies.random(0.3, 0.9) * (tier > 0 ? 0.6 : 1); enter(.chase) }
            return .zero
        }
    }

    /// Ballistic leap, shortened until it lands on real ground.
    private func pounce(world: World, distance: Float) {
        let air: Float = 0.5, reach = clamp(distance + 0.4, 1.4, 5.6), dir = forward
        for part: Float in [1, 0.75, 0.5, 0.3] {
            guard let g = ground(at: position + dir * reach * part, world: world, down: 1.6) else { continue }
            attackVelocity = dir * (reach * part / air)
            verticalSpeed = Enemy.gravity * air * 0.5 + clamp(g.point.y - position.y, -1.6, 0.8) / air
            grounded = false; landed = false; kick(9); enter(.attack)
            world.play(.jump, at: position); world.particles.emit(.jumpPuff, at: position, scale: 0.6)
            return
        }
        charge = 0; enter(.recover)
    }

    // MARK: Thornback: squares up, paws the ground, charges in a dead straight line

    private func thornback(world: World, flat: Vec3, dist: Float, dt: Float) -> Vec3 {
        tumble = damp(tumble, 0, 12, dt)
        switch state {
        case .chase:
            rest -= dt; face(flat, rate: 3.2, dt: dt)
            if blocked > 3 { enter(.goHome); return .zero }
            if dist < 10 && rest <= 0 && grounded && seesPlayer && simd_dot(flat.unit, forward) > 0.97, turnGranted(world, dt) {
                enter(.windup); world.play(.enemyAlert, at: position)
                return .zero
            }
            return dist > 7 ? forward * traits.chaseSpeed : .zero
        case .windup:
            charge = min(time / (0.8 * pace), 1)
            if time < 0.6 * pace { face(flat, rate: 4, dt: dt) }
            puff(.dust, every: 0.09, world: world, dt: dt)
            if time > 0.8 * pace { attackVelocity = forward * 11; travelled = 0; landed = false; kick(5); world.play(.dash, at: position); enter(.attack) }
            return forward * -0.7
        case .attack:
            travelled += 11 * dt
            puff(.dust, every: 0.04, world: world, dt: dt)
            if playerActive(world) && touchesPlayer(world, reach: 0.1) && world.player.takeDamage(1, from: position, world: world) {
                landed = true; charge = 0; enter(.recover)
                return .zero
            }
            if travelled > 9.5 || time > 1.4 { daze(2.2, world: world) }  // missed: winded long enough to run up and answer
            return attackVelocity
        default:
            charge = 0
            if time > 1.0 { rest = tier > 1 ? 0.2 : 0.4; enter(.chase) }
            return .zero
        }
    }

    func daze(_ seconds: Float, world: World) { charge = 0; stunLength = seconds; enter(.stunned); kick(-5) }

    // MARK: Wispmoth: circles at a distance, gathers light, spits a slow orb

    private func wispmoth(world: World, flat: Vec3, dist: Float, dt: Float) -> Vec3 {
        tumble = damp(tumble, 0, 8, dt)
        face(flat, rate: 7, dt: dt)
        let float = hover(world: world, over: 1.8, near: world.player.position.y)
        switch state {
        case .chase:
            rest -= dt
            if rest <= -0.8 && seesPlayer && dist < 12 && !world.enemies.shots.isFull, turnGranted(world, dt) { enter(.windup); return float }
            if blocked > 0.3 { strafe = -strafe; blocked = 0 }
            let away = flat.unit, side = Vec3(-away.z, 0, away.x) * strafe
            let outward = (position - home).flat
            let tether = outward.length > leash ? outward.unit * -2.5 : .zero
            return side * traits.chaseSpeed * 0.8 + away * clamp((dist - 6.5) * 1.2, -traits.chaseSpeed, traits.chaseSpeed) + tether + float
        case .windup:
            if charge == 0 { world.play(.enemyAlert, at: position) }
            charge = min(max(time / (0.75 * pace), 0.01), 1)
            if time > 0.75 * pace {
                charge = 0; landed = tier == 0; spit(world: world, flat: flat)
                enter(.recover)
            }
            return float * 0.5
        default:                              // away from the Meadow a second orb follows the first
            charge = landed ? 0 : min(time / 0.45, 1)
            if !landed && time > 0.45 { landed = true; spit(world: world, flat: flat) }
            if time > 0.7 { charge = 0; rest = world.enemies.random(0.2, 0.8); if world.enemies.random(0, 1) < 0.4 { strafe = -strafe }; enter(.chase) }
            return float
        }
    }

    // MARK: Lidling: shuffles up behind its lid, then bashes with it and forgets to cover itself

    private func lidling(world: World, flat: Vec3, dist: Float, dt: Float) -> Vec3 {
        tumble = damp(tumble, 0, 10, dt)
        switch state {
        case .chase:
            rest -= dt; face(flat, rate: hasLid ? 4 : 9, dt: dt)
            if blocked > 2.5 { enter(.goHome); return .zero }
            if dist < 3.5, rest <= 0, grounded, seesPlayer {
                if turnGranted(world, dt) { enter(.windup); return .zero }
                return flank(world: world, flat: flat, dist: dist, at: 3)
            }
            return dist > 2.4 ? flat.unit * traits.chaseSpeed * (hasLid ? 0.8 : 1.1) : dist < 1.5 ? flat.unit * -1.4 : .zero
        case .windup:
            charge = min(time / (0.62 * pace), 1)
            if charge < 0.75 { face(flat, rate: 9, dt: dt) }
            if charge >= 1 { attackVelocity = forward * 9.5; landed = false; kick(5); world.play(.dash, at: position); enter(.attack) }
            return forward * -0.8
        case .attack:
            puff(.dust, every: 0.05, world: world, dt: dt)
            if !landed, playerActive(world), touchesPlayer(world, reach: 0.2) { landed = world.player.takeDamage(1, from: position, world: world); if landed { enter(.recover) } }
            if time > 0.36 { enter(.recover); kick(-4) }
            return attackVelocity * (1 - time)
        default:
            charge = 0
            if time > (tier > 1 ? 0.95 : 1.2) { rest = world.enemies.random(0.5, 1.1); enter(.chase) }
            return .zero
        }
    }

    // MARK: Drizzle: keeps behind its friends and rains courage on them; alone it can only spit

    private func drizzle(world: World, flat: Vec3, dist: Float, dt: Float) -> Vec3 {
        tumble = damp(tumble, 0, 8, dt); face(flat, rate: 6, dt: dt)
        let float = hover(world: world, over: 2.1, near: world.player.position.y), friend = world.enemies.friend(of: self)
        switch state {
        case .chase:
            rest -= dt
            if rest <= -0.6, seesPlayer, dist < 13 {
                if let friend, friend.courage < 1 { landed = true; pace = 1; world.play(.enemyAlert, at: position); enter(.windup); return float }
                if friend == nil, !world.enemies.shots.isFull, turnGranted(world, dt) { landed = false; world.play(.enemyAlert, at: position); enter(.windup); return float }
            }
            if blocked > 0.3 { strafe = -strafe; blocked = 0 }
            let away = flat.unit, side = Vec3(-away.z, 0, away.x) * strafe, outward = (position - home).flat
            var want = away * clamp((dist - 7.5) * 1.2, -traits.chaseSpeed, traits.chaseSpeed)
            if let friend { want += ((friend.position - away * -2.5) - position).flat * 0.6 } else { want += side * 1.6 }
            if outward.length > leash { want += outward.unit * -2.5 }
            return (want.length > traits.chaseSpeed ? want.unit * traits.chaseSpeed : want) + float
        case .windup:
            charge = min(max(time / (0.9 * pace), 0.01), 1)
            guard charge >= 1 else { return float * 0.4 }
            charge = 0
            if landed, let friend { friend.courage = 6; world.particles.emit(.waterSplash, at: friend.position + Vec3(0, 0.6, 0), scale: 0.7, tint: Vec3(0.7, 0.45, 1.5)) } else if !landed { spit(world: world, flat: flat) }
            enter(.recover)
            return float
        default:
            charge = 0
            if time > 0.8 { rest = world.enemies.random(1.2, 2.2); if world.enemies.random(0, 1) < 0.4 { strafe = -strafe }; enter(.chase) }
            return float
        }
    }

    // MARK: Stovegut: wades in, lifts both fists, and shakes the ground; its fists stay stuck for a while

    private func stovegut(world: World, flat: Vec3, dist: Float, dt: Float) -> Vec3 {
        tumble = damp(tumble, 0, 6, dt)
        switch state {
        case .chase:
            rest -= dt; face(flat, rate: 3, dt: dt)
            if blocked > 3 { enter(.goHome); return .zero }
            if dist < 3.1, rest <= 0, grounded, seesPlayer, simd_dot(flat.unit, forward) > 0.8, turnGranted(world, dt) { enter(.windup); world.play(.enemyAlert, at: position); return .zero }
            return dist > 2.2 ? forward * traits.chaseSpeed : .zero
        case .windup:
            charge = min(time / (0.95 * pace), 1)
            if charge < 0.7 { face(flat, rate: 3.5, dt: dt) }
            guard charge >= 1 else { return .zero }
            let p = position + forward * 1.5, floor = ground(at: p, world: world, down: 1.5)?.point ?? position
            world.play(.bossSlam, at: p); world.shake(0.3); world.particles.emit(.bossSlam, at: floor, scale: 0.9); kick(-6)
            if playerActive(world), (world.player.position - p).flat.length < 1.75, world.player.position.y < position.y + 1.3 { world.player.takeDamage(1, from: position, world: world) }
            world.enemies.hazards.ring(at: floor, speed: 7, limit: 6.5)
            enter(.recover)
            return .zero
        default:
            charge = 0
            if time > (tier > 1 ? 1.5 : 1.9) { poise = min(poise + 2, Enemy.fullPoise); rest = 0.7; enter(.chase) }
            return .zero
        }
    }
    private func spit(world: World, flat: Vec3) {
        kick(6); knock += flat.unit * -3
        let from = muzzle, aim = (world.player.chest - from).unit
        world.enemies.shots.fire(from: from, velocity: (aim == .zero ? forward : aim) * 7.5, owner: id, world: world)
    }
    var muzzle: Vec3 { position + forward * 0.6 + Vec3(0, -0.05, 0) }

    /// Vertical velocity that keeps flyers bobbing `over` metres above the ground. Zero for walkers.
    private func hover(world: World, over: Float, near y: Float? = nil) -> Vec3 {
        guard flies else { return .zero }
        var floor = home.y
        if let h = world.collision.raycast(origin: position, direction: Vec3(0, -1, 0), maxDistance: 7) { floor = h.point.y }
        let level = max(floor + 1.2, y.map { clamp($0, floor - 1, floor + 2.5) + over } ?? floor + over)
        return Vec3(0, clamp((level + sin(gait * 0.09) * 0.2 - position.y) * 3, -3.5, 3.5), 0)
    }

    private func puff(_ effect: ParticleEffect, every: Float, world: World, dt: Float) {
        trail -= dt
        if trail <= 0 { trail = every; world.particles.emit(effect, at: position - forward * 0.5 + Vec3(0, 0.1, 0), direction: (-forward + .up).unit, scale: 0.8) }
    }

    // MARK: Walls and ledges

    func react(to obstacle: Obstacle, world: World, dt: Float) {
        guard obstacle != .none else { blocked = max(0, blocked - dt); return }
        blocked += dt
        switch (kind, state) {
        case (.thornback, .attack):
            if obstacle == .wall {
                knock = forward * -5; daze(2.6, world: world); flash = 0.5
                world.particles.emit(.stompBurst, at: chest + forward * 0.6, direction: -forward)
                world.play(.bossSlam, at: position)
                if toPlayer(world).length < 18 { world.shake(0.2) }
            } else { daze(2.2, world: world); puff(.landPuff, every: 0, world: world, dt: dt) }
        case (_, .stunned) where flies && knock.length > 5 && time > 0.03:
            knock = .zero; damage(1, shove: .zero, world: world)        // blown into something hard
        case (_, .goHome) where blocked > 2.5:
            home = position; goal = position; enter(.patrol)            // cannot get back: settle here
        default: break
        }
    }

    // MARK: Drawing

    /// Over the head, where it shows past the hero: a hot star swelling before an attack, small stars circling while dazed.
    private func emitMood(into scene: inout FrameScene) {
        let top = position + Vec3(0, kind == .thornback ? 1.55 : kind == .stovegut ? 2.45 : kind == .drizzle ? 1.25 : (flies ? 0.75 : 1.5), 0)
        if state == .windup {
            let beat = 1 + 0.12 * sin(time * 40)
            scene.sprite(.star, at: top, size: (0.16 + 0.34 * charge) * beat, color: Vec3(1.6, 0.05, 0.1), angle: time * 3, additive: 0)
            scene.sprite(.star, at: top, size: (0.08 + 0.18 * charge) * beat, color: Vec3(7, 4.5, 1.4), angle: time * 3, additive: 0)
        } else if state == .stunned && !burning || state == .flipped {
            for i in 0..<3 {
                let a = time * 5 + Float(i) * 2 * .pi / 3
                scene.sprite(.star, at: top + Vec3(cos(a) * 0.5, 0.06 * sin(a * 2), sin(a) * 0.5), size: 0.17, color: Vec3(3.6, 2.1, 0.2), angle: a, additive: 0)
            }
        }
    }

    func emit(into scene: inout FrameScene, nearby: Bool) {
        let key = UInt64(10_000 + id * 16)
        // A defeated Gloam tumbles on, thins out and brightens until only light is left.
        let gone = alive ? 0 : 1 - vanish / Enemy.farewell, melt = smoothstep01((gone - 0.35) / 0.65)
        let pop = (1 - melt * 0.75) * (alive ? 1 : 1 + sin(min(gone * 4, 1) * .pi) * 0.12)
        let breathe = sin(gait * 0.35) * 0.02, squash = jolt.squash(squash), lean = jolt.lean(lean)
        let sy = (1 + squash + breathe) * pop * (1 + melt * 0.9), sxz = (1 - squash * 0.5) * pop
        let scale = simd_float4x4.scale(Vec3(sxz, sy, sxz))
        let shiver = charge > 0 && state == .windup ? sin(time * 70) * 0.025 * charge : 0
        // Anger warms the ink, so a windup never reads as a white hit flash. Courage is violet, fire orange, farewell gold.
        var ink = lerp(Vec3(1, 1, 1), Vec3(1.45, 0.62, 0.8), min(charge, 1) * (kind == .stovegut || kind == .lidling ? 0.45 : 1))
        if courage > 0 { ink *= lerp(Vec3(1, 1, 1), Vec3(1.15, 0.85, 1.9), 0.7 + 0.3 * sin(time * 6)) }
        if burning { ink = lerp(ink, Vec3(2.2, 0.9, 0.35), 0.45 + 0.2 * sin(time * 23)) }
        let heat = Vec4(lerp(ink, Vec3(4, 2.6, 0.9), melt), 1), shine = melt * 3 + (burning ? 0.5 : 0) + (courage > 0 ? 0.35 : 0)
        let middle = position + Vec3(0, max(traits.chest, 0.01), 0)
        var body = simd_float4x4.identity                                // whole-body motion from blows: bends at the feet, rolls about the middle
        if roll != 0 { body = .translation(middle) * .rotation(roll, rollAxis) * .translation(-middle) }
        if lean.length > 0.004, alive { body = .translation(position) * .rotation(min(lean.length, 0.7), simd_cross(.up, lean.unit)) * .translation(-position) * body }
        body = .translation(jolt.shift) * body
        func part(_ mesh: MeshID, _ n: UInt64, _ m: simd_float4x4, glow: Float = 0) {
            scene.instances.append(RenderInstance(mesh: mesh, transform: body * m, key: key + n, tint: heat, flash: flash * 0.75 * (1 - melt), glow: glow + shine))
        }
        if alive { emitMood(into: &scene) }
        if nearby, burning || melt > 0 { scene.lights.append(PointLight(position: middle, radius: 5, color: Vec3(3, 1.6, 0.5) * (burning ? 0.9 : melt * (1 - gone) * 4))) }
        switch kind {
        case .gloamb:
            let hop = grounded ? abs(sin(gait)) * 0.16 * stride : 0
            let root = simd_float4x4.translation(position + Vec3(0, hop, 0)) * .alignUp(groundNormal) * .rotY(yaw) * .translation(Vec3(shiver, 0, 0))
            part(.gloambBody, 0, root * .rotX(-clamp(verticalSpeed * 0.03, -0.35, 0.35)) * scale, glow: charge * 1.2)
            for (i, side) in [Float(-1), 1].enumerated() {
                let swing = sin(gait + (side > 0 ? .pi : 0)) * stride
                part(.gloambFoot, UInt64(1 + i), root * .translation(Vec3(side * 0.24, 0.22 + max(0, swing) * 0.12, -swing * 0.16)) * .rotX(swing * 0.5) * .scale(pop))
            }
        case .thornback:
            let bob = abs(sin(gait * 1.2)) * 0.05 * stride
            // Rolls about its middle so that on its back the spikes rest on the ground.
            let roll = simd_float4x4.translation(Vec3(0, 0.45, 0)) * .rotZ(tumble * .pi) * .translation(Vec3(0, -0.45, 0))
            let dizzy = state == .stunned ? sin(time * 9) * 0.07 : 0
            let root = simd_float4x4.translation(position + Vec3(0, bob, 0)) * .alignUp(groundNormal) * .rotY(yaw + dizzy) * .translation(Vec3(shiver, 0, 0)) * roll
            part(.thornbackBody, 0, root * .rotX(state == .windup ? -0.12 * charge : 0) * scale, glow: charge * 0.9)
            let kicking = tumble > 0.4 ? Float(1) : stride + (state == .windup ? charge * 0.8 : 0)
            for i in 0..<4 {
                let x: Float = i % 2 == 0 ? -0.34 : 0.34, z: Float = i < 2 ? -0.36 : 0.36
                let swing = sin(gait * 1.6 + (i == 0 || i == 3 ? 0 : .pi)) * kicking
                part(.thornbackLeg, UInt64(1 + i), root * .translation(Vec3(x, 0.32, z)) * .rotX(swing * 0.6) * .scale(pop))
            }
        case .lidling:
            let hop = grounded ? abs(sin(gait)) * 0.1 * stride : 0, daze = state == .stunned ? sin(time * 9) * 0.14 : 0
            let root = simd_float4x4.translation(position + Vec3(0, hop, 0)) * .alignUp(groundNormal) * .rotY(yaw) * .translation(Vec3(shiver, 0, 0)) * .rotZ(daze)
            let bow: Float = state == .attack ? -0.35 : state == .windup ? 0.25 * charge : 0
            part(.lidlingBody, 0, root * .rotX(bow) * scale, glow: charge * 0.5)
            for (i, side) in [Float(-1), 1].enumerated() {
                let swing = sin(gait + (side > 0 ? .pi : 0)) * stride
                part(.gloambFoot, UInt64(1 + i), root * .translation(Vec3(side * 0.2, 0.22 + max(0, swing) * 0.1, -swing * 0.14)) * .rotX(swing * 0.5) * .scale(pop))
            }
            if hasLid {
                let down: Float = state == .recover ? 1 : 0, push: Float = state == .attack ? 0.3 : state == .windup ? -0.12 * charge : 0
                part(.lidlingLid, 3, root * .translation(Vec3(0.02 + down * 0.42, 0.52 - down * 0.26, -0.46 - push + down * 0.3)) * .rotY(down * -1.1) * .rotX(-0.1 + bow) * .scale(pop), glow: charge * 0.1)
            }
        case .drizzle:
            let wet = state == .stunned, root = simd_float4x4.translation(position) * .rotY(yaw) * .rotZ(tumble * sin(time * 13) * 0.6 + sin(gait * 0.07) * 0.06) * .rotX(stride * -0.12 + shiver)
            part(.drizzleBody, 0, root * scale, glow: charge * 1.4)
            if !burning { part(.drizzleParasol, 1, root * .translation(Vec3(0.1, 0.72, 0.02)) * .rotX(wet ? 0.9 : 0.1) * .rotY(gait * 0.05 + charge * time * 6) * .scale(pop * (1 + charge * 0.08)), glow: charge) }
            if nearby { scene.lights.append(PointLight(position: position, radius: 4 + charge * 2, color: Vec3(0.6, 0.4, 1.4) * (0.6 + charge * 1.6))) }
        case .stovegut:
            let sway = sin(gait * 0.55) * 0.07 * stride, daze = state == .stunned
            let root = simd_float4x4.translation(position + Vec3(0, abs(sin(gait * 0.55)) * 0.06 * stride, 0)) * .alignUp(groundNormal) * .rotY(yaw) * .rotZ(sway + (daze ? sin(time * 5) * 0.12 : 0)) * .rotX(daze ? 0.3 : state == .windup ? 0.2 * charge : state == .recover ? -0.22 : 0)
            part(.stovegutBody, 0, root * scale, glow: 0.12 + charge * 0.3)
            for (i, side) in [Float(-1), 1].enumerated() {
                let swing = sin(gait * 0.55 + (side > 0 ? .pi : 0)) * stride
                var at = Vec3(side * 0.95, 0.75 + swing * 0.08, -0.2 - swing * 0.3)
                if state == .windup { let u = smoothstep01(charge * 1.4); at = lerp(at, Vec3(side * 0.55, 2.15 + shiver * 2, -0.15), u) }
                if state == .recover { at = lerp(Vec3(side * 0.42, 0.24, -1.45), at, smoothstep01((time - 1.3) / 0.4)) + Vec3(time < 1.3 ? sin(time * 34) * 0.015 : 0, 0, 0) }
                if daze { at = Vec3(side * 1.05, 0.3, -0.1) }
                part(.stovegutFist, UInt64(1 + i), root * .translation(at) * .rotX(state == .windup ? -1.2 * charge : state == .recover ? 1.3 : 0.4) * .scale(Vec3(side * pop, pop, pop) * 1.15), glow: charge * 0.8)
            }
            if nearby { scene.lights.append(PointLight(position: root.point(Vec3(0, 0.7, -0.9)), radius: 4.5, color: Vec3(2.6, 1.0, 0.3) * (0.5 + charge * 1.4))) }
        case .wispmoth:
            let root = simd_float4x4.translation(position) * .rotY(yaw) * .rotZ(tumble * sin(time * 16) * 0.9) * .rotX(stride * -0.18 + shiver)
            part(.wispmothBody, 0, root * scale, glow: charge * 2)
            let beat = sin(gait) * (0.55 + charge * 0.15) + 0.15
            let right = simd_float4x4.translation(Vec3(0.12, 0.12, 0.08)) * .rotZ(beat)
            part(.wispmothWing, 1, root * right * scale)
            part(.wispmothWing, 2, root * .scale(Vec3(-1, 1, 1)) * right * scale)
            if charge > 0.02 { part(.gloamShot, 3, .translation(muzzle) * .rotY(time * 6) * .scale(charge), glow: 1.5) }
            if nearby { scene.lights.append(PointLight(position: position, radius: 4 + charge * 2, color: Vec3(0.75, 0.45, 1.2) * (0.8 + charge * 1.6))) }
        }
    }
}
