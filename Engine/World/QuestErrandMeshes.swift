import Foundation
import simd

private typealias T = simd_float4x4

/// Lamps, switches, jars, a drone, a ship: what the errands of the four worlds are about.
nonisolated extension MeshLibrary {
    private static let brass = Paint(Pal.brass, .metal), brassDark = Paint(Pal.brassDark, .metal), iron = Paint(Pal.hex(0x4B5266)), rope = Paint(Pal.rope, .fabric), rubber = Paint(Pal.hex(0x232733), .leather)

    // MARK: Tumblewick

    static func porchLamp() -> MeshBuilder {
        var b = MeshBuilder()
        b.limb([Vec3(0, -0.1, 0), Vec3(0.02, 0.7, 0.02), Vec3(-0.01, 1.5, 0.03), Vec3(0, 1.98, -0.05), Vec3(0, 2.08, -0.22), Vec3(0, 1.98, -0.36), Vec3(0, 1.88, -0.33)], [0.075, 0.056, 0.048, 0.044, 0.036, 0.028, 0.016], steps: 22, segments: 10, Paint(Pal.wood, .bark))
        for i in 0..<5 { let a = Float(i) * 1.26 + 0.3, d = Vec3(sin(a), 0, cos(a)); b.puff(Vec3(0.10, 0.07, 0.09), 3, Paint(Pal.stone, .stone), .translation(d * 0.12 + Vec3(0, 0.03, 0)) * .rotY(a)) { v in 1 + Noise.fbm(v * 3 + a) * 0.2 } }
        for i in 0..<7 { let y = 0.35 + Float(i) * 0.22, a = Float(i) * 2.4; b.blade(0.13, [0.01, 0.042, 0.03, 0], curl: 0.7, Paint(Pal.leaf, .foliage, sway: 0.1), tip: Pal.leafLight, .translation(Vec3(sin(a) * 0.05, y, cos(a) * 0.05 + 0.02)) * .rotY(a) * .rotX(1.1)) }
        // A lantern somebody has mended more than once.
        let c = Vec3(0, 1.38, -0.34)
        b.ring(0.030, 0.007, segments: 14, sides: 6, brass, .translation(c + Vec3(0, 0.48, 0)) * .rotX(.pi / 2))
        b.lathe([Vec2(0.150, 0.345), Vec2(0.158, 0.355), Vec2(0.105, 0.405), Vec2(0.040, 0.440), Vec2(0.018, 0.465), Vec2(0, 0.47)], segments: 24, brassDark, .translation(c))
        b.lathe([Vec2(0, -0.02), Vec2(0.105, -0.012), Vec2(0.125, 0.02), Vec2(0.118, 0.045), Vec2(0, 0.045)], segments: 24, brassDark, .translation(c))
        for i in 0..<6 { let a = Float(i) / 6 * 2 * .pi; b.limb([Vec3(sin(a) * 0.110, 0.03, cos(a) * 0.110), Vec3(sin(a) * 0.140, 0.20, cos(a) * 0.140), Vec3(sin(a) * 0.125, 0.35, cos(a) * 0.125)], [0.0085], steps: 6, segments: 6, brass, .translation(c)) }
        b.ring(0.139, 0.007, segments: 24, sides: 5, brass, .translation(c + Vec3(0, 0.20, 0)))
        b.occlude(0.12, strength: 0.5, ground: 0.12)
        return b
    }

    static func lostGlove() -> MeshBuilder {
        var b = MeshBuilder(); let p = Paint(Pal.hex(0xC8622E), .leather), t = T.translation(Vec3(0, 0.20, 0)) * .rotY(0.5) * .rotX(-0.45) * .rotZ(0.25)
        b.puff(Vec3(0.095, 0.115, 0.042), 6, p, t)
        for i in 0..<4 { let x = (Float(i) - 1.5) * 0.048; b.limb([Vec3(x, 0.08, 0), Vec3(x * 1.25, 0.17, 0.012), Vec3(x * 1.4, 0.225 - abs(Float(i) - 1.5) * 0.02, -0.004)], [0.027, 0.026, 0.021], steps: 5, segments: 8, p, t) }
        b.limb([Vec3(0.07, -0.02, 0), Vec3(0.135, 0.045, 0.01), Vec3(0.150, 0.105, 0)], [0.030, 0.028, 0.021], steps: 5, segments: 8, p, t)
        b.lathe([Vec2(0.076, -0.03), Vec2(0.098, -0.12), Vec2(0.090, -0.12), Vec2(0.066, -0.04)], segments: 20, Paint(Pal.cream, .fabric), t * .translation(Vec3(0, -0.06, 0)) * .scale(Vec3(1, 1, 0.55)))
        b.occlude(0.06, strength: 0.5, ground: 0.05); return b
    }

    static func twineBall() -> MeshBuilder {
        var b = MeshBuilder()
        b.puff(Vec3(repeating: 0.125), 5, Paint(Pal.hex(0xB98F52), .fabric), .translation(Vec3(0, 0.13, 0)))
        for i in 0..<9 { b.ring(0.124, 0.010, segments: 24, sides: 5, Paint(i % 2 == 0 ? Pal.rope : Pal.hex(0xD6B273), .fabric), .translation(Vec3(0, 0.13, 0)) * .rotY(Float(i) * 1.17) * .rotX(Float(i) * 0.83 + 0.3)) }
        b.limb([Vec3(0.10, 0.04, 0.05), Vec3(0.24, 0.014, 0.10), Vec3(0.34, 0.012, -0.04), Vec3(0.50, 0.012, 0.05), Vec3(0.62, 0.012, -0.06)], [0.010], steps: 20, segments: 6, rope)
        b.occlude(0.06, strength: 0.6, ground: 0.05); return b
    }

    static func thimble() -> MeshBuilder {
        var b = MeshBuilder(); let t = T.translation(Vec3(0, 0.09, 0)) * .rotZ(1.32)
        b.lathe([Vec2(0.098, -0.115), Vec2(0.112, -0.115), Vec2(0.112, -0.090), Vec2(0.098, -0.080), Vec2(0.084, 0.07), Vec2(0.055, 0.118), Vec2(0, 0.13)], segments: 28, Paint(Pal.hex(0xC4CAD6)), t)
        b.lathe([Vec2(0, 0.10), Vec2(0.072, 0.06), Vec2(0.094, -0.112)], segments: 28, brassDark, t)
        for r in 0..<5 { for i in 0..<14 { let a = (Float(i) + Float(r % 2) * 0.5) / 14 * 2 * .pi, y = Float(r) * 0.026 - 0.045, q = 0.098 - (y + 0.08) * 0.093; b.puff(Vec3(0.0065, 0.0065, 0.0065), 1, iron, t * .translation(Vec3(sin(a) * q, y, cos(a) * q))) } }
        b.occlude(0.05, strength: 0.5, ground: 0.05); return b
    }

    // MARK: Neverdusk

    static func breakerBox() -> MeshBuilder {
        var b = MeshBuilder()
        b.limb([Vec3(0, -0.1, 0), Vec3(0, 0.75, 0)], [0.05, 0.05], steps: 1, segments: 12, iron)
        b.cylinder(bottom: 0.17, top: 0.13, height: 0.06, segments: 20, iron)
        b.softBox(Vec3(0.46, 0.66, 0.28), round: 0.045, Paint(Pal.hex(0x2F7E86)), .translation(Vec3(0, 1.08, 0)))
        b.softBox(Vec3(0.52, 0.045, 0.40), round: 0.02, iron, .translation(Vec3(0, 1.435, -0.03)) * .rotX(-0.12))
        b.softBox(Vec3(0.36, 0.52, 0.03), round: 0.012, Paint(Pal.hex(0xE8D9B4)), .translation(Vec3(0, 1.08, -0.142)))
        b.softBox(Vec3(0.075, 0.30, 0.03), round: 0.012, rubber, .translation(Vec3(0, 1.10, -0.155)))
        // Pictogram: a drop of light, struck through by nothing yet.
        b.slab((0..<16).map { let a = Float($0) / 16 * 2 * .pi; return Vec2(sin(a) * 0.030 * (1 - 0.5 * max(-cos(a), 0)), -cos(a) * 0.040) }, depth: 0.01, bevel: 0.003, Paint(Pal.coral, .matte), .translation(Vec3(-0.115, 1.24, -0.160)) * .rotY(.pi))
        for (i, y) in [Float(0.98), 1.06, 1.14].enumerated() { b.puff(Vec3(0.018, 0.018, 0.010), 2, Paint([Pal.leafLight, Pal.amber, Pal.coral][i], .glow, emissive: 0.8), .translation(Vec3(0.118, y, -0.160))) }
        for s in [Float(-1), 1] { b.limb([Vec3(0.15 * s, 0.77, 0.04), Vec3(0.17 * s, 0.50, 0.06), Vec3(0.10 * s, 0.20, 0.05), Vec3(0.24 * s, 0.03, 0.10), Vec3(0.5 * s, 0.02, 0.18)], [0.020], steps: 16, segments: 7, rubber) }
        b.occlude(0.10, strength: 0.6, ground: 0.12); return b
    }
    static func breakerLever() -> MeshBuilder {
        var b = MeshBuilder()
        b.cylinder(bottom: 0.032, top: 0.032, height: 0.09, segments: 14, brass, .translation(Vec3(-0.045, 0, 0)) * .rotZ(-.pi / 2))
        b.limb([Vec3(0, 0, 0), Vec3(0, 0, -0.22)], [0.016, 0.014], steps: 1, segments: 8, iron)
        b.puff(Vec3(0.042, 0.042, 0.052), 4, Paint(Pal.hex(0xE8412F), .leather), .translation(Vec3(0, 0, -0.25)))
        return b
    }

    /// Button: a round face, one big eye, and two rotors held out like ears.
    static func courierDrone() -> MeshBuilder {
        var b = MeshBuilder(); let shell = Paint(Pal.hex(0xF08A2C), .leather), cream = Paint(Pal.hex(0xF7EAD0), .leather)
        var k = b.mark
        b.puff(Vec3(0.185, 0.170, 0.175), 8, shell); b.blend(from: k, Pal.hex(0xF7EAD0)) { p, _ in smoothstep01((-p.y - 0.045) / 0.02) }
        b.ring(0.105, 0.018, segments: 28, sides: 8, iron, .translation(Vec3(0, 0.02, -0.140)) * .rotX(.pi / 2 - 0.10))
        b.puff(Vec3(0.094, 0.094, 0.040), 6, Paint(Pal.hex(0x10202A), .crystal), .translation(Vec3(0, 0.02, -0.146)))
        k = b.mark; b.ring(0.050, 0.012, segments: 24, sides: 6, Paint(Pal.rune, .glow, emissive: 3), .translation(Vec3(0, 0.02, -0.180)) * .rotX(.pi / 2))
        b.puff(Vec3(0.012, 0.012, 0.008), 2, Paint(Vec3(1, 1, 1), .glow, emissive: 2), .translation(Vec3(0.026, 0.050, -0.183)))
        for s in [Float(-1), 1] {
            b.limb([Vec3(0.15 * s, 0.06, 0), Vec3(0.25 * s, 0.13, 0), Vec3(0.335 * s, 0.135, 0)], [0.026, 0.020, 0.022], steps: 7, segments: 8, iron)
            b.ring(0.148, 0.015, segments: 30, sides: 7, cream, .translation(Vec3(0.345 * s, 0.165, 0)))
            for i in 0..<3 { b.blade(0.135, [0.014, 0.028, 0.022, 0.008], curl: 0.05, fold: 0.1, Paint(Pal.hex(0x3A4A60), .leather), .translation(Vec3(0.345 * s, 0.165, 0)) * .rotY(Float(i) * 2.094) * .rotX(1.45)) }
            b.puff(Vec3(0.024, 0.020, 0.024), 3, brass, .translation(Vec3(0.345 * s, 0.172, 0)))
            b.limb([Vec3(0.07 * s, -0.155, 0.02), Vec3(0.10 * s, -0.215, -0.01), Vec3(0.075 * s, -0.26, -0.04)], [0.011, 0.009], steps: 6, segments: 6, iron)
        }
        b.limb([Vec3(0, 0.165, 0.02), Vec3(0.012, 0.25, 0.03), Vec3(0.035, 0.30, 0.02)], [0.007, 0.005], steps: 6, segments: 6, iron)
        b.puff(Vec3(repeating: 0.020), 3, Paint(Pal.coral, .glow, emissive: 2), .translation(Vec3(0.036, 0.312, 0.02)))
        // The valve it has made off with, held tight.
        b.puff(Vec3(0.045, 0.068, 0.045), 5, Paint(Pal.glass, .crystal, emissive: 0.5), .translation(Vec3(0, -0.280, -0.045))); b.cylinder(bottom: 0.032, top: 0.036, height: 0.035, segments: 14, brass, .translation(Vec3(0, -0.365, -0.045)))
        b.occlude(0.07, strength: 0.45); return b
    }

    static func daylightJar() -> MeshBuilder {
        var b = MeshBuilder()
        b.lathe([Vec2(0, 0.006), Vec2(0.088, 0.004), Vec2(0.102, 0.025), Vec2(0.104, 0.18), Vec2(0.082, 0.225), Vec2(0.066, 0.238), Vec2(0.066, 0.258), Vec2(0.074, 0.264), Vec2(0.060, 0.270)], segments: 26, Paint(Pal.hex(0xBFE0DA), .crystal, emissive: 0.05))
        b.puff(Vec3(0.070, 0.040, 0.070), 4, Paint(Pal.hex(0xFFD36A), .glow, emissive: 0.8), .translation(Vec3(0, 0.048, 0)))
        b.lathe([Vec2(0, 0.245), Vec2(0.056, 0.245), Vec2(0.064, 0.305), Vec2(0.056, 0.318), Vec2(0, 0.320)], segments: 18, Paint(Pal.hex(0xB98654), .bark))
        let k = b.mark
        b.lathe([Vec2(0.1055, 0.065), Vec2(0.1075, 0.070), Vec2(0.1075, 0.160), Vec2(0.1055, 0.165)], segments: 40, Paint(Pal.cream, .matte))
        b.warp(from: k) { p in let a = clamp(atan2(p.x, -p.z), -1.0, 1.0), r = p.flat.length; return Vec3(sin(a) * r, p.y, -cos(a) * r) }
        func at(_ x: Float, _ y: Float) -> Vec3 { let a = x / 0.108; return Vec3(sin(a) * 0.109, 0.115 + y, -cos(a) * 0.109) }
        b.puff(Vec3(0.017, 0.017, 0.004), 3, Paint(Pal.coral), .translation(at(0, 0)))
        for i in 0..<10 { let a = Float(i) / 10 * 2 * .pi; b.limb([at(cos(a) * 0.023, sin(a) * 0.023), at(cos(a) * 0.034, sin(a) * 0.034)], [0.0028], steps: 1, segments: 5, Paint(Pal.coral)) }
        return b
    }

    static func neonSign() -> MeshBuilder {
        var b = MeshBuilder()
        for s in [Float(-1), 1] { b.limb([Vec3(0.95 * s, -0.1, 0.05), Vec3(0.95 * s, 3.2, 0.05)], [0.055, 0.045], steps: 1, segments: 10, iron); b.limb([Vec3(0.95 * s, 1.0, 0.05), Vec3(0.95 * s, 0.02, 0.75)], [0.035], steps: 1, segments: 8, iron); b.cylinder(bottom: 0.14, top: 0.11, height: 0.05, segments: 16, iron, .translation(Vec3(0.95 * s, 0, 0.05))) }
        b.softBox(Vec3(2.6, 1.75, 0.16), round: 0.07, Paint(Pal.hex(0x1C2436)), .translation(Vec3(0, 2.42, 0)))
        for y in [Float(1.62), 3.22] { b.softBox(Vec3(2.68, 0.06, 0.24), round: 0.025, brassDark, .translation(Vec3(0, y, -0.01))) }
        func tube(_ p: [Vec2], _ c: Vec3, closed: Bool = false, r: Float = 0.022) { for z in [Float(-0.125), 0.125] { let q = p.map { Vec3($0.x, 2.42 + $0.y, z) }; b.limb(closed ? q + [q[0]] : q, [r], steps: max(p.count * 3, 8), segments: 5, Paint(c, .glow, emissive: 3.2)) } }
        let pink = Pal.hex(0xFF4F9A), sea = Pal.hex(0x39E6D0), gold = Pal.hex(0xFFC24A)
        // A bowl, its steam, and a moth that has noticed.
        tube([Vec2(0.92, -0.05), Vec2(0.80, -0.38), Vec2(0.45, -0.52), Vec2(0.10, -0.38), Vec2(-0.02, -0.05)], pink); tube([Vec2(1.02, -0.05), Vec2(0.45, -0.05), Vec2(-0.12, -0.05)], pink)
        for (i, x) in [Float(0.20), 0.45, 0.70].enumerated() { tube([Vec2(x, 0.08), Vec2(x + 0.07, 0.22), Vec2(x - 0.05, 0.38), Vec2(x + 0.03, 0.54 + Float(i % 2) * 0.10)], sea, r: 0.018) }
        for s in [Float(-1), 1] { let o = Vec2(-0.66, 0.14); tube([o, o + Vec2(0.16 * s, 0.30), o + Vec2(0.40 * s, 0.34), o + Vec2(0.36 * s, 0.04), o + Vec2(0.12 * s, -0.08), o + Vec2(0.28 * s, -0.26), o + Vec2(0.12 * s, -0.36), o + Vec2(0, -0.12)], gold); tube([o + Vec2(0.02 * s, 0.06), o + Vec2(0.07 * s, 0.26), o + Vec2(0.17 * s, 0.42)], gold, r: 0.012) }
        // The switch that turns all of it off, and nobody ever had.
        b.softBox(Vec3(0.26, 0.34, 0.14), round: 0.03, Paint(Pal.hex(0x2F7E86)), .translation(Vec3(0, 1.10, -0.02))); b.limb([Vec3(0, 1.27, 0), Vec3(0, 1.60, 0)], [0.022], steps: 1, segments: 8, rubber); b.limb([Vec3(0, -0.1, 0), Vec3(0, 0.95, 0)], [0.03], steps: 1, segments: 8, iron)
        b.limb([Vec3(0, 1.10, -0.08), Vec3(0, 1.17, -0.19)], [0.014], steps: 1, segments: 7, brass); b.puff(Vec3(repeating: 0.030), 3, Paint(Pal.hex(0xE8412F), .leather), .translation(Vec3(0, 1.18, -0.20)))
        b.occlude(0.15, strength: 0.5, ground: 0.15); return b
    }

    static func loudspeaker() -> MeshBuilder {
        var b = MeshBuilder(); let horn = Paint(Pal.hex(0xE9E2D2))
        b.cylinder(bottom: 0.24, top: 0.17, height: 0.08, segments: 20, iron); b.limb([Vec3(0, 0.02, 0.05), Vec3(0.012, 0.8, 0.05), Vec3(0, 1.42, 0.05)], [0.045, 0.038, 0.036], steps: 6, segments: 10, iron)
        let t = T.translation(Vec3(0, 1.50, 0.05)) * .rotX(-.pi / 2 + 0.12)
        b.lathe([Vec2(0, -0.24), Vec2(0.095, -0.235), Vec2(0.115, -0.20), Vec2(0.112, -0.08), Vec2(0.075, -0.03), Vec2(0.085, 0.10), Vec2(0.135, 0.24), Vec2(0.235, 0.36), Vec2(0.365, 0.425), Vec2(0.385, 0.430), Vec2(0.380, 0.445), Vec2(0.360, 0.440)], segments: 32, horn, t)
        b.lathe([Vec2(0.362, 0.438), Vec2(0.225, 0.368), Vec2(0.120, 0.245), Vec2(0.065, 0.10), Vec2(0, 0.09)].reversed(), segments: 32, Paint(Pal.hex(0x4A3560)), t)
        b.ring(0.375, 0.017, segments: 34, sides: 7, Paint(Pal.cream, .glow, emissive: 0.9), t * .translation(Vec3(0, 0.436, 0))); b.puff(Vec3(0.060, 0.085, 0.060), 5, brass, t * .translation(Vec3(0, 0.13, 0)))
        for s in [Float(-1), 1] { b.limb([Vec3(0.115 * s, 1.50, 0.05), Vec3(0.13 * s, 1.38, 0.06), Vec3(0, 1.30, 0.05)], [0.018], steps: 6, segments: 7, iron) }
        b.limb([Vec3(0, 1.42, 0.24), Vec3(0.09, 1.0, 0.24), Vec3(-0.06, 0.5, 0.16), Vec3(0.08, 0.03, 0.22), Vec3(0.30, 0.02, 0.42)], [0.015], steps: 18, segments: 6, rubber)
        b.occlude(0.12, strength: 0.5, ground: 0.12); return b
    }

    // MARK: Galehitch

    /// The Patience: a fat, much-mended hull. Bow to -Z.
    static func airship() -> MeshBuilder {
        var b = MeshBuilder(); let n = 26, sides = 9, half: Float = 5.2
        func beam(_ u: Float) -> Float { 1.55 * pow(max(1 - pow(abs(u - 0.08) / (u > 0.08 ? 0.92 : 1.08), 2.6), 0), 0.62) + 0.03 }
        func rail(_ u: Float) -> Float { 1.75 + 0.75 * u * u + (u > 0.55 ? (u - 0.55) * 1.1 : 0) }
        func keel(_ u: Float) -> Float { 0.05 + 1.05 * pow(abs(u), 3.2) }
        func skin(_ u: Float, _ v: Float) -> Vec3 {                    // v -1...1 around the hull; u -1 stern... here +1 = bow
            let a = v * .pi / 2, w = beam(u), top = rail(u), k = keel(u), c = pow(abs(cos(a)), 0.72)
            return Vec3(sin(a) * w * (0.90 + 0.10 * c), lerp(top, k, c), -u * half)
        }
        // Clinker planks, each lapped over the next.
        for s in [Float(-1), 1] { for p in 0..<sides {
            let v0 = Float(p) / Float(sides), v1 = min(Float(p + 1) / Float(sides) + 0.02, 1), tone = 0.82 + 0.25 * Noise.hash(Int32(p), Int32(s), 3), k = b.mark
            var m = MeshData(); let paint = Paint((p == sides - 1 ? Pal.hex(0x2F6C78) : p == sides - 2 ? Pal.hex(0xE8D8B0) : Pal.hex(0xA56A3A)) * tone, .wood)
            for i in 0...n { let u = -cos(Float(i) / Float(n) * .pi); for (v, lift) in [(v0, Float(0.045)), (v1, 0.0)] {
                let q = skin(u, v * s), d = Vec3(q.x, (q.y - rail(u)) * 0.8, 0).unit; m.vertices.append(MeshBuilder.vertex(q + d * lift, d, paint)) } }
            for i in 0..<UInt32(n) { let a = i * 2, t: [UInt32] = [a, a + 2, a + 1, a + 1, a + 2, a + 3]; m.indices += s > 0 ? t : [t[0], t[2], t[1], t[3], t[5], t[4]] }
            var both = m; both.indices += stride(from: 0, to: m.indices.count, by: 3).flatMap { [m.indices[$0], m.indices[$0 + 2], m.indices[$0 + 1]] }
            b.add(both); b.recomputeNormals(from: k)
        } }
        for s in [Float(-1), 1] { b.limb((0...24).map { let u = -cos(Float($0) / 24 * .pi); return skin(u, s) + Vec3(0, 0.05, 0) }, [0.075], steps: 32, segments: 6, Paint(Pal.woodDark, .wood)) }
        // Deck, a little house at the stern with a lit window, hatch and rail posts.
        for i in 0..<11 { let x = (Float(i) - 5) * 0.27; var z0: Float = -half, z1: Float = half; for k in 0...60 { let u = Float(k) / 30 - 1; if beam(u) > abs(x) + 0.10 { z1 = min(z1, -u * half); z0 = max(z0, -u * half) } }
            if z0 > z1 { b.softBox(Vec3(0.262, 0.07, z0 - z1), round: 0.015, cuts: 3, Paint(Pal.woodLight * (0.8 + 0.22 * Noise.hash(Int32(i), 4, 9)), .wood), .translation(Vec3(x, 1.62, (z0 + z1) / 2))) } }
        b.softBox(Vec3(1.75, 1.25, 1.9), round: 0.12, Paint(Pal.hex(0xE9DCBE), .wood), .translation(Vec3(0, 2.2, 3.1)))
        for s in [Float(-1), 1] { b.softBox(Vec3(1.18, 0.09, 2.35), round: 0.03, Paint(Pal.hex(0x2F6C78), .wood), .translation(Vec3(0.50 * s, 3.02, 3.1)) * .rotZ(-0.42 * s)) }
        b.softBox(Vec3(0.60, 0.95, 0.07), round: 0.03, Paint(Pal.coralDark, .wood), .translation(Vec3(-0.35, 2.12, 2.13))); b.puff(Vec3(repeating: 0.035), 2, brass, .translation(Vec3(-0.14, 2.1, 2.08)))
        b.cylinder(bottom: 0.21, top: 0.21, height: 0.05, segments: 20, Paint(Pal.glass, .glow, emissive: 1.5), .translation(Vec3(0.42, 2.38, 2.17)) * .rotX(-.pi / 2)); b.ring(0.225, 0.035, segments: 20, sides: 6, brass, .translation(Vec3(0.42, 2.38, 2.13)) * .rotX(.pi / 2))
        b.softBox(Vec3(1.0, 0.16, 1.1), round: 0.04, Paint(Pal.woodDark, .wood), .translation(Vec3(0, 1.72, -1.5)))
        // Bowsprit with a wooden heron, two stub wings of patched sailcloth, a rudder.
        b.limb([Vec3(0, 2.6, -4.5), Vec3(0, 3.15, -5.9), Vec3(0, 3.4, -6.9)], [0.14, 0.10, 0.05], steps: 6, segments: 10, Paint(Pal.wood, .wood))
        b.limb([Vec3(0, 2.05, -5.10), Vec3(0, 2.55, -5.62), Vec3(0, 3.20, -5.50), Vec3(0, 3.52, -5.78)], [0.16, 0.10, 0.075, 0.085], steps: 12, segments: 10, Paint(Pal.cream, .wood)); b.spike(Vec3(0, 3.52, -5.82), Vec3(0, 3.42, -6.30), 0.06, rings: 2, brass)
        for s in [Float(-1), 1] {
            for i in 0..<4 { let a = 0.25 + Float(i) * 0.30; b.limb([Vec3(1.45 * s, 1.7, 0.2), Vec3((1.45 + cos(a) * 2.1) * s, 1.95 + sin(a) * 0.5, 0.2 + sin(a) * 2.4 - 0.3)], [0.055, 0.03], steps: 1, segments: 7, Paint(Pal.wood, .wood)) }
            for i in 0..<3 {
                let a0 = 0.25 + Float(i) * 0.30, a1 = a0 + 0.30; func tip(_ a: Float, _ r: Float) -> Vec3 { Vec3((1.45 + cos(a) * 2.1 * r) * s, 1.7 + (0.25 + sin(a) * 0.5) * r, 0.2 + (sin(a) * 2.4 - 0.3) * r) }
                var m = MeshData(); let paint = Paint(i == 1 ? Pal.hex(0xD9604A) : Pal.cream, .fabric)
                for r in 0...5 { for q in 0...4 { let f = Float(r) / 5, a = lerp(a0, a1, Float(q) / 4); m.vertices.append(MeshBuilder.vertex(tip(a, f * 0.97 - sin(Float(q) / 4 * .pi) * 0.09 * f) - Vec3(0, sin(Float(q) / 4 * .pi) * 0.12 * f, 0), .up, paint)) } }
                for r in 0..<UInt32(5) { for q in 0..<UInt32(4) { let c = r * 5 + q; m.indices += [c, c + 5, c + 1, c + 1, c + 5, c + 6, c, c + 1, c + 5, c + 1, c + 6, c + 5] } }
                b.add(m)
            }
        }
        b.slab([Vec2(-0.1, 0), Vec2(0.85, 0.15), Vec2(1.05, 1.0), Vec2(0.55, 1.7), Vec2(-0.1, 1.5)], depth: 0.09, bevel: 0.03, Paint(Pal.hex(0x2F6C78), .wood), .translation(Vec3(0, 0.75, 5.0)) * .rotY(-.pi / 2))
        // Patches: she has been mended by everybody who ever loved her.
        for (u, v, y) in [(Float(-0.2), Float(0.55), Float(0.2)), (0.45, 0.62, -0.3), (0.1, -0.5, 0.15), (-0.5, -0.6, -0.1)] { let q = skin(u, v); b.softBox(Vec3(0.06, 0.55, 0.75), round: 0.02, Paint(Pal.hex(0xD9A45C), .wood), .translation(q) * .rotZ(-v * 0.75) * .rotX(y)) }
        for s in [Float(-1), 1] { for z in [Float(-2.6), 0, 2.0] { b.limb([Vec3(1.2 * s, 1.75, z), Vec3(0.9 * s, 2.9, z * 0.85), Vec3(0.35 * s, 4.1, z * 0.6)], [0.022], steps: 3, segments: 6, rope) } }
        b.occlude(0.5, strength: 0.45); return b
    }

    static func liftBag() -> MeshBuilder {
        var b = MeshBuilder()
        // Twelve gores sewn together, so every colour ends at a seam.
        func skin(_ t: Float, _ a: Float) -> Vec3 {                     // t 0 at the crown...1 at the mouth
            let up = cos(t * 2.72), r = sin(t * 2.72) * lerp(1, 0.80, smoothstep01((t - 0.62) / 0.38)) * (1 - 0.035 * abs(cos(a * 6)))
            return Vec3(sin(a) * r * 0.5, 0.72 + up * 0.55, cos(a) * r * 0.5)
        }
        let rows: [Float] = [0, 0.09, 0.18, 0.28, 0.37, 0.45, 0.45, 0.53, 0.53, 0.62, 0.71, 0.80, 0.90, 1]
        for g in 0..<12 {
            var m = MeshData()
            for (r, t) in rows.enumerated() { for c in 0...4 {
                let hue = r == 6 || r == 7 ? Pal.hex(0x2F6C78) : g % 3 == 0 ? Pal.hex(0xD9604A) : Pal.cream, q = skin(t, (Float(g) + Float(c) / 4) / 12 * 2 * .pi + .pi / 12)
                m.vertices.append(MeshBuilder.vertex(q, (q - Vec3(0, 0.72, 0)).unit, Paint(hue, .fabric)))
            } }
            for r in 0..<UInt32(rows.count - 1) where rows[Int(r)] != rows[Int(r) + 1] { for c in 0..<UInt32(4) { let a = r * 5 + c; m.indices += [a, a + 5, a + 1, a + 1, a + 5, a + 6] } }
            b.add(m)
        }
        for i in 0..<12 { let a = Float(i) / 12 * 2 * .pi + .pi / 12; b.limb((0..<8).map { let q = skin(Float($0) / 7 * 0.93 + 0.03, a); return q + (q - Vec3(0, 0.72, 0)).unit * 0.005 }, [0.007], steps: 14, segments: 4, rope) }
        b.softBox(Vec3(0.17, 0.15, 0.012), round: 0.005, Paint(Pal.mustard, .fabric), .rotY(0.5) * .translation(Vec3(0, 0.62, -0.490)) * .rotX(-0.18))
        b.lathe([Vec2(0.115, 0.23), Vec2(0.085, 0.12), Vec2(0.070, 0.02), Vec2(0.085, 0), Vec2(0.055, 0.01)], segments: 20, brass)
        return b
    }
    static func liftValve() -> MeshBuilder {
        var b = MeshBuilder()
        b.cylinder(bottom: 0.21, top: 0.17, height: 0.07, segments: 20, Paint(Pal.woodDark, .wood)); b.limb([Vec3(0, 0, 0), Vec3(0, 0.80, 0)], [0.072, 0.062], steps: 1, segments: 14, brassDark)
        b.lathe([Vec2(0.062, 0.76), Vec2(0.092, 0.80), Vec2(0.092, 0.87), Vec2(0.062, 0.90)], segments: 20, brass)
        b.lathe([Vec2(0.050, 0), Vec2(0.055, 0.12), Vec2(0.105, 0.23), Vec2(0.165, 0.27), Vec2(0.155, 0.28), Vec2(0.090, 0.22), Vec2(0, 0.10)], segments: 24, brass, .translation(Vec3(0, 0.58, -0.02)) * .rotX(-.pi / 2 + 0.2))
        b.ring(0.082, 0.013, segments: 18, sides: 6, Paint(Pal.coral, .metal), .translation(Vec3(0.105, 0.62, 0)) * .rotZ(.pi / 2)); for i in 0..<3 { b.limb([Vec3(0.105, 0.62, 0), Vec3(0.105, 0.62, 0) + Vec3(0, cos(Float(i) * 2.09), sin(Float(i) * 2.09)) * 0.08], [0.009], steps: 1, segments: 5, brassDark) }
        b.limb([Vec3(0, 0.30, 0.06), Vec3(0.05, 0.10, 0.25), Vec3(-0.1, 0.03, 0.55), Vec3(0.08, 0.03, 0.95)], [0.042], steps: 14, segments: 8, Paint(Pal.hex(0x7A5636), .leather))
        b.occlude(0.12, strength: 0.6, ground: 0.12); return b
    }
    static func windKnot() -> MeshBuilder {
        var b = MeshBuilder()
        b.lathe([Vec2(0.17, 0), Vec2(0.15, 0.10), Vec2(0.115, 0.32), Vec2(0.125, 0.44), Vec2(0.185, 0.50), Vec2(0.185, 0.56), Vec2(0.11, 0.62), Vec2(0, 0.63)], segments: 26, iron)
        for i in 0..<4 { b.ring(0.148 - Float(i) * 0.003, 0.028, segments: 26, sides: 7, rope, .translation(Vec3(0, 0.20 + Float(i) * 0.052, 0)) * .rotX(0.06 * Float(i % 2 * 2 - 1))) }
        b.limb([Vec3(0.12, 0.30, -0.08), Vec3(0.24, 0.52, -0.10), Vec3(0.14, 0.78, -0.02), Vec3(-0.08, 0.86, 0.05), Vec3(-0.13, 0.70, 0), Vec3(0.02, 0.64, -0.08), Vec3(0.13, 0.82, -0.05), Vec3(0.02, 0.98, 0.02), Vec3(-0.20, 0.96, 0.04), Vec3(-0.34, 1.08, 0.02)], [0.034, 0.036, 0.036, 0.030], steps: 44, segments: 8, rope)
        for i in 0..<5 { let a = Float(i) * 0.5 - 1; b.limb([Vec3(-0.34, 1.08, 0.02), Vec3(-0.44, 1.12 + a * 0.03, 0.02 + a * 0.03), Vec3(-0.52, 1.15 + a * 0.07, 0.02 + a * 0.06)], [0.011, 0.004], steps: 5, segments: 5, rope) }
        b.occlude(0.10, strength: 0.6, ground: 0.1); return b
    }

    // MARK: The Skyhearth

    static func roomLamp() -> MeshBuilder {
        var b = MeshBuilder(); let frost = Paint(Pal.hex(0x8E9AB4), .wood)
        b.cylinder(bottom: 0.27, top: 0.27, height: 0.05, segments: 28, frost, .translation(Vec3(0, 0.55, 0))); b.ring(0.27, 0.018, segments: 30, sides: 6, frost, .translation(Vec3(0, 0.575, 0)))
        for i in 0..<3 { let a = Float(i) * 2.094 + 0.52, d = Vec3(sin(a), 0, cos(a)); b.limb([d * 0.13 + Vec3(0, 0.55, 0), d * 0.15 + Vec3(0, 0.30, 0), d * 0.25 + Vec3(0, 0.0, 0)], [0.030, 0.022, 0.026], steps: 7, segments: 8, frost) }
        b.lathe([Vec2(0, 0.60), Vec2(0.085, 0.605), Vec2(0.090, 0.635), Vec2(0.030, 0.670), Vec2(0.026, 0.74), Vec2(0.070, 0.80), Vec2(0.075, 0.83), Vec2(0, 0.83)], segments: 22, Paint(Pal.hex(0xB0A68E), .metal))
        for i in 0..<5 { let a = Float(i) / 5 * 2 * .pi; b.limb([Vec3(sin(a) * 0.070, 0.82, cos(a) * 0.070), Vec3(sin(a) * 0.115, 0.95, cos(a) * 0.115), Vec3(sin(a) * 0.045, 1.12, cos(a) * 0.045)], [0.006], steps: 7, segments: 5, Paint(Pal.hex(0xB0A68E), .metal)) }
        b.lathe([Vec2(0.060, 1.11), Vec2(0.066, 1.12), Vec2(0.020, 1.155), Vec2(0, 1.165)], segments: 18, Paint(Pal.hex(0xB0A68E), .metal))
        // The name plate, and a blanket folded over the edge, in case.
        b.softBox(Vec3(0.20, 0.075, 0.018), round: 0.007, brass, .translation(Vec3(0, 0.505, -0.265)) * .rotX(0.12)); for i in 0..<5 { b.limb([Vec3(-0.066 + Float(i) * 0.033, 0.492, -0.278), Vec3(-0.060 + Float(i) * 0.033, 0.516 - Float(i % 2) * 0.008, -0.280)], [0.0034], steps: 1, segments: 4, brassDark) }
        let k = b.mark; b.softBox(Vec3(0.20, 0.035, 0.42), round: 0.015, cuts: 6, Paint(Pal.hex(0x6E7FA8), .fabric), .translation(Vec3(0.17, 0.60, 0.02))); b.warp(from: k) { p in let o = max(p.x - 0.20, 0); return Vec3(p.x - o * 0.75, p.y - o * 1.9, p.z) }
        b.blend(from: k, Pal.hex(0xE6E2EE)) { p, _ in sin(p.z * 44) > 0.6 ? 1 : 0 }
        b.occlude(0.12, strength: 0.6, ground: 0.12); return b
    }

    static func clockWeight() -> MeshBuilder {
        var b = MeshBuilder()
        b.ring(0.055, 0.016, segments: 18, sides: 7, iron, .translation(Vec3(0, -0.05, 0)) * .rotX(.pi / 2))
        b.lathe([Vec2(0, -1.10), Vec2(0.05, -1.085), Vec2(0.075, -1.04), Vec2(0.06, -1.00), Vec2(0.21, -0.93), Vec2(0.235, -0.88), Vec2(0.225, -0.84), Vec2(0.235, -0.80), Vec2(0.235, -0.32), Vec2(0.225, -0.28), Vec2(0.235, -0.24), Vec2(0.19, -0.18), Vec2(0.07, -0.14), Vec2(0.035, -0.10), Vec2(0, -0.10)], segments: 34, Paint(Pal.hex(0xB99A5E), .metal))
        for i in 0..<9 { let a = Float(i) / 9 * 2 * .pi, d = Vec3(sin(a), 0, cos(a)); b.puff(Vec3(0.020, 0.020, 0.010), 2, Paint(Pal.rune, .crystal, emissive: 0.9), .translation(d * 0.235 + Vec3(0, -0.56 + 0.13 * sin(a * 2), 0)) * .rotY(a)) }     // nine stars
        return b
    }
}
