import Foundation
import simd

/// How the camera stands to the hero. `automatic` comes close in the narrow streets of the neon city and stays wide everywhere else.
enum CameraStyle: String, CaseIterable, Codable, Sendable { case automatic, close, classic }

final class FollowCamera {
    /// The player's choice; changing it blends over.
    var style = CameraStyle.automatic
    /// 0 = the wide view, 1 = over the shoulder. Goes back towards 0 by itself whenever more has to be seen.
    private(set) var closeness: Float = 0
    /// Camera yaw: movement is relative to this. yawForward(yaw) is "up on the D-pad".
    var yaw: Float = 0
    var pitch: Float = 0.32
    var distance: Float = 8.5
    private(set) var state = CameraState()
    /// True from a `snap` until the frame that shows it has been built.
    private(set) var cutThisFrame = true
    /// Accessibility: no shake, no roll and no field-of-view kicks.
    var reduceMotion = false

    private enum Feel {
        static let eyeLine: Float = 1.30, restPitch: Float = 0.32, pitchRange: ClosedRange<Float> = -0.35...1.25
        static let fov: Float = 58 * .pi / 180
        static let jumpRoom: Float = 2.7        // how far the hero may rise above his last footing before the view follows
        static let skin: Float = 0.3            // clearance between lens and geometry
        static let focusBlend: Float = 0.5
        static let roomy: Float = 0.62          // share of the arm that must be free before the camera climbs over what is behind it
        static let highest: Float = 1.2         // steepest view it climbs to
        static let level: Float = 0.58          // and in a boss fight, where looking down would lose the boss over the top edge
        static let closeArm: Float = 3.6, closeFov: Float = 66 * .pi / 180, closePitch: Float = -0.17, shoulder: Float = 0.62      // over the shoulder: the hero is a third of the picture
        static let turnSpeed: Float = 2.4, recenterSpeed: Float = 6.5      // rad/s limits for the camera's own turns
    }
    private weak var collision: CollisionWorld?
    private var anchor = Vec3.zero              // smoothed follow point at the hero's feet; its height ignores jumps
    private var anchorRise: Float = 0
    private var ahead = Vec3.zero, framing = Vec3.zero, extraDistance: Float = 0, dip: Float = 0, peek: Float = 0
    private var lead = Vec3.zero                // where the view will be in a moment, to ease in before something blocks it
    private var lift: Float = 0, liftGoal: Float = 0, pull: Float = 1
    private var sidestep: Float = 0, avoiding: Float = 0          // turning out of a corner (rad/s), and how long other turns stay out of its way
    private var boom: Float = 8.5               // current arm length after collision
    private var fov = Feel.fov, trauma: Float = 0, clock: Float = 0
    private var sinceLook: Float = 10, moving: Float = 0, recenter: Float?, celebrating = false
    private var focusPoint: Vec3?, focusLeft: Float = 0, focusWeight: Float = 0
    private var near: Float = 0, opening: Float = 0, holdOpen: Float = 0, air: Float = 0, sprint: Float = 0     // which style is wanted here, and what asks for a wider view
    private var side: Float = -1, sideGoal: Float = -1, sideRest: Float = 0, placed = true, brink = false
    private var arm: Float { lerp(distance, Feel.closeArm, closeness) }
    private var ride = RideCamera()             // everything riding adds, see RideCamera
    private var untested = true                 // placed before the level geometry was known
    private var boss: Vec3?, bossWeight: Float = 0
    private var foes: Vec3?, foesWeight: Float = 0, punch: Float = 0        // a scuffle worth keeping in view; a quick push in on a telling blow

    func addShake(_ amount: Float) { trauma = min(1, trauma + max(0, amount)) }
    /// A quick push in that eases back out, for finishers and counters. Nothing at all with `reduceMotion`.
    func kick(_ amount: Float) { punch = reduceMotion ? 0 : max(punch, min(amount, 1.5)) }
    /// Is this point well inside the picture? Off-screen foes have to give more warning.
    func sees(_ p: Vec3) -> Bool {
        let look = (state.target - state.position).unit, to = p - state.position
        return simd_dot(to.unit, look) > 0.77 && to.length > 0.5
    }
    /// Temporarily frame a point of interest (lantern lighting, boss intro) for `seconds`.
    func focus(on point: Vec3, seconds: Float) { focusPoint = point; focusLeft = seconds }
    /// The renderer has consumed the current state, so a pending cut is over.
    func frameWasBuilt() { cutThisFrame = false }

    func snap(behind player: Player) {
        yaw = player.yaw; pitch = Feel.restPitch
        anchor = player.position; anchorRise = 0; ahead = .zero; framing = .zero; extraDistance = 0; dip = 0; peek = 0; lead = .zero; pull = 1; sidestep = 0; avoiding = 0
        fov = Feel.fov; trauma = 0; recenter = nil; sinceLook = 10; moving = 0
        focusPoint = nil; focusLeft = 0; focusWeight = 0; bossWeight = 0; foes = nil; foesWeight = 0; punch = 0; boom = arm; opening = 0; holdOpen = 0; air = 0; sprint = 0; placed = false; brink = false
        if player.mount == nil { ride = RideCamera() }
        cutThisFrame = true; untested = collision == nil
        place(head: player.position + Vec3(0, Feel.eyeLine, 0), dt: 0)
    }

    func update(world: World, input: InputState, dt: Float) {
        collision = world.collision
        world.player.latch(input, at: world.time)
        clock += dt; trauma = reduceMotion ? 0 : max(0, trauma - dt * 1.7)
        let player = world.player, flat = player.velocity.flat, speed = flat.length
        approach(world, input, speed, dt)
        steer(input, player, flat, speed, dt)
        updateBoss(world, dt)
        updateFocus(player, dt)
        celebrating = world.phase == .victory
        if celebrating { admire(player, dt) }
        ride.update(player, world, yaw: yaw, arm: arm, free: recenter == nil && focusWeight == 0 && avoiding == 0 ? (1 - min(bossWeight * 4, 1)) * smoothstep01((sinceLook - 0.8) / 0.8) : 0, calm: reduceMotion, dt: dt)
        yaw = wrapAngle(yaw + ride.turn * dt)
        if ride.weight > 0, sinceLook > 1.5 { pitch = damp(pitch, RideCamera.restPitch, 0.8 * ride.weight, dt) }
        follow(player, flat, dt)
        watchEdge(player, flat, speed, dt)

        let wide = reduceMotion ? 0 : player.isDashing ? 0.13 : 0.045 * smoothstep01((speed - 4) / 5) + 0.035 * smoothstep01((speed - Tuning.runSpeed) / 3)
        fov = damp(fov, lerp(Feel.fov, Feel.closeFov, closeness) + wide * (1 - ride.weight) + ride.fov - punch * 0.1, punch > 0.2 ? 22 : player.isDashing ? 14 : 4, dt)
        punch = max(0, punch - dt * 3.2)
        place(head: player.position + Vec3(0, Feel.eyeLine, 0), dt: untested || !placed ? 0 : dt)
        untested = false; placed = true
    }

    // MARK: Style

    /// Close in the streets, wide again for everything that needs room: gaps, long jumps, moving platforms, a run, a crowd of foes, a guardian, the board.
    private func approach(_ world: World, _ input: InputState, _ speed: Float, _ dt: Float) {
        let player = world.player, wants: Float = style == .close || style == .automatic && world.regionIndex(at: player.position) == RideKind.hoverboard.rawValue ? 1 : 0
        near = placed ? clamp(near + clamp(wants - near, -dt / 1.6, dt / 1.6), 0, 1) : wants
        air = player.grounded ? 0 : air + dt
        sprint = player.grounded && speed > Tuning.runSpeed * 0.92 ? sprint + dt : player.grounded ? 0 : sprint
        var goal = max(0.45 * smoothstep01((sprint - 0.7) / 1.2), foesWeight * (world.enemies.crowd(near: player.position) > 1 ? 1 : 0.35), min(bossWeight * 2, 1), focusWeight)
        if brink { goal = max(goal, 0.9) }; if air > 0.2 { goal = max(goal, 0.9) }; if player.stoodOn != nil { goal = max(goal, 0.85) }
        if player.mount != nil || celebrating { goal = 1 }
        if goal >= opening - 0.02 { holdOpen = 1.1 } else { holdOpen = max(0, holdOpen - dt) }                    // no pumping between two jumps
        if goal > opening || holdOpen == 0 { opening = placed ? damp(opening, goal, goal > opening ? 3.4 : 1.3, dt) : goal }
        closeness = smoothstep01(near) * (1 - opening)
        if !placed { fov = lerp(Feel.fov, Feel.closeFov, closeness) }

        // The other shoulder when a wall takes this one. It rests a while before it changes its mind.
        sideRest = max(0, sideRest - dt)
        let head = player.position + Vec3(0, Feel.eyeLine, 0), right = yawRight(yaw)
        if closeness > 0.05, sideRest == 0 {
            let here = clear(from: head, along: right * sideGoal, 1.3), there = clear(from: head, along: right * -sideGoal, 1.3)
            if here < 0.9, there > here + 0.3 { sideGoal = -sideGoal; sideRest = 1.6 }
        }
        side = damp(side, sideGoal, reduceMotion ? 1.6 : 2.6, dt)

        // Standing still, he looks where the view looks, so staff and tools go there too.
        if closeness > 0.5, input.move == .zero, speed < 0.6, player.grounded, !player.controlLocked, !player.isDead, foesWeight < 0.2, input.attackPressed || input.toolPressed || input.toolHeld || input.look != .zero && abs(wrapAngle(yaw - player.yaw)) > 0.7 {
            player.yaw = input.attackPressed || input.toolPressed ? yaw : dampAngle(player.yaw, yaw, 9, dt)
        }
    }

    // MARK: Aim

    /// Turns towards `target` smoothly but never faster than the eye can follow.
    private func turn(to target: Float, rate: Float, limit: Float, _ dt: Float) {
        let step = wrapAngle(target - yaw) * (1 - exp(-rate * dt))
        yaw = wrapAngle(yaw + clamp(step, -limit * dt, limit * dt))
    }

    /// The journey is over: drift round to see his face.
    private func admire(_ player: Player, _ dt: Float) {
        guard focusWeight == 0, sinceLook > 1.5 else { return }
        turn(to: player.yaw + .pi + 0.45 * sin(clock * 0.25), rate: 1.2, limit: 0.9, dt)
        pitch = damp(pitch, 0.16, 1, dt)
    }

    private func steer(_ input: InputState, _ player: Player, _ flat: Vec3, _ speed: Float, _ dt: Float) {
        if input.look != .zero {                                    // the player's hand always wins
            yaw -= input.look.x; pitch -= input.look.y
            sinceLook = 0; recenter = nil; focusLeft = 0
        } else { sinceLook += dt }
        if input.recenterPressed { recenter = player.yaw }
        if let target = recenter {
            turn(to: target, rate: 11, limit: Feel.recenterSpeed, dt); pitch = damp(pitch, Feel.restPitch, 9, dt)
            if abs(wrapAngle(target - yaw)) < 0.01 { recenter = nil }
        }
        avoiding = max(0, avoiding - dt)
        if sidestep != 0, sinceLook > 0.6, recenter == nil { yaw += sidestep * dt; avoiding = max(1.2, focusLeft) }
        moving = input.move != .zero && speed > 1.5 ? moving + dt : 0
        if moving > 0.35, ride.weight == 0, sinceLook > 0.9, recenter == nil, focusWeight == 0, bossWeight < 0.05, avoiding == 0 {
            // Swing behind the hero: strongest when he runs across the view, nothing when he runs at the camera.
            let off = wrapAngle(yawOf(flat) - yaw), ease = smoothstep01((moving - 0.35) / 0.8) * smoothstep01((sinceLook - 0.9) / 0.8)
            yaw += sin(off) * 0.75 * min(speed / Tuning.runSpeed, 1) * ease * smoothstep01((.pi - abs(off)) / 0.7) * dt
            if sinceLook > 2.5 { pitch = damp(pitch, Feel.restPitch, 0.5 * ease, dt) }
        }
        yaw = wrapAngle(yaw); pitch = clamp(pitch, Feel.pitchRange.lowerBound, Feel.pitchRange.upperBound)
    }

    private func updateFocus(_ player: Player, _ dt: Float) {
        focusLeft = max(0, focusLeft - dt)
        focusWeight = clamp(focusWeight + (focusLeft > 0 ? dt : -dt) / Feel.focusBlend, 0, 1)
        guard let p = focusPoint else { return }
        if focusWeight == 0, focusLeft == 0 { focusPoint = nil; return }
        let to = p - player.position
        if moving > 0.8, simd_dot(player.velocity.flat, to.flat) < 0 { focusLeft = 0 }          // he has seen enough
        if focusLeft > 0, to.flat.length > 1, avoiding == 0 {
            turn(to: yawOf(to), rate: 3.5 * focusWeight, limit: Feel.turnSpeed, dt)
            pitch = damp(pitch, 0.2, 3 * focusWeight, dt)
        }
    }

    private func updateBoss(_ world: World, _ dt: Float) {
        let from = world.player.chest, active = world.enemies.bossStatus.map { $0.health > 0 } ?? false
        bossWeight = damp(bossWeight, active ? 1 : 0, active ? 2 : 1.5, dt)
        foes = active ? nil : world.enemies.scuffle(near: from).map { damp(foes ?? $0, $0, 5, dt) } ?? foes
        foesWeight = damp(foesWeight, active ? 0 : world.enemies.scuffle(near: from) == nil ? 0 : 1, 2.2, dt)
        guard active, let body = world.enemies.bossPoint else { boss = nil; return }
        boss = damp(boss ?? body, body, 6, dt)
        guard sinceLook > 1.4, focusWeight == 0, avoiding == 0, let boss else { return }
        turn(to: yawOf(boss - from), rate: 2.2 * bossWeight * smoothstep01((sinceLook - 1.4) / 0.8), limit: Feel.turnSpeed, dt)
    }

    // MARK: Position

    private func follow(_ player: Player, _ flat: Vec3, _ dt: Float) {
        // Feed the hero's motion through and only smooth the error, so running does not leave him behind.
        let tracked = anchor.flat + flat * (dt * 0.8)
        let ground = damp(tracked, player.position.flat, 11, dt)
        ahead = damp(ahead, flat * 0.13, 2.6, dt)

        var goal = player.position.y
        if !player.grounded {
            goal = clamp(anchor.y, player.position.y - Feel.jumpRoom, player.position.y + 0.25)
            if goal != anchor.y { goal += player.velocity.y * 0.12 }         // lead, so springcaps and long falls stay in frame
        }
        let rate: Float = player.grounded ? 9 : 14, y = anchor.y
        // Critically damped spring: no jolt when the target starts or stops moving.
        let x = y - goal, j = anchorRise + rate * x, e = exp(-rate * dt)
        anchor = Vec3(ground.x, goal + (x + j * dt) * e, ground.z); anchorRise = (anchorRise - j * rate * dt) * e
        dip = damp(dip, player.velocity.y < -9 && !player.grounded ? 0.16 : 0, 2.5, dt)      // peek at the landing spot on long drops

        var shift = Vec3.zero, extra: Float = 0
        if let boss, bossWeight > 0.01 {
            let to = boss - player.position, l = to.flat.length
            shift += (to.flat.unit * min(l * 0.38, 5.5) + Vec3(0, 0.9, 0)) * bossWeight
            extra += clamp(l * 0.32, 1.5, 6) * bossWeight
        }
        if let foes, foesWeight > 0.01 {                                         // both sides of a scuffle, seen from slightly higher up
            let to = foes - player.position, l = to.flat.length
            shift += (to.flat.unit * min(l * 0.3, 2) + Vec3(0, 0.25, 0)) * foesWeight; extra += clamp(l * 0.36 - 2, -1.6, 1.2) * foesWeight
        }
        if let p = focusPoint, focusWeight > 0 {
            let to = p - player.position, w = smoothstep01(focusWeight)
            shift += to * min(0.5, 6 / max(to.length, 1)) * w; extra += min(to.length * 0.25, 4) * w
        }
        if celebrating { extra -= 2.5 }
        framing = damp(framing, shift, 6, dt); extraDistance = damp(extraDistance, extra, 4, dt)
    }

    /// Look down a little when the floor ends just ahead, so the next landing comes into view before the jump.
    private func watchEdge(_ player: Player, _ flat: Vec3, _ speed: Float, _ dt: Float) {
        lead = damp(lead, flat * 0.22, 12, dt)
        guard player.grounded else { brink = false; return }                // keep the view through the jump
        var drop = false, ledge = false
        if speed > 2.5, let collision {
            let from = player.position + Vec3(0, 0.6, 0)
            ledge = closeness + opening > 0.05 && [Float(0.9), 1.7].contains { h in          // something to hop onto
                let o = player.position + Vec3(0, h, 0)
                return collision.raycast(origin: o, direction: flat / speed, maxDistance: 3.4) != nil && collision.raycast(origin: o + Vec3(0, 1.6, 0), direction: flat / speed, maxDistance: 4.2) == nil
            }
            drop = [Float(1.6), 3.2].contains { near in
                let reach = near * max(speed / 7.6, 1)                       // the same moment ahead, however fast he is
                let p = from + flat * (reach / speed)
                return collision.raycast(origin: from, direction: flat, maxDistance: reach) == nil && collision.raycast(origin: p, direction: Vec3(0, -1, 0), maxDistance: 2) == nil
            }
        }
        brink = drop || ledge; peek = damp(peek, drop ? 0.24 : 0, drop ? 3.5 : 1.2, dt)
    }

    private func place(head: Vec3, dt: Float) {
        let cut = dt == 0, full = arm + extraDistance * lerp(1, 0.5, closeness) + ride.extra
        let base = clamp(pitch + Feel.closePitch * closeness + dip + peek + foesWeight * 0.07 + ride.pitch, Feel.pitchRange.lowerBound, max(pitch, Feel.highest))
        // The look-at point may sit off the hero. Keep him well inside the picture, and pull it out of any wall between the two.
        var offset = anchor + ahead + ride.ahead + framing + Vec3(0, Feel.eyeLine, 0) - head
        let axis = direction(base + lift), right = yawRight(yaw), up = simd_cross(right, axis) * -1
        let toward = simd_dot(offset, axis), depth = max(toward, -0.45 * boom)                     // never slide past him either
        offset += axis * (depth - toward) + right * (side * Feel.shoulder * closeness) + up * (0.12 * closeness)
        let ease = clamp(boom / 5, 0.15, 1), half = tan(fov * 0.5) * max(boom + depth, 1)
        let across = simd_dot(offset, right), rise = simd_dot(offset, up)
        offset += right * (clamp(across, -half * 0.95, half * 0.95) * ease - across) + up * (clamp(rise, -half * 0.55, half * 0.7) - rise)
        let reach = offset.length, open = reach > 0.02 ? clear(from: head, along: offset / reach, reach) / reach : 1
        pull = cut ? open : damp(pull, open, open < pull ? 14 : 4, dt)
        let pivot = head + offset * pull

        climb(from: pivot, base, full, dt)
        var back = direction(base + lift), free = clear(from: pivot, along: back, full)
        if cut, free < min(3, full * 0.75) {                                                  // no room behind him: a fresh shot may start from any side
            let start = yaw
            for turn in [Float(0.6), -0.6, 1.2, -1.2, 1.9, -1.9, .pi] where free < min(3, full * 0.75) {
                let d = simd_float4x4.rotY(turn).direction(back), room = clear(from: pivot, along: d, full)
                if room > free + 0.5 { free = room; yaw = wrapAngle(start + turn) }
            }
            back = direction(base + lift)
        }
        dodge(from: pivot, along: back, min(free, cut ? free : boom + 1), full, dt)
        if cut { boom = free } else {
            // Ease in ahead of time, and glide through what cannot be foreseen instead of jumping past it.
            let way = lead.length, room = way > 0.05 ? min(way, clear(from: pivot, along: lead / way, way)) : 0
            let soon = room > 0.05 ? probe(from: pivot + lead / way * room, along: back, full) : full
            let goal = min(free, max(soon, min(2.5, full * 0.7)))
            boom = goal < boom ? max(damp(boom, goal, free < boom ? 16 : 7, dt), boom - 34 * dt) : damp(boom, goal, 3, dt)
        }
        boom = retreat(from: pivot, along: back, boom)
        let eye = pivot + back * boom

        let shake = trauma * trauma, t = clock * 27
        func noise(_ seed: Float) -> Float { shake == 0 ? 0 : Noise.value(Vec3(t, seed, 0)) * shake }
        state.position = eye + Vec3(noise(1), noise(2), noise(3)) * (Feel.skin * 0.5)
        state.target = eye - back * max(boom, 1) + Vec3(noise(4), noise(5), noise(6)) * 0.35
        state.roll = noise(7) * 0.05 + ride.roll
        state.fovY = fov
    }

    private func direction(_ tilt: Float) -> Vec3 { Vec3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt)) }

    /// With a wall close behind, rise above the hero instead of pressing against his back.
    private func climb(from pivot: Vec3, _ base: Float, _ full: Float, _ dt: Float) {
        let wanted = full * Feel.roomy * smoothstep01((base + 0.12) / 0.3)       // looking up on purpose is respected
        func comfort(_ up: Float) -> Float { min(probe(from: pivot, along: direction(base + up), full), wanted) / max(wanted, 0.1) }
        var best: Float = 0, score = comfort(0)
        if score < (liftGoal > 0 ? 1 : 0.92) {
            if liftGoal == 0 { score += 0.08 }                                   // no dithering between two equally good heights
            var up: Float = 0.15; let highest = lerp(Feel.highest, max(Feel.level, pitch), min(bossWeight * 1.5, 1))
            while base + up <= highest {
                let s = comfort(up) - up * 0.4 + (abs(up - liftGoal) < 0.01 ? 0.08 : 0)
                if s > score { score = s; best = up }
                up += 0.15
            }
        }
        liftGoal = best
        lift = dt == 0 ? best : damp(lift, best, best > lift ? 4.5 : 1.8, dt)
    }

    /// Still pressed into a corner: swing round to whichever side is more open, and let go of any point of interest.
    private func dodge(from pivot: Vec3, along back: Vec3, _ room: Float, _ full: Float, _ dt: Float) {
        guard back.y > -0.05, room < min(sidestep == 0 ? 1.9 : 3.2, full * (sidestep == 0 ? 0.36 : 0.6)) else {
            sidestep = abs(sidestep) < 0.02 ? 0 : damp(sidestep, 0, 8, dt)
            return
        }
        if room < 2 { focusLeft = 0 }
        func side(_ turn: Float) -> Float { clear(from: pivot, along: simd_float4x4.rotY(turn).direction(back), full) }
        func openness(_ sign: Float) -> Float { max(side(sign * 0.5), side(sign) * 0.9, side(sign * 1.6) * 0.8, side(sign * 2.2) * 0.7) }
        let left = openness(-1), right = openness(1)
        let way: Float = max(left, right) < room + 0.8 ? 0 : right + (sidestep > 0 ? 1.5 : 0) > left + (sidestep < 0 ? 1.5 : 0) ? 1 : -1
        sidestep = damp(sidestep, way * 2.2, 8, dt)
    }

    /// Quick single-ray version of `clear`.
    private func probe(from p: Vec3, along d: Vec3, _ reach: Float) -> Float {
        collision?.raycast(origin: p, direction: d, maxDistance: reach + Feel.skin).map { max(0, $0.distance - Feel.skin) } ?? reach
    }

    /// Free distance for the lens: a bundle of rays the width of the near plane.
    private func clear(from p: Vec3, along d: Vec3, _ reach: Float) -> Float {
        guard let collision else { return reach }
        let side = simd_cross(abs(d.y) < 0.95 ? .up : Vec3(1, 0, 0), d).unit * Feel.skin, up = simd_cross(d, side.unit) * Feel.skin
        var free = collision.raycast(origin: p, direction: d, maxDistance: reach + Feel.skin).map { $0.distance - Feel.skin } ?? reach
        for k in 0..<4 {
            let o = (k < 2 ? side : up) * (k % 2 == 0 ? 1 : -1)
            let blocked = collision.raycast(origin: p, direction: o, maxDistance: Feel.skin) != nil
            if !blocked, let h = collision.raycast(origin: p + o, direction: d, maxDistance: reach + Feel.skin) { free = min(free, h.distance - Feel.skin) }
        }
        return clamp(free, 0, reach)
    }

    /// Shortens the arm until nothing touches the lens, wherever along the ray it currently sits.
    private func retreat(from p: Vec3, along d: Vec3, _ length: Float) -> Float {
        guard let collision else { return length }
        var l = length
        while l > 0.05, collision.sphereOverlaps(center: p + d * l, radius: Feel.skin * 0.6) { l = max(0, l - 0.1) }
        return l
    }
}

private extension EnemySystem {
    /// How many foes are after him right now.
    func crowd(near p: Vec3) -> Int { enemies.count { $0.alive && $0.state != .patrol && $0.state != .goHome && simd_distance($0.position, p) < 9 } }
}
