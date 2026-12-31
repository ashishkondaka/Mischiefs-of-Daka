import Foundation
import simd

private typealias T = simd_float4x4

/// Sculpts that belong to the tale: Nib, Hush and the things of the side quests.
nonisolated extension MeshLibrary {
    // MARK: Nib

    static func emberMoth() -> MeshBuilder {
        var b = MeshBuilder()
        // Smoke-grey fluff around a live coal.
        var k = b.mark
        b.puff(Vec3(0.085, 0.115, 0.085), 5, Paint(Pal.hex(0xFF9A3C), .glow, emissive: 2.2), .translation(Vec3(0, -0.055, 0))) { d in 1 + 0.05 * cos(d.y * 22) }
        b.blend(from: k, Pal.hex(0xFFE9A8), emissive: 3.4) { p, _ in smoothstep01(1 - abs(p.y + 0.06) / 0.07) }
        b.blend(from: k, Pal.hex(0x8E2F1C), emissive: 1.0) { p, _ in smoothstep01((-p.y - 0.115) / 0.05) }
        k = b.mark
        for (ring, y) in [Float(0.045), 0.085].enumerated() { for i in 0..<10 {
            let a = (Float(i) + Float(ring) * 0.5) / 10 * 2 * .pi, d = Vec3(cos(a), 0, sin(a))
            b.spike(Vec3(0, y, 0) + d * 0.045, Vec3(0, y - 0.05, 0) + d * (0.135 - Float(ring) * 0.02), 0.036, bend: Vec3(0, 0.018, 0), rings: 3, Paint(Pal.cream, .fabric))
        } }
        b.ramp(from: k, Pal.hex(0xE8A25C), Pal.hex(0xFFF3DC), -0.01, 0.10)
        // Round head, eyes much too large, eyebrows with opinions.
        k = b.mark
        let head = Vec3(0, 0.155, -0.012)
        b.puff(Vec3(0.098, 0.088, 0.09), 5, Paint(Pal.hex(0x6E6076), .fabric), .translation(head))
        b.ramp(from: k, Pal.hex(0x5A4B66), Pal.hex(0xA893A6), 0.08, 0.24)
        for s in [Float(-1), 1] {
            let eye = T.translation(head + Vec3(0.045 * s, 0.004, -0.071)) * .rotY(-0.46 * s)
            b.puff(Vec3(0.036, 0.042, 0.018), 4, Paint(Pal.hex(0x1B1220), .crystal), eye)
            b.puff(Vec3(0.012, 0.014, 0.006), 2, Paint(Vec3(1, 1, 1), .glow, emissive: 1.6), eye * .translation(Vec3(0.010, 0.016, -0.016)))
            b.puff(Vec3(0.007, 0.007, 0.005), 1, Paint(Pal.hex(0xFFC46B), .glow, emissive: 1.2), eye * .translation(Vec3(-0.012, -0.018, -0.014)))
            b.limb([head + Vec3(0.022 * s, 0.056, -0.080), head + Vec3(0.050 * s, 0.064, -0.074), head + Vec3(0.078 * s, 0.048, -0.056)], [0.003, 0.0085, 0.002], steps: 4, segments: 5, Paint(Pal.cream, .fabric))
            // Feathered antennae with ember tips.
            let path = MeshBuilder.curve([head + Vec3(0.03 * s, 0.075, 0), head + Vec3(0.06 * s, 0.15, -0.015), head + Vec3(0.125 * s, 0.18, -0.05)], 8)
            b.limb(path, [0.008, 0.004], steps: 7, segments: 5, Paint(Pal.hex(0x5A4B66), .fabric))
            for i in 2...6 { for u in [Float(-1), 1] { b.spike(path[i], path[i] + Vec3(0.2 * s, u, -0.2).unit * (0.036 - 0.003 * Float(i)), 0.007, rings: 1, segments: 4, Paint(Pal.cream, .fabric)) } }
            b.puff(Vec3(repeating: 0.013), 2, Paint(Pal.hex(0xFFC46B), .glow, emissive: 3), .translation(path[path.count - 1]))
        }
        b.puff(Vec3(0.011, 0.009, 0.010), 1, Paint(Pal.hex(0x3B2C40)), .translation(head + Vec3(0, -0.026, -0.088)))
        for (x, z) in [(Float(0.04), Float(-0.05)), (-0.04, -0.05), (0.05, 0.01), (-0.05, 0.01)] { b.limb([Vec3(x, -0.02, z), Vec3(x * 1.5, -0.07, z * 1.5), Vec3(x * 1.2, -0.115, z * 1.5)], [0.007, 0.004], steps: 4, segments: 4, Paint(Pal.hex(0x4A3B54))) }
        b.occlude(0.05, strength: 0.4, shade: Pal.hex(0x6A4458))
        return b
    }

    static func emberMothWing() -> MeshBuilder {
        var b = MeshBuilder()
        func wing(_ outline: [Vec2], z: Float, spot: Vec2, r: Float) {
            let k = b.mark, n = outline.count
            let loop = (0..<n * 4).map { i -> Vec2 in
                let j = i / 4, t = Float(i % 4) / 4, p0 = outline[(j + n - 1) % n], p1 = outline[j], p2 = outline[(j + 1) % n], p3 = outline[(j + 2) % n]
                let a = p1 * 2, c = (p2 - p0) * t, d = (p0 * 2 - p1 * 5 + p2 * 4 - p3) * (t * t), e = (p1 * 3 - p0 - p2 * 3 + p3) * (t * t * t)
                return (a + c + d + e) * 0.5
            }
            // Rings from the rim inwards, so the painting has vertices to live on.
            let c = loop.reduce(.zero, +) / Float(loop.count), rings = 6
            var m = MeshData()
            for sg in [Float(1), -1] {
                let base = UInt32(m.vertices.count), w = UInt32(loop.count)
                for q in 0...rings { for p in loop { let v = lerp(Vec3(p.x, p.y, 0), Vec3(c.x, c.y, 0), Float(q) / Float(rings)); m.vertices.append(MeshBuilder.vertex(v + Vec3(0, 0, z + sg * 0.003), Vec3(0, 0, sg), Paint(Pal.hex(0x7A5A66), .fabric))) } }
                for q in 0..<UInt32(rings) { for i in 0..<w {
                    let a = base + q * w + i, d = base + q * w + (i + 1) % w, e = a + w, f = d + w
                    m.indices += sg > 0 ? [a, d, f, a, f, e] : [a, f, d, a, e, f]
                } }
            }
            b.add(m)
            b.ramp(from: k, Pal.hex(0xF0C48C), Pal.hex(0x6B4A60), 0.02, 0.34, axis: 0)
            b.blend(from: k, Pal.hex(0xFF8A2A), emissive: 1.5) { p, _ in smoothstep01(1 - abs(simd_distance(p.xy, spot) - r) / 0.016) }
            b.blend(from: k, Pal.hex(0xFFE2A0), emissive: 1.9) { p, _ in smoothstep01((r * 0.45 - simd_distance(p.xy, spot)) / 0.012) }
            b.blend(from: k, Pal.hex(0xFFB45A), emissive: 0.7) { p, _ in smoothstep01(sin(atan2(p.y, p.x) * 26) * 2 - 1.35) * smoothstep01((p.x - 0.03) / 0.08) * 0.6 }
        }
        wing([Vec2(0, 0.015), Vec2(0.09, 0.13), Vec2(0.23, 0.21), Vec2(0.335, 0.185), Vec2(0.31, 0.08), Vec2(0.17, 0.005)], z: 0, spot: Vec2(0.235, 0.125), r: 0.036)
        wing([Vec2(0, 0.005), Vec2(0.12, 0.01), Vec2(0.225, -0.04), Vec2(0.215, -0.13), Vec2(0.125, -0.155), Vec2(0.045, -0.08)], z: 0.012, spot: Vec2(0.15, -0.075), r: 0.026)
        b.warp(from: 0) { p in Vec3(p.x, p.y, p.z + p.x * p.x * 0.9) }
        return b
    }

    // MARK: Hush

    static func hush() -> MeshBuilder {
        var b = MeshBuilder()
        let shell: [Vec2] = [Vec2(0.505, 0.13), Vec2(0.50, 0.18), Vec2(0.462, 0.235), Vec2(0.435, 0.33), Vec2(0.418, 0.45), Vec2(0.405, 0.58), Vec2(0.388, 0.70), Vec2(0.358, 0.82), Vec2(0.31, 0.925), Vec2(0.235, 1.005), Vec2(0.13, 1.045), Vec2(0, 1.055)]
        func radius(_ y: Float) -> Float { let i = max(shell.firstIndex { $0.y >= y } ?? 1, 1), p = shell[i - 1], q = shell[i]; return lerp(p.x, q.x, clamp((y - p.y) / (q.y - p.y), 0, 1)) }
        func skin(_ a: Float, _ y: Float, _ lift: Float = 0) -> Vec3 { let r = radius(y) + lift; return Vec3(sin(a) * r, y, -cos(a) * r) }
        var k = b.mark
        b.lathe([Vec2(0, 0.62), Vec2(0.24, 0.55), Vec2(0.36, 0.30), Vec2(0.43, 0.14), Vec2(0.485, 0.112)] + shell, segments: 44, Paint(Pal.brass, .metal))
        b.warp(from: k) { p in let m = 1 + 0.018 * Noise.value(p * 4 + 3); return Vec3(p.x * m, p.y, p.z * m) }
        b.ramp(from: k, Pal.hex(0x8A5A2C), Pal.hex(0xEDBE62), 0.12, 0.95)
        b.blend(from: k, Pal.hex(0x5FB0A2)) { p, _ in smoothstep01(Noise.fbm(p * 4.2 + 9) * 3.2 - 0.25) * 0.75 }
        b.blend(from: k, Pal.hex(0x4A2C22)) { p, n in p.y < 0.6 && n.y < 0 && simd_length(p.xz) < 0.42 ? 0.85 : 0 }
        for (y, r) in [(Float(0.245), Float(0.462)), (0.86, 0.345)] { b.ring(r, 0.016, segments: 44, sides: 6, Paint(Pal.brassLight, .metal), .translation(Vec3(0, y, 0))) }
        // A handle like a cowlick, and round feet that are always a little cold.
        b.limb([Vec3(-0.075, 1.03, 0), Vec3(-0.095, 1.16, 0), Vec3(0, 1.245, 0), Vec3(0.095, 1.16, 0), Vec3(0.075, 1.03, 0)], [0.034, 0.026, 0.024, 0.026, 0.034], steps: 14, segments: 9, Paint(Pal.brassLight, .metal))
        b.limb([Vec3(0, 1.25, 0), Vec3(0.02, 1.32, 0.015), Vec3(0.075, 1.345, 0.02)], [0.014, 0.004], steps: 5, segments: 6, Paint(Pal.brass, .metal))
        for s in [Float(-1), 1] { b.puff(Vec3(0.105, 0.075, 0.15), 4, Paint(Pal.brassDark, .metal), .translation(Vec3(0.17 * s, 0.07, -0.06))) }
        // Sleepy face: two warm eyes under heavy lids, a small mouth.
        for s in [Float(-1), 1] {
            let a = 0.36 * s, eye = T.translation(skin(a, 0.735, -0.004)) * .rotY(-a) * .rotX(-0.14)
            b.puff(Vec3(0.062, 0.070, 0.026), 5, Paint(Pal.hex(0x2B1B2E), .crystal), eye)
            b.puff(Vec3(0.045, 0.050, 0.014), 4, Paint(Pal.hex(0xFFCF7A), .glow, emissive: 1.1), eye * .translation(Vec3(0, -0.010, -0.020)))
            b.puff(Vec3(0.021, 0.028, 0.008), 3, Paint(Pal.hex(0x3A1C16)), eye * .translation(Vec3(0, -0.012, -0.031)))
            b.puff(Vec3(0.011, 0.012, 0.005), 1, Paint(Vec3(1, 1, 1), .glow, emissive: 1.8), eye * .translation(Vec3(0.016, 0.008, -0.036)))
            k = b.mark
            b.puff(Vec3(0.073, 0.045, 0.036), 5, Paint(Pal.brass, .metal), eye * .translation(Vec3(0, 0.048, -0.008)) * .rotZ(-0.22 * s))
            b.ramp(from: k, Pal.hex(0xB37A38), Pal.hex(0xEDBE62), 0.75, 0.83)
            b.limb([skin(0.20 * s, 0.862, 0.018), skin(0.36 * s, 0.872, 0.026), skin(0.52 * s, 0.836, 0.016)], [0.004, 0.017, 0.004], steps: 6, segments: 6, Paint(Pal.cream, .fabric))
            b.puff(Vec3(0.045, 0.030, 0.010), 3, Paint(Pal.hex(0xF08A6A)), .translation(skin(0.58 * s, 0.655, -0.002)) * .rotY(-0.58 * s))
        }
        b.limb([skin(-0.085, 0.612, 0.006), skin(0, 0.600, 0.010), skin(0.085, 0.612, 0.006)], [0.003, 0.010, 0.003], steps: 6, segments: 6, Paint(Pal.hex(0x4A2418)))
        // Patched shawl, knitted by nobody in particular.
        k = b.mark
        let n = 52, rows = 7
        var shawl = MeshData()
        for sg in [Float(1), -1] {
            let base = UInt32(shawl.vertices.count), w = UInt32(n + 1)
            for r in 0...rows { for i in 0...n {
                let u = Float(i) / Float(n) * 2 - 1, a = .pi + u * 2.62, v = Float(r) / Float(rows), front = smoothstep01((abs(u) - 0.55) / 0.45)
                let y = lerp(0.575, 0.265 - 0.10 * (1 - front), v) + 0.018 * sin(a * 9) * v, out = 0.032 + 0.055 * v + 0.014 * sin(a * 9 + 1) * v + (sg > 0 ? 0.007 : 0)
                let p = skin(a, max(y, 0.14), out)
                var vert = MeshBuilder.vertex(p, skin(a, 0.5) * Vec3(1, 0, 1) * sg + Vec3(0, 0.12, 0), Paint(Pal.coral, .fabric))
                let cell = Int((a + 8) * 2.6) &+ (r / 3) * 3, colours = [Pal.hex(0xC8553D), Pal.hex(0x4F7F8C), Pal.hex(0xE0A64A), Pal.hex(0x8A5A83), Pal.hex(0xE7D3AE)]
                vert.color = Vec4(MeshBuilder.linear(colours[((cell % 5) + 5) % 5]) * (r == rows ? 0.75 : 1), 0); shawl.vertices.append(vert)
            } }
            for r in 0..<UInt32(rows) { for i in 0..<UInt32(n) { let q = base + r * w + i, e = q + w; shawl.indices += sg > 0 ? [q, q + 1, e, q + 1, e + 1, e] : [q, e, q + 1, q + 1, e, e + 1] } }
        }
        b.add(shawl)
        b.mottle(from: k, 0.12, frequency: 9)
        b.ring(0.43, 0.026, segments: 44, sides: 7, Paint(Pal.hex(0xE7D3AE), .fabric), .translation(Vec3(0, 0.585, 0)))
        b.puff(Vec3(0.05, 0.045, 0.03), 3, Paint(Pal.amber, .crystal, emissive: 0.4), .translation(skin(0, 0.548, 0.045)))
        b.occlude(0.12, strength: 0.55, shade: Pal.hex(0x6A4A5C), ground: 0.08)
        return b
    }

    // MARK: Furniture

    static func feastChair() -> MeshBuilder {
        var b = MeshBuilder()
        for x in [Float(-0.23), 0.23] {
            b.limb([Vec3(x, 0, -0.21), Vec3(x * 0.96, 0.28, -0.20), Vec3(x, 0.49, -0.20)], [0.032, 0.026, 0.034], steps: 6, segments: 8, Paint(Pal.wood, .wood))
            b.limb([Vec3(x * 1.05, 0, 0.27), Vec3(x, 0.5, 0.21), Vec3(x * 1.02, 0.86, 0.25), Vec3(x * 1.18, 1.10, 0.30)], [0.034, 0.032, 0.028, 0.022], steps: 9, segments: 8, Paint(Pal.wood, .wood))
            b.puff(Vec3(repeating: 0.036), 3, Paint(Pal.brass, .metal), .translation(Vec3(x * 1.2, 1.12, 0.303)))
        }
        b.softBox(Vec3(0.56, 0.055, 0.52), round: 0.025, Paint(Pal.woodLight, .wood), .translation(Vec3(0, 0.49, 0)))
        for (y, z) in [(Float(0.70), Float(0.232)), (0.93, 0.262)] { b.softBox(Vec3(0.46, 0.085, 0.03), round: 0.013, Paint(Pal.wood, .wood), .translation(Vec3(0, y, z)) * .rotX(0.1)) }
        b.limb([Vec3(-0.27, 1.06, 0.29), Vec3(0, 1.17, 0.305), Vec3(0.27, 1.06, 0.29)], [0.026, 0.045, 0.026], steps: 8, segments: 8, Paint(Pal.wood, .wood))
        b.limb([Vec3(-0.22, 0.2, -0.2), Vec3(0.22, 0.2, -0.2)], [0.017], steps: 1, segments: 6, Paint(Pal.woodDark, .wood))
        b.mottle(from: 0, 0.2, frequency: 5)
        var k = b.mark                                                       // a little bell carved where a crest would go
        b.lathe([Vec2(0.062, 0), Vec2(0.052, 0.02), Vec2(0.043, 0.06), Vec2(0.03, 0.085), Vec2(0, 0.095)], segments: 14, Paint(Pal.brassLight, .metal), .translation(Vec3(0, 0.99, 0.285)) * .scale(Vec3(1, 1, 0.6)))
        k = b.mark
        b.puff(Vec3(0.255, 0.062, 0.235), 7, Paint(Pal.hex(0xB9473B), .fabric), .translation(Vec3(0, 0.545, 0))) { d in 1 - 0.13 * (1 - smoothstep01(simd_length(d.xz) / 0.35)) + 0.10 * pow(abs(d.x * d.z) * 2, 1.2) }
        b.blend(from: k, Pal.hex(0xF2C667)) { p, _ in abs(abs(p.x) - 0.13) < 0.022 ? 0.8 : 0 }
        b.occlude(0.1, strength: 0.6, ground: 0.05)
        return b
    }

    static func feastTable() -> MeshBuilder {
        var b = MeshBuilder()
        var rng = SeededRandom(8)
        for i in 0..<4 { b.softBox(Vec3(4.2, 0.06, 0.255), round: 0.022, Paint(Pal.woodLight * rng.range(0.86, 1.05), .wood), .translation(Vec3(rng.range(-0.03, 0.03), 0.77, (Float(i) - 1.5) * 0.265))) }
        for x in [Float(-1.55), 1.55] {
            for z in [Float(-1), 1] { b.limb([Vec3(x, 0, 0.44 * z), Vec3(x, 0.74, 0.12 * z)], [0.05, 0.042], steps: 2, segments: 8, Paint(Pal.wood, .wood)) }
            b.limb([Vec3(x, 0.28, -0.32), Vec3(x, 0.28, 0.32)], [0.032], steps: 1, segments: 7, Paint(Pal.woodDark, .wood))
        }
        b.limb([Vec3(-1.55, 0.28, 0), Vec3(1.55, 0.28, 0)], [0.036], steps: 1, segments: 7, Paint(Pal.woodDark, .wood))
        b.mottle(from: 0, 0.18, frequency: 3)
        // Runner, bowls, buns and three stubby candles.
        var k = b.mark
        b.softBox(Vec3(4.32, 0.012, 0.42), round: 0.005, cuts: 24, Paint(Pal.hex(0xB9473B), .fabric), .translation(Vec3(0, 0.807, 0)))
        b.blend(from: k, Pal.hex(0xF2C667)) { p, _ in abs(abs(p.z) - 0.16) < 0.03 ? 0.9 : 0 }
        for s in [Float(-1), 1] { b.blade(0.34, [0.2, 0.2, 0.19, 0.02], curl: 0.05, fold: 0, Paint(Pal.hex(0xB9473B), .fabric), tip: Pal.hex(0xF2C667), .translation(Vec3(2.16 * s, 0.80, 0)) * .rotY(.pi / 2 * s) * .rotX(.pi)) }
        for i in 0..<8 {
            let x = -1.65 + Float(i / 2) * 1.1, z: Float = i % 2 == 0 ? -0.35 : 0.35
            b.lathe([Vec2(0.055, 0), Vec2(0.105, 0.03), Vec2(0.13, 0.075), Vec2(0.12, 0.078), Vec2(0.085, 0.04), Vec2(0, 0.03)], segments: 16, Paint([Pal.teal, Pal.mustard, Pal.coral, Pal.cream][i % 4], .crystal), .translation(Vec3(x, 0.8, z)))
        }
        k = b.mark
        for (x, z, r) in [(Float(-0.62), Float(0.02), Float(0.11)), (-0.45, 0.09, 0.095), (-0.50, -0.09, 0.1), (0.98, 0.03, 0.12), (1.16, -0.05, 0.1)] { b.puff(Vec3(r, r * 0.72, r), 5, Paint(Pal.hex(0xD98B3A)), .translation(Vec3(x, 0.81 + r * 0.6, z))) }
        b.ramp(from: k, Pal.hex(0xF3D29A), Pal.hex(0xB4621F), 0.82, 0.94)
        for x in [Float(-1.1), 0.25, 1.62] {
            b.cylinder(bottom: 0.05, top: 0.045, height: 0.16, segments: 12, Paint(Pal.cream, emissive: 0.15), .translation(Vec3(x, 0.81, 0)))
            b.puff(Vec3(0.022, 0.05, 0.022), 3, Paint(Pal.hex(0xFFC45A), .glow, emissive: 4), .translation(Vec3(x, 1.02, 0)))
        }
        b.occlude(0.14, strength: 0.6, ground: 0.08)
        return b
    }

    // MARK: Small things

    static func memoryPage() -> MeshBuilder {
        var b = MeshBuilder()
        let nx = 12, ny = 16
        var m = MeshData()
        for sg in [Float(-1), 1] {
            let base = UInt32(m.vertices.count), w = UInt32(nx + 1)
            for j in 0...ny { for i in 0...nx {
                let u = Float(i) / Float(nx), v = Float(j) / Float(ny), torn = 0.012 * Noise.value(Vec3(u * 9, v * 9, 2))
                let edge = max(abs(u - 0.5), abs(v - 0.5)) > 0.49 ? torn : 0
                let p = Vec3((u - 0.5) * 0.36 + edge, (v - 0.5) * 0.48 + edge, 0.05 * sin(v * .pi * 1.6 - 0.5) + 0.045 * (u - 0.5) * (v - 0.5) * 4 - sg * -0.0025)
                let line = u > 0.14 && u < 0.86 - 0.22 * Noise.hash(Int32(v * 9), 1, 1) && v > 0.24 && v < 0.88 && fmodf(v * 10, 1) < 0.34
                let ink = sg < 0 && line ? Pal.hex(0x5A4A6E) : lerp(Pal.hex(0xE8C98E), Pal.hex(0xFFF6DC), clamp(1.3 - 2.2 * max(abs(u - 0.5), abs(v - 0.5)), 0, 1))
                m.vertices.append(MeshBuilder.vertex(p, Vec3(0, 0, sg), Paint(ink, .fabric, emissive: line ? 0.1 : 0.42)))
            } }
            for j in 0..<UInt32(ny) { for i in 0..<UInt32(nx) { let a = base + j * w + i, c = a + w; m.indices += sg > 0 ? [a, a + 1, c + 1, a, c + 1, c] : [a, c + 1, a + 1, a, c, c + 1] } }
        }
        b.add(m); b.recomputeNormals()
        b.puff(Vec3(0.036, 0.036, 0.012), 3, Paint(Pal.hex(0xC23B2E), .crystal, emissive: 0.2), .translation(Vec3(0.085, -0.165, -0.035)))
        return b
    }

    static func bun() -> MeshBuilder {
        var b = MeshBuilder()
        b.puff(Vec3(0.25, 0.185, 0.25), 9, Paint(Pal.hex(0xD98B3A), .crystal)) { d in d.y > 0 ? 1 - 0.055 * exp(-pow(min(abs(d.x), abs(d.z)) / 0.07, 2)) : 1 }
        b.ramp(from: 0, Pal.hex(0xF6DBA8), Pal.hex(0xB25E1C), -0.12, 0.13)
        b.blend(from: 0, Pal.hex(0xFFEFC9)) { p, _ in p.y > 0.05 ? exp(-pow(min(abs(p.x), abs(p.z)) / 0.016, 2)) * 0.85 : 0 }
        for i in 0..<14 { let a = Float(i) * 2.4, r = 0.05 + 0.10 * Noise.hash(Int32(i), 2, 2); b.puff(Vec3(0.012, 0.007, 0.008), 1, Paint(Pal.hex(0xFFF6DC)), .translation(Vec3(cos(a) * r, 0.185 * sqrt(1 - r * r / 0.0625) - 0.004, sin(a) * r)) * .rotY(a)) }
        for s in [Float(-1), 1] { b.puff(Vec3(0.018, 0.024, 0.010), 2, Paint(Pal.hex(0x3A1C16)), .translation(Vec3(0.065 * s, 0.01, -0.243))) }   // it does look pleased with itself
        b.limb([Vec3(-0.035, -0.035, -0.243), Vec3(0, -0.052, -0.240), Vec3(0.035, -0.035, -0.243)], [0.002, 0.007, 0.002], steps: 4, segments: 5, Paint(Pal.hex(0x3A1C16)))
        b.occlude(0.1, strength: 0.35)
        return b
    }

    static func chimeFrame() -> MeshBuilder {
        var b = MeshBuilder()
        b.limb([Vec3(0, 0, 0.12), Vec3(-0.03, 0.8, 0.13), Vec3(0.02, 1.6, 0.11), Vec3(0, 2.35, 0.08)], [0.10, 0.075, 0.07, 0.055], steps: 12, segments: 10, Paint(Pal.wood, .wood))
        b.limb([Vec3(-0.8, 1.98, 0), Vec3(0, 2.1, 0.02), Vec3(0.8, 1.98, 0)], [0.035, 0.06, 0.035], steps: 10, segments: 9, Paint(Pal.woodLight, .wood))
        for s in [Float(-1), 1] { b.limb([Vec3(0, 1.55, 0.11), Vec3(0.24 * s, 1.80, 0.07), Vec3(0.42 * s, 2.03, 0.02)], [0.036, 0.03], steps: 6, segments: 8, Paint(Pal.wood, .wood)) }
        b.mottle(from: 0, 0.22, frequency: 4)
        for i in 0..<6 { let a = Float(i) / 6 * 2 * .pi; b.puff(Vec3(0.13, 0.09, 0.12) * (0.8 + 0.4 * Noise.hash(Int32(i), 5, 5)), 3, Paint(i % 2 == 0 ? Pal.stone : Pal.stoneLight, .stone), .translation(Vec3(cos(a) * 0.17, 0.04, 0.12 + sin(a) * 0.17))) }
        for i in 0..<5 { b.slab([Vec2(-0.09, 0), Vec2(0, -0.17), Vec2(0.09, 0)], depth: 0.012, bevel: 0.003, Paint([Pal.coral, Pal.mustard, Pal.teal, Pal.cream, Pal.coral][i], .fabric, sway: 0.3), .translation(Vec3((Float(i) - 2) * 0.3, 2.17 - 0.03 * abs(Float(i) - 2), -0.05)) * .rotX(0.1)) }
        for x in [Float(-0.45), 0, 0.45] { b.ring(0.028, 0.008, segments: 10, sides: 5, Paint(Pal.brass, .metal), .translation(Vec3(x, 1.97, 0)) * .rotX(.pi / 2)) }
        b.occlude(0.12, strength: 0.5, ground: 0.06)
        return b
    }

    static func chimeTongue() -> MeshBuilder {
        var b = MeshBuilder()
        b.limb([Vec3(0, 0, 0), Vec3(0, -0.10, 0)], [0.006], steps: 1, segments: 5, Paint(Pal.rope, .fabric))
        b.lathe([Vec2(0.030, -0.70), Vec2(0.045, -0.70), Vec2(0.045, -0.68), Vec2(0.040, -0.66), Vec2(0.040, -0.16), Vec2(0.045, -0.14), Vec2(0.045, -0.11), Vec2(0.02, -0.10), Vec2(0, -0.10)], segments: 16, Paint(Pal.brassLight, .metal, emissive: 0.08))
        for y in [Float(-0.22), -0.60] { b.ring(0.043, 0.006, segments: 16, sides: 5, Paint(Pal.brassDark, .metal), .translation(Vec3(0, y, 0))) }
        return b
    }
}

nonisolated private extension SIMD3 where Scalar == Float { var xy: Vec2 { Vec2(x, y) } }
