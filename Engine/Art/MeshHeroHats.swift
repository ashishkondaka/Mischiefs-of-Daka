import Foundation
import simd

/// Five things to wear on the head, and a pin for when there is none.
nonisolated extension HeroSculpt {
    mutating func headwear(_ o: Outfit, _ c: HeroPalette) {
        let seat = HeroHat.model, k = Self.on(.head), start = out.mesh.vertices.count
        func at(_ x: Float, _ y: Float, _ z: Float) -> Vec3 { seat.point(Vec3(x, y, z)) }
        func round(_ a: Float, _ r: Float, _ y: Float) -> Vec3 { at(sin(a) * r, y, -cos(a) * r) }
        switch o.headwear {
        case .bare:
            guard close else { return }                                                          // a little brass pin holds the hair
            let p = HeroHair.root(1.02, 0.72, 0.022), n = (p - HeroBind.skull).unit
            for i in 0..<5 { let a = Float(i) / 5 * 2 * .pi, t = simd_float4x4.translation(p) * .alignUp(n); bar([t.point(Vec3(0, 0.002, 0)), t.point(Vec3(cos(a) * 0.011, 0.002, sin(a) * 0.011))], [0.0040, 0.0009], sides: 5, steps: 3, Paint(c.brass, .metal), k) }
            stud(p, n, 0.0036, height: 1.1, Paint(c.flame, .glow, emissive: 0.8), k); return
        case .acorn: acorn(at, round, c)
        case .mushroom: mushroom(round, c)
        case .stargazer: stargazer(round, c)
        case .leafHood: leafHood(c); return
        case .flowerCrown: flowerCrown(round, c)
        }
        for i in start..<out.mesh.vertices.count {                                               // modelled large, worn small
            let v = out.mesh.vertices[i]; out.mesh.vertices[i].position = Vec4(HeroHat.fit.point(v.position.xyz), v.position.w); out.mesh.vertices[i].normal = Vec4(HeroHat.fit.direction(v.normal.xyz).unit, v.normal.w)
        }
    }

    private mutating func acorn(_ at: (Float, Float, Float) -> Vec3, _ round: (Float, Float, Float) -> Vec3, _ c: HeroPalette) {
        let k = Self.on(.head), dark = Pal.hex(0x5A3318), mid = Pal.hex(0x93602E), light = Pal.hex(0xD29A54), R: Float = 0.214
        func dome(_ a: Float, _ f: Float, _ lift: Float) -> Vec3 { round(a, (R + lift) * powf(max(cos(f), 0), 0.60), 0.014 + (0.176 + lift) * powf(max(sin(f), 0), 1.0)) }
        sheet(26, 9, paint: { _, _, _ in Paint(dark, .wood) }, bind: { _, _, _ in k }) { u, v in dome(u * 2 * .pi, v * .pi / 2, -0.006) }
        sheet(24, 4, inside: true, paint: { _, v, _ in Paint(lerp(Pal.hex(0xC9A070), dark, v), .fabric) }, bind: { _, _, _ in k }) { u, v in dome(u * 2 * .pi, v * 0.9, -0.014) }
        let rows: [(Float, Int)] = close ? [(0.02, 21), (0.23, 20), (0.44, 18), (0.66, 15), (0.90, 11), (1.15, 7)] : [(0.02, 14), (0.38, 12), (0.80, 8)]
        for (r, row) in rows.enumerated() { for i in 0..<row.1 {                                 // overlapping scales, each a little cupped
            let a = (Float(i) + (r % 2 == 0 ? 0 : 0.5)) / Float(row.1) * 2 * .pi, wide = .pi / Float(row.1) * 1.22, tall: Float = close ? 0.33 : 0.55, shade = Noise.hash(Int32(r), Int32(i), 5)
            sheet(close ? 4 : 3, close ? 3 : 2, loop: false, facing: dome(a, row.0 + 0.1, 1) - dome(a, row.0 + 0.1, 0), exact: detail > 0.9, paint: { u, v, _ in
                let edge = max(abs(u - 0.5) * 2, 1 - v * 1.6); return Paint(lerp(lerp(mid, light, 0.25 + shade * 0.5), dark, clamp(v * 1.1 - 0.05, 0, 1) * 0.55) * (edge > 0.95 ? 1.16 : 1), .wood)
            }, bind: { _, _, _ in k }) { u, v in
                let x = (u - 0.5) * 2, droop = (1 - v) * x * x * 0.10; return dome(a + x * wide * lerp(0.80, 1, v), min(row.0 + v * tall + droop, 1.55), lerp(lerp(0.013, 0.005, Float(r) / Float(rows.count)), -0.001, v) - 0.004 * x * x)
            }
        } }
        for (j, y) in [Float(0.012), 0.028].enumerated() {                                        // plaited cord round the rim
            band(0.0125 - Float(j) * 0.003, columns: 72, sides: 6, { u, v, _ in Paint(lerp(Pal.hex(0x8A5A2E), Pal.hex(0xE2B878), 0.5 + 0.5 * sin((u * 36 + v) * 2 * .pi)), .fabric) }, { _, _, _ in k }) { u in round(u * 2 * .pi, R + 0.001 + 0.0022 * sin(u * 2 * .pi * 36 + Float(j) * 2), y) }
        }
        bar([at(0, 0.168, 0), at(0.002, 0.195, 0.004), at(0.012, 0.222, 0.016), at(0.034, 0.240, 0.026)], [0.024, 0.0125, 0.0105, 0.0135], sides: 9, steps: 9, Paint(lerp(mid, dark, 0.35), .bark), k)
        ball(at(0.035, 0.241, 0.0265), Vec3(0.0135, 0.0125, 0.0135), columns: 9, rows: 5, Paint(light, .wood), k)
        guard close else { return }
        for (a, long, turn) in [(Float(0.9), Float(0.092), Float(0.35)), (1.75, 0.074, -0.3)] { leaf(at(0.006, 0.186, 0.002), (at(sin(a), 0.30, -cos(a)) - at(0, 0, 0)).unit, long, width: 0.030, lobes: 3, curl: 0.55, roll: turn, a > 1 ? Pal.hex(0xB5773A) : Pal.hex(0x7F8A48), Pal.hex(0xD8C48A), k) }
    }

    /// A lobed leaf with a raised rib, from its stalk outwards.
    mutating func leaf(_ p: Vec3, _ d: Vec3, _ long: Float, width: Float, lobes: Float, curl: Float, roll: Float = 0, _ colour: Vec3, _ rib: Vec3, _ k: SkinVertex) {
        let side = simd_quatf(angle: roll, axis: d).act(simd_cross(d, .up).unit), n = simd_cross(side, d)
        func mid(_ v: Float) -> Vec3 { p + d * (sin(v * curl) / curl * long) - n * ((1 - cos(v * curl)) / curl * long) }
        sheet(fine ? 8 : 5, fine ? 10 : 6, exact: true, paint: { u, v, _ in let x = abs(cos(u * 2 * .pi)); return Paint(lerp(rib, colour, smoothstep01(x * 4 - 0.2)) * lerp(0.8, 1.08, v), .foliage) }, bind: { _, _, _ in k }) { u, v in
            let a = u * 2 * .pi, w = width * powf(max(sin(powf(v, 0.8) * .pi), 0), 0.7) * (1 + (lobes > 0 ? 0.22 * sin(v * lobes * 2 * .pi) : 0)), x = cos(a); return mid(v) + side * x * w + n * (abs(x) * w * 0.35 + sin(a) * 0.0014)
        }
    }

    private mutating func mushroom(_ round: (Float, Float, Float) -> Vec3, _ c: HeroPalette) {
        let k = Self.on(.head), top = Pal.hex(0x6A4A7C), rim = Pal.hex(0xC98A68), pale = Pal.hex(0xEBDCC6), R: Float = 0.268
        func wave(_ a: Float) -> Float { 0.012 * sin(a * 3 + 0.6) + 0.006 * sin(a * 7) }
        sheet(48, 16, paint: { u, v, _ in Paint(lerp(rim, top, smoothstep01(v * 1.7 - 0.05)) * (1 + 0.06 * sin(u * 2 * .pi * 19)), .mushroom) }, bind: { _, _, _ in k }) { u, v in
            let a = u * 2 * .pi, f = v * .pi / 2, w = wave(a) * (1 - v); return round(a, (R + w) * powf(cos(f), 0.62), 0.004 + 0.172 * powf(sin(f), 0.92) + w * 0.5 + 0.010 * sin(a) * v)
        }
        sheet(48, 5, inside: true, paint: { u, v, _ in Paint(lerp(pale, rim, 0.25 + 0.35 * v) * (0.86 + 0.14 * sin(u * 2 * .pi * 24)), .mushroom) }, bind: { _, _, _ in k }) { u, v in      // gills
            let a = u * 2 * .pi, w = wave(a) * (1 - v); return round(a, lerp(R + w, 0.172, v), 0.004 + w * 0.5 - 0.008 * sin(min(v * 3, 1) * .pi) + 0.030 * v)
        }
        guard close else { return }
        var r = SeededRandom(3)
        for i in 0..<17 {                                                                         // glowing freckles
            let a = Float(i) * 2.4, f = 0.22 + Float(i) / 17 * 1.15, p = round(a, R * powf(cos(f), 0.62), 0.004 + 0.172 * powf(sin(f), 0.92)), n = round(a, cos(f) * 0.8, sin(f)) - round(0, 0, 0), s = r.range(0.010, 0.021)
            stud(p, n, s, height: 0.32, Paint(Pal.hex(0xBFF5DC), .mushroom, emissive: 0.32), k, columns: 11)
        }
        for i in 0..<2 { let a = 2.35 + Float(i) * 0.30, h: Float = i == 0 ? 0.055 : 0.038, p = round(a, 0.150, 0.150), n = Vec3(sin(a) * 0.4, 1, -cos(a) * 0.4).unit           // two small ones moved in
            bar([p - n * 0.02, p + n * h], [0.0075, 0.0055], sides: 7, steps: 3, Paint(pale, .mushroom), k)
            turned([Vec2(0.004, -0.004), Vec2(0.024, -0.002), Vec2(0.022, 0.008), Vec2(0.012, 0.018), Vec2(0, 0.021)], .translation(p + n * h) * .alignUp(n), columns: 12, Paint(rim, .mushroom), k) }
    }

    private mutating func stargazer(_ round: (Float, Float, Float) -> Vec3, _ c: HeroPalette) {
        let felt = Pal.hex(0x343E66), deep = Pal.hex(0x20273F), gold = Pal.hex(0xCFA24E)
        let middle = Vec3(0, 1.30, 0.03), peak = Vec3(0, 1.44, 0.06)
        func bind(_ v: Float) -> SkinVertex { v < 0.5 ? Self.on(.head, .hatMid, smoothstep01((v - 0.22) / 0.28)) : Self.on(.hatMid, .hatTip, smoothstep01((v - 0.5) / 0.28)) }
        let spine = [round(0, 0, 0.02), round(0, 0, 0.13), middle + Vec3(0, -0.02, 0.01), peak + Vec3(0.012, -0.030, 0.014), peak + Vec3(0.050, 0.020, 0.070), peak + Vec3(0.085, -0.020, 0.115)]
        func cone(_ a: Float, _ v: Float, _ lift: Float) -> Vec3 {
            let d = (Self.spline(spine, min(v + 0.03, 1)) - Self.spline(spine, max(v - 0.03, 0))).unit, x = simd_cross(d, Vec3(0, 0, 1)).unit, z = simd_cross(x, d)
            let r = 0.196 * powf(1 - v, 1.12) + 0.006, fold = 1 + 0.055 * sin(v * 26 + 1.2 * sin(a + 0.8)) * smoothstep01(v * 3) * (1 - v); return Self.spline(spine, v) + (x * -sin(a) - z * cos(a)) * (r * fold + lift)
        }
        sheet(32, 26, paint: { u, v, _ in Paint(lerp(felt, deep, 0.5 + 0.5 * sin(v * 26 + 1.2 * sin(u * 2 * .pi + 0.8) + 2.6)) * lerp(0.9, 1.12, v), .fabric) }, bind: { _, _, v in bind(v) }) { u, v in cone(u * 2 * .pi, v, 0) }
        func brim(_ a: Float, _ v: Float, _ under: Float) -> Vec3 { let w = 0.016 * sin(a * 2 + 0.5) + 0.007 * sin(a * 5); return round(a, lerp(0.180, 0.292 + 0.016 * cos(a), v), 0.016 - 0.016 * v * v + w * v * v - under) }
        sheet(48, 6, paint: { u, v, _ in v > 0.55 && v < 0.75 ? Paint(gold, .fabric) : Paint(lerp(felt, deep, v < 0.5 ? 0.2 : 0.6), .fabric) }, bind: { _, _, _ in Self.on(.head) }) { u, v in v < 0.6 ? brim(u * 2 * .pi, v / 0.6, 0) : brim(u * 2 * .pi, 1 - (v - 0.6) / 0.4, 0.008) }
        band(0.016, flat: 0.35, columns: 40, sides: 6, { _, _, _ in Paint(Pal.hex(0x6E3E4C), .leather) }, { _, _, _ in Self.on(.head) }) { u in round(u * 2 * .pi, 0.189, 0.038) }
        let tip = Self.spline(spine, 1), k = Self.on(.hatTip)
        star(tip + Vec3(0.006, -0.030, 0.006), Vec3(0.55, 0.1, 0.8).unit, 0.030, Paint(gold, .metal), k); if close { bar([tip, tip + Vec3(0.005, -0.012, 0.005)], [0.002, 0.002], sides: 4, steps: 1, Paint(gold, .metal), k) }
        guard close else { return }
        for (a, v, s) in [(Float(0.0), Float(0.20), Float(0.021)), (0.85, 0.30, 0.014), (-0.75, 0.33, 0.016), (1.9, 0.22, 0.017), (2.75, 0.31, 0.020), (-1.75, 0.20, 0.014), (-2.55, 0.24, 0.015), (0.2, 0.46, 0.012), (3.0, 0.50, 0.013), (-1.5, 0.45, 0.011)] {
            star(cone(a, v, 0.002), cone(a, v, 1) - cone(a, v, 0), s, Paint(gold, .metal, emissive: 0.05), bind(v))
        }
        let b = round(0, 0.200, 0.038), n = round(0, 1, 0) - round(0, 0, 0)                       // buckle
        for (x, y, h) in [(Float(0), Float(0.017), false), (0, -0.017, false), (0.017, 0, true), (-0.017, 0, true)] { let q = b + Vec3(x, y, 0), e = h ? Vec3(0, 0.017, 0) : Vec3(0.017, 0, 0); bar([q - e + n * 0.003, q + e + n * 0.003], [0.0036, 0.0036], sides: 5, steps: 1, Paint(gold, .metal), Self.on(.head)) }
    }
    mutating func star(_ p: Vec3, _ n: Vec3, _ r: Float, _ paint: Paint, _ k: SkinVertex) {
        let t = simd_float4x4.translation(p) * .alignUp(n.unit)
        sheet(10, 2, facing: n, exact: true, paint: { _, _, _ in paint }, bind: { _, _, _ in k }) { u, v in let i = Int((u * 10).rounded()), a = u * 2 * .pi, q = v < 0.4 ? 1 : v < 0.9 ? Float(0.96) : 0; return t.point(Vec3(cos(a) * r * (i % 2 == 0 ? 1 : 0.46) * q, v < 0.4 ? 0 : r * (v < 0.9 ? 0.06 : 0.30), sin(a) * r * (i % 2 == 0 ? 1 : 0.46) * q)) }
    }

    /// Autumn leaves, russet and ochre, sewn into a hood that ends in a stalk behind his neck.
    private mutating func leafHood(_ c: HeroPalette) {
        let light = Pal.hex(0xD09A3E), mid = Pal.hex(0xA8522C), deep = Pal.hex(0x6E2A20), k = Self.on(.head), size = HeroHat.size
        /// x -1...1 from his left edge to his right, v from the brow over the crown to the tip behind his neck.
        func cloth(_ x: Float, _ v: Float, _ lift: Float) -> Vec3 {
            let th = lerp(-0.98, 1.80, v), wide = lerp(1.36, 1.60, smoothstep01(v * 1.6)) * (1 - 0.72 * smoothstep01((v - 0.72) / 0.28)), a = x * wide, edge = abs(x)
            let d = Vec3(sin(a), cos(a) * cos(th), cos(a) * sin(th)), serrate = 0.006 * abs(sin(v * 24)) * smoothstep01((edge - 0.86) / 0.14)
            var p = HeroFace.surface((d + Vec3(0, 0.12, 0)).unit) + d * (0.0135 + size * (lift + serrate + 0.010 * smoothstep01((edge - 0.75) / 0.25) - 0.006 * exp(-x * x / 0.004)))
            let tail = smoothstep01((v - 0.80) / 0.20); p += (Vec3(0, -0.015, 0.075) * tail + Vec3(0, 0.045, 0.030) * tail * tail) * size
            return p + Vec3(0, 0.004, -0.022) * size * smoothstep01((0.10 - v) / 0.10) * (1 - x * x)
        }
        func bind(_ v: Float) -> SkinVertex { Self.on(.head, .hairBack, smoothstep01((v - 0.72) / 0.28) * 0.6) }
        sheet(48, 26, paint: { u, v, p in
            let x = u < 0.5 ? u * 4 - 1 : 3 - u * 4, vein = abs(sin((v * 7 - abs(x) * 1.1) * .pi)), spot = smoothstep01(Noise.value(p * 26) * 1.6); let q = lerp(light, lerp(lerp(mid, light, 0.55 * spot), deep, 0.30 * v + 0.35 * abs(x)), smoothstep01(vein * 3.2) * smoothstep01(abs(x) * 11))
            return Paint(u < 0.5 ? q : lerp(light, mid, 0.6), .foliage)
        }, bind: { _, _, v in bind(v) }) { u, v in u < 0.5 ? cloth(u * 4 - 1, v, 0.004 * (1 - pow(u * 4 - 1, 8))) : cloth(3 - u * 4, v, -0.004) }
        guard close else { return }
        bar((0...8).map { cloth(0, 0.02 + Float($0) / 8 * 0.98, 0.006) }, [0.0032, 0.0042, 0.0037, 0.0018], sides: 6, steps: 18, { _, _, _ in Paint(light, .foliage) }, { _, _, v in bind(v) })
        for s in [Float(1), -1] { for i in 0..<5 { let v = 0.10 + Float(i) * 0.15; bar((0...4).map { let x = Float($0) / 4; return cloth(s * x * 0.86, v + x * 0.125, 0.0045) }, [0.0025, 0.0019, 0.0005], sides: 5, steps: 7, { _, _, _ in Paint(light, .foliage) }, { _, _, _ in bind(v) }) } }
        let side = cloth(0.93, 0.30, 0.012); for (i, h) in [Float(0.4), -0.5, 1.4].enumerated() { ball(side + Vec3(0.0025, 0.0087 * sin(h), 0.0081 * cos(h)), Vec3(repeating: 0.0053 - Float(i) * 0.0006), columns: 8, rows: 6, Paint(Pal.hex(0x8E3A3A), .mushroom), k) }
        leaf(cloth(0.93, 0.27, 0.010), Vec3(0.35, 0.75, 0.5).unit, 0.038, width: 0.0124, lobes: 0, curl: 0.6, light, Pal.hex(0xE8CE8A), k)
    }

    private mutating func flowerCrown(_ round: (Float, Float, Float) -> Vec3, _ c: HeroPalette) {
        let k = Self.on(.head), R: Float = 0.192
        for j in 0..<2 { let f = Float(j) * .pi; bar((0...32).map { let a = Float($0) / 32 * 2 * .pi; return round(a, R + 0.006 * cos(a * 8 + f), 0.045 + 0.008 * sin(a * 8 + f)) }, [0.0062, 0.0062], sides: 6, steps: 60, Paint(j == 0 ? Pal.hex(0x6E8A3A) : Pal.hex(0x8A6238), .bark), k) }
        let kinds: [(Vec3, Vec3)] = [(Pal.hex(0xFFF3E4), Pal.hex(0xF6B83C)), (Pal.hex(0xF07A8C), Pal.hex(0xFFE08A)), (Pal.hex(0x8FA8F2), Pal.hex(0xFFF0A8)), (Pal.hex(0xFFC45A), Pal.hex(0x9A4A1E))]
        let n = close ? 11 : 8
        for i in 0..<n {
            let a = Float(i) / Float(n) * 2 * .pi + 0.12, big: Float = [0.036, 0.025, 0.030, 0.022][i % 4], p = round(a, R + 0.008, 0.048 + 0.006 * sin(Float(i) * 2.1)), o = (round(a, 1, 0.35) - round(0, 0, 0)).unit, kind = kinds[i % 4], t = simd_float4x4.translation(p) * .alignUp(o)
            let petals = i % 4 == 0 ? 8 : 5
            for q in 0..<petals where close {
                let g = Float(q) / Float(petals) * 2 * .pi, d = Vec3(cos(g), 0, sin(g)), w = Vec3(-sin(g), 0, cos(g)), wide = big * (petals == 8 ? 0.30 : 0.46)
                sheet(3, 4, loop: false, facing: o, exact: true, paint: { _, v, _ in Paint(lerp(kind.0 * 0.80, kind.0, smoothstep01(v * 2)), .foliage) }, bind: { _, _, _ in k }) { u, v in let x = (u - 0.5) * 2; return t.point(d * (big * v) + w * (x * wide * powf(max(sin(powf(v, 0.65) * .pi * 0.88 + 0.12), 0), 0.8)) + Vec3(0, big * (0.10 + 0.35 * sin(v * 2.2) + 0.12 * x * x), 0)) }
            }
            if close { stud(p + o * big * 0.12, o, big * 0.30, height: 0.9, Paint(kind.1, .fabric), k, columns: 9) } else { ball(p, Vec3(repeating: big * 0.8), columns: 6, rows: 4, Paint(kind.0, .foliage), k) }
            if close { let b = a + 0.27, e = (round(b, 1, i % 2 == 0 ? 0.6 : -0.5) - round(0, 0, 0)).unit; leaf(round(b, R + 0.004, 0.045), (e + (round(b + 0.5, 1, 0) - round(b, 1, 0)) * 1.4).unit, 0.044, width: 0.012, lobes: 0, curl: 0.7, i % 2 == 0 ? Pal.hex(0x6FA544) : Pal.hex(0x4B8240), Pal.hex(0xCFE08A), k) }
        }
    }
}
