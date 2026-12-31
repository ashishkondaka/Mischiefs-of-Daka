import Foundation
import simd

private typealias T = simd_float4x4

/// The five things worth climbing for, the woman who sells everything else, and a bit of fluff.
nonisolated extension MeshLibrary {

    private static let brass = Paint(Pal.brass, .metal), brassDark = Paint(Pal.brassDark, .metal), steel = Paint(Pal.hex(0xAEB9C8), .metal), iron = Paint(Pal.iron, .metal)

    static func gardenShears() -> MeshBuilder {
        var b = MeshBuilder()
        for s in [Float(-1), 1] {
            let t = T.rotZ(0.20 * s)
            // Leaf-shaped blade with a bright ground edge.
            let k = b.mark
            b.slab([Vec2(-0.035, 0), Vec2(0.05, 0.02), Vec2(0.075, 0.16), Vec2(0.05, 0.32), Vec2(0, 0.42), Vec2(-0.03, 0.26)], depth: 0.028, bevel: 0.012, steel, t * .translation(Vec3(0, 0.02, 0.014 * s)))
            b.blend(from: k, Pal.hex(0xF4F8FF)) { p, _ in 0.7 * smoothstep01((abs(p.x) - 0.05) / 0.05) }
            b.limb([Vec3(0, 0.02, 0), Vec3(-0.05 * s, -0.10, 0), Vec3(-0.10 * s, -0.18, 0)], [0.026, 0.022, 0.024], steps: 4, segments: 8, brassDark, t)
            b.limb([Vec3(-0.10 * s, -0.17, 0), Vec3(-0.13 * s, -0.28, 0), Vec3(-0.09 * s, -0.40, 0)], [0.034, 0.042, 0.03], steps: 6, segments: 10, Paint(Pal.coral, .wood), t)
            b.ring(0.036, 0.009, segments: 12, sides: 6, brass, t * .translation(Vec3(-0.105 * s, -0.185, 0)) * .rotZ(-0.35 * s))
        }
        b.cylinder(bottom: 0.045, top: 0.038, height: 0.05, segments: 14, brass, .translation(Vec3(0, 0.02, 0.025)) * .rotX(-.pi / 2))
        b.limb([Vec3(0.02, 0.02, -0.03), Vec3(0.10, 0.10, -0.05), Vec3(0.13, 0.02, -0.03)], [0.008, 0.006], steps: 6, segments: 5, Paint(Pal.leaf, .foliage))
        b.blade(0.12, [0.01, 0.03, 0], curl: 0.4, Paint(Pal.leafLight, .foliage), .translation(Vec3(0.13, 0.03, -0.03)) * .rotX(-1.2))
        return b
    }

    static func sunLens() -> MeshBuilder {
        var b = MeshBuilder()
        let face = T.translation(Vec3(0, 0.10, 0)) * .rotX(.pi / 2)
        b.ellipsoid(Vec3(0.215, 0.05, 0.215), rings: 10, segments: 28, Paint(Pal.glass, .crystal, emissive: 0.55), face)
        b.ring(0.225, 0.028, segments: 34, sides: 10, brass, face)
        b.ring(0.262, 0.011, segments: 34, sides: 6, brassDark, face)
        for i in 0..<8 {                                                       // little sun rays around the rim
            let a = Float(i) / 8 * 2 * .pi, r: Float = i % 2 == 0 ? 0.10 : 0.06
            b.spike(Vec3(0, 0, 0), Vec3(0, r, 0), 0.028, brass, tip: Pal.brassLight, .translation(Vec3(sin(a) * 0.255, 0.10 + cos(a) * 0.255, 0)) * .rotZ(-a))
        }
        b.limb([Vec3(0, -0.14, 0), Vec3(0, -0.24, 0), Vec3(0, -0.40, 0)], [0.022, 0.034, 0.028], steps: 6, segments: 10, Paint(Pal.wood, .wood))
        for y in [Float(-0.17), -0.40] { b.ring(0.032, 0.011, segments: 14, sides: 6, brass, .translation(Vec3(0, y, 0))) }
        return b
    }

    static func emberCharm() -> MeshBuilder {
        var b = MeshBuilder()
        // A live coal held by three iron thorns on a braided cord.
        b.blob(Vec3(-0.2, -0.24, -0.2), Vec3(0.2, 0.2, 0.2), cell: 0.028, Paint(Pal.hex(0x5A1E1A), emissive: 0.1)) { p in
            Sdf.ball(p, Vec3(0, -0.02, 0), Vec3(0.145, 0.165, 0.13)) + Noise.fbm(p * 9) * 0.035
        }
        b.blend(from: 0, Pal.hex(0xFF8A2A), emissive: 2.6) { p, _ in smoothstep01((Noise.fbm(p * 11 + 4) - 0.02) / 0.16) }
        for i in 0..<3 {
            let a = Float(i) / 3 * 2 * .pi + 0.4, d = Vec3(sin(a), 0, cos(a))
            b.limb([Vec3(0, 0.22, 0), d * 0.15 + Vec3(0, 0.13, 0), d * 0.185 + Vec3(0, -0.04, 0), d * 0.05 + Vec3(0, -0.225, 0)], [0.02, 0.022, 0.018, 0.004], steps: 9, segments: 7, iron)
        }
        b.ring(0.045, 0.014, segments: 16, sides: 7, brass, .translation(Vec3(0, 0.265, 0)) * .rotX(.pi / 2))
        for s in [Float(-1), 1] { b.limb([Vec3(0, 0.30, 0), Vec3(0.10 * s, 0.40, 0.01), Vec3(0.05 * s, 0.50, 0), Vec3(0, 0.51, 0)], [0.012], steps: 8, segments: 6, Paint(Pal.coralDark, .fabric)) }
        return b
    }

    static func tuningFork() -> MeshBuilder {
        var b = MeshBuilder()
        for s in [Float(-1), 1] {
            b.limb([Vec3(0, -0.06, 0), Vec3(0.075 * s, -0.02, 0), Vec3(0.095 * s, 0.08, 0), Vec3(0.095 * s, 0.38, 0)], [0.026, 0.026, 0.026, 0.024], steps: 12, segments: 10, steel)
            b.puff(Vec3(0.028, 0.02, 0.028), 2, steel, .translation(Vec3(0.095 * s, 0.385, 0)))
            b.ring(0.028, 0.008, segments: 12, sides: 5, Paint(Pal.rune, .crystal, emissive: 1.4), .translation(Vec3(0.095 * s, 0.27, 0)))
        }
        b.limb([Vec3(0, -0.05, 0), Vec3(0, -0.36, 0)], [0.024, 0.02], steps: 2, segments: 10, steel)
        b.puff(Vec3(0.046, 0.046, 0.046), 3, brass, .translation(Vec3(0, -0.385, 0)))
        for y in [Float(-0.10), -0.14, -0.30] { b.ring(0.026, 0.009, segments: 12, sides: 5, brass, .translation(Vec3(0, y, 0))) }
        return b
    }

    static func stormVane() -> MeshBuilder {
        var b = MeshBuilder()
        b.limb([Vec3(0, -0.40, 0), Vec3(0, 0.30, 0)], [0.022, 0.016], steps: 2, segments: 10, iron)
        b.puff(Vec3(0.045, 0.045, 0.045), 3, brass, .translation(Vec3(0, 0.33, 0)))
        // The arrow, pointing into the wind.
        b.limb([Vec3(-0.30, 0.10, 0), Vec3(0.30, 0.10, 0)], [0.014], steps: 2, segments: 8, brass)
        b.slab([Vec2(0.26, 0.02), Vec2(0.42, 0.10), Vec2(0.26, 0.18), Vec2(0.30, 0.10)], depth: 0.02, bevel: 0.006, brass)
        b.slab([Vec2(-0.40, 0.19), Vec2(-0.34, 0.10), Vec2(-0.40, 0.01), Vec2(-0.22, 0.06), Vec2(-0.18, 0.10), Vec2(-0.22, 0.14)], depth: 0.016, bevel: 0.005, Paint(Pal.coral, .metal))
        for i in 0..<4 {                                                       // compass arms with little cups that catch the gale
            let t = T.rotY(Float(i) * .pi / 2 + .pi / 4) * .translation(Vec3(0, -0.10, 0))
            b.limb([Vec3(0, 0, 0), Vec3(0.17, 0, 0)], [0.010], steps: 1, segments: 6, brassDark, t)
            b.lathe([Vec2(0.012, -0.045), Vec2(0.042, -0.02), Vec2(0.055, 0.03), Vec2(0.046, 0.028), Vec2(0.03, -0.012), Vec2(0, -0.026)], segments: 12, Paint(Pal.tealLight, .metal), t * .translation(Vec3(0.19, 0, 0)) * .rotX(.pi / 2))
        }
        b.lathe([Vec2(0.08, -0.42), Vec2(0.07, -0.39), Vec2(0.03, -0.37), Vec2(0, -0.36)], segments: 16, brass)
        return b
    }

    static func thistlePuff() -> MeshBuilder {
        var b = MeshBuilder()
        b.puff(Vec3(0.05, 0.07, 0.05), 2, Paint(Pal.acornDark), .translation(Vec3(0, -0.10, 0)))
        for i in 0..<46 {
            let y = 1 - 2 * (Float(i) + 0.5) / 46 * 0.86, a = Float(i) * 2.39996, r = sqrt(max(1 - y * y, 0)), d = Vec3(cos(a) * r, y, sin(a) * r)
            b.spike(Vec3(0, -0.06, 0), d * 0.21, 0.006, rings: 1, segments: 3, Paint(Pal.cream, .fabric, emissive: 0.25))
            b.puff(Vec3(repeating: 0.022), 1, Paint(Pal.hex(0xFFFDF4), .fabric, emissive: 0.5), .translation(d * 0.22))
        }
        return b
    }

    static func tinker() -> MeshBuilder {
        var b = villager()
        b.blend(from: 0, Pal.hex(0xC98A62)) { p, _ in p.y > 0.12 && p.y < 0.72 && simd_length(Vec2(p.x, p.z)) < 0.33 ? 0.30 : 0 }
        // Leather apron with a pocket of tools.
        var apron = MeshData(); let nx = 10, ny = 7
        for y in 0...ny { for x in 0...nx {
            let u = (Float(x) / Float(nx) - 0.5) * 2, v = Float(y) / Float(ny), h = lerp(0.12, 0.345, v), a = u * lerp(0.95, 0.62, v), r = lerp(0.30, 0.325, smoothstep01(v * 1.4))
            apron.vertices.append(MeshBuilder.vertex(Vec3(sin(a) * r, h, -cos(a) * r), Vec3(sin(a), 0.1, -cos(a)), Paint(lerp(Pal.hex(0x6B3F26), Pal.hex(0x94603A), v), .fabric)))
        } }
        for y in 0..<ny { for x in 0..<nx { let i = UInt32(y * (nx + 1) + x), w = UInt32(nx + 1); apron.indices += [i, i + w, i + 1, i + 1, i + w, i + w + 1, i, i + 1, i + w, i + 1, i + w + 1, i + w] } }
        b.add(apron)
        b.softBox(Vec3(0.20, 0.09, 0.05), round: 0.02, Paint(Pal.hex(0x7E4E2E), .fabric), .translation(Vec3(0.02, 0.21, -0.315)) * .rotX(-0.08))
        for (x, c) in [(Float(-0.04), Pal.coral), (0.02, Pal.teal), (0.08, Pal.mustard)] { b.limb([Vec3(x, 0.22, -0.32), Vec3(x + 0.01, 0.31, -0.335)], [0.013, 0.017], steps: 2, segments: 7, Paint(c, .wood)) }
        // Goggles pushed up on the cap: always looking at the next job.
        let brow = T.translation(Vec3(0, 0.735, -0.29)) * .rotX(-0.42)
        for s in [Float(-1), 1] {
            b.lathe([Vec2(0.085, -0.03), Vec2(0.09, 0.03), Vec2(0.07, 0.04), Vec2(0.066, 0.02)], segments: 18, brass, brow * .translation(Vec3(0.092 * s, 0, 0)) * .rotX(-.pi / 2))
            b.ellipsoid(Vec3(0.068, 0.022, 0.068), rings: 6, segments: 14, Paint(Pal.rune, .crystal, emissive: 0.5), brow * .translation(Vec3(0.092 * s, 0, -0.022)) * .rotX(-.pi / 2))
        }
        b.ring(0.345, 0.018, segments: 30, sides: 6, flat: 1.6, Paint(Pal.hex(0x5B3620), .fabric), .translation(Vec3(0, 0.72, 0.01)) * .rotX(0.12))
        // The pack: a chest of tiny drawers, a kettle, a rolled awning, and a lamp that has never once been lit.
        let pack = T.translation(Vec3(0, 0.50, 0.47))
        let k = b.mark
        b.softBox(Vec3(0.56, 0.66, 0.30), round: 0.05, cuts: 2, Paint(Pal.wood, .wood), pack)
        b.mottle(from: k, 0.22, frequency: 6, seed: 3)
        for row in 0..<3 { for col in 0..<2 {
            let p = Vec3(Float(col) * 0.24 - 0.12, Float(row) * 0.185 - 0.19, 0.155)
            b.softBox(Vec3(0.21, 0.155, 0.03), round: 0.012, Paint([Pal.tealLight, Pal.mustard, Pal.coral, Pal.cream, Pal.teal, Pal.leafLight][row * 2 + col], .wood), pack * .translation(p))
            b.puff(Vec3(0.018, 0.018, 0.018), 2, brass, pack * .translation(p + Vec3(0, 0, 0.022)))
        } }
        b.limb([Vec3(-0.36, 0.38, 0), Vec3(0.36, 0.38, 0)], [0.075], steps: 1, segments: 12, Paint(Pal.coral, .fabric), pack)
        for x in [Float(-0.24), 0, 0.24] { b.ring(0.079, 0.012, segments: 14, sides: 5, Paint(Pal.cream, .fabric), pack * .translation(Vec3(x, 0.38, 0)) * .rotZ(.pi / 2)) }
        b.lathe([Vec2(0, -0.09), Vec2(0.075, -0.085), Vec2(0.095, -0.02), Vec2(0.06, 0.05), Vec2(0.018, 0.065), Vec2(0, 0.085)], segments: 16, Paint(Pal.hex(0xC7683F), .metal), pack * .translation(Vec3(0.36, -0.10, 0.02)))
        b.limb([Vec3(0.40, -0.10, -0.02), Vec3(0.48, -0.07, -0.05), Vec3(0.50, -0.02, -0.07)], [0.022, 0.012], steps: 5, segments: 7, Paint(Pal.hex(0xC7683F), .metal), pack)
        b.ring(0.07, 0.009, segments: 14, sides: 5, iron, pack * .translation(Vec3(0.36, 0.0, 0.02)) * .rotX(.pi / 2))
        for i in 0..<3 { b.limb([Vec3(-0.33, 0.12 - Float(i) * 0.05, 0.06 * Float(i) - 0.06), Vec3(-0.36, -0.16 - Float(i) * 0.05, 0.06 * Float(i) - 0.06)], [0.008], steps: 1, segments: 5, iron, pack)
            b.lathe([Vec2(0, 0), Vec2(0.05, 0.01), Vec2(0.055, 0.03), Vec2(0.045, 0.028), Vec2(0, 0.012)], segments: 12, i == 1 ? brass : steel, pack * .translation(Vec3(-0.36, -0.19 - Float(i) * 0.05, 0.06 * Float(i) - 0.06)) * .rotZ(.pi / 2)) }
        for s in [Float(-1), 1] { b.limb([Vec3(0.17 * s, 0.70, 0.30), Vec3(0.23 * s, 0.62, -0.12), Vec3(0.24 * s, 0.40, -0.18), Vec3(0.20 * s, 0.28, 0.26)], [0.024], steps: 10, segments: 6, flat: 0.5, Paint(Pal.hex(0x5B3620), .fabric)) }
        b.occlude(0.12, strength: 0.4, shade: Pal.hex(0x8C5A64), ground: 0.04)
        return b
    }
}
