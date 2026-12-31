import Foundation
import simd

private typealias T = simd_float4x4

/// Daka the lamplighter. The camera mostly sees his back, so the acorn cap, stem leaf and flame emblem carry the read.
nonisolated extension MeshLibrary {
    /// Shingled acorn cup: rows of overlapping rounded scales over a dome, with a rolled rim. Base at y = 0.
    static func acornCap(_ b: inout MeshBuilder, radius: Float, height: Float, rows: Int, count: Int, dark: Vec3 = Pal.acornDark, mid: Vec3 = Pal.acorn, light: Vec3 = Pal.acornLight, _ t: simd_float4x4) {
        var cap = MeshBuilder()
        let segs = count * 4, cd = MeshBuilder.linear(dark), cm = MeshBuilder.linear(mid), cl = MeshBuilder.linear(light)
        func dome(_ u: Float) -> Vec2 { let a = min(u, 1) * .pi / 2; return Vec2(powf(max(cos(a), 0), 0.8) * radius, sin(a) * height) }
        for row in 0..<rows {
            let u0 = Float(row) / Float(rows) * 0.94, u1 = Float(row + 1) / Float(rows) * 0.94 + 0.05, shift = row % 2 * 2, base = UInt32(cap.mark), last = row == rows - 1
            // (dome position, swell, scallop drop, tone)
            let rings: [(Float, Float, Float, Float)] = [(u0, 0.94, 0.7, 0), (u0, 1.045, 1, 0.75), (lerp(u0, u1, 0.45), 1.05, 0.35, 1), (last ? 1 : u1, 0.985, 0, 0.15)]
            for (u, swell, drop, tone) in rings {
                let d = dome(u)
                for s in 0...segs {
                    let a = Float(s % segs) / Float(segs) * 2 * .pi, f = abs(Float((s + shift) % 4) - 2) / 2      // 1 at the seam between scales, 0 mid-scale
                    let r = d.x * (swell - 0.035 * f * (drop > 0 ? 1 : 0)), y = d.y - height * 0.075 * drop * (1 - f * f) + height * 0.02
                    var v = MeshBuilder.vertex(Vec3(cos(a) * r, y, sin(a) * r), .up, Paint(mid, .wood))
                    let k = tone * (1 - 0.7 * f)
                    v.color = Vec4(k < 0.5 ? lerp(cd, cm, k * 2) : lerp(cm, cl, k * 2 - 1), 0)
                    cap.mesh.vertices.append(v)
                }
            }
            let w = UInt32(segs + 1)
            for r in 0..<UInt32(3) { for s in 0..<UInt32(segs) { let a = base + r * w + s, c = a + w; cap.mesh.indices += last && r == 2 ? [a, c, a + 1] : [a, c, a + 1, a + 1, c, c + 1] } }
        }
        cap.recomputeNormals()
        let k = cap.mark
        cap.lathe([Vec2(0, height * 0.12), Vec2(radius * 0.7, 0), Vec2(radius * 0.93, -height * 0.13), Vec2(radius * 1.02, -height * 0.13), Vec2(radius * 1.06, -height * 0.03), Vec2(radius * 1.02, height * 0.07), Vec2(radius * 0.9, height * 0.1)], segments: segs / 2, Paint(mid, .wood))
        cap.ramp(from: k, dark, mid, -height * 0.13, height * 0.05)
        b.add(cap.mesh, t)
    }

    static func heroBody() -> MeshBuilder {
        var b = MeshBuilder()
        // Poncho: closed bell with a zig-zag hem; the inner profile keeps it solid from below.
        var k = b.mark
        b.lathe([Vec2(0, 0.10), Vec2(0.17, 0.05), Vec2(0.245, -0.045), Vec2(0.272, -0.052), Vec2(0.285, -0.03), Vec2(0.272, 0.03), Vec2(0.25, 0.10), Vec2(0.225, 0.18),
                 Vec2(0.20, 0.26), Vec2(0.165, 0.33), Vec2(0.115, 0.385), Vec2(0.09, 0.42), Vec2(0, 0.43)], segments: 32, Paint(Pal.teal, .fabric))
        b.warp(from: k) { p in
            let a = atan2(p.z, p.x), hem = 1 - smoothstep01((p.y + 0.06) / 0.16), r = simd_length(p.xz)
            let zig = abs(fmodf(a / (2 * .pi) * 8 + 8, 1) - 0.5) * 2, fold = 1 + 0.045 * cos(a * 8 + .pi) * (1 - smoothstep01((p.y + 0.05) / 0.35))
            return Vec3(p.x * fold, p.y - (r > 0.2 ? hem * zig * 0.05 : 0), p.z * fold * 0.88)
        }
        b.ramp(from: k, Pal.tealDark, Pal.tealLight, -0.12, 0.42)
        b.blend(from: k, Pal.cream) { p, n in
            let zig = abs(fmodf(atan2(p.z, p.x) / (2 * .pi) * 8 + 8, 1) - 0.5) * 2
            return n.y > -0.5 && simd_length(p.xz) > 0.2 && p.y < 0.005 - zig * 0.045 ? 1 : 0
        }
        b.blend(from: k, Pal.tealDark) { p, n in n.y < -0.5 ? 0.9 : 0 }
        // Flame emblem on the back, a buckle at the front.
        let flame: [Vec2] = [Vec2(0, -0.075), Vec2(0.042, -0.055), Vec2(0.056, -0.012), Vec2(0.036, 0.03), Vec2(0.012, 0.085), Vec2(-0.012, 0.045), Vec2(-0.05, 0.012), Vec2(-0.05, -0.04)]
        k = b.mark
        b.slab(flame, depth: 0.02, bevel: 0.006, dome: 0.006, Paint(Pal.amber, .glow, emissive: 0.7), .translation(Vec3(0, 0.165, 0.207)) * .rotX(-0.24))
        b.ramp(from: k, Pal.amber, Pal.amberLight, 0.10, 0.25)
        b.puff(Vec3(0.034, 0.034, 0.014), 2, Paint(Pal.brass, .metal), .translation(Vec3(0, 0.27, -0.178)) * .rotX(0.5))
        // Scarf wrap: the source of the glowing tail.
        k = b.mark
        b.ring(0.125, 0.052, segments: 22, sides: 7, flat: 0.8, Paint(Pal.amber, .fabric, emissive: 0.55), .translation(Vec3(0, 0.385, 0)) * .rotX(0.08))
        b.blend(from: k, Pal.amberLight) { p, _ in sin(atan2(p.z, p.x) * 11 + p.y * 40) > 0.3 ? 0.7 : 0 }
        b.puff(Vec3(0.055, 0.048, 0.045), 2, Paint(Pal.amber, .fabric, emissive: 0.55), .translation(Vec3(0, 0.385, 0.15)))
        b.occlude(0.14, strength: 0.6)
        return b
    }

    static func heroHead() -> MeshBuilder {
        var b = MeshBuilder()
        var k = b.mark
        b.puff(Vec3(0.245, 0.218, 0.232), 5, Paint(Pal.skin, emissive: 0.12), .translation(Vec3(0, 0.225, -0.015)))
        for s in [Float(-1), 1] { b.blend(from: k, Pal.blush) { p, _ in 0.75 * (1 - smoothstep01((simd_length(p - Vec3(0.155 * s, 0.155, -0.19)) - 0.03) / 0.05)) } }
        // Teal cowl wrapping the back of the head, opening towards the face.
        k = b.mark
        b.lathe([Vec2(0, -0.02), Vec2(0.225, -0.05), Vec2(0.240, -0.105), Vec2(0.256, -0.118), Vec2(0.277, -0.10), Vec2(0.291, -0.03), Vec2(0.29, 0.05), Vec2(0.262, 0.15), Vec2(0.18, 0.245), Vec2(0.08, 0.283), Vec2(0, 0.29)],
                segments: 20, Paint(Pal.teal, .fabric), .translation(Vec3(0, 0.232, 0)) * .scale(Vec3(1, 0.88, 1)) * .rotX(.pi / 2))
        b.ramp(from: k, Pal.tealDark, Pal.teal, 0, 0.32)
        b.blend(from: k, Pal.cream) { p, _ in p.z < -0.09 ? 1 : 0 }
        // Acorn cap, tipped back a little.
        acornCap(&b, radius: 0.322, height: 0.23, rows: 4, count: 10, .translation(Vec3(0, 0.312, 0)) * .rotX(0.16))
        // Curled stem and its one proud leaf.
        k = b.mark
        b.limb([Vec3(0, 0.51, 0.02), Vec3(-0.008, 0.565, 0.035), Vec3(0.012, 0.605, 0.055), Vec3(0.052, 0.612, 0.07), Vec3(0.066, 0.582, 0.075)], [0.034, 0.024, 0.021, 0.02, 0.022], steps: 6, segments: 7, Paint(Pal.acornDark, .wood))
        b.ramp(from: k, Pal.acornDark, Pal.acornLight, 0.52, 0.64)
        k = b.mark
        b.blade(0.17, [0.012, 0.045, 0.052, 0.034, 0], curl: 0.9, Paint(Pal.leaf, .foliage), tip: Pal.leafLight, .translation(Vec3(-0.012, 0.545, 0.045)) * .rotY(0.6) * .rotX(0.95))
        for i in k..<b.mark { b.mesh.vertices[i].normal.w = 0.12 }
        // Face: large dark eyes with bright glints, button nose, small smile, copper fringe.
        for s in [Float(-1), 1] {
            let eye = T.translation(Vec3(0.094 * s, 0.215, -0.226)) * .rotY(-0.36 * s)
            b.puff(Vec3(0.043, 0.063, 0.02), 3, Paint(Pal.hex(0x2A1626)), eye)
            b.puff(Vec3(0.016, 0.02, 0.008), 1, Paint(Pal.hex(0xFFFFFF), emissive: 0.7), eye * .translation(Vec3(0.012, 0.024, -0.017)))
            b.puff(Vec3(0.009, 0.010, 0.006), 1, Paint(Pal.amberLight, emissive: 0.6), eye * .translation(Vec3(-0.013, -0.024, -0.016)))
            b.limb([Vec3(0.062 * s, 0.300, -0.226), Vec3(0.10 * s, 0.312, -0.214), Vec3(0.135 * s, 0.297, -0.194)], [0, 0.012, 0], steps: 4, segments: 5, Paint(Pal.acornDark))
        }
        b.puff(Vec3(0.022, 0.018, 0.018), 2, Paint(Pal.blush), .translation(Vec3(0, 0.168, -0.246)))
        b.limb([Vec3(-0.036, 0.128, -0.222), Vec3(0, 0.113, -0.224), Vec3(0.036, 0.128, -0.222)], [0, 0.010, 0], steps: 6, segments: 5, Paint(Pal.hex(0x8A3A34)))
        for (x, l) in [(Float(-0.09), Float(0.055)), (-0.03, 0.075), (0.045, 0.06)] {
            b.spike(Vec3(x, 0.355, -0.215), Vec3(x * 1.3 + 0.03, 0.355 - l, -0.247), 0.034, bend: Vec3(0, 0.004, -0.012), rings: 3, Paint(Pal.hex(0xA8481F), .fabric), tip: Pal.hex(0xE08A44))
        }
        b.occlude(0.12, strength: 0.5, shade: Pal.hex(0x8C5A64))
        return b
    }

    static func heroArm() -> MeshBuilder {
        var b = MeshBuilder()
        var k = b.mark
        b.limb([Vec3(0, -0.02, 0), Vec3(0, -0.11, 0.008), Vec3(0, -0.205, 0)], [0.058, 0.062, 0.07], steps: 4, segments: 12, Paint(Pal.mustard, .fabric))
        b.ramp(from: k, Pal.hex(0xB9762A), Pal.mustard, -0.22, -0.02)
        b.ring(0.056, 0.026, segments: 14, sides: 6, Paint(Pal.cream, .fabric), .translation(Vec3(0, -0.222, 0)))
        k = b.mark
        b.puff(Vec3(0.072, 0.078, 0.082), 4, Paint(Pal.coral, .fabric), .translation(Vec3(0, -0.285, -0.004)))
        b.limb([Vec3(0, -0.262, -0.05), Vec3(0, -0.285, -0.098)], [0.03, 0.028], steps: 1, segments: 8, Paint(Pal.coral, .fabric))
        b.ramp(from: k, Pal.coralDark, Pal.coral, -0.37, -0.27)
        b.occlude(0.06, strength: 0.5)
        return b
    }

    static func heroLeg() -> MeshBuilder {
        var b = MeshBuilder()
        var k = b.mark
        b.limb([Vec3(0, -0.01, 0), Vec3(0, -0.2, 0)], [0.07, 0.066], steps: 1, segments: 10, Paint(Pal.hex(0x6B4A5E), .fabric))
        k = b.mark
        b.lathe([Vec2(0, -0.31), Vec2(0.074, -0.30), Vec2(0.08, -0.25), Vec2(0.092, -0.205), Vec2(0.07, -0.195), Vec2(0, -0.20)], segments: 14, Paint(Pal.acorn, .matte))
        b.puff(Vec3(0.093, 0.082, 0.135), 5, Paint(Pal.acorn), .translation(Vec3(0, -0.315, -0.05))) { d in d.z < 0 ? 1 + 0.10 * d.z * d.z : 0.93 }
        for i in k..<b.mark where b.mesh.vertices[i].position.y < -0.345 { b.mesh.vertices[i].position.y = -0.345 }
        b.recomputeNormals(from: k)
        b.ramp(from: k, Pal.acornDark, Pal.hex(0xB26A38), -0.36, -0.2)
        b.ring(0.079, 0.027, segments: 14, sides: 6, Paint(Pal.cream, .fabric), .translation(Vec3(0, -0.195, 0)))
        // Sole: a chunky darker welt following the boot outline.
        let sole = (0..<18).map { i -> Vec2 in let a = Float(i) / 18 * 2 * .pi; return Vec2(cos(a) * 0.1, sin(a) * (sin(a) > 0 ? 0.152 : 0.13) + 0.05) }
        b.slab(sole, depth: 0.05, bevel: 0.012, Paint(Pal.hex(0x3E2430)), .translation(Vec3(0, -0.355, 0)) * .rotX(-.pi / 2))
        b.puff(Vec3(0.02, 0.02, 0.012), 1, Paint(Pal.brass, .metal), .translation(Vec3(0, -0.262, -0.142)) * .rotX(0.7))
        b.occlude(0.07, strength: 0.5)
        return b
    }

    /// One knitted link; the rig overlaps a dozen of them, scaled to the taper.
    static func heroScarf() -> MeshBuilder {
        var b = MeshBuilder()
        b.limb([Vec3(0, 0, 0), Vec3(0, 0, 0.03), Vec3(0, 0, 0.1), Vec3(0, 0, 0.17), Vec3(0, 0, 0.2)], [0.066, 0.079, 0.083, 0.079, 0.066], steps: 8, segments: 14, flat: 0.34, side: Vec3(1, 0, 0), Paint(Pal.hex(0xF9981B), .fabric, emissive: 0.16))
        b.blend(from: 0, Pal.amber, emissive: 0.3) { p, _ in smoothstep01(sin(p.x / 0.083 * 7) * 1.4) * 0.45 }       // knit ribs run along the tail
        b.sway(from: 0, -1, -0.5, 0)
        return b
    }

    static func bellows() -> MeshBuilder {
        var b = MeshBuilder()
        // Two teardrop paddles with pleated leather between them, brass nozzle at -Z, handles meeting at the origin.
        let paddle = (0..<20).map { i -> Vec2 in
            let a = Float(i) / 20 * 2 * .pi, y = sin(a)
            return Vec2(cos(a) * 0.105 * (1 - 0.32 * smoothstep01(y)), y * 0.145)
        }
        for s in [Float(-1), 1] {
            let k = b.mark, t = T.translation(Vec3(0, 0.052 * s, -0.19)) * .rotX(-.pi / 2 + 0.16 * s)
            b.slab(paddle, depth: 0.024, bevel: 0.007, dome: 0.004, Paint(Pal.wood, .wood), t)
            b.limb([Vec3(0, 0.075 * s, -0.07), Vec3(0, 0.07 * s, 0), Vec3(0, 0.075 * s, 0.055)], [0.018, 0.017, 0.022], steps: 3, segments: 8, Paint(Pal.wood, .wood))
            b.ramp(from: k, Pal.wood, Pal.woodLight, -0.1, 0.1)
            b.puff(Vec3(0.045, 0.012, 0.045), 2, Paint(Pal.brass, .metal), .translation(Vec3(0, 0.072 * s, -0.19)) * .rotX(0.16 * s))
        }
        let k = b.mark
        b.lathe([Vec2(0, -0.075), Vec2(0.085, -0.066), Vec2(0.096, -0.048), Vec2(0.078, -0.03), Vec2(0.098, -0.012), Vec2(0.098, 0.012), Vec2(0.078, 0.03), Vec2(0.096, 0.048), Vec2(0.085, 0.066), Vec2(0, 0.075)], segments: 20, Paint(Pal.coral, .fabric))
        b.warp(from: k) { p in Vec3(p.x, p.y * (1 + p.z * 2.4), -0.19 + p.z * 1.36) }
        b.blend(from: k, Pal.coralDark) { p, _ in simd_length(Vec2(p.x, (p.z + 0.19) / 1.36)) < 0.086 ? 0.8 : 0 }
        let nozzle = T.translation(Vec3(0, 0, -0.30)) * .rotX(-.pi / 2)
        b.lathe([Vec2(0, -0.03), Vec2(0.05, -0.02), Vec2(0.046, 0.02), Vec2(0.026, 0.05), Vec2(0.022, 0.12), Vec2(0.034, 0.138), Vec2(0.034, 0.148), Vec2(0.02, 0.15), Vec2(0.012, 0.11), Vec2(0, 0.11)], segments: 14, Paint(Pal.brass, .metal), nozzle)
        b.occlude(0.07, strength: 0.6)
        return b
    }
}
