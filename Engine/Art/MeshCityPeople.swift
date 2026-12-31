import Foundation
import simd

/// Passers-by of Neverdusk: long coats to the ankle, so that a bob and a lean are all the walk they need. The coat takes the instance tint.
nonisolated extension CityKit {
    enum Walker { case umbrella, hood, porter }

    /// Pivot = ground, faces -Z. Umbrella 1.9 m tall in all, hood 1.15, porter 1.55.
    static func walker(_ who: Walker) -> MeshBuilder {
        var b = MeshBuilder(); let coat = Paint(Vec3(0.30, 0.30, 0.32), .fabric), skin = Paint(Pal.hex(0xD9B79A), .skin), boot = Paint(Pal.hex(0x1D1B20), .leather), s: Float = who == .hood ? 0.74 : 1
        for x in [Float(-0.085), 0.085] { b.puff(Vec3(0.075, 0.06, 0.12) * s, 2, boot, .translation(Vec3(x * s, 0.05, -0.03))) }
        b.lathe([Vec2(0, 0.10), Vec2(0.27, 0.11), Vec2(0.245, 0.36), Vec2(0.20, 0.72), Vec2(0.215, 0.96), Vec2(0.155, 1.10), Vec2(0.07, 1.14), Vec2(0, 1.14)].map { $0 * s }, segments: 11, coat)
        let head = Vec3(0, 1.27 * s, -0.02)
        b.puff(Vec3(repeating: 0.135) * lerp(s, 1, 0.4), 3, skin, .translation(head))
        for x in [Float(-1), 1] { b.puff(Vec3(0.016, 0.022, 0.010), 2, Paint(Pal.inkDark), .translation(head + Vec3(0.05 * x, 0.005, -0.13) * lerp(s, 1, 0.4))) }
        for x in [Float(-1), 1] { b.limb([Vec3(0.17 * x, 1.0, 0) * s, Vec3(0.235 * x, 0.78, -0.05) * s, Vec3(0.15 * x, 0.68 + (who == .umbrella && x > 0 ? 0.24 : 0), -0.2) * s], [0.075, 0.068, 0.05], steps: 4, segments: 6, coat) }
        switch who {
        case .umbrella:
            b.puff(Vec3(0.152, 0.155, 0.135), 3, Paint(Pal.hex(0x2A2430), .hair), .translation(head + Vec3(0, 0.03, 0.045)))
            b.limb([Vec3(0.13, 0.86, -0.22), Vec3(0.10, 1.80, -0.10)], [0.012, 0.012], steps: 1, segments: 5, iron)
            let top = simd_float4x4.translation(Vec3(0.10, 1.52, -0.10)) * .rotX(0.10)
            b.lathe([Vec2(0, 0.40), Vec2(0.05, 0.36), Vec2(0.30, 0.29), Vec2(0.52, 0.15), Vec2(0.63, 0), Vec2(0.50, 0.12), Vec2(0.28, 0.25), Vec2(0, 0.32)].reversed(), segments: 9, Paint(Vec3(0.40, 0.40, 0.44), .fabric), top)
            b.ring(0.625, 0.010, segments: 18, sides: 4, warm(0.9), top)                                       // piping that shows them to the carriers
        case .hood:
            b.lathe([Vec2(0.135, -0.13), Vec2(0.185, -0.02), Vec2(0.165, 0.12), Vec2(0.07, 0.21), Vec2(0, 0.24)], segments: 10, coat, .translation(head + Vec3(0, -0.02, 0.045)) * .rotX(0.22))
            b.box(Vec3(0.10, 0.18, 0.20), bevel: 0.02, cloth(0x7A5C3E), .translation(Vec3(0.18, 0.45, 0))); b.puff(Vec3(0.035, 0.05, 0.035), 2, warm(1.8), .translation(Vec3(-0.12, 0.44, -0.2)))
        case .porter:
            b.lathe([Vec2(0, 0.11), Vec2(0.08, 0.10), Vec2(0.13, 0.03), Vec2(0.24, 0), Vec2(0.13, 0.015), Vec2(0, 0.02)].reversed(), segments: 11, cloth(0x4A4038), .translation(head + Vec3(0, 0.07, 0)) * .rotX(-0.08))
            for (i, w) in [Float(0.30), 0.26, 0.20].enumerated() { let y = 0.62 + Float(i) * 0.27; b.box(Vec3(w * 2, 0.25, 0.30), bevel: 0.02, [cloth(0x7C6A50), cloth(0x5E6E70), cloth(0x8A5A46)][i], .trs(Vec3(0.02 * Float(i - 1), y + 0.12, 0.34), yaw: 0.12 * Float(i - 1))) }
            b.puff(Vec3(0.04, 0.05, 0.04), 2, warm(1.8), .translation(Vec3(0.24, 1.36, 0.34)))
        }
        b.occlude(0.12, strength: 0.4)
        return b
    }

    /// A length of stolen sign that a Gloam has wound itself into: reach 1 at the middle, half a turn more than once round, the loose end up over its head in a hook. Takes the tint.
    static func gloamTube() -> MeshBuilder {
        var b = MeshBuilder()
        let coil: [Vec3] = (0...26).map { i in let t = Float(i) / 26, a = .pi * (1 - 3.1 * (1 - t)), r = 1.02 - 0.12 * t * t; return Vec3(sin(a) * r, -0.56 + 0.62 * t, -cos(a) * r) }
        let end = coil[26], tail = coil + [end * Vec3(1.05, 1, 1.05) + Vec3(0, 0.55, 0), end * Vec3(0.75, 1, 0.75) + Vec3(0, 1.10, 0), end * Vec3(0.2, 1, 0.2) + Vec3(0, 1.28, 0), end * Vec3(-0.2, 1, -0.2) + Vec3(0, 1.02, 0)]
        b.limb(tail, [0.045], steps: 74, segments: 6, neon(2.6))
        for p in [coil[0], tail[30]] { b.puff(Vec3(repeating: 0.085), 2, iron, .translation(p)) }
        for i in [5, 13, 21] { b.puff(Vec3(0.075, 0.045, 0.075), 2, dark, .translation(coil[i])) }
        return b
    }
}
