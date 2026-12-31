import Foundation
import simd

/// Brings Daka to life: picks a pose for what the player is doing, blends towards it with weight, lets cloth, hair and lantern follow, and hands the bones to the renderer.
final class HeroRig {
    enum Mode { case ground, air, dash, wall, hurt, defeated, victory, ride }
    enum Swing { case right, left, spin, bigSpin, air
        /// The blow this swing stands for while nobody says what it is.
        fileprivate var move: PlayerAction.Move { switch self { case .right: .chain(0); case .left: .chain(1); case .spin: .chain(3); case .bigSpin: .bigSpin; case .air: .aerial(0) } }
    }
    struct Situation {
        var mode: Mode, feet: Vec3, yaw: Float, velocity: Vec3
        var stride: Float            // whole numbers are footfalls, even ones with the right foot
        var skidding: Bool, charge: Float, blowing: Bool, hovering: Bool, grounded: Bool
        var ground = Vec3.up         // normal of the floor underfoot
        var ride: RideStance?        // while riding
    }
    /// Second-order follow-through, sub-stepped so it behaves the same at 30 and 120 Hz.
    private struct Spring {
        var value = Vec3.zero, speed = Vec3.zero
        let stiffness: Float, drag: Float
        mutating func step(toward goal: Vec3, _ n: Int, _ h: Float) { for _ in 0..<n { speed += ((goal - value) * stiffness - speed * drag) * h; value += speed * h } }
    }
    /// What one foot stands on: the spot it holds on to, or the step it is taking.
    private struct Sole { var spot = Vec3.zero, yaw: Float = 0, from = Vec3.zero, fromYaw: Float = 0, step: Float = 1, holds = false, off = Vec3.zero, turned: Float = 0, rise: Float = 0, was = Vec3.zero, lift: Float = 0 }
    private enum Key { static let body: UInt64 = 1, face: UInt64 = 5, bellows: UInt64 = 8, item: UInt64 = 9 }
    private static let center: Float = 0.83, link = HeroBind.scarfLink

    /// What he wears and what is going on around him; see `HeroCues`.
    var cues = HeroCues()
    /// Nothing posed yet since creation or a teleport.
    private(set) var fresh = true
    private(set) var skeleton = HeroSkeleton()
    private var pose = HeroPose(), now = Situation(mode: .ground, feet: .zero, yaw: 0, velocity: .zero, stride: 0, skidding: false, charge: 0, blowing: false, hovering: false, grounded: true)
    private var time: Float = 0, calm: Float = 0, planted: Float = 0, lean: Float = 0, lastYaw: Float = 0, lastVelocity = Vec3.zero, tilt: Float = 0
    private var gait: Float = 0, going: Float = 0, impact: Float = 0, slope = Vec3.up
    private var stretch = Spring(stiffness: 420, drag: 24), heave = Spring(stiffness: 170, drag: 13), sway = Spring(stiffness: 150, drag: 11), late = Spring(stiffness: 95, drag: 8.5)
    private var flip: Float = 1, bounce: Float = 0, flash: Float = 0, bellows: Float = 0, pump: Float = 0, trail: Float = 0
    private var swing: Swing?, swingTime: Float = 0, swingLength: Float = 1, easing: Float = 0
    private var thrown: Float = 9, lastCharge: Float = 1, item: KeyItem?, itemAge: Float = 9
    private var gesture: HeroGesture?, gestureAge: Float = 0, gestureWeight: Float = 0
    private var face = FaceExpression.calm, blinkAt: Float = 1.5, dart = Vec2.zero, dartAt: Float = 0, gaze = Vec2.zero, headTurn = Vec2.zero, settling = Vec2.zero, watching: Float = 0
    private var scarf = ContiguousArray(repeating: Vec3.zero, count: HeroJoint.scarfLinks + 1), scarfOld = ContiguousArray(repeating: Vec3.zero, count: HeroJoint.scarfLinks + 1), clock: Float = 0
    private var bob = Vec3.zero, bobOld = Vec3.zero
    private var soles = [Sole(), Sole()]
    /// Recorded moves; without them he moves as the code alone would have it.
    var motion = HeroMotion.shipped
    private var age: Float = 0, landing: Float = 9, weight: Float = 0, reaching: Float = 9
    /// Shown on a turntable: then the feet turn with him instead of stepping round.
    var turntable = false
    private var joints = HeroBind.skirt(.jacket), jointsCut = Cut.jacket, dressed = true

    /// Metres per footfall at a given speed; the gait and the footstep sounds share it, so planted feet do not slide.
    static func stepLength(_ speed: Float, _ motion: HeroMotion? = .shipped) -> Float { motion?.stepLength(speed) ?? lerp(0.66, 1.52, clamp(speed / 7.6, 0, 1)) + 0.13 * clamp(speed - 7.6, 0, 5) }
    /// The flame in the world.
    var flame: Vec3 { skeleton[.lantern].point(HeroBind.staff + HeroBind.flame) }
    /// The outer edge of the key's teeth, where a swing leaves its light.
    var teeth: Vec3 { skeleton[.staff].point(HeroBind.staff + HeroBind.bitOut * 0.20 + Vec3(0, 0.80, 0)) }

    // MARK: Cues from the player

    /// Impulse on the squash & stretch spring: positive stretches, negative squashes.
    func kick(_ amount: Float) { stretch.speed.y += amount * 11 }
    func landed(_ hard: Float) { landing = 0; weight = hard; impact = max(impact, hard); kick(-0.34 * hard - 0.05) }
    func bounced() { flip = 1; bounce = 1; kick(-0.3) }
    func somersault() { flip = 0; bounce = 0 }
    func hurt() { flash = 1; swing = nil; flip = 1; kick(-0.2) }
    func swing(_ s: Swing, duration: Float) { swing = s; swingTime = 0; swingLength = duration; flip = 1 }
    /// The rest of a swing is dropped for running: arms and staff come round softly.
    func letGo() { swing = nil; easing = 0.16 }
    /// Holds a found tool out for a moment, as when shears snip a root or the tuning fork rings.
    func use(_ i: KeyItem) { item = i; itemAge = 0 }
    /// Puts his free hand out to something in front of him.
    func reach() { reaching = 0 }
    /// A platform moved the hero: take the loose things along so they do not whip.
    func carry(_ d: Vec3) { for i in scarf.indices { scarf[i] += d; scarfOld[i] += d }; bob += d; bobOld += d; for i in soles.indices { soles[i].spot += d; soles[i].from += d } }
    func reset() {
        fresh = true; soles = [Sole(), Sole()]; swing = nil; flip = 1; bounce = 0; tilt = 0; flash = 0; bellows = 0; lean = 0; going = 0; impact = 0; calm = 0; thrown = 9; itemAge = 9; landing = 9; reaching = 9; age = 0; gesture = nil; gestureWeight = 0
        for s in [\HeroRig.stretch, \.heave, \.sway, \.late] { self[keyPath: s].value = .zero; self[keyPath: s].speed = .zero }
    }

    // MARK: Update

    /// `floor` tells how high the floor is near a point, for stairs and kerbs.
    func update(_ s: Situation, dt: Float, floor: ((Vec3) -> Float?)? = nil) {
        age = s.mode == now.mode ? age + dt : 0; landing += dt; reaching += dt; now = s; time += dt
        let speed = s.velocity.flat.length, n = max(1, Int((dt * 240).rounded(.up))), h = dt / Float(n), busy = blow != nil
        if fresh { lastYaw = s.yaw; lastVelocity = s.velocity; slope = s.ground; gait = s.stride; lastCharge = cues.toolCharge }
        if cues.outfit.cut != jointsCut { jointsCut = cues.outfit.cut; joints = HeroBind.skirt(jointsCut); dressed = true }
        calm = s.mode == .ground && speed < 0.3 && !busy && s.charge == 0 && !s.blowing && cues.gesture == nil && cues.mood == nil && cues.action.target == nil ? calm + dt : 0
        planted = (s.mode == .ground || s.mode == .ride) && !busy ? planted + dt : 0
        let turning = wrapAngle(s.yaw - lastYaw) / dt; lean = damp(lean, clamp(turning * 0.045, -0.34, 0.34) * min(speed / Tuning.runSpeed, 1), 9, dt); lastYaw = s.yaw
        flip = s.grounded ? 1 : min(1, flip + dt / 0.44); bounce = s.grounded ? 0 : max(0, bounce - dt / 0.42); flash = max(0, flash - dt * 4); impact = s.grounded ? max(0, impact - dt / 0.30) : 0
        bellows = damp(bellows, s.blowing ? 1 : 0, 20, dt); pump = s.blowing ? pump + dt * 3.2 : 0
        trail = damp(trail, s.mode == .dash ? 1 : 0, s.mode == .dash ? 40 : 5, dt)
        tilt = damp(tilt, s.mode == .defeated && motion?[.defeat] == nil ? 1.45 : 0, s.mode == .defeated ? 7 : 20, dt)
        slope = damp(slope, s.grounded ? s.ground : .up, 14, dt)
        // A recorded walk goes as slowly as one likes; the other way of walking fades into standing.
        let slow: (Float, Float, Float, Float) = motion?.gaits.isEmpty == false ? (0.35, 0.25, 0.4, 17) : (0.8, 0.5, 1.2, 26)
        if speed > slow.0 { gait = s.stride }
        going = damp(going, s.mode == .ground ? smoothstep01((speed - slow.1) / slow.2) : 0, slow.3, dt)
        if swing != nil { swingTime += dt; if swingTime >= swingLength { swing = nil } }
        thrown += dt; if cues.tool == .emberToss || cues.tool == .burstSeed, lastCharge > 0.9, cues.toolCharge < 0.3 { thrown = 0 }; lastCharge = cues.toolCharge
        itemAge += dt; if busy { reaching = 9; landing = 9 }
        if let g = cues.gesture { if g != gesture { gesture = g; gestureAge = 0 } }
        gestureAge += dt; gestureWeight = damp(gestureWeight, cues.gesture != nil && !busy && s.mode == .ground ? 1 : 0, 9, dt)

        // Body, cloth and hair lag behind sudden starts, stops and turns.
        var push = (s.velocity - lastVelocity) / dt; push *= min(1, 60 / max(push.length, 1e-3)); lastVelocity = s.velocity
        let toHero = simd_float4x4.rotY(-s.yaw), pushed = toHero.direction(push), flow = toHero.direction(s.velocity)
        stretch.step(toward: .zero, n, h); heave.step(toward: Vec3(pushed.x * 0.0030, 0, pushed.z * 0.0036), n, h)
        let spun: Float = busy && spinning > 0 ? 0.55 : 0, wind = Noise.value(Vec3(time * 0.7, 4.2, 0)), breeze = Vec3(0.020 + 0.03 * wind, 0, 0.035 + 0.03 * wind)
        let pull = Vec3(flow.x * -0.040 - pushed.x * 0.008, clamp(-flow.y * 0.055, -0.15, 0.62) + spun, -flow.z * 0.050 + -pushed.z * 0.008)
        sway.step(toward: simd_clamp(pull, Vec3(-0.6, -0.2, -0.45), Vec3(0.6, 0.9, 0.62)) + breeze, n, h); late.step(toward: sway.value, n, h)

        let target = goal(s, speed)
        easing = busy ? 0 : max(0, easing - dt)
        let rate: Float = busy ? 62 : easing > 0 ? lerp(26, 13, easing / 0.16) : s.mode == .dash || s.mode == .hurt ? 36 : s.mode == .ground && speed > 0.5 ? 26 : gestureWeight > 0.02 ? 9 : 14
        let k = fresh ? 1 : 1 - exp(-rate * dt)
        pose = .mix(pose, target, k, legs: lerp(k, 1, smoothstep01(planted / 0.14)))           // legs follow the gait exactly once it has settled
        feel(dt)
        // The eyes go first, then the head, and neck and shoulders settle last.
        var shown = pose; shown.head += Vec3(headTurn.y * 0.62, headTurn.x * 0.62, 0); shown.body += Vec3(settling.y * 0.06, settling.x * 0.16, 0); shown.head.y -= settling.x * 0.10; shown.face = face
        let ahead = Vec2(clamp(gaze.x * watching - headTurn.x * 0.62 - settling.x * 0.06, -0.42, 0.42), clamp(gaze.y * watching - headTurn.y * 0.62, -0.26, 0.26))
        plant(&shown, dt, floor)
        skeleton.solve(shown, root: root, eyes: Vec2(ahead.y, ahead.x) + dart, breath: sin(time * 2.1) * (1 - going * 0.5))
        follow(dt)
        fresh = false
    }

    /// The blow he is in the middle of, how far along it is and when it connects.
    private var blow: (move: PlayerAction.Move, t: Float, hit: Float, struck: Bool)? {
        let a = cues.action; if a.move != .none { return (a.move, a.phase, clamp(a.strikeAt, 0.05, 0.9), a.struck) }
        return swing.map { ($0.move, swingTime / swingLength, 0.24, swingTime / swingLength > 0.24) }
    }
    private var spinning: Float { blow.map { HeroMoves.turns($0.move).round } ?? 0 }

    private func goal(_ s: Situation, _ speed: Float) -> HeroPose {
        var p = HeroPose()
        switch s.mode {
        case .ground: walk(&p, s, clamp(speed / Tuning.runSpeed, 0, 1.15), speed)
        case .air:
            let up = clamp(s.velocity.y / 9, -1, 1) * 0.5 + 0.5, paddle = sin(time * 11) * 0.13, panic = smoothstep01((-s.velocity.y - 8) / 6), beat = sin(time * 17) * (0.03 + 0.05 * panic) * (1 - up)
            p.body = Vec3(lerp(0.06, -0.24, up), 0.08, 0); p.head.x = lerp(-0.26, 0.30, up)
            p.handL = lerp(Vec3(-0.528, 1.438 + beat * 1.76, -0.052), Vec3(-0.449, 0.980, 0.089), up); p.thumbL = lerp(Vec3(0.2, 0.6, -0.8), Vec3(0.1, -0.2, -1), up); p.curlL = 0.12
            p.handR = lerp(Vec3(0.466, 1.315 - beat * 1.76, -0.157), Vec3(0.387, 1.192, -0.281), up); p.staff = lerp(Vec3(0.42, 0.85, -0.10), Vec3(0.12, 0.86, -0.42), up); p.grip = 0
            p.hang(lerp(0.55, 1.15, up) + paddle, lerp(-0.10, -0.55, up) - paddle, spread: 0.08 + 0.18 * (1 - up), reach: lerp(0.90, 0.80, up)); p.face = .afraid * panic + .effort * (0.25 * up)
            if flip < 1 { p.body.x = -0.75; p.turn.x = -0.25; p.head.x = -0.35; p.handL = Vec3(-0.238, 0.840, -0.421); p.handR = Vec3(0.255, 0.910, -0.386); p.staff = Vec3(0.95, 0.25, -0.1); p.hang(1.75, 1.6, spread: 0.08, reach: 0.50) }     // tucked
            if bounce > 0 {                                                                    // both feet push off the enemy, arms fly up
                let w = smoothstep01(bounce * 1.6); var q = p
                q.body.x = 0.12; q.head.x = 0.10; q.handL = Vec3(-0.466, 1.632, -0.034); q.handR = Vec3(0.484, 1.544, -0.087); q.staff = Vec3(0.4, 0.9, 0.05); q.hang(0.06, -0.06, spread: 0.10); q.face = .happy; p = .mix(p, q, w)
            }
            if s.hovering { p.body.x = 0.05; p.handL = Vec3(-0.026, 0.980, -0.413); p.thumbL = Vec3(0.2, 0, -1); p.hang(0.3 + sin(time * 20) * 0.3, 0.1 - sin(time * 20) * 0.3, spread: 0.10, reach: 0.9) }
        case .ride: if let r = s.ride { p = r.pose }
        case .dash:
            p.turn.x = -0.62; p.body.x = -0.40; p.head.x = 0.72; p.hips = Vec3(0, 0, -0.144); p.face = .effort * 0.8
            p.handL = Vec3(-0.414, 0.804, 0.212); p.thumbL = Vec3(0, -0.6, -1); p.curlL = 0.7; p.handR = Vec3(0.229, 1.403, -0.369); p.staff = Vec3(0.02, 0.72, -0.62); p.grip = -0.070
            p.hang(-0.75 + sin(time * 40) * 0.07, -1.2 - sin(time * 40) * 0.07, reach: 0.98)
        case .wall:
            let scrape = sin(time * 31) * 0.012
            p.body = Vec3(0.18, 0.12, 0); p.hips.z = 0.064; p.head = Vec3(0.10, 0.60, 0); p.handL = Vec3(-0.340, 1.560 + scrape * 1.76, -0.260); p.thumbL = Vec3(1, 0.5, 0); p.curlL = 0.15; p.elbowL = Vec3(-1, 0, 0.1)
            p.handR = Vec3(0.466, 1.192, -0.034); p.staff = Vec3(0.55, 0.80, 0.18); p.hang(1.05 + scrape * 2, 0.5 - scrape * 2, spread: 0.12, reach: 0.82); p.face = .effort * 0.7
        case .hurt:
            p.body.x = 0.55; p.head.x = 0.28; p.handL = Vec3(-0.502, 1.438, -0.210); p.curlL = 0; p.handR = Vec3(0.502, 1.332, -0.210); p.staff = Vec3(0.6, 0.75, -0.2); p.hang(1.05, 0.6, spread: 0.22, reach: 0.85); p.face = .hurt
        case .defeated:
            if let fall = motion?[.defeat] {                                                    // knees give way, then down on his back; the staff comes to lie beside him
                let q = fall.pose(at: 0.30 + age * 1.25), down = smoothstep01((age - 0.35) / 0.6); p.wear(q, trunk: 1, arm: 1, legs: 1)
                p.handR = lerp(p.handR, Vec3(0.430, 0.900, 0.060), down); p.staff = HeroPose.swing(p.trunk.inverse.act(p.staff), Vec3(0.18, 1, 0.02), down); p.grip = lerp(max(p.grip + p.hips.y, -0.2), 0.1, down); p.elbowR = lerp(p.elbowR, Vec3(1, 0, 0.1), down); p.face = .shut + .sad * 0.4; return p
            }
            p.handL = Vec3(-0.519, 1.086, -0.052); p.thumbL = Vec3(-0.3, 1, 0); p.curlL = 0.25; p.handR = Vec3(0.484, 0.980, -0.069); p.staff = Vec3(0.45, 0.9, 0); p.head = Vec3(0.1, 0.45, 0); p.stand(right: Vec3(0.156, 0.015, -0.046), left: Vec3(-0.144, 0.015, 0.062)); p.face = .shut + .sad * 0.4
        case .victory:
            let beat = time * 4.6, hop = abs(sin(beat)), side: Float = sin(beat) > 0 ? 1 : -1
            p.body = Vec3(0.12, 0, side * hop * 0.12); p.head = Vec3(0.24, 0, -side * hop * 0.18); p.face = .mix(.happy, .laughing, hop)
            p.handR = Vec3(0.238, 1.658 + hop * 0.035, -0.105); p.staff = Vec3(0.12, 1, -0.10); p.grip = -0.224; p.handL = Vec3(-0.361, 1.561 + hop * 0.158, -0.087); p.thumbL = Vec3(0.3, 0.2, -1); p.curlL = 0.95
            p.hang(0.45 * hop * side, -0.45 * hop * side, spread: 0.10); if s.grounded { p.hips.y = hop * 0.320 - (1 - hop) * 0.080; p.footR.at.y = hop * (0.32 + 0.10 * side); p.footL.at.y = hop * (0.32 - 0.10 * side) }
        }
        if impact > 0, s.mode == .ride { p.hips.y -= 0.080 * smoothstep01(impact); p.body.x -= 0.16 * smoothstep01(impact); p.head.x += 0.14 * smoothstep01(impact) }
        if impact > 0, s.mode == .ground, blow == nil {                                        // knees soften, arms fly out for balance
            let soft = motion?[.land] == nil ? 1 : going, w = smoothstep01(impact) * soft; p.hips.y -= 0.216 * w; p.body.x -= 0.34 * w; p.head.x += 0.26 * w; p.face += .effort * (0.7 * w)
            p.handL = lerp(p.handL, Vec3(-0.510, 1.156, -0.087), w); p.handR = lerp(p.handR, Vec3(0.466, 1.156, -0.245), w); p.staff = HeroPose.swing(p.staff, Vec3(0.35, 0.93, -0.1), w); p.grip = lerp(p.grip, 0.10, w)
        }
        if s.charge > 0, blow == nil, s.mode == .ground || s.mode == .air {                     // drawn back over the shoulder, trembling
            let shiver = sin(time * 55) * 0.030 * s.charge; var q = HeroMoves.sweep(1, -1.02 + shiver, rise: (0.55, 0.1), low: 0.03)
            if going > 0.05 || s.mode == .air { q.footR = p.footR; q.footL = p.footL; q.hips = p.hips }
            q.face = .effort; p = .mix(p, q, smoothstep01(s.charge))
        }
        if s.blowing {                                                                          // squeeze on the beat, with the whole body behind it
            let squeeze = pumping
            p.handL = s.hovering ? Vec3(-0.044, 0.857, -0.377) : Vec3(-0.070, 1.112 - 0.021 * squeeze, -0.465 - 0.035 * squeeze); p.thumbL = Vec3(0.25, 0.15, -1); p.curlL = 0.85; p.elbowL = Vec3(-0.8, -0.5, 0.2)
            p.body.x += s.hovering ? 0.05 * squeeze : 0.08 - 0.20 * squeeze; p.body.y -= 0.22; p.head.y += 0.22; p.head.x += 0.08 * squeeze; p.hips.y -= 0.048 * squeeze; p.face = .effort * 0.4 + FaceExpression([.purse: 0.9 * squeeze, .open: 0.25 * (1 - squeeze)])
        }
        if thrown < 0.42, blow == nil {                                                         // it has already left the hand: follow through
            let u = thrown / 0.42, w = 1 - smoothstep01((u - 0.55) / 0.45), sweep = 1 - powf(1 - clamp(u / 0.4, 0, 1), 2.5); var q = p
            q.handL = lerp(Vec3(-0.378, 1.632, -0.034), Vec3(0.009, 1.051, -0.527), sweep); q.thumbL = lerp(Vec3(0.3, 0, -1), Vec3(1, -0.2, 0), sweep); q.curlL = 0.05; q.elbowL = Vec3(-1, 0.1, 0.1)
            q.body += Vec3(lerp(0.18, -0.24, sweep), lerp(0.55, -0.38, sweep), 0); q.head.y -= q.body.y * 0.7; p = .mix(p, q, w, legs: 0)
        }
        if itemAge < 0.9, blow == nil {
            let w = smoothstep01(itemAge / 0.12) * (1 - smoothstep01((itemAge - 0.62) / 0.28)); var q = p
            q.handL = Vec3(-0.040, item == .stormVane || item == .tuningFork ? 1.43 : 1.24, -0.440); q.thumbL = Vec3(0.3, 1, -0.1); q.curlL = 0.7; q.elbowL = Vec3(-0.9, -0.4, 0); q.body.y -= 0.12; q.head.x += 0.06
            if item == .gardenShears { q.thumbL = Vec3(0.5, 0.3, -1); q.handL.z -= 0.053 * sin(clamp(itemAge / 0.3, 0, 1) * .pi) }
            p = .mix(p, q, w, legs: 0)
        }
        p.body += Vec3(-heave.value.z * -1, 0, -heave.value.x); p.head += Vec3(-heave.value.z * 0.7, 0, heave.value.x * 0.5); p.handL.z -= heave.value.z * 0.440; p.handL.x -= abs(heave.value.x) * 0.211
        if reaching < 1.6, blow == nil, let reach = motion?[.interact] {
            let was = p.trunk, w = smoothstep01(reaching / 0.15) * (1 - smoothstep01((reaching - 1.1) / 0.5)); p.wear(reach.pose(at: 0.25 + reaching), trunk: w * 0.6 * (1 - going), arm: w); p.staff = p.trunk.inverse.act(was.act(p.staff))
        }
        if gestureWeight > 0.02, let g = gesture {
            if g == .talk, let talk = motion?[.talk] {
                var q = p; q.wear(talk.pose(at: gestureAge).around(talk.mean), trunk: 1, arm: 1); q.staff = q.trunk.inverse.act(p.trunk.act(p.staff)); p = .mix(p, q, gestureWeight)
            } else { HeroMoves.apply(g, to: &p, gestureWeight, time: time, age: gestureAge) }
        }
        if let b = blow {
            let w = 1 - smoothstep01((b.t - 0.74) / 0.26); p = .mix(p, HeroMoves.pose(b.move, b.t, hit: b.hit, struck: b.struck, grounded: s.grounded), b.move == .flare || b.move == .slam ? 1 : w)
        }
        return p
    }

    /// 0 open ... 1 squeezed: quick push, slower refill.
    private var pumping: Float { let u = fmodf(pump, 1); return u < 0.35 ? smoothstep01(u / 0.35) : 1 - smoothstep01((u - 0.35) / 0.65) }

    private func walk(_ p: inout HeroPose, _ s: Situation, _ k: Float, _ speed: Float) {
        let step = Self.stepLength(speed, motion), reach = min(0.36, step * 0.42), stance = reach / step, cycle = gait * 0.5      // stance: share of the cycle a foot spends on the floor
        func foot(_ side: Float, _ phase: Float) -> HeroFoot {
            var f = side > 0 ? p.footR : p.footL; let u = phase - phase.rounded(.down)
            if u < stance {                                                                    // carried back at exactly the running speed
                let t = u / stance; f.at.z = lerp(-reach, reach, t); f.toe = lerp(0.32, 0, min(t * 3.4, 1)) * k - 0.80 * k * smoothstep01((t - 0.5) / 0.5)
            } else {                                                                           // heel kicks up behind, knee drives through
                let t = (u - stance) / (1 - stance), arc = sin(t * .pi)
                f.at.z = lerp(reach, -reach, smoothstep01(t)) + 0.30 * k * arc * (1 - t) - 0.08 * k * arc * t
                f.at.y = (0.060 + 0.250 * k) * sin(powf(t, 0.75) * .pi); f.toe = lerp(-0.80, 0.32, smoothstep01(t * 1.15 - 0.1)) * k - 0.55 * k * arc * (1 - t)
            }
            f.at.x = side * lerp(0.094, 0.058, k); f.out = 0.10 * (1 - k)                      // feet land closer to the middle when running
            return f
        }
        if let r = motion?.going(gait * 0.5, speed: speed, step: step) { follow(r, &p, k) } else {
        let m = going, breath = sin(time * 2.1), rest = 1 - m, swing = cos(cycle * 2 * .pi), bob = -cos((gait - stance) * 2 * .pi)
        p.footR = .mix(p.footR, foot(1, cycle), m); p.footL = .mix(p.footL, foot(-1, cycle + 0.5), m)
        p.hips = Vec3(swing * -0.019 * m, (bob * 0.034 - 0.060) * k * m - 0.012 * m * (1 - k) + (breath * 0.002 - 0.006) * rest, 0)
        p.turn = Vec3(-0.10 * k, swing * 0.16 * k, swing * -0.05 * k)
        p.body = Vec3(-0.17 * k + bob * 0.05 * k, -swing * 0.34 * k, lean + swing * 0.06 * k)
        p.head = Vec3(0.20 * k - bob * 0.06 * k + breath * 0.02 * rest, swing * 0.20 * k + lean * 0.9, -lean * 0.5 - swing * 0.03 * k)
        let fore = max(swing, 0), back = max(-swing, 0)
        p.handL = lerp(p.handL + Vec3(0, breath * 0.004, 0), Vec3(-0.329 + 0.106 * fore, 0.831 + 0.202 * fore + 0.035 * back, -0.096 - 0.290 * fore + 0.264 * back), k * m); p.thumbL = lerp(p.thumbL, Vec3(0.35, 0.55 * fore, -1), k * m); p.curlL = lerp(p.curlL, 0.8, k * m)
        p.handR = lerp(p.handR, Vec3(0.370, 1.024 + bob * 0.021, -0.263 + 0.079 * swing), k * m); p.staff = HeroPose.swing(p.staff, Vec3(0.16, 0.78, -0.60 - 0.04 * bob), k * m); p.grip = lerp(p.grip, 0.06, k * m); p.hook.x *= 1 - 0.6 * k
        }
        p.face = .effort * (0.22 * k * going); let m = going
        if s.grounded, slope.y > 0.5 {                                                         // soles follow the floor
            let f = simd_dot(slope, yawForward(s.yaw)), r = simd_dot(slope, yawRight(s.yaw)); var low: Float = 0
            for q in [\HeroPose.footR, \.footL] { let d = -(r * p[keyPath: q].at.x - f * p[keyPath: q].at.z) / slope.y; p[keyPath: q].at.y += d; p[keyPath: q].toe -= f; low = min(low, d) }
            p.hips.y += low * 0.75; p.body.x += f * -0.25
        }
        if calm > 1.2 { HeroMoves.idle(&p, calm - 1.2, time, smoothstep01((calm - 1.2) / 1.2)) }
        else if cues.action.target != nil, m < 0.9 {                                            // on guard
            var q = p; q.handR = Vec3(0.229, 0.989, -0.351); q.staff = Vec3(-0.30, 0.80, -0.52); q.hook = Vec3(0, -0.4, -1); q.grip = -0.070; q.onStaff = 1; q.gripL = -0.420; q.hips.y -= 0.072; q.body = Vec3(-0.14, 0.22, 0); q.head.y -= 0.22; q.head.x += 0.10; q.face = .angry * 0.6
            q.stand(right: Vec3(0.132, 0, 0.202), left: Vec3(-0.120, 0, -0.186)); p = .mix(p, q, 1 - m)
        }
        if s.skidding {
            p.turn = .zero; p.body = Vec3(0.38, 0.15, 0); p.head = Vec3(-0.22, 0, 0); p.handL = Vec3(-0.502, 1.156, -0.245); p.curlL = 0.1; p.handR = Vec3(0.449, 1.121, -0.281); p.staff = Vec3(0.35, 0.9, 0.15); p.hips = Vec3(0, -0.160, 0.112); p.face = .effort * 0.6 + .surprised * 0.4
            p.footR = HeroFoot(at: Vec3(0.108, 0, -0.372), toe: 0.32); p.footL = HeroFoot(at: Vec3(-0.120, 0, -0.078), toe: 0.12)
        }
    }

    /// Standing and going as recorded, with the staff in the right hand.
    private func follow(_ r: HeroPose, _ p: inout HeroPose, _ k: Float) {
        let m = going, w = k * m, rest = 1 - m, swing = cos(gait * .pi)
        if let idle = motion?[.idle] {
            p.wear(idle.pose(at: time).around(idle.mean), trunk: 1, arm: 1); p.hips.y -= 0.006
            if landing < 1, rest > 0.01, let land = motion?[.land] {                          // sinks into his knees and straightens up again
                let l = land.pose(at: 0.06 + landing), u = clamp(weight * weight, 0.1, 1) * (1 - smoothstep01((landing - 0.55) / 0.45)); p.wear(l, trunk: u, arm: u); p.face = .effort * (0.5 * u); p.handR = lerp(p.handR, Vec3(0.330, 1.080, -0.300), u)
            }
        }
        p.wear(r, trunk: m, arm: m, legs: m)
        p.body.z += lean * m; p.head.y += lean * 0.9 * m; p.head.z -= lean * 0.5 * m
        // The staff keeps its slant however far he leans, and only half of what his shoulders turn. When he sinks, his hand slides down on it.
        let steady = p.trunk.inverse * HeroSkeleton.turning(Vec3(-0.27 * w, (p.body.y + p.turn.y) * 0.5 * m, 0)), pin = HeroBind.shoulder, hold = Vec3(0.370, 1.024, -0.263 + 0.079 * swing)
        p.handR = lerp(p.handR, pin + simd_slerp(simd_quatf(ix: 0, iy: 0, iz: 0, r: 1), steady, 0.5).act(hold - pin), w); p.staff = steady.act(HeroPose.swing(p.staff, Vec3(0.16, 0.78, -0.60), w)); p.grip = lerp(p.grip + (p.hips.y + min(p.trunk.act(.up).y - 1, 0) * 0.35) * rest, 0.06, w); p.hook.x *= 1 - 0.6 * k
    }

    // MARK: Feet

    /// A foot that carries weight stays where it is until it lifts. Standing still, he takes a small step when his body has moved or turned too far away from it.
    private func plant(_ p: inout HeroPose, _ dt: Float, _ floor: ((Vec3) -> Float?)?) {
        let root = root, back = root.inverse, onFloor = now.mode == .ground && now.grounded && blow == nil, still = onFloor && going < 0.5 && !now.skidding && !fresh && !turntable
        let ahead = simd_dot(slope, yawForward(now.yaw)) / max(slope.y, 0.5), aside = simd_dot(slope, yawRight(now.yaw)) / max(slope.y, 0.5); var low: Float = 0
        for (i, path) in [\HeroPose.footR, \.footL].enumerated() {
            var f = p[keyPath: path], q = soles[i]; let s: Float = i == 0 ? 1 : -1, goal = root.point(Vec3(f.at.x, 0, f.at.z)); var at = goal, heading = now.yaw, up: Float = 0
            if still {
                if !q.holds { q.holds = true; q.spot = goal + q.off; q.yaw = now.yaw + q.turned; q.step = 1 }
                let away = (goal - q.spot).flat.length, twist = abs(wrapAngle(now.yaw - q.yaw))
                if q.step >= 1, away > 0.45 || (away > 0.10 || twist > 0.55) && soles[1 - i].step >= 1 { q.step = 0; q.from = q.spot; q.fromYaw = q.yaw }
                if q.step < 1 {
                    q.step = min(q.step + dt / 0.22, 1); let e = smoothstep01(q.step); q.spot = lerp(q.from, goal, e); q.yaw = q.fromYaw + wrapAngle(now.yaw - q.fromYaw) * e
                    up = sin(q.step * .pi) * min(0.025 + 0.18 * (goal - q.from).flat.length, 0.07)
                }
                at = q.spot; heading = q.yaw; q.off = (at - goal).flat; q.turned = wrapAngle(heading - now.yaw)
            } else {
                q.holds = false; q.step = 1; let k = exp(-20 * dt); q.off *= k; q.turned *= k; at = goal + q.off; heading = now.yaw + q.turned
            }
            let hurry = blow != nil && now.grounded && !fresh ? (at - q.was).flat.length / max(dt, 1e-3) : 0; q.was = at           // a foot thrown forward in a blow leaves the floor
            q.lift = damp(q.lift, min(max(hurry - 0.4, 0) * 0.02, 0.055), hurry > 0.4 ? 90 : 30, dt); up += q.lift
            let own = back.point(Vec3(at.x, goal.y, at.z)), moved = Vec2(own.x - f.at.x, own.z - f.at.z), k = onFloor && slope.y > 0.5 ? Float(1) : 0
            f.at.x = own.x; f.at.z = own.z; f.at.y += up - (aside * moved.x - ahead * moved.y) * k; f.out -= s * clamp(wrapAngle(heading - now.yaw), -0.9, 0.9)
            // The floor may be a stair, higher or lower than the slope he stands on.
            var rise: Float = 0
            if onFloor, let floor, let h = floor(at) { rise = clamp(h - (now.feet.y - (aside * own.x - ahead * own.z)), -0.32, 0.32); if abs(rise) < 0.006 { rise = 0 } }
            q.rise = damp(q.rise, rise, 24, dt); f.at.y += q.rise; low = min(low, q.rise); soles[i] = q; p[keyPath: path] = f
        }
        p.hips.y += low * 0.8
    }

    // MARK: Face

    /// Blinks, darting eyes, something to look at, and the mood of the moment.
    private func feel(_ dt: Float) {
        var want = FaceExpression.calm
        if let m = cues.mood { want = FaceExpression(m) }
        let strong = pose.face.strength; if strong > 0.02 { want = .mix(want, pose.face, smoothstep01(strong * 1.8)) }
        let quick = now.mode == .hurt || blow != nil; face = .mix(face, want, 1 - exp(-(quick ? 20 : 9) * dt))                      // a feeling takes about a third of a second to arrive
        if cues.speaking { var talk = want; talk.speak(time); face[.open] += (talk[.open] - face[.open]) * (1 - exp(-26 * dt)); for m in [FaceMove.purse, .teeth] { face[m] += (talk[m] - face[m]) * (1 - exp(-22 * dt)) } }
        blinkAt -= dt; if blinkAt < -0.15 { let r = abs(Noise.value(Vec3(time * 3.7, 5, 0))); blinkAt = r < 0.10 ? 0.12 : 1.2 + 5.5 * r }       // uneven, and now and then twice in a row
        if blinkAt < 0 { face[.blink] = max(face[.blink], sin(clamp(-blinkAt / 0.15, 0, 1) * .pi) * (1 - 0.35 * face[.squint])) }
        dartAt -= dt; if dartAt < 0 { dartAt = 0.5 + 1.8 * abs(Noise.value(Vec3(time * 5.1, 8, 0))); dart = Vec2(Noise.value(Vec3(time * 9, 1, 0)) * 0.07, Noise.value(Vec3(time * 9, 2, 0)) * 0.16) }
        var goal = Vec2.zero, sees = false
        if let g = cues.gaze, blow == nil, now.mode == .ground || now.mode == .air || now.mode == .ride {
            let d = simd_float4x4.rotY(-now.yaw).direction(g - now.feet - Vec3(0, 1.42, 0)), a = atan2(-d.x, -d.z); sees = abs(a) < 1.9
            goal = Vec2(clamp(a, -1.05, 1.05), clamp(atan2(d.y, d.flat.length), -0.5, 0.6))
        }
        watching = damp(watching, sees ? 1 : 0, 12, dt); if sees { gaze += (goal - gaze) * (1 - exp(-24 * dt)) }
        let aim = sees ? gaze : .zero; headTurn += (aim - headTurn) * (1 - exp(-6.5 * dt)); settling += (headTurn - settling) * (1 - exp(-3 * dt))
    }

    // MARK: Whole body

    private var root: simd_float4x4 {
        var spin: Float = 0, over: Float = 0
        if let b = blow { let t = clamp(b.t / 0.80, 0, 1), turn = HeroMoves.turns(b.move); spin = turn.round * 2 * .pi * (1 - powf(1 - t, 2.2)); over = -turn.over * 2 * .pi * smoothstep01(t) }
        let hops = time * 4.6 / .pi                                                            // every fourth victory hop is a pirouette
        if now.mode == .victory, now.grounded, Int(hops) % 4 == 3 { spin = 2 * .pi * smoothstep01(hops - hops.rounded(.down)) }
        let airStretch = now.mode == .air ? min(abs(now.velocity.y) * 0.004, 0.07) : now.mode == .dash ? 0.04 : 0, sy = clamp(1 + stretch.value.y + airStretch, 0.72, 1.25), sx = 1 / sqrt(sy)
        if flip < 1 { over -= 2 * .pi * (1 - (1 - flip) * (1 - flip)) }
        if let r = now.ride { return r.body * .scale(Vec3(sx, sy, sx)) }
        let middle = Vec3(0, Self.center, 0)
        return .translation(now.feet + Vec3(0, tilt * 0.12, 0)) * .rotY(now.yaw + spin) * .rotX(tilt) * .translation(middle) * (over == 0 ? .identity : .rotX(over)) * .translation(-middle) * .scale(Vec3(sx, sy, sx))
    }

    /// Everything that hangs or trails.
    private func follow(_ dt: Float) {
        let gust = 0.5 + 0.5 * Noise.value(Vec3(time * 0.6, 21.5, 0)), ruffle = min(now.velocity.length / 9, 1), clock = time * (3 + 9 * ruffle)
        skeleton.cloth(jointsCut, joints, sway: sway.value, late: late.value, dt: dt, settled: fresh || dressed) { i in (0.012 + 0.022 * gust + 0.045 * ruffle) * sin(clock + Float(i) * 1.7) }
        func hang(_ v: Vec3, _ most: Float) -> simd_float4x4 { let f = v.flat, l = f.length; return l < 1e-4 ? .identity : .rotation(clamp(l, 0, most), Vec3(-f.z, 0, f.x)) }
        let s = sway.value, l = late.value, lift = max(s.y, 0) * 0.8, breeze = Vec3(sin(time * 2.3), 0, cos(time * 1.7)) * 0.03 * gust
        skeleton.turn(.hairBack, about: HeroBind.hairBack, hang(Vec3(l.x * 0.5, 0, max(l.z * 0.6, -0.05) + lift) + breeze, 0.8))
        skeleton.turn(.hairFront, about: HeroBind.hairFront, hang(Vec3(l.x * 0.35, 0, clamp(l.z * 0.45, -0.25, 0.05)) + breeze, 0.4))
        skeleton.turn(.hairR, about: HeroBind.hairR, hang(Vec3(max(l.x * 0.7, -0.04) + lift * 0.6, 0, l.z * 0.7) + breeze, 0.8)); skeleton.turn(.hairL, about: HeroBind.side(HeroBind.hairR, -1), hang(Vec3(min(l.x * 0.7, 0.04) - lift * 0.6, 0, l.z * 0.7) + breeze, 0.8))
        skeleton.turn(.hatMid, about: HeroBind.hatMid, hang(-l * 0.35 + breeze, 0.5).transpose); skeleton[.hatTip] = skeleton[.hatMid]; skeleton.turn(.hatTip, about: HeroBind.hatTip, hang(-(l + (l - s)) * 0.55 + breeze * 2, 0.8).transpose)
        skeleton.turn(.satchel, about: HeroBind.satchel + Vec3(0, 0.04, 0), hang(Vec3(min(l.x * 0.5, 0) - 0.02, 0, l.z * 0.5), 0.5)); dressed = false
        lantern(dt); trailScarf(dt)
    }

    /// The flame burns upwards however the key is held, and lags behind when it is swung.
    private func lantern(_ dt: Float) {
        let staff = skeleton[.staff], pin = HeroBind.staff + HeroBind.flame, at = staff.point(pin), length: Float = 0.15
        if fresh || simd_distance(at, bob) > 1.5 { bob = at + Vec3(0, length, 0); bobOld = bob }
        let n = max(1, Int((dt * 180).rounded(.up))), h = dt / Float(n), keep = exp(-9 * h)
        for _ in 0..<n { let v = (bob - bobOld) * keep; bobOld = bob; bob += v + Vec3(0, 60, 0) * (h * h); bob = at + (bob - at).unit * length }
        let up = (bob - at).unit; var front = staff.direction(Vec3(0, 0, -1)); front -= up * simd_dot(front, up); if front.length < 0.05 { front = staff.direction(Vec3(0, 1, 0)); front -= up * simd_dot(front, up) }
        let lick = 0.09 * sin(time * 9.1) + 0.06 * sin(time * 21.7 + 1)
        skeleton[.lantern] = .translation(at) * HeroSkeleton.frame(.up, Vec3(0, 0, -1), to: up, front) * .scale(Vec3(1 - lick * 0.4, 1 + lick, 1 - lick * 0.4)) * .translation(-pin)
    }

    private func trailScarf(_ dt: Float) {
        let chest = skeleton[.chest], anchor = chest.point(HeroBind.scarf), back = chest.direction(Vec3(0, 0, 1)).unit, from = scarf[0], links = HeroJoint.scarfLinks
        if fresh || (anchor - from).length > 3 {
            for i in scarf.indices { scarf[i] = anchor + (back * 0.6 - Vec3(0, 0.8, 0)) * (Float(i) * Self.link) }
            scarfOld = scarf; clock = 0
        }
        let h: Float = 1 / 120; clock += dt; let steps = Int(clock / h + 1e-3); clock = max(0, clock - Float(steps) * h)
        let flow = min(now.velocity.length, 12), side = simd_cross(.up, back).unit, length = Self.link, waist = skeleton[.spine].point(HeroBind.spine), cape = jointsCut == .poncho, arm = skeleton[HeroJoint.arm(-1, 2)], other = skeleton[HeroJoint.arm(1, 2)], thigh = (skeleton[.thighR], skeleton[.thighL])
        // Head, neck, trunk, both arms and both thighs, each a round-ended bar.
        let body: [(Vec3, Vec3, Float)] = [(skeleton[.head].point(HeroBind.skull + Vec3(0, 0.02, 0.01)), skeleton[.head].point(HeroBind.skull + Vec3(0, -0.04, 0.02)), 0.128), (waist, chest.point(Vec3(0, 1.17, 0.02)), cape ? 0.185 : 0.140), (skeleton[.hips].point(HeroBind.hips), waist, cape ? 0.185 : jointsCut == .jacket ? 0.150 : 0.165),
            (arm.point(HeroBind.side(HeroBind.shoulder, -1)), arm.point(HeroBind.elbow(-1)), cape ? 0.085 : 0.062), (other.point(HeroBind.shoulder), other.point(HeroBind.elbow(1)), cape ? 0.085 : 0.062), (thigh.0.point(HeroBind.hip), thigh.0.point(HeroBind.knee), 0.100), (thigh.1.point(HeroBind.side(HeroBind.hip, -1)), thigh.1.point(HeroBind.side(HeroBind.knee, -1)), 0.100)]
        let gust = 0.55 + 0.45 * Noise.value(Vec3(time * 0.6, 21.5, 0)), away = back.flat.unit
        let breeze = away * (3.2 + 3.4 * gust + (now.mode == .wall ? 16 : 0)) + Vec3(1.5, 0.4, 0.7) * gust                    // light enough to float a little even when he stands still
        for k in 0..<max(steps, 0) {
            scarf[0] = lerp(from, anchor, Float(k + 1) / Float(steps)); scarfOld[0] = scarf[0]
            for i in 1..<scarf.count {
                let d = scarf[i] - scarfOld[i], v = d / (1 + (3.5 + 0.7 * d.length / h) * h)   // air drag grows with speed, so it streams
                let u = Float(i) / Float(links), wave = time * (4.2 + flow * 1.05) - u * 6.5, loose = 0.35 + 0.65 * u
                let push = side * (sin(wave * 0.83 + 1) * (2.6 + flow * 2.5) * loose) + Vec3(0, -6.5 + cos(wave) * flow * 4 * loose, 0) + away * (cos(wave) * 4 * loose) + breeze * loose
                scarfOld[i] = scarf[i]; scarf[i] += v + push * (h * h)
            }
            for _ in 0..<7 {
                scarf[1] += (scarf[0] + (back - Vec3(0, 0.25, 0)) * length - scarf[1]) * 0.10    // leaves the knot pointing backwards
                for i in 1..<scarf.count {
                    let d = scarf[i] - scarf[i - 1], l = max(d.length, 1e-5), fix = d * ((l - length) / l)
                    if i == 1 { scarf[1] -= fix } else { scarf[i - 1] += fix * 0.5; scarf[i] -= fix * 0.5 }
                }
            }
            for i in 1..<scarf.count {                                                         // stay out of the body, the hair and the ground
                for (a, b, r) in body {
                    let n = b - a, t = clamp(simd_dot(scarf[i] - a, n) / max(simd_length_squared(n), 1e-6), 0, 1), q = scarf[i] - a - n * t, l = q.length, from = i == 1 ? r * 0.8 : r; if l < from { scarf[i] += (l > 1e-3 ? (q / l + away * 0.25).unit : away) * (from - l) }
                }
                if now.grounded { scarf[i].y = max(scarf[i].y, now.feet.y + 0.035) }
            }
            for i in 1..<scarf.count {                                                         // cloth never stretches, even on a dash
                let d = scarf[i] - scarf[i - 1], l = d.length; if l > length * 1.12 { scarf[i] = scarf[i - 1] + d * (length * 1.12 / l) }
            }
        }
        if steps == 0 { let d = anchor - scarf[0]; scarf[0] = anchor; scarfOld[0] = anchor; scarf[1] += d * 0.5 }
        var x = chest.direction(Vec3(1, 0, 0)).unit
        for i in 0..<links {
            let d = scarf[i + 1] - scarf[i], z = d.length > 1e-5 ? d.unit : back, across = x - z * simd_dot(x, z); if across.length > 1e-3 { x = across.unit }
            let u = Float(i) / Float(links - 1), y = simd_cross(z, x), twist = sin(time * (1.7 + 0.25 * flow) - u * 4) * 0.5 * u, a = x * cos(twist) + y * sin(twist)
            skeleton[HeroJoint.scarfStart + i] = simd_float4x4(columns: (Vec4(a, 0), Vec4(simd_cross(z, a), 0), Vec4(z, 0), Vec4(scarf[i], 1))) * .translation(-(HeroBind.scarf + Vec3(0, 0, Float(i) * Self.link)))
        }
    }

    // MARK: Output

    /// `near` asks for the finest version whatever the distance.
    func emit(into scene: inout FrameScene, opacity: Float, near: Bool = false) {
        let warm = now.charge, flare: Float = cues.action.move == .flare ? smoothstep01(cues.action.phase / 0.42) * (1 - smoothstep01((cues.action.phase - 0.6) / 0.4)) : 0, ready = smoothstep01((cues.action.kindle - 0.98) / 0.02) * (0.35 + 0.15 * sin(time * 6))
        let far = simd_distance(scene.camera.position, now.feet + Vec3(0, 1.0, 0)) * tan(scene.camera.fovY / 2), mesh: SkinnedMeshID = near || far < 2.3 ? .hero : far < 8 ? .heroMid : .heroFar
        for (m, key) in [(mesh, Key.body), (mesh == .hero ? .heroFace : .heroFaceMid, Key.face)] where key == Key.body || mesh != .heroFar {
            scene.skinned.append(SkinnedInstance(mesh: m, bones: skeleton.bones, key: key, tint: Vec4(1, 1, 1, opacity), flash: flash * flash, glow: 0.10 * trail + 0.22 * warm * warm + 0.5 * flare, expression: face))
        }
        let left = skeleton[.handL]; func held(_ m: MeshID, _ t: simd_float4x4, _ key: UInt64) { scene.instances.append(RenderInstance(mesh: m, transform: t, key: key, tint: Vec4(1, 1, 1, opacity))) }
        if bellows > 0.03 {                                                                    // level with the ground whatever the arm does; the paddles close on every squeeze
            let squeeze = pumping, at = left.point(HeroBind.grip(-1))
            held(.bellows, .translation(at) * .rotY(now.yaw) * .rotX(now.hovering ? -1.3 : 0.06) * .scale(Vec3(1 + 0.08 * squeeze, 1.25 - 0.75 * squeeze, 1 + 0.04 * squeeze) * (0.86 * bellows)), Key.bellows)
        }
        if itemAge < 0.9, let item {
            let size = smoothstep01(itemAge / 0.12) * (1 - smoothstep01((itemAge - 0.66) / 0.24))
            if size > 0.02 { held(WorldObject.mesh(of: item), .translation(left.point(HeroBind.grip(-1)) + Vec3(0, 0.05, 0)) * .rotY(now.yaw) * .scale(0.7 * size), Key.item) }
        }
        let flicker = 1 + 0.07 * sin(time * 11.3) + 0.05 * sin(time * 23.9 + 1)
        scene.lights.append(PointLight(position: flame, radius: 6.5 + 3 * warm + 4 * flare, color: HeroPalette.light(cues.outfit.flame) * (flicker * (1 + 0.9 * warm + ready + 3 * flare))))
    }
}
