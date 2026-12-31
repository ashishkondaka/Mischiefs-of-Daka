import Foundation
import simd

private typealias T = simd_float4x4

/// Gloams: ink-shadow creatures dressed in lost household things. Violet ink against moon-yellow eyes; brass and clay for the found objects.
nonisolated extension MeshLibrary {
    /// Shared ink look: dark pooled base, violet crown, faint rim-lit upward faces.
    private static func inkCoat(_ b: inout MeshBuilder, from k: Int, _ y0: Float, _ y1: Float) {
        b.ramp(from: k, Pal.inkDark, Pal.hex(0x51379C), y0, y1)
        b.blend(from: k, Pal.inkRim) { _, n in 0.4 * smoothstep01((n.y - 0.35) / 0.65) }
    }
    /// Glowing eye with a heavy ink lid slanting towards the middle.
    private static func gloamEye(_ b: inout MeshBuilder, _ t: T, size: Float, side: Float, slant: Float = 0.35) {
        let k = b.mark
        b.puff(Vec3(0.75, 1, 0.42) * size, 4, Paint(Pal.moonEye, .glow, emissive: 2.6), t)
        let c = t.position
        b.blend(from: k, Pal.hex(0xFF9E3D)) { p, _ in smoothstep01((simd_length(p - c) / size - 0.62) / 0.4) * 0.8 }
        b.puff(Vec3(0.17, 0.42, 0.12) * size, 2, Paint(Pal.inkDark), t * .translation(Vec3(-0.12 * side, -0.05, -0.38) * size))
        b.limb([Vec3(-0.85, 0.72, -0.12) * size, Vec3(0, 0.92, -0.32) * size, Vec3(0.85, 0.72, -0.12) * size], [0.12 * size, 0.24 * size, 0.12 * size], steps: 4, segments: 7, Paint(Pal.ink), t * .rotZ(slant * side))
    }

    static func gloambBody() -> MeshBuilder {
        var b = MeshBuilder()
        func body(_ p: Vec3) -> Float {
            var d = Sdf.join(Sdf.ball(p, Vec3(0, 0.30, 0), Vec3(0.335, 0.30, 0.315)), Sdf.ball(p, Vec3(0, 0.10, 0), Vec3(0.39, 0.11, 0.37)), 0.14)
            for i in 0..<7 {                                                  // dribbling skirt
                let a = Float(i) / 7 * 2 * .pi + 0.35, r: Float = 0.345 + 0.03 * sin(Float(i) * 2.3)
                d = Sdf.join(d, Sdf.ball(p, Vec3(cos(a) * r, 0.055, sin(a) * r), Vec3(0.10, 0.06, 0.10)), 0.08)
            }
            for s in [Float(-1), 1] { d = Sdf.join(d, Sdf.capsule(p, Vec3(0.30 * s, 0.30, -0.06), Vec3(0.40 * s, 0.22, -0.15), 0.065, 0.05), 0.07) }   // nub arms
            return max(d, -p.y)
        }
        b.blob(Vec3(-0.52, -0.045, -0.52), Vec3(0.52, 0.68, 0.52), cell: 0.05, Paint(Pal.ink), sdf: body)
        inkCoat(&b, from: 0, 0.0, 0.62)
        for s in [Float(-1), 1] { gloamEye(&b, Sdf.pin(Vec3(0.125 * s, 0.375, -0.8), Vec3(0, 0, 1), body) * .translation(Vec3(0, 0, 0.012)), size: 0.082, side: s) }
        // Crooked grin with two snaggle fangs.
        var smile: [Vec3] = []
        for i in 0...6 { let x = Float(i) / 6 * 2 - 1; smile.append(Sdf.pin(Vec3(x * 0.13, 0.205 + x * x * 0.035 + x * 0.008, -0.8), Vec3(0, 0, 1), body).position) }
        b.limb(smile, [0.008, 0.02, 0.008], steps: 6, segments: 6, Paint(Pal.hex(0xFFB23F), .glow, emissive: 1.4))
        for (i, x) in [(1, Float(1)), (5, 0.8)] { b.spike(smile[i] + Vec3(0, 0.014, -0.002), smile[i] + Vec3(0, -0.042 * x, -0.014), 0.018, Paint(Pal.cream)) }
        // Lost flowerpot worn as a hat, with a sprout that refuses to give up.
        let pot = T.translation(Vec3(0.035, 0.535, 0.035)) * .rotZ(-0.2) * .rotX(0.14)
        let k = b.mark
        b.lathe([Vec2(0, 0.02), Vec2(0.20, 0.0), Vec2(0.222, 0.005), Vec2(0.226, 0.055), Vec2(0.205, 0.062), Vec2(0.192, 0.066), Vec2(0.152, 0.19), Vec2(0.14, 0.20), Vec2(0.05, 0.20), Vec2(0.03, 0.185), Vec2(0, 0.185)], segments: 22, Paint(Pal.hex(0xC96A3E)), pot)
        b.ramp(from: k, Pal.hex(0x9C4528), Pal.hex(0xE28C58), 0.5, 0.76)
        b.blend(from: k, Pal.cream) { p, _ in let q = pot.inverse.point(p); return q.y > 0.02 && q.y < 0.058 && sin(atan2(q.z, q.x) * 11) > 0.2 && simd_length(q.xz) > 0.21 ? 0.55 : 0 }
        b.limb([Vec3(0, 0.17, 0), Vec3(0.01, 0.225, 0), Vec3(-0.01, 0.262, -0.01)], [0.012, 0.007], steps: 3, segments: 5, Paint(Pal.leaf, .foliage), pot)
        for s in [Float(-1), 1] { b.blade(0.085, [0.006, 0.026, 0.022, 0], curl: 1.1, Paint(Pal.leaf, .foliage, sway: 0.1), tip: Pal.leafLight, pot * .translation(Vec3(-0.01, 0.255, -0.01)) * .rotY(s * .pi / 2 + 0.3) * .rotX(0.7)) }
        b.occlude(0.16, strength: 0.6, shade: Pal.hex(0x4A3A78))
        return b
    }
    static func gloambFoot() -> MeshBuilder {
        var b = MeshBuilder()
        b.puff(Vec3(0.10, 0.10, 0.135), 4, Paint(Pal.ink), .translation(Vec3(0, -0.145, -0.035))) { d in 1 + (d.z < -0.3 ? 0.07 * cos(d.x * 13) : 0) }
        for i in 0..<b.mark { b.mesh.vertices[i].position.y = max(b.mesh.vertices[i].position.y, -0.22) }
        b.recomputeNormals()
        b.limb([Vec3(0, -0.13, 0), Vec3(0, -0.03, 0)], [0.062, 0.055], steps: 1, segments: 8, Paint(Pal.ink))
        inkCoat(&b, from: 0, -0.22, 0.04)
        return b
    }

    static func thornbackBody() -> MeshBuilder {
        var b = MeshBuilder()
        func body(_ p: Vec3) -> Float {
            var d = Sdf.ball(p, Vec3(0, 0.36, 0.08), Vec3(0.40, 0.25, 0.50))
            d = Sdf.join(d, Sdf.ball(p, Vec3(0, 0.33, -0.36), Vec3(0.25, 0.21, 0.22)), 0.12)
            return Sdf.join(d, Sdf.ball(p, Vec3(0, 0.27, -0.54), Vec3(0.12, 0.10, 0.12)), 0.08)       // snout
        }
        b.blob(Vec3(-0.46, 0.05, -0.72), Vec3(0.46, 0.68, 0.66), cell: 0.09, Paint(Pal.ink), sdf: body)
        inkCoat(&b, from: 0, 0.10, 0.62)
        for s in [Float(-1), 1] { gloamEye(&b, Sdf.pin(Vec3(0.19 * s, 0.415, -1), Vec3(-0.12 * s, 0, 1), body) * .translation(Vec3(0, 0, 0.012)), size: 0.062, side: s, slant: 0.55) }
        b.puff(Vec3(0.045, 0.035, 0.03), 2, Paint(Pal.inkDark), .translation(Vec3(0, 0.30, -0.655)))
        for s in [Float(-1), 1] { b.spike(Vec3(0.075 * s, 0.24, -0.59), Vec3(0.135 * s, 0.335, -0.70), 0.03, bend: Vec3(0.02 * s, -0.03, -0.035), rings: 3, Paint(Pal.hex(0xD9B98A)), tip: Pal.cream) }   // tusks
        // Shell: hammered copper plates, overlapping front to back, on a brass rim.
        let hub = Vec3(0, 0.35, 0.10), half = Vec3(0.445, 0.36, 0.56)
        func shell(_ u: Float, _ v: Float) -> Vec3 { let c = sqrt(max(1 - v * v, 0)); return hub + Vec3(cos(u) * c, sin(u) * c, v) * half }
        var plates: [Vec2] = [Vec2(0, -1)]
        for i in 0..<5 {
            let v0 = -0.97 + Float(i) * 0.39, v1 = v0 + 0.39
            func r(_ v: Float) -> Float { sqrt(max(1 - v * v, 0)) }
            let lip = r(v0 + 0.03) + (i == 0 ? 0 : 0.055)
            plates += [Vec2(lip - 0.03, v0), Vec2(lip, v0 + 0.03), Vec2(r(v0 + 0.2) + 0.03, v0 + 0.2), Vec2(r(min(v1, 0.985)), v1), Vec2(r(min(v1, 0.985)), v1)]
        }
        plates.append(Vec2(0, 1))
        var k = b.mark
        b.lathe(plates, segments: 22, Paint(Pal.hex(0xC97A3C), .metal), .translation(hub) * .scale(half) * .rotX(.pi / 2))
        for i in k..<b.mark { let p = b.mesh.vertices[i].position; b.mesh.vertices[i].position.y = max(p.y, hub.y - 0.01) + 0.012 * Noise.value(p.xyz * 9) }
        b.recomputeNormals(from: k)
        b.ramp(from: k, Pal.hex(0x6E3A2A), Pal.hex(0xEDA458), 0.32, 0.74)
        b.blend(from: k, Pal.hex(0x4C9A8C)) { p, _ in smoothstep01(Noise.fbm(p * 7 + 3) * 3 - 0.25) * 0.7 }                 // verdigris
        k = b.mark
        b.ring(1, 0.07, segments: 26, sides: 5, flat: 0.55, Paint(Pal.brass, .metal), .translation(hub) * .scale(Vec3(half.x, half.x, half.z)))
        b.ramp(from: k, Pal.brassDark, Pal.brassLight, hub.y - 0.03, hub.y + 0.03)
        // Thorn rows sweeping backwards, tallest along the spine.
        var rng = SeededRandom(7)
        for (row, v) in [Float(-0.68), -0.32, 0.05, 0.42, 0.76].enumerated() {
            let n = [3, 4, 5, 4, 3][row]
            for i in 0..<n {
                let u = Float.pi * (Float(i) + 0.5) / Float(n), mid = sin(u), p = shell(u, v), out = (p - hub + Vec3(0, 0.05, -v * 0.3)).unit
                let l = (0.12 + 0.12 * mid * mid) * rng.range(0.9, 1.1), back = Vec3(0, 0.01, 0.08) * (0.7 + mid), root = p - out * 0.02
                b.spike(root, root + out * l + back, 0.055, bend: -back * 0.25, rings: 2, segments: 6, Paint(Pal.hex(0x7A2F86)), tip: Pal.hex(0xFFD9C2))
                b.ring(0.055, 0.018, segments: 6, sides: 3, Paint(Pal.brassDark, .metal), .translation(p) * .alignUp(out))
            }
        }
        // Tail nub.
        k = b.mark
        b.spike(Vec3(0, 0.29, 0.52), Vec3(0.02, 0.40, 0.72), 0.075, bend: Vec3(0, -0.03, 0.02), rings: 3, Paint(Pal.ink), tip: Pal.inkRim)
        b.occlude(0.16, strength: 0.6, shade: Pal.hex(0x4A3A68))
        return b
    }
    static func thornbackLeg() -> MeshBuilder {
        var b = MeshBuilder()
        b.limb([Vec3(0, 0, 0), Vec3(0, -0.13, 0.03), Vec3(0, -0.235, -0.005)], [0.085, 0.062, 0.07], steps: 3, segments: 8, Paint(Pal.ink))
        b.puff(Vec3(0.088, 0.06, 0.105), 3, Paint(Pal.ink), .translation(Vec3(0, -0.245, -0.025)))
        for i in 0..<b.mark where b.mesh.vertices[i].position.y < -0.3 { b.mesh.vertices[i].position.y = -0.3 }
        b.recomputeNormals()
        inkCoat(&b, from: 0, -0.28, 0.08)
        for x in [Float(-0.05), 0, 0.05] { b.spike(Vec3(x, -0.265, -0.10), Vec3(x * 1.15, -0.287, -0.155), 0.023, Paint(Pal.cream)) }
        return b
    }

    static func wispmothBody() -> MeshBuilder {
        var b = MeshBuilder()
        // Stolen paper lantern as the abdomen: warm glow through ribbed magenta paper.
        var k = b.mark
        b.lathe([Vec2(0, -0.27), Vec2(0.07, -0.265), Vec2(0.122, -0.225), Vec2(0.112, -0.21), Vec2(0.158, -0.17), Vec2(0.146, -0.155), Vec2(0.178, -0.115), Vec2(0.165, -0.10), Vec2(0.178, -0.06), Vec2(0.165, -0.045), Vec2(0.16, -0.01), Vec2(0.13, 0.03), Vec2(0, 0.04)],
                segments: 20, Paint(Pal.magenta, .glow, emissive: 1.5))
        b.blend(from: k, Pal.amberLight, emissive: 2.4) { p, _ in smoothstep01(1 - abs(p.y + 0.12) / 0.13) * 0.85 }
        b.blend(from: k, Pal.hex(0x8A1F5C), emissive: 0.5) { p, _ in let r = simd_length(p.xz); return [Float(0.112), 0.146, 0.165].contains { abs(r - $0) < 0.003 } ? 0.7 : 0 }
        b.ring(0.07, 0.016, segments: 14, sides: 6, Paint(Pal.brass, .metal), .translation(Vec3(0, -0.262, 0)))
        k = b.mark
        b.limb([Vec3(0, -0.27, 0), Vec3(0.012, -0.31, 0), Vec3(-0.008, -0.35, 0.01)], [0.012, 0.02, 0.004], steps: 4, segments: 6, Paint(Pal.magenta, .fabric))   // tassel
        // Fluffy ruff.
        k = b.mark
        for (ring, y) in [Float(0.02), 0.065].enumerated() { for i in 0..<11 {
            let a = (Float(i) + Float(ring) * 0.5) / 11 * 2 * .pi, d = Vec3(cos(a), 0, sin(a))
            b.spike(Vec3(0, y, 0) + d * 0.07, Vec3(0, y - 0.055 + Float(ring) * 0.02, 0) + d * (0.21 - Float(ring) * 0.025), 0.05, bend: Vec3(0, 0.022, 0), rings: 3, Paint(Pal.inkRim, .fabric))
        } }
        b.ramp(from: k, Pal.inkLight, Pal.hex(0xE9D3FF), -0.04, 0.11)
        // Head, big eyes, feathered antennae.
        k = b.mark
        let head = Vec3(0, 0.155, -0.035)
        b.puff(Vec3(0.125, 0.112, 0.115), 4, Paint(Pal.ink, .fabric), .translation(head))
        inkCoat(&b, from: k, 0.04, 0.30)
        for s in [Float(-1), 1] {
            gloamEye(&b, T.translation(head + Vec3(0.062 * s, 0.005, -0.088)) * .rotY(-0.5 * s), size: 0.052, side: s, slant: 0.3)
            let path = MeshBuilder.curve([head + Vec3(0.04 * s, 0.09, 0), head + Vec3(0.085 * s, 0.155, -0.02), head + Vec3(0.17 * s, 0.185, -0.055)], 7)
            b.limb(path, [0.011, 0.006], steps: 7, segments: 5, Paint(Pal.inkLight))
            for i in 2...7 { for u in [Float(-1), 1] {
                let d = Vec3(0.1 * s, u, -0.2).unit * (0.052 - 0.005 * Float(i))
                b.spike(path[i], path[i] + d, 0.009, rings: 1, segments: 4, Paint(Pal.hex(0xE9D3FF)))
            } }
        }
        b.occlude(0.09, strength: 0.5, shade: Pal.hex(0x5A4488))
        return b
    }
    /// Right wing, laid well back so a roll about Z reads as a flap while the markings still face the player.
    static func wispmothWing() -> MeshBuilder {
        var b = MeshBuilder()
        func wing(_ pts: [Vec2], _ eye: Vec2, _ r: Float, _ z: Float) {
            let k = b.mark, n = pts.count
            let loop = (0..<n * 2).map { i -> Vec2 in                          // closed Catmull-Rom outline
                let s = i / 2, t = Float(i % 2) / 2, a = pts[(s + n - 1) % n], b = pts[s], c = pts[(s + 1) % n], d = pts[(s + 2) % n]
                let l = (c - a) * t, q = (a * 2 - b * 5 + c * 4 - d) * (t * t), m = (b * 3 - a - c * 3 + d) * (t * t * t)
                return b + (l + q + m) * 0.5
            }
            for sg in [Float(1), -1] {                                          // concentric rings give the wing enough vertices to paint
                let base = UInt32(b.mark), c = eye
                b.mesh.vertices.append(MeshBuilder.vertex(Vec3(c.x, c.y, z + 0.010 * sg), Vec3(0, 0, sg), Paint(Pal.inkLight, .fabric)))
                for ring in 1...5 { for p in loop { let f = Float(ring) / 5, q = ring < 4 ? c + simd_normalize(p - c) * r * [0.32, 0.78, 1.25][ring - 1] : p + (c - p) * (ring == 4 ? 0.13 : 0); b.mesh.vertices.append(MeshBuilder.vertex(Vec3(q.x, q.y, z + sg * 0.010 * (1 - f * f)), Vec3(0, 0, sg), Paint(Pal.inkLight, .fabric))) } }
                let m = UInt32(loop.count)
                for i in 0..<m {
                    let j = (i + 1) % m
                    b.mesh.indices += sg > 0 ? [base, base + 1 + i, base + 1 + j] : [base, base + 1 + j, base + 1 + i]
                    for r in 0..<UInt32(4) { let a = base + 1 + r * m + i, e = base + 1 + r * m + j, c = a + m, d = e + m; b.mesh.indices += sg > 0 ? [a, c, d, a, d, e] : [a, d, c, a, e, d] }
                }
            }
            b.ramp(from: k, Pal.ink, Pal.hex(0x9A66E0), 0, 0.62, axis: 0)
            let rim = MeshBuilder.linear(Pal.hex(0xF3DDFF))
            for i in k..<b.mark where (i - k) % (loop.count * 5 + 1) > loop.count * 4 { b.mesh.vertices[i].color = Vec4(rim, 0) }
            b.blend(from: k, Pal.magenta, emissive: 0.7) { p, _ in simd_distance(Vec2(p.x, p.y), eye) < r ? 1 : 0 }
            b.blend(from: k, Pal.moonEye, emissive: 1.6) { p, _ in simd_distance(Vec2(p.x, p.y), eye) < r * 0.5 ? 1 : 0 }
            for i in k..<b.mark { let p = b.mesh.vertices[i].position; b.mesh.vertices[i].normal.w = clamp(p.x * 0.25, 0, 0.2) }
        }
        wing([Vec2(0.0, 0.0), Vec2(0.22, -0.02), Vec2(0.50, 0.02), Vec2(0.70, 0.14), Vec2(0.80, 0.34), Vec2(0.66, 0.40), Vec2(0.42, 0.34), Vec2(0.18, 0.19), Vec2(0.0, 0.06)], Vec2(0.55, 0.23), 0.075, 0)
        wing([Vec2(0.0, 0.02), Vec2(0.0, -0.05), Vec2(0.14, -0.20), Vec2(0.30, -0.34), Vec2(0.44, -0.33), Vec2(0.50, -0.20), Vec2(0.44, -0.04), Vec2(0.22, 0.03)], Vec2(0.34, -0.19), 0.055, 0.022)
        var out = MeshBuilder()
        out.add(b.mesh, .rotX(1.0))                                              // top edge leans back (+Z)
        return out
    }

    // MARK: The Snuffer

    /// A walking candle-snuffer. The bell is hollow and open below, so it can lift off the glowing core (`bossCore`) it guards.
    static func bossBody() -> MeshBuilder {
        var b = MeshBuilder()
        let shell: [Vec2] = [Vec2(1.70, 0.20), Vec2(1.66, 0.36), Vec2(1.55, 0.52), Vec2(1.45, 0.76), Vec2(1.38, 1.04), Vec2(1.32, 1.34), Vec2(1.27, 1.64), Vec2(1.21, 1.94), Vec2(1.14, 2.22), Vec2(1.05, 2.50), Vec2(0.94, 2.78), Vec2(0.80, 3.04), Vec2(0.63, 3.27), Vec2(0.42, 3.44), Vec2(0.20, 3.52), Vec2(0, 3.54)]
        func dent(_ p: Vec3) -> Vec3 { let m = 1 + 0.02 * cos(atan2(p.z, p.x) * 10) + 0.05 * Noise.value(p * 1.4 + 4); return Vec3(p.x * m, p.y, p.z * m) }
        /// Point on the dented bell: `a` radians round from the front, height `y`, pushed out by `lift`.
        func skin(_ a: Float, _ y: Float, _ lift: Float = 0) -> Vec3 {
            let i = max(shell.firstIndex { $0.y >= y } ?? 1, 1), p = shell[i - 1], q = shell[i], r = lerp(p.x, q.x, (y - p.y) / (q.y - p.y))
            return dent(Vec3(sin(a) * r, y, -cos(a) * r)) + Vec3(sin(a), 0, -cos(a)) * lift
        }
        // Hollow bell: dark throat up the inside, rolled rim, tarnished flanks.
        let throat = [Vec2(0, 2.95), Vec2(0.45, 2.85), Vec2(0.80, 2.45), Vec2(1.05, 1.9), Vec2(1.20, 1.2), Vec2(1.34, 0.6), Vec2(1.46, 0.28), Vec2(1.55, 0.12), Vec2(1.65, 0.11)]
        var k = b.mark
        b.lathe(throat + shell, segments: 40, Paint(Pal.brass, .metal))
        b.warp(from: k, dent)
        b.ramp(from: k, Pal.hex(0x5A3320), Pal.hex(0xD08F38), 0.2, 3.1)
        b.blend(from: k, Pal.brassLight) { p, _ in p.y < 0.40 ? 0.5 : 0 }
        b.blend(from: k, Pal.hex(0x3F8A82)) { p, _ in smoothstep01(Noise.fbm(p * 1.7 + 11) * 3 - 0.1) * 0.8 }
        for i in k..<k + (throat.count - 2) * 41 {                                   // ink-lit inside
            let p = b.mesh.vertices[i].position.xyz, swirl = smoothstep01(0.5 + 1.6 * Noise.value(Vec3(p.x, p.y * 0.6, p.z) * 2.1))
            b.mesh.vertices[i].position.w = Float(Surface.glow.rawValue)
            b.mesh.vertices[i].color = Vec4(lerp(MeshBuilder.linear(Pal.inkDark), MeshBuilder.linear(Pal.hex(0x8A3AC8)), swirl * 0.8), 0.35)
        }
        // Ink dripping from under the rim.
        k = b.mark
        for i in 0..<14 {
            let a = Float(i) / 14 * 2 * .pi, long = 0.24 + 0.20 * Noise.hash(Int32(i), 8, 3), p = Vec3(cos(a) * 1.44, 0.34, sin(a) * 1.44)
            b.limb([p, p + Vec3(cos(a) * 0.06, -long * 0.6, sin(a) * 0.06), p + Vec3(cos(a) * 0.03, -long + 0.02, sin(a) * 0.03)], [0.20, 0.13, 0.07], steps: 3, segments: 7, Paint(Pal.ink))
        }
        inkCoat(&b, from: k, -0.1, 0.55)
        // Forged bands with rivets.
        for (y, r) in [(Float(0.74), Float(1.47)), (2.34, 1.12)] {
            k = b.mark
            b.ring(r, 0.08, segments: 40, sides: 5, Paint(Pal.brassDark, .metal), .translation(Vec3(0, y, 0)))
            b.warp(from: k, dent)
            b.ramp(from: k, Pal.brassDark, Pal.brass, y - 0.06, y + 0.08)
        }
        for i in 0..<14 { b.puff(Vec3(repeating: 0.075), 1, Paint(Pal.brassLight, .metal), .translation(skin(Float(i) / 14 * 2 * .pi, 0.74, 0.085))) }
        // Grin: a split in the brass with stolen light leaking through crooked teeth.
        let n = 14
        func lip(_ i: Int, _ upper: Bool) -> Vec3 {
            let u = Float(i) / Float(n) * 2 - 1, open = 0.27 * powf(1 - u * u, 0.55)
            return skin(u * 0.72, 1.44 + 0.30 * u * u + (upper ? open * 0.55 : -open), 0.03)
        }
        var gap = MeshData()
        for i in 0...n { for up in [false, true] {
            let p = lip(i, up); var v = MeshBuilder.vertex(p, Vec3(p.x, 0, p.z), Paint(up ? Pal.hex(0xFF4E8A) : Pal.hex(0xFFB03A), .glow, emissive: up ? 0.9 : 2.2)); v.normal.w = 0; gap.vertices.append(v)
        } }
        for i in 0..<UInt32(n) { let a = i * 2; gap.indices += [a, a + 1, a + 3, a, a + 3, a + 2] }
        b.add(gap)
        for up in [false, true] {
            k = b.mark
            b.limb((0...n).map { lip($0, up) }, [0.045, 0.085, 0.045], steps: n, segments: 6, Paint(Pal.brassDark, .metal))
            b.ramp(from: k, Pal.brassDark, Pal.brass, 1.1, 1.8)
            for i in stride(from: up ? 2 : 3, to: n - 1, by: 2) {
                let p = lip(i, up), out = Vec3(p.x, 0, p.z).unit, l = (up ? 0.24 : 0.20) * (0.8 + 0.5 * Noise.hash(Int32(i), up ? 1 : 2, 7)) * (abs(i - n / 2) > 4 ? 0.6 : 1)
                b.spike(p + out * 0.02, p + Vec3(0, up ? -l : l, 0) + out * 0.07, 0.085, Paint(Pal.hex(0xD9B98A)), tip: Pal.cream)
            }
        }
        // Eyes: burning slots under a heavy brow.
        for s in [Float(-1), 1] {
            let t = T.translation(skin(0.44 * s, 2.72, -0.02)) * .rotY(-0.42 * s) * .rotX(0.42) * .rotZ(0.34 * s)
            k = b.mark
            b.puff(Vec3(0.29, 0.19, 0.12), 4, Paint(Pal.moonEye, .glow, emissive: 2.8), t)
            let c = t.position
            b.blend(from: k, Pal.hex(0xFF7A24)) { p, _ in smoothstep01((simd_length((p - c) / Vec3(0.27, 0.19, 0.27)) - 0.6) / 0.4) }
            b.puff(Vec3(0.05, 0.135, 0.035), 2, Paint(Pal.inkDark), t * .translation(Vec3(-0.03 * s, -0.01, -0.105)))
            k = b.mark
            b.limb([Vec3(-0.36, 0.11, -0.02), Vec3(0, 0.21, -0.12), Vec3(0.36, 0.11, -0.02)], [0.055, 0.11, 0.055], steps: 5, segments: 7, Paint(Pal.brassDark, .metal), t)
            b.ramp(from: k, Pal.brassDark, Pal.brass, 2.65, 3.1)
        }
        // Handle: collar, finial neck and a bent carrying ring.
        k = b.mark
        b.lathe([Vec2(0, 3.42), Vec2(0.34, 3.46), Vec2(0.36, 3.56), Vec2(0.22, 3.62), Vec2(0.16, 3.72), Vec2(0.20, 3.80), Vec2(0.12, 3.88), Vec2(0, 3.90)], segments: 16, Paint(Pal.brass, .metal))
        b.ring(0.27, 0.075, segments: 22, sides: 7, Paint(Pal.brass, .metal), .translation(Vec3(0.02, 4.155, 0)) * .rotZ(-0.18) * .rotX(.pi / 2))
        b.ramp(from: k, Pal.brassDark, Pal.brassLight, 3.4, 4.5)
        // Trophies: snuffed candle stubs melted onto the shoulders and back.
        for (a, y, h) in [(Float(1.35), Float(2.92), Float(0.40)), (-1.45, 2.98, 0.52), (2.45, 2.86, 0.36), (3.35, 3.05, 0.50), (-2.35, 2.70, 0.40)] {
            let p = skin(a, y, -0.09), lean = T.rotY(-a) * .rotX(-0.22), t = T.translation(p) * lean
            k = b.mark
            b.lathe([Vec2(0, -0.10), Vec2(0.20, -0.10), Vec2(0.19, -0.02), Vec2(0.135, 0.05), Vec2(0.12, h * 0.7), Vec2(0.13, h), Vec2(0.09, h + 0.02), Vec2(0.06, h - 0.02), Vec2(0, h - 0.03)], segments: 9, Paint(Pal.cream), t)
            for j in 0..<2 { let g = a + (Float(j) - 0.5) * 0.34; b.limb([skin(g, y - 0.02, 0), skin(g, y - 0.30 - 0.14 * Float(j), 0.01)], [0.055, 0.07], steps: 1, segments: 5, Paint(Pal.cream)) }
            b.ramp(from: k, Pal.hex(0xC98F6A), Pal.cream, y - 0.45, y + h)
            b.spike(Vec3(0, h - 0.05, 0), Vec3(0.03, h + 0.11, 0), 0.022, segments: 5, Paint(Pal.inkDark), t)
        }
        moonlit(&b)
        b.occlude(0.4, strength: 0.6, shade: Pal.hex(0x4A3558))
        return b
    }

    /// Metal has no colour of its own and turns black under a night sky. Frost lies on the shoulders, verdigris on the flanks, and the brass keeps a trace of its own light.
    private static func moonlit(_ b: inout MeshBuilder) {
        let pale = MeshBuilder.linear(Pal.hex(0xE2BE86)), rust = MeshBuilder.linear(Pal.hex(0x5E9A90)), frost = MeshBuilder.linear(Pal.hex(0xCBDCE4))
        for i in b.mesh.vertices.indices where b.mesh.vertices[i].position.w == Float(Surface.metal.rawValue) {
            let v = b.mesh.vertices[i], p = v.position.xyz, dull = smoothstep01(Noise.fbm(p * 1.7 + 11) * 3 - 0.1), cold = smoothstep01((v.normal.y - 0.42) / 0.4 + Noise.value(p * 2.2) * 0.5 - 0.15) * smoothstep01((p.y - 2.2) / 0.8)
            var c = lerp(v.color.xyz, pale, 0.34); c = lerp(c, rust, dull * 0.55); c = lerp(c, frost, cold * 0.7)
            b.mesh.vertices[i].color = Vec4(c, max(v.color.w, lerp(0.11, 0.17, max(dull, cold))))
        }
    }

    static func bossHand() -> MeshBuilder {
        var b = MeshBuilder()
        b.blob(Vec3(-0.85, -0.42, -0.90), Vec3(0.85, 0.42, 0.72), cell: 0.115, Paint(Pal.ink)) { p in
            var d = Sdf.ball(p, Vec3(0, 0.02, 0.10), Vec3(0.46, 0.25, 0.42))
            for (i, x) in [Float(-0.29), 0, 0.29].enumerated() {
                let l: Float = [0.64, 0.74, 0.62][i], knuckle = Vec3(x, 0.09, -0.24), mid = Vec3(x * 1.22, 0.10, -0.24 - (l - 0.24) * 0.55), tip = Vec3(x * 1.32, -0.05, -l)
                d = Sdf.join(d, min(Sdf.capsule(p, knuckle, mid, 0.135, 0.125), Sdf.capsule(p, mid, tip, 0.125, 0.085)), 0.09)
            }
            d = Sdf.join(d, Sdf.capsule(p, Vec3(-0.36, 0, 0.08), Vec3(-0.68, -0.06, -0.20), 0.14, 0.09), 0.12)
            return Sdf.join(d, Sdf.capsule(p, Vec3(0, 0, 0.35), Vec3(0, 0, 0.56), 0.24, 0.20), 0.14)
        }
        inkCoat(&b, from: 0, -0.3, 0.42)
        for (x, z) in [(Float(-0.383), Float(-0.67)), (0, -0.77), (0.383, -0.65), (-0.70, -0.24)] {        // blunt claws
            b.spike(Vec3(x, -0.045, z + 0.03), Vec3(x * 1.03, -0.13, z - 0.12), 0.07, bend: Vec3(0, 0.015, 0), Paint(Pal.hex(0xD9B98A)), tip: Pal.cream)
        }
        let cuff = T.translation(Vec3(0, 0, 0.55)) * .rotX(.pi / 2)
        let k = b.mark
        b.lathe([Vec2(0.20, -0.10), Vec2(0.29, -0.13), Vec2(0.335, -0.10), Vec2(0.30, -0.05), Vec2(0.30, 0.05), Vec2(0.335, 0.10), Vec2(0.29, 0.13), Vec2(0.20, 0.12), Vec2(0, 0.06)], segments: 20, Paint(Pal.brass, .metal), cuff)
        b.ramp(from: k, Pal.brassDark, Pal.brassLight, -0.34, 0.34); moonlit(&b)
        b.occlude(0.22, strength: 0.5, shade: Pal.hex(0x4A3A78))
        return b
    }
    static func bossCore() -> MeshBuilder {
        var b = MeshBuilder()
        b.puff(Vec3(repeating: 0.6), 8, Paint(Pal.hex(0xFFB347), .glow, emissive: 3)) { d in 1 + 0.05 * Noise.fbm(d * 2.5) }
        b.blend(from: 0, Pal.hex(0xFF3D7F), emissive: 1.8) { p, _ in smoothstep01(0.45 + 2.2 * Noise.fbm(p * 2.4 + 3)) }
        b.blend(from: 0, Pal.hex(0xFFF3C4), emissive: 4.5) { p, _ in smoothstep01(Noise.fbm(p * 2.8 + 21) * 3.2 - 0.3) }
        // A thorny ink cage straining to hold the stolen light.
        for i in 0..<3 {
            let k = b.mark
            b.ring(0.625, 0.042, segments: 22, sides: 5, Paint(Pal.ink), T.rotY(Float(i) * .pi / 3) * .rotX(.pi / 2 + 0.25))
            inkCoat(&b, from: k, -0.7, 0.7)
        }
        for i in 0..<10 {
            let y = 1 - 2 * (Float(i) + 0.5) / 10, a = Float(i) * 2.39996, r = sqrt(1 - y * y), d = Vec3(cos(a) * r, y, sin(a) * r)
            b.spike(d * 0.56, d * 0.705, 0.055, Paint(Pal.ink), tip: Pal.inkRim)
        }
        return b
    }

    // MARK: Later Gloams

    static func lidlingBody() -> MeshBuilder {
        var b = MeshBuilder()
        func body(_ p: Vec3) -> Float {
            var d = Sdf.join(Sdf.ball(p, Vec3(0, 0.36, 0.02), Vec3(0.27, 0.30, 0.25)), Sdf.ball(p, Vec3(0, 0.68, 0), Vec3(0.24, 0.22, 0.22)), 0.12)
            for s in [Float(-1), 1] { d = Sdf.join(d, Sdf.capsule(p, Vec3(0.2 * s, 0.46, -0.04), Vec3(0.24 * s, 0.42, -0.30), 0.075, 0.07), 0.07) }        // both arms forward, holding on
            return Sdf.join(d, Sdf.capsule(p, Vec3(0, 0.86, 0), Vec3(0.09, 1.0, 0.07), 0.07, 0.02), 0.07)                                                  // one lick of hair
        }
        b.blob(Vec3(-0.42, 0.03, -0.44), Vec3(0.42, 1.08, 0.36), cell: 0.052, Paint(Pal.ink), sdf: body)
        inkCoat(&b, from: 0, 0.05, 0.95)
        for s in [Float(-1), 1] { gloamEye(&b, Sdf.pin(Vec3(0.105 * s, 0.70, -0.8), Vec3(0, 0, 1), body) * .translation(Vec3(0, 0, 0.012)), size: 0.082, side: s, slant: -0.42) }       // worried, not angry
        b.limb([-1, -0.5, 0, 0.5, 1].map { x in Sdf.pin(Vec3(x * 0.055, 0.575 - x * x * 0.012, -0.8), Vec3(0, 0, 1), body).position }, [0.012, 0.016, 0.012], steps: 5, segments: 6, Paint(Pal.hex(0xFFB23F), .glow, emissive: 1.2))
        // Tea towel knotted round the neck like a cape.
        let k = b.mark
        b.limb([Vec3(0.17, 0.53, -0.12), Vec3(0.24, 0.52, 0.06), Vec3(0, 0.50, 0.25), Vec3(-0.24, 0.52, 0.06), Vec3(-0.17, 0.53, -0.12), Vec3(0, 0.51, -0.24), Vec3(0.17, 0.53, -0.12)], [0.055], steps: 18, segments: 7, Paint(Pal.cream, .fabric))
        for (x, l) in [(Float(-0.1), Float(0.34)), (0.1, 0.30)] { b.blade(l, [0.05, 0.1, 0.12, 0.09], curl: 0.5, Paint(Pal.cream, .fabric, sway: 0.05), .translation(Vec3(x, 0.5, 0.24)) * .rotX(.pi - 0.5)) }
        b.blend(from: k, Pal.coral) { p, _ in sin((p.x + p.y * 0.4) * 60) > 0.35 ? 0.85 : 0 }
        b.occlude(0.15, strength: 0.55, shade: Pal.hex(0x4A3A78))
        return b
    }
    static func lidlingLid() -> MeshBuilder {
        var b = MeshBuilder()
        let face = T.rotX(-.pi / 2)                                                   // lathe axis +Y becomes -Z
        var k = b.mark
        b.lathe([Vec2(0, -0.02), Vec2(0.40, -0.06), Vec2(0.455, -0.055), Vec2(0.465, -0.02), Vec2(0.44, 0.0), Vec2(0.40, 0.0), Vec2(0.375, 0.03), Vec2(0.28, 0.07), Vec2(0.14, 0.095), Vec2(0, 0.10)], segments: 28, Paint(Pal.hex(0xD98048), .metal), face)
        b.warp(from: k) { p in Vec3(p.x, p.y, p.z + 0.018 * Noise.value(p * 7)) }                                                    // well used
        b.ramp(from: k, Pal.hex(0x8A4428), Pal.hex(0xF7B070), -0.42, 0.42)
        b.blend(from: k, Pal.hex(0x3E1E18)) { p, _ in let r = simd_length(Vec2(p.x, p.y)); return abs(r - 0.38) < 0.016 || abs(r - 0.2) < 0.008 ? 0.6 : 0 }
        b.blend(from: k, Pal.hex(0x4C9A8C)) { p, _ in smoothstep01(Noise.fbm(p * 6 + 9) * 3 - 0.5) * 0.6 }
        k = b.mark
        b.lathe([Vec2(0, 0.08), Vec2(0.05, 0.09), Vec2(0.035, 0.13), Vec2(0.075, 0.17), Vec2(0.07, 0.21), Vec2(0, 0.225)], segments: 14, Paint(Pal.woodDark), face)
        b.ramp(from: k, Pal.woodDark, Pal.wood, -0.08, 0.08)
        for i in 0..<8 { let a = Float(i) / 8 * 2 * .pi; b.puff(Vec3(repeating: 0.02), 1, Paint(Pal.brassLight, .metal), .translation(Vec3(cos(a) * 0.425, sin(a) * 0.425, -0.012))) }
        return b
    }

    static func drizzleBody() -> MeshBuilder {
        var b = MeshBuilder()
        func body(_ p: Vec3) -> Float {
            var d = Sdf.join(Sdf.ball(p, Vec3(0, 0.14, 0), Vec3(0.27, 0.25, 0.25)), Sdf.capsule(p, Vec3(0, -0.02, 0.02), Vec3(0.02, -0.36, 0.08), 0.17, 0.05), 0.12)
            for i in 0..<4 { let x = Float(i) * 0.12 - 0.18; d = Sdf.join(d, Sdf.capsule(p, Vec3(x, -0.05, 0.05), Vec3(x * 1.35, -0.26 - 0.06 * Float(i % 2), 0.1), 0.06, 0.02), 0.05) }
            return Sdf.join(d, Sdf.capsule(p, Vec3(0.2, 0.08, -0.08), Vec3(0.14, 0.2, -0.24), 0.05, 0.05), 0.06)          // the hand on the handle
        }
        b.blob(Vec3(-0.36, -0.5, -0.36), Vec3(0.36, 0.46, 0.36), cell: 0.048, Paint(Pal.ink), sdf: body)
        b.ramp(from: 0, Pal.hex(0x17305E), Pal.hex(0x6E6BD8), -0.42, 0.38)
        b.blend(from: 0, Pal.hex(0xB5C6FF)) { _, n in 0.45 * smoothstep01((n.y - 0.3) / 0.7) }
        for s in [Float(-1), 1] { gloamEye(&b, Sdf.pin(Vec3(0.1 * s, 0.15, -0.8), Vec3(0, 0, 1), body) * .translation(Vec3(0, 0, 0.01)), size: 0.072, side: s, slant: -0.3) }
        b.limb([-1, 0, 1].map { x in Sdf.pin(Vec3(x * 0.05, 0.02 - x * x * 0.02, -0.8), Vec3(0, 0, 1), body).position }, [0.012], steps: 4, segments: 6, Paint(Pal.hex(0x9FD8FF), .glow, emissive: 1.1))
        for i in 0..<5 { let a = Float(i) * 1.26; b.bead(0.028, long: 1.7, Paint(Pal.hex(0x8FB8FF), .glow, emissive: 0.9), .translation(Vec3(cos(a) * 0.2, -0.42 - 0.05 * Float(i % 3), sin(a) * 0.14 + 0.06))) }
        b.limb([Vec3(0.12, 0.05, -0.24), Vec3(0.16, 0.0, -0.24), Vec3(0.19, 0.06, -0.24), Vec3(0.17, 0.3, -0.2), Vec3(0.1, 0.72, 0.02)], [0.02, 0.018], steps: 12, segments: 7, Paint(Pal.woodLight))
        b.occlude(0.12, strength: 0.5, shade: Pal.hex(0x3A4A88))
        return b
    }
    static func drizzleParasol() -> MeshBuilder {
        var b = MeshBuilder()
        let n = 10, k = b.mark
        func at(_ i: Int, _ f: Float, _ lift: Float) -> Vec3 {                          // sagging paper between the ribs
            let a = Float(i) / 2 / Float(n) * 2 * .pi, sag: Float = i % 2 == 1 ? 1 : 0, r = f * (0.75 - sag * 0.05 * f)
            return Vec3(cos(a) * r, 0.05 - 0.34 * f * f - sag * 0.03 * f + lift, sin(a) * r)
        }
        for sg in [Float(1), -1] {
            let base = UInt32(b.mark), rings = 5, m = UInt32(n * 2)
            for j in 0...rings { for i in 0..<n * 2 { b.mesh.vertices.append(MeshBuilder.vertex(at(i, Float(j) / Float(rings), sg > 0 ? 0.008 : 0), Vec3(0, sg, 0), Paint(sg > 0 ? Pal.coral : Pal.coralDark, .fabric))) } }
            for j in 0..<UInt32(rings) { for i in 0..<m {
                if j == 4, i == 5 || i == 6 || i == 13 { continue }                     // torn edge
                let a = base + j * m + i, c = base + j * m + (i + 1) % m
                b.mesh.indices += sg > 0 ? [a, c + m, a + m, a, c, c + m] : [a, a + m, c + m, a, c + m, c]
            } }
        }
        b.recomputeNormals(from: k)
        b.blend(from: k, Pal.cream) { p, _ in let r = simd_length(p.xz); return abs(r - 0.52) < 0.09 || r < 0.17 ? 0.85 : 0 }
        b.blend(from: k, Pal.hex(0x7A2A3A)) { p, _ in smoothstep01(Noise.fbm(p * 6 + 2) * 2.4 - 0.35) * 0.5 }
        for i in 0..<n { let r = (0...3).map { at(i * 2, Float($0) / 3, -0.012) }; b.limb(r, [0.014, 0.009], steps: 3, segments: 5, Paint(Pal.woodDark)); b.bead(0.018, Paint(Pal.brass, .metal), .translation(r[3])) }
        b.lathe([Vec2(0.05, 0.03), Vec2(0.045, 0.08), Vec2(0.018, 0.1), Vec2(0, 0.17)], segments: 8, Paint(Pal.brass, .metal))
        return b
    }

    static func stovegutBody() -> MeshBuilder {
        var b = MeshBuilder()
        // Ink bulging out of a fat little iron stove it has crawled into.
        func ink(_ p: Vec3) -> Float {
            var d = Sdf.join(Sdf.ball(p, Vec3(0, 1.28, 0.02), Vec3(0.50, 0.36, 0.44)), Sdf.ball(p, Vec3(0, 0.98, 0), Vec3(0.62, 0.24, 0.58)), 0.18)
            for s in [Float(-1), 1] {
                d = Sdf.join(d, Sdf.capsule(p, Vec3(0.5 * s, 1.08, 0), Vec3(0.88 * s, 0.86, -0.1), 0.2, 0.15), 0.14)
                d = min(d, Sdf.join(Sdf.capsule(p, Vec3(0.32 * s, 0.24, 0), Vec3(0.34 * s, 0.1, -0.04), 0.17, 0.2), Sdf.ball(p, Vec3(0.35 * s, 0.08, -0.12), Vec3(0.2, 0.1, 0.24)), 0.08))
            }
            return max(d, -p.y)
        }
        b.blob(Vec3(-1.1, -0.05, -0.72), Vec3(1.1, 1.78, 0.72), cell: 0.085, Paint(Pal.ink), sdf: ink)
        inkCoat(&b, from: 0, 0.0, 1.6)
        var k = b.mark
        let hull: [Vec2] = [Vec2(0, 0.2), Vec2(0.42, 0.2), Vec2(0.5, 0.26), Vec2(0.62, 0.42), Vec2(0.68, 0.62), Vec2(0.66, 0.82), Vec2(0.58, 0.96), Vec2(0.63, 0.99), Vec2(0.64, 1.05), Vec2(0.58, 1.07), Vec2(0.52, 1.0), Vec2(0, 0.96)]
        b.lathe(hull, segments: 30, Paint(Pal.iron, .metal))
        b.ramp(from: k, Pal.hex(0x2B2A38), Pal.hex(0x6E7488), 0.2, 1.05)
        b.blend(from: k, Pal.hex(0xA8583A)) { p, _ in smoothstep01(Noise.fbm(p * 4 + 5) * 3 - 0.6) * 0.75 }                                 // rust
        b.blend(from: k, Pal.hex(0xFF6A24), emissive: 0.7) { p, _ in smoothstep01((-p.z - 0.56) / 0.1) * smoothstep01(1 - abs(p.y - 0.62) / 0.26) * smoothstep01(1 - abs(p.x) / 0.36) }      // hot round the grate
        k = b.mark
        for y in [Float(0.36), 0.86] { let r: Float = y < 0.5 ? 0.595 : 0.655; b.ring(r, 0.03, segments: 30, sides: 5, Paint(Pal.brass, .metal), .translation(Vec3(0, y, 0))) }
        b.ramp(from: k, Pal.brassDark, Pal.brassLight, 0.3, 0.9)
        // Grate: a grin of bars with a fire behind them.
        let front = T.translation(Vec3(0, 0.62, -0.655))
        b.slab((0..<18).map { i in let a = Float(i) / 18 * 2 * .pi; return Vec2(cos(a) * 0.27, sin(a) * 0.17) }, depth: 0.05, bevel: 0.01, dome: 0.02, Paint(Pal.hex(0xFFA83A), .glow, emissive: 3), front)
        b.ring(0.28, 0.045, segments: 22, sides: 6, Paint(Pal.hex(0x3A3A48), .metal), front * .translation(Vec3(0, 0, -0.03)) * .scale(Vec3(1, 0.64, 1)) * .rotX(.pi / 2))
        for i in -2...2 { let x = Float(i) * 0.09, h = 0.17 * sqrt(1 - x * x / 0.08); b.limb([Vec3(x, -h, -0.05), Vec3(x * 1.1, 0, -0.085), Vec3(x, h, -0.05)], [0.02], steps: 4, segments: 6, Paint(Pal.hex(0x3A3A48), .metal), front) }
        for s in [Float(-1), 1] { gloamEye(&b, Sdf.pin(Vec3(0.17 * s, 1.36, -1.2), Vec3(0, 0, 1), ink) * .translation(Vec3(0, 0, 0.012)), size: 0.105, side: s, slant: 0.5) }
        // Stovepipe hat, bent and puffing.
        k = b.mark
        b.limb([Vec3(0.12, 1.52, 0.05), Vec3(0.17, 1.72, 0.07), Vec3(0.30, 1.86, 0.08), Vec3(0.33, 2.02, 0.08)], [0.13, 0.12, 0.125, 0.12], steps: 9, segments: 14, Paint(Pal.iron, .metal))
        b.ring(0.135, 0.028, segments: 16, sides: 5, Paint(Pal.brassDark, .metal), .translation(Vec3(0.33, 2.0, 0.08)))
        b.ring(0.15, 0.03, segments: 16, sides: 5, Paint(Pal.brassDark, .metal), .translation(Vec3(0.12, 1.57, 0.05)) * .rotZ(-0.2))
        b.ramp(from: k, Pal.hex(0x2B2A38), Pal.hex(0x7C829A), 1.5, 2.05)
        for (s, y) in [(Float(-1), Float(0.62)), (1, 0.62)] { b.ring(0.07, 0.022, segments: 12, sides: 5, Paint(Pal.brass, .metal), .translation(Vec3(0.69 * s, y, 0)) * .rotX(.pi / 2)) }
        b.occlude(0.25, strength: 0.6, shade: Pal.hex(0x3E3260))
        return b
    }
    static func stovegutFist() -> MeshBuilder {
        var b = MeshBuilder()
        b.blob(Vec3(-0.42, -0.36, -0.42), Vec3(0.42, 0.36, 0.46), cell: 0.062, Paint(Pal.cream, .fabric)) { p in
            var d = Sdf.ball(p, Vec3(0, 0, -0.05), Vec3(0.30, 0.24, 0.31))
            d = Sdf.join(d, Sdf.capsule(p, Vec3(-0.2, 0.06, 0.05), Vec3(-0.31, 0.14, -0.17), 0.09, 0.08), 0.07)
            return Sdf.join(d, Sdf.capsule(p, Vec3(0, 0, 0.12), Vec3(0, 0, 0.36), 0.2, 0.23), 0.08)
        }
        b.ramp(from: 0, Pal.hex(0xB8543E), Pal.hex(0xF0906A), -0.25, 0.25)
        b.blend(from: 0, Pal.cream) { p, _ in p.z > 0.26 || (abs(sin(p.x * 18)) < 0.16 && p.z < 0.26) || (abs(sin(p.z * 18)) < 0.16 && p.z < 0.26) ? 0.75 : 0 }      // quilting and cuff
        b.blend(from: 0, Pal.hex(0x3A2430)) { p, _ in smoothstep01(Noise.fbm(p * 5 + 1) * 3 - 0.7) * 0.7 }                       // scorches
        b.occlude(0.12, strength: 0.4, shade: Pal.hex(0x5A3448))
        return b
    }

    // MARK: Gate guardians

    /// The Hedgeward: a topiary bear nobody has trimmed for years. Its chest is a hollow in the leaves, with room for `guardianHeart`.
    static func hedgeBody() -> MeshBuilder {
        var b = MeshBuilder()
        func body(_ p: Vec3) -> Float {
            var d = Sdf.join(Sdf.ball(p, Vec3(0, 1.15, 0.1), Vec3(1.35, 1.15, 1.1)), Sdf.ball(p, Vec3(0, 2.15, -0.05), Vec3(1.15, 0.75, 0.85)), 0.4)
            d = Sdf.join(d, Sdf.ball(p, Vec3(0, 2.85, -0.42), Vec3(0.66, 0.56, 0.6)), 0.22)
            d = Sdf.join(d, Sdf.ball(p, Vec3(0, 2.70, -0.92), Vec3(0.32, 0.24, 0.26)), 0.14)
            for s in [Float(-1), 1] {
                d = Sdf.join(d, Sdf.ball(p, Vec3(0.5 * s, 3.33, -0.3), Vec3(0.22, 0.24, 0.13)), 0.1)
                d = Sdf.join(d, Sdf.ball(p, Vec3(0.75 * s, 0.3, -0.35), Vec3(0.5, 0.4, 0.7)), 0.2)
            }
            d = Sdf.cut(d, Sdf.ball(p, Vec3(0, 1.4, -1.0), Vec3(0.5, 0.52, 0.5)), 0.12)
            return max(d + 0.055 * Noise.fbm(p * 2.6 + 3), -p.y)
        }
        b.blob(Vec3(-1.75, -0.1, -1.45), Vec3(1.75, 3.75, 1.4), cell: 0.17, Paint(Pal.leafDark, .foliage), sdf: body)
        b.ramp(from: 0, Pal.hex(0x1F4A34), Pal.hex(0x5E9C44), 0.1, 3.3)
        b.blend(from: 0, Pal.hex(0x3A2418)) { p, _ in smoothstep01(1.25 - simd_length((p - Vec3(0, 1.4, -0.98)) / Vec3(0.54, 0.56, 0.54))) }     // twiggy hollow
        // Leaves: thousands would be nicer, some hundreds read well when they follow the light.
        var rng = SeededRandom(41)
        var placed = 0
        while placed < 620 {
            let d = Vec3(rng.range(-1, 1), rng.range(-0.9, 1), rng.range(-1, 1)), centre = Vec3(0, rng.range(0.4, 3.0), rng.range(-0.5, 0.1))
            guard d.length > 0.2 else { continue }
            let t = Sdf.pin(centre + d.unit * 2.4, -d.unit, body), p = t.position
            guard simd_length((p - Vec3(0, 1.4, -1.0)) / Vec3(0.6, 0.62, 0.7)) > 1, p.y > 0.12, abs(body(p)) < 0.1 else { continue }
            guard !(p.z < -0.85 && p.y > 2.4) else { placed += 1; continue }                       // the muzzle stays clipped
            let lit = smoothstep01(0.5 + d.unit.y * 0.5) * rng.range(0.6, 1.15), c = lerp(Pal.hex(0x2F6A38), Pal.hex(0x9CCB52), clamp(lit, 0, 1))
            b.blade(rng.range(0.2, 0.32), [0.02, 0.085, 0.07, 0], curl: 0.7, Paint(c, .foliage, sway: 0.08), tip: Pal.leafLight, .translation(p) * .alignUp((d.unit + Vec3(rng.range(-0.5, 0.5), 0.35, rng.range(-0.5, 0.5))).unit) * .rotY(rng.range(0, 6.28)))
            placed += 1
        }
        // Trunk-coloured face: clipped muzzle, knot nose, lantern eyes under leafy brows.
        b.puff(Vec3(0.12, 0.085, 0.08), 3, Paint(Pal.woodDark), .translation(Vec3(0, 2.82, -1.17)))
        for s in [Float(-1), 1] {
            let t = Sdf.pin(Vec3(0.27 * s, 2.98, -2), Vec3(0, 0, 1), body)
            let k = b.mark
            b.puff(Vec3(0.105, 0.115, 0.06), 4, Paint(Pal.amber, .glow, emissive: 2.8), t * .translation(Vec3(0, 0, -0.02)))
            b.blend(from: k, Pal.hex(0xFFF0B0), emissive: 3.6) { p, _ in smoothstep01(1 - simd_length(p - t.position) / 0.1) }
            b.limb([Vec3(-0.2, 0.1 + 0.05 * s, -0.08), Vec3(0, 0.17, -0.13), Vec3(0.2, 0.1 - 0.05 * s, -0.08)], [0.05, 0.08, 0.05], steps: 4, segments: 7, Paint(Pal.wood), t)
        }
        b.limb([Vec3(-0.17, 2.60, -1.10), Vec3(0, 2.54, -1.17), Vec3(0.17, 2.60, -1.10)], [0.022, 0.035, 0.022], steps: 5, segments: 6, Paint(Pal.woodDark))
        // Branches framing the hollow, and flowers it never lost.
        for i in 0..<7 { let a = Float(i) / 7 * 2 * .pi + 0.2, q = Vec3(cos(a) * 0.56, 1.4 + sin(a) * 0.58, -1.05 + abs(cos(a)) * 0.12); b.limb([q, q + Vec3(cos(a + 1.2) * 0.3, sin(a + 1.2) * 0.3, -0.07), q + Vec3(cos(a + 1.7) * 0.55, sin(a + 1.7) * 0.55, 0.05)], [0.07, 0.055, 0.03], steps: 5, segments: 7, Paint(Pal.wood)) }
        for (p, c) in [(Vec3(0.95, 2.62, -0.35), Pal.coral), (Vec3(-0.8, 2.85, 0.1), Pal.cream), (Vec3(-1.15, 1.75, -0.65), Pal.hex(0xFF8FB8)), (Vec3(1.25, 1.35, -0.5), Pal.cream), (Vec3(0.42, 3.42, -0.55), Pal.hex(0xFF8FB8))] {
            let d = (p - Vec3(0, 1.8, 0)).unit, t = Sdf.pin(p + d * 1.2, -d, body).position
            for i in 0..<6 { b.blade(0.17, [0.02, 0.06, 0.06, 0.01], curl: 0.5, Paint(c, .foliage), .translation(t + d * 0.06) * .alignUp(d) * .rotY(Float(i) * 1.047) * .rotX(1.0)) }
            b.puff(Vec3(repeating: 0.045), 2, Paint(Pal.amber), .translation(t + d * 0.1))
        }
        b.occlude(0.45, strength: 0.7, shade: Pal.hex(0x1E3A3A))
        return b
    }
    static func hedgeArm() -> MeshBuilder {
        var b = MeshBuilder()
        func arm(_ p: Vec3) -> Float {
            let d = Sdf.join(Sdf.capsule(p, Vec3(0, 0, 0), Vec3(0.12, -0.9, -0.15), 0.42, 0.34), Sdf.ball(p, Vec3(0.1, -1.4, -0.3), Vec3(0.46, 0.42, 0.48)), 0.25)
            return d + 0.045 * Noise.fbm(p * 3 + 8)
        }
        b.blob(Vec3(-0.65, -2.0, -0.95), Vec3(0.75, 0.55, 0.55), cell: 0.13, Paint(Pal.leafDark, .foliage), sdf: arm)
        b.ramp(from: 0, Pal.hex(0x1F4A34), Pal.hex(0x5E9C44), -1.9, 0.4)
        var rng = SeededRandom(12)
        for _ in 0..<150 {
            let y = rng.range(-1.7, 0.3), a = rng.range(0, 6.28), d = Vec3(cos(a), rng.range(-0.2, 0.5), sin(a)).unit, t = Sdf.pin(Vec3(0.1, y, -0.15) + d * 1.4, -d, arm).position
            b.blade(rng.range(0.17, 0.27), [0.02, 0.07, 0.06, 0], curl: 0.7, Paint(lerp(Pal.hex(0x2F6A38), Pal.hex(0x9CCB52), clamp(0.35 + d.y + rng.range(-0.2, 0.3), 0, 1)), .foliage, sway: 0.08), tip: Pal.leafLight, .translation(t) * .alignUp((d + Vec3(0, 0.3, 0)).unit) * .rotY(rng.range(0, 6.28)))
        }
        for i in 0..<4 { let x = Float(i) * 0.2 - 0.2; b.spike(Vec3(x, -1.62, -0.6), Vec3(x * 1.3, -1.98, -0.85), 0.085, bend: Vec3(0, 0.02, -0.08), rings: 3, Paint(Pal.woodDark), tip: Pal.hex(0xE8C9A0)) }
        b.occlude(0.3, strength: 0.6, shade: Pal.hex(0x1E3A3A))
        return b
    }
    static func hedgeThorns() -> MeshBuilder {
        var b = MeshBuilder()
        var rng = SeededRandom(5)
        for i in 0..<9 {                                                              // briars woven across the hollow
            let a = Float(i) / 9 * .pi + 0.2, r: Float = 0.95, c = Vec3(0, 1.4, -1.22), d = Vec3(cos(a), sin(a), 0), side = Vec3(-d.y, d.x, 0) * rng.range(-0.28, 0.28)
            let path = MeshBuilder.curve([c - d * r + Vec3(0, 0, 0.35), c - d * 0.45 + side + Vec3(0, 0, -0.1), c + side * 1.2 + Vec3(0, 0, -0.2), c + d * 0.45 + side + Vec3(0, 0, -0.1), c + d * r + Vec3(0, 0, 0.35)], 12)
            b.limb(path, [0.07, 0.095, 0.07], steps: 12, segments: 7, Paint(Pal.hex(0x5B2A4E)))
            for j in stride(from: 1, to: 12, by: 2) { let q = path[j], o = (Vec3(rng.range(-1, 1), rng.range(-1, 1), -1.1)).unit; b.spike(q, q + o * rng.range(0.24, 0.36), 0.05, bend: Vec3(0, 0.03, 0), Paint(Pal.hex(0x8A2F5C)), tip: Pal.hex(0xFFB6A0)) }
        }
        b.ramp(from: 0, Pal.hex(0x3A1C40), Pal.hex(0xA04468), 0.4, 2.4)
        return b
    }
    static func hedgeRoot() -> MeshBuilder {
        var b = MeshBuilder()
        let path = MeshBuilder.curve([Vec3(0.05, -0.15, 0.8), Vec3(-0.04, 0.45, 0.45), Vec3(0, 0.72, 0), Vec3(0.05, 0.42, -0.45), Vec3(-0.03, -0.15, -0.8)], 14)
        b.limb(path, [0.24, 0.17, 0.15, 0.17, 0.24], steps: 14, segments: 10, Paint(Pal.wood))
        b.ramp(from: 0, Pal.woodDark, Pal.woodLight, -0.1, 0.9)
        b.blend(from: 0, Pal.hex(0x3E2616)) { p, _ in sin(p.z * 9 + Noise.value(p * 5) * 5) > 0.55 ? 0.6 : 0 }
        for s in [Float(-1), 1] { let v = path.enumerated().map { i, p in p + Vec3(0.12 * s * cos(Float(i) * 0.9), 0.12, 0.05 * sin(Float(i) * 0.9)) }; b.limb(v, [0.02, 0.045, 0.02], steps: 14, segments: 6, Paint(Pal.hex(0xFF5A7A), .glow, emissive: 2.4)) }
        for (z, x) in [(Float(0.3), Float(0.12)), (-0.25, -0.13), (0.05, 0.1)] { b.spike(Vec3(x, 0.72, z), Vec3(x * 2.4, 1.0, z * 1.3), 0.05, Paint(Pal.hex(0x8A2F5C)), tip: Pal.hex(0xFFB6A0)) }
        for i in 0..<8 { let a = Float(i) * 0.785; for z in [Float(-0.78), 0.78] { b.puff(Vec3(0.12, 0.07, 0.12), 2, Paint(Pal.hex(0x5A4030)), .translation(Vec3(cos(a) * 0.24, 0.02, z + sin(a) * 0.2))) } }
        b.occlude(0.15, strength: 0.5)
        return b
    }
    static func thornBurst() -> MeshBuilder {
        var b = MeshBuilder()
        var rng = SeededRandom(3)
        for i in 0..<13 {
            let a = Float(i) * 2.4, r = sqrt(Float(i) / 13) * 0.8, p = Vec3(cos(a) * r, -0.1, sin(a) * r), h = rng.range(1.0, 1.55) * (1 - r * 0.45)
            b.spike(p, p + Vec3(cos(a) * r * 0.55, h, sin(a) * r * 0.55), 0.15 * (1 - r * 0.3), bend: Vec3(cos(a) * -0.08, 0, sin(a) * -0.08), rings: 4, segments: 7, Paint(Pal.hex(0x5B2A4E)), tip: Pal.hex(0xFFB6A0))
        }
        b.occlude(0.2, strength: 0.5)
        return b
    }
    static func guardianHeart() -> MeshBuilder {
        var b = MeshBuilder()
        b.puff(Vec3(0.24, 0.30, 0.24), 5, Paint(Pal.amber, .glow, emissive: 3.6)) { d in 1 + 0.12 * max(d.y, 0) }
        b.blend(from: 0, Pal.hex(0xFFF6D0), emissive: 5) { p, _ in smoothstep01(0.4 + Noise.fbm(p * 5) * 2) }
        for i in 0..<4 { let a = Float(i) * .pi / 2; b.limb([Vec3(0, 0.40, 0), Vec3(cos(a) * 0.32, 0.18, sin(a) * 0.32), Vec3(cos(a) * 0.32, -0.18, sin(a) * 0.32), Vec3(0, -0.40, 0)], [0.024], steps: 9, segments: 6, Paint(Pal.brass, .metal)) }
        b.ring(0.325, 0.03, segments: 20, sides: 6, Paint(Pal.brassLight, .metal))
        for y in [Float(-0.4), 0.4] { b.puff(Vec3(0.09, 0.05, 0.09), 2, Paint(Pal.brass, .metal), .translation(Vec3(0, y, 0))) }
        return b
    }
    static func gateSnare() -> MeshBuilder {
        var b = MeshBuilder()
        var rng = SeededRandom(77)
        for i in 0..<11 {
            let y = 0.25 + Float(i) * 0.38, tilt = rng.range(-0.5, 0.5), z = rng.range(-0.18, 0.18)
            let path = MeshBuilder.curve([Vec3(-2.3, y - tilt, z), Vec3(-1.1, y + rng.range(-0.3, 0.3), z - 0.2), Vec3(0, y + rng.range(-0.35, 0.35), z + 0.12), Vec3(1.1, y + rng.range(-0.3, 0.3), z - 0.2), Vec3(2.3, y + tilt, z)], 16)
            b.limb(path, [0.14, 0.09, 0.07, 0.09, 0.14], steps: 16, segments: 7, Paint(Pal.ink))
            for j in stride(from: 2, to: 15, by: 3) { let q = path[j], o = Vec3(rng.range(-0.6, 0.6), rng.range(-1, 1), rng.range(-1, 1)).unit; b.spike(q, q + o * 0.24, 0.045, Paint(Pal.inkLight), tip: Pal.inkRim) }
        }
        inkCoat(&b, from: 0, 0, 4.6)
        for _ in 0..<9 { let p = Vec3(rng.range(-1.8, 1.8), rng.range(0.5, 4), -0.28); b.puff(Vec3(0.07, 0.07, 0.05), 2, Paint(Pal.magenta, .glow, emissive: 1.6), .translation(p)) }
        return b
    }

    /// The Murmur: Maren the singer, wound into her own recording. A gown wrapped in tape, a reel on her back, a fan of loudspeakers behind a sleeping face, and one warm light left where the voice was.
    static func murmurBody() -> MeshBuilder {
        var b = MeshBuilder(); let ink = Pal.hex(0x17121C), rose = Pal.hex(0x8A3E50), skin = Pal.hex(0xF0D9C4)
        let tape = Paint(Pal.hex(0x2A1C18), .leather), edge = Paint(Pal.hex(0x7A5A48), .metal)
        func waist(_ y: Float) -> Float { y < 1.12 ? lerp(0.74, 0.205, sqrt(max(0, 1 - pow(1 - y / 1.12, 1.9)))) : lerp(0.205, 0.245, smoothstep01((y - 1.12) / 0.3)) }
        func gown(_ p: Vec3) -> Float {
            let a = atan2(p.z, p.x), r = simd_length(Vec2(p.x, p.z * 1.08)), fold = 1 - smoothstep01(p.y / 1.05)
            return max(max((r - waist(max(p.y, 0)) - (0.045 * cos(a * 11) + 0.025 * sin(a * 4)) * fold) * 0.6, p.y - 1.52), -p.y)
        }
        b.blob(Vec3(-0.95, -0.06, -0.95), Vec3(0.95, 1.6, 0.95), cell: 0.07, Paint(rose, .fabric), sdf: gown)
        b.ramp(from: 0, ink, rose, 0.05, 1.35)
        b.blend(from: 0, Pal.hex(0xC9A25A)) { p, _ in p.y < 0.075 && p.y > 0.03 ? 0.7 : 0 }
        // Tape wound round and round her, loose at the hem.
        for (k, turns) in [Float(1.35), 1.6, 1.15].enumerated() {
            let a0 = Float(k) * 2.1, w: [Vec3] = (0...22).map { i in
                let t = Float(i) / 22, y = lerp(0.10, 1.42, t), a = a0 + turns * 2 * .pi * t, r = waist(y) + 0.045 + 0.10 * (1 - smoothstep01(t * 5))
                return Vec3(cos(a) * r, y, sin(a) * r * 0.95)
            }
            b.limb(w, [0.05, 0.045, 0.04], steps: 44, segments: 6, flat: 0.28, k == 1 ? edge : tape)
            let e = w[0], out = Vec3(e.x, 0, e.z).unit, along = Vec3(-out.z, 0, out.x)
            b.limb([e, e + out * 0.16 - along * 0.2 - Vec3(0, 0.05, 0), e + out * 0.34 - along * 0.28 + Vec3(0, 0.03, 0), e + out * 0.36 - along * 0.5 - Vec3(0, 0.06, 0)], [0.05, 0.045, 0.02], steps: 12, segments: 6, flat: 0.28, tape)
        }
        // What is left of the voice: small, warm, behind the windings.
        b.puff(Vec3(0.085, 0.10, 0.05), 3, Paint(Pal.hex(0xFFB65C), .glow, emissive: 2.2), .translation(Vec3(0, 1.30, -0.215)))
        for (y, tilt) in [(Float(1.36), Float(0.35)), (1.25, -0.28)] { b.limb([Vec3(-0.2, y - tilt * 0.2, -0.16), Vec3(0, y, -0.29), Vec3(0.2, y + tilt * 0.2, -0.16)], [0.016, 0.018, 0.016], steps: 6, segments: 6, flat: 0.5, tape) }
        // Neckline and little cap sleeves, then shoulders, neck, head.
        b.limb((0...16).map { let a = Float($0) / 16 * 2 * .pi; return Vec3(sin(a) * 0.262, 1.50 + 0.035 * cos(a * 2) - 0.045 * max(0, cos(a)) , -cos(a) * 0.235) }, [0.034, 0.034], steps: 32, segments: 8, Paint(Pal.hex(0xA8505E), .fabric))
        for s in [Float(-1), 1] { b.puff(Vec3(0.125, 0.115, 0.125), 4, Paint(rose, .fabric), .translation(Vec3(0.315 * s, 1.47, 0))) }
        b.limb([Vec3(-0.30, 1.50, 0), Vec3(0, 1.55, 0.01), Vec3(0.30, 1.50, 0)], [0.10, 0.12, 0.10], steps: 8, segments: 12, Paint(skin, .skin))
        b.limb([Vec3(0, 1.5, 0), Vec3(0, 1.76, -0.02)], [0.085, 0.075], steps: 3, segments: 12, Paint(skin, .skin))
        b.puff(Vec3(0.235, 0.265, 0.235), 6, Paint(skin, .skin), .translation(Vec3(0, 1.97, -0.05)))
        var k = b.mark
        b.puff(Vec3(0.285, 0.30, 0.27), 6, Paint(Pal.hex(0x2B1E2E), .hair), .translation(Vec3(0, 2.035, 0.035)))                              // a short dark bob
        for s in [Float(-1), 1] { b.limb([Vec3(0.05 * s, 2.29, -0.13), Vec3(0.215 * s, 2.14, -0.19), Vec3(0.265 * s, 1.92, -0.13), Vec3(0.20 * s, 1.80, -0.17)], [0.075, 0.10, 0.085, 0.02], steps: 12, segments: 8, flat: 0.6, Paint(Pal.hex(0x2B1E2E), .hair)) }
        b.ramp(from: k, Pal.hex(0x1D1422), Pal.hex(0x4A3148), 1.8, 2.35)
        for s in [Float(-1), 1] {
            b.limb([Vec3(0.055 * s, 1.955, -0.285), Vec3(0.105 * s, 1.93, -0.283), Vec3(0.16 * s, 1.965, -0.255)], [0.010, 0.017, 0.007], steps: 6, segments: 6, Paint(Pal.inkDark))      // asleep
            b.limb([Vec3(0.05 * s, 2.05, -0.283), Vec3(0.15 * s, 2.055, -0.26)], [0.010, 0.006], steps: 4, segments: 5, Paint(Pal.hex(0x3A2832)))
            b.puff(Vec3(0.038, 0.020, 0.010), 2, Paint(Pal.hex(0xE8A898), .skin), .translation(Vec3(0.145 * s, 1.885, -0.250)))
        }
        k = b.mark
        b.puff(Vec3(0.030, 0.040, 0.02), 3, Paint(Pal.hex(0x3E1626)), .translation(Vec3(0, 1.835, -0.262)))
        b.ring(0.032, 0.010, segments: 14, sides: 5, Paint(Pal.hex(0xB5485A), .skin), .translation(Vec3(0, 1.835, -0.272)) * .scale(Vec3(1, 1.25, 1)) * .rotX(.pi / 2))
        for i in 0..<5 { let a = 0.55 + Float(i) * 0.14; b.blade(0.13 - 0.012 * abs(Float(i) - 2), [0.016, 0.02, 0.004], curl: 0.1, Paint(Pal.hex(0xE0B460), .metal), .translation(Vec3(sin(a) * 0.27, 2.03 + cos(a) * 0.27, -0.04)) * .rotZ(-a)) }      // gold leaf
        // The fan of loudspeakers, every one turned outward but hers.
        let shell: [UInt32] = [0xA79878, 0x6E7E84, 0x8C5446, 0xB7AC92, 0x57696B]
        for i in 0..<7 {
            let a = (Float(i) - 3) * 0.52, size: Float = [0.86, 1.0, 1.12, 1.22, 1.12, 1.0, 0.86][i], hub = Vec3(0, 1.80, 0.20)
            let d = Vec3(sin(a), cos(a) * 0.95 + 0.08, -0.42).unit, t = simd_float4x4.translation(hub + d * 0.20) * .alignUp(d) * .scale(size)
            b.lathe([Vec2(0, 0), Vec2(0.045, 0), Vec2(0.05, 0.16), Vec2(0.075, 0.33), Vec2(0.13, 0.46), Vec2(0.225, 0.55), Vec2(0.215, 0.565), Vec2(0.12, 0.475), Vec2(0.06, 0.36), Vec2(0, 0.30)], segments: 18, Paint(Pal.hex(shell[i % 5]), .eye), t)
            b.ring(0.222, 0.012, segments: 20, sides: 5, Paint(Pal.hex(0xFF8E7A), .glow, emissive: 1.3), t * .translation(Vec3(0, 0.556, 0)))
            b.puff(Vec3(0.055, 0.03, 0.055), 2, Paint(Pal.hex(0x2A2228)), t * .translation(Vec3(0, 0.36, 0)))
        }
        // The reel that keeps turning her back to the start.
        let reel = simd_float4x4.translation(Vec3(0, 1.08, 0.36)) * .rotX(.pi / 2 - 0.12)
        for y in [Float(-0.05), 0.05] {
            b.ring(0.40, 0.02, segments: 28, sides: 6, Paint(Pal.hex(0x9FA6A2), .metal), reel * .translation(Vec3(0, y, 0)))
            for j in 0..<3 { let a = Float(j) / 3 * 2 * .pi; b.limb([Vec3(cos(a) * 0.07, y, sin(a) * 0.07), Vec3(cos(a) * 0.39, y, sin(a) * 0.39)], [0.06, 0.05], steps: 2, segments: 6, flat: 0.3, Paint(Pal.hex(0x9FA6A2), .metal), reel) }
        }
        b.cylinder(bottom: 0.27, top: 0.27, height: 0.08, segments: 26, tape, reel * .translation(Vec3(0, -0.04, 0))); b.cylinder(bottom: 0.08, top: 0.08, height: 0.14, segments: 14, edge, reel * .translation(Vec3(0, -0.07, 0)))
        b.occlude(0.25, strength: 0.55, shade: Pal.hex(0x1A1430))
        return b
    }
    /// Her arm: bare to the elbow, bound in tape below it, the ends trailing.
    static func murmurSleeve() -> MeshBuilder {
        var b = MeshBuilder(); let skin = Paint(Pal.hex(0xF0D9C4), .skin), tape = Paint(Pal.hex(0x2A1C18), .leather), rose = Paint(Pal.hex(0x8A3E50), .fabric)
        let arm = [Vec3(0, -0.02, 0), Vec3(0.12, -0.33, -0.06), Vec3(0.17, -0.62, -0.24)]
        b.limb(arm, [0.082, 0.066, 0.046], steps: 10, segments: 12, skin)
        b.limb([Vec3(-0.03, 0.05, 0), Vec3(0.045, -0.12, -0.02), Vec3(0.085, -0.22, -0.04)], [0.10, 0.125, 0.15], steps: 6, segments: 14, rose)
        b.ramp(from: 0, Pal.hex(0x8A3E50), Pal.hex(0xF0D9C4), -0.24, -0.26)
        for i in 0..<6 { let t = Float(i) / 5, c = lerp(arm[1], arm[2], 0.15 + t * 0.85); b.ring(0.068 - 0.016 * t, 0.014, segments: 14, sides: 5, i % 3 == 1 ? Paint(Pal.hex(0x7A5A48), .metal) : tape, .translation(c) * .alignUp((arm[1] - arm[2]).unit + Vec3(0.2 * sin(Float(i) * 2), 0, 0))) }
        b.puff(Vec3(0.050, 0.066, 0.040), 3, skin, .translation(Vec3(0.18, -0.70, -0.28)))
        for i in 0..<4 { let x = Float(i); b.limb([Vec3(0.150 + 0.022 * x, -0.735, -0.30), Vec3(0.142 + 0.030 * x, -0.81, -0.335), Vec3(0.142 + 0.032 * x, -0.86 + 0.01 * abs(x - 1.5), -0.33)], [0.016, 0.014, 0.008], steps: 4, segments: 6, skin) }
        b.limb([Vec3(0.145, -0.69, -0.30), Vec3(0.105, -0.75, -0.34)], [0.017, 0.010], steps: 3, segments: 6, skin)
        for (i, l) in [Float(0.62), 0.46, 0.34].enumerated() {
            let x = 0.15 + 0.03 * Float(i), z: Float = -0.20 + 0.03 * Float(i), w = 0.09 * (i % 2 == 0 ? 1 : -1) as Float
            b.limb([Vec3(x, -0.58, z), Vec3(x + 0.05, -0.58 - l * 0.3, z + 0.10 + w), Vec3(x - 0.02, -0.58 - l * 0.7, z + 0.06 - w), Vec3(x + 0.06, -0.58 - l, z + 0.14)], [0.034, 0.034, 0.03, 0.012], steps: 14, segments: 6, flat: 0.25, tape)
        }
        return b
    }

    /// Old Bluster: a patched kite as big as a barn door, with a weather-beaten face.
    static func blusterBody() -> MeshBuilder {
        var b = MeshBuilder()
        // One great sail cut like a storm bird: a blunt head, wings swept back to thin tips, a scalloped and ragged lower edge.
        let span: Float = 2.2, cloth = [Tar.sail * 1.12, Tar.rust * 1.25, Tar.sail, Tar.teal * 1.25, Tar.sail * 0.9]
        func bow(_ x: Float, _ y: Float) -> Float { let s = min(abs(x) / span, 1); return -0.34 * (1 - s * s) * (1 - abs(y - 0.2) / 2.6) + 0.75 * s * s + 0.03 * Noise.value(Vec3(x, y, 0) * 2.4) }
        func top(_ s: Float) -> Float { 1.62 - 0.10 * smoothstep01(s / 0.16) - 1.30 * pow(s, 1.25) }
        func low(_ s: Float) -> Float { -1.75 + 1.95 * pow(s, 0.62) + 0.20 * abs(sin(s * 3 * .pi)) * (1 - s) * smoothstep01(s / 0.1) }
        var k = b.mark
        for sg in [Float(-1), 1] {                                                  // front, then back
            let base = UInt32(b.mark), n = 32, m = 14, w = UInt32(n + 1)
            for j in 0...m { for i in 0...n {
                let u = Float(i) / Float(n) * 2 - 1, y = lerp(low(abs(u)), top(abs(u)) + 0.02, Float(j) / Float(m)), g = min(Int(abs(u) * 4.99), 4)
                b.mesh.vertices.append(MeshBuilder.vertex(Vec3(u * span, y, bow(u * span, y) + 0.012 * sg), Vec3(0, 0, sg), Paint(cloth[(g + (u > 0 ? 1 : 0)) % 5], .fabric, sway: 0.10 * abs(u))))
            } }
            for j in 0..<UInt32(m) { for i in 0..<UInt32(n) { let a = base + j * w + i, c = a + 1; b.mesh.indices += sg < 0 ? [a, a + w, c + w, a, c + w, c] : [a, c + w, a + w, a, c, c + w] } }
        }
        b.recomputeNormals(from: k)
        b.blend(from: k, Tar.pitch) { p, _ in smoothstep01(Noise.fbm(p * 1.9 + 6) * 2.6 - 0.25) * 0.42 }                                          // years of weather
        b.blend(from: k, Tar.ochre) { p, _ in let s = min(abs(p.x) / span, 1); return smoothstep01((0.12 - min(p.y - low(s), top(s) - p.y)) / 0.05) * 0.8 }     // roped hem
        // Spine, wing spars and the battens between them.
        k = b.mark
        b.limb([Vec3(0, -1.86, 0.10), Vec3(0, -0.6, 0.02), Vec3(0, 0.6, 0.0), Vec3(0, 1.78, 0.10)], [0.06], steps: 8, segments: 8, Paint(Tar.beam, .wood))
        for s in [Float(-1), 1] {
            b.limb((0...6).map { let u = Float($0) / 6; return Vec3(s * u * (span + 0.06), lerp(0.55, top(1), u * u) + 0.25 * u * (1 - u), bow(u * span, 0.5) + 0.07) }, [0.055, 0.05, 0.03], steps: 12, segments: 7, Paint(Tar.beam, .wood))
            for u in [Float(0.4), 0.6, 0.8] { b.limb([Float(0), 0.5, 1].map { (t: Float) -> Vec3 in let y = lerp(low(u) - 0.05, top(u) + 0.03, t); return Vec3(s * u * span, y, bow(u * span, y) - 0.035) }, [0.028], steps: 5, segments: 5, Paint(Tar.beam * 1.2, .wood)) }
            let tip = Vec3(s * (span + 0.05), top(1), bow(span, 0.3) + 0.05); b.bead(0.09, Tar.brassy, .translation(tip))
            for (l, o, c) in [(Float(1.5), Float(0), Tar.rust), (1.1, 0.14, Tar.sail)] { b.cloth(tip + Vec3(0, 0.02 - o, 0), tip + Vec3(0, -0.16 - o, 0), tip + Vec3(s * 0.25, -0.30 - o - l * 0.35, l), tip + Vec3(s * 0.25, -0.18 - o - l * 0.35, l), belly: 0.12, sway: 0.7, cells: 5, color: { _ in c }) }
        }
        for (c, w, a, h) in [(Vec2(-0.95, -0.12), Float(0.40), Float(0.3), Tar.teal), (Vec2(0.86, 0.72), 0.34, -0.2, Tar.ochre), (Vec2(0.55, -0.62), 0.32, 0.5, Tar.rust)] {
            b.slab([Vec2(-1, -1), Vec2(1, -1), Vec2(1, 1), Vec2(-1, 1)].map { $0 * w * 0.5 }, depth: 0.03, bevel: 0.01, Paint(h * 1.2, .fabric), .translation(Vec3(c.x, c.y, bow(c.x, c.y) - 0.03)) * .rotZ(a))
        }
        // Face: button eyes, bushy rope brows, a big blowing mouth and wind-red cheeks.
        for s in [Float(-1), 1] {
            let e = Vec3(0.36 * s, 0.62, bow(0.36, 0.62) - 0.03)
            b.lathe([Vec2(0, 0.07), Vec2(0.12, 0.075), Vec2(0.17, 0.05), Vec2(0.165, 0.0), Vec2(0, 0)], segments: 20, Paint(Tar.pitch), .translation(e) * .rotX(-.pi / 2))
            b.puff(Vec3(0.095, 0.095, 0.05), 3, Paint(Pal.hex(0xBFE8FF), .glow, emissive: 2.6), .translation(e + Vec3(0, 0, -0.07)))
            b.limb([Vec3(0.13 * s, 0.78, -0.42), Vec3(0.36 * s, 0.93, -0.44), Vec3(0.64 * s, 0.84, -0.34)], [0.06, 0.1, 0.05], steps: 6, segments: 8, Paint(Pal.hex(0xD9D2C2), .fabric))
            b.puff(Vec3(0.17, 0.13, 0.05), 3, Paint(Tar.rust * 1.5, .fabric), .translation(Vec3(0.66 * s, 0.22, bow(0.66, 0.22) - 0.02)))
        }
        b.ring(0.21, 0.065, segments: 22, sides: 8, Paint(Tar.rust, .fabric), .translation(Vec3(0, 0.02, bow(0, 0) - 0.05)) * .rotX(.pi / 2))
        b.puff(Vec3(0.18, 0.18, 0.04), 3, Paint(Pal.hex(0x1A2440)), .translation(Vec3(0, 0.02, bow(0, 0) - 0.03)))
        for s in [Float(-1), 1] { b.limb([Vec3(0.06 * s, -0.2, -0.36), Vec3(0.22 * s, -0.42, -0.38), Vec3(0.46 * s, -0.36, -0.3), Vec3(0.6 * s, -0.22, -0.26)], [0.09, 0.11, 0.07, 0.02], steps: 9, segments: 8, Paint(Pal.hex(0xD9D2C2), .fabric)) }        // a fine moustache
        return b
    }
    static func blusterTail() -> MeshBuilder {
        var b = MeshBuilder()
        b.limb([Vec3(0, 0.02, 0), Vec3(0.02, -0.3, 0.02), Vec3(0, -0.62, 0)], [0.026], steps: 4, segments: 6, Paint(Tar.rope))
        for (s, c) in [(Float(-1), Tar.sail), (1, Tar.rust * 1.25)] {                                         // a strip of old sail knotted in on each side
            b.blade(0.52, [0.03, 0.13, 0.15, 0.12, 0.02], curl: 0.4, Paint(c, .fabric, sway: 0.2), .translation(Vec3(0, -0.28, 0)) * .rotZ(-s * 1.75))
        }
        b.puff(Vec3(0.075, 0.07, 0.065), 2, Paint(Tar.ochre, .fabric), .translation(Vec3(0, -0.28, -0.02)))
        return b
    }
    static func crestWave() -> MeshBuilder {
        var b = MeshBuilder()
        let profile = [Vec2(0.72, 0), Vec2(0.5, 0.07), Vec2(0.28, 0.2), Vec2(0.1, 0.4), Vec2(-0.04, 0.58), Vec2(-0.18, 0.67), Vec2(-0.32, 0.64), Vec2(-0.38, 0.54), Vec2(-0.31, 0.52), Vec2(-0.22, 0.46), Vec2(-0.17, 0.32), Vec2(-0.2, 0.14), Vec2(-0.3, 0)]
        let n = 8, w = UInt32(n + 1)
        for q in profile { for i in 0...n {                          // (z, y); taller and further forward in the middle, so neighbours meet in troughs
            let x = Float(i) / Float(n) - 0.5, peak = 0.72 + 0.28 * cos(x * 2 * .pi)
            b.mesh.vertices.append(MeshBuilder.vertex(Vec3(x * 1.1, q.y * peak, q.x - peak * 0.14 * q.y), .up, Paint(Pal.hex(0x2A1F45))))
        } }
        for j in 0..<UInt32(profile.count - 1) { for i in 0..<UInt32(n) { let a = j * w + i, c = a + 1; b.mesh.indices += [a, c, c + w, a, c + w, a + w] } }
        b.recomputeNormals(from: 0)
        b.blend(from: 0, Pal.hex(0xFFFFFF), emissive: 1.1) { p, _ in smoothstep01((p.y - 0.3) / 0.26) }
        return b
    }
    static func inkTide() -> MeshBuilder {
        var b = MeshBuilder()
        b.lathe([Vec2(0, 0.045), Vec2(0.5, 0.045), Vec2(0.8, 0.04), Vec2(0.94, 0.03), Vec2(1.0, 0.0)].reversed(), segments: 26, Paint(Pal.inkDark))
        b.warp(from: 0) { p in let m = 1 + 0.13 * sin(atan2(p.z, p.x) * 5) + 0.05 * sin(atan2(p.z, p.x) * 11); return Vec3(p.x * m, p.y + 0.012 * Noise.value(p * 5), p.z * m) }
        b.blend(from: 0, Pal.hex(0xB07BE8), emissive: 0.5) { p, _ in smoothstep01((simd_length(p.xz) - 0.86) / 0.14) * 0.9 }
        return b
    }
}
