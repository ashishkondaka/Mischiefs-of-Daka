import Foundation
import simd

/// Daka below the chin: arms, hands, legs and boots. What he wears over them is in MeshHeroClothes.
nonisolated extension HeroSculpt {
    mutating func body(_ o: Outfit, _ c: HeroPalette) {
        neck(c); trousers(c)
        for s in [Float(1), -1] { boot(s, c); forearm(s, o.cut, c); hand(s, c) }
        switch o.cut { case .jacket: jacket(c); case .poncho: cape(c); case .coat: coat(c); case .tunic: tunic(c) }
        belt(o.cut, c); satchel(o.cut, c)
    }

    // MARK: Arms

    /// Radius of the bare arm, `t` metres from the shoulder.
    static let armRadius = HeroCurve([(-0.080, 0), (-0.070, 0.0190), (-0.046, 0.0310), (-0.022, 0.0395), (0, 0.0425), (0.050, 0.0415), (0.110, 0.0375), (0.170, 0.0335), (0.225, 0.0305), (0.268, 0.0300), (0.305, 0.0330), (0.345, 0.0335), (0.400, 0.0290), (0.450, 0.0238), (0.490, 0.0212), (0.520, 0.0212)])
    /// A point on an arm: `a` round it from the palm side to the front, `out` above the skin.
    static func arm(_ s: Float, _ a: Float, _ t: Float, _ out: Float) -> Vec3 {
        let (d, m) = HeroBind.arm(s), flat = smoothstep01((t - 0.34) / 0.13), r = armRadius(t), ca = cos(a), sa = sin(a)
        let biceps = 0.0030 * Drape.bump(t - 0.13, 0.055) * max(sa, 0), elbow = 0.0045 * Drape.bump(t - 0.268, 0.020) * max(-sa, 0), belly = 0.0035 * Drape.bump(t - 0.325, 0.045) * max(ca * 0.6 + sa * 0.6, 0)
        // Above the joint it bends in along the collar bone and closes inside the trunk, so there is never an open end to look into.
        let past = max(0.010 - t, 0), inward = (Vec3(-0.93 * s, 0.24, 0.10) + d) * (past < 0.02 ? past * past / 0.04 : past - 0.01)
        return HeroBind.side(HeroBind.shoulder, s) + d * t + inward + m * (ca * (r * lerp(1, 0.86, flat) + out + belly)) + Vec3(0, 0, -1) * (sa * (r * lerp(1, 1.16, flat) + out + biceps + elbow + belly))
    }
    /// A tube round the arm between two places.
    mutating func round(_ s: Float, _ from: Float, _ to: Float, columns: Int, rows: Int, inside: Bool = false, paint: (Float, Float, Vec3) -> Paint, out: (Float, Float) -> Float) {
        sheet(columns, rows, inside: inside, paint: { u, v, p in paint(u, lerp(from, to, v), p) }, bind: { _, _, v in Self.bindArm(s, lerp(from, to, v)) }) { u, v in let a = u * 2 * .pi, t = lerp(from, to, v); return Self.arm(s, a, t, out(a, t)) }
    }
    /// Skin below the rolled sleeve, a laced bracer on the right, linen wraps on the left.
    mutating func forearm(_ s: Float, _ cut: Cut, _ c: HeroPalette) {
        guard cut != .coat else { return }
        let from: Float = 0.318, wrap: Float = 0.392, end: Float = 0.494
        round(s, from, 0.41, columns: 16, rows: 6, paint: { _, _, _ in Paint(c.skin, .skin) }) { _, _ in 0 }
        if s > 0 {
            round(s, wrap, end, columns: 20, rows: 12, paint: { u, t, _ in let e = min(t - wrap, end - t); return Paint(e < 0.007 ? c.bootDark : lerp(c.strap, c.glove, 0.35 + 0.3 * sin(u * 25 + t * 90)), .leather) }) { a, t in
                0.0042 + 0.0016 * (Drape.bump(t - wrap - 0.004, 0.0035) + Drape.bump(t - end + 0.004, 0.0035)) - 0.0022 * Drape.bump(wrapAngle(a - .pi), 0.16)
            }
            guard close else { return }
            for i in 0..<5 {                                                                    // laces along the outside
                let t = wrap + 0.013 + Float(i) * 0.019, k = Self.bindArm(s, t); for x in [Float(1), -1] { bar([Self.arm(s, .pi - 0.34 * x, t, 0.0050), Self.arm(s, .pi, t + 0.005, 0.0062), Self.arm(s, .pi + 0.34 * x, t + 0.012, 0.0050)], [0.0013, 0.0015, 0.0013], sides: 4, steps: 4, Paint(c.thread, .fabric), k) }
            }
        } else {
            func turn(_ a: Float, _ t: Float) -> Float { let x = (t - wrap) / 0.0165 + a / (2 * .pi); return x - floor(x) }
            round(s, wrap, end, columns: 22, rows: fine ? 30 : 14, paint: { u, t, _ in let k = turn(u * 2 * .pi, t); return Paint(lerp(c.wrap * 0.70, c.wrap, smoothstep01(k * 3)) * (0.95 + 0.05 * sin(u * 60)), .fabric) }) { a, t in 0.0024 + 0.0026 * turn(a, t) }
            if close { let p = Self.arm(s, 2.6, end - 0.012, 0.004), k = Self.bindArm(s, end); for (x, l) in [(Float(0.006), Float(0.034)), (-0.004, 0.026)] { bar([p, p + Vec3(-0.004, -l * 0.5, x), p + Vec3(-0.002, -l, x * 2)], [0.0030, 0.0052, 0.0044], sides: 5, steps: 4, flat: 0.25, Paint(c.wrap, .fabric), k) } }
        }
    }

    // MARK: Hands

    private static let across = HeroCurve([(-0.014, 0.0245), (0.000, 0.0255), (0.020, 0.0300), (0.045, 0.0365), (0.068, 0.0385), (0.084, 0.0375), (0.091, 0.0320), (0.096, 0.0180), (0.098, 0.0010)])
    private static let backOf = HeroCurve([(-0.014, 0.0185), (0.000, 0.0180), (0.030, 0.0145), (0.060, 0.0125), (0.082, 0.0112), (0.092, 0.0080), (0.098, 0.0010)]), palmOf = HeroCurve([(-0.014, 0.0185), (0.000, 0.0175), (0.030, 0.0150), (0.055, 0.0115), (0.080, 0.0112), (0.092, 0.0080), (0.098, 0.0010)])
    /// Fingerless leather gloves; four fingers and a thumb of three joints each.
    mutating func hand(_ s: Float, _ c: HeroPalette) {
        let hand = HeroJoint.arm(s, 6), twist = HeroJoint.arm(s, 5), wrist = HeroBind.wrist(s)
        func seam(_ u: Float, _ t: Float) -> Float { t < -0.004 ? 1 : 0 }
        sheet(20, 13, paint: { u, v, _ in let t = lerp(-0.014, 0.098, v); return Paint(seam(u, t) > 0 ? c.bootDark : lerp(c.glove, c.strap, 0.35 * smoothstep01((0.03 - t) / 0.03) + (cos(u * 2 * .pi) > 0.4 ? 0.35 : 0)), .leather) }, bind: { _, _, v in Self.on(twist, hand, smoothstep01((lerp(-0.014, 0.098, v) + 0.016) / 0.026)) }) { u, v in
            let t = lerp(-0.014, 0.098, 1 - powf(1 - v, 1.25)), a = u * 2 * .pi, ca = cos(a), sa = sin(a), w = Self.across(t), z = sa * w * powf(max(abs(sa), 0.01), -0.22), side = z / max(w, 1e-3)
            var h = (ca > 0 ? Self.palmOf(t) : Self.backOf(t)) * ca * powf(max(abs(ca), 0.01), -0.12)
            if ca > 0 { h += 0.0080 * Drape.bump(z + 0.021, 0.013) * Drape.bump(t - 0.030, 0.024) + 0.0042 * Drape.bump(z - 0.022, 0.012) * Drape.bump(t - 0.028, 0.026) - 0.0020 * Drape.bump(z, 0.012) * Drape.bump(t - 0.045, 0.024) }
            else { for f in 0..<4 { h -= 0.0024 * Drape.bump(z - HeroBind.fingers[f].root.y, 0.0050) * Drape.bump(t - HeroBind.fingers[f].root.x + 0.004, 0.010) } }                       // knuckles
            if t < -0.002 { h *= 1.14 }
            return wrist + HeroBind.inHand(Vec3(t - max(side, 0) * max(side, 0) * 0.013 * smoothstep01(t / 0.08) - max(-side, 0) * 0.004 * smoothstep01(t / 0.08), z, h), s)
        }
        if close { band(0.0022, flat: 0.8, columns: 18, sides: 5, { _, _, _ in Paint(c.bootDark, .leather) }, { _, _, _ in Self.on(hand, hand, 0) }) { u in let a = u * 2 * .pi; return wrist + HeroBind.inHand(Vec3(0.004, sin(a) * 0.0278, cos(a) * 0.0192), s) } }
        for f in 0..<5 { finger(s, f, c) }
    }
    private mutating func finger(_ s: Float, _ f: Int, _ c: HeroPalette) {
        let q = HeroBind.fingers[f], w = q.way.unit, thumb = f == 4, ends = Vec3(q.long.x, q.long.x + q.long.y, q.long.x + q.long.y + q.long.z), wrist = HeroBind.wrist(s), hand = HeroJoint.arm(s, 6), j0 = HeroJoint.finger(s, f, 0)
        let up = thumb ? Vec3(0.30, 0.62, 0.73) : Vec3(0, 0, 1), palm = (up - w * simd_dot(up, w)).unit, side = simd_cross(w, palm)
        let stops: [Float] = fine ? [-0.008, 0, 0.007, ends.x * 0.5, ends.x - 0.0055, ends.x, ends.x + 0.0055, (ends.x + ends.y) * 0.5, ends.y - 0.0045, ends.y, ends.y + 0.0045, ends.z - 0.0075, ends.z - 0.0030, ends.z - 0.0006, ends.z] : close ? [-0.006, 0.004, ends.x - 0.004, ends.x + 0.004, ends.y - 0.0035, ends.y + 0.0035, ends.z - 0.004, ends.z] : [-0.004, ends.x, ends.y, ends.z]
        let n = Float(stops.count - 1), covered = ends.x * (thumb ? 0.80 : 0.52), joints: [(Float, Int)] = [(-0.007, hand), (0.005, j0), (ends.x - 0.006, j0), (ends.x + 0.006, j0 + 1), (ends.y - 0.005, j0 + 1), (ends.y + 0.005, j0 + 2)]
        func thick(_ x: Float) -> Float {
            let r = x < ends.x ? lerp(q.thick.x, q.thick.y, max(x, 0) / ends.x) : lerp(q.thick.y, q.thick.z, (x - ends.x) / (ends.z - ends.x)), k = clamp((ends.z - x) / q.thick.z, 0, 1)
            return (r + 0.0005 * (Drape.bump(x - ends.x, 0.006) + Drape.bump(x - ends.y, 0.005))) * sqrtf(max(1 - (1 - k) * (1 - k), 0.0004)) + (thumb && x < ends.x ? 0.0024 * Drape.bump(x - 0.010, 0.016) : 0)
        }
        func at(_ a: Float, _ x: Float, _ out: Float) -> Vec3 { let r = thick(x) + out; return wrist + HeroBind.inHand(q.root + w * x + side * (cos(a) * r * 0.94) + palm * (sin(a) * r), s) }
        sheet(fine ? 10 : close ? 7 : 5, stops.count - 1, exact: true, paint: { u, v, _ in let x = stops[Int((v * n).rounded())]; return x < covered - 0.004 ? Paint(c.glove, .leather) : Paint(lerp(c.skin, c.blush, 0.10 + 0.16 * smoothstep01((x - ends.y) / 0.012) + 0.12 * Drape.bump(x - ends.x, 0.007)), .skin) }, bind: { _, _, v in Self.chain(joints, stops[Int((v * n).rounded())]) }) { u, v in at(u * 2 * .pi, stops[Int((v * n).rounded())], 0) }
        guard fine else { return }
        sheet(10, 5, exact: true, paint: { _, v, _ in Paint(v > 0.5 ? c.bootDark : c.glove, .leather) }, bind: { _, _, v in Self.chain(joints, covered - 0.012 + v * 0.012) }) { u, v in at(u * 2 * .pi, covered - 0.012 + min(v, 0.8) * 0.015, v < 0.1 ? 0.0002 : v < 0.95 ? 0.0013 : -0.0002) }      // edge of the glove
        let nail = Paint(lerp(c.skin, Vec3(1, 0.93, 0.90), 0.45), .eye), k = Self.on(j0 + 2, j0 + 2, 0)
        sheet(4, 3, loop: false, facing: HeroBind.inHand(-palm, s), exact: true, paint: { _, _, _ in nail }, bind: { _, _, _ in k }) { u, v in at(-.pi / 2 + (u - 0.5) * 1.5 * (1 - 0.25 * powf(abs(v * 2 - 1), 3)), ends.z - 0.0118 + v * 0.0095, 0.0005 - 0.0006 * abs(v * 2 - 1)) }
    }

    // MARK: Legs

    private static let legX = HeroCurve([(0.09, 0.086), (0.30, 0.0855), (0.45, 0.0830), (0.70, 0.0810), (0.77, 0.0785), (0.84, 0.0725), (0.93, 0.0640)]), legZ = HeroCurve([(0.09, 0.012), (0.30, 0.006), (0.45, -0.005), (0.62, 0.000), (0.84, 0.004), (0.93, 0.004)])
    private static let outer = HeroCurve([(0.20, 0.0360), (0.28, 0.0430), (0.34, 0.0465), (0.40, 0.0445), (0.45, 0.0455), (0.50, 0.0485), (0.60, 0.0560), (0.70, 0.0640), (0.77, 0.0690), (0.84, 0.0750), (0.88, 0.0720), (0.93, 0.0640)])
    private static let inner = HeroCurve([(0.20, 0.0370), (0.28, 0.0435), (0.33, 0.0460), (0.40, 0.0430), (0.45, 0.0440), (0.50, 0.0465), (0.60, 0.0550), (0.70, 0.0660), (0.76, 0.0755), (0.80, 0.0765), (0.93, 0.0650)])
    private static let ahead = HeroCurve([(0.20, 0.0370), (0.28, 0.0390), (0.35, 0.0410), (0.41, 0.0460), (0.455, 0.0525), (0.50, 0.0540), (0.60, 0.0620), (0.70, 0.0710), (0.78, 0.0800), (0.84, 0.0885), (0.93, 0.0860)])
    private static let behind = HeroCurve([(0.20, 0.0400), (0.27, 0.0500), (0.34, 0.0560), (0.40, 0.0500), (0.45, 0.0455), (0.50, 0.0500), (0.60, 0.0620), (0.68, 0.0740), (0.74, 0.0900), (0.79, 0.1080), (0.83, 0.1120), (0.87, 0.1000), (0.93, 0.0820)])
    /// A point on a leg: `a` runs round it from the front to the outside.
    static func leg(_ s: Float, _ a: Float, _ y: Float, _ out: Float) -> Vec3 {
        let sn = sin(a), cs = cos(a), rx = (sn > 0 ? outer(y) : inner(y)) + out, rz = (cs > 0 ? ahead(y) : behind(y)) + out, n: Float = lerp(2.05, 2.7, smoothstep01((y - 0.72) / 0.1)), r = powf(powf(abs(sn) / rx, n) + powf(abs(cs) / rz, n), -1 / n)
        return Vec3(s * max(legX(y) + sn * r, y > 0.76 ? 0 : -1), y, -cs * r + legZ(y))
    }
    /// How the cloth of the trousers folds.
    private static func folds(_ s: Float, _ a: Float, _ y: Float) -> Float {
        let back = max(-cos(a), 0), front = max(cos(a), 0), inside = max(-sin(a), 0)
        var h = 0.0030 * back * sin(y * 150 + sin(a * 2 + s) * 1.6) * Drape.bump(y - 0.455, 0.055)                                  // behind the knee
        h += 0.0022 * front * sin(y * 120 + a * 1.4 * s) * (Drape.bump(y - 0.520, 0.032) + Drape.bump(y - 0.385, 0.030))
        h += 0.0030 * inside * sin(y * 95 + a * 3) * Drape.bump(y - 0.735, 0.050) + 0.0024 * front * sin(y * 88 - a * 3.4) * Drape.bump(y - 0.775, 0.035)
        h += 0.0060 * Drape.bump(y - 0.335, 0.026) + 0.0026 * sin(a * 6 + sin(y * 60) * 1.2 + s) * Drape.bump(y - 0.330, 0.030)                // gathered above the boot
        return h + 0.0010 * sin(a * 3 + y * 40)
    }
    mutating func trousers(_ c: HeroPalette) {
        let cloth = c.trousers, deep = c.trousers * 0.72
        sheet(30, 11, paint: { u, v, _ in Paint(lerp(cloth, deep, smoothstep01((v - 0.7) / 0.3) * 0.7), .fabric) }, bind: { p, _, _ in Self.mix(Self.trunk(p), Self.on(.hips), smoothstep01((0.90 - p.y) / 0.05)) }) { u, v in      // the seat
            let y = lerp(0.914, 0.766, min(v / 0.80, 1)), k = max(v - 0.80, 0) / 0.20, p = Drape.trunk(u, y, lerp(0.0062, -0.013, smoothstep01((v - 0.25) / 0.45))); return Vec3(p.x * lerp(1, 0.38, smoothstep01((v - 0.35) / 0.42)) * lerp(1, 0.05, k * k), y - 0.004 * k, lerp(lerp(0.004, p.z, lerp(1, 0.45, smoothstep01((v - 0.38) / 0.36))), 0.004, k * k * 0.95))
        }
        for s in [Float(1), -1] {
            sheet(26, 44, paint: { u, v, p in
                let y = lerp(0.905, 0.300, v), a = u * 2 * .pi, h = Self.folds(s, a, y), seam = Drape.bump(wrapAngle(a - .pi / 2), 0.055)
                return Paint(lerp(lerp(cloth, deep, clamp(0.10 - h * 110, 0, 0.8)), cloth * 1.12, clamp(h * 60, 0, 0.35)) * (1 - 0.22 * seam), .fabric)
            }, bind: { p, _, _ in Self.bindLeg(s, p.y) }) { u, v in let a = u * 2 * .pi, y = lerp(0.905, 0.300, v); return Self.leg(s, a, y, 0.0045 * smoothstep01(v * 12) + Self.folds(s, a, y) + 0.0008 * Drape.bump(wrapAngle(a - .pi / 2), 0.05)) }
            guard close else { continue }
            // Knee patch, stitched on.
            func patch(_ x: Float, _ z: Float, _ sink: Float) -> Vec3 { let y = 0.452 + z * 0.050 * (1 - 0.10 * x * x); return Self.leg(s, x * 0.86 * (1 - 0.10 * z * z), y, 0.0080 + Self.folds(s, x * 0.8, y) * 0.6 - sink) }
            panel(9, 9, thick: 0.0040, facing: Vec3(0, 0, -1), paint: { u, v, _ in let e = max(abs(u - 0.5), abs(v - 0.5)) * 2; return Paint(lerp(c.patch, c.patch * 0.80, clamp((e - 0.72) * 3, 0, 1)) * (0.94 + 0.08 * sin(u * 31 + v * 17)), .leather) }, bind: { p, _, _ in Self.bindLeg(s, p.y) }) { u, v, sink in patch(u * 2 - 1, 1 - v * 2, sink) }
            for (from, to) in [(Vec2(-0.84, 0.84), Vec2(0.84, 0.84)), (Vec2(0.84, 0.84), Vec2(0.84, -0.84)), (Vec2(0.84, -0.84), Vec2(-0.84, -0.84)), (Vec2(-0.84, -0.84), Vec2(-0.84, 0.84))] {
                stitches((0...6).map { let q = lerp(from, to, Float($0) / 6); return patch(q.x, q.y, -0.0006) }, count: 9, out: Vec3(0, 0, -1), size: 0.0050, Paint(c.thread, .fabric)) { Self.bindLeg(s, $0.y) }
            }
            // Pocket at the hip.
            bar((0...4).map { let q = Float($0) / 4; return Self.leg(s, lerp(0.55, 1.35, q), lerp(0.862, 0.800, q * q), 0.0062) }, [0.0016, 0.0022, 0.0016], sides: 4, steps: 8, { _, _, _ in Paint(deep, .fabric) }, { p, _, _ in Self.bindLeg(s, p.y) })
        }
    }

    // MARK: Boots

    /// Rings of a boot from the cuff down to the ankle and out to the toes: middle (height, depth), how far it is tilted forward, half width, reach to the front or top and to the back or sole.
    private static let last: [(y: Float, z: Float, tilt: Float, w: Float, f: Float, b: Float)] = [
        (0.318, 0.008, 0, 0.0515, 0.0485, 0.0600), (0.300, 0.008, 0, 0.0500, 0.0470, 0.0590), (0.265, 0.009, 0, 0.0470, 0.0445, 0.0565), (0.220, 0.011, 0, 0.0425, 0.0420, 0.0500), (0.175, 0.012, 0, 0.0382, 0.0395, 0.0430), (0.138, 0.012, 0.05, 0.0362, 0.0395, 0.0395),
        (0.112, 0.010, 0.22, 0.0368, 0.0430, 0.0430), (0.092, 0.003, 0.52, 0.0375, 0.0455, 0.0560), (0.077, -0.012, 0.86, 0.0375, 0.0440, 0.0790), (0.064, -0.036, 1.20, 0.0380, 0.0395, 0.0540), (0.054, -0.064, 1.42, 0.0400, 0.0335, 0.0400), (0.048, -0.094, 1.52, 0.0432, 0.0275, 0.0350),
        (0.044, -0.122, 1.57, 0.0425, 0.0240, 0.0310), (0.041, -0.146, 1.57, 0.0360, 0.0200, 0.0280), (0.038, -0.162, 1.57, 0.0240, 0.0145, 0.0230), (0.036, -0.169, 1.57, 0.0110, 0.0080, 0.0130), (0.034, -0.172, 1.57, 0.0006, 0.0004, 0.0004)]
    private static func lastPoint(_ s: Float, _ a: Float, _ v: Float, _ out: Float) -> Vec3 {
        let f = v * Float(last.count - 1), i = min(Int(f), last.count - 2), u = f - Float(i)
        func at(_ g: (Int) -> Float) -> Float { let a = g(max(i - 1, 0)), b = g(i), c = g(i + 1), d = g(min(i + 2, last.count - 1)); return b + 0.5 * u * (c - a + u * (2 * a - 5 * b + 4 * c - d + u * (3 * (b - c) + d - a))) }
        let tilt = at { last[$0].tilt }, up = Vec3(0, sin(tilt), -cos(tilt)), sn = sin(a), cs = cos(a), w = max(at { last[$0].w }, 0.001) + out, r = max(cs > 0 ? at { last[$0].f } : at { last[$0].b }, 0.001) + out
        let flat = cs < 0 ? smoothstep01((tilt - 0.45) / 0.4) : 0                           // the foot stands broad on its sole
        var p = Vec3(sn * powf(max(abs(sn), 0.02), -0.42 * flat) * w, at { last[$0].y }, at { last[$0].z }) + up * (cs * r); p.x += 0.0035 * smoothstep01((-p.z - 0.05) / 0.08) * (1 - smoothstep01((-p.z - 0.13) / 0.04)) - 0.004 * smoothstep01((-p.z - 0.10) / 0.06)
        p.y = max(p.y, 0.020); return Vec3(s * (p.x + 0.0855), p.y, p.z)
    }
    private static func bindBoot(_ s: Float, _ p: Vec3) -> SkinVertex {
        let toe = smoothstep01((-p.z - 0.066) / 0.055) * (1 - smoothstep01((p.y - 0.072) / 0.050)); return mix(bindLeg(s, p.y), on(HeroJoint.leg(s, 5), HeroJoint.leg(s, 5), 0), toe)
    }
    mutating func boot(_ s: Float, _ c: HeroPalette) {
        let rings = Float(Self.last.count - 1)
        func bind(_ p: Vec3) -> SkinVertex { Self.bindBoot(s, p) }
        sheet(24, 34, paint: { u, v, p in
            let a = u * 2 * .pi, worn = 0.5 + 0.5 * Noise.value(p * 38), toe = smoothstep01((-p.z - 0.112) / 0.004), heel = p.y < 0.105 && p.z > 0.028 ? Float(1) : 0, tongue = v < 0.62 && abs(wrapAngle(a)) < 0.42 ? Float(1) : 0
            var k = lerp(c.boot, c.bootDark, 0.25 * worn + 0.55 * max(toe, heel)); k = lerp(k, c.bootDark * 0.9, tongue * 0.7); k = lerp(k, c.boot * 1.5, 0.28 * smoothstep01((worn - 0.62) / 0.2) * smoothstep01((-p.z - 0.10) / 0.04)); return Paint(k, .leather)
        }, bind: { p, _, _ in bind(p) }) { u, v in
            let a = u * 2 * .pi, bend = 0.0016 * sin(v * rings * 2.3 + sin(a) * 1.2) * Drape.bump(v - 0.40, 0.14), toe = 0.0018 * smoothstep01((v - 0.80) / 0.01), tongue: Float = v < 0.60 ? -0.0028 * smoothstep01((0.46 - abs(wrapAngle(a))) / 0.06) : 0; return Self.lastPoint(s, a, v, bend + toe + tongue)
        }
        // Turned-down cuff.
        sheet(24, 6, paint: { u, v, _ in Paint(lerp(c.patch, c.boot, 0.3 + 0.2 * sin(u * 40)) * (v > 0.75 ? 0.85 : 1), .leather) }, bind: { p, _, _ in bind(p) }) { u, v in
            let a = u * 2 * .pi, roll = sin(min(v * 1.25, 1) * .pi * 0.62); return Self.lastPoint(s, a, v < 0.18 ? 0 : (v - 0.18) * 0.118, v < 0.18 ? 0.0005 : 0.0022 + 0.0042 * roll) + Vec3(0, v < 0.18 ? 0.004 + v * 0.02 : 0.007 * (1 - v), 0)
        }
        // Sole with a heel and tread.
        let outline = 22, low = Pal.hex(0x2E241D)
        func edge(_ a: Float, _ out: Float) -> Vec2 {                                          // seen from above; a from the toe to the outside
            let sn = sin(a), cs = cos(a), long: Float = cs > 0 ? 0.118 : 0.101, z = -cs * (long + out), wide = lerp(0.0350, 0.0445, smoothstep01((0.030 - z) / 0.08)) + out
            let x = sn * wide * powf(max(1 - powf(abs(cs), 3.2), 0), 0.10); return Vec2(x + 0.0040 * smoothstep01((-z - 0.01) / 0.07) - 0.0030 * smoothstep01((-z - 0.075) / 0.04), z - 0.056)
        }
        let rows: [(Float, Float)] = [(0.0245, -0.004), (0.0245, 0.0022), (0.0140, 0.0030), (0.0085, 0.0020), (0.0080, -0.010), (0.0080, -0.060)]
        sheet(outline, rows.count - 1, exact: true, paint: { _, v, _ in Paint(v < 0.45 ? c.sole : low, .leather) }, bind: { p, _, _ in bind(p) }) { u, v in
            let r = rows[Int((v * Float(rows.count - 1)).rounded())], q = edge(u * 2 * .pi, max(r.1, -0.02)), shrink: Float = r.1 < -0.02 ? 0.05 : 1; return Vec3(s * (0.0855 + q.x * shrink), r.0 + 0.007 * smoothstep01((-q.y - 0.12) / 0.05), lerp(-0.056, q.y, shrink))
        }
        sheet(16, 4, exact: true, paint: { _, _, _ in Paint(low, .leather) }, bind: { _, _, _ in Self.on(HeroJoint.leg(s, 4), HeroJoint.leg(s, 4), 0) }) { u, v in      // heel
            let a = u * 2 * .pi, y: Float = [0.014, 0.004, 0.0005, 0, 0][Int((v * 4).rounded())], k: Float = [1, 0.97, 0.90, 0.5, 0][Int((v * 4).rounded())], q = edge(a, 0.001); return Vec3(s * (0.0855 + q.x * k), y, clamp(q.y, 0.004, 1) * k + 0.026 * (1 - k))
        }
        guard close else { return }
        for i in 0..<5 { let z = -0.150 + Float(i) * 0.024, w = edge(acosf(clamp(-(z + 0.056) / 0.118, -1, 1)), -0.004).x; for x in [Float(1), -1] {                                       // tread
            sheet(4, 2, exact: true, paint: { _, _, _ in Paint(low, .leather) }, bind: { p, _, _ in bind(p) }) { u, v in let a = u * 2 * .pi + .pi / 4, k: Float = v < 0.4 ? 1 : v < 0.9 ? 0.86 : 0; return Vec3(s * (0.0855 + x * w * 0.54 + cos(a) * w * 0.56 * k), (v < 0.4 ? 0.010 : 0.0008) + 0.007 * smoothstep01((-z - 0.12) / 0.05), z + sin(a) * 0.0115 * k + x * 0.002) }
        } }
        let row = fine ? 8 : 5
        for i in 0..<row {                                                                    // laces, with brass eyelets
            let v = 0.075 + Float(i) / Float(row - 1) * 0.505, dv: Float = 0.505 / Float(row - 1) * 0.72, k = bind(Self.lastPoint(s, 0, v, 0))
            for x in [Float(1), -1] {
                bar([Self.lastPoint(s, x * 0.52, v, 0.0022), Self.lastPoint(s, 0, v + dv * 0.5, 0.0036 + (x > 0 ? 0.0012 : 0)), Self.lastPoint(s, -x * 0.52, v + dv, 0.0022)], [0.0017, 0.0019, 0.0017], sides: 4, steps: 4, Paint(c.thread * 0.86, .fabric), k)
                if fine { let p = Self.lastPoint(s, x * 0.56, v, 0.0014), n = Self.lastPoint(s, x * 0.56, v, 0.01) - Self.lastPoint(s, x * 0.56, v, 0); stud(p, n, 0.0030, height: 0.35, Paint(c.brass, .metal), k, columns: 7) }
            }
        }
        if fine {                                                                             // the bow
            let p = Self.lastPoint(s, 0, 0.060, 0.0050), k = bind(p)
            for x in [Float(1), -1] { bar([p, p + Vec3(x * 0.014, 0.006, -0.008), p + Vec3(x * 0.025, -0.003, -0.006), p + Vec3(x * 0.012, -0.007, -0.004), p], [0.0016, 0.0016], sides: 4, steps: 9, Paint(c.thread * 0.86, .fabric), k); bar([p, p + Vec3(x * 0.007, -0.014, -0.007), p + Vec3(x * 0.012, -0.034, -0.005)], [0.0015, 0.0015], sides: 4, steps: 4, Paint(c.thread * 0.86, .fabric), k) }
        }
        // Strap and buckle over the ankle.
        band(0.0058, flat: 0.45, columns: 22, sides: 6, { _, _, _ in Paint(c.strap, .leather) }, { p, _, _ in bind(p) }) { u in Self.lastPoint(s, u * 2 * .pi, 0.345, 0.0030) }
        if close { let p = Self.lastPoint(s, .pi * 0.42, 0.345, 0.0070); for (x, y, h) in [(Float(0), Float(0.0085), false), (0, -0.0085, false), (0.0085, 0, true), (-0.0085, 0, true)] { let e = h ? Vec3(0, 0.0085, 0) : Vec3(0, 0, 0.0085), q = p + Vec3(0, y, x); bar([q - e, q + e], [0.0019, 0.0019], sides: 4, steps: 1, Paint(c.brass, .metal), bind(p)) } }
    }
}
