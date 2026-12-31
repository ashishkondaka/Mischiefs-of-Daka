import Foundation
import simd

/// Daka, the hero: movement, jumping, fighting and health. `action` tells others what he is doing in a fight.
final class Player {
    var position: Vec3            // feet
    var velocity = Vec3.zero      // relative to the platform while riding one
    var yaw: Float
    var health = 5
    var grounded = false
    var invulnerable: Float = 0   // seconds left
    var isDead: Bool { health <= 0 }
    var controlLocked = false     // cutscene / dialogue
    var toolAim: Vec3 { yawForward(yaw) }
    var chest: Vec3 { position + Vec3(0, 0.75, 0) }

    // MARK: Feel

    private enum Feel {
        static let jumpSpeed = sqrt(2 * Tuning.gravity * Tuning.jumpHeight)
        static let doubleJumpSpeed = sqrt(2 * Tuning.gravity * Tuning.doubleJumpHeight)
        static let wallJumpSpeed = sqrt(2 * Tuning.gravity * 1.7), wallKick: Float = 7.2
        static let releasedGravity: Float = 2.5         // multiplies gravity while rising with the button up
        static let terminalSpeed: Float = 28, hoverSpeed: Float = 2.2, wallSlideSpeed: Float = 3
        static let coyote: Float = 0.12, buffer: Float = 0.13
        static let groundAccel: Float = 78, groundTurn: Float = 100, groundBrake: Float = 90, brinkBrake: Float = 160
        static let airAccel: Float = 34, airBrake: Float = 12, airOverspeed: Float = 4.62       // per second: more than the push is worth fades, 0.85 m at most
        static let sprintAfter: Float = 1, sprintGain: Float = 6, sprintFade: Float = 11, sprintBreak: Float = 40      // seconds, then m/s²
        static let dashTime: Float = 0.24, dashCooldown: Float = 0.28, dashJumpSpeed: Float = 11.5
        static let hurtInvulnerability: Float = 1.2, hurtLock: Float = 0.36
        static let chargeTime: Float = 0.7
        static let stepHeight: Float = 0.35, snap: Float = 0.35
    }

    /// One attack: a wind-up, one active instant that sends a single Hit, and the point from which it may chain.
    private struct Blow {
        var move: PlayerAction.Move, style: HeroRig.Swing, source: HitSource
        var duration: Float, hitAt: Float, chainAt: Float
        var damage: Int, radius: Float, reach: Float, knock: Vec2       // knock = (outward, upward)
        var lunge: Float = 0, close: Float = 0                          // free step forward, longest gap it closes to a locked foe
    }
    private static let chain = [
        Blow(move: .chain(0), style: .right, source: .staff, duration: 0.32, hitAt: 0.07, chainAt: 0.19, damage: 1, radius: 1.25, reach: 0.95, knock: Vec2(4, 2), lunge: 5.5, close: 3.4),
        Blow(move: .chain(1), style: .left, source: .staff, duration: 0.32, hitAt: 0.07, chainAt: 0.19, damage: 1, radius: 1.25, reach: 0.95, knock: Vec2(4, 2), lunge: 5.5, close: 3),
        Blow(move: .chain(2), style: .right, source: .staff, duration: 0.34, hitAt: 0.08, chainAt: 0.22, damage: 1, radius: 1.35, reach: 1, knock: Vec2(5, 2), lunge: 6, close: 3),
        Blow(move: .chain(3), style: .spin, source: .spin, duration: 0.5, hitAt: 0.13, chainAt: 0.4, damage: 2, radius: 2.2, reach: 0.25, knock: Vec2(12, 5.5), lunge: 6.5, close: 3)]
    private static let launcher = Blow(move: .launcher, style: .left, source: .launch, duration: 0.46, hitAt: 0.1, chainAt: 0.3, damage: 1, radius: 1.5, reach: 0.9, knock: Vec2(1, 9.5), close: 2.5)
    private static let bigSpin = Blow(move: .bigSpin, style: .bigSpin, source: .spin, duration: 0.62, hitAt: 0.12, chainAt: 0.5, damage: 3, radius: 3, reach: 0, knock: Vec2(13, 6))
    private static let aerial = Blow(move: .aerial(0), style: .air, source: .spin, duration: 0.38, hitAt: 0.08, chainAt: 0.25, damage: 1, radius: 1.7, reach: 0.25, knock: Vec2(2, 3))
    private static let slam = Blow(move: .slam, style: .right, source: .slam, duration: 0.9, hitAt: .infinity, chainAt: .infinity, damage: 2, radius: 2.5, reach: 0, knock: Vec2(7, 6))
    private static let through = Blow(move: .throughStrike, style: .right, source: .staff, duration: 0.4, hitAt: .infinity, chainAt: 0.26, damage: 2, radius: 1.35, reach: 0, knock: Vec2(3, 4))
    private static let counter = Blow(move: .counter, style: .right, source: .counter, duration: 0.42, hitAt: 0.05, chainAt: 0.28, damage: 2, radius: 1.5, reach: 0.9, knock: Vec2(5, 4), close: 3.4)
    private static let riposte = Blow(move: .riposte, style: .spin, source: .counter, duration: 0.46, hitAt: 0.09, chainAt: 0.34, damage: 3, radius: 1.9, reach: 0.6, knock: Vec2(9, 6), lunge: 7, close: 5.5)
    private static let flare = Blow(move: .flare, style: .bigSpin, source: .flare, duration: 0.95, hitAt: 0.42, chainAt: 0.8, damage: 6, radius: 5.5, reach: 0, knock: Vec2(10, 8), close: 1)

    // MARK: State

    private let rig = HeroRig()
    private var coyote: Float = 0, jumpBuffer: Float = 0, jumpCuttable = false, airJump = true
    private var airDash = true, dashClock: Float = -1, dashDirection = Vec3.zero, dashExit = Tuning.runSpeed, dashCooldown: Float = 0, dodge: Float = 0
    /// Everything the animator, HUD and camera may want to know about the fight.
    private(set) var action = PlayerAction()
    private var blow: Blow?, blowClock: Float = 0, landed = false, aim = Vec3.zero
    private var step = 0, chainWindow: Float = 0, attackBuffer: Float = 0, dashBuffer: Float = 0
    private var branch = false              // Attack went down as part of a chain: holding it launches instead of charging
    private var glide: Float = 0, glideSpeed: Float = 0                     // closing the gap to the locked foe
    private var airStep = 0, airHits = 0, airStall = true, stalling = false, diving: Float = -1
    private var lock: Int?, cutThrough: Int?, opening: Float = 0, slipped = false     // the foe being fought, the one a dash goes through, seconds left to answer a perfect dodge
    private var comboClock: Float = 0
    private var kindleGain: Float = 1, counterGain: Float = 1               // from upgrades
    private var lining: Int?, spared = false, strayed = true               // coat level last seen; its second chance is spent until the next lamp post he walks up to
    private var landing: Float?             // the thud waits a step, because a springcap may throw him up again at once
    private var charge: Float = 0
    private var pace = Tuning.runSpeed, steady: Float = 0                  // what a full push is worth on the ground now, seconds of running straight on
    /// Dash kept down; `RideSystem` runs it before he moves.
    private(set) var hold = DashHold()
    private var wall: Vec3?, slide: Float = 0, lastWallJump: Vec3?          // the wall being slid down and for how long
    private var touched = Vec3.zero, touchGrace: Float = 0                 // last wall bumped in the air
    private var steering: Float = 1                                        // air control returning after a wall kick
    private var blink: Float = 0            // visible part of invulnerability; quiet protection (cutscenes) does not flicker
    private var hurtLock: Float = 0, skid: Float = 0, stride: Float = 0
    private var ride: (id: Int, transform: simd_float4x4)?, rideVelocity = Vec3.zero      // the moving platform he stands on
    /// The ride under him, if any; see `RideMotion.swift`.
    private(set) var mount: Mount?
    /// Moving thing underfoot, and the slope of the floor.
    var stoodOn: Int?, footing = Vec3.up
    /// Nothing going on that would forbid getting on a ride.
    var isFree: Bool { blow == nil && !isDashing && hurtLock <= 0 && !isDead && charge == 0 }
    private var stepOffset: Float = 0       // hides the instant height change of stairs

    private var missed = InputState(), early = InputState(), updatedAt: Float = -1
    private var wake: [(at: Vec3, age: Float)] = []                          // where the teeth of the key have just been, oldest first
    private var afterglow: (blow: Blow, clock: Float, yaw: Float)?          // the ribbon of a blow that was cut short

    var isDashing: Bool { dashClock >= 0 }
    var isDiving: Bool { diving >= 0 }
    var isSprinting: Bool { pace > Tuning.runSpeed + 1 && grounded }
    /// The bellows open by themselves while Dash is kept down in a fall.
    var wantsGlide: Bool { hold.isFull && !grounded && mount == nil && !isDashing && !isDiving && blow == nil && wall == nil && hurtLock <= 0 && velocity.y < -1 }
    /// 0...1 progress of the held-attack charge.
    var chargeLevel: Float { smoothstep01((charge - 0.22) / (Feel.chargeTime - 0.22)) }

    init(position: Vec3, yaw: Float) { self.position = position; self.yaw = yaw }

    // MARK: Frame

    func update(world: World, input raw: InputState, dt: Float) {
        guard dt > 0 else { return }
        let barred = controlLocked || isDead || world.phase != .playing, locked = barred || hurtLock > 0
        var input = locked ? InputState() : raw
        if barred || world.cutscenes.isPlaying || world.objects.isAdmiring { early = InputState() }
        else if hurtLock > 0, hurtLock <= Feel.buffer { early.gather(raw); early.gather(missed) }       // a little too soon: kept until he has himself back
        if !locked { input.gather(missed); input.gather(early); early = InputState() }
        missed = InputState(); updatedAt = world.time
        tick(world, dt, locked: locked, attackHeld: input.attackHeld && mount == nil)
        followPlatform(world, dt)

        var wish = yawRight(world.camera.yaw) * input.move.x + yawForward(world.camera.yaw) * input.move.y
        if wish.length > 1 { wish = wish.unit }
        if let mount { return go(mount, world, input, wish, dt) }
        if input.jumpPressed { jumpBuffer = Feel.buffer }
        if input.dashPressed { dashBuffer = Feel.buffer }
        if dashBuffer > 0 { startDash(world, wish) }
        handleJump(world, wish, pressed: input.jumpPressed)
        handleAttack(world, input, wish)
        runOn(wish, holding: branch && input.attackHeld)

        let wasGrounded = grounded, fallSpeed = -velocity.y, before = position
        let delta = isDashing ? advanceDash(world, wish, dt) : advance(world, wish, jumpHeld: input.jumpHeld, dt)
        var v = velocity
        let contact = world.collision.moveCapsule(feet: &position, radius: Tuning.playerRadius, height: Tuning.playerHeight, delta: delta, velocity: &v,
                                                  stepHeight: Feel.stepHeight, snap: wasGrounded && velocity.y <= 0 ? Feel.snap : 0)
        velocity = v
        settle(world, contact, wasGrounded: wasGrounded, fallSpeed: fallSpeed, climbed: position.y - before.y, moved: (position - before).flat.length)
        if isDashing, contact.hitWall, simd_dot(dashDirection, contact.wallNormal) < -0.75 { dashClock = -1; velocity = .zero }
        updateWall(world, contact, wish)
        if !grounded, !isDashing, !isDiving, velocity.y < -1.5, !locked, world.enemies.tryStomp(feet: position, radius: 0.5, world: world) {
            launch(height: input.jumpHeld ? 3 : 1.9); rig.bounced()
            world.play(.stomp, at: position); world.addHitStop(0.045)          // the enemy bursts by itself
        }
        face(wish, dt)
        animate(world, wish, dt)
    }

    /// Hit-stop freezes the hero but not the player's thumbs: presses made meanwhile are kept for the next live step. Called once per step by the camera.
    func latch(_ input: InputState, at time: Float) {
        guard time != updatedAt else { return }
        missed.gather(input)
    }
    /// Counts how long Dash is down. `on` = nothing takes the controls.
    func keepDash(_ input: InputState, on: Bool, _ dt: Float) {
        if on, !controlLocked, !isDead { hold.run(held: input.dashHeld, pressed: input.dashPressed || missed.dashPressed, dt) } else { hold.end() }
    }
    func spendHold() { hold.spent = true }

    private func tick(_ world: World, _ dt: Float, locked: Bool, attackHeld: Bool) {
        invulnerable = max(0, invulnerable - dt); dodge = max(0, dodge - dt); blink = min(invulnerable, max(0, blink - dt)); hurtLock = max(0, hurtLock - dt)
        coyote = max(0, coyote - dt); jumpBuffer = max(0, jumpBuffer - dt); dashCooldown = max(0, dashCooldown - dt)
        chainWindow = max(0, chainWindow - dt); attackBuffer = max(0, attackBuffer - dt); dashBuffer = max(0, dashBuffer - dt); opening = max(0, opening - dt)
        comboClock = max(0, comboClock - dt); if comboClock == 0 { action.combo = 0 }
        skid = max(0, skid - dt); steering = min(1, steering + dt * 3)
        touchGrace = max(0, touchGrace - dt); slide = wall == nil ? (touchGrace > 0 ? slide : 0) : slide + dt
        stepOffset = damp(stepOffset, 0, 18, dt); afterglow?.clock += dt
        if let hard = landing { landing = nil; if grounded { touchDown(world, hard) } }
        if locked { charge = 0; attackBuffer = 0; dashBuffer = 0; jumpBuffer = 0 } else if attackHeld, charge > 0 { charge += dt }
        if chainWindow == 0, blow == nil { step = 0 }
        let kindling = world.progress.level(of: .kindle), coat = world.progress.level(of: .coat)
        kindleGain = kindling >= 1 ? 1.35 : 1; counterGain = kindling >= 2 ? 2 : 1
        if let lining, coat > lining { health = min(health + 1, world.progress.maxHealth) }
        lining = coat
        if spared || !strayed { if !world.level.checkpoints.contains(where: { simd_distance($0.position, position) < 2.5 }) { strayed = true } else if grounded, strayed { spared = false } }
    }

    /// Riders move and turn with whatever they stand on.
    private func followPlatform(_ world: World, _ dt: Float) {
        guard let r = ride, let now = world.collision.dynamicTransform(id: r.id) else { ride = nil; return }
        let carried = (now * r.transform.inverse).point(position), step = carried - position
        ride?.transform = now
        guard step.length < 1.5 else { return }                     // the platform was reset, not moved
        let turn = simd_dot(r.transform.columns.0.xyz, now.columns.0.xyz) < 0.999999 ? yawOf(now.direction(r.transform.inverse.direction(yawForward(yaw)))) - yaw : 0
        yaw += wrapAngle(turn); position = carried
        rideVelocity = damp(rideVelocity, step / dt, 40, dt)
        rig.carry(step)
    }

    // MARK: Movement

    /// Regular running, falling and sliding. Returns this step's displacement (exact for constant acceleration at any frame rate).
    private func advance(_ world: World, _ wish: Vec3, jumpHeld: Bool, _ dt: Float) -> Vec3 {
        let old = velocity
        var flat = old.flat
        let speed = flat.length, pushing = wish.length > 0.05
        gather(world, wish, flat, speed, dt)
        var target = grounded ? wish * pow(max(wish.length, 1e-3), 0.25) * pace : wish * Tuning.airSpeed          // a light touch still walks
        if blow != nil, grounded { target = wish * 2.3 } else if chargeLevel > 0 { target = wish * 4.2 }
        if grounded {
            if pushing, speed > 5, simd_dot(flat, wish) < -0.5 * speed * wish.length, skid == 0 {
                skid = 0.18; world.play(world.footing.step, at: position)
            }
            if skid > 0 {
                target = .zero
                world.particles.emit(.dust, at: position + flat.unit * 0.3, direction: flat.unit, scale: 0.35)
                if speed < 1.2 { skid = 0 }
            }
            let brake = !pushing && speed > 3 && brinkAhead(world, flat, speed) ? Feel.brinkBrake : Feel.groundBrake
            flat = approach(flat, target, (!pushing || blow != nil ? brake : simd_dot(flat, wish) < 0 ? Feel.groundTurn : Feel.groundAccel) * dt)
        } else if hurtLock <= 0, !isDead {
            let over = pushing && speed > target.length && simd_dot(flat.unit, wish.unit) > 0.3
            let sliding = wall == nil && old.y < 0 && !pushing && steepSlide
            if over { flat = target + (flat - target) * exp(-Feel.airOverspeed * steering * dt) }
            else if !sliding { flat = approach(flat, target, (pushing ? Feel.airAccel : Feel.airBrake) * steering * dt) }
        }

        if glide > 0, grounded, blow != nil {                        // exact, so he stops with the foe at staff's length
            let t = min(glide, dt); glide -= dt
            velocity = glide > 0 ? aim * glideSpeed : aim * 1.5
            return aim * (glideSpeed * t)
        }
        if isDiving {
            diving += dt; velocity = Vec3(flat.x * 0.9, -26, flat.z * 0.9)
            if diving > 1.1 { diving = -1; blow = nil }
            return velocity * dt
        }

        var vy = old.y
        if !grounded {
            vy -= Tuning.gravity * (jumpCuttable && vy > 0 && !jumpHeld ? Feel.releasedGravity : 1) * dt
            var limit = Feel.terminalSpeed
            if world.tools.hovering { limit = Feel.hoverSpeed }
            if wall != nil { limit = min(limit, Feel.wallSlideSpeed) }
            if stalling, blow?.style == .air, blowClock < 0.3 { limit = min(limit, 1.5) }
            if vy < -limit { vy = min(-limit, old.y + 90 * dt) }             // ease into a cap instead of stopping dead
        } else { vy = 0 }
        velocity = Vec3(flat.x, vy, flat.z)
        return (old + velocity) * 0.5 * dt * (grounded ? Vec3(1, 0, 1) : .one)
    }
    private var steepSlide = false

    /// Running straight on for a second, with nobody after him, he stretches into a sprint. A corner, a blow, a wall or a foe that has seen him ends it.
    private func gather(_ world: World, _ wish: Vec3, _ flat: Vec3, _ speed: Float, _ dt: Float) {
        guard grounded else { return }                                    // a jump on the way neither adds nor takes
        let push = wish.length > 0.9, along = speed > 0.5 && push ? simd_dot(flat, wish) / (speed * wish.length) : 0
        let free = push && along > 0.5 && speed > Tuning.runSpeed * 0.75 && blow == nil && charge == 0 && skid == 0 && !world.isHunted && !world.quests.isLeading
        steady = free ? steady + dt : 0
        if free, steady >= Feel.sprintAfter || hold.isFull { pace = min(pace + Feel.sprintGain * dt, Tuning.sprintSpeed) }
        else if !free { pace = max(pace - (push && along < 0.5 && speed > 0.5 || skid > 0 ? Feel.sprintBreak : Feel.sprintFade) * dt, Tuning.runSpeed) }
    }
    /// Does the floor end within the way he needs to stop?
    private func brinkAhead(_ world: World, _ flat: Vec3, _ speed: Float) -> Bool {
        let way = speed * speed / (2 * Feel.groundBrake) + 0.15
        return [0.5, 1].contains { world.collision.raycast(origin: position + flat * (way * $0 / speed) + Vec3(0, 0.5, 0), direction: Vec3(0, -1, 0), maxDistance: 1.1) == nil }
    }
    private func slowDown() { pace = Tuning.runSpeed; steady = 0 }

    private func approach(_ v: Vec3, _ target: Vec3, _ step: Float) -> Vec3 {
        let d = target - v, l = d.length
        return l <= step ? target : v + d * (step / l)
    }

    private func startDash(_ world: World, _ wish: Vec3) {
        guard !isDashing, dashCooldown == 0, grounded || airDash else { return }
        if !grounded { airDash = false }
        dashDirection = wish.length > 0.2 ? wish.unit : yawForward(yaw)
        cutThrough = nil; slipped = false; dashBuffer = 0
        if chainWindow > 0 || blow != nil || opening > 0, let t = world.enemies.lock(from: chest, stick: dashDirection, facing: dashDirection, range: 4.4, current: lock), simd_dot((t.chest - chest).flat.unit, dashDirection) > 0.7 {
            cutThrough = t.id; dashDirection = (t.chest - chest).flat.unit            // mid-fight, a dash at a foe goes through it
        }
        dashExit = grounded ? pace : Tuning.airSpeed
        yaw = yawOf(dashDirection); dashClock = 0; dodge = Feel.dashTime + 0.06; dashCooldown = Feel.dashTime + Feel.dashCooldown
        velocity.y = 0; endBlow(); charge = 0; skid = 0; wall = nil; jumpCuttable = false
        world.play(.dash, at: position); world.particles.emit(.dashTrail, at: chest, direction: -dashDirection, scale: 1.4)
        rig.kick(-0.22)
    }

    /// Distance follows a fixed curve, so a dash covers exactly `Tuning.dashDistance` at any frame rate, then hands over at running speed.
    private func advanceDash(_ world: World, _ wish: Vec3, _ dt: Float) -> Vec3 {
        let exit = dashExit * Feel.dashTime / Tuning.dashDistance
        func covered(_ t: Float) -> Float { let u = clamp(t / Feel.dashTime, 0, 1); return Tuning.dashDistance * (exit * u + (1 - exit) * (1 - (1 - u) * (1 - u))) }
        let step = covered(dashClock + dt) - covered(dashClock)
        dashClock += dt
        world.particles.emit(.dashTrail, at: chest, direction: -dashDirection, scale: 0.5, tint: cutThrough == nil ? .one : Vec3(1.8, 1.2, 0.5))
        if let id = cutThrough { slice(id, world, step) }
        if dashClock >= Feel.dashTime - 1e-4 {
            dashClock = -1
            velocity = dashDirection * (simd_dot(wish, dashDirection) > 0.3 ? (grounded ? pace : Tuning.airSpeed) : 2.5)
        } else { velocity = dashDirection * (step / dt) }
        return dashDirection * step
    }

    // MARK: Jumping

    private func handleJump(_ world: World, _ wish: Vec3, pressed: Bool) {
        guard jumpBuffer > 0 else { return }
        if grounded || coyote > 0 {
            let speed = min(velocity.flat.length, Feel.dashJumpSpeed)
            leaveGround(velocity.flat.unit * speed + rideVelocity.flat, up: Feel.jumpSpeed + max(0, rideVelocity.y))
            jumpCuttable = true
            world.play(.jump, at: position); world.particles.emit(.jumpPuff, at: position)
        } else if wantsWallKick(wish) {
            let n = touched
            leaveGround(n * Feel.wallKick, up: Feel.wallJumpSpeed)
            lastWallJump = n; airJump = false; steering = 0.15; yaw = yawOf(n)
            world.play(.jump, at: position); world.particles.emit(.jumpPuff, at: position + Vec3(0, 0.4, 0) - n * 0.3, direction: n)
        } else if pressed, airJump, !landingSoon(world) {
            airJump = false
            leaveGround(wish.length > 0.2 ? wish.unit * max(velocity.flat.length * 0.9, wish.length * Tuning.airSpeed * 0.8) : velocity.flat, up: Feel.doubleJumpSpeed)
            rig.somersault()
            world.play(.doubleJump, at: position); world.particles.emit(.jumpPuff, at: position, scale: 1.2)
        }
    }

    /// A wall kick spends the air jump, and the same wall cannot be kicked twice in a row; only bouncing between different walls keeps chaining.
    /// Someone still hugging a ledge on the way up wants the double jump instead.
    private func wantsWallKick(_ wish: Vec3) -> Bool {
        guard touchGrace > 0, airJump || lastWallJump != nil, lastWallJump.map({ simd_dot($0, touched) < 0.7 }) ?? true else { return false }
        return !airJump || slide > 0.22 || simd_dot(wish, touched) > 0.3
    }

    /// A press this close to the floor means "jump when I land", not "spend the double jump".
    private func landingSoon(_ world: World) -> Bool {
        guard velocity.y < -2, let h = world.collision.raycast(origin: position + Vec3(0, 0.3, 0), direction: Vec3(0, -1, 0), maxDistance: 0.3 - velocity.y * 0.07) else { return false }
        return h.normal.y > cos(Tuning.maxSlopeDegrees * .pi / 180)
    }

    private func leaveGround(_ flat: Vec3, up: Float) {
        velocity = Vec3(flat.x, up, flat.z)
        grounded = false; coyote = 0; jumpBuffer = 0; dashClock = -1; wall = nil; touchGrace = 0; slide = 0; skid = 0; ride = nil; rideVelocity = .zero; jumpCuttable = false
        if blow?.move != .bigSpin, blow?.move != .flare { endBlow() }
        rig.kick(0.24)
    }

    /// Launch upward so the apex is `height` above; restores double jump and dash. (Springcaps, stomp bounce.)
    func launch(height: Float) {
        leaveGround(velocity.flat, up: sqrt(2 * Tuning.gravity * max(height, 0)))
        refreshAir()
        hurtLock = 0; landing = nil; early.jumpPressed = false
    }

    private func refreshAir() { airJump = true; airDash = true; airStall = true; airStep = 0; airHits = 0; lastWallJump = nil; steering = 1 }

    private func settle(_ world: World, _ c: ContactInfo, wasGrounded: Bool, fallSpeed: Float, climbed: Float, moved: Float) {
        steepSlide = c.hitWall && c.wallNormal.y > 0.3
        if c.grounded, velocity.y <= 0.01 {
            grounded = true; velocity.y = 0; refreshAir(); wall = nil; footing = c.groundNormal
            stoodOn = c.groundID
            if ride?.id != c.groundID {
                ride = c.groundID.flatMap { id in world.collision.dynamicTransform(id: id).map { (id, $0) } }; rideVelocity = .zero
            }
            if isDiving { slamDown(world) } else if !wasGrounded, fallSpeed > 2 { landing = fallSpeed }
            else if abs(climbed) > 0.05 + moved * 1.15 { stepOffset = clamp(stepOffset - climbed, -0.4, 0.4) }
        } else {
            if wasGrounded, !isDashing, velocity.flat.length > Feel.dashJumpSpeed { velocity = velocity.flat.unit * Feel.dashJumpSpeed + Vec3(0, velocity.y, 0) }      // no edge carries him further than a jump
            if wasGrounded, velocity.y <= 0.01 { coyote = Feel.coyote; velocity += simd_max(rideVelocity, Vec3(-.infinity, 0, -.infinity)) }     // walked off an edge
            grounded = false; ride = nil; rideVelocity = .zero
        }
    }

    private func touchDown(_ world: World, _ speed: Float) {
        let hard = clamp(speed / 20, 0.1, 1)
        rig.landed(hard)
        if speed > 4 { world.play(world.footing.landing, at: position); world.particles.emit(.landPuff, at: position, scale: 0.5 + hard) }
        if speed > 21 { world.shake(0.18) }
    }

    /// Sliding down a wall: near vertical, solid from knee to head, and only while leaning into it.
    private func updateWall(_ world: World, _ c: ContactInfo, _ wish: Vec3) {
        let previous = wall
        wall = nil
        guard !grounded, !isDashing, !isDiving else { return }
        let n = (c.hitWall ? c.wallNormal : previous ?? .zero)
        func solid(_ height: Float) -> Bool {
            world.collision.raycast(origin: position + Vec3(0, height, 0), direction: -n.flat, maxDistance: Tuning.playerRadius + 0.15).map { abs($0.normal.y) < 0.25 } ?? false
        }
        guard n != .zero, abs(n.y) < 0.25, solid(0.35), solid(1.15) else { return }
        touched = n.flat.unit; touchGrace = 0.15
        if velocity.y < 0.5, wish.length > 0.3, simd_dot(wish, n) < -0.35 * wish.length { wall = touched }
    }

    // MARK: Combat

    /// Attack is a tap (chain, or whatever the moment offers) or a hold: in a chain it launches, from rest it charges a big spin.
    private func handleAttack(_ world: World, _ input: InputState, _ wish: Vec3) {
        let foes = world.enemies, stick = wish.length > 0.25 ? wish.unit : nil, facing = yawForward(yaw)
        if input.attackPressed { attackBuffer = 0.34; charge = 1e-4; branch = chainWindow > 0 && step >= 1 && lock.map { $0 < 900_000 } == true }
        if let b = blow, blowClock >= b.duration { endBlow() }
        offer(world, stick, facing)
        guard !isDashing, !isDiving else { return }

        if input.attackHeld, input.toolHeld, action.kindle >= 1, blow?.move != .flare { return flareUp(world, wish) }
        if branch, input.attackHeld, charge > 0.24, grounded, landed || blow == nil {
            branch = false; charge = 0; attackBuffer = 0; step = 0
            return begin(Self.launcher, world, wish, at: foes.lock(from: chest, stick: stick, facing: facing, range: 3.6, current: lock))
        }
        if attackBuffer > 0 {
            if let t = world.enemies.counterable(from: chest, range: 3.6), blow == nil || landed, action.move != .counter {
                return begin(Self.counter, world, wish, at: t)
            }
            if blow == nil || blowClock >= blow!.chainAt { tap(world, wish, stick, facing) }
        }
        if !input.attackHeld, charge > 0 {
            if charge >= Feel.chargeTime { begin(Self.bigSpin, world, wish, at: nil); step = 0; foes.useKeyItem(world: world) }
            charge = 0; branch = false
        }
    }

    private func tap(_ world: World, _ wish: Vec3, _ stick: Vec3?, _ facing: Vec3) {
        let foes = world.enemies
        if opening > 0, let t = foes.lock(from: chest, stick: stick, facing: facing, range: 6.4, current: lock) { opening = 0; step = 3; return begin(Self.riposte, world, wish, at: t) }
        guard grounded else { return aerial(world, wish, foes.lock(from: chest, stick: stick, facing: facing, range: 4.6, current: lock, airborne: true)) }
        let t = foes.lock(from: chest, stick: stick, facing: facing, range: stick == nil ? 4 : 5, current: lock)
        if action.kindle >= 1, let t, t.dazed, (t.chest - chest).length < 3.4 { return flareUp(world, wish) }
        begin(Self.chain[step], world, wish, at: t)
        step = (step + 1) % Self.chain.count
    }

    /// Two light spins that keep him level with a lifted foe, then a dive.
    private func aerial(_ world: World, _ wish: Vec3, _ t: CombatTarget?) {
        if airStep >= 2, t != nil || airHits > 0,
           let floor = world.collision.raycast(origin: chest, direction: Vec3(0, -1, 0), maxDistance: 12), floor.distance > 1.3, floor.normal.y > 0.6 {
            begin(Self.slam, world, wish, at: t)
            diving = 0; jumpCuttable = false
            if let t { let to = (t.chest - chest).flat; velocity = to.unit * min(to.length / max(floor.distance / 26, 0.05), 12) } else { velocity = velocity.flat * 0.4 }
            return
        }
        var b = Self.aerial; b.move = .aerial(airStep % 2)
        stalling = airStall || airHits > 0; airStall = false              // one slowed fall per airtime, more only while it connects
        begin(b, world, wish, at: t)
        if let t, airStep < 3 {
            let to = t.chest - chest, gap = max(0, to.flat.length - t.radius - 0.7)
            velocity = to.flat.unit * min(gap / 0.18, 8) + Vec3(0, clamp((to.y + 0.1) / 0.16, -2, 5.5), 0); jumpCuttable = false
        }
        airStep += 1
    }

    private func flareUp(_ world: World, _ wish: Vec3) {
        action.kindle = 0; attackBuffer = 0; charge = 0; branch = false; step = 0; diving = -1
        begin(Self.flare, world, wish, at: world.enemies.lock(from: chest, stick: nil, facing: yawForward(yaw), range: 5, current: lock))
        if !grounded { velocity = Vec3(velocity.x * 0.3, 3, velocity.z * 0.3) }
        invulnerable = max(invulnerable, 1.1)
        world.play(.ember, at: chest); world.particles.emit(.bossCharge, at: chest + Vec3(0, 0.8, 0), scale: 1.2, tint: Vec3(1.8, 1.2, 0.5))
        world.slowMotion(scale: 0.45, seconds: 0.5)
    }

    private func begin(_ plain: Blow, _ world: World, _ wish: Vec3, at t: CombatTarget?) {
        var b = plain
        let staff = world.progress.level(of: .staff)
        if staff >= 1 { switch b.move { case .chain(2), .chain(3), .bigSpin, .slam, .riposte: b.damage += 1; default: break } }
        if staff >= 2, b.move == .chain(3) || b.move == .bigSpin { b.radius += 0.8 }
        blow = b; blowClock = 0; landed = false; skid = 0; glide = 0; attackBuffer = 0
        aim = wish.length > 0.2 ? wish.unit : yawForward(yaw); lock = t?.id
        var late: Float = 0
        if let t {
            let to = (t.chest - chest).flat
            if to.length > 0.05 { aim = to.unit }
            if grounded, b.close > 0 {
                let gap = openGround(world, min(to.length - t.radius - 0.75, b.close))
                if gap > 0.05 { glide = max(b.hitAt, gap / 21); glideSpeed = gap / glide; late = glide - b.hitAt }
                velocity = .zero
            }
        } else if grounded, b.lunge > 0 { velocity = aim * b.lunge }
        blow!.hitAt += late; blow!.chainAt += late; blow!.duration += late
        yaw = yawOf(aim)
        if case .counter = b.move { invulnerable = max(invulnerable, 0.5) }
        action.move = b.move; action.phase = 0; action.duration = blow!.duration; action.struck = false; action.serial += 1
        action.strikeAt = min(blow!.hitAt / blow!.duration, 1)
        rig.swing(b.style, duration: blow!.duration)
        world.play(b.style == .spin || b.style == .bigSpin || b.style == .air ? .spin : .swing, at: chest)
    }
    private func endBlow() { blow = nil; glide = 0; diving = -1; action.move = .none; action.phase = 0 }

    /// A blow that has done its work and may chain gives way to a clear push of the pad. Standing still, he follows through;
    /// a blow waiting its turn has already begun by now; and a slam stays planted for most of its landing.
    private func runOn(_ wish: Vec3, holding: Bool) {
        guard let b = blow, landed, grounded, !holding, attackBuffer == 0, wish.length > 0.55, blowClock >= (b.move == .slam ? b.duration - 0.08 : b.chainAt) else { return }
        afterglow = b.move == .slam ? nil : (b, blowClock, yaw); endBlow(); rig.letGo()
    }

    /// How much of `distance` along the aim has floor under it.
    private func openGround(_ world: World, _ distance: Float) -> Float {
        var d: Float = 0, y = position.y
        while d < distance {
            let next = min(d + 0.45, distance)
            guard let h = world.collision.raycast(origin: Vec3(position.x, y + 0.9, position.z) + aim * (next + 0.2), direction: Vec3(0, -1, 0), maxDistance: 1.7) else { break }
            y = h.point.y; d = next
        }
        return d
    }

    private func advanceBlow(_ world: World, _ dt: Float) {
        guard let b = blow else { return }
        blowClock += dt; action.phase = min(blowClock / b.duration, 1)
        if !landed, blowClock >= b.hitAt { connect(b, world, at: chest + aim * b.reach) }
    }

    private func connect(_ b: Blow, _ world: World, at center: Vec3) {
        let combo = action.combo, first = world.events.count
        landed = true; action.struck = true; chainWindow = b.duration - min(b.hitAt, b.duration) + 0.42
        let wide = b.source == .spin || b.move == .riposte, heavy = b.damage > 1
        switch b.move {
        case .flare:
            world.particles.emit(.lanternIgnite, at: chest + Vec3(0, 0.6, 0), scale: 2.2); world.particles.emit(.spinRing, at: chest, scale: 2.6)
            world.play(.lantern, at: chest); world.play(.explosion, at: chest); world.shake(0.6)
        case .slam:
            world.particles.emit(.stompBurst, at: center, scale: 1.8); world.particles.emit(.landPuff, at: position, scale: 1.8)
            world.play(.stomp, at: position); world.shake(0.35)
        default: world.particles.emit(wide ? .spinRing : .swingArc, at: center, direction: aim, scale: wide ? b.radius / 2.1 : heavy ? 1.3 : 1)
        }
        let hits = world.applyHit(Hit(center: center, radius: b.radius, damage: b.damage, knock: aim * b.knock.x + Vec3(0, b.knock.y, 0), source: b.source)), met = action.combo > combo
        if world.progress.level(of: .staff) >= 3, [.chain(3), .bigSpin, .slam, .riposte].contains(b.move) {             // a ring of light runs on
            world.particles.emit(.spinRing, at: chest, scale: 2.3, tint: Vec3(1.8, 1.4, 0.6))
            world.enemies.receive(Hit(center: chest, radius: 4.6, damage: 1, knock: aim * 0.05 + Vec3(0, 3, 0), source: .spin), world: world)
        }
        if met, let cue = b.move.flourish { world.flourish(cue, at: center, since: first) }
        guard hits > 0 else { return }
        if !grounded { airHits += 1 }
        world.addHitStop(b.damage > 2 ? 0.1 : heavy ? 0.075 : 0.045); world.shake(heavy ? 0.22 : 0.1)
        switch b.move {
        case .counter, .riposte: world.slowMotion(scale: 0.3, seconds: 0.32); world.camera.kick(1)
        case .flare:
            world.slowMotion(scale: 0.25, seconds: 0.45); world.camera.kick(1.2)
            if world.progress.level(of: .kindle) >= 3, health < world.progress.maxHealth { health += 1; world.particles.emit(.petalPop, at: chest); world.play(.petal, at: chest) }
        case .slam, .chain(3), .throughStrike: world.camera.kick(0.5)
        default: break
        }
    }

    /// Caught by the wind in mid-fall and set down again. Costs what a fall costs.
    func sweepBack(to p: Vec3, world: World) {
        invulnerable = 0; dodge = 0; takeDamage(1, from: position - .up, world: world)
        guard !isDead else { return }
        teleport(to: p, yaw: yaw); invulnerable = max(invulnerable, 1.5); blink = invulnerable
    }

    /// The dash passes through its target: one clean cut, delivered from its far side.
    private func slice(_ id: Int, _ world: World, _ travelled: Float) {
        guard let t = world.enemies.target(id) else { cutThrough = nil; return }
        let to = (t.chest - chest).flat
        guard simd_dot(to, dashDirection) < 0.15, to.length < t.radius + 1.4 else { return }
        cutThrough = nil; aim = dashDirection; lock = id
        action.move = .throughStrike; action.serial += 1; action.duration = Self.through.duration; action.phase = 0.5; action.strikeAt = 0.5
        blow = Self.through; blowClock = 0; step = 3                       // the next tap is the finisher
        rig.swing(.right, duration: 0.3); world.play(.swing, at: chest)
        connect(Self.through, world, at: t.chest)
    }

    private func slamDown(_ world: World) {
        diving = -1
        connect(Self.slam, world, at: position + Vec3(0, 0.4, 0))
        blowClock = Self.slam.duration - 0.24; blow?.chainAt = 0; step = 0
        rig.landed(1)
    }

    /// The special answer on offer, for the HUD.
    private func offer(_ world: World, _ stick: Vec3?, _ facing: Vec3) {
        action.focus = world.enemies.focus
        action.target = lock.flatMap { world.enemies.target($0)?.chest }
        if action.target == nil || simd_distance(action.target!, chest) > 7 { lock = nil; action.target = nil }
        if world.enemies.counterable(from: chest, range: 3.6) != nil { action.prompt = .counter }
        else if opening > 0, action.target != nil || world.enemies.nearestTarget(from: chest, direction: facing, range: 6) != nil { action.prompt = .riposte }
        else if action.kindle >= 1, let id = lock, let t = world.enemies.target(id), t.dazed, simd_distance(t.chest, chest) < 3.4 { action.prompt = .flare }
        else { action.prompt = nil }
    }

    /// Every blow that lands anywhere feeds the combo and the lantern. Called by whatever was hit.
    func credit(defeated: Bool = false) {
        action.combo += 1; comboClock = 3
        guard blow?.move != .flare else { return }
        kindle(0.035 + 0.003 * Float(min(action.combo, 10)) + (defeated ? 0.04 : 0) + (blow?.move == .counter ? 0.12 * counterGain : 0))
    }
    func kindle(_ amount: Float) { action.kindle = clamp(action.kindle + amount * kindleGain, 0, 1) }

    /// A blow went through the empty air he just left: the world holds its breath and the next tap is a riposte.
    private func perfectDodge(_ world: World, from source: Vec3) {
        slipped = true; opening = 1.5; kindle(0.12)
        invulnerable = max(invulnerable, 0.45)
        world.enemies.holdBreath(); world.slowMotion(scale: 0.4, seconds: 0.16); world.camera.kick(0.6)
        world.play(.perfectDodge, at: chest); world.particles.emit(.spinRing, at: chest, scale: 0.8, tint: Vec3(0.6, 1.4, 2))
    }

    /// Returns true if damage landed (respects invulnerability / dash i-frames).
    /// The third coat lining: once per rest a blow or a fall that would take the last heart leaves it.
    func keepsLastHeart(_ amount: Int, _ world: World) -> Bool {
        guard health > 0, health <= amount, !spared, world.progress.level(of: .coat) >= 3 else { return false }
        spared = true; world.particles.emit(.lanternIgnite, at: chest); world.play(.petal, at: chest); return true
    }

    /// Set down beside a lamp post after a fall. That is no rest: he has to walk up to one himself.
    func setDown() { strayed = false }
    /// Waking after a defeat is one.
    func rested() { spared = false; strayed = true }

    @discardableResult func takeDamage(_ amount: Int, from source: Vec3, world: World) -> Bool {
        guard amount > 0, invulnerable <= 0, !isDead, world.phase == .playing else { return false }
        if let mount { mount.shaken(self, world, from: source); return false }
        if dodge > 0 { if !slipped, isDashing { perfectDodge(world, from: source) }; return false }
        let coat = world.progress.level(of: .coat), saved = keepsLastHeart(amount, world)
        health = saved ? 1 : max(0, health - amount)
        if saved { world.slowMotion(scale: 0.3, seconds: 0.5) }
        let away = (position - source).flat
        let push = away.length > 0.05 ? away.unit : -yawForward(yaw)
        // Never thrown off the ledge he was fighting on.
        let brink = [1.6, 3, 4.4].contains { world.collision.raycast(origin: position + push * Float($0) + Vec3(0, 0.6, 0), direction: Vec3(0, -1, 0), maxDistance: 4) == nil }
        leaveGround(push * (brink ? 1 : 6.5), up: brink ? 5 : 7)
        yaw = yawOf(-push)
        slowDown(); hold.end()
        invulnerable = saved ? 2.6 : coat >= 2 ? 1.9 : Feel.hurtInvulnerability; blink = invulnerable; hurtLock = Feel.hurtLock; endBlow(); charge = 0; attackBuffer = 0; opening = 0; early = InputState()
        action.combo = 0; comboClock = 0
        rig.hurt()
        world.events.append(.playerHurt)
        world.play(.hurt, at: position); world.particles.emit(.hitSpark, at: chest, direction: away.unit); world.shake(0.4); world.addHitStop(0.07)
        return true
    }

    func teleport(to p: Vec3, yaw: Float) {
        position = p; self.yaw = yaw; velocity = .zero; grounded = false; mount = nil; stoodOn = nil
        coyote = 0; jumpBuffer = 0; dashClock = -1; dashCooldown = 0; dodge = 0; hurtLock = 0; skid = 0; stepOffset = 0
        endBlow(); charge = 0; attackBuffer = 0; dashBuffer = 0; step = 0; opening = 0; lock = nil; cutThrough = nil; landing = nil; action.combo = 0; wall = nil; touchGrace = 0; slide = 0; ride = nil; rideVelocity = .zero; jumpCuttable = false
        slowDown(); hold.end()
        refreshAir(); rig.reset(); blink = 1.5; early = InputState(); afterglow = nil
    }

    // MARK: Riding

    /// Hops onto a ride where he stands. It keeps his running speed.
    func mountUp(_ kind: RideKind, _ world: World) {
        let m = Mount(kind, heading: velocity.flat.length > 2 ? yawOf(velocity) : yaw)
        mount = m; endBlow(); charge = 0; attackBuffer = 0; dashBuffer = 0; jumpBuffer = 0; wall = nil; skid = 0; ride = nil; rideVelocity = .zero; stoodOn = nil; landing = nil; lock = nil; stepOffset = 0
        world.play(.rideCall, at: position); world.particles.emit(.jumpPuff, at: position, scale: 1.4); world.particles.emit(.spinRing, at: position + Vec3(0, 0.3, 0), scale: 0.8, tint: Vec3(1.8, 1.4, 0.6))
    }
    /// Steps off, keeping no more than running speed.
    func dismount(_ world: World) {
        guard let m = mount else { return }
        let flat = velocity.flat, speed = min(flat.length, grounded ? Tuning.runSpeed : Tuning.airSpeed)
        slowDown()
        mount = nil; velocity = flat.unit * speed + Vec3(0, grounded ? 0 : min(velocity.y, 4), 0); yaw = m.heading; stride = 0; jumpCuttable = false; refreshAir()
        invulnerable = max(invulnerable, 0.35); rig.landed(0.35)
        world.play(world.footing.landing, at: position); world.particles.emit(.jumpPuff, at: position, scale: 1.2)
    }
    /// Crossing into the next world changes the ride under him without a stop.
    func swap(to kind: RideKind, _ world: World) {
        guard let m = mount else { return }
        mount = Mount(kind, heading: m.heading)
        world.play(.rideCall, at: position); world.particles.emit(.spinRing, at: chest, scale: 1.2, tint: Vec3(1.8, 1.4, 0.6)); world.particles.emit(.jumpPuff, at: position, scale: 1.5)
    }
    /// Back on the last safe road after a fall, still riding. False when there is none.
    func recoverRide(_ world: World) -> Bool {
        guard let m = mount, let h = m.haven else { return false }
        teleport(to: h.at, yaw: h.heading); mount = Mount(m.kind, heading: h.heading); velocity = yawForward(h.heading) * 4; grounded = true
        return true
    }
    private func go(_ m: Mount, _ world: World, _ input: InputState, _ wish: Vec3, _ dt: Float) {
        let falling = velocity.y, was = grounded
        let useful = m.step(self, world, input, wish: wish, dt)
        if grounded, !was, falling < -3 { rig.landed(clamp(-falling / 16, 0.2, 1)) }
        yaw = m.heading; ride = nil
        if !useful { dismount(world) }
        pose(world, dt)
    }

    // MARK: Presentation

    private func face(_ wish: Vec3, _ dt: Float) {
        guard blow == nil || blow?.style == .air && lock == nil, !isDashing, hurtLock <= 0, !isDead else { return }
        if let n = wall { yaw = dampAngle(yaw, yawOf(-n), 22, dt); return }
        guard wish.length > 0.05, skid == 0 else { return }
        yaw = wrapAngle(dampAngle(yaw, yawOf(wish), (grounded ? 16 : 9) * steering, dt))
    }

    private func animate(_ world: World, _ wish: Vec3, _ dt: Float) {
        advanceBlow(world, dt)
        let speed = velocity.flat.length
        if grounded, !isDashing, speed > 0.8, blow == nil {
            let before = stride
            stride += speed * dt / HeroRig.stepLength(speed)      // metres per footfall grow with speed
            if stride.rounded(.down) != before.rounded(.down) {
                world.play(world.footing.step, at: position)
                let grass = world.collision.groundSurface == .grass || world.collision.groundSurface == .foliage
                world.particles.emit(grass ? .footGrass : .dust, at: position, direction: -velocity.unit, scale: 0.25 + 0.35 * speed / Tuning.runSpeed)
            }
        } else if !grounded || speed < 0.3 { stride = stride.rounded(.down) }
        let wasReady = charge - dt >= Feel.chargeTime
        if charge >= Feel.chargeTime, !wasReady { world.play(.toolSwitch, at: chest); world.particles.emit(.spinRing, at: chest, scale: 0.45) }

        pose(world, dt)
    }

    private func pose(_ world: World, _ dt: Float) {
        var mode = HeroRig.Mode.ground
        rig.cues = HeroCues(world)
        let stance = mount.map { RideStance($0, self) }
        if isDead { mode = .defeated } else if stance != nil { mode = .ride } else if world.phase == .victory { mode = .victory } else if hurtLock > 0 { mode = .hurt }
        else if isDashing { mode = .dash } else if wall != nil { mode = .wall } else if !grounded { mode = .air }
        rig.update(HeroRig.Situation(mode: mode, feet: position + Vec3(0, stepOffset, 0), yaw: yaw + (stance?.facing ?? 0), velocity: velocity, stride: stride, skidding: skid > 0,
                                     charge: chargeLevel, blowing: world.tools.isBlowing, hovering: world.tools.hovering, grounded: grounded, ground: footing, ride: stance), dt: dt) { p in
            world.collision.raycast(origin: p + Vec3(0, 0.45, 0), direction: Vec3(0, -1, 0), maxDistance: 0.85).flatMap { $0.normal.y > 0.55 ? $0.point.y : nil }
        }
        for i in wake.indices { wake[i].age += dt }
        wake.removeAll { $0.age > 0.13 }
        if blow != nil || afterglow != nil { wake.append((rig.teeth, 0)) } else if !wake.isEmpty { wake.removeAll(keepingCapacity: true) }
    }

    func emit(into scene: inout FrameScene, world: World) {
        world.camera.frameWasBuilt()
        if rig.fresh { pose(world, 1e-3) }              // drawn before the first step
        var opacity = smoothstep01((simd_distance(scene.camera.position, chest) - 0.7) / 0.9)       // fade when the camera is squeezed close
        if blink > 0, !isDead, sin(blink * 42) > 0.1 { opacity *= 0.35 }
        rig.emit(into: &scene, opacity: opacity)
        if let mount { RideLook.emit(RideStance(mount, self), key: 8_000_000 + UInt64(mount.kind.rawValue) * 16, into: &scene, opacity: opacity) }
        emitRibbon(into: &scene)
    }
    /// Holds a found tool out for a moment while it does its work.
    func show(_ item: KeyItem) { rig.use(item) }
    /// Puts a hand out to what he opens or lights.
    func reach() { rig.reach() }
    /// The light the Lantern Key leaves behind in a swing: a cut follows its teeth, a spin draws the ring it reaches.
    private func emitRibbon(into scene: inout FrameScene) {
        guard let (b, blowClock, yaw) = blow.map({ ($0, self.blowClock, self.yaw) }) ?? afterglow, b.hitAt.isFinite || b.move == .slam else { return }
        let special = b.damage > 1 || b.source != .staff, radius = b.style == .spin || b.style == .bigSpin || b.style == .air ? min(b.radius * 0.78, 2.6) : 1.5
        let start = max(0, b.hitAt - 0.09), u = b.move == .slam ? 0.5 : (blowClock - start) / 0.2
        guard u > 0, u < 1.9 else { return }
        let sweep: Float = b.style == .spin || b.style == .air ? 6.4 : b.style == .bigSpin ? 11 : 3.3, side: Float = b.style == .left ? -1 : 1
        let head = min(u, 1), tail = max(0, u - 0.9), n = 26, flame = HeroPalette.light(rig.cues.outfit.flame)
        let warm = b.source == .counter ? Vec3(1.6, 2.6, 3.4) : flame / max(flame.max(), 0.01) * (special ? 4.4 : 3.2)
        if b.source == .staff, b.style == .left || b.style == .right, wake.count > 2 {
            let steps = zip(wake.dropFirst(), wake).map { simd_distance($0.at, $1.at) }, whole = steps.reduce(0, +)
            var k = 0, behind: Float = 0
            guard whole > 0.05 else { return }
            for i in 0..<n {                                            // evenly along the way, so a fast cut leaves no beads
                let v = Float(i) / Float(n - 1)
                while k < wake.count - 2, behind + steps[k] < v * whole { behind += steps[k]; k += 1 }
                let t = clamp((v * whole - behind) / max(steps[k], 1e-4), 0, 1), a = wake[max(k - 1, 0)].at, b = wake[k].at, c = wake[k + 1].at, d = wake[min(k + 2, wake.count - 1)].at
                let bend: Vec3 = a * 2 - b * 5 + c * 4 - d, twist: Vec3 = b * 3 - a - c * 3 + d, p: Vec3 = b + ((c - a) + (bend + twist * t) * t) * (t * 0.5)
                scene.sprite(.soft, at: p, size: (special ? 0.3 : 0.2) * (0.25 + 0.75 * v), color: warm, alpha: v * v * 0.75 * (1 - tail))
            }
            return
        }
        for i in 0..<n {
            let v = Float(i) / Float(n - 1), at = lerp(max(tail, head - 0.55), head, v), a = sweep * (0.5 - at) * side
            let d: Vec3 = b.move == .launcher || b.move == .slam ? simd_float4x4.rotY(yaw).direction(Vec3(0.15, sin((at - 0.35) * 2.6) * (b.move == .slam ? -1 : 1), -cos((at - 0.35) * 2.6)))
                : yawForward(yaw + a) + Vec3(0, 0.22 * sin(a * 0.7) * side, 0)
            scene.sprite(.soft, at: chest + Vec3(0, 0.12, 0) + d * radius, size: (special ? 0.3 : 0.2) * (0.25 + 0.75 * v), color: warm, alpha: v * v * 0.75 * (1 - tail))
        }
    }
}
