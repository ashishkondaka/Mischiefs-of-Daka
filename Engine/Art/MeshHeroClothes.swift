import Foundation
import simd

/// What Daka wears over shirt and trousers: jacket, travelling cape, coat or tunic; belt, pouches, satchel.
nonisolated extension HeroSculpt {
    private static func wrap(_ a: Float) -> Float { a - floor(a) }
    /// Small creases of a fitted garment: across the waist, below the arms, over the shoulder blades.
    private static func creases(_ a: Float, _ y: Float) -> Float {
        let side = abs(sin(a * 2 * .pi)), back = max(-cos(a * 2 * .pi), 0)
        return 0.0022 * sin(y * 105 + sin(a * 2 * .pi * 2) * 1.8) * Drape.bump(y - 0.965, 0.045) * (0.35 + 0.65 * side) + 0.0020 * sin(y * 70 + a * 34) * Drape.bump(y - 1.12, 0.06) * side + 0.0016 * sin(a * 2 * .pi * 5 + y * 30) * back * Drape.bump(y - 1.06, 0.07)
    }

    // MARK: Shirt and sleeves

    private mutating func shirt(_ c: HeroPalette, from a0: Float, to a1: Float, laced: Bool = true) {
        let top: Float = 1.272
        sheet(max(6, Int((a1 - a0) * 60)), 20, loop: false, facing: Vec3(0, 0, -1), paint: { u, v, p in let a = lerp(a0, a1, u), slit = laced && p.y > 1.165 ? Drape.bump(a, 0.006 + 0.012 * (p.y - 1.165) / 0.1) : 0; return Paint(lerp(lerp(c.shirt * 0.93, c.shirt, 0.5 + 0.5 * sin(a * 90 + p.y * 14)), c.skin * 0.9, slit), slit > 0.5 ? .skin : .fabric) }, bind: { p, _, _ in Self.trunk(p) }) { u, v in
            let a = lerp(a0, a1, u), y = lerp(0.885, top - 0.024 * (0.5 + 0.5 * cos(a * 2 * .pi)), v); return Drape.trunk(a, y, 0.0038 - 0.0030 * smoothstep01((0.915 - y) / 0.012) + 0.0012 * sin(a * 110 + y * 20) * smoothstep01((1.2 - y) / 0.15) - (laced && y > 1.165 ? 0.0030 * Drape.bump(a, 0.008) : 0))
        }
        guard close, laced else { return }
        for i in 0..<3 { let y = 1.180 + Float(i) * 0.020; for x in [Float(1), -1] { let p = Drape.trunk(x * 0.017, y, 0.0056), q = Drape.trunk(-x * 0.017, y + 0.013, 0.0056); bar([p, (p + q) * 0.5 - Vec3(0, 0, 0.0014), q], [0.0011, 0.0013, 0.0011], sides: 4, steps: 3, Paint(c.strap, .leather), Self.trunk(p)) } }
        for x in [Float(1), -1] { let p = Drape.trunk(x * 0.017, 1.180, 0.0058); bar([p, p + Vec3(x * 0.004, -0.022, -0.003), p + Vec3(x * 0.007, -0.052, -0.001)], [0.0011, 0.0011], sides: 4, steps: 4, Paint(c.strap, .leather), Self.trunk(p)) }
    }
    /// A sleeve with a round shoulder; it may end in a rolled cuff.
    private mutating func sleeve(_ s: Float, to end: Float, ease: Float, rolled: Bool, _ cloth: Vec3, _ deep: Vec3, _ lining: Vec3, _ surface: Surface = .fabric, from start: Float = -0.080, cap: Vec3? = nil) {
        func fold(_ a: Float, _ t: Float) -> Float {
            0.0026 * sin(t * 120 + sin(a + 0.6) * 2.2) * Drape.bump(t - 0.255, 0.050) * (0.35 + 0.65 * max(sin(a), 0)) + 0.0020 * sin(a * 5 + t * 28 + s) * Drape.bump(t - 0.05, 0.08) + 0.0022 * sin(t * 95 - a * 1.5) * Drape.bump(t - end + 0.05, 0.05)
        }
        round(s, start, end, columns: 24, rows: Int(12 + (end - start - 0.08) * 60), paint: { u, t, _ in let a = u * 2 * .pi, h = fold(a, t), seam = Drape.bump(wrapAngle(a), 0.10) + 0.7 * Drape.bump(t - 0.016, 0.0024); if let cap, t < 0.188 { return Paint(cap * (t > 0.180 ? 0.62 : 0.94), surface) }; return Paint(lerp(lerp(cloth, deep, clamp(0.12 - h * 130, 0, 0.75)), deep, clamp(seam * 0.45, 0, 1)), surface) }) { a, t in ease * smoothstep01((t + 0.07) / 0.07) + fold(a, t) - 0.0011 * Drape.bump(t - 0.016, 0.003) }
        if rolled {
            for (k, at, w) in [(Float(0), end - 0.020, Float(0.030)), (1, end - 0.004, 0.022)] {
                round(s, at - w * 0.5, at + w * 0.5, columns: 24, rows: 7, paint: { u, t, _ in Paint(lerp(lining, lining * 0.78, 0.5 + 0.5 * sin(u * 2 * .pi * 3 + k * 2)), surface) }) { a, t in let x = (t - at) / (w * 0.5); return ease + (0.0066 - k * 0.0016 + 0.0010 * sin(a * 3 + k * 2 + s)) * sqrtf(max(1 - x * x, 0)) - 0.001 }
            }
            round(s, end - 0.012, end + 0.007, columns: 18, rows: 2, inside: true, paint: { _, _, _ in Paint(lining * 0.45, surface) }) { _, t in t > end ? 0.0045 : 0.0010 }
        }
    }

    // MARK: Jacket

    /// Half of the gap in front of an open jacket.
    private static let gap = HeroCurve([(0.90, 0.070), (0.98, 0.056), (1.08, 0.050), (1.16, 0.058), (1.22, 0.085), (1.27, 0.125)])
    private mutating func bodice(_ c: HeroPalette, cloth: Vec3, deep: Vec3, trim: Vec3, hem: Float, neck: Float, ease: Float, gap: @escaping (Float) -> Float, _ surface: Surface = .fabric) {
        func shape(_ u: Float, _ v: Float, _ sink: Float) -> Vec3 {
            let y0 = lerp(hem, neck, v), g = gap(y0), a = lerp(g, 1 - g, u), y = lerp(hem - 0.012 * (0.5 - 0.5 * cos(a * 2 * .pi)), neck - 0.018 * (0.5 + 0.5 * cos(a * 2 * .pi)), v); return Drape.trunk(a, y, ease + Self.creases(a, y) - sink)
        }
        panel(44, 24, thick: 0.0050, tuck: Vec2(0.012, 0.03), paint: { u, v, p in
            let y = p.y, a = lerp(gap(y), 1 - gap(y), u), h = Self.creases(a, y), seam = Drape.bump(Drape.apart(a, 0.26), 0.0028) + Drape.bump(Drape.apart(a, 0.74), 0.0028) + Drape.bump(Drape.apart(a, 0.5), 0.0026) + Drape.bump(y - 1.168, 0.0026) * smoothstep01((Drape.apart(a, 0) - 0.27) / 0.02)
            let worn = smoothstep01((0.030 - min(u, 1 - u)) / 0.012) * 0.5 + smoothstep01((0.05 - v) / 0.02) * 0.4; return Paint(lerp(lerp(lerp(cloth, deep, clamp(0.10 - h * 130, 0, 0.8)), deep * 0.9, clamp(seam, 0, 1) * 0.7), trim, worn * 0.35), surface)
        }, bind: { p, _, _ in Self.trunk(p) }, shape: shape)
        guard close else { return }
        for u in [Float(0.018), 0.982] {                                                     // stitched front edges
            let line = (0...12).map { shape(u, lerp(0.03, 0.97, Float($0) / 12), -0.0008) }; stitches(line, count: 26, out: Vec3(0, 0, -1), size: 0.0055, Paint(c.thread, .fabric)) { Self.trunk($0) }
        }
        stitches((0...20).map { shape(lerp(0.03, 0.97, Float($0) / 20), 0.045, -0.0008) }, count: 46, out: Vec3(0, 0, 1), size: 0.0055, Paint(c.thread, .fabric)) { Self.trunk($0) }
    }
    /// A soft collar that stands at the neck and folds over.
    private mutating func collar(_ cloth: Vec3, _ under: Vec3, _ surface: Surface, high: Float, open: Float, ease: Float = 0.006) {
        panel(30, 9, sides: true, top: false, hem: true, thick: 0.0040, tuck: Vec2(0.02, 0.06), paint: { u, v, _ in Paint(v < 0.40 ? under : lerp(cloth * 0.9, cloth, v), surface) }, bind: { p, _, _ in Self.mix(Self.trunk(p), Self.on(.chest), 0.35) }) { u, v, sink in
            let a = lerp(open, 1 - open, u), tip = 0.030 * smoothstep01((abs(u - 0.5) * 2 - 0.70) / 0.30), rise = min(v / 0.42, 1), fall = max(v - 0.42, 0) / 0.58, base = 1.250 - 0.016 * (0.5 + 0.5 * cos(a * 2 * .pi))
            let y = base + high * sin(rise * .pi / 2) - (high * 1.05 + tip) * fall * fall * 0.98 - 0.004 * fall, out = ease + 0.002 + (y > 1.262 ? 0.006 : 0) + 0.020 * sin(min(fall * 1.1, 1) * .pi / 2) + 0.004 * rise; let p = Drape.trunk(a, y, out - sink * (v < 0.42 ? -1 : 1)); return p
        }
    }
    mutating func jacket(_ c: HeroPalette) {
        shirt(c, from: -0.15, to: 0.15)
        for s in [Float(1), -1] { sleeve(s, to: 0.345, ease: 0.0085, rolled: true, c.cloth, c.clothDark, c.lining) }
        bodice(c, cloth: c.cloth, deep: c.clothDark, trim: c.trim, hem: 0.920, neck: 1.262, ease: 0.0100) { Self.gap($0) }
        collar(c.clothDark, c.lining, .fabric, high: 0.034, open: 0.115)
        for s in [Float(1), -1] { shoulderPatch(s, c) }
        guard close else { return }
        for s in [Float(1), -1] {
            flap(s > 0 ? 0.135 : 0.865, 1.108, Vec2(0.052, 0.030), 0.0125, c.clothDark, c.brass, .fabric, c)
            for i in 0..<4 { let y = 0.958 + Float(i) * 0.052, a = Self.gap(y) + 0.016, p = Drape.trunk(s > 0 ? a : 1 - a, y, 0.0115), n = (p - Vec3(0, y, 0.02)).unit; if s > 0 { stud(p, n, 0.0055, height: 0.45, Paint(c.brass, .metal), Self.trunk(p), columns: 9) } else { bar([p + Vec3(0.008, 0, -0.001), p - Vec3(0.004, 0, 0)], [0.0011, 0.0011], sides: 4, steps: 1, Paint(c.strap, .leather), Self.trunk(p)) } }
        }
        // Half belt across the back.
        band(0.0085, flat: 0.32, columns: 16, sides: 6, { _, _, _ in Paint(c.clothDark, .fabric) }, { p, _, _ in Self.trunk(p) }) { u in let q = u < 0.5 ? u * 2 : 2 - u * 2; return Drape.trunk(lerp(0.38, 0.62, q), 0.985 + (u < 0.5 ? 0.0006 : -0.0006), 0.0118) }
        for a in [Float(0.392), 0.608] { let p = Drape.trunk(a, 0.985, 0.0140); stud(p, Vec3(p.x, 0, p.z).unit, 0.0060, height: 0.45, Paint(c.brass, .metal), Self.trunk(p), columns: 9) }
    }
    /// Leather over the shoulder, where a strap or a staff rubs.
    private mutating func shoulderPatch(_ s: Float, _ c: HeroPalette) {
        guard close else { return }
        func at(_ u: Float, _ v: Float, _ sink: Float) -> Vec3 { let a = .pi + (u - 0.5) * 2.5 * (1 - 0.22 * v * v), t = lerp(0.004, 0.092, v); return Self.arm(s, a, t, 0.0118 - sink + 0.0006 * sin(u * 20 + v * 9)) }
        panel(10, 7, thick: 0.0040, tuck: Vec2(0.04, 0.05), facing: HeroBind.side(Vec3(0.7, 0.7, 0), s), paint: { u, v, _ in let e = max(abs(u - 0.5) * 2, v); return Paint(lerp(c.patch, c.patch * 0.76, clamp((e - 0.75) * 3, 0, 1)) * (0.95 + 0.07 * sin(u * 37 + v * 23)), .leather) }, bind: { _, _, v in Self.bindArm(s, lerp(0.004, 0.092, v)) }, shape: at)
        for (from, to) in [(Vec2(0.07, 0.05), Vec2(0.07, 0.90)), (Vec2(0.07, 0.90), Vec2(0.93, 0.90)), (Vec2(0.93, 0.90), Vec2(0.93, 0.05))] { stitches((0...6).map { let q = lerp(from, to, Float($0) / 6); return at(q.x, q.y, -0.0006) }, count: 11, out: HeroBind.side(Vec3(0.7, 0.7, 0), s), size: 0.0050, Paint(c.thread, .fabric)) { p in Self.bindArm(s, simd_dot(p - HeroBind.side(HeroBind.shoulder, s), HeroBind.side(HeroBind.armLine, s))) } }
    }
    /// A pocket flap with a button on the trunk.
    private mutating func flap(_ a: Float, _ y: Float, _ size: Vec2, _ out: Float, _ cloth: Vec3, _ button: Vec3, _ surface: Surface, _ c: HeroPalette) {
        let mid = Drape.trunk(a, y, 0), wide = size.x / (2 * .pi * simd_length(Vec2(mid.x, mid.z)))
        func at(_ u: Float, _ v: Float, _ sink: Float) -> Vec3 { let point = v > 0.5 ? 0.008 * (1 - abs(u - 0.5) * 2) * (v - 0.5) * 2 : 0; return Drape.trunk(a + (u - 0.5) * wide, y - v * size.y - point, out + 0.003 * v - sink) }
        panel(6, 4, thick: 0.0040, tuck: Vec2(0.05, 0.08), facing: Vec3(mid.x, 0, mid.z).unit, paint: { u, v, _ in Paint(cloth * (max(abs(u - 0.5) * 2, v) > 0.8 ? 0.82 : 1), surface) }, bind: { p, _, _ in Self.trunk(p) }, shape: at)
        let p = at(0.5, 0.78, -0.001); stud(p, Vec3(mid.x, 0, mid.z).unit, 0.0048, height: 0.45, Paint(button, .metal), Self.trunk(p), columns: 8)
    }

    // MARK: Hanging cloth

    /// Which flap joints carry a point at `a` round him; above `from` the body holds it, below `mid` the lower joints do.
    private static func hang(_ p: Vec3, _ a: Float, _ v: Float, from: Float, mid: Float, held: SkinVertex) -> SkinVertex {
        let n = HeroJoint.skirtSides, x = wrap(a) * Float(n), i = Int(x) % n, f = x - floor(x), j = (i + 1) % n, base = HeroJoint.skirt.rawValue
        let low = smoothstep01((v - mid + 0.14) / 0.28), flap = mix(on(base + i, base + j, f), on(base + n + i, base + n + j, f), low); return mix(held, flap, smoothstep01((v - from + 0.12) / 0.20))
    }
    /// A short travelling cape, open in front, over a waistcoat.
    mutating func cape(_ c: HeroPalette) {
        shirt(c, from: -0.12, to: 0.12)
        for s in [Float(1), -1] { sleeve(s, to: 0.330, ease: 0.0065, rolled: true, c.shirt, c.shirt * 0.74, c.shirt * 0.92, cap: c.cloth) }                                    // the cape's own cloth down to the elbow: a lifted arm reads as cape, never as a hole in it
        bodice(c, cloth: c.patch, deep: c.patch * 0.68, trim: c.trim, hem: 0.922, neck: 1.225, ease: 0.0085, gap: { 0.030 + 0.10 * smoothstep01(($0 - 1.08) / 0.15) }, .leather)
        if close { for i in 0..<4 { let y = 0.945 + Float(i) * 0.040, p = Drape.trunk(0.0, y, 0.0125); bar([Drape.trunk(-0.034, y, 0.0105), p, Drape.trunk(0.034, y, 0.0105)], [0.0024, 0.0024], sides: 4, steps: 4, Paint(c.strap, .leather), Self.trunk(p)); stud(p, Vec3(0, 0, -1), 0.0050, height: 0.4, Paint(c.brass, .metal), Self.trunk(p), columns: 8) } }
        func gap(_ v: Float) -> Float { 0.050 + 0.055 * v }
        func shape(_ u: Float, _ v: Float, _ sink: Float) -> Vec3 {
            let g = gap(v), a = lerp(g, 1 - g, u), n = Drape.around(a), wave = (0.0085 * sin(a * 2 * .pi * 9 + 0.6) + 0.0045 * sin(a * 2 * .pi * 14 + v * 2)) * v * v * (0.45 + 0.55 * abs(n.y)); var p = Drape.cape(a, v); p.x += n.x * (wave - sink); p.z += n.y * (wave - sink); p.y -= sink * (1 - v); return p
        }
        panel(62, 26, thick: 0.0050, tuck: Vec2(0.012, 0.03), paint: { u, v, _ in
            let edge = min(min(u, 1 - u) * 5.2, 1 - v), a = lerp(gap(v), 1 - gap(v), u), shade = 0.5 + 0.5 * sin(a * 2 * .pi * 9 + 2.2)
            if edge < 0.034 { return Paint(c.trim * 0.92, .fabric) }; if edge > 0.060, edge < 0.072 { return Paint(c.trim * 0.80, .fabric) }
            return Paint(lerp(c.cloth, c.clothDark, clamp(shade * v * 0.55 + 0.08, 0, 1)), .fabric)
        }, bind: { p, u, v in Self.hang(p, lerp(gap(v), 1 - gap(v), u), v, from: 0.34, mid: 0.64, held: Self.trunk(shape(u, v, 0))) }, shape: shape)
        sheet(40, 14, loop: false, inside: true, paint: { _, v, _ in Paint(lerp(c.lining * 0.55, c.lining * 0.85, v), .fabric) }, bind: { p, u, v in Self.hang(p, lerp(gap(v), 1 - gap(v), u), v, from: 0.34, mid: 0.64, held: Self.trunk(shape(u, v, 0))) }) { u, v in shape(lerp(0.004, 0.996, u), v * 0.985, 0.0085) }
        guard close else { return }
        let p = Drape.cape(0.050, 0.10), q = Drape.cape(0.950, 0.10), m = (p + q) * 0.5 + Vec3(0, -0.012, -0.012); bar([p, m, q], [0.0030, 0.0036, 0.0030], sides: 5, steps: 8, Paint(c.brass, .metal), Self.on(.chest))                    // chain and two clasps
        for x in [p, q] { stud(x + Vec3(0, 0, -0.003), Vec3(x.x * 3, 0.1, -1).unit, 0.0110, height: 0.35, Paint(c.brass, .metal), Self.on(.chest), columns: 12) }
    }
    /// Panels that hang from the waist between `a0` and `a1` round him.
    private mutating func tail(_ cut: Cut, _ a0: Float, _ a1: Float, _ c: HeroPalette, rows: Int) {
        func shape(_ u: Float, _ v: Float, _ sink: Float) -> Vec3 {
            let a = lerp(a0, a1, u), n = Drape.around(a), k = 0.0065 * sin(a * 2 * .pi * 7 + 0.4) + 0.0035 * sin(a * 2 * .pi * 12 + v * 2); var p = Drape.skirt(cut, a, v); let out = k * v - sink; p.x += n.x * out; p.z += n.y * out; return p
        }
        func bind(_ p: Vec3, _ u: Float, _ v: Float) -> SkinVertex { Self.hang(p, lerp(a0, a1, u), v, from: 0.10, mid: 0.48, held: Self.trunk(p)) }
        let mid = Drape.around((a0 + a1) * 0.5), face = Vec3(mid.x, 0, mid.y)
        panel(Int((a1 - a0) * 60), rows, thick: 0.0045, tuck: Vec2(0.02, 0.03), facing: face, paint: { u, v, _ in
            let edge = min(min(u, 1 - u) * (a1 - a0) * 2.4, 1 - v); if edge < 0.030 { return Paint(c.trim * 0.88, .fabric) }
            return Paint(lerp(c.cloth, c.clothDark, clamp(0.12 + (0.5 + 0.5 * sin(lerp(a0, a1, u) * 2 * .pi * 7 + 2.0)) * v * 0.6, 0, 1)), .fabric)
        }, bind: bind, shape: shape)
        sheet(Int((a1 - a0) * 36), max(4, rows / 2), loop: false, facing: -face, paint: { _, _, _ in Paint(c.lining * 0.72, .fabric) }, bind: bind) { u, v in shape(lerp(0.01, 0.99, u), v * 0.985, 0.0048) }
    }
    mutating func coat(_ c: HeroPalette) {
        shirt(c, from: -0.10, to: 0.10)
        for s in [Float(1), -1] {
            sleeve(s, to: 0.482, ease: 0.0085, rolled: false, c.cloth, c.clothDark, c.lining)
            round(s, 0.418, 0.490, columns: 22, rows: 8, paint: { _, t, _ in Paint(t < 0.424 || t > 0.484 ? c.trim * 0.88 : c.clothDark, .fabric) }) { _, t in let x = (t - 0.454) / 0.036; return 0.0085 + 0.0062 * powf(max(1 - powf(abs(x), 6), 0), 0.5) }      // cuffs
            if close { for i in 0..<2 { let p = Self.arm(s, 2.5, 0.438 + Float(i) * 0.022, 0.0146), n = p - Self.arm(s, 2.5, 0.438 + Float(i) * 0.022, 0); stud(p, n, 0.0046, height: 0.45, Paint(c.brass, .metal), Self.bindArm(s, 0.45), columns: 8) } }
        }
        bodice(c, cloth: c.cloth, deep: c.clothDark, trim: c.trim, hem: 0.898, neck: 1.262, ease: 0.0105) { 0.012 + 0.085 * smoothstep01(($0 - 1.12) / 0.13) }
        collar(c.clothDark, c.lining, .fabric, high: 0.040, open: 0.075)
        tail(.coat, 0.030, 0.488, c, rows: 18); tail(.coat, 0.512, 0.970, c, rows: 18)
        guard close else { return }
        for i in 0..<4 { let y = 0.935 + Float(i) * 0.052; for a in [Float(0.052), 0.948] { let p = Drape.trunk(a, y, 0.0125); stud(p, Vec3(p.x, 0, p.z).unit, 0.0068, height: 0.45, Paint(c.brass, .metal), Self.trunk(p), columns: 10) } }
        for a in [Float(0.470), 0.530] { let p = Drape.trunk(a, 0.925, 0.0135); stud(p, Vec3(p.x, 0, p.z).unit, 0.0068, height: 0.45, Paint(c.brass, .metal), Self.trunk(p), columns: 10) }
    }
    mutating func tunic(_ c: HeroPalette) {
        shirt(c, from: -0.09, to: 0.09)
        for s in [Float(1), -1] {
            sleeve(s, to: 0.330, ease: 0.0055, rolled: true, c.shirt, c.shirt * 0.74, c.shirt * 0.92, from: 0.030)
            round(s, -0.080, 0.118, columns: 24, rows: 13, paint: { _, t, _ in Paint(t > 0.104 ? c.trim * 0.90 : lerp(c.cloth, c.clothDark, 0.12), .fabric) }) { a, t in 0.0115 * smoothstep01((t + 0.07) / 0.07) + 0.004 * smoothstep01(t / 0.118) + 0.0018 * sin(a * 5 + s) * smoothstep01(t / 0.1) }      // cap sleeves
            round(s, 0.090, 0.119, columns: 20, rows: 2, inside: true, paint: { _, _, _ in Paint(c.clothDark * 0.6, .fabric) }) { _, t in t > 0.11 ? 0.0145 : 0.007 }
        }
        bodice(c, cloth: c.cloth, deep: c.clothDark, trim: c.trim, hem: 0.898, neck: 1.262, ease: 0.0100) { 0.0008 + 0.070 * smoothstep01(($0 - 1.13) / 0.11) }
        tail(.tunic, 0.285, 0.715, c, rows: 9); tail(.tunic, 0.785, 1.215, c, rows: 9)
        guard close else { return }
        // A quilted leather collar piece with a stitched leaf.
        for s in [Float(1), -1] { let line = (0...8).map { let y = lerp(1.13, 1.232, Float($0) / 8); return Drape.trunk(s * (0.004 + 0.070 * smoothstep01((y - 1.13) / 0.11)), y, 0.0112) }; bar(line, [0.0024, 0.0030, 0.0026], sides: 5, steps: 12, { _, _, _ in Paint(c.trim * 0.88, .fabric) }, { p, _, _ in Self.trunk(p) }) }
        let at = Drape.trunk(0.90, 1.12, 0.0110), n = Vec3(at.x, 0, at.z).unit; for x in [Float(1), 0, -1] { bar([at, at + Vec3(x * 0.012, 0.012, 0), at + Vec3(x * 0.015, 0.026 - abs(x) * 0.006, 0)], [0.0010, 0.0024, 0.0004], sides: 4, steps: 4, flat: 0.4, side: n, Paint(c.trim, .fabric), Self.trunk(at)) }
    }

    // MARK: Belt and bags

    mutating func belt(_ cut: Cut, _ c: HeroPalette) {
        let y: Float = 0.896, out: Float = cut == .coat ? 0.0165 : cut == .tunic ? 0.0155 : 0.0095, k = Self.on(.hips, .spine, 0.45)
        panel(46, 3, loop: true, thick: 0.0060, tuck: Vec2(0, 0.12), paint: { u, v, _ in Paint(lerp(c.strap, c.strap * 0.70, abs(v - 0.5) > 0.40 ? 1 : 0.2 * (0.5 + 0.5 * sin(u * 190))), .leather) }, bind: { p, _, _ in Self.mix(Self.trunk(p), k, 0.7) }) { u, v, sink in
            var p = Drape.trunk(u, y + 0.017 - v * 0.034, out + 0.0035 - sink); p.y -= 0.004 * (0.5 + 0.5 * cos(u * 2 * .pi)); return p
        }
        func at(_ a: Float, _ dy: Float, _ o: Float) -> Vec3 { var p = Drape.trunk(a, y + dy, out + o); p.y -= 0.004 * (0.5 + 0.5 * cos(a * 2 * .pi)); return p }
        let front = at(0, 0, 0.0055), brass = Paint(c.brass, .metal)
        for (x, dy, h) in [(Float(0), Float(0.021), false), (0, -0.021, false), (0.0235, 0, true), (-0.0235, 0, true)] { let e = h ? Vec3(0, 0.021, 0) : Vec3(0.0235, 0, 0), q = front + Vec3(x, dy, 0); bar([q - e, q + e], [0.0036, 0.0036], sides: 6, steps: 1, brass, k) }      // buckle
        bar([front + Vec3(-0.0235, 0, -0.001), front + Vec3(0.004, 0, -0.0045), front + Vec3(0.022, 0, -0.0035)], [0.0024, 0.0022], sides: 5, steps: 3, brass, k)
        if close {
            bar([at(0.035, 0, 0.005), at(0.065, -0.002, 0.007), at(0.088, -0.010, 0.008), at(0.098, -0.030, 0.008)], [0.0130, 0.0125, 0.0110], sides: 6, steps: 7, flat: 0.20, side: Vec3(0.55, 0, -0.8), Paint(c.strap * 0.9, .leather), k)                                                 // the end of the strap hangs
            for a in [Float(0.10), 0.33, 0.5, 0.67, 0.90] { let p = at(a, 0, 0.0052), n = Vec3(p.x, 0, p.z).unit; bar([p + Vec3(0, 0.021, 0), p + n * 0.002, p - Vec3(0, 0.021, 0)], [0.0058, 0.0058], sides: 5, steps: 3, flat: 0.35, side: n, Paint(c.bootDark, .leather), k) }
        }
        pouch(at(0.175, -0.030, 0.012), Vec3(0.045, 0.052, 0.027), c, k); pouch(at(0.400, -0.028, 0.012), Vec3(0.040, 0.046, 0.026), c, k)
        if close {                                                                            // a small flask at the back
            let p = at(0.60, -0.018, 0.018), t = simd_float4x4.translation(p); turned([Vec2(0, -0.034), Vec2(0.012, -0.033), Vec2(0.016, -0.026), Vec2(0.0165, 0.004), Vec2(0.013, 0.012), Vec2(0.0065, 0.017), Vec2(0.0065, 0.024), Vec2(0.0085, 0.025), Vec2(0.0085, 0.032), Vec2(0, 0.033)], t, columns: 14, { _, v, _ in v > 0.68 ? Paint(c.strap, .wood) : Paint(c.lining * 0.8, .leather) }, k)
        }
    }
    /// A little bag with a flap and a stud, against the belt.
    private mutating func pouch(_ p: Vec3, _ size: Vec3, _ c: HeroPalette, _ k: SkinVertex) {
        let n = Vec3(p.x, 0, p.z).unit, x = simd_cross(Vec3.up, n), half = size * 0.5
        func at(_ q: Vec3) -> Vec3 { p + x * q.x + Vec3(0, q.y, 0) + n * q.z }
        func box(_ u: Float, _ v: Float, _ grow: Float) -> Vec3 {
            let a = u * 2 * .pi, b = (v - 0.5) * .pi, e: Float = 0.42, ca = cos(a), sa = sin(a), cb = cos(b), sb = sin(b); func q(_ z: Float) -> Float { (z < 0 ? -1 : 1) * powf(abs(z), e) }
            return Vec3(q(cb) * q(ca) * (half.x + grow) * lerp(1.06, 0.94, v), q(sb) * (half.y + grow), q(cb) * q(sa) * (half.z + grow))
        }
        sheet(16, 10, paint: { _, v, _ in Paint(lerp(c.glove * 0.72, c.glove, v), .leather) }, bind: { _, _, _ in k }) { u, v in at(box(u, v, 0)) }
        panel(7, 7, thick: 0.0030, tuck: Vec2(0.05, 0.05), facing: n + Vec3(0, 0.6, 0), paint: { u, v, _ in Paint(max(abs(u - 0.5) * 2, v) > 0.84 ? c.strap : lerp(c.glove, c.strap, 0.25), .leather) }, bind: { _, _, _ in k }) { u, v, sink in
            let w = (u - 0.5) * 2 * (half.x + 0.0018) * (1 - 0.12 * v * v), s = v * 1.45, back = s < 0.5 ? lerp(-half.z, half.z, s * 2) : half.z, down = s < 0.5 ? 0 : (s - 0.5) * half.y * 1.35 + 0.006 * (1 - abs(u - 0.5) * 2) * (v > 0.7 ? 1 : 0); let round = 0.004 * Drape.bump(s - 0.5, 0.14); return at(Vec3(w, half.y + 0.0030 - down - round - (s < 0.5 ? sink : 0), back + (s > 0.45 ? 0.0032 : 0) - round * 0.6 - (s >= 0.5 ? sink : 0)))
        }
        if close { stud(at(Vec3(0, -half.y * 0.08, half.z + 0.0036)), n, 0.0048, height: 0.5, Paint(c.brass, .metal), k, columns: 8) }
    }
    /// A flat bag on a strap across his chest.
    mutating func satchel(_ cut: Cut, _ c: HeroPalette) {
        let out: Float = cut == .coat ? 0.0160 : cut == .tunic ? 0.0150 : 0.0145, p = HeroBind.satchel + Vec3(cut == .coat ? -0.018 : 0, 0, 0), k = Self.on(.satchel)
        // From the bag up over his chest to the right shoulder, and down the back again.
        let stops: [(Float, Float)] = [(0.735, 0.925), (0.80, 0.965), (0.87, 1.020), (0.935, 1.082), (1.00, 1.142), (1.06, 1.192), (1.115, 1.226), (1.19, 1.247), (1.30, 1.246), (1.37, 1.212), (1.43, 1.158), (1.50, 1.096), (1.56, 1.036), (1.62, 0.982), (1.68, 0.940), (1.735, 0.925)]
        let line = stops.map { Drape.trunk(Self.wrap($0.0), $0.1, out + (cut == .poncho ? -0.003 : 0)) }
        sheet(6, 54, paint: { u, v, _ in Paint(lerp(c.strap, c.bootDark, 0.25 + 0.25 * sin(v * 160)), .leather) }, bind: { q, _, _ in Self.trunk(q) }) { u, v in
            let q = Self.spline(line, v), d = (Self.spline(line, min(v + 0.02, 1)) - Self.spline(line, max(v - 0.02, 0))).unit, n = (Vec3(q.x, lerp(0, 1.6, smoothstep01((q.y - 1.20) / 0.04)) * 0.1, q.z)).unit, e = simd_cross(d, n).unit, m = simd_cross(e, d), a = u * 2 * .pi; return q + e * cos(a) * 0.0115 + m * sin(a) * 0.0028
        }
        guard close else { pouch(p, Vec3(0.105, 0.085, 0.034), c, k); return }
        pouch(p, Vec3(0.105, 0.086, 0.036), c, k)
        let b = Drape.trunk(0.945, 1.092, out + 0.004); for (x, y) in [(Float(0.013), Float(0.010)), (-0.013, -0.010)] { let d = Vec3(0.62, 0.70, 0) * 0.011, q = b + Vec3(x * 0.8, -y, 0) * 1.0; bar([q - d, q + d], [0.0022, 0.0022], sides: 5, steps: 1, Paint(c.brass, .metal), Self.trunk(b)) }
        for q in [line[0], line[line.count - 1]] { bar([q, p + Vec3(q.x - p.x > 0 ? 0.01 : 0, 0.040, q.z < p.z ? -0.036 : 0.036)], [0.0060, 0.0060], sides: 5, steps: 3, flat: 0.4, Paint(c.strap, .leather), k) }
    }
}
