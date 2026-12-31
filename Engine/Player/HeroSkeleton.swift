import Foundation
import simd

/// Turns a pose into bones: a bending trunk, collar bones that go with the arms, legs and arms that reach, fingers that close round what they hold.
/// Everything is a "move" from the bind pose, so results go straight to the renderer.
struct HeroSkeleton {
    /// Half the thickness of the staff and of every handle he takes hold of.
    static let handle: Float = 0.0165
    private(set) var bones = [simd_float4x4](repeating: .identity, count: HeroJoint.count)
    /// How far each flap of cloth is pushed out by the limbs under it.
    private var pushed = [Float](repeating: 0, count: HeroJoint.skirtSides * 2)
    subscript(_ j: HeroJoint) -> simd_float4x4 { get { bones[j.rawValue] } set { bones[j.rawValue] = newValue } }
    subscript(_ j: Int) -> simd_float4x4 { get { bones[j] } set { bones[j] = newValue } }

    static func about(_ p: Vec3, _ r: simd_float4x4) -> simd_float4x4 { .translation(p) * r * .translation(-p) }
    static func euler(_ a: Vec3) -> simd_float4x4 { .rotY(a.y) * .rotX(a.x) * .rotZ(a.z) }
    /// (pitch, yaw, roll) of a turn, the inverse of `turning`.
    static func angles(_ q: simd_quatf) -> Vec3 { let x = q.act(Vec3(1, 0, 0)), y = q.act(.up), z = q.act(Vec3(0, 0, 1)); return Vec3(asinf(clamp(-z.y, -1, 1)), atan2(z.x, z.z), atan2(x.y, y.y)) }
    static func turning(_ a: Vec3) -> simd_quatf { simd_quatf(angle: a.y, axis: .up) * simd_quatf(angle: a.x, axis: Vec3(1, 0, 0)) * simd_quatf(angle: a.z, axis: Vec3(0, 0, 1)) }
    /// Rotation that takes the frame (a, b) to (c, d); each pair is along and across.
    static func frame(_ a: Vec3, _ b: Vec3, to c: Vec3, _ d: Vec3) -> simd_float4x4 {
        func basis(_ x: Vec3, _ y: Vec3) -> simd_float4x4 { let u = x.unit, w = simd_cross(u, y).unit, v = simd_cross(w, u); return simd_float4x4(columns: (Vec4(u, 0), Vec4(v, 0), Vec4(w, 0), Vec4(0, 0, 0, 1))) }
        return basis(c, d) * basis(a, b).transpose
    }
    /// Halfway (or `t` of the way) between two turns; sizes are blended too.
    static func between(_ a: simd_float4x4, _ b: simd_float4x4, _ t: Float = 0.5) -> simd_float4x4 {
        func split(_ m: simd_float4x4) -> (simd_quatf, Vec3) { let x = m.columns.0.xyz, y = m.columns.1.xyz, z = m.columns.2.xyz, s = Vec3(x.length, y.length, z.length); return (simd_quatf(simd_float3x3(x / s.x, y / s.y, z / s.z)), s) }
        let (p, s) = split(a), (q, r) = split(b); return simd_float4x4(simd_slerp(p, q, t)) * .scale(lerp(s, r, t))
    }
    /// Middle and end of a two-part limb that reaches for `goal`, bending towards `pole`.
    static func reach(_ a: Vec3, _ goal: Vec3, _ l1: Float, _ l2: Float, _ pole: Vec3, give: Float = 1) -> (mid: Vec3, end: Vec3, out: Vec3) {
        var to = goal - a, d = max(to.length, 1e-4); let most = (l1 + l2) * 0.998, stretch = clamp(d / most, 1, give); to /= d; d = clamp(d, abs(l1 - l2) * 1.02 + 0.05, most * stretch)
        let s1 = l1 * stretch, s2 = l2 * stretch, x = clamp((s1 * s1 - s2 * s2 + d * d) / (2 * d), -s1, s1), h = sqrt(max(s1 * s1 - x * x, 0))
        var out = pole - to * simd_dot(pole, to); out = out.length > 1e-3 ? out.unit : simd_cross(to, Vec3(1, 0, 0)).unit
        return (a + to * x + out * h, a + to * d, out)
    }

    /// How a bend of the trunk is shared out: the lowest and the topmost joint of the spine (the middle one takes the rest), and the neck's part in turning the head.
    static let share = (low: Vec3(0.34, 0.22, 0.34), high: Vec3(0.30, 0.42, 0.30), neck: Float(0.42))

    /// `root` places hero space in the world; `eyes` is (up, left) in radians.
    mutating func solve(_ p: HeroPose, root: simd_float4x4, eyes: Vec2, breath: Float) {
        let hips = root * .translation(p.hips) * Self.about(HeroBind.hips, Self.euler(p.turn))
        let spine = hips * Self.about(HeroBind.spine, Self.euler(p.body * Self.share.low + p.low)), ribs = spine * Self.about(HeroBind.ribs, Self.euler(p.body * (1 - Self.share.low - Self.share.high) - p.low - p.high))
        let chest = ribs * Self.about(HeroBind.chest, Self.euler(p.body * Self.share.high + p.high) * .scale(Vec3(1 + breath * 0.007, 1, 1 + breath * 0.018)))
        let neck = chest * Self.about(HeroBind.neck, .scale(Vec3(1 - breath * 0.007, 1, 1 - breath * 0.018)) * Self.euler(p.head * Self.share.neck + p.nod)), head = neck * Self.about(HeroBind.head, Self.euler(p.head * (1 - Self.share.neck) - p.nod))
        self[.hips] = hips; self[.spine] = spine; self[.ribs] = ribs; self[.chest] = chest; self[.neck] = neck; self[.head] = head
        self[.jaw] = head * Self.about(HeroBind.jaw, .rotX(-0.24 * p.face[.open]))
        for (s, j) in [(Float(1), HeroJoint.eyeR), (-1, .eyeL)] { self[j] = head * Self.about(HeroBind.side(HeroBind.eye, s), .rotY(eyes.y) * .rotX(eyes.x)) }
        for (s, f) in [(Float(1), p.footR), (-1, p.footL)] { leg(s, f, p.kneel, hips, root) }
        arms(p, chest, breath, p.reins == .zero && p.stow == 0 ? nil : chest.inverse * root)
        for j in [HeroJoint.hatMid, .hatTip, .hairBack, .hairR, .hairL, .hairFront] { self[j] = head }
        self[.satchel] = hips
    }

    /// The ankle over a sole that rolls over its ball or its heel.
    static func ankle(_ f: HeroFoot) -> Vec3 {
        let pivot = Vec3(0, 0, f.toe < 0 ? HeroBind.toes.z - HeroBind.ankle.z : 0.045); return pivot + simd_float4x4.rotX(f.toe).direction(Vec3(0, HeroBind.ankle.y, 0) - pivot)
    }
    /// Where the knee of a leg points by itself, in hero space.
    static func fore(_ s: Float, _ f: HeroFoot) -> Vec3 {
        let rise = clamp((f.toe - 0.7) * 1.6, 0, 1.5)                                          // lying down with the toes up, knees point up as well
        return (simd_float4x4.rotY(-s * f.out).direction(Vec3(0, sin(rise), -cos(rise))) + Vec3(s * 0.12, f.at.y * 0.4 * cos(rise), 0)).unit
    }
    private mutating func leg(_ s: Float, _ f: HeroFoot, _ kneel: Float, _ hips: simd_float4x4, _ root: simd_float4x4) {
        let turn = root * .rotY(-s * f.out), flat = turn * .rotX(f.toe), ankle = root.point(f.at) + turn.direction(Self.ankle(f))
        let b0 = HeroBind.side(HeroBind.hip, s), b1 = HeroBind.side(HeroBind.knee, s), b2 = HeroBind.side(HeroBind.ankle, s), hip = hips.point(b0), size = simd_length(root.columns.1.xyz)
        var fore = root.direction(Self.fore(s, f)).unit; if abs(f.bow) > 1e-3 { fore = simd_quatf(angle: f.bow, axis: (ankle - hip).unit).act(fore) }
        let r = Self.reach(hip, ankle, HeroBind.thigh * size, HeroBind.shin * size, fore, give: 1.05)
        // Thigh and shin bend in one plane. Asking each for its own would turn the shin round once the heel kicks up higher than the knee.
        let across = simd_cross(fore, r.end - hip)
        func bone(_ from: Vec3, _ to: Vec3, _ a: Vec3, _ b: Vec3) -> simd_float4x4 {
            Self.frame(b - a, Vec3(1, 0, 0), to: to - from, across.length > 1e-4 ? -across : root.direction(Vec3(1, 0, 0))) * .scale(simd_distance(from, to) / simd_distance(a, b) * 0.5 + 0.5 * size)
        }
        func put(_ part: Int, _ at: Vec3, _ m: simd_float4x4, _ b: Vec3) { bones[HeroJoint.leg(s, part)] = .translation(at) * m * .translation(-b) }
        let thigh = bone(hip, r.mid, b0, b1), shin = bone(r.mid, r.end, b1, b2); var seat = hips; seat.columns.3 = Vec4(0, 0, 0, 1); var sole = flat; sole.columns.3 = Vec4(0, 0, 0, 1)
        put(0, hip, Self.between(seat, thigh), b0); put(1, hip, thigh, b0); put(2, r.mid, Self.between(thigh, shin), b1); put(3, r.mid, shin, b1); put(4, r.end, sole, b2)
        bones[HeroJoint.leg(s, 5)] = bones[HeroJoint.leg(s, 4)] * Self.about(HeroBind.side(HeroBind.toes, s), .rotX(clamp(-f.toe, 0, 0.95) * (kneel > 0.5 && f.toe < -0.8 ? 1.15 : 1)))
    }

    // MARK: Arms

    /// Arms are worked out where the chest is in the bind pose, then carried along with it.
    /// `outside` leads from hero space to there while the hands hold on to a ride.
    private mutating func arms(_ plain: HeroPose, _ chest: simd_float4x4, _ breath: Float, _ outside: simd_float4x4?) {
        var p = plain, thumbR = p.staff.unit
        if let o = outside {
            p.handR = lerp(p.handR, o.point(p.reinR), p.reins.x); p.handL = lerp(p.handL, o.point(p.reinL), p.reins.y); p.thumbL = HeroPose.swing(p.thumbL, o.direction(p.thumbL), p.reins.y)
            thumbR = HeroPose.swing(thumbR, o.direction(p.thumbR), p.reins.x)
        }
        let up = p.staff.unit; var hook = p.hook - up * simd_dot(p.hook, up); hook = hook.length > 0.05 ? hook.unit : (Vec3(0, 0, -1) - up * -up.z).unit
        let turn = Self.frame(.up, Vec3(0, 0, -1), to: up, hook), right = hand(1, goal: p.handR, thumb: thumbR, elbow: p.elbowR, bend: 0, shrug: p.shrugR, breath)
        var staff = simd_float4x4.translation(right.grip - turn.direction(Vec3(0, p.grip, 0))) * turn * .translation(-HeroBind.staff)
        if let o = outside, p.stow > 0 {
            let at = lerp(right.grip - turn.direction(Vec3(0, p.grip, 0)), o.point(p.stowAt), p.stow), lie = HeroPose.swing(up, o.direction(p.stowUp), p.stow), down = o.direction(Vec3(0, -0.4, -1))
            staff = .translation(at) * Self.frame(.up, Vec3(0, 0, -1), to: lie, lerp(hook, down - lie * simd_dot(down, lie), p.stow)) * .translation(-HeroBind.staff)
        }
        self[.staff] = chest * staff; self[.lantern] = chest * staff
        let on = smoothstep01(p.onStaff), held = staff.point(HeroBind.staff + Vec3(0, p.gripL, 0)), left = hand(-1, goal: lerp(p.handL, held, on), thumb: HeroPose.swing(p.thumbL, up, on), elbow: p.elbowL, bend: p.bendL * (1 - on) * (1 - p.reins.y), shrug: p.shrugL * (1 - on), breath)
        place(1, right, curl: 1, holding: 1, point: 0, each: .zero, chest); place(-1, left, curl: lerp(p.curlL, 1, on), holding: max(on, p.reins.y), point: p.pointL * (1 - on), each: p.fingersL * (1 - on), chest)
    }
    private struct Arm { var collar: simd_float4x4, top, elbow, wrist, grip, along, palm, out: Vec3 }           // `along`: the way the hand points
    /// The shoulder follows the hand: up when it goes over the head, forward when it reaches far. (up, forward) in radians.
    static func shrug(_ goal: Vec3, _ s: Float) -> Vec2 {
        let far = goal - HeroBind.side(HeroBind.shoulder, s), d = far.unit, reach = smoothstep01((far.length - 0.34) / 0.22)
        return Vec2(clamp(d.y * 0.34 + 0.14, 0, 0.42) * smoothstep01(far.length / 0.25), clamp(-d.z * 0.10 + 0.26 * reach * max(-d.z, 0) - 0.16 * max(d.z, 0) + max(-d.x * s, 0) * 0.16, -0.18, 0.36))
    }
    /// How a hand lies at the end of a forearm that points along `arm`: which way it points and where its palm faces. The thumb lies along `t`.
    /// It may lie across the shaft at a slant, up to half a right angle, before the wrist has to bend; `bend` closes it towards the palm.
    static func lay(_ arm: Vec3, _ t: Vec3, _ bend: Float, _ s: Float) -> (hand: Vec3, palm: Vec3) {
        var a = arm - t * simd_dot(arm, t); a = a.length > 0.15 ? a.unit : lerp(a, (Vec3(-s * 0.4, -0.3, -1) - t * simd_dot(Vec3(-s * 0.4, -0.3, -1), t)).unit, 0.8).unit
        let slant = clamp(atan2(simd_dot(arm, t), max(simd_dot(arm, a), 0.05)), -0.75, 0.75); if bend != 0 { a = a * cos(bend) + simd_cross(t, a) * s * sin(bend) }
        return (a * cos(slant) + t * sin(slant), simd_cross(t, a) * s)
    }
    private func hand(_ s: Float, goal: Vec3, thumb: Vec3, elbow: Vec3, bend: Float, shrug: Vec2, _ breath: Float) -> Arm {
        let rest = HeroBind.side(HeroBind.shoulder, s), auto = Self.shrug(goal, s) + shrug, lift = auto.x + breath * 0.010, ahead = auto.y
        let collar = simd_float4x4.rotY(s * ahead) * .rotZ(s * lift), pin = HeroBind.side(HeroBind.collar, s), top = pin + collar.direction(rest - pin), t = thumb.unit, hold = HeroBind.hold
        var way = Vec3.zero, out = Arm(collar: collar, top: top, elbow: top, wrist: goal, grip: goal, along: (goal - top).unit, palm: .zero, out: elbow)
        for _ in 0..<6 {
            let (hand, m) = Self.lay(out.along, t, bend, s)
            let r = Self.reach(top, goal - hand * hold.x - m * hold.y, HeroBind.upper, HeroBind.fore, elbow)
            out.elbow = r.mid; out.wrist = r.end; out.out = r.out; out.palm = m; out.grip = r.end + hand * hold.x + m * hold.y; out.along = (r.end - r.mid).unit; way = hand
        }
        out.along = way; return out
    }
    private mutating func place(_ s: Float, _ a: Arm, curl: Float, holding: Float, point: Float, each: Vec4, _ chest: simd_float4x4) {
        let bind = HeroBind.arm(s), b0 = HeroBind.side(HeroBind.shoulder, s), b1 = HeroBind.elbow(s), b2 = HeroBind.wrist(s), front = Vec3(0, 0, -1)
        // In the bind pose elbows bend forward; the upper arm turns so that its elbow does the bending.
        let upper = Self.frame(bind.along, front, to: a.elbow - a.top, -a.out), d = (a.wrist - a.elbow).unit, fore = simd_float4x4(simd_quatf(from: upper.direction(bind.along), to: d)) * upper
        let grip = Self.frame(bind.along, bind.palm, to: a.along, a.palm)
        let m0 = fore.direction(bind.palm), m1 = a.palm - d * simd_dot(a.palm, d), angle = m1.length > 0.1 ? atan2(simd_dot(simd_cross(m0, m1.unit), d), simd_dot(m0, m1.unit)) : 0
        func turned(_ k: Float) -> simd_float4x4 { simd_float4x4(simd_quatf(angle: angle * k, axis: d)) * fore }
        func put(_ part: Int, _ at: Vec3, _ m: simd_float4x4, _ b: Vec3) { bones[HeroJoint.arm(s, part)] = chest * .translation(at) * m * .translation(-b) }
        let pin = HeroBind.side(HeroBind.collar, s)
        put(0, pin, a.collar, pin); put(1, a.top, Self.between(a.collar, upper), b0); put(2, a.top, upper, b0); put(3, a.elbow, Self.between(upper, turned(0.10)), b1)
        put(4, a.elbow, turned(0.12), b1); put(5, a.elbow, turned(0.62), b1); put(6, a.wrist, grip, b2)
        fingers(s, curl: curl, holding: holding, point: point, each: each)
    }

    /// How far each finger bends at its three joints to lie round a handle, worked out once from the shape of the hand.
    static let closed: [Vec3] = (0..<4).map { f in
        let q = HeroBind.fingers[f], w = q.way.unit, c = HeroBind.hold; var p = Vec2(q.root.x, q.root.z), heading = atan2(w.z, w.x), bend = Vec3.zero
        for j in 0..<3 {
            let to = c - p, d = simd_length(to), thick = (j < 2 ? (q.thick[j] + q.thick[j + 1]) * 0.5 : q.thick.z) * 0.96, next = atan2(to.y, to.x) - asinf(min((handle + thick) / d, 1)); bend[j] = clamp((next - heading + 4 * .pi).truncatingRemainder(dividingBy: 2 * .pi), 0, 1.75)
            heading += bend[j]; p += Vec2(cos(heading), sin(heading)) * q.long[j]
        }
        return bend
    }
    private static let thumb: (round: [Vec3], fist: [Vec3]) = ([Vec3(0.42, -0.16, 0.89), Vec3(0.80, -0.05, 0.60), Vec3(0.95, 0.10, -0.25)], [Vec3(0.60, -0.26, 0.76), Vec3(0.72, 0.42, 0.55), Vec3(0.30, 0.92, 0.10)])
    private mutating func fingers(_ s: Float, curl: Float, holding: Float, point: Float, each: Vec4) {
        let hand = bones[HeroJoint.arm(s, 6)], palm = HeroBind.arm(s).palm, wrist = HeroBind.wrist(s)
        for f in 0..<4 {
            let k = clamp(curl + (curl > 0.02 && curl < 0.98 ? (Float(f) - 1.2) * 0.07 : 0) + each[f], 0, 1) * (f == 0 ? 1 - point : lerp(1, 1.4, point)), fist = lerp(Vec3(0.05, 0.10, 0.06), Vec3(1.30, 1.72, 1.10), clamp(k, 0, 1)), bend = lerp(fist, Self.closed[f], holding)
            let way = HeroBind.inHand(HeroBind.fingers[f].way.unit, s), axis = simd_cross(way, palm).unit, spread = simd_float4x4.rotation((Float(f) - 1.4) * 0.15 * (1 - smoothstep01(k * 2.2)) * (1 - holding) * s, -palm)
            var m = hand; for j in 0..<3 { m = m * Self.about(HeroBind.fingerJoint(s, f, j), j == 0 ? spread * .rotation(bend.x, axis) : .rotation(bend[j], axis)); bones[HeroJoint.finger(s, f, j)] = m }
        }
        let q = HeroBind.fingers[4], way = q.way.unit; var at = q.root
        for j in 0..<3 {
            let to = HeroPose.swing(way, HeroPose.swing(Self.thumb.fist[j], Self.thumb.round[j], holding), max(holding, smoothstep01(curl * 1.1))), turn = simd_float4x4(simd_quatf(from: HeroBind.inHand(way, s), to: HeroBind.inHand(to.unit, s)))
            bones[HeroJoint.finger(s, 4, j)] = hand * .translation(wrist + HeroBind.inHand(at, s)) * turn * .translation(-HeroBind.fingerJoint(s, 4, j)); at += to.unit * q.long[j]
        }
    }

    // MARK: Loose things

    /// The angle a flap of length `long`, hung at the origin, needs to clear a ball at `p` of radius `r`: `d` is the way it swings, `e` lies across it.
    private static func clear(_ p: Vec3, _ r: Float, _ d: Vec3, _ e: Vec3, _ long: Float) -> Float {
        let w = simd_dot(p, e), k = r * r - w * w; guard k > 0 else { return -.pi }
        let x = simd_dot(p, d), y = -p.y, ball = sqrtf(k), far = sqrtf(x * x + y * y); guard far - ball < long, far > 1e-3 else { return -.pi }
        return atan2(x, y) + asinf(min(ball / max(far, ball), 1))
    }
    /// Hanging cloth: 8 flaps of two parts each that lie over arms and legs, swing with `sway` (hip space, metres-ish) and `late`, the same a moment ago.
    /// The limbs under it are taken for rows of balls; what they push out falls back slowly. `settled` puts it straight where it belongs.
    mutating func cloth(_ cut: Cut, _ joints: [[Vec3]], sway: Vec3, late: Vec3, dt: Float, settled: Bool, flutter: (Int) -> Float) {
        guard cut != .jacket else { return }
        let n = HeroJoint.skirtSides, cape = cut == .poncho, base = self[cape ? .chest : .hips], back = base.inverse; var balls: [(Vec3, Float)] = []; balls.reserveCapacity(20)
        func limb(_ a: Vec3, _ b: Vec3, _ r0: Float, _ r1: Float, _ count: Int) { for i in 0..<count { let t = (Float(i) + 0.5) / Float(count); balls.append((back.point(lerp(a, b, t)), lerp(r0, r1, t))) } }
        for s in [Float(1), -1] {
            let hip = self[HeroJoint.leg(s, 1)], shin = self[HeroJoint.leg(s, 3)], knee = shin.point(HeroBind.side(HeroBind.knee, s))
            limb(hip.point(HeroBind.side(HeroBind.hip, s)), knee, 0.092, 0.066, 5); if cut == .coat { limb(knee, shin.point(HeroBind.side(HeroBind.ankle, s)), 0.066, 0.062, 3) }
            if cape { let upper = self[HeroJoint.arm(s, 2)], fore = self[HeroJoint.arm(s, 4)], elbow = fore.point(HeroBind.elbow(s)); limb(upper.point(HeroBind.side(HeroBind.shoulder, s)), elbow, 0.062, 0.054, 4); limb(elbow, fore.point(HeroBind.wrist(s)), 0.054, 0.048, 3) }
        }
        for i in 0..<n {
            let flat = Drape.around(Float(i) / Float(n)), d = Vec3(flat.x, 0, flat.y), e = Vec3(-d.z, 0, d.x), j = HeroJoint.skirt.rawValue + i, p = joints[i], own = p[1] - p[0], next = p[2] - p[1]
            let a0 = atan2(simd_dot(own, d), -own.y), b0 = atan2(simd_dot(next, d), -next.y); var a: Float = cape ? -0.5 : -0.35
            for (q, r) in balls { let side = simd_dot(q, d); if side > -0.02 { a = max(a, min(Self.clear(q - p[0], r, d, e, own.length * 1.05), 1.75) - a0) } }
            let quick = 1 - exp(-60 * dt), slow = 1 - exp(-11 * dt); if settled { pushed[i] = a } else { pushed[i] += (a - pushed[i]) * (a > pushed[i] ? quick : slow) }
            let rest = cape && abs(d.x) > 0.6 ? pushed[i] : max(pushed[i], cape ? -0.05 : -0.03), swing = clamp(max(rest, simd_dot(sway, d) + max(sway.y, 0) * 0.8 + flutter(i) * 0.6), -0.5, 1.6)
            let turn = simd_float4x4.rotation(swing, e), middle = p[0] + turn.direction(own); var b: Float = -.pi
            for (q, r) in balls { let side = simd_dot(q, d); if side > -0.02 { b = max(b, min(Self.clear(q - middle, r, d, e, next.length), 1.9) - b0) } }
            let droop = swing - max(rest, 0) * (cape ? 0.55 : 0.70) + (simd_dot(late, d) - simd_dot(sway, d)) * 1.1 + max(late.y, 0) * 0.5 + flutter(i + 3); b = max(b, droop)
            if settled { pushed[i + n] = b } else { pushed[i + n] += (b - pushed[i + n]) * (b > pushed[i + n] ? quick : 1 - exp(-16 * dt)) }
            bones[j] = base * Self.about(p[0], turn); bones[j + n] = base * .translation(middle) * .rotation(clamp(pushed[i + n], -0.7, 1.9), e) * .translation(-p[1])
        }
    }
    mutating func turn(_ j: HeroJoint, about p: Vec3, _ r: simd_float4x4, on parent: HeroJoint? = nil) { self[j] = (parent.map { self[$0] } ?? self[j]) * Self.about(p, r) }
}
