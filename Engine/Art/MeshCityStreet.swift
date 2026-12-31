import Foundation
import simd

private typealias T = simd_float4x4

/// What hangs, stands and lies about in the streets of Neverdusk. Signs are white glass: their instance tint gives the hue.
nonisolated extension CityKit {
    // MARK: Signs

    /// Tall sign, 1.2 x 5.4 m, for a wall on its right: pivot = middle of the wall edge, juts out to -Z, letters on both faces (±X).
    static func signTall(_ p: Picture, seed: Int) -> MeshBuilder {
        var k = CityKit(); let w: Float = 1.15, h: Float = 5.4, mid = Vec3(0, 0, -0.35 - w * 0.5)
        k.block(mid - Vec3(0.11, h * 0.5, w * 0.5), mid + Vec3(0.11, h * 0.5, w * 0.5), dark, bevel: 0.03)
        for y in [h * 0.5, -h * 0.5] { k.block(mid + Vec3(-0.15, y - 0.05, -w * 0.5 - 0.04), mid + Vec3(0.15, y + 0.05, w * 0.5 + 0.04), iron, bevel: 0.02) }
        for y in [h * 0.38, -h * 0.38] { k.rod(Vec3(0, y, 0), Vec3(0, y, -0.4), 0.05, iron); k.rod(Vec3(0, y + 0.4, 0), Vec3(0, y, -0.4), 0.02, iron, sides: 4) }
        for s in [Float(-1), 1] {
            let t = T.trs(mid + Vec3(s * 0.15, 0, 0), yaw: -s * .pi / 2)
            k.write(picture(p), at: Vec3(0, h * 0.5 - 0.62, 0), size: Vec2(0.84, 0.84), r: 0.026, neon(2.6), t)
            for i in 0..<4 { k.write(letter(seed + i * 3), at: Vec3(0, h * 0.5 - 1.72 - Float(i) * 0.98, 0), size: Vec2(0.80, 0.72), r: 0.030, neon(2.4), t) }
            k.write([[Vec2(-0.5, -0.5), Vec2(0.5, -0.5), Vec2(0.5, 0.5), Vec2(-0.5, 0.5), Vec2(-0.5, -0.5)]], at: .zero, size: Vec2(w - 0.06, h - 0.10), r: 0.016, neon(1.1), t)
        }
        return k.done(shade: 0)
    }
    /// Wide sign, 3.8 x 0.9 m, flat on a wall or over a shop: pivot = middle of its back, faces -Z.
    static func signWide(_ p: Picture, seed: Int) -> MeshBuilder {
        var k = CityKit()
        k.block(Vec3(-1.9, -0.45, -0.16), Vec3(1.9, 0.45, 0), dark, bevel: 0.03); k.block(Vec3(-1.96, 0.42, -0.24), Vec3(1.96, 0.49, 0), iron, bevel: 0.01)
        k.write(picture(p), at: Vec3(1.42, 0, -0.2), size: Vec2(0.66, 0.66), r: 0.022, neon(2.6)); for i in 0..<5 { k.write(letter(seed + i * 2), at: Vec3(0.62 - Float(i) * 0.6, 0, -0.2), size: Vec2(0.50, 0.58), r: 0.024, neon(2.3)) }
        k.write([[Vec2(-1.8, -0.39), Vec2(1.8, -0.39)]], at: Vec3(0, 0, -0.2), size: Vec2(1, 1), r: 0.014, neon(1.3))
        return k.done(shade: 0)
    }
    /// Round sign on a bracket, 1.3 m across: pivot on the wall, juts out to -Z, shows on ±X.
    static func signRound(_ p: Picture) -> MeshBuilder {
        var k = CityKit(); let c = Vec3(0, 0, -1.0)
        k.b.lathe([Vec2(0, -0.09), Vec2(0.62, -0.09), Vec2(0.66, -0.05), Vec2(0.66, 0.05), Vec2(0.62, 0.09), Vec2(0, 0.09)], segments: 22, dark, .translation(c) * .rotZ(.pi / 2))
        k.rod(Vec3(0, 0.72, 0), Vec3(0, 0.72, -1.1), 0.035, iron); k.rod(Vec3(0, 0.72, -1), Vec3(0, 0.6, -1), 0.03, iron); k.rod(Vec3(0, 0.2, 0), Vec3(0, 0.72, -0.5), 0.02, iron, sides: 4)
        for s in [Float(-1), 1] {
            let t = T.trs(c + Vec3(s * 0.12, 0, 0), yaw: -s * .pi / 2)
            k.write(picture(p), at: .zero, size: Vec2(0.82, 0.82), r: 0.026, neon(2.5), t); k.write([(0...20).map { let a = Float($0) / 10 * .pi; return Vec2(cos(a), sin(a)) * 0.57 }], at: .zero, size: Vec2(1, 1), r: 0.018, neon(1.6), t)
        }
        return k.done(shade: 0)
    }
    /// Straight run of tube, 5 m along X, for ledges and awnings. Pivot = middle.
    static func strip() -> MeshBuilder {
        var k = CityKit(); k.block(Vec3(-2.5, 0.02, -0.05), Vec3(2.5, 0.09, 0.05), dark, bevel: 0); k.rod(Vec3(-2.45, 0, -0.03), Vec3(2.45, 0, -0.03), 0.028, neon(2.0), sides: 5); return k.done(shade: 0)
    }

    // MARK: Overhead

    /// Striped awning, 4.4 m wide, 1.7 m deep, hangs from the wall at y 0 down to -0.7; pivot = middle of the wall line, slopes to -Z.
    static func awning() -> MeshBuilder {
        var k = CityKit(); let n = 11, stripes: [Paint] = [cloth(0x6F4640), cloth(0x8C8474)]
        for i in 0..<n {
            let x0 = 2.2 - 4.4 * Float(i) / Float(n), x1 = 2.2 - 4.4 * Float(i + 1) / Float(n); var m = MeshData()
            let prof: [(Vec2, Vec3)] = [(Vec2(0, 0), Vec3(0, 1, -0.3)), (Vec2(-0.9, -0.22), Vec3(0, 1, -0.4)), (Vec2(-1.62, -0.52), Vec3(0, 0.8, -0.7)), (Vec2(-1.70, -0.60), Vec3(0, 0.2, -1)), (Vec2(-1.70, -0.86), Vec3(0, 0, -1))]
            for (q, nn) in prof { for x in [x0, x1] { m.vertices.append(MeshBuilder.vertex(Vec3(x, q.y, q.x), nn.unit, stripes[i % 2])) } }
            for j in 0..<UInt32(prof.count - 1) { let a = j * 2; m.indices += [a, a + 1, a + 2, a + 1, a + 3, a + 2] }
            k.b.add(m)
        }
        for s in [Float(-1), 1] { k.rod(Vec3(s * 2.15, -0.05, 0), Vec3(s * 2.15, -0.6, -1.66), 0.022, iron, sides: 4); k.rod(Vec3(s * 2.15, -1.0, 0), Vec3(s * 2.15, -0.6, -1.66), 0.022, iron, sides: 4) }
        k.rod(Vec3(-2.18, -0.6, -1.66), Vec3(2.18, -0.6, -1.66), 0.025, iron, sides: 5)
        return k.done(shade: 0)
    }
    /// Bundle of cables across a street: 10 m along Z between two hooks at y 0, sagging about 0.9; one carries small bulbs.
    static func cables() -> MeshBuilder {
        var k = CityKit()
        for (i, (x, sag, r)) in [(Float(0), Float(0.8), Float(0.035)), (0.12, 1.0, 0.022), (-0.10, 0.62, 0.018), (0.05, 1.25, 0.014)].enumerated() {
            let line = (0...12).map { let t = Float($0) / 12; return Vec3(x * (0.3 + 4 * t * (1 - t)), -sag * 4 * t * (1 - t), 5 - 10 * t) }
            k.b.tube(line, radii: line.map { _ in r }, segments: 4, rubber); if i == 3 { for p in line[1..<12] { k.b.bead(0.05, warm(2.6), .translation(p - Vec3(0, 0.06, 0))) } }
        }
        for s in [Float(-1), 1] { k.block(Vec3(-0.16, -0.12, s * 5 - 0.08), Vec3(0.16, 0.12, s * 5 + 0.08), iron, bevel: 0.02) }
        return k.done(shade: 0)
    }
    /// Washing across an alley: 7 m along X, line at y 0.
    static func laundry() -> MeshBuilder { var k = CityKit(); k.wash(from: Vec3(-3.5, 0, 0), to: Vec3(3.5, 0, 0), pieces: 9, seed: 11); return k.done(shade: 0) }

    // MARK: Standing about

    /// Bent street lamp, 3.8 m; the warm light is at (0, 3.25, -0.75).
    static func lamp() -> MeshBuilder {
        var k = CityKit()
        k.b.lathe([Vec2(0, 0), Vec2(0.20, 0), Vec2(0.20, 0.12), Vec2(0.10, 0.22), Vec2(0.06, 0.6), Vec2(0, 0.6)], segments: 10, iron); k.b.limb([Vec3(0, 0.5, 0), Vec3(0, 2.8, 0), Vec3(0, 3.65, -0.2), Vec3(0, 3.62, -0.75)], [0.06, 0.045, 0.035], steps: 10, segments: 7, iron)
        k.b.lathe([Vec2(0.10, 3.60), Vec2(0.34, 3.36), Vec2(0.36, 3.30), Vec2(0.32, 3.31), Vec2(0.08, 3.52)], segments: 14, rust, .translation(Vec3(0, 0, -0.75))); k.b.puff(Vec3(0.17, 0.14, 0.17), 4, warm(4.5), .translation(Vec3(0, 3.32, -0.75)))
        k.block(Vec3(-0.07, 1.2, -0.10), Vec3(0.07, 1.5, -0.04), pale, bevel: 0.01)
        return k.done(shade: 0.2, ground: 0.2)
    }
    /// Market stall with a cloth roof, 2.8 m wide, open to -Z, lit from its own rafters.
    static func stall() -> MeshBuilder {
        var k = CityKit()
        for s in [Float(-1), 1] { for z in [Float(-0.7), 0.8] { k.rod(Vec3(s * 1.3, 0, z), Vec3(s * 1.3, z < 0 ? 2.25 : 2.6, z), 0.035, iron) } }
        k.block(Vec3(-1.35, 0, -0.75), Vec3(1.35, 0.85, 0.05), rust, bevel: 0.03); k.block(Vec3(-1.42, 0.85, -0.84), Vec3(1.42, 0.92, 0.1), pale, bevel: 0.02); k.block(Vec3(-1.3, 0.9, 0.55), Vec3(1.3, 1.7, 0.8), oak, bevel: 0.03)
        var m = MeshData(); for i in 0...8 { let x = 1.55 - 3.1 * Float(i) / 8; for z in 0...3 { let t = Float(z) / 3, d = 0.10 * sin(Float(i) / 8 * 4 * .pi) * (0.4 + t); m.vertices.append(MeshBuilder.vertex(Vec3(x, 2.70 - 0.45 * t - 0.12 * sin(t * .pi) + d, 0.95 - 2.1 * t), Vec3(0, 1, -0.25).unit, cloth(i / 2 % 2 == 0 ? 0x4F6A68 : 0x3F5458))) } }
        for i in 0..<UInt32(8) { for z in 0..<UInt32(3) { let a = i * 4 + z; m.indices += [a, a + 1, a + 4, a + 1, a + 5, a + 4] } }; k.b.add(m)
        for (i, x) in [Float(-1.0), -0.55, 0.0, 0.5, 0.98].enumerated() {
            let c = [cloth(0xB0703C), cloth(0x7E8C4A), pale, cloth(0x8E4A3C), brass][i]
            if i % 2 == 0 { k.b.lathe([Vec2(0, 0), Vec2(0.17, 0), Vec2(0.21, 0.14), Vec2(0.19, 0.14), Vec2(0, 0.10)], segments: 10, rust, .translation(Vec3(x, 0.92, -0.45))); for j in 0..<5 { k.b.puff(Vec3(0.055, 0.05, 0.055), 2, c, .translation(Vec3(x + 0.08 * cos(Float(j) * 1.3), 1.06, -0.45 + 0.08 * sin(Float(j) * 1.3)))) } }
            else { k.b.lathe([Vec2(0, 0), Vec2(0.09, 0), Vec2(0.10, 0.22), Vec2(0.05, 0.30), Vec2(0.055, 0.35), Vec2(0, 0.35)], segments: 9, c, .translation(Vec3(x, 0.92, -0.4))) }
        }
        for x in [Float(-0.8), 0.1, 0.9] { k.rod(Vec3(x, 2.3, -0.3), Vec3(x, 1.95, -0.3), 0.008, rubber, sides: 3); k.b.puff(Vec3(0.09, 0.11, 0.09), 3, warm(4), .translation(Vec3(x, 1.86, -0.3))) }
        return k.done(shade: 0.3, ground: 0.2)
    }
    /// Pile of crates, about 1.9 x 1.2 x 1.4.
    static func crates() -> MeshBuilder {
        var k = CityKit()
        for (i, (c, s, yaw)) in [(Vec3(-0.45, 0.36, 0.1), Float(0.72), Float(0.1)), (Vec3(0.42, 0.3, 0), 0.6, -0.2), (Vec3(-0.3, 1.0, 0.12), 0.54, 0.5)].enumerated() {
            let t = T.trs(c, yaw: yaw); k.b.box(Vec3(s, s, s), bevel: 0.02, [oak, plum, oak][i], t)
            for y in [Float(-0.4), 0, 0.4] { for z in [Float(-1), 1] { k.b.box(Vec3(s + 0.03, s * 0.2, 0.03), bevel: 0, cloth(0x6B5842).with(.wood), t * .translation(Vec3(0, y * s, z * s * 0.5))); k.b.box(Vec3(0.03, s * 0.2, s + 0.03), bevel: 0, cloth(0x6B5842).with(.wood), t * .translation(Vec3(z * s * 0.5, y * s, 0))) } }
        }
        k.b.lathe([Vec2(0, 0), Vec2(0.2, 0), Vec2(0.24, 0.3), Vec2(0.2, 0.62), Vec2(0, 0.62)], segments: 10, copper, .translation(Vec3(0.85, 0, -0.35)))
        return k.done(shade: 0.25, ground: 0.2)
    }
    /// Machine that sells small bottles of light, 2 m tall.
    static func vending() -> MeshBuilder {
        var k = CityKit(); let f: Float = -0.36
        k.b.softBox(Vec3(1.0, 1.95, 0.72), round: 0.07, cloth(0x3F565C).with(.matte), .translation(Vec3(0, 1.0, 0))); k.block(Vec3(-0.42, 0.75, f - 0.03), Vec3(0.42, 1.78, f + 0.05), dark, bevel: 0.02)
        for y in 0..<3 { for x in 0..<5 { let p = Vec3(-0.32 + Float(x) * 0.16, 0.84 + Float(y) * 0.31, f - 0.05); k.b.lathe([Vec2(0, 0), Vec2(0.045, 0), Vec2(0.05, 0.11), Vec2(0.02, 0.16), Vec2(0, 0.18)], segments: 6, Paint([Pal.hex(0xFFC46A), Pal.hex(0xFFE2A8), Pal.hex(0x9FE3D2)][(x + y * 2) % 3], .glow, emissive: 1.5), .translation(p)) } }
        k.block(Vec3(-0.3, 0.32, f - 0.03), Vec3(0.3, 0.52, f + 0.02), dark, bevel: 0.02); k.block(Vec3(-0.42, 1.80, f - 0.04), Vec3(0.42, 1.92, f), Paint(Pal.hex(0xBFEDE2), .glow, emissive: 1.4), bevel: 0.01)
        return k.done(shade: 0.2, ground: 0.2)
    }
    /// Railing, 2.5 m along X, 1.05 m high.
    static func rail() -> MeshBuilder {
        var k = CityKit(); k.block(Vec3(-1.25, 0.98, -0.04), Vec3(1.25, 1.05, 0.04), iron, bevel: 0.015); k.block(Vec3(-1.25, 0.12, -0.02), Vec3(1.25, 0.17, 0.02), iron, bevel: 0)
        for i in 0..<10 { let x = -1.125 + Float(i) * 0.25; k.rod(Vec3(x, 0.15, 0), Vec3(x, 1.0, 0), 0.013, iron, sides: 3) }
        for s in [Float(-1), 1] { k.block(Vec3(s * 1.22 - 0.04, 0, -0.04), Vec3(s * 1.22 + 0.04, 1.12, 0.04), iron, bevel: 0.01) }
        return k.done(shade: 0)
    }
    /// Long planter, 2.4 m, waist high, overflowing.
    static func planter() -> MeshBuilder {
        var k = CityKit(); k.block(Vec3(-1.2, 0, -0.35), Vec3(1.2, 0.5, 0.35), clay, bevel: 0.04); k.block(Vec3(-1.1, 0.42, -0.26), Vec3(1.1, 0.52, 0.26), Paint(Pal.hex(0x2A221E)), bevel: 0)
        for i in 0..<34 { let h = Noise.hash(Int32(i), 5, 1), g = Noise.hash(Int32(i), 5, 2), x = -1.05 + 2.1 * (Float(i) + 0.5 * h) / 34; k.b.blade(0.4 + 0.5 * h, [0.02, 0.07, 0.05, 0.01], curl: 0.3 + 0.4 * g, i % 3 == 0 ? leafDark : leaf, .translation(Vec3(x, 0.48, -0.15 + 0.3 * g)) * .rotY(h * 6.28) * .rotX(-0.15 - 0.6 * g)) }
        for i in 0..<9 { let h = Noise.hash(Int32(i), 6, 1); k.b.puff(Vec3(0.05, 0.045, 0.05), 2, cloth([0xC98A78, 0xD8C39A, 0x9A84A8][i % 3]), .translation(Vec3(-1 + 0.24 * Float(i), 0.75 + 0.25 * h, -0.15 + 0.3 * h))) }
        return k.done(shade: 0.2)
    }
    /// Parasol over a café table with two stools, 2.4 m across.
    static func parasol() -> MeshBuilder {
        var k = CityKit(); k.rod(Vec3(0, 0, 0), Vec3(0, 2.3, 0), 0.03, iron); k.b.lathe([Vec2(0, 2.42), Vec2(0.6, 2.26), Vec2(1.2, 1.95), Vec2(1.2, 1.84), Vec2(1.14, 1.93), Vec2(0.5, 2.18), Vec2(0, 2.28)].reversed(), segments: 12, cloth(0x8A6A3E))
        k.b.lathe([Vec2(0, 0.72), Vec2(0.46, 0.72), Vec2(0.47, 0.77), Vec2(0, 0.77)], segments: 16, pale); k.b.lathe([Vec2(0, 0), Vec2(0.28, 0), Vec2(0.28, 0.05), Vec2(0, 0.08)], segments: 12, iron)
        for s in [Float(-1), 1] { k.b.lathe([Vec2(0, 0), Vec2(0.16, 0), Vec2(0.13, 0.42), Vec2(0.19, 0.45), Vec2(0, 0.48)], segments: 10, rust, .translation(Vec3(s * 0.75, 0, 0.1))) }
        k.b.puff(Vec3(0.06, 0.08, 0.06), 3, warm(4), .translation(Vec3(0, 0.86, -0.12))); k.b.puff(Vec3(0.10, 0.03, 0.10), 3, warm(1.2), .translation(Vec3(0, 1.9, 0)))
        return k.done(shade: 0.25, ground: 0.15)
    }
    /// Steaming vent: a grate box, 1.2 x 0.35 x 0.8. `City` puts steam on it.
    static func vent() -> MeshBuilder {
        var k = CityKit(); k.block(Vec3(-0.6, 0, -0.4), Vec3(0.6, 0.3, 0.4), iron, bevel: 0.03); for i in 0..<7 { k.block(Vec3(-0.52, 0.3, -0.33 + Float(i) * 0.1), Vec3(0.52, 0.34, -0.28 + Float(i) * 0.1), dark, bevel: 0) }
        return k.done(shade: 0.2, ground: 0.15)
    }
}
