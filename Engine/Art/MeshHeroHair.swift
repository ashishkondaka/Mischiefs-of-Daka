import Foundation
import simd

/// Six hair styles, each combed out of layered clumps that follow the skull and then hang free. Whatever would poke through a hat is tucked under it.
nonisolated enum HeroHair {
    private static let heart = Vec3(0, 0.030, 0.004)
    /// A point `lift` metres above the skull, `a` round the head from the front to his right, `k` from the crown (0) to the hairline (1).
    static func root(_ a: Float, _ k: Float, _ lift: Float) -> Vec3 {
        let low = HeroFace.hairline(a), q = HeroFace.ring(a, lerp(0.1445, low, 1 - cosf(k * .pi / 2) * (1 - 0.18 * k))) - HeroBind.skull; return HeroBind.skull + q + (q - heart).unit * lift
    }
    /// Lets a tress run from `p` along `d`, close over the skull at first, then falling. `fall` is how heavy it is, `wind` where it is combed to.
    static func flow(_ p: Vec3, _ d: Vec3, long: Float, lift: (Float, Float), fall: Float, wind: Vec3 = .zero, steps: Int = 6) -> [Vec3] {
        var q = p - HeroBind.skull, v = d.unit, out = [p]; let step = long / Float(steps)
        for i in 1...steps {
            let u = Float(i) / Float(steps), n = (q - heart).unit, near = HeroFace.shell(q) < 1.25 && q.y > -0.05; v = v + (Vec3(0, -1, 0) * fall + wind) * (step * 14); if near { v -= n * simd_dot(v, n) * 0.92 }; v = v.unit; q += v * step
            let want = 1 + lerp(lift.0, lift.1, u) / 0.10, now = HeroFace.shell(q); if now < want { let c = Vec3(0, min(q.y, 0.045) * 0.92, 0.002), k = want / max(now, 0.3); q = c + (q - c) * k }
            out.append(q + HeroBind.skull)
        }
        return out
    }
    /// A clump of the fringe: from the root (angle from the front, height over the middle of the skull) in an arc over the forehead to a point of the face. `lift`: how far it stands off at the root, in the middle and at the tip.
    static func bang(from a: Float, _ high: Float, to tip: Vec2, lift: (Float, Float, Float), _ pressed: Float) -> [Vec3] {
        let end = atan2(tip.x, -HeroFace.local(tip.x, tip.y).z), y0 = high
        return (0...7).map { i in
            let u = Float(i) / 7, b = lerp(a, end, u * (1.15 - 0.15 * u)), y = lerp(y0, tip.y, u * (0.55 + 0.45 * u)), q = HeroFace.ring(b, y) - HeroBind.skull
            let off = (u < 0.5 ? lerp(lift.0, lift.1, smoothstep01(u * 2)) : lerp(lift.1, lift.2, smoothstep01(u * 2 - 1))) * (1 - 0.4 * pressed); return HeroBind.skull + q + (q - heart).unit * off
        }
    }
    /// Combed flat over the skull from `p` to `q`, `lift` metres above it.
    static func over(_ p: Vec3, _ q: Vec3, lift: Float) -> [Vec3] {
        (0...5).map { i in
            let r = lerp(p, q, Float(i) / 5) - HeroBind.skull
            if r.y < 0 {                                                                        // below the ears the head draws in towards the neck
                let s = HeroFace.ring(atan2(r.x, -r.z), max(r.y, -0.064)) - HeroBind.skull, wide = simd_length(Vec2(r.x, r.z)), k = max((simd_length(Vec2(s.x, s.z)) + lift) / max(wide, 1e-3), 1); return HeroBind.skull + Vec3(r.x * k, r.y, r.z * k)
            }
            let c = Vec3(0, min(r.y, 0.045) * 0.92, 0.002), now = max(HeroFace.shell(r), 0.2); return HeroBind.skull + c + (r - c) * max((1 + lift / 0.10) / now, 1)
        }
    }
    /// Free ends swing.
    static func bind(_ j: HeroJoint, _ v: Float, _ loose: Float) -> SkinVertex {
        let w = smoothstep01((v - 0.25) / 0.75) * loose; return w < 0.01 ? HeroSculpt.on(.head) : HeroSculpt.on(.head, j, w)
    }
    /// The joint a whole lock swings on, by where it ends.
    static func side(_ tip: Vec3) -> HeroJoint {
        let q = tip - HeroBind.skull; return q.z < -0.055 && abs(q.x) < 0.075 ? .hairFront : q.z > 0.045 ? .hairBack : q.x > 0 ? .hairR : .hairL
    }
}

/// How a hat sits, and how much room it leaves for hair. Hats are modelled a good deal larger and then fitted to his head.
nonisolated struct HeroHat {
    let kind: Headwear
    static let size: Float = 0.62, model = simd_float4x4.translation(Vec3(0, 1.052, 0.006)) * .rotX(0.15)
    static let fit = simd_float4x4.translation(HeroBind.skull + Vec3(0, 0.055, 0.008)) * .rotX(0.17) * .scale(Vec3(repeating: size)) * model.inverse
    private static let unfit = (fit * model).inverse
    func tuck(_ p: Vec3) -> Vec3 {
        let q = Self.unfit.point(p), room: Float
        switch kind {
        case .bare: return p
        case .flowerCrown: room = lerp(0.010, 0.2, smoothstep01(abs(q.y - 0.045) / 0.045))
        case .leafHood: let r = p - HeroBind.skull; room = lerp(0.2, 0.007, smoothstep01((max(r.y - 0.045, r.z * 0.9 + 0.030) + 0.012) / 0.03))
        default: room = lerp(0.2, 0.005, smoothstep01((q.y + 0.020) / 0.030))
        }
        let r = p - HeroBind.skull, c = Vec3(0, min(r.y, 0.045) * 0.9, 0.002), most = 1 + room / 0.10, now = HeroFace.shell(r); return now > most ? HeroBind.skull + c + (r - c) * (most / now) : p
    }
}

nonisolated extension HeroSculpt {
    /// Root (angle, height), where the tip ends on the face (metres from the middle of the skull), width, how far the tip stands off the skin.
    private static let bangs: [(root: Float, high: Float, tip: Vec2, wide: Float, off: Float)] = [
        (-0.62, 0.116, Vec2(-0.078, 0.006), 0.0135, 0.010), (-0.50, 0.124, Vec2(-0.063, 0.017), 0.0150, 0.007), (-0.50, 0.112, Vec2(-0.0660, -0.016), 0.0066, 0.0090),        // to his left of the parting
        (-0.40, 0.120, Vec2(-0.048, 0.026), 0.0140, 0.006), (-0.62, 0.122, Vec2(-0.031, 0.008), 0.0160, 0.008),
        (-0.66, 0.115, Vec2(-0.016, 0.022), 0.0140, 0.006), (-0.52, 0.126, Vec2(-0.002, 0.002), 0.0155, 0.009), (-0.50, 0.114, Vec2(0.0095, -0.024), 0.0066, 0.0105),           // across
        (-0.44, 0.121, Vec2(0.015, 0.023), 0.0145, 0.006), (-0.36, 0.130, Vec2(0.031, 0.0065), 0.0165, 0.009), (-0.28, 0.121, Vec2(0.040, 0.027), 0.0145, 0.006),
        (-0.20, 0.131, Vec2(0.056, 0.003), 0.0160, 0.009), (-0.06, 0.121, Vec2(0.059, 0.020), 0.0140, 0.006), (0.02, 0.131, Vec2(0.071, -0.008), 0.0150, 0.010),
        (0.20, 0.124, Vec2(0.076, 0.018), 0.0135, 0.007)]
    private mutating func tress(_ path: [Vec3], width: Float, thick: Float, tone: Float, tip: Float = 0.10, loose: Float = 0.8, steps: Int = 5, strands: Int = 3, seed: Float, _ hat: HeroHat, _ c: HeroPalette) {
        let p = path.map(hat.tuck), side = HeroHair.side(p[p.count - 1]), m = p[p.count / 2] - HeroBind.skull; lock(p, width: width, thick: thick, out: Vec3(m.x, max(m.y - 0.02, 0) * 1.1 + 0.01, m.z).unit, tone: tone, c, tip: tip, steps: steps, strands: strands, seed: seed) { _, v in HeroHair.bind(side, v, loose) }
    }
    /// The dark underlayer that closes the head.
    private mutating func scalp(_ thick: Float, _ c: HeroPalette, _ hat: HeroHat, dark: Float = 0.55, down: Float = 6) {
        let fine = fine
        sheet(fine ? 40 : 28, fine ? 10 : 8, exact: true, paint: { u, v, _ in Paint(lerp(c.hair, c.hairDeep, clamp(dark + 0.25 * sin(u * 2 * .pi * 13 + v * 3), 0, 1)), .hair) }, bind: { _, _, _ in Self.on(.head) }) { u, v in
            let a = u * 2 * .pi; return hat.tuck(HeroHair.root(a, v, thick * (1 - powf(v, down)) + 0.0006 + (fine ? 0.0009 * sin(a * 13 + v * 3) * v : 0)))
        }
    }
    /// Clumps strewn evenly over the head from the crown down to the hairline, each combed by `style`.
    private static func strew(_ count: Int, from: Float = 0.06, _ style: (_ i: Int, _ a: Float, _ k: Float, _ away: Vec3, _ round: Vec3) -> Void) {
        for i in 0..<count {
            let k = lerp(from, 0.985, sqrtf((Float(i) + 0.5) / Float(count))), a = wrapAngle(Float(i) * 2.39996), p = HeroHair.root(a, k, 0), away = (HeroHair.root(a, min(k + 0.04, 1.02), 0) - HeroHair.root(a, k - 0.04, 0)).unit
            style(i, a, k, away, simd_cross(away, (p - HeroBind.skull).unit).unit)
        }
    }

    mutating func hair(_ o: Outfit, _ c: HeroPalette) {
        let hat = HeroHat(kind: o.headwear), pi = Float.pi, bare = o.headwear == .bare || o.headwear == .flowerCrown; var r = SeededRandom(7), all: [(path: [Vec3], w: Float, t: Float, tone: Float, tip: Float, loose: Float, steps: Int, strands: Int)] = []
        func some(_ k: Float) -> Float { r.range(-k, k) }
        func add(_ path: [Vec3], _ w: Float, _ t: Float, tone: Float, tip: Float = 0.10, loose: Float = 0.8, steps: Int = 5, strands: Int = 3) { all.append((path, w, t, tone, tip, loose, fine ? steps : max(3, steps * 2 / 3), fine ? strands : close ? max(2, strands / 2) : 2)) }
        let many: Float = fine ? 1 : close ? 0.55 : 0.30, fat = 1 / sqrtf(many) * (close ? 1 : 1.1)
        func n(_ x: Int) -> Int { max(6, Int(Float(x) * many)) }
        switch o.hair {
        case .fringe:                                                                         // tousled, parted on his left, swept over the brow
            scalp(0.0120, c, hat, down: 2.6)
            // Long locks in layers from the nape up to the crown, every layer over the roots of the one below.
            let layers: [(k: Float, count: Int, long: Float, lift: (Float, Float), w: Float)] = close ? [(0.93, 27, 0.060, (0.005, 0.009), 0.0108), (0.74, 28, 0.088, (0.008, 0.012), 0.0116), (0.50, 24, 0.108, (0.010, 0.015), 0.0122), (0.27, 22, 0.122, (0.013, 0.017), 0.0120), (0.09, 14, 0.118, (0.016, 0.019), 0.0118)] : [(0.86, 11, 0.070, (0.006, 0.010), 0.027), (0.45, 9, 0.105, (0.011, 0.016), 0.031), (0.10, 6, 0.110, (0.016, 0.019), 0.029)]
            for (row, l) in layers.enumerated() { for i in 0..<l.count {
                let a = wrapAngle((Float(i) + 0.5 * Float(row % 2)) / Float(l.count) * 2 * pi + some(0.10)), k = clamp(l.k + some(0.05), 0.03, 0.96), front = smoothstep01((cos(a) - 0.35) / 0.40), nape = smoothstep01((-cos(a) - 0.1) / 0.5)
                if cos(a) > 0.10, l.k > 0.6 { continue }                                   // the temples stay clear
                let away = (HeroHair.root(a, min(k + 0.04, 1.02), 0) - HeroHair.root(a, max(k - 0.04, 0), 0)).unit, round = simd_cross(away, (HeroHair.root(a, k, 0) - HeroBind.skull).unit).unit
                add(HeroHair.flow(HeroHair.root(a, k, l.k > 0.6 ? -0.002 : 0.004), away + round * (0.35 + some(0.28)) + Vec3(0.55, 0.05, 0) * front, long: l.long * (1 - 0.18 * front) + 0.014 * nape + some(0.009), lift: (l.lift.0, l.lift.1 + 0.004 * r.range(0, 1)), fall: 0.50, wind: Vec3(some(0.28), 0, 0) + Vec3(sin(a), 0, -cos(a)) * (0.10 + 0.40 * nape * (row < 2 ? 1 : 0.4))), l.w * (1 + some(0.22)), close ? 0.0054 : 0.0086, tone: some(0.30), tip: 0.08, loose: 0.55 + 0.4 * nape, steps: row < 2 ? 4 : 5, strands: row < 2 ? 3 : 4)
            } }
            // The fringe grows from the parting on his left and falls across to his right in clumps of its own length, some down to the brows. Two thin strands hang free: one between
            // the brows, one past the corner of his left eye. Eyes stay clear: over them nothing ends lower than the brow.
            for (i, b) in (close ? Self.bangs : Self.bangs.filter { $0.wide > 0.0085 }).enumerated() {
                add(HeroHair.bang(from: b.root, b.high, to: b.tip, lift: (b.root < -0.45 ? -0.002 : 0.010, 0.0165 + 0.0012 * Float(i % 3), b.off), bare ? 0 : 0.5), b.wide * (close ? 1 : 1.5), b.wide > 0.0085 ? 0.0062 : 0.0040, tone: 0.10 + some(0.55), tip: b.wide > 0.0085 ? 0.16 : 0.10, loose: b.wide > 0.0085 ? 0.55 : 0.85, steps: 5, strands: b.wide > 0.0085 ? 4 : 2)
            }
            for i in 0..<(close ? 13 : 7) {                                                    // shorter hair under it closes the brow and the temples
                let u = Float(i) / (close ? 12 : 6) * 2 - 1, a = u * 1.16, s: Float = u < -0.30 ? -1 : 1
                add(HeroHair.flow(HeroHair.root(a, 0.80, 0.003), Vec3(sin(a) + s * (0.36 + some(0.22)), -0.25, -cos(a)), long: 0.044 + some(0.011), lift: (0.0070, 0.0036), fall: 0.8, steps: 4), 0.0136 * (close ? 1 : 1.7), 0.0046, tone: -0.20 + some(0.35), tip: 0.06, loose: 0.3, steps: 3, strands: 3)
            }
            for i in 0..<(close ? 9 : 5) {                                                    // cowlicks that no comb has ever settled
                let a = lerp(-1.9, 1.9, Float(i) / (close ? 8 : 4)) + some(0.15), k = 0.12 + 0.07 * Float(i * 3 % 5), p = HeroHair.root(a, k, 0.004), away = (HeroHair.root(a, k + 0.05, 0) - p).unit, high = 0.013 + 0.003 * Float(i % 3)
                add(HeroHair.flow(p, away + Vec3(a < -1 ? 0.10 : 0.45, 0.30, 0.25 + some(0.3)), long: 0.066 + some(0.012), lift: (0.012, high + 0.012), fall: 0.10, wind: Vec3(0.12, 0, 0)), 0.0100 * (close ? 1 : 1.6), 0.0046, tone: 0.10 + some(0.4), tip: 0.05, loose: 0.7)
            }
            if close { for s in [Float(1), -1] { for i in 0..<2 { add(HeroHair.flow(HeroHair.root(s * (1.18 + 0.16 * Float(i)), 0.80, 0.001), Vec3(s * 0.2, -1, -0.10), long: 0.064 - 0.010 * Float(i), lift: (0.004, 0.0045), fall: 0.8, wind: Vec3(-s * 0.1, 0, 0.10)), 0.0085, 0.0045, tone: some(0.5), tip: 0.05, loose: 0.8) } } }      // before the ears
        case .bob:
            scalp(0.0150, c, hat, down: 2.2)
            Self.strew(n(74)) { i, a, k, away, _ in
                let front = smoothstep01((cos(a) - 0.50) / 0.25); if front > 0.4, k > 0.12 { return }
                let start = HeroHair.root(a, k, 0.006 + 0.005 * (1 - k)), low: Float = -0.106 + some(0.004), long = max((start.y - HeroBind.skull.y - low) * 1.03, 0.05)
                add(HeroHair.flow(start, away + Vec3(sin(a) * 0.5 * front, -0.2, 0.6 * front), long: long, lift: (0.010 + 0.004 * (1 - k), 0.011 + 0.003 * (1 - k)), fall: 1.1, wind: Vec3(-sin(a), 0, cos(a) * 0.6) * 0.30 + Vec3(sin(a) * 0.6, 0, 0.7) * front, steps: 9), 0.0210 * fat, 0.0070 * fat, tone: some(0.6), tip: 0.62, loose: 0.75, steps: 7, strands: 4)
            }
            for i in 0..<(close ? 11 : 6) { let x = (Float(i) / (close ? 10 : 5) - 0.5) * 2; add(HeroHair.flow(HeroHair.root(x * 0.95, 0.42, 0.009), Vec3(x * 0.25, 0.1, -1), long: 0.112 + 0.010 * x * x, lift: (0.015, 0.0090), fall: 0.9), 0.0150 * (close ? 1 : 1.5), 0.0055, tone: 0.2 + some(0.5), tip: 0.70, loose: 0.4, strands: 4) }
        case .curls:
            scalp(0.009, c, hat, down: 3)
            Self.strew(n(122), from: 0.0) { i, a, k, away, round in
                let low = smoothstep01((k - 0.74) / 0.16) * smoothstep01(-cos(a) * 2.2 - 0.3)             // at the nape they are small and lie close, so that none hangs down the neck like a claw
                let start = HeroHair.root(a, k - 0.05 * low, 0.006), out = (start - HeroBind.skull - Vec3(0, 0.03, 0)).unit, turn: Float = i % 2 == 0 ? 1 : -1, big = (0.0128 + some(0.0020)) * (1 - 0.26 * low), hang = lerp(0.35, 1, k)
                let path = (0...8).map { j -> Vec3 in let u = Float(j) / 8, w = u * 2 * pi * 1.5 + Float(i), g = big * (0.55 + 0.6 * sin(min(u * 1.2, 1) * pi * 0.5)); return start + out * (0.006 + g * (1 + sin(w)) * 0.9) + round * (cos(w) * g * turn) + away * (lerp(0.012, 0.040, k) * (1 - 0.60 * low) * u) - Vec3(0, 0.016 * u * u * hang * (1 - low), 0) }
                add(path, 0.0094 * fat, 0.0082 * fat, tone: some(0.8), tip: 0.35, loose: 0.35, steps: 9, strands: 2)
            }
        case .braids:
            scalp(0.0075, c, hat)
            for s in [Float(1), -1] {
                let e = Vec3(0.080 * s, -0.034, 0.044)
                for i in 0..<(close ? 15 : 7) {                                                // combed from the parting to the plait behind the ear
                    let u = Float(i) / (close ? 14 : 6), a = s * lerp(0.16, 2.95, u), p0 = HeroHair.root(s * lerp(0.10, 2.95, u), lerp(0.74, 0.98, u * u) * (u < 0.7 ? 1 : 0.9), 0.007), m0 = HeroHair.root(lerp(a, s * 1.75, 0.45), lerp(0.62, 0.92, u), 0.0125)
                    add([p0, lerp(p0, m0, 0.5) + (lerp(p0, m0, 0.5) - HeroBind.skull).unit * 0.007, m0, HeroHair.root(lerp(a, s * 1.95, 0.8), 0.94, 0.011), HeroBind.skull + e], 0.0135 * (close ? 1 : 1.7), 0.0065, tone: some(0.6), tip: 0.5, loose: 0, steps: 6, strands: 4)
                }
                for i in 0..<(close ? 12 : 5) {                                                // and over the whole back of the head from the parting down the middle
                    let u = Float(i) / (close ? 11 : 4) * 1.62 - 0.62, p = HeroHair.root(u < 0 ? 0 : .pi, abs(u) * (u < 0 ? 1 : 0.90), 0) - Vec3(s * 0.006, 0, 0)
                    add(HeroHair.over(p, HeroBind.skull + e + Vec3(0, 0.012 - 0.030 * max(u, 0), 0), lift: 0.0085), 0.0150 * (close ? 1 : 2), 0.0050, tone: some(0.5), tip: 0.55, loose: 0, steps: 6, strands: 4)
                }
                let path = [e, Vec3(0.100 * s, -0.095, 0.040), Vec3(0.121 * s, -0.165, 0.010), Vec3(0.116 * s, -0.232, -0.066), Vec3(0.102 * s, -0.290, -0.106)].map { $0 + HeroBind.skull }, links = close ? 15 : 8
                for i in 0..<links {
                    let u = Float(i) / Float(links - 1), p = Self.spline(path, u), d = (Self.spline(path, min(u + 0.05, 1)) - Self.spline(path, max(u - 0.05, 0))).unit, w: Float = i % 2 == 0 ? 1 : -1, x = simd_cross(d, Vec3(s * 0.6, 0, -0.8)).unit, g: Float = lerp(0.0135, 0.0095, u) * (close ? 1 : 1.4)
                    lock([p + x * w * g * 0.80 - d * 0.017, p + x * w * g * 0.50 + simd_cross(x, d) * 0.004, p - x * w * g * 0.35 + d * 0.021], width: g * 1.16, thick: g * 0.92, out: simd_cross(x, d), tone: some(0.6), c, tip: 0.5, steps: close ? 5 : 3, strands: fine ? 4 : 2, soft: 0.15, seed: Float(i)) { _, _ in Self.on(.head, s > 0 ? .hairR : .hairL, smoothstep01(u * 2.5)) }
                }
                let q = path[4], k = Self.on(s > 0 ? .hairR : .hairL)
                for i in 0..<(close ? 4 : 1) { let g = Float(i) * 1.6; lock([q, q + Vec3(cos(g) * 0.006, -0.014, sin(g) * 0.006), q + Vec3(cos(g) * 0.007, -0.036, sin(g) * 0.007 - 0.004)], width: 0.0065, thick: 0.005, out: Vec3(cos(g), 0, sin(g)), tone: 0.5, c, steps: 4, soft: 0.2) { _, _ in k } }
                band(0.0036, columns: 12, sides: 5, { _, _, _ in Paint(c.lining, .fabric) }, { _, _, _ in k }) { u in let w = u * 2 * .pi; return q + Vec3(cos(w) * 0.0078, -0.001, sin(w) * 0.0078) }
            }
            for i in 0..<(close ? 4 : 0) { let x: Float = [-0.030, -0.018, 0.018, 0.030][i], s: Float = x < 0 ? -1 : 1; add(HeroHair.flow(HeroHair.root(x * 11, 0.93, 0.006), Vec3(s * 0.7, 0, -0.6), long: 0.044 + 0.006 * Float(i % 2), lift: (0.008, 0.007), fall: 0.9, wind: Vec3(s * 0.3, 0, 0)), 0.0062, 0.0040, tone: some(0.6), tip: 0.05, loose: 0.7) }      // loose wisps
        case .tuft:
            scalp(0.0034, c, hat, dark: 0.60)
            Self.strew(n(120), from: 0.86) { i, a, k, away, round in                            // cropped sides: short hairs that lie close, never past the hairline
                if cos(a) > 0.55 { return }; let lean = round * some(0.005); add([0, 1, 2, 3].map { (j: Int) -> Vec3 in let v = Float(j) / 3; return HeroHair.root(a, k + 0.10 * v, lerp(-0.001, 0.0024, min(v * 2, 1))) + lean * v }, 0.0062 * fat, 0.0014 * fat, tone: -2.1 + some(0.25), tip: 0.10, loose: 0, steps: 3, strands: 2)
            }
            for i in 0..<(close ? 48 : 20) {                                                   // springs up from the brow and falls back to one side
                let row = i / (close ? 6 : 4), x = (Float(i % (close ? 6 : 4)) / (close ? 5 : 3) - 0.5) * 2, back = Float(row) / (close ? 5 : 3), s = 0.90 - 0.78 * back, p = HeroHair.root(s < 0 ? .pi : 0, abs(s), 0.002) + Vec3(x * lerp(0.050, 0.044, min(back, 1)), -0.012 * x * x, 0.012 * x * x), high = lerp(0.046, 0.020, min(back, 1)) * (1 - 0.25 * x * x) + some(0.003)
                let down = max(back - 0.7, 0) * 1.3                                             // past the crown they lie along the back of the head
                add([p, p + Vec3(x * 0.004, high * 0.6 - 0.004 * down, -0.010 + 0.012 * back), p + Vec3(x * 0.010 + 0.004, high - 0.012 * down, 0.004 + 0.010 * back), p + Vec3(x * 0.014 + 0.012, high * 0.96 - 0.034 * down, 0.028 + 0.004 * back), p + Vec3(x * 0.016 + 0.018, high * 0.55 - 0.062 * down, 0.052 - 0.008 * back)], 0.0118 * (close ? 1 : 1.5), 0.0060, tone: some(0.7), tip: 0.08, loose: 0.35, steps: 5, strands: 5)
            }
        case .coils:
            scalp(0.008, c, hat, dark: 0.7)
            let count = fine ? 172 : close ? 70 : 28
            for i in 0..<count {
                let k = sqrtf((Float(i) + 0.5) / Float(count)) * 0.98, a = wrapAngle(Float(i) * 2.39996), edge = smoothstep01((1 - k) / 0.30), p = hat.tuck(HeroHair.root(a, k, lerp(0.006, 0.026, edge) + some(0.002))), out = (p - HeroBind.skull - Vec3(0, 0.02, 0)).unit, big = (lerp(0.0112, 0.0172, edge) + some(0.0016)) * sqrtf(172 / Float(count)), tone = clamp(0.40 + some(0.45) + out.y * 0.25, 0, 1), t = simd_float4x4.alignUp((out + Vec3(some(1), some(1), some(1)) * 0.75).unit)
                strand({ v in let g = v * 2 * .pi * 1.45 + Float(i), w = big * (0.86 - 0.46 * v); return hat.tuck(p + t.direction(Vec3(cos(g) * w, big * (v * 1.7 - 0.6), sin(g) * w))) }, width: big * 0.36, thick: big * 0.34, out: out, tone: tone * 1.6 - 1.1, soft: 0.45, c, tip: 0.8, steps: fine ? 11 : 7) { _, _ in Self.on(.head) }       // each puff is one tight coil
            }
        }
        for (i, l) in all.enumerated() { tress(l.path, width: l.w, thick: l.t, tone: l.tone, tip: l.tip, loose: l.loose, steps: l.steps, strands: l.strands, seed: Float(i), hat, c) }
    }
}
