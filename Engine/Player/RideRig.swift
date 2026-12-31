import Foundation
import simd

/// Everything the rider's pose and the ride's moving parts are made from.
struct RideStance {
    var kind: RideKind, frame: simd_float4x4            // ride space to world
    var steer: Float = 0, wheel: Float = 0, crank: Float = 0, lean: Float = 0, turning: Float = 0
    var pace: Float = 0, boost: Float = 0, charge: Float = 0, sail: Float = 1, air: Float = 0, rough: Float = 0       // pace 1 = cruising
    var settled: Float = 1                              // 0...1 while getting on
    var swing: Float = -1, wobble: Float = 0, braking = false, pushing = false, gliding = false, time: Float = 0

    init(_ kind: RideKind, frame: simd_float4x4) { self.kind = kind; self.frame = frame }
    init(_ m: Mount, _ p: Player) {
        kind = m.kind; frame = m.frame(p); steer = m.steer; wheel = m.wheel; crank = m.crank; lean = m.lean; turning = m.turning
        pace = p.velocity.flat.length / m.feel.cruise; boost = smoothstep01(m.boosting / 0.3); charge = m.chargeLevel; sail = m.sail; air = p.grounded ? 0 : smoothstep01(m.airTime / 0.2)
        settled = smoothstep01(m.age / 0.28); swing = m.swing < 0 ? -1 : m.swing / 0.42; wobble = m.wobble; braking = m.braking; pushing = m.throttle > 0.1; gliding = m.gliding; time = m.age
        rough = m.kind == .hoverboard || !p.grounded ? 0 : min(pace, 1.3) * ([.earth, .grass, .boards].contains(m.surface) ? 1 : 0.4)
    }

    // MARK: Rider

    /// Which way the rider's chest faces against the ride: sideways on the board, straight ahead on the others.
    var facing: Float { kind == .hoverboard ? -1.18 : 0 }
    /// Hero space in the world, before squash and stretch.
    var body: simd_float4x4 {
        let hop = sin(settled * .pi) * 0.28
        switch kind {
        case .hoverboard: return frame * .translation(Vec3(0, RideShape.hover + 0.045 + hop, 0)) * .rotY(facing)
        default: return frame * .translation(Vec3(0, hop, 0))
        }
    }

    /// Seat, soles and hands are on the ride; the rest follows from what it does.
    var pose: HeroPose {
        var p = HeroPose(); let fast = min(pace, 1.4), shake = rough * 0.006 * sin(time * 37)
        p.reins = Vec2(1, 1); p.stow = 1; p.curlL = 1
        (p.stowAt, p.stowUp) = RideShape.staff(kind)
        func seat(_ at: Vec3, _ up: Float) { p.hips = at - HeroBind.hips + Vec3(0, up, 0) }
        switch kind {
        case .bike:
            // Low and leaning on the bars; out of the saddle in the air and over rough ground.
            let up = max(air, boost * 0.5), rock = pushing && air < 0.5 ? sin(crank) * 0.03 * (0.6 + boost) : 0
            seat(RideShape.saddle + Vec3(rock * 0.5, shake, -0.06 * up), 0.095 + 0.12 * up)
            p.turn = Vec3(-0.30, 0, rock); p.body = Vec3(-0.38 - 0.10 * boost + 0.18 * (braking ? 1 : 0), 0, -rock - lean * 0.25); p.head = Vec3(0.54 + 0.10 * boost, turning * 0.18, lean * 0.45)
            for s in [Float(1), -1] {
                let a = crank + (s > 0 ? 0 : .pi), pedal = RideShape.crank + Vec3(s * RideShape.pedalOut, cos(a) * RideShape.crankArm + 0.012, sin(a) * RideShape.crankArm)
                let foot = HeroFoot(at: pedal + Vec3(s * 0.006, 0, 0.035), toe: -0.14 - 0.16 * sin(a), out: 0.04); if s > 0 { p.footR = foot } else { p.footL = foot }
            }
            let bar = simd_float4x4.translation(RideShape.head) * .rotY(steer) * .translation(-RideShape.head)
            p.reinR = bar.point(RideShape.grip); p.reinL = bar.point(RideShape.grip * Vec3(-1, 1, 1))
            p.thumbR = bar.direction(Vec3(-1, 0.05, -0.15)); p.thumbL = bar.direction(Vec3(1, 0.05, -0.15))
            p.elbowR = Vec3(0.9, -0.35, 0.35); p.elbowL = Vec3(-0.9, -0.35, 0.35)
        case .hoverboard:
            // Side on, knees soft, the staff low in the back hand like a rope walker's pole.
            let turn = simd_float4x4.rotY(-facing), low = 0.075 + 0.02 * fast + 0.11 * charge - 0.03 * air, carve = turning * 0.5
            func sole(_ q: Vec3) -> Vec3 { turn.point(q) }
            p.footL = HeroFoot(at: sole(RideShape.stance.front), toe: 0, out: 0.05); p.footR = HeroFoot(at: sole(RideShape.stance.back), toe: 0, out: -0.05)
            p.hips = Vec3(0, -low * 1.6, 0.048 + carve * 0.080); p.turn = Vec3(-0.10, 0.20, 0); p.body = Vec3(-0.24 - 0.10 * charge - carve * 0.20, 0.42, -0.10 * fast + 0.05 * boost); p.head = Vec3(0.16, 0.52, 0)
            p.reins = .zero; p.stow = 0
            p.handR = Vec3(0.466, 1.051 + 0.211 * air + 0.035 * sin(time * 2.2), -0.078); p.staff = Vec3(0.86, 0.36 + 0.25 * charge, 0.18); p.hook = Vec3(0, -1, 0.2); p.grip = -0.280; p.elbowR = Vec3(0.6, -0.8, 0.3)
            p.handL = Vec3(-0.510, 1.121 + 0.176 * air - carve * 0.176 + 0.035 * sin(time * 2.6), -0.131); p.thumbL = Vec3(0.2, 0.3, -1); p.curlL = 0.15; p.elbowL = Vec3(-0.6, -0.8, 0.3)
        case .skiff:
            // On the bench, one hand on the tiller, one on the sheet, leaning out against the wind.
            seat(RideShape.bench + Vec3(0.045 * sail, shake, 0), 0.100)
            p.turn = Vec3(0.10, 0, 0); p.body = Vec3(0.10 + 0.10 * boost + (gliding ? 0.10 : 0), 0.10, -sail * 0.16 - lean * 0.6); p.head = Vec3(0.02, -0.08 + turning * 0.25, sail * 0.10 + lean * 0.5)
            p.footR = HeroFoot(at: RideShape.footrest, toe: 0.42, out: 0.06); p.footL = HeroFoot(at: RideShape.footrest * Vec3(-1, 1, 1), toe: 0.42, out: 0.06)
            p.reinR = RideShape.tiller + Vec3(-steer * 0.20, 0, 0); p.thumbR = Vec3(0.1, 0.35, -1)
            p.reinL = RideShape.sheet + Vec3(0, 0.03 * boost, 0.05 * boost); p.thumbL = Vec3(0.2, 0.9, -0.4)
        case .sled:
            // Standing on the runners' tails, weight thrown into the curve.
            let deep = 0.06 + 0.05 * fast + 0.05 * boost - 0.03 * air
            p.footR = HeroFoot(at: RideShape.sledFoot, toe: 0, out: 0.03); p.footL = HeroFoot(at: RideShape.sledFoot * Vec3(-1, 1, 1), toe: 0, out: 0.03)
            if air < 0.4, abs(turning) > 0.9 { if turning > 0 { p.footL.at += Vec3(-0.10, 0.03, 0.02) } else { p.footR.at += Vec3(0.10, 0.03, 0.02) } }
            p.hips = Vec3(-turning * 0.07, RideShape.sledFoot.y - deep * 1.5, RideShape.sledFoot.z + 0.085 + shake)
            p.turn = Vec3(-0.18, 0, turning * 0.05); p.body = Vec3(-0.36 - 0.08 * boost, 0, -turning * 0.02 + lean * 0.3); p.head = Vec3(0.44, turning * 0.18, -lean * 0.3)
            p.reinR = RideShape.hoop; p.reinL = RideShape.hoop * Vec3(-1, 1, 1); p.thumbR = Vec3(-1, 0.1, -0.2); p.thumbL = Vec3(1, 0.1, -0.2)
            p.elbowR = Vec3(0.9, -0.5, 0.3); p.elbowL = Vec3(-0.9, -0.5, 0.3)
        }
        if air > 0.05, kind != .skiff { p.face = (.surprised * 0.4 + .happy * 0.5) * air }
        if boost > 0.1 { p.face = .mix(p.face, .grin, boost) }
        if wobble > 0.05 { let w = min(wobble * 2, 1); p.body.z += sin(time * 24) * 0.12 * w; p.head.z -= sin(time * 24) * 0.14 * w; p.face = .afraid * w }
        if swing >= 0 {                                                    // one hand lets go and sweeps the staff past the ride
            let w = smoothstep01(swing / 0.16) * (1 - smoothstep01((swing - 0.72) / 0.28)), u = 1 - powf(1 - clamp((swing - 0.12) / 0.5, 0, 1), 2.4), a = lerp(-1.75, 1.15, u) - facing * 0.45
            var q = p; q.reins.x = 0; q.stow = 0
            q.body.x *= 0.35; q.head.x *= 0.4
            q.staff = (yawForward(a) + Vec3(0, lerp(0.65, 0.28, u), 0)).unit; q.hook = Vec3(0, -1, 0); q.grip = -0.420
            q.handR = Vec3(0.150, 1.120, 0) + yawForward(a * 0.55 - 0.15) * 0.42; q.elbowR = Vec3(0.8, -0.2, 0.3); q.body.y += lerp(-0.35, 0.40, u); q.face = .effort
            p = .mix(p, q, w, legs: 0); p.reins.x = 1 - w; p.stow = min(p.stow, 1 - w)
        }
        return p
    }
}

/// Draws the four rides with their moving parts.
enum RideLook {
    static func emit(_ kind: RideKind, _ frame: simd_float4x4, key: UInt64, into scene: inout FrameScene, glow: Float = 0, opacity: Float = 1) {
        var s = RideStance(kind, frame: frame); s.time = scene.time; emit(s, key: key, into: &scene, glow: glow, opacity: opacity)
    }
    static func emit(_ s: RideStance, key: UInt64, into scene: inout FrameScene, glow: Float = 0, opacity: Float = 1) {
        let f = s.frame, grow = lerp(0.35, 1, smoothstep01(s.settled * 1.4)), base = f * .scale(grow)
        func put(_ m: MeshID, _ t: simd_float4x4, _ k: UInt64, _ g: Float = 0) {
            scene.instances.append(RenderInstance(mesh: m, transform: base * t, key: key + k, tint: Vec4(1, 1, 1, opacity), glow: glow + g + (1 - s.settled) * 0.8))
        }
        let t = s.time
        switch s.kind {
        case .bike:
            put(.rideBike, .identity, 0)
            let bar = simd_float4x4.translation(RideShape.head) * .rotY(s.steer)
            put(.rideBikeBar, bar, 1)
            put(.rideWheel, bar * .translation(RideShape.frontHub - RideShape.head) * .rotX(-s.wheel), 2); put(.rideWheel, .translation(RideShape.rearHub) * .rotX(-s.wheel + 0.3), 3)
            put(.rideCrank, .translation(RideShape.crank) * .rotX(s.crank), 4)
            for (k, side) in [(UInt64(5), Float(1)), (6, -1)] {
                let a = s.crank + (side > 0 ? 0 : .pi)
                put(.ridePedal, .translation(RideShape.crank + Vec3(side * RideShape.pedalOut, cos(a) * RideShape.crankArm, sin(a) * RideShape.crankArm)) * .rotX(-0.14 - 0.16 * sin(a)), k)
            }
            let lamp = (base * bar).point(Vec3(0, 0.05, -0.24)), ahead = f.direction(Vec3(0, 0, -1))
            scene.lights.append(PointLight(position: lamp + ahead * 1.6, radius: 7.5, color: Vec3(3.6, 2.3, 1.0) * grow))
            scene.sprite(.soft, at: lamp, size: 0.20, color: Vec3(2.6, 1.7, 0.7), alpha: 0.55 * opacity)
        case .hoverboard:
            let breathe = 0.012 * sin(t * 2.6), lift = simd_float4x4.translation(Vec3(0, RideShape.hover + breathe, 0))
            put(.rideBoard, lift, 0, 0.25 * s.charge + 0.35 * s.boost)
            for (k, side) in [(UInt64(1), Float(1)), (2, -1)] {
                put(.rideVane, lift * .scale(Vec3(side, 1, 1)) * .translation(RideShape.vane) * .rotY(side * s.steer * 1.2 - s.boost * 0.4) * .rotZ(0.10 * sin(t * 3.1 + side) + 0.35 * s.charge), k)
            }
            // The cushion of light: three warm pools under the deck and a faint skirt that spreads on the ground.
            let hum = 1 + 0.12 * sin(t * 19) + s.charge * 1.4 + s.boost * 0.9
            for z in [Float(-0.30), 0, 0.30] { scene.sprite(.soft, at: base.point(Vec3(0, 0.23, z)), size: 0.22 + 0.05 * s.charge, color: Vec3(2.4, 1.35, 0.5) * hum, alpha: 0.30 * opacity) }
            if s.air < 0.5 { for z in [Float(-0.34), 0.10, 0.42] { scene.sprite(.soft, at: base.point(Vec3(0.05 * sin(t * 7 + z * 9), 0.05, z)), size: 0.34, color: Vec3(1.2, 0.8, 0.4) * hum, alpha: 0.16 * opacity) } }
            scene.lights.append(PointLight(position: base.point(Vec3(0, 0.16, 0)), radius: 4.5 + s.charge * 2, color: Vec3(2.6, 1.6, 0.7) * hum * grow))
        case .skiff:
            put(.rideSkiff, .identity, 0)
            put(.rideSkiffWheel, .translation(RideShape.bowHub) * .rotY(s.steer) * .rotX(-s.wheel), 1)
            for (k, side) in [(UInt64(2), Float(1)), (3, -1)] { put(.rideSkiffWheel, .translation(RideShape.sternHub * Vec3(side, 1, 1)) * .rotX(-s.wheel + side), k) }
            let out = abs(s.sail), side: Float = s.sail < 0 ? -1 : 1, luff = (1 - min(s.pace, 1)) * 0.06 * sin(t * 9) + 0.02 * sin(t * 23) * min(s.pace, 1)
            put(side > 0 ? .rideSailR : .rideSailL, .translation(RideShape.mast) * .rotY(s.sail * lerp(0.14, 0.42, min(s.pace, 1)) + luff) * .scale(Vec3(max(out, 0.12) * lerp(0.55, 1.15, min(s.pace, 1)) * (1 + 0.25 * s.boost), 1, 1)), side > 0 ? 4 : 5)
        case .sled:
            put(.rideSled, .identity, 0)
            scene.lights.append(PointLight(position: base.point(Vec3(0, 0.45, -0.55)), radius: 5, color: Vec3(1.1, 1.7, 2.3) * grow))
        }
    }
}
