import Foundation
import simd

/// What stands between the hero and each keeper's heart, and which find takes it apart.
///  Meadow: snip the feeding roots (Garden Shears), burn the thorns off (Ember Toss + Ember Charm), throw a beam into its chest (Sun Lens: hold and release Attack).
///  Grotto: one of the singers is real; a clear note shows which (Tuning Fork: hold and release Attack), then its veil can be blown away (Gust Bellows).
///  Cliffs: it rides its own gale out of reach; turn the wind (Storm Vane: hold and release Attack) and it sinks low enough for a Burst Seed.
extension GateGuardian {
    func rebuild(full: Bool, _ world: World) {
        step = 0; verses = 0; need = who == .meadow ? 0 : 1; layers = who == .meadow ? 1 : min(phase, 2); thornsBurn = 0; revealed = 0; veil = 1; lowered = 0
        switch who {
        case .meadow:
            roots = arena.spread(full ? min(phase + 1, 3) : 1, round: seat, from: 2.8, to: 8.5).map { Root(at: $0) }
            thorns = full ? 2 + phase / 2 : 2
        case .grotto:
            let n = phase + 2, from = echoes.isEmpty ? position : echoes[trueOne].position
            echoes = (0..<n).map { _ in Echo(position: from, yaw: yaw, fade: 0.3) }
            trueOne = Int(world.enemies.random(0, Float(n) - 0.01)); choirTurn = world.enemies.random(0, 6)
        case .cliffs: break
        }
    }

    var answer: Answer {
        guard fighting, act != .shift, act != .closing else { return .none }
        if isOpen { return .strike(heart) }
        switch who {
        case .meadow: return roots.first.map { .strike($0.at + Vec3(0, 0.45, 0)) } ?? (thorns > 0 ? .ember(chest) : .charge)
        case .grotto: return revealed > 0 && !echoes.isEmpty ? .gust(echoes[trueOne].position + .up) : spent ? .charge : .none
        case .cliffs: return lowered > 0 ? .seed(position) : spent ? .charge : .none
        }
    }
    var chest: Vec3 { position + facing * 0.9 + Vec3(0, 1.4, 0) }

    func stepHint(_ world: World) -> (String, String)? {
        guard who.missing(world.progress).isEmpty else { return nil }
        switch answer {
        case .strike: return ("Garden Shears", "The glowing roots are feeding it. Snip them with the Lantern Key!")
        case .ember: return ("Ember Charm", "Nothing feeds the thorns now. Toss an ember at them.")
        case .gust: return ("Gust Bellows", "That one is real! Blow its veil away.")
        case .seed: return ("Burst Seed", "It has sunk low. Throw it a seed!")
        case .charge:
            return switch who {
            case .meadow: ("Sun Lens", "Hold Lantern Key to gather light, then let go. Aim for its chest!")
            case .grotto: ("Tuning Fork", "Hold Lantern Key, then let go. The true singer cannot help but answer.")
            case .cliffs: ("Storm Vane", "Hold Lantern Key, then let go. Tell that wind to turn round.")
            }
        case .none: return nil
        }
    }

    /// A fully charged swing during the fight: the region's key item does its work.
    func useKeyItem(world: World) {
        guard fighting, !isOpen, act != .shift, act != .closing else { return }
        let hero = world.player
        switch who {
        case .meadow:
            if lacks(.sunLens, world) { return }; hero.show(.sunLens)
            let to = chest; beam = (hero.chest + Vec3(0, 0.5, 0), to, 0)
            world.play(.lantern, at: hero.chest); world.particles.emit(.lanternIgnite, at: to, scale: 0.7)
            if roots.isEmpty, thorns <= 0 { openUp(world) } else {
                flinch(0.8, world: world)
                say("Sun Lens", roots.isEmpty ? "The beam stops at the thorns. Burn them away first." : "The beam stops at the thorns, and the roots keep feeding them.", every: 15, world)
            }
        case .grotto:
            if lacks(.tuningFork, world) { return }; hero.show(.tuningFork)
            guard spent else { return early("They are drowning the note. Let them finish the verse.", world) }
            noteAge = 0; noteAt = hero.chest; revealed = 6.5; veil = 1; advance(to: 1); flash = 0.15; verses = 0; need = 1; enter(.think); time = -0.6
            world.play(.toolGet, at: hero.chest); world.particles.emit(.spinRing, at: hero.chest, scale: 3, tint: Vec3(0.6, 1.6, 1.8))
            world.enemies.shots.clear(world: world)
        case .cliffs:
            if lacks(.stormVane, world) { return }; hero.show(.stormVane)
            guard spent else { return early("Too much puff left in it. Let it blow itself out a little.", world) }
            noteAge = 0; noteAt = hero.chest; lowered = 7.5; windStrength = 0; verses = 0; need = 1; advance(to: 1); flinch(0.6, world: world)
            world.play(.pinwheel, at: hero.chest); world.play(.gust, at: position); world.particles.emit(.gust, at: hero.chest, direction: (position - hero.chest).unit, scale: 3)
        }
    }

    private func early(_ text: String, _ world: World) {
        world.play(.denied, at: world.player.chest); say(who == .grotto ? "Tuning Fork" : "Storm Vane", text, every: 9, world)
    }

    func tendDefence(_ world: World, _ dt: Float) {
        for i in roots.indices { roots[i].flash = max(0, roots[i].flash - dt * 5); roots[i].age += dt; roots[i].jolt.run(dt) }
        if thornsBurn > 0 {
            thornsBurn -= dt; if Int(clock * 14) != Int((clock - dt) * 14) { world.particles.emit(.emberTrail, at: chest + Vec3(world.enemies.random(-1, 1), world.enemies.random(-0.7, 0.9), 0), scale: 1.6) }
            if thornsBurn <= 0 { singe(1, world) }
        }
        if !roots.isEmpty, act != .shift, health < phaseHealth * (Self.phases - phase + 1) {        // fed through the roots
            mendClock += dt
            if mendClock > 2.4 { mendClock = 0; health += 1; world.particles.emit(.petalPop, at: chest, scale: 0.8, tint: Vec3(0.5, 1.5, 0.5)) }
        }
        if revealed > 0 { revealed -= dt; if revealed <= 0, act != .open { advance(to: 0); veil = 1 } }
        if lowered > 0 { lowered -= dt; if lowered <= 0, act != .open { advance(to: 0) } }
        if act != .gale { windStrength = damp(windStrength, 0, 4, dt) }
    }

    func partTargets(_ body: (CombatTarget) -> Void) {
        switch who {
        case .meadow:
            for (i, r) in roots.enumerated() { body(CombatTarget(id: id + 10 + i, chest: r.at + Vec3(0, 0.45, 0), radius: 0.4)) }
            if roots.isEmpty || warning { body(CombatTarget(id: id + 1, chest: chest, radius: 1, warning: warning)) }
        case .grotto:
            for (i, e) in echoes.enumerated() where revealed <= 0 || i == trueOne { body(CombatTarget(id: id + 20 + i, chest: e.position + Vec3(0, 1, 0), radius: 0.7)) }
        case .cliffs:
            if position.y < arena.center.y + 3 { body(CombatTarget(id: id + 1, chest: position, radius: 1)) }
        }
    }
    func touchesBody(_ p: Vec3, _ r: Float) -> Bool {
        switch who {
        case .meadow: (p - position).flat.length < 1.6 + r && p.y < position.y + 3.4 && p.y > position.y - 0.2
        case .grotto: echoes.contains { ($0.position - p).flat.length < 0.75 + r && p.y < $0.position.y + 2.5 && p.y > $0.position.y - 0.2 }
        case .cliffs: simd_distance(p, position) < 1.6 + r
        }
    }

    /// A hit on anything but the bared heart. True when it achieved something.
    func defend(_ hit: Hit, _ world: World) -> Bool {
        switch who {
        case .meadow: return defendHedge(hit, world)
        case .grotto:
            guard let i = echoes.indices.filter({ simd_distance(hit.center, echoes[$0].position + .up) < hit.radius + 0.75 }).min(by: { simd_distance(hit.center, echoes[$0].position) < simd_distance(hit.center, echoes[$1].position) }) else { return false }
            if revealed > 0 {
                guard hit.source == .gust, echoes.indices.contains(trueOne), simd_distance(hit.center, echoes[trueOne].position + .up) < hit.radius + 1 else { return false }
                veil -= 0.17 + 0.05 * Float(min(world.progress.level(of: .bellows), 3)); squashSpeed += 1.5
                world.particles.emit(.enemyPoof, at: echoes[trueOne].position + Vec3(0, 1.2, 0), direction: hit.knock.unit, scale: 0.6, tint: Vec3(0.6, 1.2, 1.4))
                if veil <= 0 {
                    layers -= 1
                    if layers > 0 {                                  // one veil down; it hides among the others again
                        world.particles.emit(.spinRing, at: echoes[trueOne].position + .up, scale: 1.6, tint: Vec3(0.6, 1.6, 1.8)); revealed = 0; veil = 1; advance(to: 0); flinch(0.1, world: world)
                    } else { position = echoes[trueOne].position; yaw = echoes[trueOne].yaw; openUp(world) }
                }
                return true
            }
            guard hit.source != .gust else { return false }
            if lacks(.tuningFork, world) { return false }
            if echoes[i].fade > 0.9, world.player.action.move != .chain(0) {                                // guessing is rude: the echo pops, and answers
                echoes[i].fade = 0; let p = echoes[i].position
                world.particles.emit(.enemyPoof, at: p + .up, scale: 1.4, tint: Vec3(0.6, 1.2, 1.4)); world.play(.denied, at: p)
                world.enemies.hazards.mark(at: Vec3(p.x, arena.center.y, p.z), radius: 1.7, delay: 0.75 * tempo, style: .spores)
            }
            return false
        case .cliffs:
            guard hit.source == .burst, simd_distance(hit.center, position) < hit.radius + 1.6 else {
                if hit.source.isStaff, simd_distance(hit.center, position) < hit.radius + 1.1 { flash = 0.4; squashSpeed += 2; world.play(.denied, at: position); if lowered > 0 { say("Burst Seed", "Blows only push it about. A seed would knock the wind right out of it.", every: 15, world) } }
                return false
            }
            guard lowered > 0 else { return false }
            world.particles.emit(.explosion, at: position); layers -= 1
            if layers > 0 { lowered = 0; advance(to: 0); flinch(0.5, world: world) } else { openUp(world) }        // shaken loose, it climbs once more
            return true
        }
    }

    private func defendHedge(_ hit: Hit, _ world: World) -> Bool {
        if hit.source.isStaff {
            var cut = false
            for i in roots.indices.reversed() where simd_distance(hit.center, roots[i].at + Vec3(0, 0.45, 0)) < hit.radius + 0.5 {
                roots[i].flash = 1
                if lacks(.gardenShears, world) { world.play(.denied, at: roots[i].at); return false }
                roots[i].health -= max(hit.damage, 1); cut = true; roots[i].jolt.strike(along: roots[i].at - world.player.position, force: 1.2, calm: world.camera.reduceMotion)
                world.particles.emit(.footGrass, at: roots[i].at + Vec3(0, 0.5, 0), scale: 2.4); world.play(.hitEnemy, at: roots[i].at); world.addHitStop(0.04)
                if roots[i].health <= 0 {
                    world.particles.emit(.rockBreak, at: roots[i].at + Vec3(0, 0.4, 0), scale: 0.8); world.play(.breakWood, at: roots[i].at); squashSpeed -= 3; flash = 0.5; roots.remove(at: i)
                    if roots.isEmpty { advance(to: 1); flinch(0.7, world: world) }
                }
            }
            if cut { return true }
        }
        guard touchesBody(hit.center, hit.radius * 0.8) else { return false }
        if hit.source == .counter, warning { flinch(1.6, world: world); world.particles.emit(.stompBurst, at: chest); return true }
        if hit.source == .ember {
            if lacks(.emberCharm, world) { return false }
            guard roots.isEmpty else { thornFlash = 1; say("Ember Charm", "They grow back as fast as they burn! Something is feeding them.", every: 12, world); return false }
            guard thorns > 0 else { return false }
            singe(1, world); if thorns > 0, world.progress.level(of: .ember) >= 1 { thornsBurn = 1.1 }
            return true
        }
        if hit.source.isStaff, thorns > 0 || !roots.isEmpty { squashSpeed += 1; thornFlash = 0.6; world.play(.denied, at: position); world.particles.emit(.hitSpark, at: lerp(hit.center, chest, 0.5), scale: 0.6) }
        return false
    }
    private func singe(_ n: Int, _ world: World) {
        guard thorns > 0, act != .shift, act != .closing else { return }
        thorns -= n; thornFlash = 1; flash = 0.4
        world.particles.emit(.emberBurst, at: chest, scale: 2); world.play(.explosion, at: chest); world.shake(0.2)
        if thorns <= 0 { thorns = 0; advance(to: 2); flinch(1, world: world) }
    }

    // MARK: Bluster's own tricks

    /// Which way the gale blows: back the way he came in, so nobody is ever blown over an edge.
    func aim(_ world: World) {
        guard act == .gale else { return }
        let door = arena.center + out * arena.radius
        wind = ((world.level.checkpoints.map(\.position).filter { ($0 - gate).dotted(out) > 0 }.min { simd_distance($0, gate) < simd_distance($1, gate) } ?? door) - arena.center).flat.unit
    }
    func updateGale(_ world: World, _ dt: Float) {
        let blowing = time > 0.9 && time < 4.2
        windStrength = damp(windStrength, blowing ? 1 : 0.15, 5, dt); pulse -= dt
        if pulse <= 0 {
            pulse = 0.05
            let p = arena.center - wind * world.enemies.random(-4, 7) + simd_cross(.up, wind) * world.enemies.random(-6, 6) + Vec3(0, world.enemies.random(0.3, 3), 0)
            world.particles.emit(.gust, at: p, direction: wind, scale: 0.5 + windStrength)
        }
        if count == 0 { count = 1; world.play(.enemyAlert, at: position) }
        if blowing {
            if Int(time / 0.6) != Int((time - dt) / 0.6) { world.play(.gust, at: position) }
            let hero = world.player, steady = world.progress.keyItems.contains(.stormVane), push = wind * (steady ? 1.7 : 6.6) * windStrength * dt
            // Boots with a vane never leave the disc; without one he is marched back to the bridge, but only while there is floor to march on.
            let ahead = hero.position + wind * 0.8 + Vec3(0, 0.6, 0)
            if world.collision.raycast(origin: ahead, direction: Vec3(0, -1, 0), maxDistance: 1.8) != nil {
                var feet = hero.position, v = hero.velocity
                _ = world.collision.moveCapsule(feet: &feet, radius: Tuning.playerRadius, height: Tuning.playerHeight, delta: push, velocity: &v, stepHeight: 0.3, snap: hero.grounded ? 0.3 : 0)
                hero.position = feet
            }
            if !steady { say(name, "The gale does as it pleases up here. A Storm Vane would keep your boots down.", every: 14, world) }
            let bolts = 1                                    // debris on the wind: marked spots he has to walk round
            if count <= bolts, time > 0.8 + Float(count) * 0.75 {
                count += 1; let q = arena.nearest(hero.position + wind * 0.8)
                world.enemies.hazards.mark(at: q, radius: 1.2, delay: 1.15 * tempo, style: .spark)
            }
        }
        if time > 4.8 { enter(.think) }
    }
    /// Climbs over the hero, holds, and drops on the marked spot.
    func updateDive(_ world: World, _ dt: Float) {
        let floor = arena.center.y, raise: Float = 0.9 * tempo, hold: Float = 0.55, total = phase == 3 ? 2 : 1
        if time < raise { diveAt = arena.nearest(world.player.position); position = damp(position, diveAt + Vec3(0, 5, 0), 6, dt); return }
        if time < raise + hold {
            if pulse == 0 { pulse = 1; world.play(.enemyAlert, at: position); world.enemies.hazards.mark(at: diveAt, radius: 1.6, delay: hold + 0.12, style: .ink) }
            position = damp(position, diveAt + Vec3(0, 5.6, 0), 9, dt); return
        }
        if pulse < 2 {
            position.y -= 38 * dt
            if position.y <= floor + 1 {
                position.y = floor + 1; pulse = 2; count += 1; squashSpeed -= 7
                world.shake(0.4); world.enemies.hazards.ring(at: Vec3(position.x, floor, position.z), speed: 6.2, limit: arena.radius * 1.5, style: .spark)
            }
        } else if time > raise + hold + 1.1 { if count < total { time = 0; pulse = 0 } else { enter(.think) } }
    }

    // MARK: Where the body goes

    func moveBody(_ world: World, _ dt: Float) {
        switch who {
        case .meadow: position = damp(position, seat, 6, dt)
        case .grotto:
            if echoes.isEmpty || act == .open { position.y = damp(position.y, arena.center.y, 6, dt); return }
            let n = echoes.count, gather = act == .think && revealed <= 0 && time < 0.55 * tempo && time >= 0
            if gather, pulse == 0 { pulse = 1; choirTurn += 1.3 + world.enemies.random(0, 2); trueOne = Int(world.enemies.random(0, Float(n) - 0.01)) }       // they mingle, and nobody can tell who went where
            if revealed <= 0 { choirTurn += dt * 0.12 }
            for i in echoes.indices {
                let spot = arena.center + yawForward(choirTurn + Float(i) * 2 * .pi / Float(n)) * arena.radius * 0.62
                let goal = gather ? arena.center - out * 1.5 : arena.nearest(spot)
                echoes[i].position = damp(echoes[i].position, Vec3(goal.x, arena.center.y + 0.25 + sin(clock * 1.7 + Float(i) * 1.3) * 0.12, goal.z), revealed > 0 ? 1 : 7, dt)
                echoes[i].yaw = wrapAngle(dampAngle(echoes[i].yaw, yawOf((world.player.position - echoes[i].position).flat), 5, dt))
                echoes[i].fade = min(1, echoes[i].fade + dt * 0.45)
            }
            position = echoes[trueOne].position; yaw = echoes[trueOne].yaw
        case .cliffs:
            guard act != .stomp else { return }
            let home = gate + out * 0.6 + Vec3(0, 4.6, 0)
            var goal = home + yawRight(gateYaw) * sin(clock * 0.8) * 2.4 + Vec3(0, sin(clock * 1.6) * 0.35, 0), rate: Float = 2.6
            if act == .open || act == .freeing { let q = arena.nearest(arena.center - out * 1.2); goal = q + Vec3(0, 0.95, 0); rate = 6 }
            else if lowered > 0 { goal = arena.nearest(seat + out * 1.4) + Vec3(0, 2 + sin(clock * 3) * 0.12, 0); rate = 4 }
            position = damp(position, goal, rate, dt)
        }
    }
}
