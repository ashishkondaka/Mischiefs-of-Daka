import Foundation
import simd

private typealias T = simd_float4x4

/// Interactive world furniture.
nonisolated extension MeshLibrary {
    /// One hand-hewn board: tone varies by `seed`, long edges darken, ends show pale grain.
    static func plank(_ b: inout MeshBuilder, _ size: Vec3, seed: Int, round: Float = 0.035, tones: (Vec3, Vec3) = (Pal.wood, Pal.woodLight), fine: Int = 1, _ t: simd_float4x4) {
        var p = MeshBuilder()
        let h = Noise.hash(Int32(seed), 11, 5), g = Noise.hash(Int32(seed), 3, 29) - 0.5, long = size.x > max(size.y, size.z) ? 0 : size.y > size.z ? 1 : 2
        let tone = Paint(lerp(tones.0, tones.1, 0.15 + 0.7 * h), .wood)
        if fine == 0 { p.box(size, bevel: round * 0.7, tone) } else { p.softBox(size, round: round, tone) }
        p.warp(from: 0) { q in q * (1 + 0.035 * g * Vec3(1, 1, 1)) + Vec3(g, h - 0.5, -g) * (q[long] / size[long]) * min(size.min() * 0.25, 0.03) }
        p.blend(from: 0, Pal.woodDark) { q, n in max(0, -n.y * 0.4) }
        p.blend(from: 0, Pal.hex(0xF0CD92)) { q, n in abs(n[long]) > 0.8 ? 0.65 : 0 }
        b.add(p.mesh, t)
    }
    /// Soft hewn stone block. `fine` 0 is a 44-triangle chamfered stone, 1 rounded, 2 rounded with a lumpy face.
    static func block(_ b: inout MeshBuilder, _ size: Vec3, seed: Int, round: Float = 0.07, moss: Float = 0, fine: Int = 1, _ t: simd_float4x4) {
        var p = MeshBuilder()
        let h = Noise.hash(Int32(seed), 7, 13), s = Float(seed) * 3.1
        let tone = Paint(lerp(Pal.stone, Pal.stoneLight, h * 0.8), .stone)
        if fine == 0 { p.box(size, bevel: round, tone) } else { p.softBox(size, round: round, cuts: fine - 1, tone) }
        p.warp(from: 0) { q in q + Vec3(Noise.value(q * 2.3 + s), Noise.value(q * 2.3 + s + 5), Noise.value(q * 2.3 + s + 9)) * min(size.min() * 0.09, 0.05) }
        p.blend(from: 0, Pal.stoneDark) { q, n in clamp(0.35 - q.y / size.y * 0.5 - n.y * 0.25, 0, 0.7) }
        if moss > 0 { p.blend(from: 0, Pal.moss) { q, n in moss * smoothstep01((n.y - 0.2) / 0.5) * smoothstep01(0.6 + Noise.value(q * 2 + s)) } }
        b.add(p.mesh, t)
    }
    /// Climbing vine with alternating leaves along `path`.
    static func vine(_ b: inout MeshBuilder, _ path: [Vec3], out: (Vec3) -> Vec3, leaf: Float, every: Int = 1, radius: Float = 0.025, seed: UInt64 = 1) {
        var rng = SeededRandom(seed)
        b.limb(path, [radius, radius * 0.4], steps: path.count - 1, segments: 5, Paint(Pal.hex(0x4C6B32), .foliage))
        for i in stride(from: 1, to: path.count, by: every) {
            let n = out(path[i]).unit, z = n, x = simd_cross(.up, z).unit, y = simd_cross(z, x)
            let f = simd_float4x4(columns: (Vec4(x, 0), Vec4(y, 0), Vec4(z, 0), Vec4(path[i], 1)))
            b.blade(leaf * rng.range(0.8, 1.25), [leaf * 0.08, leaf * 0.36, leaf * 0.3, 0], curl: 0.6, Paint(Pal.leaf, .foliage, sway: 0.08), tip: Pal.leafLight, f * .rotZ((i / every % 2 == 0 ? 1 : -1) * rng.range(1.0, 1.9)) * .rotX(0.35))
        }
    }
    /// Brass-framed glowing lamp, `h` tall, centred on `t`.
    static func lamp(_ b: inout MeshBuilder, height h: Float, emissive: Float, glass: Vec3 = Pal.amberLight, segments: Int = 14, _ t: simd_float4x4) {
        let k = b.mark
        b.lathe([Vec2(0, 0.30), Vec2(0.36, 0.28), Vec2(0.40, 0.33), Vec2(0.26, 0.42), Vec2(0.10, 0.48), Vec2(0.055, 0.52), Vec2(0, 0.54)].map { $0 * h }, segments: segments, Paint(Pal.brass, .metal), t)
        b.lathe([Vec2(0, -0.50), Vec2(0.20, -0.48), Vec2(0.34, -0.40), Vec2(0.33, -0.33), Vec2(0, -0.31)].map { $0 * h }, segments: segments, Paint(Pal.brass, .metal), t)
        b.ramp(from: k, Pal.brassDark, Pal.brassLight, t.position.y - h * 0.5, t.position.y + h * 0.55)
        b.puff(Vec3(0.27, 0.34, 0.27) * h, 4, Paint(glass, .glow, emissive: emissive), t * .translation(Vec3(0, -0.01 * h, 0)))
        for i in 0..<4 {
            let a = Float(i) * .pi / 2 + .pi / 4, d = Vec3(cos(a), 0, sin(a)) * h
            b.limb([d * 0.31 + Vec3(0, -0.35 * h, 0), d * 0.345, d * 0.33 + Vec3(0, 0.30 * h, 0)], [0.028 * h], steps: 3, segments: 5, Paint(Pal.brassDark, .metal), t)
        }
    }

    static func platformWood() -> MeshBuilder {
        var b = MeshBuilder()
        for i in 0..<5 { plank(&b, Vec3(0.575, 0.15, 2.96 - 0.10 * Noise.hash(Int32(i), 1, 1)), seed: i + 2, .translation(Vec3((Float(i) - 2) * 0.603, -0.078, 0.03 * Float(i % 2 * 2 - 1)))) }
        for z in [Float(-1.05), 0, 1.05] {
            let k = b.mark
            b.limb([Vec3(-1.40, -0.265, z), Vec3(1.40, -0.265, z)], [0.115, 0.125], steps: 1, segments: 10, Paint(Pal.wood, .wood))
            b.ramp(from: k, Pal.woodDark, Pal.wood, -0.38, -0.15)
            guard z != 0 else { continue }
            for x in [Float(-1.20), 1.20] { for o in [Float(-0.075), 0, 0.075] {   // rope lashings
                b.limb([Vec3(x + o, 0.0, z - 0.22), Vec3(x + o, 0.008, z), Vec3(x + o, 0.0, z + 0.22), Vec3(x + o, -0.20, z + 0.2), Vec3(x + o, -0.372, z), Vec3(x + o, -0.20, z - 0.2), Vec3(x + o, 0.0, z - 0.22)], [0.026], steps: 12, segments: 5, Paint(Pal.rope, .fabric))
            } }
        }
        b.occlude(0.25, strength: 0.7)
        return b
    }
    static func platformStone() -> MeshBuilder {
        var b = MeshBuilder()
        b.softBox(Vec3(3, 0.30, 3), round: 0.075, cuts: 5, Paint(Pal.stone, .stone), .translation(Vec3(0, -0.15, 0)))
        b.warp(from: 0) { p in
            let r = abs(p.x) + abs(p.z), chip = max(r - 2.72, 0) * 0.5                                       // clipped corners
            return Vec3(p.x - (p.x > 0 ? chip : -chip), p.y + (p.y < -0.1 ? 0.03 * Noise.value(p * 3) : 0), p.z - (p.z > 0 ? chip : -chip)) + Vec3(Noise.value(p * 2), 0, Noise.value(p * 2 + 7)) * 0.018
        }
        b.ramp(from: 0, Pal.stoneDark, Pal.stoneLight, -0.34, -0.02)
        var k = b.mark
        b.blob(Vec3(-1.5, -0.68, -1.5), Vec3(1.5, -0.12, 1.5), cell: 0.17, Paint(Pal.stoneDark, .stone)) { p in      // rough roots of the slab
            let taper = 1.28 + (p.y + 0.24) * 1.35 + 0.22 * Noise.value(p * 2.6)
            return max(Sdf.box(p, Vec3(0, -0.36, 0), Vec3(taper, 0.235, taper), round: 0.1), -0.6 - p.y)
        }
        b.ramp(from: k, Pal.hex(0x4E4E5C), Pal.stone, -0.62, -0.2)
        // Inlaid rune ring.
        k = b.mark
        b.ring(0.92, 0.045, segments: 36, sides: 6, flat: 0.2, Paint(Pal.rune, .glow, emissive: 1.1))
        for i in 0..<8 {
            let a = Float(i) * .pi / 4, long = i % 2 == 0
            b.softBox(Vec3(long ? 0.30 : 0.12, 0.018, 0.055), round: 0.008, Paint(Pal.rune, .glow, emissive: 1.1), .rotY(a) * .translation(Vec3(long ? 1.16 : 1.10, 0.001, 0)))
        }
        b.puff(Vec3(0.13, 0.012, 0.13), 3, Paint(Pal.rune, .glow, emissive: 1.4))
        for (x, z, s) in [(Float(-1.2), Float(-1.22), Float(0.30)), (1.32, 0.75, 0.22), (-1.34, 0.5, 0.18), (0.6, 1.36, 0.2)] {
            k = b.mark
            b.puff(Vec3(s, 0.05, s * 0.85), 3, Paint(Pal.moss, .grass), .translation(Vec3(x, -0.012, z))) { d in 1 + 0.25 * Noise.value(d * 3 + x) }
            b.ramp(from: k, Pal.leafDark, Pal.moss, -0.06, 0.03)
        }
        b.occlude(0.2, strength: 0.55)
        return b
    }
    static func platformLeaf() -> MeshBuilder {
        var b = MeshBuilder()
        let top: [Vec2] = [Vec2(1.60, 0.035), Vec2(1.55, 0.045), Vec2(1.42, 0.012), Vec2(1.15, -0.004), Vec2(0.8, 0), Vec2(0.4, 0), Vec2(0, 0)]
        b.lathe([Vec2(0, -0.25), Vec2(0.16, -0.24), Vec2(0.30, -0.15), Vec2(0.7, -0.10), Vec2(1.2, -0.075), Vec2(1.5, -0.04), Vec2(1.60, 0.0)] + top, segments: 60, Paint(Pal.leaf, .foliage))
        b.warp(from: 0) { p in
            let a = atan2(p.z, p.x), r = simd_length(p.xz) / 1.6, d = wrapAngle(a - .pi / 2), notch = exp(-d * d / 0.012)
            let m = 1 - 0.42 * notch * r - 0.022 * r * (1 - cos(a * 12)), vein = abs(cos(a * 6))
            return Vec3(p.x * m, p.y - (p.y > -0.02 ? 0.02 * r * (1 - r * 0.6) * (1 - powf(vein, 6)) : 0), p.z * m)
        }
        b.ramp(from: 0, Pal.hex(0x7A3F62), Pal.leaf, -0.13, -0.03)
        b.blend(from: 0, Pal.leafLight) { p, n in
            guard p.y > -0.03 else { return 0 }
            let r = simd_length(p.xz), a = atan2(p.z, p.x)
            return max(smoothstep01((abs(cos(a * 6)) - 0.94) / 0.05) * 0.85, smoothstep01((r - 1.28) / 0.28) * 0.7, 0.7 * (1 - smoothstep01(r / 0.35)))
        }
        for (x, z, s) in [(Float(0.75), Float(-0.55), Float(0.085)), (0.9, -0.4, 0.05), (-0.55, 0.72, 0.07), (-1.0, -0.35, 0.055)] { b.puff(Vec3(s, s * 0.55, s), 3, Paint(Pal.hex(0xCFF6FF), .water, emissive: 0.15), .translation(Vec3(x, 0.004, z))) }
        b.occlude(0.25, strength: 0.3)
        return b
    }
    /// Mushroom cap: domed top, rolled lip and gilled underside. `rim` is the radius, `y0` the lip height.
    static func mushroomCap(_ b: inout MeshBuilder, rim: Float, y0: Float, height: Float, segments: Int, gills: Int, base: Vec3, crown: Vec3, gill: Vec3, emissive: Float = 0, gillGlow: Float = 0, _ t: simd_float4x4 = .identity) {
        var c = MeshBuilder()
        c.lathe([Vec2(rim * 0.99, y0 - height * 0.02), Vec2(rim * 1.0, y0 + height * 0.06), Vec2(rim * 0.965, y0 + height * 0.26), Vec2(rim * 0.88, y0 + height * 0.50), Vec2(rim * 0.72, y0 + height * 0.73), Vec2(rim * 0.50, y0 + height * 0.89), Vec2(rim * 0.25, y0 + height * 0.975), Vec2(0, y0 + height)], segments: segments, Paint(base, .mushroom, emissive: emissive))
        c.ramp(from: 0, base, crown, y0, y0 + height)
        let k = c.mark
        c.lathe([Vec2(rim * 0.12, y0 + height * 0.18), Vec2(rim * 0.55, y0 + height * 0.14), Vec2(rim * 0.88, y0 + height * 0.0), Vec2(rim * 0.99, y0 - height * 0.02)], segments: gills * 2, Paint(gill, .mushroom, emissive: gillGlow))
        c.warp(from: k) { p in
            let g = Int((atan2(p.z, p.x) / .pi * Float(gills)).rounded()) & 1, r = simd_length(p.xz) / rim
            return p + Vec3(0, g == 0 || r > 0.95 ? 0 : -height * 0.09 * (1 - r * 0.6), 0)
        }
        c.blend(from: k, gill * 0.55) { p, _ in Int((atan2(p.z, p.x) / .pi * Float(gills)).rounded()) & 1 == 0 ? 0.6 : 0 }
        b.add(c.mesh, t)
    }
    static func springcap() -> MeshBuilder {
        var b = MeshBuilder()
        b.lathe([Vec2(0, 0), Vec2(0.52, 0), Vec2(0.56, 0.05), Vec2(0.44, 0.16), Vec2(0.37, 0.30), Vec2(0.40, 0.42), Vec2(0.48, 0.52)], segments: 20, Paint(Pal.cream, .mushroom))
        b.ramp(from: 0, Pal.hex(0xC7A483), Pal.cream, 0, 0.4)
        var k = b.mark                                                         // frilled collar
        b.lathe([Vec2(0.36, 0.36), Vec2(0.60, 0.27), Vec2(0.62, 0.29), Vec2(0.38, 0.42)], segments: 28, Paint(Pal.cream, .mushroom))
        b.warp(from: k) { p in p + Vec3(0, simd_length(p.xz) > 0.5 ? 0.035 * cos(atan2(p.z, p.x) * 7) : 0, 0) }
        func dome(_ a: Float, _ u: Float) -> (Vec3, Vec3) {                    // u: 0 at the crown, 1 at the lip
            let n = Vec3(cos(a) * sin(u * 1.45), cos(u * 1.45), sin(a) * sin(u * 1.45)); return (Vec3(n.x * 1.09, 0.44 + n.y * 0.455, n.z * 1.09), Vec3(n.x, n.y * 2.2, n.z).unit)
        }
        mushroomCap(&b, rim: 1.1, y0: 0.42, height: 0.48, segments: 32, gills: 18, base: Pal.hex(0x1F7F96), crown: Pal.hex(0x45C2A6), gill: Pal.hex(0xFFE3C0))
        k = b.mark                                                             // springy golden coil from crown to lip
        b.limb((0...64).map { let u = 0.10 + 0.84 * Float($0) / 64; return dome(u * 17, u).0 }, [0.075, 0.062, 0.05], steps: 72, segments: 6, Paint(Pal.amberLight, .mushroom, emissive: 0.12))
        b.ramp(from: k, Pal.hex(0xF0A23C), Pal.hex(0xFFE9A8), 0.45, 0.9)
        b.puff(Vec3(0.13, 0.09, 0.13), 3, Paint(Pal.amberLight, .mushroom, emissive: 0.2), .translation(dome(0, 0).0))
        b.occlude(0.22, strength: 0.65, shade: Pal.hex(0x8A4A5C), ground: 0.12)
        return b
    }

    static func greatLantern() -> MeshBuilder {
        var b = MeshBuilder()
        // Plinth: three worn steps with a rune band.
        var k = b.mark
        b.lathe([Vec2(0, 0), Vec2(1.28, 0), Vec2(1.30, 0.05), Vec2(1.30, 0.24), Vec2(1.24, 0.30), Vec2(1.08, 0.31), Vec2(1.06, 0.36), Vec2(1.06, 0.60), Vec2(1.0, 0.66), Vec2(0.80, 0.67), Vec2(0.76, 0.74), Vec2(0.74, 0.92), Vec2(0.66, 1.0), Vec2(0.44, 1.03), Vec2(0, 1.05)], segments: 40, Paint(Pal.stone, .stone))
        b.warp(from: k) { p in
            let a = atan2(p.z, p.x), joint = powf(abs(cos(a * 5)), 24), r = simd_length(p.xz)
            let m = 1 - (r > 0.7 ? 0.028 * joint : 0) + 0.012 * Noise.value(p * 3); return Vec3(p.x * m, p.y, p.z * m)
        }
        b.ramp(from: k, Pal.stoneDark, Pal.stoneLight, -0.1, 0.95)
        b.blend(from: k, Pal.moss) { p, n in n.y > 0.5 ? smoothstep01(Noise.fbm(p * 2.4) * 3) * 0.8 : 0 }
        for i in 0..<10 {
            let a = (Float(i) + 0.5) / 10 * 2 * .pi
            b.softBox(Vec3(i % 2 == 0 ? 0.14 : 0.07, 0.13, 0.03), round: 0.012, Paint(Pal.rune, .glow, emissive: 0.5), .rotY(a) * .translation(Vec3(0, 0.48, 1.055)) * .rotZ(.pi / 4))
        }
        // Twisted column rising into a leaf-cupped bowl.
        k = b.mark
        b.lathe([Vec2(0.50, 1.0), Vec2(0.42, 1.12), Vec2(0.33, 1.32), Vec2(0.28, 1.6), Vec2(0.26, 1.85), Vec2(0.27, 2.1), Vec2(0.31, 2.35), Vec2(0.36, 2.5)], segments: 24, Paint(Pal.brass, .metal))
        b.warp(from: k) { p in let a = atan2(p.z, p.x), m = 1 + 0.10 * cos(a * 6 + p.y * 3.4); return Vec3(p.x * m, p.y, p.z * m) }
        b.ramp(from: k, Pal.brassDark, Pal.brass, 0.9, 2.5)
        for y in [Float(1.07), 1.72, 2.48] { b.ring(y == 1.72 ? 0.29 : y > 2 ? 0.38 : 0.46, 0.065, segments: 22, sides: 7, Paint(Pal.brass, .metal), .translation(Vec3(0, y, 0))) }
        k = b.mark
        b.lathe([Vec2(0.30, 2.5), Vec2(0.55, 2.58), Vec2(0.74, 2.74), Vec2(0.86, 2.95), Vec2(0.94, 3.0), Vec2(0.94, 3.08), Vec2(0.84, 3.09), Vec2(0.74, 3.0), Vec2(0.5, 2.96), Vec2(0, 2.95)], segments: 28, Paint(Pal.brass, .metal))
        b.ramp(from: k, Pal.brassDark, Pal.brassLight, 2.45, 3.1)
        b.puff(Vec3(0.55, 0.10, 0.55), 4, Paint(Pal.hex(0x3A2A30), .stone), .translation(Vec3(0, 3.0, 0))) { d in 1 + 0.2 * Noise.value(d * 4) }
        for i in 0..<8 {
            let a = Float(i) / 8 * 2 * .pi
            b.blade(0.62, [0.10, 0.17, 0.14, 0], curl: 0.75, Paint(Pal.hex(0x3E9A84), .metal), tip: Pal.hex(0x9BE0B8), .rotY(a) * .translation(Vec3(0, 2.46, 0.36)) * .rotX(0.75))
        }
        // Six ribs swelling around the flame, tied by a waist hoop.
        for i in 0..<6 {
            let a = Float(i) / 6 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)); k = b.mark
            b.limb([d * 0.88 + Vec3(0, 3.04, 0), d * 1.06 + Vec3(0, 3.40, 0), d * 1.07 + Vec3(0, 3.85, 0), d * 0.90 + Vec3(0, 4.28, 0)], [0.052, 0.042, 0.042, 0.052], steps: 8, segments: 7, Paint(Pal.brass, .metal))
            b.ramp(from: k, Pal.brassDark, Pal.brassLight, 2.9, 4.3)
            b.puff(Vec3(repeating: 0.085), 2, Paint(Pal.brassLight, .metal), .translation(d * 1.10 + Vec3(0, 3.62, 0)))
        }
        b.ring(1.075, 0.035, segments: 36, sides: 6, Paint(Pal.brass, .metal), .translation(Vec3(0, 3.62, 0)))
        // Acorn roof with a curled finial and little hanging drops.
        b.ring(0.92, 0.07, segments: 28, sides: 6, Paint(Pal.brass, .metal), .translation(Vec3(0, 4.30, 0)))
        acornCap(&b, radius: 1.03, height: 0.45, rows: 4, count: 12, dark: Pal.hex(0x1F5560), mid: Pal.hex(0x2F8C86), light: Pal.hex(0x86DCC0), .translation(Vec3(0, 4.38, 0)))
        k = b.mark
        b.limb([Vec3(0, 4.78, 0), Vec3(-0.01, 4.90, 0), Vec3(0.05, 4.965, 0), Vec3(0.115, 4.93, 0), Vec3(0.10, 4.87, 0)], [0.075, 0.045, 0.03, 0.03], steps: 9, segments: 8, Paint(Pal.brass, .metal))
        for i in 0..<6 {
            let a = (Float(i) + 0.5) / 6 * 2 * .pi, p = Vec3(cos(a) * 1.05, 4.20, sin(a) * 1.05)
            b.lathe([Vec2(0, -0.13), Vec2(0.045, -0.07), Vec2(0.03, 0.0), Vec2(0.008, 0.05), Vec2(0, 0.13)], segments: 6, Paint(Pal.amberLight, .crystal, emissive: 0.4), .translation(p))
        }
        let climb = (0...16).map { i -> Vec3 in let u = Float(i) / 16, a = 0.6 + u * 7.5, r = lerp(0.62, 0.34, smoothstep01(u * 2)); return Vec3(cos(a) * r, 0.98 + u * 1.45, sin(a) * r) }
        vine(&b, climb, out: { $0.flat }, leaf: 0.20, radius: 0.028, seed: 5)
        b.occlude(0.4, strength: 0.65, ground: 0.25)
        return b
    }
    static func lanternFlame() -> MeshBuilder {
        var b = MeshBuilder()
        b.lathe([Vec2(0, 0), Vec2(0.17, 0.02), Vec2(0.29, 0.12), Vec2(0.33, 0.26), Vec2(0.30, 0.42), Vec2(0.235, 0.58), Vec2(0.165, 0.74), Vec2(0.10, 0.90), Vec2(0.045, 1.06), Vec2(0, 1.2)], segments: 18, Paint(Pal.amber, .glow, emissive: 3))
        b.warp(from: 0) { p in
            let u = p.y / 1.2, a = atan2(p.z, p.x) , m = 1 + 0.13 * cos(a * 5 + u * 5) * smoothstep01(u * 4) * (1 - u)
            return Vec3(p.x * m + 0.07 * sin(u * 5) * u, p.y, p.z * m + 0.05 * cos(u * 4 + 1) * u)
        }
        for i in 0..<7 {
            let a = Float(i) / 7 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)), side = Vec3(-sin(a), 0, cos(a)), h: Float = 0.52 + 0.16 * Noise.hash(Int32(i), 5, 2)
            b.spike(d * 0.20 + Vec3(0, 0.10, 0), d * 0.30 + side * 0.12 + Vec3(0, h, 0), 0.12, bend: d * 0.09, rings: 4, segments: 6, Paint(Pal.amber, .glow, emissive: 2.6))
        }
        let lo = MeshBuilder.linear(Pal.hex(0xFF7A18)), mid = MeshBuilder.linear(Pal.hex(0xFFCF5A)), hi = MeshBuilder.linear(Pal.hex(0xFF5A10))
        for i in 0..<b.mark { let u = b.mesh.vertices[i].position.y / 1.2; b.mesh.vertices[i].color = Vec4(u < 0.3 ? lerp(lo, mid, smoothstep01(u / 0.3)) : lerp(mid, hi, smoothstep01((u - 0.3) / 0.6)), lerp(2.4, 1.7, u)) }
        b.sway(from: 0, 0.1, 1.2, 0.25)
        return b
    }
    static func checkpointPost() -> MeshBuilder {
        var b = MeshBuilder()
        for i in 0..<6 { let a = Float(i) / 6 * 2 * .pi + 0.3, s: Float = 0.15 + 0.03 * Noise.hash(Int32(i), 2, 2); b.puff(Vec3(s, s * 0.72, s * 0.9), 3, Paint(lerp(Pal.stone, Pal.stoneLight, Noise.hash(Int32(i), 9, 9)), .stone), .translation(Vec3(cos(a) * 0.17, 0.06, sin(a) * 0.17)) * .rotY(a)) { d in 1 + 0.12 * Noise.value(d * 2 + a) } }
        for i in 0..<b.mark { b.mesh.vertices[i].position.y = max(b.mesh.vertices[i].position.y, 0) }
        var k = b.mark
        b.limb([Vec3(0, 0.05, 0), Vec3(0.03, 0.5, 0), Vec3(-0.02, 1.0, 0), Vec3(0, 1.44, 0)], [0.085, 0.065, 0.055, 0.06], steps: 9, segments: 9, Paint(Pal.wood, .wood))
        b.ramp(from: k, Pal.woodDark, Pal.woodLight, 0, 1.5)
        b.ring(0.07, 0.022, segments: 14, sides: 6, Paint(Pal.brass, .metal), .translation(Vec3(0, 1.40, 0)))
        lamp(&b, height: 0.40, emissive: 0.35, .translation(Vec3(0, 1.665, 0)))
        // Two ribbons tied under the lamp.
        for (a, c, l) in [(Float(0.5), Pal.coral, Float(0.42)), (-0.6, Pal.teal, 0.34)] {
            k = b.mark
            b.limb([Vec3(0.05, 1.31, 0), Vec3(0.17, 1.29, 0), Vec3(0.24, 1.31 - l * 0.5, 0.02), Vec3(0.30, 1.31 - l, 0)], [0.03, 0.05, 0.045, 0.02], steps: 7, segments: 6, flat: 0.16, side: Vec3(0, 0.25, 1), Paint(c, .fabric), .rotY(a))
            for i in k..<b.mark { b.mesh.vertices[i].normal.w = clamp(simd_length(b.mesh.vertices[i].position.xyz.xz) * 0.5, 0, 0.15) }
        }
        b.ring(0.062, 0.028, segments: 12, sides: 6, Paint(Pal.coral, .fabric), .translation(Vec3(0.005, 1.31, 0)))
        b.occlude(0.12, strength: 0.6, ground: 0.12)
        return b
    }

    static func chestBase() -> MeshBuilder {
        var b = MeshBuilder()
        for i in 0..<2 {                                                        // two courses of boards per side
            let y = 0.155 + Float(i) * 0.245
            for s in [Float(-1), 1] {
                plank(&b, Vec3(1.02, 0.235, 0.075), seed: i * 4 + (s > 0 ? 1 : 2), .translation(Vec3(0, y, 0.30 * s)))
                plank(&b, Vec3(0.075, 0.235, 0.56), seed: i * 4 + (s > 0 ? 3 : 7), .translation(Vec3(0.475 * s, y, 0)))
            }
        }
        b.softBox(Vec3(0.94, 0.06, 0.58), round: 0.02, Paint(Pal.woodDark, .wood), .translation(Vec3(0, 0.07, 0)))
        b.softBox(Vec3(0.88, 0.05, 0.53), round: 0.02, Paint(Pal.hex(0xFFD76A), .glow, emissive: 1.3), .translation(Vec3(0, 0.40, 0)))    // the light inside
        for x in [Float(-1), 1] { for z in [Float(-1), 1] {
            let k = b.mark
            b.softBox(Vec3(0.13, 0.54, 0.13), round: 0.03, Paint(Pal.brass, .metal), .translation(Vec3(0.485 * x, 0.275, 0.285 * z)))
            b.puff(Vec3(0.085, 0.05, 0.085), 2, Paint(Pal.brass, .metal), .translation(Vec3(0.475 * x, 0.045, 0.275 * z)))
            b.ramp(from: k, Pal.brassDark, Pal.brassLight, 0, 0.55)
        } }
        let k = b.mark
        b.slab([Vec2(-0.12, 0.13), Vec2(-0.12, -0.03), Vec2(-0.06, -0.12), Vec2(0, -0.15), Vec2(0.06, -0.12), Vec2(0.12, -0.03), Vec2(0.12, 0.13)], depth: 0.05, bevel: 0.015, Paint(Pal.brass, .metal), .translation(Vec3(0, 0.40, -0.352)))
        b.ramp(from: k, Pal.brass, Pal.brassLight, 0.25, 0.53)
        b.puff(Vec3(0.032, 0.032, 0.02), 2, Paint(Pal.hex(0x3A2230)), .translation(Vec3(0, 0.40, -0.376)))
        b.softBox(Vec3(0.022, 0.07, 0.02), round: 0.006, Paint(Pal.hex(0x3A2230)), .translation(Vec3(0, 0.355, -0.376)))
        b.occlude(0.14, strength: 0.65, ground: 0.12)
        return b
    }
    static func chestLid() -> MeshBuilder {
        var b = MeshBuilder()
        let r: Float = 0.355, c = Vec3(0, 0.02, -0.35)
        for i in 0..<6 {                                                        // barrel staves
            let a = (Float(i) + 0.5) / 6 * .pi
            plank(&b, Vec3(1.0, 0.075, 0.196), seed: i + 20, round: 0.025, .translation(c + Vec3(0, sin(a) * (r - 0.05) * 0.92, cos(a) * (r - 0.05))) * .rotX(.pi / 2 - a))
        }
        let half = (0...12).map { i -> Vec2 in let a = Float(i) / 12 * .pi; return Vec2(cos(a) * (r - 0.03), sin(a) * (r - 0.03) * 0.92) }
        for s in [Float(-1), 1] { b.slab(half, depth: 0.05, bevel: 0.012, Paint(Pal.wood, .wood), .translation(c + Vec3(0.47 * s, 0, 0)) * .rotY(.pi / 2)) }
        b.softBox(Vec3(0.92, 0.03, 0.62), round: 0.01, Paint(Pal.hex(0x7A2F3A), .fabric), .translation(c + Vec3(0, 0.012, 0)))
        for x in [Float(-0.485), 0, 0.485] {
            let k = b.mark, arc = (0...10).map { i -> Vec3 in let a = Float(i) / 10 * .pi; return c + Vec3(x, sin(a) * r * 0.95 - 0.005, cos(a) * r) }
            b.limb(arc, [0.066], steps: 10, segments: 8, flat: 0.34, side: Vec3(1, 0, 0), Paint(Pal.brass, .metal))
            b.ramp(from: k, Pal.brassDark, Pal.brassLight, 0, 0.36)
            for a in [Float(0.5), 1.1, 2.0, 2.65] { b.puff(Vec3(0.022, 0.022, 0.022), 1, Paint(Pal.brassLight, .metal), .translation(c + Vec3(x, sin(a) * r * 1.01, cos(a) * (r + 0.02)))) }
        }
        b.slab([Vec2(-0.075, 0.10), Vec2(-0.075, -0.05), Vec2(0, -0.09), Vec2(0.075, -0.05), Vec2(0.075, 0.10)], depth: 0.05, bevel: 0.014, Paint(Pal.brassLight, .metal), .translation(Vec3(0, 0.025, -0.725)))
        b.occlude(0.12, strength: 0.55)
        return b
    }

    static func crackedRock() -> MeshBuilder {
        var b = MeshBuilder()
        let c = Vec3(0, 1.0, 0), rock = Sdf.Boulder(Vec3(1.34, 1.24, 1.32), faces: 15, seed: 12)
        let cuts: [(Vec3, Float)] = [(Vec3(0.85, 0.35, 0.3).unit, 0.08), (Vec3(-0.45, 0.35, 0.8).unit, -0.12), (Vec3(0.2, 0.9, -0.35).unit, 0.02)]
        b.blob(Vec3(-1.5, -0.12, -1.5), Vec3(1.5, 2.4, 1.5), cell: 0.145, Paint(Pal.stone, .stone)) { p in
            let q = p - c; var groove = Float.infinity
            let wob = Noise.value(q * 1.7) * 0.22
            for (n, o) in cuts { groove = min(groove, abs(simd_dot(q, n) + o + wob)) }
            return max(Sdf.cut(rock(q), max(groove - 0.095, 0.84 - simd_length(q)), 0.10), -p.y)
        }
        b.ramp(from: 0, Pal.hex(0x5C5566), Pal.stoneLight, 0, 2.1)
        b.mottle(from: 0, 0.18, frequency: 2)
        b.blend(from: 0, Pal.hex(0xFF7A2A), emissive: 1.6) { p, _ in smoothstep01((1.06 - simd_length(p - c)) / 0.14) * smoothstep01(p.y / 0.15) }
        b.puff(Vec3(repeating: 0.96), 6, Paint(Pal.hex(0xFF8A24), .glow, emissive: 1.6), .translation(c))
        b.occlude(0.3, strength: 0.5, ground: 0.3)
        return b
    }

    static func gateDoor() -> MeshBuilder {
        var b = MeshBuilder()
        func arch(_ x: Float, _ r: Float) -> Float { 2.5 + sqrt(max(r * r - x * x, 0)) }
        for i in 0..<8 {                                                        // vertical timbers trimmed to the arch
            let x0 = -1.86 + Float(i) * 0.465, x1 = x0 + 0.47, k = b.mark, h = Noise.hash(Int32(i), 4, 4)
            let top = (0...3).map { j -> Vec2 in let x = lerp(x1, x0, Float(j) / 3); return Vec2(x, arch(x, 1.88)) }
            b.slab([Vec2(x0, 0.03), Vec2((x0 + x1) / 2, 0.03), Vec2(x1, 0.03), Vec2(x1, 1.3)] + top + [Vec2(x0, 1.3)], depth: 0.30 + 0.05 * h, bevel: 0.03, Paint(Pal.wood, .wood))
            b.ramp(from: k, lerp(Pal.woodDark, Pal.wood, h * 0.4), lerp(Pal.wood, Pal.woodLight, 0.3 + h * 0.7), 0, 4.2)
        }
        // Forged frame following the arch, and two strap bands with studs.
        var k = b.mark
        var frame = [Vec3(1.88, 0.06, 0), Vec3(1.88, 1.25, 0)]
        frame += (0...14).map { i in let a = Float(i) / 14 * .pi; return Vec3(cos(a) * 1.88, 2.5 + sin(a) * 1.88, 0) } + [Vec3(-1.88, 1.25, 0), Vec3(-1.88, 0.06, 0)]
        b.limb(frame, [0.25], steps: frame.count - 1, segments: 8, flat: 0.48, side: Vec3(0, 0, 1), Paint(Pal.iron, .metal))
        b.softBox(Vec3(3.9, 0.22, 0.46), round: 0.05, Paint(Pal.iron, .metal), .translation(Vec3(0, 0.12, 0)))
        for y in [Float(1.05), 3.80] { b.softBox(Vec3(y > 2 ? 2.62 : 3.7, 0.24, 0.43), round: 0.05, Paint(Pal.iron, .metal), .translation(Vec3(0, y, 0))) }
        b.ramp(from: k, Pal.hex(0x33384A), Pal.hex(0x7D8598), 0, 4.4)
        k = b.mark
        for sg in [Float(-1), 1] {
            for y in [Float(1.05), 3.80] { for i in 0..<6 { let x = (Float(i) - 2.5) * (y > 2 ? 0.42 : 0.62); b.puff(Vec3(0.062, 0.062, 0.045), 2, Paint(Pal.brass, .metal), .translation(Vec3(x, y, 0.215 * sg))) } }
            // Lamp niche: a sun-rayed roundel with a cup for the live flame at (0, 2.7, 0.34).
            let t = T.translation(Vec3(0, 2.96, 0.17 * sg)) * (sg > 0 ? .identity : .rotY(.pi))
            b.ring(0.50, 0.07, segments: 28, sides: 7, Paint(Pal.brass, .metal), t * .rotX(.pi / 2))
            b.puff(Vec3(0.49, 0.49, 0.06), 5, Paint(Pal.tealDark, .metal), t)
            b.lathe([Vec2(0, -0.15), Vec2(0.07, -0.14), Vec2(0.17, -0.06), Vec2(0.21, 0.03), Vec2(0.17, 0.035), Vec2(0, -0.02)], segments: 14, Paint(Pal.brass, .metal), t * .translation(Vec3(0, -0.27, 0.17)))
            for i in 0..<8 { let a = Float(i) * .pi / 4; b.spike(Vec3(cos(a), sin(a), 0) * 0.52, Vec3(cos(a), sin(a), 0) * (i % 2 == 0 ? 0.76 : 0.67), 0.065, segments: 5, Paint(Pal.brass, .metal), tip: Pal.brassLight, t) }
        }
        b.occlude(0.25, strength: 0.6, ground: 0.3)
        return b
    }

    static func pinwheelStand() -> MeshBuilder {
        var b = MeshBuilder()
        b.puff(Vec3(0.34, 0.16, 0.34), 5, Paint(Pal.stone, .stone), .translation(Vec3(0, 0.05, 0))) { d in 1 + 0.16 * Noise.value(d * 2.2) }
        for i in 0..<b.mark { b.mesh.vertices[i].position.y = max(b.mesh.vertices[i].position.y, 0) }
        b.ramp(from: 0, Pal.stoneDark, Pal.stoneLight, 0, 0.2)
        var k = b.mark
        b.limb([Vec3(0, 0.05, 0), Vec3(0.03, 0.8, 0), Vec3(-0.02, 1.5, 0), Vec3(0, 2.24, 0)], [0.09, 0.07, 0.06, 0.065], steps: 9, segments: 9, Paint(Pal.wood, .wood))
        b.ramp(from: k, Pal.woodDark, Pal.woodLight, 0, 2.3)
        b.limb([Vec3(0, 2.2, 0.09), Vec3(0, 2.2, -0.13)], [0.045], steps: 1, segments: 8, Paint(Pal.brassDark, .metal))
        for y in [Float(0.62), 2.02] { b.ring(0.075, 0.022, segments: 12, sides: 6, Paint(Pal.brass, .metal), .translation(Vec3(y < 1 ? 0.024 : -0.005, y, 0))) }
        k = b.mark                                                               // weather-vane tail feather
        b.limb([Vec3(0, 2.2, 0.06), Vec3(0, 2.23, 0.34)], [0.022, 0.018], steps: 1, segments: 6, Paint(Pal.brassDark, .metal))
        b.slab([Vec2(-0.02, -0.03), Vec2(0.26, -0.15), Vec2(0.20, 0.0), Vec2(0.26, 0.15), Vec2(-0.02, 0.03)], depth: 0.03, bevel: 0.008, Paint(Pal.teal, .wood), .translation(Vec3(0, 2.23, 0.32)) * .rotY(-.pi / 2))
        let climb = (0...8).map { i -> Vec3 in let u = Float(i) / 8, a = u * 6; return Vec3(cos(a) * 0.09, 0.12 + u * 0.85, sin(a) * 0.09) }
        vine(&b, climb, out: { $0.flat }, leaf: 0.11, radius: 0.014, seed: 9)
        b.occlude(0.12, strength: 0.6, ground: 0.12)
        return b
    }
    static func pinwheelBlades() -> MeshBuilder {
        var b = MeshBuilder()
        let colours = [Pal.coral, Pal.amber, Pal.teal]
        for i in 0..<6 {                                                         // cupped paper vanes, each a curl from hub to tip
            let c = colours[i % 3], t = T.rotZ(Float(i) * .pi / 3)
            var m = MeshBuilder(); let n = 6
            for sg in [Float(-1), 1] {
                let base = UInt32(m.mark)
                for r in 0...n { for w in 0...3 {
                    let u = Float(r) / Float(n), v = Float(w) / 3, wide = 0.40 * sin(min(u * 1.25 + 0.12, 1) * .pi * 0.62) * (1 - powf(u, 5) * 0.75)
                    var x = MeshBuilder.vertex(Vec3(v * wide, 0.07 + u * 0.81, -0.02 - 0.20 * v * v * (1 - 0.35 * u)), Vec3(0, 0, sg), Paint(c, .fabric))
                    x.color = Vec4(MeshBuilder.linear(v < 0.1 ? c * 0.7 : v > 0.9 ? Pal.cream : lerp(c, Pal.cream, 0.12 + 0.18 * u)), 0.08); m.mesh.vertices.append(x)
                } }
                for r in 0..<UInt32(n) { for w in 0..<UInt32(3) { let a = base + r * 4 + w, e = a + 1, d = a + 4, f = d + 1; m.mesh.indices += sg > 0 ? [a, e, f, a, f, d] : [a, f, e, a, d, f] } }
            }
            // Give each side its own smooth normals (the two sheets share positions).
            let half = m.mark / 2, tri = m.mesh.indices.count / 2
            for s in 0..<2 {
                var side = MeshBuilder(); side.mesh.vertices = Array(m.mesh.vertices[s * half..<(s + 1) * half]); side.mesh.indices = m.mesh.indices[s * tri..<(s + 1) * tri].map { $0 - UInt32(s * half) }
                side.recomputeNormals(); b.add(side.mesh, t)
            }
            b.limb([Vec3(0, 0.05, 0.004), Vec3(0, 0.89, 0.0)], [0.014, 0.009], steps: 1, segments: 5, Paint(Pal.woodLight, .wood), t)
        }
        b.puff(Vec3(0.10, 0.10, 0.07), 4, Paint(Pal.brass, .metal), .translation(Vec3(0, 0, -0.04)))
        b.puff(Vec3(0.05, 0.05, 0.035), 3, Paint(Pal.brassLight, .metal, emissive: 0.1), .translation(Vec3(0, 0, -0.105)))
        return b
    }

    static func brazier() -> MeshBuilder {
        var b = MeshBuilder()
        b.lathe([Vec2(0, 0), Vec2(0.36, 0), Vec2(0.38, 0.05), Vec2(0.34, 0.13), Vec2(0.22, 0.17), Vec2(0.15, 0.28), Vec2(0.14, 0.42), Vec2(0.19, 0.54), Vec2(0.32, 0.64), Vec2(0.45, 0.78), Vec2(0.52, 0.94), Vec2(0.55, 1.02), Vec2(0.53, 1.08), Vec2(0.46, 1.08), Vec2(0.42, 1.0), Vec2(0, 0.96)], segments: 28, Paint(Pal.stone, .stone))
        b.warp(from: 0) { p in let a = atan2(p.z, p.x), r = simd_length(p.xz), m = 1 + (p.y > 0.55 && r > 0.25 ? 0.035 * cos(a * 7) : 0) + 0.03 * Noise.value(p * 4); return Vec3(p.x * m, p.y, p.z * m) }
        b.ramp(from: 0, Pal.stoneDark, Pal.stoneLight, 0, 1.05)
        b.blend(from: 0, Pal.hex(0x2E2430)) { p, n in p.y > 0.9 && n.y > 0.2 && simd_length(p.xz) < 0.47 ? 0.85 : 0 }
        b.ring(0.185, 0.045, segments: 18, sides: 6, Paint(Pal.brass, .metal), .translation(Vec3(0, 0.50, 0)))
        for i in 0..<7 {
            let a = (Float(i) + 0.5) / 7 * 2 * .pi, t = T.rotY(a) * .translation(Vec3(0, 0.88, 0.50)) * .rotX(-0.35)
            b.softBox(Vec3(0.09, 0.09, 0.04), round: 0.012, Paint(Pal.hex(0xFF9A3C), .glow, emissive: 0.45), t * .rotZ(.pi / 4))
        }
        var rng = SeededRandom(4)
        for i in 0..<11 {                                                        // charcoal and kindling
            let a = Float(i) * 2.4, r = 0.10 + 0.26 * sqrt(Float(i) / 11), s = rng.range(0.07, 0.115)
            b.puff(Vec3(s, s * 0.8, s), 2, Paint(lerp(Pal.hex(0x2A2028), Pal.hex(0x5A3A34), rng.unit()), .stone), .translation(Vec3(cos(a) * r, 1.0, sin(a) * r)) * .rotX(a)) { d in 1 + 0.2 * Noise.value(d * 2 + a) }
        }
        for i in 0..<3 { let a = Float(i) * 2.1 + 0.4; b.limb([Vec3(cos(a) * 0.36, 1.04, sin(a) * 0.36), Vec3(-cos(a) * 0.08, 1.12, -sin(a) * 0.08)], [0.04, 0.032], steps: 1, segments: 7, Paint(Pal.woodDark, .wood)) }
        b.occlude(0.2, strength: 0.6, ground: 0.12)
        return b
    }

    static func signpost() -> MeshBuilder {
        var b = MeshBuilder()
        b.limb([Vec3(0, -0.05, 0.03), Vec3(0.015, 0.6, 0.03), Vec3(-0.01, 1.24, 0.03)], [0.07, 0.058, 0.05], steps: 6, segments: 9, Paint(Pal.wood, .wood))
        b.ramp(from: 0, Pal.woodDark, Pal.woodLight, 0, 1.3)
        for i in 0..<b.mark { b.mesh.vertices[i].position.y = max(b.mesh.vertices[i].position.y, 0) }
        let t = T.translation(Vec3(0, 0.90, -0.055)) * .rotZ(0.05) * .rotY(.pi), k = b.mark
        for (y, w, s) in [(Float(0.125), Float(0.98), 3), (-0.125, 0.92, 8)] { plank(&b, Vec3(w, 0.24, 0.07), seed: s, t * .translation(Vec3(0, y, 0))) }
        b.blend(from: k, Pal.woodDark) { p, _ in abs(p.y - 0.90) < 0.02 ? 0.4 : 0 }
        // Carved scribbles and a little painted lantern.
        for (y, x0, x1) in [(Float(0.17), Float(-0.08), Float(0.38)), (0.085, -0.08, 0.30), (-0.08, -0.08, 0.36), (-0.165, -0.08, 0.20)] {
            let pts = (0...8).map { i -> Vec3 in let u = Float(i) / 8; return Vec3(lerp(x0, x1, u), y + 0.012 * sin(u * 19 + y * 30), 0.036) }
            b.limb(pts, [0, 0.013, 0.013, 0], steps: 8, segments: 4, flat: 0.6, side: Vec3(0, 1, 0), Paint(Pal.hex(0x5A3220)), t)
        }
        b.slab([Vec2(0, -0.10), Vec2(0.06, -0.05), Vec2(0.062, 0.02), Vec2(0.03, 0.07), Vec2(0, 0.13), Vec2(-0.03, 0.07), Vec2(-0.062, 0.02), Vec2(-0.06, -0.05)], depth: 0.02, bevel: 0.006, Paint(Pal.amber, .matte, emissive: 0.35), t * .translation(Vec3(-0.27, 0.01, 0.04)))
        for (x, y) in [(Float(-0.42), Float(0.12)), (0.42, 0.13), (-0.40, -0.12), (0.39, -0.12)] { b.puff(Vec3(0.02, 0.02, 0.012), 1, Paint(Pal.brass, .metal), t * .translation(Vec3(x, y, 0.036))) }
        b.puff(Vec3(0.10, 0.045, 0.09), 3, Paint(Pal.brass, .metal), .translation(Vec3(-0.01, 1.265, 0.03)))
        for i in 0..<9 { let a = Float(i) * 0.7; b.blade(0.17 + 0.05 * Float(i % 3), [0.02, 0.018, 0.012, 0], curl: 0.7, Paint(Pal.leafDark, .foliage, sway: 0.1), tip: Pal.leafLight, .rotY(a) * .translation(Vec3(0, 0, 0.09)) * .rotX(0.25)) }
        b.occlude(0.12, strength: 0.6, ground: 0.1)
        return b
    }

    /// Acorn-folk: a walking acorn with sleepy cheeks and a leaf collar.
    static func villager() -> MeshBuilder {
        var b = MeshBuilder()
        b.lathe([Vec2(0, 0.10), Vec2(0.05, 0.075), Vec2(0.17, 0.12), Vec2(0.265, 0.23), Vec2(0.305, 0.37), Vec2(0.30, 0.52), Vec2(0.27, 0.64), Vec2(0.22, 0.73), Vec2(0, 0.76)], segments: 24, Paint(Pal.hex(0xE0A45C), .matte, emissive: 0.05))
        b.ramp(from: 0, Pal.hex(0xA8683A), Pal.hex(0xF6CD8E), 0.08, 0.6)
        func face(_ x: Float, _ y: Float) -> Vec3 { Vec3(x, y, -sqrt(max(pow(0.302 - max(y - 0.52, 0) * 0.28, 2) - x * x, 0))) }
        for s in [Float(-1), 1] {
            b.blend(from: 0, Pal.blush) { p, _ in 0.8 * (1 - smoothstep01((simd_distance(p, face(0.17 * s, 0.43)) - 0.02) / 0.06)) }
            let t = T.translation(face(0.10 * s, 0.505)) * .rotY(-0.36 * s)
            b.puff(Vec3(0.034, 0.05, 0.018), 3, Paint(Pal.hex(0x2A1626)), t)
            b.puff(Vec3(0.012, 0.015, 0.007), 1, Paint(Pal.hex(0xFFFFFF), emissive: 0.6), t * .translation(Vec3(0.01, 0.018, -0.015)))
            // Twiggy arms with round hands, and stubby shoes.
            b.limb([Vec3(0.27 * s, 0.36, 0), Vec3(0.36 * s, 0.29, -0.03), Vec3(0.375 * s, 0.22, -0.08)], [0.034, 0.026], steps: 4, segments: 7, Paint(Pal.acorn, .wood))
            b.puff(Vec3(0.052, 0.052, 0.052), 3, Paint(Pal.hex(0xF0BE7E)), .translation(Vec3(0.375 * s, 0.195, -0.09)))
            let k = b.mark
            b.puff(Vec3(0.082, 0.062, 0.115), 3, Paint(Pal.acornDark), .translation(Vec3(0.11 * s, 0.045, -0.035)))
            for i in k..<b.mark { b.mesh.vertices[i].position.y = max(b.mesh.vertices[i].position.y, 0) }
            b.limb([face(0.062 * s, 0.585) + Vec3(0, 0, -0.008), face(0.105 * s, 0.603) + Vec3(0, 0, -0.012), face(0.145 * s, 0.585) + Vec3(0, 0, -0.008)], [0, 0.014, 0], steps: 4, segments: 5, Paint(Pal.cream))
        }
        b.puff(Vec3(0.042, 0.034, 0.034), 3, Paint(Pal.hex(0xE58A5C)), .translation(face(0, 0.44) + Vec3(0, 0, -0.012)))
        for s in [Float(-1), 1] { b.spike(face(0.012 * s, 0.405) + Vec3(0, 0, 0.004), face(0.125 * s, 0.385) + Vec3(0, -0.012, -0.012), 0.03, bend: Vec3(0, -0.022, -0.012), rings: 4, Paint(Pal.cream, .fabric)) }   // moustache
        for i in 0..<11 where i != 8 {                                            // leaf collar
            let a = Float(i) / 11 * 2 * .pi
            b.blade(0.19, [0.03, 0.062, 0.05, 0], curl: 0.55, Paint(Pal.leaf, .foliage), tip: i % 2 == 0 ? Pal.leafLight : Pal.hex(0xE8C24E), .rotY(a) * .translation(Vec3(0, 0.335, 0.292)) * .rotX(2.75))
        }
        b.ring(0.302, 0.022, segments: 26, sides: 6, Paint(Pal.leafDark, .foliage), .translation(Vec3(0, 0.335, 0)))
        acornCap(&b, radius: 0.335, height: 0.23, rows: 4, count: 10, .translation(Vec3(0, 0.705, 0)) * .rotX(0.07) * .rotZ(-0.05))
        b.limb([Vec3(0.01, 0.91, 0.015), Vec3(0.0, 0.965, 0.03), Vec3(0.035, 0.99, 0.045)], [0.032, 0.02, 0.018], steps: 4, segments: 7, Paint(Pal.acorn, .wood))
        b.occlude(0.12, strength: 0.55, shade: Pal.hex(0x8C5A64), ground: 0.06)
        return b
    }

    static func windmillSails() -> MeshBuilder {
        var b = MeshBuilder()
        for i in 0..<4 {
            let t = T.rotZ(Float(i) * .pi / 2)
            var k = b.mark
            b.limb([Vec3(0, 0.1, 0), Vec3(0, 4.95, 0)], [0.13, 0.06], steps: 1, segments: 8, Paint(Pal.wood, .wood), t)
            for j in 0..<6 { let y = 1.15 + Float(j) * 0.72; b.softBox(Vec3(1.16, 0.075, 0.06), round: 0.02, Paint(Pal.wood, .wood), t * .translation(Vec3(0.50, y, -0.03))) }
            b.softBox(Vec3(0.075, 3.75, 0.06), round: 0.02, Paint(Pal.wood, .wood), t * .translation(Vec3(1.06, 2.95, -0.03)))
            b.mottle(from: k, 0.25, frequency: 1.3, seed: Float(i))
            // Billowed cloth, laced to the lattice, striped at the tip.
            let nx = 5, ny = 12
            for sg in [Float(-1), 1] {
                var s = MeshBuilder()
                for y in 0...ny { for x in 0...nx {
                    let u = Float(x) / Float(nx), v = Float(y) / Float(ny), cell = abs(sin(v * 5 * .pi)), stripe = (y >= 7 && y <= 8) || y >= 11
                    let col = stripe ? Pal.coral : lerp(Pal.hex(0xE9D3A6), Pal.cream, cell)
                    var q = MeshBuilder.vertex(Vec3(0.04 + u * 0.98, 1.16 + v * 3.58, -0.085 - 0.17 * sin(u * .pi) * (0.35 + 0.65 * cell)), Vec3(0, 0, sg), Paint(col, .fabric))
                    q.color.w = 0.04; s.mesh.vertices.append(q)
                } }
                let w = UInt32(nx + 1)
                for y in 0..<UInt32(ny) { for x in 0..<UInt32(nx) { let a = y * w + x, e = a + 1, d = a + w, f = d + 1; s.mesh.indices += sg > 0 ? [a, e, f, a, f, d] : [a, f, e, a, d, f] } }
                s.recomputeNormals(); b.add(s.mesh, t)
            }
            k = b.mark
            b.ring(0.115, 0.03, segments: 10, sides: 5, Paint(Pal.rope, .fabric), t * .translation(Vec3(0, 1.02, 0)))
        }
        b.puff(Vec3(0.40, 0.40, 0.26), 5, Paint(Pal.brass, .metal), .translation(Vec3(0, 0, -0.08)))
        b.spike(Vec3(0, 0, -0.28), Vec3(0, 0, -0.62), 0.17, rings: 3, segments: 12, Paint(Pal.brass, .metal), tip: Pal.brassLight)
        b.limb([Vec3(0, 0, 0.05), Vec3(0, 0, 0.55)], [0.17], steps: 1, segments: 10, Paint(Pal.woodDark, .wood))
        b.occlude(0.3, strength: 0.5)
        return b
    }

    // MARK: Village things

    /// Bough bent over by hand and left to grow that way, with a lamp on a hook.
    static func branchLamp() -> MeshBuilder {
        var b = MeshBuilder()
        b.limb([Vec3(0, -0.3, 0), Vec3(0.10, 0.9, 0.02), Vec3(-0.04, 1.9, 0), Vec3(0.14, 2.65, 0), Vec3(0.55, 2.98, 0), Vec3(0.95, 2.82, 0), Vec3(1.02, 2.58, 0)], [0.13, 0.095, 0.08, 0.07, 0.055, 0.04, 0.02], steps: 18, segments: 8, Paint(Pal.wood, .bark))
        for (a, l) in [(Float(0.4), Float(0.42)), (2.3, 0.36), (4.4, 0.45)] { b.limb([Vec3(0, 0.22, 0), Vec3(cos(a) * l * 0.5, 0.10, sin(a) * l * 0.5), Vec3(cos(a) * l, -0.06, sin(a) * l)], [0.07, 0.055, 0.02], steps: 4, segments: 6, Paint(Pal.wood, .bark)) }
        b.ramp(from: 0, Pal.hex(0x4E382B), Pal.hex(0x9A754E), 0, 2.8); b.mottle(from: 0, 0.18, frequency: 2)
        for (p, r) in [(Vec3(0.10, 2.62, 0.02), Float(0.7)), (Vec3(0.50, 3.0, 0), -0.6), (Vec3(-0.02, 1.95, 0), 1.9), (Vec3(0.78, 2.94, 0), 0.4)] { b.blade(0.26, [0.02, 0.085, 0.06, 0], curl: 0.8, Paint(Pal.leafDark, .foliage, sway: 0.12), tip: Pal.leaf, .translation(p) * .rotY(r * 3) * .rotZ(r)) }
        for y in [Float(1.12), 1.18, 1.24] { b.ring(0.105, 0.018, segments: 9, sides: 5, Paint(Pal.coral * 0.85, .fabric), .translation(Vec3(0.09, y, 0.02))) }
        b.limb([Vec3(0.98, 2.74, 0), Vec3(0.98, 2.40, 0)], [0.012], steps: 1, segments: 4, Paint(Pal.iron, .metal))
        lamp(&b, height: 0.52, emissive: 2.8, .translation(Vec3(0.98, 2.14, 0)))
        b.occlude(0.15, strength: 0.5, ground: 0.25)
        return b
    }
    /// The heart of the village: a fountain that ran with light once. Three stone leaves cradle a cracked glass seed above a dry basin.
    static func fountainLamp() -> MeshBuilder {
        var b = MeshBuilder(); var r = SeededRandom(17)
        for i in 0..<18 {                                                       // basin of worn blocks, one of them missing
            let a = Float(i) / 18 * 2 * .pi; if i == 5 { continue }
            block(&b, Vec3(0.80, 0.62 + 0.06 * r.unit(), 0.46), seed: 800 + i, round: 0.10, moss: 0.55, .translation(Vec3(cos(a) * 2.22, 0.20, sin(a) * 2.22)) * .rotY(-a + .pi / 2) * .rotX(r.range(-0.03, 0.03)))
        }
        var k = b.mark
        b.lathe([Vec2(0, 0.16), Vec2(1.0, 0.13), Vec2(2.1, 0.10)], segments: 30, Paint(Pal.hex(0x6E6A5C), .stone)); b.mottle(from: k, 0.3, frequency: 1.4); b.blend(from: k, Pal.hex(0x5F5A3C)) { p, _ in smoothstep01(Noise.value(p * 1.5) * 2) * 0.7 }
        for _ in 0..<26 { let a = r.range(0, 6.28), d = r.range(0.9, 1.95); b.blade(r.range(0.16, 0.26), [0.02, 0.07, 0.05, 0], curl: 0.4, Paint(lerp(Pal.hex(0x9A6B34), Pal.hex(0xC49A4A), r.unit()), .foliage), .translation(Vec3(cos(a) * d, 0.16, sin(a) * d)) * .rotY(r.range(0, 6)) * .rotX(1.45)) }
        k = b.mark
        b.lathe([Vec2(0, 0.1), Vec2(0.86, 0.1), Vec2(0.80, 0.34), Vec2(0.52, 0.52), Vec2(0.40, 0.95), Vec2(0.36, 1.5), Vec2(0.46, 1.86), Vec2(0.80, 2.06), Vec2(1.12, 2.18), Vec2(1.16, 2.30), Vec2(0.9, 2.28), Vec2(0.3, 2.16), Vec2(0, 2.2)], segments: 36, Paint(Pal.stoneLight, .stone))
        b.warp(from: k) { p in let a = atan2(p.z, p.x), f = p.y > 0.5 && p.y < 1.9 ? 1 + 0.10 * cos(a * 6 + p.y * 1.6) : 1 + 0.03 * cos(a * 3 + 1); return Vec3(p.x * f, p.y, p.z * f) }
        b.ramp(from: k, Pal.stoneDark, Pal.hex(0xBDB49C), 0, 1.6); b.mottle(from: k, 0.13, frequency: 2); b.blend(from: k, Pal.moss * 0.8) { p, n in smoothstep01(Noise.value(p * 1.7 + 4) * 2.4 + n.y * 0.7 - 0.6) * 0.8 }
        for i in 0..<3 {                                                        // tall leaves of stone; the third lost its tip
            let t = T.rotY(Float(i) * 2.0944 + 0.35), l: Float = i == 2 ? 0.72 : 1, k = b.mark
            b.limb((0...10).map { let u = Float($0) / 10 * l; return Vec3(0, 2.15 + 3.1 * u, -0.50 - 0.95 * sin(u * .pi * 0.86) + 0.35 * u * u) }, [0.30, 0.40, 0.44, 0.40, 0.30, i == 2 ? 0.22 : 0.06], steps: 14, segments: 9, flat: 0.34, side: Vec3(1, 0, 0), Paint(Pal.stoneLight, .stone), t)
            b.limb((0...8).map { let u = Float($0) / 8 * l * 0.92; return Vec3(0, 2.2 + 3.1 * u, -0.62 - 0.98 * sin(u * .pi * 0.86) + 0.33 * u * u) }, [0.05, 0.05, 0.025], steps: 10, segments: 5, Paint(Pal.stoneDark, .stone), t)
            b.ramp(from: k, Pal.hex(0x8B8472), Pal.hex(0xCFC6AC), 2, 5); b.mottle(from: k, 0.12, frequency: 2.2, seed: Float(i)); b.blend(from: k, Pal.moss * 0.8) { p, n in smoothstep01(Noise.value(p * 1.4 + Float(i) * 3) * 2.2 - 0.3) * 0.7 }
        }
        k = b.mark                                                              // the seed of glass, only a breath of light left in it
        b.lathe([Vec2(0, 2.55), Vec2(0.30, 2.70), Vec2(0.52, 3.05), Vec2(0.56, 3.40), Vec2(0.44, 3.80), Vec2(0.20, 4.15), Vec2(0, 4.42)], segments: 24, Paint(Pal.hex(0x8FA59A), .crystal, emissive: 0.22))
        b.blend(from: k, Pal.hex(0xE9B45C), emissive: 0.7) { p, _ in (1 - smoothstep01((p.y - 2.6) / 0.8)) * 0.8 }
        for (y, w) in [(Float(2.72), Float(0.34)), (4.10, 0.26)] { b.ring(w, 0.05, segments: 18, sides: 6, Paint(Pal.brassDark, .metal), .translation(Vec3(0, y, 0))) }
        for i in 0..<3 { let a = Float(i) * 2.0944 - 0.7; b.limb((0...6).map { let u = Float($0) / 6; return Vec3(cos(a) * (0.36 + 0.24 * sin(u * .pi)), 2.72 + 1.4 * u, sin(a) * (0.36 + 0.24 * sin(u * .pi))) }, [0.028], steps: 8, segments: 5, Paint(Pal.brassDark, .metal)) }
        vine(&b, (0...12).map { let u = Float($0) / 12, a = 1.2 + u * 5; return Vec3(cos(a), 0, sin(a)) * (0.60 - 0.12 * u) + Vec3(0, 0.3 + 1.6 * u, 0) }, out: { Vec3($0.x, 0, $0.z) }, leaf: 0.22, radius: 0.03, seed: 61)
        b.occlude(0.4, strength: 0.7, ground: 0.3)
        return b
    }
    /// Patched cloth on bent poles over a counter with baskets.
    static func marketStall() -> MeshBuilder {
        var b = MeshBuilder(); var r = SeededRandom(5)
        for (x, z, h) in [(Float(-1.25), Float(-0.95), Float(2.05)), (1.25, -0.95, 2.05), (-1.25, 0.85, 2.65), (1.25, 0.85, 2.65)] { b.limb([Vec3(x, -0.2, z), Vec3(x * 1.03, h * 0.5, z), Vec3(x, h, z)], [0.065, 0.055, 0.05], steps: 4, segments: 6, Paint(Pal.wood, .wood)) }
        let k = UInt32(b.mark), n = 14
        for sg in [Float(1), -1] { for i in 0...n { for j in 0...8 {
            let u = Float(i) / Float(n), v = Float(j) / 8, sag = 0.16 * sin(v * .pi) + 0.07 * sin(u * .pi * 2) * sin(v * .pi), flap = j == 0 ? 0.24 + 0.09 * abs(sin(u * .pi * 5)) : 0
            let p = Vec3(lerp(-1.45, 1.45, u), lerp(2.10, 2.72, v) - sag - flap, lerp(-1.18, 0.98, v) + (j == 0 ? 0.07 : 0)), stripe = Int(u * 7) % 2 == 0
            b.mesh.vertices.append(MeshBuilder.vertex(p + Vec3(0, sg * 0.008, 0), Vec3(0.1 * cos(u * 6), 1, -0.3) * sg, Paint((stripe ? Pal.hex(0xA8503C) : Pal.hex(0xDCC79C)) * (sg > 0 ? 1 : 0.62) * (0.9 + 0.1 * Noise.value(p * 3)), .fabric, sway: 0.05 * (1 - v))))
        } } }
        for sg in [UInt32(0), 1] { for i in 0..<UInt32(n) { for j in 0..<UInt32(8) { let a = k + sg * UInt32((n + 1) * 9) + i * 9 + j, c = a + 9; b.mesh.indices += sg == 0 ? [a, a + 1, c + 1, a, c + 1, c] : [a, c + 1, a + 1, a, c, c + 1] } } }
        for i in 0..<3 { plank(&b, Vec3(2.6, 0.08, 0.27), seed: 840 + i, fine: 0, .translation(Vec3(0, 0.92, -0.86 + Float(i) * 0.28))) }
        for i in 0..<8 { plank(&b, Vec3(0.30, 0.86, 0.06), seed: 850 + i, fine: 0, .translation(Vec3(-1.12 + Float(i) * 0.32, 0.44, -0.92))) }
        for (i, x) in [Float(-0.92), -0.28, 0.36, 0.98].enumerated() {
            let c = Vec3(x, 0.97, -0.60), tone = [Pal.hex(0xB5533A), Pal.hex(0xC9A045), Pal.hex(0x7F9A4C), Pal.hex(0x8A5A72)][i], m = b.mark
            b.lathe([Vec2(0, 0), Vec2(0.17, 0), Vec2(0.25, 0.17), Vec2(0.27, 0.19), Vec2(0.23, 0.18), Vec2(0, 0.13)], segments: 12, Paint(Pal.rope, .fabric), .translation(c)); b.mottle(from: m, 0.3, frequency: 9)
            for j in 0..<9 { let a = Float(j) * 2.4, d = 0.055 * Float(j).squareRoot(); b.puff(Vec3(repeating: 0.062 + 0.012 * r.unit()), 2, Paint(tone * r.range(0.85, 1.12)), .translation(c + Vec3(cos(a) * d, 0.24 - d * 0.3, sin(a) * d))) }
        }
        lamp(&b, height: 0.40, emissive: 2.2, .translation(Vec3(0.86, 1.72, -1.0)))
        b.occlude(0.3, strength: 0.65, ground: 0.25)
        return b
    }
    static func cargo() -> MeshBuilder {
        var b = MeshBuilder()
        func crate(_ s: Float, _ t: T, _ seed: Int) {
            b.box(Vec3(s, s, s) * 0.94, bevel: 0.02, Paint(Pal.wood * 0.72, .wood), t)
            for f in 0..<4 { for i in -1...1 { plank(&b, Vec3(s * 0.31, s, 0.05), seed: seed + f * 3 + i, fine: 0, t * .rotY(Float(f) * .pi / 2) * .translation(Vec3(Float(i) * s * 0.32, 0, -s * 0.48))) }; for y in [Float(-0.4), 0.4] { plank(&b, Vec3(s * 1.04, s * 0.15, 0.05), seed: seed + 20 + f, fine: 0, t * .rotY(Float(f) * .pi / 2) * .translation(Vec3(0, y * s, -s * 0.53))) } }
            for i in -1...1 { plank(&b, Vec3(s, 0.05, s * 0.31), seed: seed + 30 + i, fine: 0, t * .translation(Vec3(0, s * 0.49, Float(i) * s * 0.32))) }
        }
        crate(0.84, .translation(Vec3(-0.45, 0.42, 0.1)) * .rotY(0.15), 870); crate(0.62, .translation(Vec3(-0.40, 1.15, 0.12)) * .rotY(-0.3), 900)
        let k = b.mark, t = T.translation(Vec3(0.55, 0, 0.25))
        b.lathe([Vec2(0, 0), Vec2(0.30, 0), Vec2(0.37, 0.25), Vec2(0.39, 0.5), Vec2(0.36, 0.78), Vec2(0.30, 1.0), Vec2(0.26, 1.0), Vec2(0.26, 0.93), Vec2(0, 0.93)], segments: 24, Paint(Pal.wood, .wood), t)
        for i in k..<b.mark { let p = b.mesh.vertices[i].position, a = atan2(p.z - 0.25, p.x - 0.55); b.mesh.vertices[i].color *= Vec4(Vec3(repeating: 0.72 + 0.4 * Noise.hash(Int32((a + 4) * 2.55), 3, 1)), 1) }
        for y in [Float(0.16), 0.80] { b.ring(0.365, 0.022, segments: 24, sides: 5, Paint(Pal.iron, .metal), t * .translation(Vec3(0, y, 0))) }
        for (c, s) in [(Vec3(0.30, 0.26, -0.55), Float(1)), (Vec3(0.85, 0.20, -0.42), 0.8)] { let k = b.mark; b.puff(Vec3(0.31, 0.32, 0.27) * s, 4, Paint(Pal.hex(0xC7AE80), .fabric), .translation(c)) { 1 + 0.08 * Noise.value($0 * 4) }; b.limb([c + Vec3(0, 0.28 * s, 0), c + Vec3(0.02, 0.42 * s, 0)], [0.07 * s, 0.11 * s], steps: 2, segments: 8, Paint(Pal.hex(0xB99E70), .fabric)); b.ring(0.075 * s, 0.016, segments: 9, sides: 4, Paint(Pal.hex(0x7A4A34), .fabric), .translation(c + Vec3(0, 0.31 * s, 0))); b.mottle(from: k, 0.15, frequency: 5) }
        b.occlude(0.25, strength: 0.7, ground: 0.25)
        return b
    }
    /// Dyed skeins drying between two forked poles, a ball basket below: a knitter's front garden. 3 m along X.
    static func yarnLine() -> MeshBuilder {
        var b = MeshBuilder()
        for s in [Float(-1), 1] { b.limb([Vec3(s * 1.5, -0.2, 0), Vec3(s * 1.54, 1.0, 0), Vec3(s * 1.48, 1.95, 0), Vec3(s * 1.62, 2.2, 0)], [0.06, 0.05, 0.03], steps: 6, segments: 6, Paint(Pal.wood, .bark)); b.limb([Vec3(s * 1.49, 1.85, 0), Vec3(s * 1.36, 2.18, 0)], [0.04, 0.02], steps: 2, segments: 5, Paint(Pal.wood, .bark)) }
        func line(_ u: Float) -> Vec3 { Vec3(lerp(-1.48, 1.48, u), 1.96 - 0.5 * u * (1 - u), 0) }
        b.limb((0...8).map { line(Float($0) / 8) }, [0.014], steps: 8, segments: 4, Paint(Pal.rope, .fabric))
        for (i, tone) in [Pal.hex(0x3E7F7A), Pal.hex(0xC48E3A), Pal.hex(0xA3483A), Pal.hex(0xD9CBA6), Pal.hex(0x6A5578), Pal.hex(0x3E7F7A)].enumerated() {
            let p = line((Float(i) + 0.8) / 6.6), l: Float = 0.62 + 0.12 * Noise.hash(Int32(i), 1, 1)
            for j in 0..<5 { let x = (Float(j) - 2) * 0.035; for s in [Float(-1), 1] { b.limb([p + Vec3(x, 0.02, 0), p + Vec3(x * 1.4, -l * 0.5, s * 0.05), p + Vec3(x * 0.8, -l, 0)], [0.022, 0.026, 0.022], steps: 4, segments: 4, Paint(tone * (0.85 + 0.08 * Float(j % 3)), .fabric, sway: 0.10)) } }
            b.limb([p + Vec3(-0.07, -l * 0.8, 0.0), p + Vec3(0.07, -l * 0.82, 0)], [0.055], steps: 1, segments: 6, Paint(tone * 0.7, .fabric, sway: 0.08))
        }
        b.lathe([Vec2(0, 0), Vec2(0.24, 0), Vec2(0.33, 0.24), Vec2(0.35, 0.26), Vec2(0.30, 0.25), Vec2(0, 0.18)], segments: 14, Paint(Pal.rope, .fabric), .translation(Vec3(0.75, 0, -0.30)))
        for (x, z, tone) in [(Float(0.65), Float(-0.36), Pal.hex(0xA3483A)), (0.86, -0.30, Pal.hex(0xD9CBA6)), (0.74, -0.18, Pal.hex(0x3E7F7A)), (0.18, -0.45, Pal.hex(0xC48E3A))] { b.puff(Vec3(repeating: 0.125), 4, Paint(tone, .fabric), .translation(Vec3(x, x < 0.3 ? 0.12 : 0.32, z))) { 1 + 0.05 * sin($0.x * 22 + $0.y * 12) } }
        return b
    }
    /// Potter's shelf: jugs, bowls and one that came out crooked.
    static func potRack() -> MeshBuilder {
        var b = MeshBuilder(); var r = SeededRandom(77)
        for x in [Float(-1.05), 1.05] { for z in [Float(-0.22), 0.22] { plank(&b, Vec3(0.09, 1.75, 0.09), seed: Int(x * 9 + z * 30) + 60, fine: 0, .translation(Vec3(x, 0.85, z))) } }
        for (row, y) in [Float(0.35), 0.98, 1.60].enumerated() {
            plank(&b, Vec3(2.35, 0.07, 0.62), seed: 930 + row, .translation(Vec3(0, y, 0)))
            for i in 0..<5 {
                let s = r.range(0.75, 1.15), x = -0.86 + Float(i) * 0.43, clay = lerp(Pal.hex(0x9A4F34), Pal.hex(0xC98A5C), r.unit()), k = b.mark, tall = r.unit() > 0.4
                let prof = tall ? [Vec2(0, 0), Vec2(0.09, 0), Vec2(0.16, 0.13), Vec2(0.15, 0.24), Vec2(0.07, 0.34), Vec2(0.085, 0.42), Vec2(0.06, 0.41), Vec2(0, 0.3)] : [Vec2(0, 0), Vec2(0.08, 0), Vec2(0.17, 0.12), Vec2(0.19, 0.20), Vec2(0.165, 0.195), Vec2(0, 0.08)]
                b.lathe(prof.map { $0 * s }, segments: 16, Paint(clay, .stone), .translation(Vec3(x, y + 0.035, r.range(-0.08, 0.05))) * .rotZ(row == 1 && i == 3 ? 0.22 : 0))
                let glaze = [Pal.hex(0x3F7F86), Pal.hex(0xE3D3AE), Pal.hex(0x6B7D42)][i % 3]; b.blend(from: k, glaze) { p, _ in p.y > y + 0.17 * s ? 0.9 : 0 }
            }
        }
        for (x, s) in [(Float(-1.5), Float(1.5)), (1.55, 1.25)] { let k = b.mark; b.lathe([Vec2(0, 0), Vec2(0.13, 0), Vec2(0.24, 0.22), Vec2(0.22, 0.40), Vec2(0.12, 0.52), Vec2(0.15, 0.60), Vec2(0.11, 0.59), Vec2(0, 0.45)].map { $0 * s }, segments: 20, Paint(Pal.hex(0xB06A44), .stone), .translation(Vec3(x, -0.03, 0.05))); b.blend(from: k, Pal.hex(0x3F7F86)) { p, _ in smoothstep01((p.y - 0.36 * s) * 9 + sin(atan2(p.z, p.x - x) * 5) * 0.5) * 0.9 } }
        b.occlude(0.2, strength: 0.65, ground: 0.2)
        return b
    }
    /// A new father's yard: rocking cradle, and washing that is mostly very small socks.
    static func cradle() -> MeshBuilder {
        var b = MeshBuilder()
        var k = b.mark
        b.lathe([Vec2(0, -0.30), Vec2(0.20, -0.28), Vec2(0.34, -0.12), Vec2(0.38, 0.10), Vec2(0.33, 0.10), Vec2(0, -0.1)], segments: 20, Paint(Pal.wood, .wood), .translation(Vec3(0, 0.52, 0)) * .scale(Vec3(1.45, 1, 0.92))); b.ramp(from: k, Pal.woodDark, Pal.woodLight, 0.2, 0.7)
        b.puff(Vec3(0.44, 0.14, 0.28), 4, Paint(Pal.cream, .fabric), .translation(Vec3(0, 0.62, 0))) { 1 + 0.06 * Noise.value($0 * 5) }; b.puff(Vec3(0.30, 0.10, 0.27), 3, Paint(Pal.hex(0x5F9A92), .fabric), .translation(Vec3(0.12, 0.68, 0)))
        for x in [Float(-0.42), 0.42] { b.limb((0...8).map { let a = lerp(Float(-0.7), 0.7, Float($0) / 8); return Vec3(x, 0.62 - 0.60 * cos(a), 0.60 * sin(a)) }, [0.035], steps: 8, segments: 5, Paint(Pal.woodDark, .wood)) }
        k = b.mark; b.limb([Vec3(-0.55, 0.6, 0), Vec3(-0.72, 1.15, 0), Vec3(-0.45, 1.5, 0), Vec3(-0.12, 1.42, 0)], [0.035, 0.03, 0.02], steps: 8, segments: 5, Paint(Pal.wood, .wood))
        for i in 0..<3 { let p = Vec3(-0.12 + 0.12 * Float(i - 1), 1.42 - 0.24 - 0.05 * Float(i % 2), 0.05 * Float(i - 1)); b.limb([Vec3(-0.12, 1.42, 0), p], [0.006], steps: 1, segments: 3, Paint(Pal.rope, .fabric)); b.puff(Vec3(repeating: 0.05), 2, Paint([Pal.mustard, Pal.coral, Pal.tealLight][i] * 0.9, .fabric, sway: 0.1), .translation(p)) }
        for s in [Float(-1), 1] { b.limb([Vec3(s * 1.7, -0.2, 0.9), Vec3(s * 1.74, 1.1, 0.9), Vec3(s * 1.68, 2.05, 0.9)], [0.06, 0.045], steps: 4, segments: 6, Paint(Pal.wood, .bark)) }
        func line(_ u: Float) -> Vec3 { Vec3(lerp(-1.68, 1.68, u), 1.98 - 0.6 * u * (1 - u), 0.9) }
        b.limb((0...8).map { line(Float($0) / 8) }, [0.012], steps: 8, segments: 4, Paint(Pal.rope, .fabric))
        for i in 0..<9 {
            let p = line((Float(i) + 0.6) / 9.2), tone = [Pal.cream, Pal.hex(0xD8B06A), Pal.hex(0x7FA79C), Pal.hex(0xC2705A)][i * 5 % 4]
            if i % 4 == 2 { b.slab([Vec2(-0.20, -0.42), Vec2(0.20, -0.44), Vec2(0.19, 0), Vec2(-0.19, 0)], depth: 0.02, bevel: 0.004, Paint(tone, .fabric, sway: 0.16), .translation(p)) }
            else { b.limb([p, p - Vec3(0, 0.15, 0), p + Vec3(0.08, -0.20, 0)], [0.036, 0.04, 0.032], steps: 6, segments: 6, flat: 0.5, Paint(tone, .fabric, sway: 0.14)) }
        }
        return b
    }
    /// Piper's wind-organ: hollow reeds in a bent frame that hum when the morning comes up the slope.
    static func reedOrgan() -> MeshBuilder {
        var b = MeshBuilder()
        for s in [Float(-1), 1] { b.limb([Vec3(s * 0.95, -0.2, 0), Vec3(s * 1.05, 1.1, 0), Vec3(s * 0.72, 2.2, 0), Vec3(0, 2.62, 0)], [0.075, 0.065, 0.05, 0.045], steps: 12, segments: 7, Paint(Pal.wood, .bark)) }
        for y in [Float(0.55), 1.25] { plank(&b, Vec3(2.0, 0.09, 0.08), seed: Int(y * 50), fine: 0, .translation(Vec3(0, y, 0.09))) }
        for i in 0..<11 {
            let x = (Float(i) - 5) * 0.155, h = 0.95 + 1.25 * powf(sin((Float(i) + 0.8) / 11.6 * .pi), 0.8) + 0.12 * Float(i % 2), k = b.mark, foot: Float = 0.30
            b.lathe([Vec2(0, foot), Vec2(0.05, foot), Vec2(0.056, foot + h * 0.33), Vec2(0.066, foot + h * 0.335), Vec2(0.056, foot + h * 0.34), Vec2(0.054, foot + h * 0.98), Vec2(0.065, foot + h), Vec2(0.042, foot + h), Vec2(0.03, foot + h - 0.15), Vec2(0, foot + h - 0.15)], segments: 12, Paint(Pal.hex(0xC0A25C), .wood), .translation(Vec3(x, 0, 0)))
            b.ramp(from: k, Pal.hex(0x7E7A3E), Pal.hex(0xDCC27C), 0.3, 2.2); b.blend(from: k, Pal.hex(0x2E2418)) { p, n in n.y < 0.2 && abs(p.y - foot - h * 0.55) < 0.05 && n.z < -0.4 || p.y < foot + h && p.y > foot + h - 0.16 && simd_length(Vec2(p.x - x, p.z)) < 0.044 ? 1 : 0 }
        }
        for (y, c) in [(Float(0.55), Pal.coral), (1.25, Pal.teal)] { for i in 0..<11 { b.ring(0.062, 0.013, segments: 8, sides: 4, Paint(c * 0.8, .fabric), .translation(Vec3((Float(i) - 5) * 0.155, y, 0.0))) } }
        for (i, x) in [Float(-0.45), 0.5].enumerated() { b.limb([Vec3(x, 2.42, 0), Vec3(x + 0.05, 2.0, -0.10), Vec3(x - 0.05, 1.62, -0.14)], [0.03, 0.045, 0.02], steps: 6, segments: 4, flat: 0.2, Paint([Pal.mustard, Pal.coral][i] * 0.85, .fabric, sway: 0.25)) }
        b.occlude(0.15, strength: 0.6, ground: 0.2)
        return b
    }
    /// Laid hedge, 2 m along X and 1.95 m tall, dense enough to hide what lies behind.
    static func hedgePanel() -> MeshBuilder {
        var b = MeshBuilder(); var r = SeededRandom(31)
        for i in 0..<5 { let x = -0.95 + Float(i) * 0.45; b.limb([Vec3(x, -0.15, 0), Vec3(x + 0.16, 0.5, 0.05), Vec3(x + 0.75, 1.05, 0)], [0.05, 0.04, 0.02], steps: 5, segments: 5, Paint(Pal.woodDark, .bark)) }
        let k = b.mark
        b.softBox(Vec3(2.10, 1.62, 0.62), round: 0.26, cuts: 4, Paint(Pal.hex(0x2F5A36), .foliage), .translation(Vec3(0, 1.0, 0)))
        b.warp(from: k) { p in let n = Noise.value(p * 2.3), e = abs(p.x) > 1.0 ? Float(0.2) : 1; return p + Vec3(0, 0.10 * n * e * (p.y > 1.2 ? 1 : 0.3), 0.10 * n * e * (p.z > 0 ? 1 : -1)) }
        b.ramp(from: k, Pal.hex(0x1E3F2C), Pal.hex(0x4F7E40), 0.2, 1.8); b.mottle(from: k, 0.25, frequency: 5)
        for i in 0..<170 {
            let top = i % 4 == 0, x = r.range(-1.02, 1.02), side: Float = i % 2 == 0 ? 1 : -1, y = top ? 1.78 : r.range(0.28, 1.72), p = Vec3(x, y, top ? r.range(-0.26, 0.26) : side * 0.31), n = top ? Vec3(r.range(-0.4, 0.4), 1, r.range(-0.5, 0.5)).unit : Vec3(r.range(-0.4, 0.4), r.range(0, 0.8), side).unit
            b.blade(r.range(0.16, 0.23), [0.015, 0.062, 0.050, 0], curl: 0.6, Paint(lerp(Pal.hex(0x2F5E38), Pal.hex(0x5F9244), r.unit()), .foliage, sway: 0.05), tip: Pal.hex(0x9CBF5C), .translation(p) * .alignUp(n) * .rotY(r.range(0, 6.28)) * .rotX(r.range(0.6, 1.1)))
        }
        for _ in 0..<14 { let s: Float = r.unit() < 0.5 ? 1 : -1; b.puff(Vec3(repeating: 0.045), 1, Paint(r.unit() < 0.6 ? Pal.cream : Pal.hex(0xB0463A), .matte), .translation(Vec3(r.range(-0.95, 0.95), r.range(0.5, 1.75), s * 0.40))) }
        return b
    }
    static func beanTrellis() -> MeshBuilder {
        var b = MeshBuilder(); var r = SeededRandom(8)
        for i in 0..<5 { let x = -0.9 + Float(i) * 0.45; for s in [Float(-1), 1] { b.limb([Vec3(x, -0.1, s * 0.42), Vec3(x, 2.05, -s * 0.06)], [0.026, 0.018], steps: 2, segments: 5, Paint(Pal.wood, .wood)); vine(&b, (0...7).map { let u = Float($0) / 7, a = u * 12 + Float(i); return Vec3(x + 0.07 * cos(a), 0.05 + u * 1.75, lerp(s * 0.42, 0, u * 0.86) + 0.07 * sin(a)) }, out: { _ in Vec3(r.range(-0.4, 0.4), 0.1, s) }, leaf: 0.24, radius: 0.014, seed: UInt64(i * 2 + (s > 0 ? 1 : 0) + 3)) } }
        b.limb([Vec3(-1.02, 1.96, 0), Vec3(1.02, 1.96, 0)], [0.026], steps: 1, segments: 5, Paint(Pal.wood, .wood))
        for _ in 0..<16 { let u = r.unit(), s: Float = r.unit() < 0.5 ? -1 : 1, p = Vec3(r.range(-0.95, 0.95), 0.4 + 1.3 * u, s * lerp(0.44, 0.12, u)); b.limb([p, p - Vec3(0, 0.12, -s * 0.03), p - Vec3(0.02, 0.24, 0)], [0.018, 0.022, 0.008], steps: 4, segments: 4, Paint(r.unit() < 0.3 ? Pal.coral : Pal.hex(0x8FB04C), .foliage, sway: 0.1)) }
        return b
    }
    static func vegetableRow() -> MeshBuilder {
        var b = MeshBuilder(); var r = SeededRandom(12)
        b.puff(Vec3(1.08, 0.17, 0.42), 5, Paint(Pal.hex(0x4E3626), .matte)) { 1 + 0.07 * Noise.value($0 * 6) }; b.mottle(from: 0, 0.3, frequency: 6)
        for i in 0..<4 {
            let c = Vec3(-0.78 + Float(i) * 0.52, 0.15, r.range(-0.05, 0.05))
            if i % 2 == 0 {                                                     // cabbage
                for ring in 0..<3 { for j in 0..<(7 - ring) { let a = Float(j) / Float(7 - ring) * 2 * .pi + Float(ring); b.blade(0.30 - 0.05 * Float(ring), [0.05, 0.13, 0.14, 0.08], curl: -0.9 + 0.2 * Float(ring), fold: 0.3, Paint(lerp(Pal.hex(0x5E8F62), Pal.hex(0xA9C48A), Float(ring) / 2), .foliage), tip: Pal.hex(0xB9CFA0), .translation(c) * .rotY(a) * .rotX([1.15, 0.75, 0.35][ring])) } }
                b.puff(Vec3(repeating: 0.12), 3, Paint(Pal.hex(0xB5CC94), .foliage), .translation(c + Vec3(0, 0.12, 0)))
            } else {                                                            // pumpkin
                let k = b.mark; b.puff(Vec3(0.24, 0.17, 0.24), 5, Paint(Pal.hex(0xB9622E), .matte), .translation(c + Vec3(0, 0.12, 0))) { 1 + 0.07 * abs(cos(atan2($0.z, $0.x) * 4)) * (1 - $0.y * $0.y) - 0.18 * powf(abs($0.y), 6) }; b.ramp(from: k, Pal.hex(0x8E4524), Pal.hex(0xD08A42), 0.1, 0.45)
                b.limb([c + Vec3(0, 0.24, 0), c + Vec3(0.03, 0.34, 0.02), c + Vec3(0.09, 0.37, 0)], [0.028, 0.018], steps: 4, segments: 5, Paint(Pal.hex(0x6B7A3E), .foliage)); b.blade(0.34, [0.03, 0.15, 0.12, 0], curl: 0.7, Paint(Pal.leafDark, .foliage), tip: Pal.leaf, .translation(c + Vec3(0.1, 0.12, 0.2)) * .rotY(r.range(-1, 1)) * .rotX(0.9))
            }
        }
        b.occlude(0.15, strength: 0.6)
        return b
    }
    /// Mill wheel that lies flat under a spout: scooped paddles in a hoop.
    static func tubWheel() -> MeshBuilder {
        var b = MeshBuilder()
        b.lathe([Vec2(0, -0.55), Vec2(0.07, -0.55), Vec2(0.07, -0.16), Vec2(0.20, -0.13), Vec2(0.20, 0.13), Vec2(0.07, 0.17), Vec2(0.06, 0.34), Vec2(0, 0.36)], segments: 14, Paint(Pal.wood, .wood))
        for i in 0..<8 { let t = T.rotY(Float(i) * .pi / 4); plank(&b, Vec3(0.72, 0.30, 0.05), seed: 950 + i, t * .translation(Vec3(0.54, 0, 0)) * .rotX(0.5)) }
        for y in [Float(-0.12), 0.13] { let k = b.mark; b.ring(0.92, 0.045, segments: 28, sides: 6, Paint(Pal.wood, .wood), .translation(Vec3(0, y, 0))); b.mottle(from: k, 0.3, frequency: 3) }
        b.blend(from: 0, Pal.moss * 0.6) { p, n in smoothstep01(Noise.value(p * 3) * 2 - 0.2) * 0.5 }
        return b
    }
}
