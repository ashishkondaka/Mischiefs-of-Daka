import Foundation
import simd

/// How each ride handles. Metres, seconds, radians.
struct RideFeel {
    var cruise: Float, boost: Float, top: Float       // full stick on the flat, boosted, fastest ever
    var accel: Float, coast: Float                    // from rest, and lost when nobody pushes
    var turn: Float, grip: Float                      // rad/s at cruising speed; how fast sideways speed dies
    var gravity: Float, hop: Float, highHop: Float    // hop height on a tap and fully charged
    var slope: Float, step: Float                     // speed won per unit of downhill, highest step it rolls over
    var release: Float = 2.2                          // gravity while rising with the button let go

    static func of(_ k: RideKind) -> RideFeel {
        switch k {
        case .bike: RideFeel(cruise: 14.5, boost: 20.5, top: 21.5, accel: 15, coast: 1.1, turn: 2.1, grip: 12, gravity: 25, hop: 1.5, highHop: 1.5, slope: 9, step: 0.42)
        case .hoverboard: RideFeel(cruise: 15.5, boost: 22, top: 22.5, accel: 13, coast: 1.5, turn: 1.8, grip: 5, gravity: 17, hop: 1.6, highHop: 3.4, slope: 6, step: 0.55, release: 1)
        case .skiff: RideFeel(cruise: 15, boost: 22, top: 25, accel: 12, coast: 1.2, turn: 1.65, grip: 7, gravity: 24, hop: 1.3, highHop: 1.3, slope: 8, step: 0.42, release: 1)
        case .sled: RideFeel(cruise: 14.5, boost: 22, top: 26, accel: 13.5, coast: 1.3, turn: 2.2, grip: 4.4, gravity: 26, hop: 1.3, highHop: 1.3, slope: 22, step: 0.42)
        }
    }
    static let trickTime: Float = 0.42, trickNeeds: Float = 0.28      // a full turn, and how much of it counts
    static let boostTime: Float = 1.1, boostRest: Float = 2.2, chargeTime: Float = 0.55, glideFall: Float = 2.4
}

/// One ride being ridden: the motion between the stick and `Player.position` and `velocity`, plus everything the picture and the sound need.
final class Mount {
    let kind: RideKind, feel: RideFeel
    var heading: Float
    // What is felt.
    private(set) var turning: Float = 0, boosting: Float = 0, rest: Float = 0, charge: Float = 0
    private(set) var wobble: Float = 0, airTime: Float = 0, gliding = false, braking = false, drift: Float = 0
    private(set) var onWater = false, rail: (index: Int, along: Float, way: Float)?, inWind = false
    private(set) var surface = RideSurface.earth, throttle: Float = 0
    private var charging = false, buffer: Float = 0, hold: Float = 0, climb: Float = 0, railRest: Float = 0, rising = false, stuck: Float = 0, bumped: Float = 0
    /// Safe places passed lately, the newest last.
    private var safe: [(at: Vec3, heading: Float)] = [], sinceSafe: Float = 0
    // What is seen.
    private(set) var age: Float = 0, lean: Float = 0, up = Vec3.up, pitch: Float = 0, wheel: Float = 0, crank: Float = 0, steer: Float = 0
    private(set) var sag: Float = 0, trick: Float = -1, tricks = 0, sail: Float = 0.5, swing: Float = -1
    private var sagSpeed: Float = 0, spray: Float = 0, tricking = false

    init(_ kind: RideKind, heading: Float) { self.kind = kind; feel = .of(kind); self.heading = heading }

    var ready: Float { boosting > 0 ? 0 : 1 - rest / RideFeel.boostRest }
    var chargeLevel: Float { min(charge / RideFeel.chargeTime, 1) }
    /// Where to come back to after a fall: old enough not to be on the brink again.
    var haven: (at: Vec3, heading: Float)? { safe.count > 2 ? safe[safe.count - 3] : safe.first }

    // MARK: Step

    /// Moves `p` by `dt`. Returns false when the ride should be left: nothing goes any more.
    func step(_ p: Player, _ world: World, _ input: InputState, wish: Vec3, _ dt: Float) -> Bool {
        age += dt; rest = max(0, rest - dt); wobble = max(0, wobble - dt); buffer = max(0, buffer - dt); railRest = max(0, railRest - dt); bumped = max(0, bumped - dt)
        if swing >= 0 { swing += dt; if swing > 0.42 { swing = -1 } }
        if input.dashPressed, rest == 0, boosting == 0 { boost(p, world, seconds: RideFeel.boostTime); rest = RideFeel.boostRest }
        boosting = max(0, boosting - dt)
        if input.attackPressed, swing < 0 || swing > 0.26 { strike(p, world) }
        if input.toolPressed { signal(p, world) }
        if rail != nil { slideAlong(p, world, input, dt); look(p, world, wish, dt); return true }

        let index = world.rides.index, near = index.road(at: p.position, reach: 2.5)
        if p.grounded, let s = index.strip(at: p.position), simd_dot(yawForward(s.yaw), yawForward(heading)) > 0.3, boosting < 0.9 { boost(p, world, seconds: 1.0) }
        drive(p, world, wish, near?.near, dt)
        jump(p, world, input, dt)
        move(p, world, input, dt)
        if kind == .hoverboard, railRest == 0 { catchRail(p, world) }
        remember(p, world, near != nil, dt)
        look(p, world, wish, dt)
        // Pushing and going nowhere: feet are better here.
        stuck = p.grounded && wish.length > 0.5 && p.velocity.flat.length < 0.7 && !braking ? stuck + dt : 0
        return stuck < 1.2
    }

    /// Steering and speed. The stick says where to go, seen from the camera; the ride turns there as fast as it can.
    private func drive(_ p: Player, _ world: World, _ wish: Vec3, _ road: RideIndex.Near?, _ dt: Float) {
        var forward = yawForward(heading), flat = p.velocity.flat
        let speed = flat.length, push = min(wish.length, 1), off = push > 0.1 ? wrapAngle(yawOf(wish) - heading) : 0, index = world.rides.index
        throttle = push
        braking = p.grounded && speed > 3.5 && abs(off) > (braking ? 1.9 : 2.35)
        var want: Float = 0
        if push > 0.1, !braking {
            let most = feel.turn * lerp(3.2, 1, min(speed / feel.cruise, 1)) * (p.grounded ? 1 : 0.6)
            want = clamp(off * 5.5, -most, most)
        }
        if p.grounded, wobble == 0 { want += assist(p, world, flat, off, push, road) }
        if wobble > 0 { want += sin(wobble * 30) * wobble * 2.4 }
        if kind == .sled, p.grounded, speed > 4 {                             // the tail swings out, but never all the way round
            let slip = wrapAngle(heading - yawOf(flat)); if slip * want > 0 { want *= 1 - smoothstep01((abs(slip) - 0.30) / 0.45) * 0.9 }
        }
        turning = damp(turning, want, kind == .bike || kind == .sled ? 13 : 8, dt)
        heading = wrapAngle(heading + turning * dt); forward = yawForward(heading)

        let ice = kind != .hoverboard && index.isIce(p.position), snow = kind != .hoverboard && index.isSnow(p.position)
        var along = simd_dot(flat, forward), side = flat - forward * along
        if p.grounded {
            // Sideways speed is not simply lost: most of it turns into going forward.
            var grip = feel.grip * (ice ? (kind == .sled ? 0.7 : 0.3) : 1); if kind == .sled, abs(off) > 0.5, speed > 9 { grip *= 0.6 }
            let before = side.length; side *= exp(-grip * dt)
            if along > 0 { let kept = speed * max(1 - 1.1 * before / max(speed, 1) * dt, 0), s = side.length; along = max(along, sqrt(max(kept * kept - s * s, 0))) }
            let grade = -simd_dot(p.footing.flat, forward) / max(p.footing.y, 0.3)                          // rise per metre ahead
            var target = feel.cruise * push * (snow && kind != .sled ? 0.8 : 1) - grade * feel.slope * (push > 0.1 ? 1 : 0)
            if abs(off) > 0.9 { target *= 0.88 }
            inWind = false
            if kind == .skiff, let w = index.wind(at: p.position) { target += simd_dot(w, forward) * (push > 0.1 ? 1 : 0.5); inWind = true }
            target = min(target, feel.top)
            if boosting > 0 { along = along < feel.boost ? min(along + 42 * dt, feel.boost) : along - 2 * dt }
            else if braking { along -= (ice ? 9 : 24) * dt; if along < 0 { along = 0 } }
            else if along < target { along += feel.accel * (1 - 0.62 * max(along, 0) / max(target, 1)) * dt; along = min(along, target) }
            else { along = max(along - (push > 0.1 ? 3.2 : feel.coast + (kind == .skiff ? 0.4 : 0)) * dt, min(target, along)) }
            if push < 0.1 { along -= grade * 9 * dt; if abs(along) < 0.4, abs(grade) < 0.06 { along = 0 } }
            along = min(along, feel.top)
            if kind == .sled {                                                                              // a long drift is worth a push
                if side.length > 2.6 { drift += dt } else { if drift > 0.65 { boost(p, world, seconds: min(drift * 0.45, 0.8)) }; drift = 0 }
            } else { drift = braking && speed > 5 ? drift + dt : 0 }
        } else {
            drift = 0; along += push > 0.1 && along < feel.cruise * 0.9 ? 7 * dt : 0
            if boosting > 0, along < feel.boost { along += 20 * dt }
            side *= exp(-0.8 * dt)
            if kind == .skiff, let w = index.wind(at: p.position) { inWind = true; along = min(along + simd_dot(w, forward) * 0.9 * dt, feel.top) } else { inWind = false }
        }
        flat = forward * along + side
        p.velocity = Vec3(flat.x, p.velocity.y, flat.z)
        if drift > 0.05, p.grounded { skid(p, world, dt) }
    }

    /// A gentle hand on the bars: along the road when the rider is about to go that way anyway, and away from a brink on one side only.
    private func assist(_ p: Player, _ world: World, _ flat: Vec3, _ off: Float, _ push: Float, _ road: RideIndex.Near?) -> Float {
        let speed = flat.length
        guard speed > 5 else { return 0 }
        var hand: Float = 0
        if let road, push > 0.1, abs(off) < 0.6 {
            let d = road.direction.flat.unit, way = simd_dot(d, flat) < 0 ? -d : d, turn = wrapAngle(yawOf(way) - heading)
            if abs(turn) < 0.6 { hand += clamp(turn * 1.6, -0.5, 0.5) }
        }
        func solid(_ turn: Float) -> Bool {
            let q = p.position + yawForward(heading + turn) * max(speed * 0.34, 2.4) + Vec3(0, 1.4, 0)
            if let w = world.rides.index.water(at: q), kind == .hoverboard, w < q.y { return true }
            return world.collision.raycast(origin: q, direction: Vec3(0, -1, 0), maxDistance: 4.2) != nil
        }
        if road != nil, !solid(0) || !solid(0.2) || !solid(-0.2) {
            let l = solid(0.45), r = solid(-0.45)
            if l != r { hand += (l ? 1 : -1) * feel.turn * 0.75 }
        }
        return hand
    }

    func boost(_ p: Player, _ world: World, seconds: Float) {
        if boosting < 0.15 { world.play(.rideBoost, at: p.position); world.particles.emit(.dashTrail, at: p.position + Vec3(0, 0.4, 0), direction: -yawForward(heading), scale: 1.6) }
        boosting = max(boosting, seconds)
        if world.progress.rideLesson == 2, seconds == RideFeel.boostTime { world.progress.rideLesson = 3 }
    }

    // MARK: Up and down

    private func jump(_ p: Player, _ world: World, _ input: InputState, _ dt: Float) {
        if input.jumpPressed { buffer = 0.14 }
        let standing = p.grounded || (airTime < 0.12 && !rising)
        if kind == .hoverboard {                                           // press to gather light, let go to leap
            if buffer > 0, standing, !charging { charging = true; charge = 0; buffer = 0 }
            if charging {
                charge += dt
                if !input.jumpHeld { charging = false; if standing { hop(p, world, height: lerp(feel.hop, feel.highHop, smoothstep01(chargeLevel))); return } }
                if !standing, airTime > 0.3 { charging = false; charge = 0 }
            } else { charge = max(0, charge - dt * 4) }
        } else if buffer > 0, standing { hop(p, world, height: feel.hop); return }
        if input.jumpPressed, !p.grounded, airTime > 0.08, trick < 0 || trick >= RideFeel.trickTime, kind != .skiff || boosting > 0 { trick = 0; tricking = true; buffer = 0; world.play(.doubleJump, at: p.position) }
        gliding = kind == .skiff && !p.grounded && p.velocity.y < 1.5 && (input.jumpHeld || inWind)
    }
    private func hop(_ p: Player, _ world: World, height: Float) {
        p.velocity.y = sqrt(2 * feel.gravity * height) + max(climb, 0) * 0.5
        p.grounded = false; rising = true; buffer = 0; charge = 0; airTime = 0; climb = 0; hold = 0; onWater = false
        sagSpeed += 1.6
        world.play(.rideHop, at: p.position); world.particles.emit(.jumpPuff, at: p.position, scale: 0.8)
        if world.progress.rideLesson == 1 { world.progress.rideLesson = 2 }
    }

    private func move(_ p: Player, _ world: World, _ input: InputState, _ dt: Float) {
        let was = p.grounded, before = p.position, old = p.velocity, speed = old.flat.length
        var vy = old.y
        if was { vy = 0 } else {
            vy -= feel.gravity * (rising && vy > 0 && !input.jumpHeld ? feel.release : 1) * (gliding ? 0.3 : 1) * dt
            if gliding {
                let floor: Float = inWind ? 0.4 : RideFeel.glideFall
                if vy < -floor { vy = min(-floor, old.y + 26 * dt) }
            }
            vy = max(vy, -30)
            if hold > 0 { hold -= dt; vy = 0 }                             // the cushion of light carries over a small gap
            airTime += dt
        }
        p.velocity.y = vy
        let delta = was ? p.velocity.flat * dt : Vec3(old.x + p.velocity.x, old.y + vy, old.z + p.velocity.z) * 0.5 * dt
        var v = p.velocity
        let snap: Float = was ? 0.10 + speed * dt * 0.75 : 0
        let c = world.collision.moveCapsule(feet: &p.position, radius: 0.42, height: 1.5, delta: delta, velocity: &v, stepHeight: feel.step, snap: snap)
        p.velocity = v
        var landed = c.grounded && v.y <= 0.01
        if kind == .hoverboard {
            let level = world.rides.index.water(at: p.position)
            if let level, p.position.y <= level + (was && onWater ? 0.2 : 0.02), v.y <= 0.01, p.position.y > level - 2.5 {
                if p.position.y < level || !landed { p.position.y = max(level, p.position.y - 3 * dt); landed = true; if !onWater { world.play(.rideRail, at: p.position) }; onWater = true }
            } else { onWater = false }
        }
        let rate = (p.position.y - before.y) / dt
        if was, landed, !onWater {
            if climb > 2.6, climb - rate > 2.4 {                           // over the lip: fly on instead of being glued to the far side
                p.position.y = max(p.position.y, before.y + climb * dt); p.velocity.y = climb; landed = false
            } else { climb = damp(climb, rate, 24, dt) }
        } else if was, !landed {
            p.velocity.y = max(climb, 0) > 1 ? climb : 0
            if kind == .hoverboard, climb < 1 { hold = 0.2 }
        }
        if landed {
            if !was { land(p, world, fall: -vy) }
            p.grounded = true; p.velocity.y = 0; airTime = 0; rising = false; hold = 0
            p.footing = onWater ? .up : c.groundNormal
            if abs(rate) * dt > 0.06 + speed * dt * 0.5 { sag = clamp(sag - rate * dt, -0.4, 0.4) }          // a step is rolled over, not jumped up
        } else { if was { airTime = 0; if climb < 1 { rising = false } }; p.grounded = false }
        p.stoodOn = c.grounded ? c.groundID : nil
        if c.hitWall, abs(c.wallNormal.y) < 0.55 { bump(p, world, c.wallNormal, old.flat) }
    }

    private func land(_ p: Player, _ world: World, fall: Float) {
        let hard = clamp(fall / 16, 0.1, 1)
        sagSpeed -= hard * 3.2; climb = 0
        if airTime > 0.15 { world.play(.rideLand, at: p.position); world.particles.emit(onWater ? .waterSplash : .landPuff, at: p.position, scale: 0.35 + hard) }
        // Set down across the way he flies: straighten out instead of tumbling.
        let flat = p.velocity.flat
        if flat.length > 4 { let off = wrapAngle(yawOf(flat) - heading); if abs(off) < 1.2 { heading = wrapAngle(heading + off * 0.5) } }
        if tricking, trick >= RideFeel.trickNeeds { tricks += 1; world.play(.rideTrick, at: p.position); world.particles.emit(.spinRing, at: p.position + Vec3(0, 0.4, 0), scale: 0.7, tint: Vec3(1.8, 1.4, 0.6)); boost(p, world, seconds: 0.6) }
        else if tricking { wobble = 0.35; trick = -1 }
        tricking = false                                                   // what is left of the turn is finished on the ground
        world.rides.landed(p, world, after: airTime)
    }

    private func bump(_ p: Player, _ world: World, _ n: Vec3, _ old: Vec3) {
        let into = -simd_dot(old, n.flat.unit)
        guard into > 2.5 else { return }
        let along = old + n.flat.unit * into, keep = along * (1 - 0.3 * min(into / max(old.length, 1), 1))
        let flat = keep + n.flat.unit * min(into * 0.22, 2.6)
        p.velocity = Vec3(flat.x, p.velocity.y, flat.z); boosting = into > 8 ? 0 : boosting
        if keep.length > 3 { heading = wrapAngle(heading + wrapAngle(yawOf(keep) - heading) * 0.7) }
        guard bumped == 0 else { return }
        bumped = 0.35; wobble = into > 6 ? 0.4 : 0.15
        world.play(.rideBump, at: p.position); world.particles.emit(.dust, at: p.position + Vec3(0, 0.5, 0) - n * 0.4, direction: n, scale: 0.8)
        if into > 6 { world.shake(min(into / 40, 0.35)) }
    }
    /// Something struck the rider: it costs speed, never health.
    func shaken(_ p: Player, _ world: World, from source: Vec3) {
        let away = (p.position - source).flat.unit
        p.velocity = p.velocity * Vec3(0.55, 1, 0.55) + away * 1.5
        wobble = 0.6; boosting = 0; charge = 0; charging = false; p.invulnerable = 1.1
        world.play(.rideBump, at: p.position); world.shake(0.25); world.particles.emit(.hitSpark, at: p.chest, direction: away)
    }

    // MARK: Rails

    private func catchRail(_ p: Player, _ world: World) {
        guard !p.grounded, p.velocity.y <= 1, let hit = world.rides.index.rail(near: p.position, within: 1.15), p.position.y > hit.near.point.y - 0.45 else { return }
        let flat = p.velocity.flat, dir = hit.near.direction
        guard flat.length > 3, abs(simd_dot(flat.unit, dir.flat.unit)) > 0.35 else { return }
        rail = (hit.rail, hit.near.along, simd_dot(flat, dir) < 0 ? -1 : 1)
        gliding = false; charge = 0; charging = false; trick = -1; tricking = false; climb = 0; hold = 0
        sag = clamp(p.position.y - hit.near.point.y, -0.6, 0.8); sagSpeed = -1.5
        p.grounded = true; world.play(.rideRail, at: p.position); world.particles.emit(.hitSpark, at: hit.near.point, scale: 0.7)
    }
    private func slideAlong(_ p: Player, _ world: World, _ input: InputState, _ dt: Float) {
        guard var r = rail else { return }
        let line = world.rides.index.map.rails[r.index].line, before = p.position
        var speed = max(p.velocity.length, 9)
        func at(_ a: Float) -> Vec3 { let i = min(max(Int(a), 0), line.count - 2); return lerp(line[i], line[i + 1], clamp(a - Float(i), 0, 1)) }
        let seg = min(max(Int(r.along), 0), line.count - 2), d = (line[seg + 1] - line[seg]) * r.way, l = max(d.length, 0.01)
        let goal = (boosting > 0 ? feel.boost : 16.5) - d.y / l * 8
        speed = clamp(approach(speed, goal, (boosting > 0 ? 40 : 7) * dt), 8, feel.top)
        var left = speed * dt
        while left > 1e-5 {                                                                    // exact, segment by segment
            let i = r.way > 0 ? min(Int(r.along), line.count - 2) : max(Int(r.along.rounded(.up)) - 1, 0), len = max(simd_distance(line[i], line[i + 1]), 0.01)
            let room = (r.way > 0 ? Float(i + 1) - r.along : r.along - Float(i)) * len, go = min(left, room)
            r.along += r.way * go / len; left -= go
            if go >= room - 1e-6 { r.along = r.along.rounded(); if r.along <= 0 || r.along >= Float(line.count - 1) { break } }
        }
        p.position = at(r.along) + Vec3(0, 0.09, 0); rail = r
        let dir = d / l
        p.velocity = dir * speed; p.footing = .up; p.stoodOn = nil; airTime = 0
        heading = dampAngle(heading, yawOf(dir), 14, dt); turning = 0
        spray += dt * 40; if spray > 1 { spray = 0; world.particles.emit(.emberTrail, at: p.position + Vec3(0, 0.05, 0), direction: -dir, scale: 0.6) }
        if input.jumpPressed { buffer = 0.14 }
        let ended = r.along <= 0.001 || r.along >= Float(line.count - 1) - 0.001
        // Never through a wall that stands across the rail.
        let blocked = (p.position - before).length > 0.01 && world.collision.raycast(origin: before + Vec3(0, 0.9, 0), direction: dir, maxDistance: 0.6 + speed * dt) != nil
        guard ended || blocked || buffer > 0 else { return }
        rail = nil; railRest = 0.45; p.grounded = false; rising = false; airTime = 0
        if blocked { p.position = before; p.velocity = -dir * 2; return }
        p.velocity = Vec3(p.velocity.x, max(p.velocity.y, 0) + (buffer > 0 ? sqrt(2 * feel.gravity * 2.2) : 3.2), p.velocity.z)
        buffer = 0; world.play(.rideHop, at: p.position)
    }
    private func approach(_ v: Float, _ t: Float, _ s: Float) -> Float { v < t ? min(v + s, t) : max(v - s, t) }

    // MARK: Hands

    /// A light swing in passing. It clears small Gloams and rings what can be rung.
    private func strike(_ p: Player, _ world: World) {
        swing = 0; world.play(.swing, at: p.chest)
        let f = yawForward(heading), c = p.chest + f * 1.3 + p.velocity.flat * 0.05
        world.particles.emit(.swingArc, at: c, direction: f, scale: 1.3)
        if world.applyHit(Hit(center: c, radius: 2.0, damage: 2, knock: f * 9 + Vec3(0, 5, 0), source: .staff)) > 0 { world.addHitStop(0.03); world.shake(0.1) }
    }
    private func signal(_ p: Player, _ world: World) {
        world.play(.rideBell, at: p.position)
        world.particles.emit(.glimmerPop, at: p.position + yawForward(heading) * 0.5 + Vec3(0, 0.9, 0), scale: 0.4)
    }

    // MARK: Memory

    private func remember(_ p: Player, _ world: World, _ onRoad: Bool, _ dt: Float) {
        sinceSafe += dt
        guard sinceSafe > 0.3, p.grounded, !onWater, p.stoodOn == nil, p.footing.y > 0.86, world.rides.index.quiet(at: p.position, freed: []) == nil else { return }
        let f = yawForward(heading), r = yawRight(heading)
        let firm = [f * 2.2, r * 1.1, -r * 1.1, -f * 1.2].allSatisfy { d in
            world.collision.raycast(origin: p.position + d + Vec3(0, 1, 0), direction: Vec3(0, -1, 0), maxDistance: 2).map { $0.dynamicID == nil } ?? false
        }
        guard firm else { return }
        sinceSafe = 0; safe.append((p.position, heading)); if safe.count > 5 { safe.removeFirst() }
    }

    // MARK: Look

    private func skid(_ p: Player, _ world: World, _ dt: Float) {
        spray += dt * 22
        guard spray > 1 else { return }
        spray = 0; world.play(.rideSkid, at: p.position)
        let side = p.velocity.flat - yawForward(heading) * simd_dot(p.velocity.flat, yawForward(heading))
        world.particles.emit(kind == .hoverboard ? .spinRing : .dust, at: p.position - yawForward(heading) * 0.4, direction: side.unit + Vec3(0, 0.4, 0), scale: kind == .sled ? 1.6 : 0.8, tint: kind == .sled ? Vec3(0.92, 0.95, 1.0) : nil)
    }

    private func look(_ p: Player, _ world: World, _ wish: Vec3, _ dt: Float) {
        let speed = p.velocity.flat.length, forward = simd_dot(p.velocity, yawForward(heading))
        let roll = clamp(turning * speed / (kind == .skiff ? 62 : kind == .hoverboard ? 44 : 38), -0.62, 0.62)
        lean = damp(lean, roll, 9, dt)
        let grip = p.grounded ? p.footing : Vec3.up
        up = simd_normalize(damp(up, grip, p.grounded ? 14 : 3, dt))
        pitch = damp(pitch, p.grounded ? (boosting > 0.7 ? 0.10 : 0) - (braking ? 0.09 : 0) : clamp(p.velocity.y * 0.028, -0.30, 0.34), p.grounded ? 9 : 5, dt)
        wheel = (wheel + forward * dt / (kind == .skiff ? 0.19 : 0.29)).truncatingRemainder(dividingBy: 2 * .pi)
        if kind == .bike, throttle > 0.1, p.grounded, !braking { crank = (crank + clamp(speed, 4, 15) * dt * 0.82).truncatingRemainder(dividingBy: 2 * .pi) }
        else { crank = dampAngle(crank, 0, 3, dt) }                       // coasting: pedals level
        steer = damp(steer, clamp(turning * 1.4 / max(speed * 0.35, 1), -0.55, 0.55), 12, dt)
        if trick >= 0 { trick = min(trick + dt, RideFeel.trickTime); if trick == RideFeel.trickTime, !tricking { trick = -1 } }
        // Springs: the body sinks into a landing and comes back.
        let k: Float = kind == .hoverboard ? 90 : 210, rub: Float = kind == .hoverboard ? 9 : 19, squat: Float = charging ? -0.17 * chargeLevel : 0
        sagSpeed += (-(sag - squat) * k - sagSpeed * rub) * dt; sag = clamp(sag + sagSpeed * dt, -0.42, 0.8)
        sail = damp(sail, turning > 0.25 ? 1 : turning < -0.25 ? -1 : sail < 0 ? -1 : 1, 5, dt)
        track(p, world, speed, dt)
    }

    /// What flies up behind.
    private func track(_ p: Player, _ world: World, _ speed: Float, _ dt: Float) {
        surface = ground(p, world)
        guard rail == nil, drift < 0.05, speed > 5 else { return }
        spray += dt * speed * (kind == .hoverboard ? 1.1 : 0.7)
        guard spray > 1 else { return }
        spray = 0
        let back = p.position - yawForward(heading) * (kind == .skiff ? 0.7 : 0.5), dir = (Vec3(0, 0.5, 0) - p.velocity.unit).unit, scale = 0.2 + 0.3 * speed / 15
        if boosting > 0 { world.particles.emit(.dashTrail, at: back + Vec3(0, 0.35, 0), direction: -p.velocity.unit, scale: 0.35) }
        guard p.grounded else { return }
        switch surface {
        case .water: world.particles.emit(.footGrass, at: back, direction: dir, scale: scale * 1.6, tint: Vec3(0.75, 0.92, 1.05))
        case .snow, .ice: world.particles.emit(.dust, at: back, direction: dir, scale: scale * (kind == .sled ? 2 : 1.2), tint: Vec3(0.93, 0.96, 1.0))
        case .grass: world.particles.emit(kind == .hoverboard ? .dust : .footGrass, at: back, direction: dir, scale: scale)
        case .metal, .rail, .stone, .boards, .air: if kind != .hoverboard { world.particles.emit(.dust, at: back, direction: dir, scale: scale * 0.5) }
        case .earth: world.particles.emit(.dust, at: back, direction: dir, scale: scale)
        }
    }
    private func ground(_ p: Player, _ world: World) -> RideSurface {
        let index = world.rides.index
        if rail != nil { return .rail }
        if !p.grounded { return .air }
        if onWater { return .water }
        if index.isIce(p.position) { return .ice }
        if index.isSnow(p.position) { return .snow }
        if let r = index.road(at: p.position, reach: 0) { return index.map.roads[r.road].surface }
        switch world.collision.groundSurface {
        case .grass, .foliage, .mushroom: return .grass
        case .wood, .bark: return .boards
        case .stone, .crystal: return .stone
        case .metal: return .metal
        case .water: return .water
        default: return .earth
        }
    }

    /// Ride space (origin on the ground, -Z ahead) in the world.
    func frame(_ p: Player) -> simd_float4x4 {
        var m = simd_float4x4.translation(p.position + Vec3(0, kind == .hoverboard ? sag : 0, 0)) * .alignUp(up) * .rotY(heading)
        if trick >= 0 {
            let t = smoothstep01(trick / RideFeel.trickTime), c = Vec3(0, 0.6, 0)
            switch kind {
            case .bike: m = m * .translation(c) * .rotZ(sin(t * .pi) * 0.9) * .rotY(sin(t * .pi) * 0.7) * .translation(-c)
            case .hoverboard, .sled: m = m * .rotY(t * 2 * .pi)
            case .skiff: m = m * .translation(c) * .rotZ(-t * 2 * .pi) * .translation(-c)
            }
        }
        return m * .rotX(pitch) * .rotZ(lean)
    }
}
