import Foundation
import simd

/// The scarf and the Lantern Key.
nonisolated extension HeroSculpt {
    // MARK: Scarf

    /// Knit pattern at `along` (metres from the knot) and `across` (-1...1): 0 base, 1 deep, 2 light.
    private static func knit(_ p: ScarfPattern, _ along: Float, _ across: Float) -> Int {
        switch p {
        case .plain: 0
        case .banded: { let x = (along / 0.150 + 10).truncatingRemainder(dividingBy: 1); return x < 0.26 ? 2 : x > 0.34 && x < 0.44 ? 1 : 0 }()
        case .dots: { let row = floor(along / 0.052), x = along / 0.052 - row - 0.5, y = (across * 1.5 + (Int(row) % 2 == 0 ? 0 : 0.5)); return hypotf(x, y - y.rounded()) < 0.30 ? 2 : 0 }()
        case .zigzag: { let z = abs((across * 1.5 + 10).truncatingRemainder(dividingBy: 1) - 0.5) * 2, x = ((along + z * 0.036) / 0.085 + 10).truncatingRemainder(dividingBy: 1); return x < 0.34 ? 2 : x > 0.60 && x < 0.80 ? 1 : 0 }()
        }
    }
    mutating func scarf(_ o: Outfit, _ c: HeroPalette) {
        let tones = [c.scarf, c.scarfDeep, c.scarfLight], shine: Float = o.scarfGlows ? 1 : 0
        func wool(_ along: Float, _ across: Float, _ lit: Float) -> Paint { let k = Self.knit(o.scarfPattern, along, across); return Paint(tones[k], .fabric, emissive: shine * lit * (k == 2 ? 1.5 : k == 1 ? 0.35 : 0.8)) }
        // Two loose turns round the neck
        for (i, r) in [(Float(0), Float(1)), (1, 0.90)] {
            func ring(_ u: Float) -> Vec3 {
                let a = u * 2 * .pi, w = 0.006 * sin(a * 3 + i * 2) + 0.003 * sin(a * 7 + i); return Vec3(sin(a) * ((0.082 + 0.004 * (1 - i)) * r + w * 0.5), 1.271 + i * 0.025 - (cos(a) > 0 ? 0.014 : 0.006 + 0.004 * i) * cos(a) * (1 - i * 0.4) + w + 0.008 * sin(a + 0.7) * (i * 2 - 1), -cos(a) * (0.074 * r + w * 0.5) + 0.012)
            }
            sheet(46, 10, paint: { u, v, _ in { var q = wool(u * 0.52 + i * 0.2, cos(v * 2 * .pi), 0.22); if Self.knit(o.scarfPattern, u * 0.52 + i * 0.2, cos(v * 2 * .pi)) == 1 { q.color = lerp(c.scarf, c.scarfDeep, 0.25) }; return q }() }, bind: { p, _, _ in Self.on(.chest, .neck, smoothstep01((p.y - 1.262) / 0.05) * 0.7) }) { u, v in
                let p = ring(u), d = (ring(u + 0.01) - ring(u - 0.01)).unit, y = (Vec3.up - d * d.y).unit, x = simd_cross(d, y), b = v * 2 * .pi, fold = 1 + 0.13 * sin(b * 3 + u * 9) + 0.05 * sin(u * 2 * .pi * 9 + b)
                return p + (x * cos(b) * 0.0265 + y * sin(b) * 0.0205) * fold
            }
        }
        // Knot
        let knot = HeroBind.scarf + Vec3(0, 0.004, -0.010)
        sheet(16, 10, paint: { u, v, _ in wool(v * 0.09, cos(u * 2 * .pi), 0.3) }, bind: { _, _, _ in Self.on(.chest) }) { u, v in let a = u * 2 * .pi, b = (v - 0.5) * .pi; return knot + Vec3(cos(b) * cos(a) * 0.026, sin(b) * 0.025, cos(b) * sin(a) * 0.021) * (1 + 0.10 * sin(a * 3 + v * 5)) }
        ribbon(length: Float(HeroJoint.scarfLinks) * HeroBind.scarfLink, wide: (0.034, 0.062), shift: Vec3(0.006, 0, 0), rows: 54, tassels: 7) { along, across in wool(along, across, lerp(0.35, 1.0, along / 0.98)) }
        ribbon(length: 0.37, wide: (0.030, 0.045), shift: Vec3(-0.030, -0.014, 0), rows: 20, tassels: 5) { along, across in wool(along + 0.05, across, 0.45) }
        _ = c
    }
    /// A hanging end, thick enough to have two sides, with a fringe.
    private mutating func ribbon(length: Float, wide: (Float, Float), shift: Vec3, rows: Int, tassels: Int, paint: (Float, Float) -> Paint) {
        let root = HeroBind.scarf + shift
        func bind(_ z: Float) -> SkinVertex {
            let x = max(z / HeroBind.scarfLink - 0.5, 0), i = min(Int(x), HeroJoint.scarfLinks - 1), f = x - Float(i), j = min(i + 1, HeroJoint.scarfLinks - 1); return Self.on(HeroJoint.scarfStart + i, HeroJoint.scarfStart + j, i == j ? 0 : f)
        }
        func width(_ v: Float) -> Float { lerp(wide.0, wide.1, smoothstep01(v * 1.3)) * lerp(0.45, 1, smoothstep01(v * length / 0.075)) }
        // It comes gathered and closed out of the middle of the knot, whatever the wind does with it.
        func gather(_ v: Float) -> Float { 1 - smoothstep01(v * length / 0.075) }
        sheet(fine ? 14 : 8, rows, exact: false, paint: { u, v, _ in paint(v * length, cos(u * 2 * .pi)) }, bind: { _, _, v in bind(v * length) }) { u, v in
            let a = u * 2 * .pi, x = cos(a), ripple = 0.0050 * sin(x * 5 + v * 7) * smoothstep01(v * 4); let g = gather(v), end: Float = v == 0 ? 0 : 1
            return root - (shift + Vec3(0, -0.002, 0.012)) * g + Vec3(x * width(v) * end, ripple + sin(a) * (0.0062 + 0.0085 * g) * (1 - 0.35 * x * x) * end + 0.0012 * sin(v * length * 900), v * length)
        }
        for i in 0..<(fine ? tassels : close ? 4 : 0) {
            let x = (Float(i) + 0.5) / Float(fine ? tassels : 4) * 2 - 1, p = root + Vec3(x * wide.1 * 0.93, 0.0050 * sin(x * 5 + 7), length), k = bind(length), look = paint(length * 0.98, x)
            bar([p + Vec3(0, 0, -0.004), p + Vec3(x * 0.003, 0, 0.018), p + Vec3(x * 0.006, 0, 0.040)], [0.0040, 0.0056, 0.0040, 0.0010], sides: 5, steps: 4, look, k)
        }
    }

    // MARK: The Lantern Key

    /// One tooth, cast flat: `stations` run from the stem to its tip, each with its lower and upper edge as (out from the shaft, up the shaft). Two alike make a corner.
    private mutating func tooth(_ stations: [(Vec2, Vec2)], thick: Float, bevel: Float = 0.004, _ paint: (Float) -> Paint, _ k: SkinVertex, shift: Float = 0) {
        let near = close, h = thick / 2, b = near ? bevel : 0, o = HeroBind.bitOut, n = HeroBind.bitSide, base = HeroBind.staff
        sheet(near ? 8 : 4, stations.count - 1, exact: true, paint: { u, _, p in
            var q = paint(simd_dot(p - base, o)); if near, Int((u * 8).rounded()) % 4 < 2 { q.color *= 0.42; q.emissive *= 0.2 }; return q                      // the rim is dark, so the shape shows before any wall
        }, bind: { _, _, _ in k }) { u, v in
            let (l, t) = stations[Int((v * Float(stations.count - 1)).rounded())], c = Int((u * (near ? 8 : 4)).rounded()), w = t - l, len = simd_length(w), d = len > 1e-5 ? w / len * min(b, len * 0.45) : .zero
            let (q, x): (Vec2, Float) = near ? [(l, -h + b), (l, h - b), (l + d, h), (t - d, h), (t, h - b), (t, -h + b), (t - d, -h), (l + d, -h)][c % 8] : [(l, -h), (l, h), (t, h), (t, -h)][c % 4]
            return base + o * q.x * 1.16 + Vec3(0, q.y, 0) + n * (x + shift)
        }
    }
    /// A tooth given by its two edges, smoothed.
    private static func edges(_ low: [Vec2], _ high: [Vec2], _ count: Int) -> [(Vec2, Vec2)] {
        func at(_ p: [Vec2], _ t: Float) -> Vec2 { let q = spline(p.map { Vec3($0.x, $0.y, 0) }, t); return Vec2(q.x, q.y) }
        return (0...count).map { let t = Float($0) / Float(count); return (at(low, t), at(high, t)) }
    }
    private func onBit(_ out: Float, _ up: Float, _ side: Float = 0) -> Vec3 { HeroBind.staff + HeroBind.bitOut * out + Vec3(0, up, 0) + HeroBind.bitSide * side }

    mutating func staff(_ o: Outfit, _ c: HeroPalette) {
        let at = HeroBind.staff, k = Self.on(.staff), bark = Pal.hex(0x5E3E2A), light = Pal.hex(0x94704C), dark = Pal.hex(0x35231A)
        let brass = Paint(Pal.hex(0xD9AE62), .metal), deep = Paint(c.brassDark, .metal), wick = HeroBind.flame
        func wood(_ from: Float, _ to: Float, _ radii: [Float], rows: Int, bend: Float = 0.004, worn: Float = 0) {
            sheet(9, rows, paint: { u, v, p in let grain = 0.5 + 0.5 * sin(u * 2 * .pi * 3 + p.y * 24), y = p.y - at.y; return Paint(lerp(lerp(bark, dark, grain * 0.6), light, exp(-pow((y - worn) / 0.16, 2)) * 0.55), .bark) }, bind: { _, _, _ in k }) { u, v in
                let f = v * Float(radii.count - 1), i = min(Int(f), radii.count - 2), y = lerp(from, to, v), a = u * 2 * .pi + v * 5, r = lerp(radii[i], radii[i + 1], f - Float(i)) * (1 + 0.08 * sin(a * 3) + 0.04 * sin(y * 52))
                return at + Vec3(sin(y * 9) * bend + cos(a) * r, y, cos(y * 7) * bend + sin(a) * r)
            }
        }
        func collar(_ y: Float, _ r: Float = 0.021, _ tall: Float = 0.007, _ p: Paint? = nil) { turned([Vec2(r - 0.005, -tall), Vec2(r, -tall * 0.6), Vec2(r, tall * 0.6), Vec2(r - 0.005, tall)], .translation(at + Vec3(sin(y * 9) * 0.004, y, cos(y * 7) * 0.004)), columns: 12, p ?? brass, k) }
        func wrap(_ from: Float, _ to: Float) {
            let n = fine ? 16 : 6
            turned((0...n).map { let v = Float($0) / Float(n); return Vec2(0.0186 + (fine ? 0.0014 * abs(sin(v * .pi * 8)) : 0), lerp(from, to, v)) }, .translation(at), columns: 12, { _, v, _ in Paint(lerp(c.strap, c.glove, 0.5 + 0.5 * sin(v * .pi * 16)), .leather) }, k)
        }
        wood(-0.60, 0.385, [0.0150, 0.0160, 0.0168, 0.0165, 0.0162, 0.0175], rows: 25)
        wrap(-0.24, 0.0); collar(-0.25); collar(0.01); collar(-0.557, 0.023, 0.011); collar(0.345, 0.0235, 0.010); collar(0.31, 0.020, 0.004, deep)
        // The bow is one bent leaf with its veins
        let neck = at + Vec3(0, -0.572, 0), out = HeroBind.bitOut, side = HeroBind.bitSide
        func rim(_ u: Float) -> Vec3 { let a = u * 2 * .pi, y = 0.5 - 0.5 * cos(a), w = 0.098 * powf(abs(sin(a)), 0.9) * (1.10 - 0.36 * y) * (u < 0.5 ? 1 : -1); return neck + out * w - Vec3(0, y * 0.206, 0) }
        sheet(7, 32, paint: { _, v, _ in Paint(lerp(Pal.hex(0xB98C48), Pal.hex(0xE6C680), 0.5 + 0.5 * cos(v * 4 * .pi)), .metal, emissive: 0.08) }, bind: { _, _, _ in k }) { u, v in
            let v = v == 1 ? 0 : v, d = (rim(min(v + 0.01, 1)) - rim(max(v - 0.01, 0))).unit, y = simd_cross(d, side), a = u * 2 * .pi, thick: Float = 0.0135 + 0.003 * exp(-pow((v - 0.5) / 0.05, 2)); return rim(v) + (side * cos(a) * 0.95 + y * sin(a)) * thick
        }
        if close {
            bar([neck, neck + out * 0.007 - Vec3(0, 0.10, 0), neck - Vec3(0, 0.200, 0)], [0.0085, 0.0062, 0.0045], sides: 6, steps: 7, brass, k)
            for (s, y) in [(Float(1), Float(-0.045)), (-1, -0.070)] { let p = neck + Vec3(0, y, 0) + out * 0.005, q = neck + Vec3(0, y - 0.055, 0) + out * s * 0.086; bar([p, (p + q) * 0.5 - Vec3(0, 0.007, 0), q], [0.0052, 0.0045, 0.0040], sides: 5, steps: 4, brass, k) }
        }
        // The stem, and a bit with a tooth from each shore: a wave, a leaf, a little house with a light in it
        wood(0.550, 0.870, [0.0200, 0.0180, 0.0170, 0.0170, 0.0160], rows: 9, bend: 0, worn: 2)
        turned([Vec2(0.012, -0.024), Vec2(0.024, -0.016), Vec2(0.024, -0.002), Vec2(0.014, 0.008), Vec2(0.019, 0.018), Vec2(0.013, 0.032), Vec2(0, 0.042)], .translation(at + Vec3(0, 0.872, 0)), columns: 12, brass, k); collar(0.578, 0.025, 0.010)
        func corners(_ x: [(Float, Float)], _ y: Float) -> [(Vec2, Vec2)] { x.map { (Vec2($0.0, y - $0.1), Vec2($0.0, y + $0.1)) } }
        func enamel(_ tone: UInt32, _ much: Float) -> (Float) -> Paint { { Paint(lerp(lerp(Pal.hex(0xBE9150), Pal.hex(0xEBCB88), smoothstep01($0 / 0.20)), Pal.hex(tone), much), .metal, emissive: 0.22) } }
        let y0: Float = 0.618, y1: Float = 0.712, y2: Float = 0.784
        func up(_ x: [(Float, Float, Float)]) -> [(Vec2, Vec2)] { x.map { (Vec2($0.0, y2 + $0.1), Vec2($0.0, y2 + $0.2)) } }
        tooth(up([(-0.024, -0.196, 0.034), (0.060, -0.196, 0.034), (0.092, -0.170, 0.012)]), thick: 0.026, { _ in Paint(Pal.hex(0x9C7237), .metal, emissive: 0.05) }, k)
        tooth(Self.edges([Vec2(0.03, y0 - 0.032), Vec2(0.10, y0 - 0.044), Vec2(0.180, y0 - 0.040), Vec2(0.238, y0 - 0.006), Vec2(0.230, y0 + 0.044), Vec2(0.180, y0 + 0.044)], [Vec2(0.03, y0 + 0.030), Vec2(0.09, y0 + 0.010), Vec2(0.150, y0 - 0.002), Vec2(0.188, y0 + 0.004), Vec2(0.196, y0 + 0.026), Vec2(0.180, y0 + 0.044)], close ? 11 : 6), thick: 0.034, enamel(0x5F9A98, 0.38), k)
        tooth(Self.edges([Vec2(0.03, y1 - 0.013), Vec2(0.066, y1 - 0.029), Vec2(0.104, y1 - 0.029), Vec2(0.138, y1 - 0.013), Vec2(0.170, y1 + 0.007)], [Vec2(0.03, y1 + 0.013), Vec2(0.064, y1 + 0.029), Vec2(0.102, y1 + 0.031), Vec2(0.134, y1 + 0.019), Vec2(0.170, y1 + 0.007)], close ? 9 : 5), thick: 0.028, enamel(0x7E9A54, 0.38), k)
        tooth(up([(0.03, -0.012, 0.018), (0.100, -0.012, 0.018), (0.100, -0.012, 0.018), (0.100, -0.010, 0.064), (0.100, -0.010, 0.064), (0.158, -0.010, 0.108), (0.216, -0.010, 0.064), (0.216, -0.010, 0.064), (0.216, -0.010, 0.016), (0.216, -0.010, 0.016), (0.232, -0.010, 0.016)]), thick: 0.032, enamel(0, 0), k)
        tooth(up([(0.082, 0.046, 0.062), (0.158, 0.100, 0.121), (0.234, 0.046, 0.062)]), thick: 0.044, { _ in Paint(Pal.hex(0xB9603F), .metal, emissive: 0.20) }, k)
        if close {
            for s in [Float(-1), 1] {
                tooth(up([(0.143, 0.022, 0.056), (0.173, 0.022, 0.056)]), thick: 0, { _ in Paint(c.flame, .glow, emissive: 2.2) }, k, shift: s * 0.0165)
                bar([onBit(0.045, y1, s * 0.014), onBit(0.11, y1, s * 0.016), onBit(0.180, y1 + 0.005, s * 0.012)], [0.0030, 0.0036, 0.0016], sides: 5, steps: 3, deep, k)
            }
        }
        cage(o, c, at + wick, brass, deep); flame(c, at + wick)
    }

    /// The little house of the flame, in the shape chosen from the wardrobe. It sits in the shaft and holds both ends together.
    private mutating func cage(_ o: Outfit, _ c: HeroPalette, _ heart: Vec3, _ brass: Paint, _ dark: Paint) {
        let k = Self.on(.staff), glass = Paint(lerp(c.flame, Vec3(1, 1, 1), 0.35), .glow, emissive: 0.55), out = HeroBind.bitOut, side = HeroBind.bitSide
        func lathe(_ p: [Vec2], _ paint: Paint) { turned(p, .translation(heart), columns: 14, paint, k) }
        func p(_ r: Float, _ a: Float, _ y: Float) -> Vec3 { heart + Vec3(cos(a) * r, y, sin(a) * r) }
        lathe([Vec2(0, -0.106), Vec2(0.022, -0.104), Vec2(0.024, -0.092), Vec2(0.018, -0.086), Vec2(0.034, -0.076), Vec2(0.050, -0.062), Vec2(0.053, -0.054), Vec2(0.044, -0.050), Vec2(0, -0.048)], brass)
        lathe([Vec2(0, 0.050), Vec2(0.060, 0.050), Vec2(0.064, 0.056), Vec2(0.052, 0.066), Vec2(0.030, 0.076), Vec2(0.022, 0.090), Vec2(0.025, 0.098), Vec2(0.018, 0.106)], brass)
        switch o.lantern {
        case .classic:
            for i in 0..<6 { let a = Float(i) / 6 * 2 * .pi; bar([p(0.047, a, -0.054), p(0.066, a, -0.012), p(0.056, a, 0.054)], [0.0044, 0.0040, 0.0044], sides: 5, steps: 6, dark, k) }
        case .moon:
            sheet(30, 8, paint: { _, _, _ in brass }, bind: { _, _, _ in k }) { u, v in
                let t = lerp(-2.45, 2.45, u < 0.5 ? u * 2 : 2 - u * 2), a = v * 2 * .pi, r = 0.017 * sqrt(max(1 - pow(t / 2.5, 2), 0.004)), way = -out * cos(t) + Vec3(0, sin(t), 0)
                return heart + way * 0.066 + (side * cos(a) * 0.55 + way * sin(a)) * r + side * (u < 0.5 ? 1e-4 : -1e-4)
            }
        case .tulip:
            for i in 0..<6 {
                let a0 = Float(i) / 6 * 2 * .pi
                sheet(6, 8, loop: false, facing: Vec3(cos(a0), 0, sin(a0)), paint: { u, v, _ in v > 0.93 || abs(u - 0.5) > 0.42 ? brass : glass }, bind: { _, _, _ in k }) { u, v in
                    let w = (1 - powf(v, 3.2)) * 0.62; return p(0.030 + 0.034 * sin(powf(v, 0.7) * 2.5), a0 + (u - 0.5) * 2 * w, -0.056 + v * 0.074)
                }
            }
            for i in 0..<3 { let a = Float(i) / 3 * 2 * .pi + 0.3; bar([p(0.052, a, -0.054), p(0.068, a, 0), p(0.056, a, 0.054)], [0.0034, 0.0034, 0.0034], sides: 5, steps: 6, dark, k) }
        case .star:
            for i in 0..<5 {
                let a = Float(i) / 5 * 2 * .pi, d = Vec3(0, cos(a), 0) + out * sin(a), e = Vec3(0, -sin(a), 0) + out * cos(a), tip = heart + d * 0.088
                sheet(4, 1, exact: true, paint: { _, _, _ in glass }, bind: { _, _, _ in k }) { u, v in let w = u * 2 * .pi; return lerp(heart + d * 0.034 + e * cos(w) * 0.027 + side * sin(w) * 0.027, tip, v) }
                for q in [e * 0.0285, -e * 0.0285] { bar([heart + d * 0.036 + q, tip], [0.0036, 0.0026], sides: 4, steps: 1, brass, k) }
            }
            for i in 0..<4 { let a = Float(i) / 4 * 2 * .pi + 0.785; bar([p(0.048, a, -0.054), p(0.062, a, 0), p(0.056, a, 0.054)], [0.0032, 0.0032, 0.0032], sides: 5, steps: 5, dark, k) }
        }
    }

    /// A living flame: it has a joint of its own at the wick and burns upwards however the key is held.
    private mutating func flame(_ c: HeroPalette, _ heart: Vec3) {
        let k = Self.on(.lantern), hot = lerp(c.flame, Vec3(1, 1, 0.92), 0.55), foot = heart - Vec3(0, 0.040, 0)
        func tongue(_ p: Vec3, _ r: Float, _ tall: Float, _ lean: Vec3, _ core: Float) {
            sheet(9, 8, paint: { _, v, _ in Paint(lerp(lerp(hot, Vec3(1, 1, 0.94), core), c.flame, smoothstep01(v * (1.2 - core))), .glow, emissive: lerp(5.0, 3.0, v)) }, bind: { _, _, _ in k }) { u, v in
                let a = u * 2 * .pi, w = sin(powf(v, 0.55) * .pi) * r * (1 - 0.3 * v); return p + Vec3(cos(a) * w, v * tall, sin(a) * w) + lean * v * v
            }
        }
        tongue(foot, 0.027, 0.098, Vec3(0.004, 0, 0.004), 0.3)
        if close { tongue(foot + Vec3(0.012, 0, -0.008), 0.014, 0.060, Vec3(0.014, 0, -0.010), 0); tongue(foot + Vec3(-0.010, 0, 0.010), 0.013, 0.052, Vec3(-0.014, 0, 0.012), 0) }
    }
}
