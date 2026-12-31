import Foundation
import simd

/// The head: a skull with jaw, chin, cheekbones and nose, real eye sockets, lids that close over turning eyes, brows, lashes, lips that part over teeth, ears.
/// Everything is measured in metres from the middle of the skull; the front of the face is a height above the plane you see it on, so a feature sits where it is written.
nonisolated enum HeroFace {
    static let eyeAt = Vec2(0.0345, -0.0070), eyeOpen = Vec2(0.0195, 0.0132), socket = Vec2(0.0282, 0.0230), mouthAt: Float = -0.0760, mouthField = Vec2(0.0350, 0.0185)
    private static let top: Float = 0.145, round: Float = 0.045
    private static let half = HeroCurve([(-0.1275, 0.0225), (-0.119, 0.0370), (-0.106, 0.0515), (-0.088, 0.0645), (-0.070, 0.0740), (-0.052, 0.0805), (-0.033, 0.0848), (-0.012, 0.0880), (0.010, 0.0902), (0.030, 0.0918), (0.045, 0.0924)])
    private static let fore = HeroCurve([(-0.1275, 0.0630), (-0.119, 0.0765), (-0.106, 0.0825), (-0.092, 0.0835), (-0.076, 0.0880), (-0.058, 0.0908), (-0.038, 0.0922), (-0.015, 0.0925), (0.003, 0.0942), (0.020, 0.0988), (0.045, 0.1005)])
    private static let back = HeroCurve([(-0.090, 0.055), (-0.064, 0.0615), (-0.040, 0.0745), (-0.020, 0.0900), (0.000, 0.102), (0.020, 0.108), (0.045, 0.110)])
    /// Where the lower edge of the jaw runs, by the angle from the front, and where the hair begins.
    private static let jawEdge = HeroCurve([(0, -0.1270), (0.30, -0.1240), (0.55, -0.1150), (0.85, -0.0985), (1.20, -0.0800), (1.50, -0.0655), (1.75, -0.0570), (2.2, -0.0600), (3.15, -0.0640)])
    private static let hairEdge = HeroCurve([(0, 0.0780), (0.35, 0.0800), (0.70, 0.0740), (0.95, 0.0560), (1.12, 0.0260), (1.28, 0.0020), (1.42, -0.0120), (1.56, 0.0060), (1.75, 0.0160), (1.95, -0.0020), (2.15, -0.0360), (2.5, -0.0580), (3.15, -0.0660)])
    static func hairline(_ a: Float) -> Float { hairEdge(abs(wrapAngle(a))) }
    static func jawline(_ a: Float) -> Float { jawEdge(abs(wrapAngle(a))) }

    private static func size(_ y: Float) -> (w: Float, f: Float, b: Float, n: Float) {
        if y <= round { return (half(y), fore(y), back(y), lerp(2.1, 2.35, smoothstep01((y + 0.12) / 0.05))) }
        let q = min((y - round) / (top - round), 1), s = sqrtf(max(1 - powf(q, 2.15), 0)); return (0.0924 * s, 0.1005 * s, 0.110 * s, lerp(2.35, 2, q))
    }
    private static func near(_ x: Float, _ y: Float, _ ax: Float, _ ay: Float, _ rx: Float, _ ry: Float) -> Float { let a = (x - ax) / rx, b = (y - ay) / ry, d = a * a + b * b; return d > 10 ? 0 : exp(-d) }
    private static let bridge = HeroCurve([(-0.0520, 0), (-0.0478, 0.0028), (-0.0438, 0.0095), (-0.0398, 0.0150), (-0.0345, 0.0170), (-0.0285, 0.0146), (-0.0200, 0.0094), (-0.0110, 0.0060), (-0.0020, 0.0040), (0.0080, 0.0026), (0.0200, 0.0010), (0.032, 0)])
    private static let bridgeWide = HeroCurve([(-0.047, 0.0104), (-0.038, 0.0104), (-0.028, 0.0088), (-0.015, 0.0074), (0.000, 0.0076), (0.020, 0.0105)])
    /// What stands out of the smooth face.
    private static func relief(_ x: Float, _ y: Float) -> Float {
        let ax = abs(x); if y > 0.06 || ax > 0.085 { return 0 }
        var h = 0.0026 * near(ax, y, 0.030, 0.0195, 0.024, 0.0090) - 0.0100 * near(ax, y, 0.0340, -0.0065, 0.0200, 0.0140)      // brow ridge, socket
        if y > -0.052, y < 0.032 { let k = ax / bridgeWide(y); h += bridge(y) * exp(-powf(k, 2.1)) }
        h += 0.0050 * near(ax, y, 0.0104, -0.0402, 0.0046, 0.0052)                                                              // wings of the nose
        h += 0.0044 * near(ax, y, 0.0560, -0.0290, 0.0200, 0.0150) - 0.0010 * near(ax, y, 0.0570, -0.0680, 0.0180, 0.0170)      // cheekbone and the slight hollow below it
        h += 0.0022 * near(ax, y, 0.0390, -0.0430, 0.0170, 0.0140)                                                              // a soft cheek
        h += 0.0040 * near(ax, y, 0, -0.0730, 0.0260, 0.0170) - 0.0013 * near(ax, y, 0, -0.0565, 0.0030, 0.0055)                // muzzle, groove under the nose
        return h - 0.0032 * near(ax, y, 0, -0.0945, 0.0190, 0.0056) + 0.0046 * near(ax, y, 0, -0.1105, 0.0155, 0.0098)          // fold above the chin, chin
    }
    /// The point of the face seen at (x, y) from the front.
    static func local(_ x: Float, _ y: Float) -> Vec3 {
        let s = size(y), k = min(abs(x) / max(s.w, 1e-4), 0.999); return Vec3(x, y, -s.f * powf(1 - powf(k, s.n), 1 / s.n) - relief(x, y))
    }
    static func at(_ x: Float, _ y: Float) -> Vec3 { HeroBind.skull + local(x, y) }
    static func normal(_ x: Float, _ y: Float) -> Vec3 { let e: Float = 0.0015; return simd_cross(local(x, y + e) - local(x, y - e), local(x + e, y) - local(x - e, y)).unit }
    /// Any point of the head: `a` from the front towards his right, at a height.
    static func ring(_ a: Float, _ y: Float) -> Vec3 {
        let s = size(y), sn = sin(a), cs = cos(a), z = cs > 0 ? s.f : s.b, r = powf(powf(abs(sn) / max(s.w, 1e-5), s.n) + powf(abs(cs) / max(z, 1e-5), s.n), -1 / s.n)
        var p = Vec3(sn * r, y, -cs * r); if cs > 0 { p.z -= relief(p.x, y) * smoothstep01(cs * 4) }; return HeroBind.skull + p
    }
    /// 1 on the bare skull, less inside, more outside; good from the ears upwards, and a straight fall below them.
    static func shell(_ q: Vec3) -> Float {
        let y = max(q.y, -0.02), s = size(min(y, round)), h = powf(powf(abs(q.x) / s.w, 2.2) + powf(abs(q.z) / (q.z < 0 ? s.f : s.b), 2.2), 1 / 2.2)
        guard y > round else { return h }; return sqrtf(h * h + powf((y - round) / (top - round), 2.15))
    }
    /// The skull in a direction from its middle.
    static func surface(_ d: Vec3) -> Vec3 { var r: Float = 0.1; for _ in 0..<6 { r /= max(shell(d * r), 1e-3) }; return HeroBind.skull + d * r }

    /// How much a point follows the lower jaw.
    static func jaw(_ p: Vec3) -> Float { let q = p - HeroBind.skull; return smoothstep01((mouthAt - 0.001 - q.y) / 0.022) * smoothstep01((-q.z - 0.005) / 0.055) }
    static func bind(_ p: Vec3) -> SkinVertex { let j = jaw(p); return HeroSculpt.mix(HeroSculpt.trunk(p), HeroSculpt.on(.head, .jaw, j), max(smoothstep01((p.y - HeroBind.skull.y + 0.106) / 0.028), smoothstep01(j * 1.3))) }

    /// The light runs on from the back of the head down the neck, as over one skin.
    static func nape(_ p: Vec3, _ own: Vec3) -> Vec3 {
        let q = p - HeroBind.skull, k = smoothstep01((-0.030 - q.y) / 0.040) * smoothstep01((q.z + 0.005) / 0.040); return k > 0 ? lerp(own, Vec3(q.x, 0, q.z - 0.013).unit, k).unit : own
    }

    // MARK: How the skin moves

    /// Big soft movements of the whole face; the lids and lips add their own.
    static func pull(_ p: Vec3, _ move: FaceMove) -> Vec3 {
        let q = p - HeroBind.skull; guard q.z < -0.015 else { return .zero }
        let x = abs(q.x), y = q.y, s: Float = q.x < 0 ? -1 : 1
        func at(_ ax: Float, _ ay: Float, _ rx: Float, _ ry: Float) -> Float { near(x, y, ax, ay, rx, ry) }
        switch move {
        case .blink: return Vec3(0, -0.0012, 0) * at(0.034, 0.0140, 0.022, 0.008)
        case .squint: return Vec3(0, 0.0048, -0.0022) * at(0.040, -0.0355, 0.022, 0.012)
        case .wide: return Vec3(0, 0.0018, 0) * at(0.034, 0.0200, 0.026, 0.012)
        case .lift: return Vec3(0, 0.0080, 0) * at(0.030, 0.0300, 0.036, 0.018)
        case .plead: return Vec3(0, 0.0075, -0.0006) * at(0.012, 0.030, 0.015, 0.016) - Vec3(0, 0.0025, 0) * at(0.050, 0.022, 0.016, 0.012)
        case .scowl: return Vec3(-s * 0.0030, -0.0078, -0.0018) * at(0.014, 0.022, 0.015, 0.014) + Vec3(0, -0.003, 0) * at(0.040, 0.026, 0.018, 0.012)
        case .smile: return Vec3(s * 0.0030, 0.0068, -0.0050) * at(0.047, -0.0455, 0.020, 0.017) + Vec3(0, 0, 0.0024) * at(0.032, -0.0610, 0.006, 0.012) + Vec3(0, 0.002, 0) * at(0, -0.107, 0.02, 0.012)
        case .frown: return Vec3(0, -0.0030, 0) * at(0.040, -0.071, 0.016, 0.018) + Vec3(0, 0.0030, -0.0020) * at(0, -0.104, 0.018, 0.012)
        case .smirk: guard s < 0 else { return Vec3(0, 0.0010, -0.0010) * at(0.046, -0.0480, 0.018, 0.017) }; return Vec3(-0.0034, 0.0080, -0.0060) * at(0.047, -0.0480, 0.018, 0.017) + Vec3(0, 0, 0.0030) * at(0.0335, -0.0610, 0.006, 0.012)
        case .open: return Vec3(-s * 0.0022, 0, 0.0010) * at(0.056, -0.062, 0.016, 0.022)
        case .teeth: return Vec3(0, 0.0020, -0.0006) * at(0.013, -0.043, 0.010, 0.009) + Vec3(0, 0.0015, -0.0012) * at(0.040, -0.042, 0.016, 0.013)
        case .purse: return Vec3(-s * 0.0020, 0, -0.0016) * at(0.036, -0.076, 0.014, 0.019)
        }
    }

    /// Where the head ends on the neck, once around: both are cut to this ring and share its light and paint, so no line shows between them.
    static func seam(_ a: Float) -> Vec3 {
        let back = 0.5 - 0.5 * cos(a); return Vec3(sin(a) * lerp(0.044, 0.0465, smoothstep01(back * 1.7)), HeroBind.skull.y + lerp(-0.111, -0.106, back), -cos(a) * lerp(0.042, 0.0425, back) + 0.013)
    }
    /// 1 on the ring, 0 a finger's breadth away from it.
    private static func joined(_ q: Vec3, neck: Bool) -> Float { neck ? smoothstep01((q.y + 0.128) / 0.018) : smoothstep01((0.066 - simd_length(Vec2(q.x, q.z - 0.013))) / 0.016) * smoothstep01((-0.080 - q.y) / 0.014) }
    static func join(_ p: Vec3, _ own: Vec3, neck: Bool) -> Vec3 {
        let q = p - HeroBind.skull, k = joined(q, neck: neck); return k > 0 ? lerp(own, Vec3(q.x, -0.030 * smoothstep01((0.020 - q.z) / 0.05), q.z - 0.013).unit, k).unit : own
    }

    /// Skin paint: blush, warm nose and ears, soft shade in the sockets, beside the nose and under the chin.
    /// `neck`: the same skin, going on below the jaw.
    static func paint(_ p: Vec3, _ c: HeroPalette, neck: Bool = false) -> MeshBuilder.Paint {
        let q = p - HeroBind.skull, x = abs(q.x), y = q.y, front = smoothstep01((-q.z - 0.02) / 0.04)
        func at(_ ax: Float, _ ay: Float, _ rx: Float, _ ry: Float) -> Float { near(x, y, ax, ay, rx, ry) * front }
        let shade = c.skin * lerp(Vec3(1, 1, 1), c.blush, 0.42)
        var k = lerp(c.skin, c.blush, min(0.40 * at(0.050, -0.0380, 0.022, 0.014) + 0.30 * at(0, -0.0350, 0.012, 0.011) + 0.10 * at(0, -0.110, 0.015, 0.011), 1))
        k = lerp(k, shade, clamp(0.50 * at(0.034, 0.0145, 0.025, 0.0065) + 0.50 * at(0.0195, -0.001, 0.007, 0.010) + 0.26 * at(0.036, -0.0320, 0.020, 0.004) + 0.36 * at(0.0160, -0.0435, 0.0038, 0.0056) + 0.36 * at(0, -0.0950, 0.015, 0.0043), 0, 1))
        k = lerp(k, shade * 0.86, 0.60 * (neck ? smoothstep01((y + 0.150) / 0.036) : max(smoothstep01((-0.106 - y) / 0.010), joined(q, neck: false))) * smoothstep01((q.z + 0.075) / 0.03) * smoothstep01((0.030 - q.z) / 0.05))                  // under the jaw
        k = lerp(k, shade * 0.40, 0.80 * near(x, y, 0.0056, -0.0457, 0.0029, 0.0019) * front)                                    // nostrils
        // Little daylight gets in where the head sits on the neck, so the two run into one another.
        let wide = simd_length(Vec2(q.x, q.z - 0.013)), hollow = neck ? 0.62 * smoothstep01((y + 0.158) / 0.044) : 0.62 * smoothstep01((-0.052 - y) / 0.026) * smoothstep01((0.080 - wide) / 0.030)
        return MeshBuilder.Paint(k, .skin, sway: hollow * (1 - 0.80 * smoothstep01((q.z + 0.030) / 0.060)))
    }
}

nonisolated extension HeroSculpt {
    mutating func head(_ o: Outfit, _ c: HeroPalette) {
        let cut = close, middle = HeroBind.skull
        func open(_ p: Vec3) -> Bool {
            let q = p - middle; let a = atan2(q.x, -q.z); if q.y > HeroFace.hairline(a) + 0.014 { return false }               // hair is there
            guard cut, q.z < -0.03 else { return true }
            let e = (Vec2(abs(q.x), q.y) - HeroFace.eyeAt) / HeroFace.socket, m = (q.front - Vec2(0, HeroFace.mouthAt)) / HeroFace.mouthField
            return simd_length_squared(e) > 0.97 && simd_length_squared(m) > 0.97
        }
        /// Moves the grid points next to a hole onto its rim, so the cut is round.
        func trim(_ p: Vec3) -> Vec3 {
            let q = p - middle; guard cut, q.z < -0.03 else { return p }
            for (at, size) in [(HeroFace.eyeAt, HeroFace.socket), (Vec2(-HeroFace.eyeAt.x, HeroFace.eyeAt.y), HeroFace.socket), (Vec2(0, HeroFace.mouthAt), HeroFace.mouthField)] {
                let e = (q.front - at) / size, r = simd_length(e); if r > 0.86, r < 1.13 { let w = at + e / r * size; return HeroFace.at(w.x, w.y) }
            }
            return p
        }
        let rows: [Float] = fine ? [-1, -0.62, -0.30, -0.12, -0.04] : close ? [-1, -0.5, -0.12] : [-1, -0.4], up = fine ? 52 : close ? 27 : 13, all = rows + (0...up).map { Float($0) / Float(up) }, n = Float(all.count - 1)
        sheet(fine ? 84 : close ? 46 : 22, all.count - 1, exact: true, keep: open, normal: { p, _, own in HeroFace.join(p, HeroFace.nape(p, own), neck: false) }, paint: { _, _, p in HeroFace.paint(p, c) }, bind: { p, _, _ in HeroFace.bind(p) }, morph: { p, _, _, m in HeroFace.pull(p, m) }) { u, v in
            let s = u * 2 * .pi, a = s - (cut ? 0.55 : 0.3) * sin(s), t = all[Int((v * n).rounded())], edge = HeroFace.jawline(a)
            if t < 0 {                                                                          // under the jaw to the neck
                let e = HeroFace.ring(a, edge), k = smoothstep01(-t) * 0.35 + -t * 0.65, back = 0.5 - 0.5 * cos(a), q = HeroFace.seam(a)
                return lerp(e, q, k) - Vec3(0, 0.0035 * sin(k * .pi) * (1 - back), 0)
            }
            let y = lerp(edge, 0.1449, t < 0.80 ? t * 0.98 : 0.784 + 0.216 * sin((t - 0.80) / 0.20 * .pi / 2)); return trim(HeroFace.ring(a, y))
        }
        for s in [Float(1), -1] { ear(s, c); eye(s, c); if cut { lids(s, c) }; brow(s, c) }
        if cut { mouth(c) } else {
            bar([-1, -0.5, 0, 0.5, 1].map { (x: Float) in HeroFace.at(x * 0.021, HeroFace.mouthAt + x * x * 0.002) + Vec3(0, 0, -0.001) }, [0.001, 0.0032, 0.001], sides: 4, steps: 6, exact: true, Paint(c.lip * 0.72, .skin), Self.on(.head))
        }
        if fine {                                                                                // a few freckles
            for (i, f) in [Vec2(0.0195, -0.0335), Vec2(0.0270, -0.0385), Vec2(0.0355, -0.0335), Vec2(0.0435, -0.0395), Vec2(0.0305, -0.0445), Vec2(0.0510, -0.0345), Vec2(0.0395, -0.0465)].enumerated() { for s in [Float(1), -1] {
                let q = f + Vec2(0.0018 * s, 0.0016 * s * Float(i % 3 - 1)), z = HeroFace.at(q.x * s, q.y), n = HeroFace.normal(q.x * s, q.y)
                sheet(6, 1, facing: n, exact: true, paint: { _, _, _ in Paint(lerp(c.skin, c.blush, 0.6) * 0.86, .skin) }, bind: { _, _, _ in Self.on(.head) }, morph: { p, _, _, m in HeroFace.pull(p, m) }) { u, v in
                    let a = u * 2 * .pi, r = (0.0010 + 0.0004 * Float(i % 2)) * (1 - v); return z + simd_float4x4.alignUp(n).direction(Vec3(cos(a) * r, 0.0003 + v * 0.0001, sin(a) * r))
                }
            } }
        }
    }
    /// The throat, down into the collar.
    mutating func neck(_ c: HeroPalette) {
        sheet(fine ? 26 : 16, fine ? 12 : 6, exact: true, normal: { p, _, own in HeroFace.join(p, own, neck: true) }, paint: { _, _, p in HeroFace.paint(p, c, neck: true) }, bind: { p, _, _ in Self.trunk(p) }) { u, v in
            let a = u * 2 * .pi, d = Vec2(sin(a), -cos(a)), end = HeroFace.seam(a), y = lerp(1.225, end.y + 0.005, v), r = lerp(0.056, 0.0455, smoothstep01(v * 1.7)), up = smoothstep01((v - 0.35) / 0.55)
            let cords = 0.0022 * (Drape.bump(Drape.apart(u, 0.085), 0.03) + Drape.bump(Drape.apart(u, 0.915), 0.03)) * (1 - v), apple = 0.0024 * Drape.bump(Drape.apart(u, 0), 0.022) * Drape.bump(v - 0.62, 0.13)
            return lerp(Vec3(d.x * (r + cords), y, d.y * (r + cords + apple) + lerp(0.018, 0.0125, v)), Vec3(end.x * 0.994, y, (end.z - 0.013) * 0.994 + 0.013), up)
        }
    }

    private mutating func ear(_ s: Float, _ c: HeroPalette) {
        let warm = lerp(c.skin, c.blush, 0.38), at = HeroBind.skull + Vec3(0.0865, -0.010, 0.014)
        // From the head out over the back, round the rim, through the groove and over the ridge into the bowl.
        let r = HeroCurve([(0, 0.55), (0.25, 0.93), (0.40, 1.0), (0.52, 0.90), (0.64, 0.74), (0.76, 0.60), (0.88, 0.34), (1, 0)]), h = HeroCurve([(0, -0.002), (0.25, 0.0085), (0.40, 0.0130), (0.52, 0.0112), (0.64, 0.0072), (0.76, 0.0092), (0.88, 0.0040), (1, 0.0030)])
        sheet(fine ? 24 : close ? 14 : 8, fine ? 14 : close ? 8 : 4, exact: true, normal: { _, v, own in v < 0.36 ? Vec3(s, 0.10, 0.42 - v).unit : own }, paint: { u, v, _ in let behind = 1 - smoothstep01((v - 0.22) * 4), deep = Drape.bump(v - 0.64, 0.07) * 0.35 + smoothstep01((v - 0.80) / 0.14) * 0.75; return Paint(lerp(lerp(warm, lerp(c.skin, c.blush, 0.55) * Vec3(1.10, 0.96, 0.80), behind), warm * 0.62, deep), .skin, sway: 0.12 * behind) }, bind: { _, _, _ in Self.on(.head) }) { u, v in
            let a: Float = u * 2 * .pi, sn: Float = sin(a), cs: Float = cos(a), low: Float = max(-sn, 0), q: Float = r(v), front: Float = smoothstep01(-cs * 1.4 - 0.1)
            let tall: Float = sn > 0 ? 0.0300 : 0.0290, wide: Float = cs > 0 ? lerp(0.0150, 0.0185, smoothstep01(sn * 0.5 + 0.5)) : 0.0125
            let y: Float = sn * tall * q * (1 - 0.10 * low * abs(cs)), z: Float = cs * wide * q * (1 - 0.18 * low), rise: Float = h(v) * (1 - 0.72 * front) * lerp(0.75, 1, smoothstep01(sn + 1))
            let x: Float = at.x + rise + (z + 0.012) * 0.36 - 0.0012 * low, up: Float = at.y + y - z * 0.14, back: Float = at.z + z + y * 0.20 + rise * 0.10; return Vec3(s * x, up, back)
        }
    }

    // MARK: Eyes

    private mutating func eye(_ s: Float, _ c: HeroPalette) {
        let joint: HeroJoint = s > 0 ? .eyeR : .eyeL, r = HeroBind.eyeRadius, k = Self.on(joint), centre = HeroBind.side(HeroBind.eye, s) - Vec3(0, 0, close ? 0 : 0.0045)
        let turn = simd_float4x4.translation(centre) * .rotY(-s * 0.05) * .rotX(-.pi / 2)          // +Y of the lathe looks out of the head
        let white = Vec3(0.93, 0.915, 0.90), mid = lerp(c.irisDeep, c.iris, 0.7), rim = c.irisDeep * 0.55, lid = lerp(white, c.blush, 0.30), shade = white * 0.86, back = white * 0.7
        typealias Ring = (Float, Vec3)
        let near: [Ring] = [(0, .zero), (0.12, .zero), (0.215, .zero), (0.232, c.irisDeep), (0.31, mid), (0.40, c.iris), (0.485, mid), (0.520, rim), (0.552, rim), (0.587, shade), (0.72, white), (0.95, white), (1.2, lid), (1.5, c.blush)]
        let far: [Ring] = [(0, .zero), (0.24, .zero), (0.30, c.iris), (0.50, c.irisDeep), (0.55, white), (0.72, white), (0.86, back)], rings = close ? near : far
        let dark = Vec3(0.045, 0.03, 0.045), n = rings.count - 1
        turned(rings.map { Vec2(sin($0.0) * r, cos($0.0) * r) }, turn, columns: fine ? 36 : 26, { u, v, p in
            let i = Int((v * Float(n)).rounded()); var q = rings[i].1 == .zero ? dark : rings[i].1
            if i > 2, i < 9 { q *= 0.92 + 0.16 * sin(u * 2 * .pi * 11) * (i < 7 ? 1 : 0) + (p.y < centre.y ? 0.28 : -0.22) }                       // light pools in the lower half of the iris
            return Paint(simd_min(q, Vec3(1, 1, 1)) * (p.y > centre.y + 0.0052 && i > 8 ? 0.72 : 1), .eye)                                      // the lid's shadow on the white
        }, k)
        for (at, size, glow) in [(Vec2(-0.17, 0.20), Float(0.0027), Float(1.0)), (Vec2(0.17, -0.18), 0.0013, 0.4)] where close {                                    // catchlights
            let d = Vec3(at.x, at.y, -1).unit
            sheet(8, 1, exact: true, paint: { _, _, _ in Paint(Vec3(1, 1, 1), .eye, emissive: glow) }, bind: { _, _, _ in Self.on(.head) }, morph: { _, _, _, m in m == .blink ? Vec3(0, 0, 0.004) : .zero }) { u, v in
                let a = u * 2 * .pi, q = centre + d * (r + 0.0005) + Vec3(cos(a), sin(a) * 1.15, 0) * size * (1 - v); return centre + (q - centre).unit * (r + 0.0005 + v * 0.0001)
            }
        }
    }

    /// The edge of the lids round the eye, `a` from the outer corner over the top.
    private static func margin(_ a: Float, _ move: FaceMove?) -> Vec2 {
        let w = HeroFace.eyeOpen, ca = cos(a), sa = sin(a), full = powf(abs(sa), 0.86) * (sa < 0 ? -1 : 1), high = max(sa, 0), low = max(-sa, 0)
        var q = Vec2(ca * w.x, full * (sa > 0 ? w.y * (1 - 0.10 * ca) : w.y * 0.72 * (1 + 0.12 * ca))) + Vec2(0, 0.0016 * ca)
        let shut = -0.0062 + 0.0050 * ca * ca + 0.0014 * ca
        switch move {
        case .blink: q.y = shut + (sa > 0 ? 0.0002 : -0.0004)
        case .squint: q.y += low * 0.0040 - high * 0.0014
        case .wide: q.y += high * 0.0036 - low * 0.0012
        case .plead: q.y += high * (ca < 0 ? 0.0012 : -0.0028 * ca)
        case .scowl: q.y += high * (ca < 0 ? 0.0036 * ca : -0.0008)
        case .frown: q.y -= high * 0.0016
        case .smile: q.y += low * 0.0014
        default: break
        }
        return q
    }
    /// Skin round the eye: `t` 0 on the cheek ... 1 at the lid's edge, then on inside.
    private static func lid(_ s: Float, _ a: Float, _ t: Float, _ move: FaceMove?) -> Vec3 {
        let socket = HeroFace.socket, wide = Vec2(cos(a), sin(a)) * socket
        if t < 0 { let w = HeroFace.eyeAt + wide * (1 - t); return HeroFace.at(w.x * s, w.y) - Vec3(0, 0, 0.0004) }
        let k = min(t, 1), q = wide + (margin(a, move) - wide) * k + HeroFace.eyeAt, skin = HeroFace.at(q.x * s, q.y), eye = HeroBind.side(HeroBind.eye, s), top = max(sin(a), 0)
        let r = HeroBind.eyeRadius + 0.0021 + 0.0008 * sin(k * .pi) - max(t - 1, 0) * 0.0032, d = Vec2(q.x * s, q.y + HeroBind.skull.y) - eye.front, ball = eye.z - sqrtf(max(r * r - simd_length_squared(d), 1e-6))
        let over = HeroBind.eyeRadius + 0.0011, clear = eye.z - sqrtf(max(over * over - simd_length_squared(d), 1e-6))
        var z = min(lerp(skin.z - 0.0001, ball, smoothstep01((k - 0.10) / 0.60)), simd_length(d) < over ? clear : 1)
        if move != .blink { z += 0.0022 * Drape.bump(k - 0.62, 0.10) * top - 0.0008 * Drape.bump(k - 0.46, 0.10) * top }                                          // the fold of the upper lid
        return Vec3(q.x * s, q.y + HeroBind.skull.y, z)
    }
    private mutating func lids(_ s: Float, _ c: HeroPalette) {
        let stops: [Float] = fine ? [-0.16, 0, 0.14, 0.28, 0.40, 0.50, 0.57, 0.63, 0.70, 0.80, 0.90, 0.96, 1, 1, 1.4, 2] : [-0.16, 0, 0.3, 0.52, 0.63, 0.78, 1, 1, 2], n = Float(stops.count - 1), lash = lerp(c.hairDeep, Vec3(0.12, 0.07, 0.07), 0.7), first = stops.firstIndex(of: 1)!
        func t(_ v: Float) -> Float { stops[Int((v * n).rounded())] }
        sheet(fine ? 36 : 22, stops.count - 1, facing: Vec3(0, 0, -1), exact: true, normal: { p, v, own in t(v) <= 0 ? HeroFace.normal(p.x, p.y - HeroBind.skull.y) : own }, paint: { u, v, p in
            let k = t(v), top = sin(u * 2 * .pi)
            if Int((v * n).rounded()) > first { return Paint(top > -0.05 ? lash : lerp(c.skin, c.blush, 0.7) * 0.86, .skin) }
            var q = HeroFace.paint(p, c); let soft = c.skin * lerp(Vec3(1, 1, 1), c.blush, 0.55)
            q.color = lerp(q.color, soft, top > 0 ? 0.45 * smoothstep01((k - 0.5) / 0.2) + 0.50 * Drape.bump(k - 0.62, 0.08) : 0.35 * smoothstep01((k - 0.5) / 0.4)); return q
        }, bind: { p, _, _ in HeroFace.bind(p) }, morph: { p, u, v, m in
            let k = t(v); if k <= 0 { return HeroFace.pull(p, m) }
            let a = u * 2 * .pi; return Self.lid(s, a, k, m) - p + HeroFace.pull(p, m) * (1 - k) * (1 - k)
        }) { u, v in Self.lid(s, u * 2 * .pi, t(v), nil) }
        // Lashes: a dark line that thickens to a flick at the outer corner.
        func line(_ v: Float, _ move: FaceMove?) -> Vec3 {
            var p = Self.lid(s, lerp(.pi * 0.96, -0.06, v), 1, move); p.z -= 0.0007
            return p + Vec3(s * 0.0018, 0.0004, 0.0004) * smoothstep01((v - 0.86) / 0.14)
        }
        sheet(5, fine ? 18 : 9, exact: true, paint: { _, _, _ in Paint(lash, .hair) }, bind: { _, _, _ in Self.on(.head) }, morph: { _, _, v, m in line(v, m) - line(v, nil) }) { u, v in
            let a = u * 2 * .pi, r = 0.00135 * powf(max(sin(powf(v, 1.5) * .pi), 0), 0.6) + 0.0002; return line(v, nil) + Vec3(cos(a) * r * 0.5, sin(a) * r, 0.4 * r)
        }
        guard fine else { return }
        for i in 0..<9 {                                                                       // single lashes, longest outside
            let v = 0.36 + Float(i) / 8 * 0.60, p = line(v, nil), long = lerp(0.0014, 0.0030, Float(i) / 8), lean = Vec3(s * lerp(0.10, 0.95, Float(i) / 8), 0.55, -0.55).unit, end = p + lean * long + Vec3(0, long * 0.25, 0)
            bar([p, (p + end) * 0.5 - Vec3(0, long * 0.06, 0), end], [0.00055, 0.00040, 0.0001], sides: 3, steps: 2, exact: true, { _, _, _ in Paint(lash, .hair) }, { _, _, _ in Self.on(.head) }) { _, _, w, m in (line(v, m) - p) + (m == .blink ? Vec3(0, -long * 0.9 * w, 0) : .zero) }
        }
    }

    private mutating func brow(_ s: Float, _ c: HeroPalette) {
        let colour = lerp(c.hair, c.hairDeep, 0.70), fine = fine
        func line(_ v: Float) -> Vec3 { let x = lerp(0.0125, 0.0545, v); return HeroFace.at(x * s, 0.0172 + 0.0054 * sin(powf(v, 1.25) * .pi * 0.92) - 0.0012 * v) }
        func move(_ v: Float, _ m: FaceMove) -> Vec3 {
            let inner = 1 - smoothstep01(v * 1.5), outer = smoothstep01((v - 0.35) / 0.65)
            return switch m {
            case .lift: Vec3(0, 0.0098, 0.0008); case .plead: Vec3(-s * 0.0010 * inner, 0.0105 * inner - 0.0045 * outer, 0.0002); case .scowl: Vec3(-s * 0.0042 * inner, -0.0088 * inner + 0.0016 * outer, -0.0010)
            case .blink: Vec3(0, -0.0008, 0); case .squint: Vec3(0, -0.0012, 0); case .smile: Vec3(0, 0.0012, 0); default: .zero
            }
        }
        sheet(6, fine ? 20 : close ? 10 : 5, exact: true, paint: { u, v, _ in Paint(lerp(colour, c.hair, 0.25 + 0.35 * sin(v * 70 + u * 9) * (fine ? 1 : 0)), .hair) }, bind: { _, _, _ in Self.on(.head) }, morph: { _, _, v, m in move(v, m) }) { u, v in
            let a = u * 2 * .pi, r = lerp(0.0046, 0.0015, powf(v, 1.7)) * smoothstep01(v * 5 + 0.22) * (1 + (fine ? 0.05 * sin(v * 61) : 0)); return line(v) + Vec3(0, sin(a) * r, 0.0002 - (0.5 + 0.5 * cos(a)) * 0.0018)
        }
    }

    // MARK: Mouth

    /// How the lips move at angle `a` round the mouth, from his right corner over the top.
    private static func lipMove(_ a: Float, _ move: FaceMove?) -> Vec3 {
        let ca = cos(a), t = ca * ca, mid = 1 - t, up = sin(a) > 0
        return switch move {
        case .smile: Vec3(ca * 0.0072 * t, 0.0084 * powf(t, 1.3) - 0.0008 * mid, 0.0006 * mid)
        case .frown: Vec3(-ca * 0.0008 * t, -0.0072 * t + 0.0014 * mid, 0)
        case .smirk: ca < 0 ? Vec3(-0.0104 * t, 0.0142 * powf(t, 1.05) + (up ? 0.0030 * mid * min(t * 3.2, 1) : 0), 0) : Vec3(0.0010 * t, 0.0012 * t, 0)
        case .open: Vec3(-ca * 0.0034 * t, up ? 0.0012 * mid : -0.0012 * mid, 0)
        case .teeth: Vec3(0, (up ? 0.0052 * (1 - t * t * t) : -0.0020 * mid) * (ca > 0 ? 1 - 0.85 * smoothstep01(ca * 1.15) : 1), 0)              // the lips part towards his crooked side
        case .purse: Vec3(-ca * 0.0080 * t, up ? 0.0005 * mid : -0.0005 * mid, -0.0044 * (1 - 0.35 * t))
        default: .zero
        }
    }
    /// Rings from the cheek (`t` 0) to the edge of the red (0.6), the line between the lips (1), and on inside.
    private static func lipPoint(_ a: Float, _ t: Float, _ move: FaceMove?) -> Vec3 {
        let ca = cos(a), sa = sin(a), f = HeroFace.mouthField, x2 = ca * ca, up = sa > 0
        if t < 0 { let w = Vec2(ca, sa) * f * (1 - t); return HeroFace.at(w.x, w.y + HeroFace.mouthAt) - Vec3(0, 0, 0.0004) }
        let line = 0.0014 * x2 - 0.0006 * cos(ca * .pi * 2) * (1 - x2), edge = Vec2(ca * f.x, sa * f.y), d = lipMove(a, move)
        let rim = Vec2(ca * 0.0222, line + (up ? 0.0001 : -0.0001)) + d.front, bow = 1 - 0.22 * Drape.bump(ca, 0.17), red = Vec2(ca * 0.0238, line + (up ? 0.0050 * bow : -0.0068) * powf(max(1 - x2, 0), 0.72)) + d.front * 0.86
        let into = max(t - 1, 0), q = t < 0.6 ? lerp(edge, red, t / 0.6) : lerp(red, rim, min((t - 0.6) / 0.4, 1)), k = clamp((t - 0.6) / 0.4, 0, 1), shrink = into > 0 ? 1 - 0.7 * smoothstep01((into - 1.1) / 0.9) : 1
        let w = Vec2(q.x * shrink, HeroFace.mouthAt + q.y * shrink), z = HeroFace.at(w.x, clamp(w.y, HeroFace.mouthAt - 0.017, HeroFace.mouthAt + 0.017)).z
        let full = powf(max(1 - x2 * x2, 0), 0.6), lip = (up ? 0.0022 : 0.0030) * sin(min(k * 0.86 + 0.14, 1) * .pi) * full * (t > 0.6 ? 1 : 0) + 0.0008 * Drape.bump(t - 0.58, 0.07) * full
        return Vec3(w.x, HeroBind.skull.y + w.y, z - 0.0002 - lip + d.z * smoothstep01(t / 0.6) + (into > 0 ? 0.0020 + 0.0100 * into : 0.0010 * smoothstep01((k - 0.7) / 0.3)))
    }
    private mutating func mouth(_ c: HeroPalette) {
        let stops: [Float] = fine ? [-0.18, 0, 0.18, 0.34, 0.47, 0.56, 0.60, 0.61, 0.70, 0.80, 0.90, 0.96, 1, 1, 1.4, 2] : [-0.18, 0, 0.35, 0.58, 0.61, 0.80, 1, 1, 2], n = Float(stops.count - 1), first = stops.firstIndex(of: 1)!, inside = Pal.hex(0x6A1A20)
        func ring(_ v: Float) -> Int { Int((v * n).rounded()) }
        func t(_ v: Float) -> Float { stops[ring(v)] }
        func bind(_ p: Vec3, _ a: Float, _ k: Float) -> SkinVertex { Self.on(.head, .jaw, k > 1.9 ? 0.4 : lerp(HeroFace.jaw(p), sin(a) < -0.02 ? (1 - 0.65 * powf(abs(cos(a)), 6)) : sin(a) < 0.02 ? 0.35 : 0.30 * powf(abs(cos(a)), 8), min(max(k, 0) / 0.6, 1))) }
        sheet(fine ? 36 : 20, stops.count - 1, facing: Vec3(0, 0, -1), exact: true, normal: { p, v, own in t(v) <= 0 ? HeroFace.normal(p.x, p.y - HeroBind.skull.y) : own }, paint: { u, v, p in
            let k = t(v); if ring(v) > first { return Paint(inside * (k > 1.2 ? 0.35 : 1), .matte, sway: 1) }
            var q = HeroFace.paint(p, c); let corner = powf(abs(cos(u * 2 * .pi)), 10); if k > 0.605 { q.color = lerp(lerp(q.color, c.lip, 0.66 - 0.3 * corner), c.lip * 0.55, smoothstep01((k - 0.88) / 0.12) * 0.7) } else { q.color = lerp(q.color, q.color * 0.9, corner * smoothstep01(k * 2 - 0.6)) }; return q
        }, bind: { p, u, v in bind(p, u * 2 * .pi, t(v)) }, morph: { p, u, v, m in
            let k = t(v), a = u * 2 * .pi; if k <= 0 { return HeroFace.pull(p, m) }
            return Self.lipPoint(a, k, m) - p + HeroFace.pull(p, m) * max(1 - k / 0.6, 0)
        }) { u, v in Self.lipPoint(u * 2 * .pi, t(v), nil) }
        // Teeth and tongue, out of sight until he opens it.
        for upper in [true, false] {
            let teeth = upper ? 8 : 6, fine = fine
            sheet(fine ? teeth * 3 : 10, fine ? 3 : 1, loop: false, facing: Vec3(0, 0, -1), exact: true, paint: { u, v, _ in let gap = fine ? abs((u * Float(teeth)).truncatingRemainder(dividingBy: 1) - 0.5) : 0; return Paint(Vec3(0.93, 0.90, 0.85) * (gap > 0.45 ? 0.80 : 1) * (upper ? 1 : 0.62), .eye, sway: upper ? 0.15 : 0.6) }, bind: { _, _, _ in Self.on(upper ? .head : .jaw) }, morph: { _, u, _, m in          // the row follows a grin a little, so that no dark corner opens
                let x = (u - 0.5) * 2, t = x * x; guard upper else { return .zero }; return m == .smile ? Vec3(x * 0.0024 * t, 0.0046 * t, 0) : m == .smirk && x < 0 ? Vec3(-0.0026 * t, 0.0092 * t, 0) : .zero
            }) { u, v in
                let x = (u - 0.5) * 2, gap = fine ? abs((u * Float(teeth)).truncatingRemainder(dividingBy: 1) - 0.5) : 0, w = x * (upper ? 0.0205 : 0.0170), base = HeroFace.at(w, HeroFace.mouthAt).z
                return Vec3(w, HeroBind.skull.y + HeroFace.mouthAt + (upper ? lerp(0.0075, -0.0022 + 0.0006 * smoothstep01((gap - 0.35) / 0.15), v) + x * x * 0.0022 : lerp(-0.0105, -0.0068, v) + x * x * 0.0015), base + 0.0048 + x * x * 0.0035 + 0.0008 * v)
            }
        }
        let z = HeroFace.at(0, HeroFace.mouthAt).z; ball(Vec3(0, HeroBind.skull.y + HeroFace.mouthAt - 0.0095, z + 0.027), Vec3(0.0135, 0.0045, 0.017), columns: 10, rows: 5, Paint(Pal.hex(0xA63C44), .matte, sway: 0.5), Self.on(.jaw))
    }

    // MARK: Hair

    /// One strand: a thin tapering sliver along a curve, dark at the root and lighter towards its tip. `soft` turns its shading towards the shape of the whole head, so that a mass of them shines as one.
    mutating func strand(_ at: (Float) -> Vec3, width: Float, thick: Float, out n: Vec3, tone: Float, lean: Float = 0, soft: Float = 0.62, _ c: HeroPalette, tip: Float = 0.3, steps: Int, sides: Int = 3, bind: (Vec3, Float) -> SkinVertex) {
        let base = UInt32(out.mesh.vertices.count), heart = HeroBind.skull, shades = [c.hairDeep, c.hair, c.hairLight]
        func put(_ p: Vec3, _ n: Vec3, _ v: Float) {                                          // roots lie in the shade of the hair above them
            let k = clamp(lerp(0.22, 1.0, smoothstep01(v * 1.9 + 0.05)) + 0.42 * v * v + tone * 0.34, 0, 2), i = min(Int(k), 1)
            out.mesh.vertices.append(MeshBuilder.vertex(p, n, Paint(lerp(shades[i], shades[i + 1], k - Float(i)), .hair, sway: 0.30 * (1 - smoothstep01(v * 2.2))))); out.skin.append(bind(p, v)); if faced { for m in FaceMove.allCases { out.moves[m.rawValue].append(.zero) } }
        }
        for r in 0...steps {
            let v = Float(r) / Float(steps), p = at(v), d = (at(min(v + 0.04, 1)) - at(max(v - 0.04, 0))).unit, up = n - d * simd_dot(n, d), y = up.length > 0.05 ? up.unit : simd_cross(d, simd_cross(Vec3(0, 0, 1), d)).unit, x = simd_cross(d, y), q = p - heart, round = (q - Vec3(0, min(q.y, 0.035), 0.004)).unit, whole = (round - d * simd_dot(round, d) * 0.8).unit
            if r == steps { put(p, (whole * soft + y * (1 - soft)).unit, 1); break }
            let f = (0.55 + 0.45 * smoothstep01(v * 3.2)) * (1 + (tip - 1) * powf(v * 1.12, 2)), w = width * max(f, 0.08), t = thick * max(f, 0.12)
            for k in 0..<sides {
                let a = (Float(k) / Float(sides) + 0.25) * 2 * .pi, o = x * cos(a) * w + y * (sin(a) * 0.75 + 0.25) * t, side = (x * cos(a) / w + y * sin(a) / t).unit
                put(p + o, (whole * soft + side * (1 - soft) + x * lean).unit, v)
            }
        }
        let s = UInt32(sides), last = base + UInt32(steps) * s
        for r in 0..<UInt32(steps) { for k in 0..<s {
            let a = base + r * s + k, b = base + r * s + (k + 1) % s
            if r + 1 == UInt32(steps) { out.mesh.indices += [a, last, b] } else { out.mesh.indices += [a, a + s, b, b, a + s, b + s] }
        } }
    }
    /// A clump of hair: strands side by side that part company towards their ends, none as long as the next.
    mutating func lock(_ p: [Vec3], width: Float, thick: Float, out n: Vec3, tone: Float, _ c: HeroPalette, tip: Float = 0.12, steps: Int = 5, strands: Int = 3, soft: Float = 0.62, seed: Float = 0, bind: (Vec3, Float) -> SkinVertex) {
        func wild(_ i: Int, _ k: Float) -> Float { let x = sin(Float(i) * 12.99 + seed * 7.23 + k * 78.2 + p[0].x * 911 + p[0].z * 577) * 437.58; return (x - x.rounded(.down)) * 2 - 1 }
        let long = simd_distance(p[0], p[p.count - 1])
        for i in 0..<strands {
            let o = strands == 1 ? 0 : (Float(i) / Float(strands - 1) - 0.5) * 1.5 + 0.16 * wild(i, 1), end = strands == 1 ? 1 : 1 - (0.13 + 0.13 * wild(i, 2)) * (1 - tip * 0.7), part = lerp(0.62, 1.0, tip) + 0.45 * wild(i, 3) * (1 - tip * 0.6), rise = 0.35 * wild(i, 4), curl = wild(i, 5) * long * 0.07 * (1 - tip * 0.8)
            let share = strands == 1 ? 1 : 1.42 / Float(strands) * (1 + 0.24 * wild(i, 6))
            strand({ v in
                let u = v * end, at = HeroSculpt.spline(p, u), d = (HeroSculpt.spline(p, min(u + 0.04, 1)) - HeroSculpt.spline(p, max(u - 0.04, 0))).unit, y = (n - d * simd_dot(n, d)).unit, x = simd_cross(d, y)
                return at + x * (width * o * lerp(0.80, part, v * v) + curl * v * v) + y * thick * (rise + (abs(o) > 0.5 ? -0.25 : 0))
            }, width: width * share, thick: thick * lerp(0.62, 0.9, min(share, 1)), out: n, tone: tone + 0.55 * wild(i, 7), lean: 0.16 * wild(i, 8), soft: soft, c, tip: lerp(0.26, 0.75, tip), steps: steps, bind: bind)
        }
    }
}
nonisolated extension SIMD3 where Scalar == Float { var front: Vec2 { Vec2(x, y) } }
