import Foundation
import simd

private typealias T = simd_float4x4

/// Pickups and projectiles: tiny, bright, readable from a distance.
nonisolated extension MeshLibrary {
    /// A seed of light: plump, smooth and warm, hanging from a tuft of down.
    private static func seed(_ b: inout MeshBuilder, _ r: Float, long: Float, hairs: Int, _ t: simd_float4x4) {
        let k = b.mark
        b.lathe([Vec2(0, -1), Vec2(0.42, -0.90), Vec2(0.82, -0.56), Vec2(1, -0.12), Vec2(0.86, 0.34), Vec2(0.50, 0.74), Vec2(0.18, 1.02), Vec2(0, 1.12)].map { Vec2($0.x * r, $0.y * r * long) }, segments: 12, Paint(Pal.amberLight, .glow, emissive: 0.42), t)
        for i in k..<b.mark { let h = (t.inverse * Vec4(b.mesh.vertices[i].position.xyz, 1)).y / (r * long); b.mesh.vertices[i].color = Vec4(lerp(Pal.hex(0xFFD98A), Pal.hex(0xE8862C), smoothstep01(h * 0.55 + 0.45)), b.mesh.vertices[i].color.w) }
        let stalk = r * (long * 1.05 + 0.75), fluff = Paint(Pal.hex(0xE9C68E), .fabric, emissive: 0.12)
        b.limb([Vec3(0, r * long, 0), Vec3(0, stalk, 0)], [r * 0.10, r * 0.07], steps: 1, segments: 5, fluff, t)
        for i in 0..<hairs { b.blade(r * 1.7, [r * 0.05, r * 0.07, r * 0.20, r * 0.06], curl: -0.5, fluff, tip: Pal.cream, t * .translation(Vec3(0, stalk, 0)) * .rotY(Float(i) / Float(hairs) * 2 * .pi) * .rotX(1.0)) }
    }
    static func glimmer() -> MeshBuilder {
        var b = MeshBuilder(); seed(&b, 0.092, long: 1.3, hairs: 8, .translation(Vec3(0, -0.07, 0))); return b
    }
    /// A whole seed-head: a glowing heart with a ring of seeds about to let go.
    static func bigGlimmer() -> MeshBuilder {
        var b = MeshBuilder()
        b.puff(Vec3(repeating: 0.15), 4, Paint(Pal.hex(0xFFC76A), .glow, emissive: 0.5))
        for i in 0..<14 {
            let y = 1 - 2 * (Float(i) + 0.5) / 14, a = Float(i) * 2.39996, s = sqrt(1 - y * y), d = Vec3(cos(a) * s, y, sin(a) * s)
            seed(&b, 0.052, long: 1.5, hairs: 5, .translation(d * 0.235) * .alignUp(d))
        }
        return b
    }
    static func petal() -> MeshBuilder {
        var b = MeshBuilder()
        // A cupped, notched blossom petal on a tiny calyx.
        let half: [Vec2] = [Vec2(0.03, -0.17), Vec2(0.09, -0.11), Vec2(0.15, -0.02), Vec2(0.175, 0.075), Vec2(0.15, 0.165), Vec2(0.09, 0.21), Vec2(0.035, 0.195)]
        let outline = half + [Vec2(0, 0.155)] + half.reversed().map { Vec2(-$0.x, $0.y) }
        b.slab(outline, depth: 0.06, bevel: 0.028, dome: 0.035, Paint(Pal.hex(0xFF7FA8), .foliage, emissive: 0.3))
        b.ramp(from: 0, Pal.hex(0xFFF2D8), Pal.hex(0xFF5F95), -0.18, 0.12)
        b.warp(from: 0) { p in Vec3(p.x, p.y, p.z + (p.x * p.x + p.y * p.y * 0.6) * 2.2 - 0.03) }
        for i in 0..<3 { b.blade(0.11, [0.012, 0.03, 0.02, 0], curl: 0.9, Paint(Pal.leaf, .foliage, emissive: 0.15), tip: Pal.leafLight, .translation(Vec3(0, -0.195, 0.05)) * .rotY(Float(i) * 2.1 + 0.4) * .rotX(0.35)) }
        b.puff(Vec3(0.032, 0.03, 0.032), 2, Paint(Pal.leaf, .foliage), .translation(Vec3(0, -0.195, 0.05)))
        return b
    }
    static func emberShot() -> MeshBuilder {
        var b = MeshBuilder()
        b.puff(Vec3(repeating: 0.105), 3, Paint(Pal.hex(0xFFD977), .glow, emissive: 3))
        var rng = SeededRandom(3)
        for i in 0..<13 {
            let y = 1 - 2 * (Float(i) + 0.5) / 13, a = Float(i) * 2.39996, r = sqrt(1 - y * y), d = Vec3(cos(a) * r, y, sin(a) * r), side = simd_cross(d, Vec3(0.3, 1, 0.2)).unit
            b.spike(d * 0.06, d * rng.range(0.15, 0.19) + side * 0.025, 0.058, bend: -side * 0.02, segments: 5, Paint(Pal.hex(0xFFA62B), .glow, emissive: 2.4), tip: Pal.hex(0xFF4A12))
        }
        return b
    }
    static func burstSeed() -> MeshBuilder {
        var b = MeshBuilder()
        b.puff(Vec3(0.145, 0.155, 0.145), 6, Paint(Pal.hex(0x5C8A3A), .wood), .translation(Vec3(0, -0.045, 0))) { d in 1 + 0.045 * cos(atan2(d.z, d.x) * 6) * (1 - d.y * d.y) }
        b.ramp(from: 0, Pal.hex(0x2F5A34), Pal.hex(0x9CC24E), -0.2, 0.1)
        b.blend(from: 0, Pal.hex(0xFF8A2A), emissive: 2.2) { p, _ in 1 - smoothstep01((abs(sin(atan2(p.z, p.x) * 3)) - 0.06) / 0.2) - smoothstep01((abs(p.y + 0.045) - 0.07) / 0.05) }
        acornCap(&b, radius: 0.105, height: 0.065, rows: 2, count: 6, .translation(Vec3(0, 0.075, 0)))
        b.limb([Vec3(0, 0.12, 0), Vec3(0.012, 0.165, 0), Vec3(0.045, 0.19, 0.01)], [0.014, 0.01], steps: 4, segments: 5, Paint(Pal.rope, .fabric))
        b.puff(Vec3(repeating: 0.022), 2, Paint(Pal.hex(0xFFE9A0), .glow, emissive: 4), .translation(Vec3(0.055, 0.195, 0.012)))
        return b
    }
    static func gloamShot() -> MeshBuilder {
        var b = MeshBuilder()
        b.puff(Vec3(repeating: 0.10), 5, Paint(Pal.ink, .glow)) { d in 1 + 0.12 * Noise.value(d * 3 + 5) }
        b.blend(from: 0, Pal.magenta, emissive: 3) { p, _ in smoothstep01(Noise.value(p * 16 + 2) * 3 - 0.35) }
        for i in 0..<9 {
            let y = 1 - 2 * (Float(i) + 0.5) / 9, a = Float(i) * 2.39996, r = sqrt(1 - y * y), d = Vec3(cos(a) * r, y, sin(a) * r), side = simd_cross(d, .up).unit
            b.spike(d * 0.07, d * 0.155 + side * 0.03, 0.045, bend: side * -0.018, segments: 5, Paint(Pal.ink, .glow), tip: Pal.magenta)
        }
        return b
    }
}
