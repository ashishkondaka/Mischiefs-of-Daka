import Foundation
import simd

private typealias T = simd_float4x4

/// Houses of Neverdusk: rooms of 5 x 3.2 x 5 m that are stacked like boxes, shops for the ground floor, roofs to finish them, and simple towers for the haze.
nonisolated extension CityKit {
    /// One floor. 0: long window and a cooler; 1: bay window with a hood; 2: balcony with washing and pots; 3: mostly wall, with pipes, for backs and dark blocks.
    static func home(_ kind: Int) -> MeshBuilder {
        var k = CityKit(); let f: Float = -2.42, wall = [slate, clay, plum, moss][kind]
        k.block(Vec3(-2.42, 0.1, f), Vec3(2.42, 3.2, 2.42), wall, bevel: 0.05)
        k.block(Vec3(-2.54, 0, -2.54), Vec3(2.54, 0.2, 2.54), trim, bevel: 0.03)
        for s in [Float(-1), 1] { k.block(Vec3(s * 2.36 - 0.14, 0.2, f - 0.07), Vec3(s * 2.36 + 0.14, 3.2, f + 0.2), trim, bevel: 0.02) }
        // Sides and back.
        for (i, x) in [Float(-1.25), 1.2].enumerated() {
            k.window(Vec3(2.42, 0.95, x), Vec2(0.95, 1.35), yaw: -.pi / 2, lit: 0.42); if i == 0 || kind != 3 { k.window(Vec3(-2.42, 0.95, x), Vec2(0.95, 1.35), yaw: .pi / 2, lit: 0.42) }
            k.window(Vec3(x, 1.0, 2.42), Vec2(1.1, 1.25), yaw: .pi, lit: 0.35)
        }
        // What the years added: pipes, a cooler, a meter, a patch of tin, a cable that nobody dares to remove.
        k.pipe([Vec3(2.5, 0, 0.1), Vec3(2.5, 3.2, 0.1)], 0.06, copper); k.pipe([Vec3(2.49, 0, 0.32), Vec3(2.49, 3.2, 0.32)], 0.035, rust); k.cooler(Vec3(-2.62, 2.35, -0.1), yaw: .pi / 2)
        for y in [Float(0.75), 2.55] { k.block(Vec3(2.40, y, -0.02), Vec3(2.58, y + 0.05, 0.42), iron, bevel: 0) }
        k.block(Vec3(2.40, 1.35, 0.52), Vec3(2.56, 1.85, 0.86), pale, bevel: 0.02); k.pipe([Vec3(2.5, 1.35, 0.68), Vec3(2.5, 0.9, 0.68), Vec3(2.5, 0.8, 0.4)], 0.018, rubber, sides: 4)
        k.block(Vec3(-2.62, 2.96, -2.4), Vec3(-2.44, 3.08, 2.4), copper, bevel: 0.03); k.pipe([Vec3(-2.53, 2.98, 2.25), Vec3(-2.53, 0, 2.25)], 0.05, copper)
        if kind == 1 { k.tin(Vec3(-0.02, 0.25, 2.42), Vec2(1.1, 2.7), yaw: .pi, rust) } else if kind == 3 { k.tin(Vec3(-2.42, 0.3, 1.2), Vec2(2.0, 2.55), yaw: .pi / 2, iron) }
        for (yaw, x) in [(Float.pi / 2, Float(-2.42)), (-.pi / 2, 2.42)] { k.seam(Vec3(x, 2.66, 0), Vec2(4.7, 0), yaw: yaw, wall) }; k.seam(Vec3(0, 2.66, 2.42), Vec2(4.7, 0), yaw: .pi, wall); k.seam(Vec3(0, 0.62, f), Vec2(4.4, 0), wall)
        if kind != 1 { k.seam(Vec3(0.45, 0.2, 2.42), Vec2(0, 2.46), yaw: .pi, wall); k.bricks(Vec3([0.0, 0, -0.1, -0.05][kind], [1.5, 0, 0.3, 1.3][kind], 2.42), 3, 7, yaw: .pi, seed: 60 + kind, wall) }
        k.bricks(Vec3(-2.42, 0.22, [-1.6, -0.3, 0.2, -0.2][kind]), 5, 6, yaw: .pi / 2, seed: 70 + kind, wall); k.bricks(Vec3(2.42, 0.25, [1.4, -1.5, -1.75, -0.6][kind]), 4, 5, yaw: -.pi / 2, seed: 80 + kind, wall)
        k.pipe([Vec3(-2.2, 3.1, 2.5), Vec3(-0.9, 2.78, 2.52), Vec3(0.6, 2.86, 2.52), Vec3(2.2, 3.1, 2.5)], 0.016, rubber, sides: 4)
        switch kind {
        case 0:
            k.block(Vec3(-2.2, 0.2, f - 0.045), Vec3(2.2, 0.72, f), Paint(Pal.hex(0x3F5552), .matte), bevel: 0.015); for i in 0..<9 { let x = -2.0 + Float(i) * 0.5; k.block(Vec3(x - 0.012, 0.2, f - 0.05), Vec3(x + 0.012, 0.72, f), dark, bevel: 0) }
            k.window(Vec3(0.55, 0.9, f), Vec2(2.9, 1.7), cells: Vec2(3, 1), lit: 0.62); k.window(Vec3(-1.6, 0.9, f), Vec2(0.75, 1.7), lit: 0.4)
            k.cooler(Vec3(-1.5, 0.55, f - 0.22)); k.pipe([Vec3(-1.95, 0.55, f - 0.12), Vec3(-2.12, 0.55, f - 0.12), Vec3(-2.12, 3.2, f - 0.1)], 0.03, rubber, sides: 5)
            k.block(Vec3(-1.05, 2.72, f - 0.5), Vec3(2.15, 2.78, f), trim, bevel: 0.01); for x in [Float(-0.9), 0.55, 2.0] { k.rod(Vec3(x, 2.4, f), Vec3(x, 2.72, f - 0.45), 0.018, iron, sides: 4) }
        case 1:
            k.block(Vec3(-1.5, 0.55, f - 0.75), Vec3(1.5, 0.85, f), trim, bevel: 0.04); k.block(Vec3(-1.6, 2.62, f - 0.85), Vec3(1.6, 2.8, f), wall, bevel: 0.05)
            k.window(Vec3(0, 0.85, f - 0.7), Vec2(2.86, 1.77), cells: Vec2(3, 1), lit: 0.75, sill: false)
            for s in [Float(-1), 1] { k.window(Vec3(s * 1.45, 0.85, f - 0.36), Vec2(0.66, 1.77), yaw: -s * .pi / 2, lit: 0.75, sill: false); k.rod(Vec3(s * 1.2, 0.55, f - 0.6), Vec3(s * 1.2, 0.1, f), 0.03, iron, sides: 4) }
            for s in [Float(-1), 1] { k.plant(Vec3(s * 2.0, 0.2, f - 0.02), 0.8, leaves: 6, seed: Int(s) + 3) }
            k.pipe([Vec3(2.08, 0.2, f - 0.1), Vec3(2.08, 3.2, f - 0.1)], 0.05, copper); k.pipe([Vec3(-2.1, 3.2, f - 0.1), Vec3(-2.1, 1.5, f - 0.1), Vec3(-2.42, 1.3, f - 0.1)], 0.04, rust)
        case 2:
            for i in 0..<4 { let x = [Float(-2.12), -0.68, 1.98, 2.14][i], w: Float = [0.2, 0.42, 0.12, 0.12][i]; k.block(Vec3(x - w * 0.5, 0.2, f - 0.05), Vec3(x + w * 0.5, 3.15, f), oak, bevel: 0.015) }
            k.window(Vec3(0.7, 0.22, f), Vec2(2.3, 2.25), cells: Vec2(2, 1), lit: 0.7, sill: false); k.window(Vec3(-1.45, 0.95, f), Vec2(1.1, 1.5), lit: 0.45)
            k.block(Vec3(-2.3, 0.02, f - 1.15), Vec3(2.3, 0.18, f), trim, bevel: 0.03); k.block(Vec3(-2.3, 1.02, f - 1.15), Vec3(2.3, 1.08, f - 1.08), iron, bevel: 0.01)
            for i in 0...11 { let x = -2.25 + Float(i) * 0.409; k.rod(Vec3(x, 0.18, f - 1.115), Vec3(x, 1.04, f - 1.115), 0.013, iron, sides: 3) }
            for s in [Float(-1), 1] { k.block(Vec3(s * 2.27 - 0.03, 1.02, f - 1.1), Vec3(s * 2.27 + 0.03, 1.08, f), iron, bevel: 0); k.rod(Vec3(s * 2.27, 0.1, f - 1.1), Vec3(s * 2.27, 2.3, f - 1.1), 0.02, iron, sides: 4) }
            k.wash(from: Vec3(-2.27, 2.25, f - 1.1), to: Vec3(2.27, 2.25, f - 1.1), pieces: 5, seed: 3, size: 0.75)
            for (i, x) in [Float(-1.9), -1.35, 1.95].enumerated() { k.plant(Vec3(x, 0.18, f - 0.8), 0.9 + 0.2 * Float(i % 2), leaves: 8, seed: i) }
        default:
            k.window(Vec3(-1.2, 1.1, f), Vec2(1.0, 1.2), lit: 0.3); k.window(Vec3(1.25, 1.1, f), Vec2(1.0, 1.2), lit: 0.3)
            for (i, x) in [Float(-0.32), -0.12, 0.12, 0.34].enumerated() { k.pipe([Vec3(x, 0, f - 0.09), Vec3(x, 1.4 + 0.3 * Float(i), f - 0.09), Vec3(x + 0.02, 3.2, f - 0.09)], [0.07, 0.045, 0.06, 0.03][i], [copper, rust, iron, rubber][i]) }
            for y in [Float(0.7), 2.4] { k.block(Vec3(-0.45, y, f - 0.19), Vec3(0.45, y + 0.06, f), iron, bevel: 0) }
            k.block(Vec3(0.55, 2.55, f - 0.3), Vec3(1.95, 3.0, f), pale, bevel: 0.03); for i in 0..<4 { k.block(Vec3(0.62, 2.62 + Float(i) * 0.09, f - 0.33), Vec3(1.88, 2.65 + Float(i) * 0.09, f - 0.28), dark, bevel: 0) }
        }
        return k.done()
    }
    /// House door, 0.86 x 1.75 m, with a small window and a lamp over it; `at` = foot of the wall.
    mutating func door(_ at: Vec3, yaw: Float = 0, _ paint: Paint) {
        let t = T.trs(at, yaw: yaw)
        for s in [Float(-1), 1] { b.box(Vec3(0.09, 1.88, 0.16), bevel: 0.02, Self.trim, t * .translation(Vec3(s * 0.475, 0.92, -0.05))) }
        b.box(Vec3(1.04, 0.10, 0.18), bevel: 0.02, Self.trim, t * .translation(Vec3(0, 1.82, -0.06))); b.box(Vec3(0.86, 1.75, 0.08), bevel: 0.01, paint, t * .translation(Vec3(0, 0.88, -0.02))); b.box(Vec3(1.1, 0.07, 0.34), bevel: 0.02, Self.pale, t * .translation(Vec3(0, 0, -0.14)))
        for y in [Float(0.32), 0.74] { b.box(Vec3(0.62, 0.30, 0.03), bevel: 0.012, paint, t * .translation(Vec3(0, y, -0.065))) }
        glass((t * Vec4(0.24, 1.12, -0.075, 1)).xyz, (t * Vec4(-0.48, 0, 0, 0)).xyz, Vec3(0, 0.42, 0), cells: Vec2(1, 1), .home, lit: 0.98, from: Vec2((at.x * 5).rounded() + 3, 7))
        b.puff(Vec3(0.022, 0.05, 0.03), 2, Self.brass, t * .translation(Vec3(-0.33, 0.86, -0.09))); b.box(Vec3(0.16, 0.05, 0.16), bevel: 0.01, Self.iron, t * .translation(Vec3(0, 2.0, -0.12))); b.puff(Vec3(0.055, 0.06, 0.055), 3, Self.warm(3), t * .translation(Vec3(0, 1.94, -0.13)))
    }
    /// Washing on a sagging line.
    mutating func wash(from a: Vec3, to c: Vec3, pieces n: Int, seed: Int, size: Float = 1) {
        let sag = (c - a).length * 0.05, d = (c - a).unit, side = simd_cross(d, .up).unit, hues: [UInt32] = [0xB9AE9C, 0x7C4A44, 0x55707A, 0xA98F5C, 0x8A8794, 0x5E6B58]
        func on(_ t: Float) -> Vec3 { lerp(a, c, t) - Vec3(0, sag * 4 * t * (1 - t), 0) }
        b.tube((0...6).map { on(Float($0) / 6) }, radii: Array(repeating: 0.010, count: 7), segments: 3, Self.rubber)
        for i in 0..<n {
            let h = Noise.hash(Int32(i), Int32(seed), 1), g = Noise.hash(Int32(i), Int32(seed), 2), t = (Float(i) + 0.5 + 0.3 * (h - 0.5)) / Float(n), w = (0.26 + 0.24 * g) * size, l = (0.55 + 0.6 * h) * size, p = on(t), paint = Self.cloth(hues[(i * 5 + seed) % 6])
            var m = MeshData()
            for y in 0...3 { for x in 0...3 {
                let u = Float(x) / 3 * 2 - 1, v = Float(y) / 3, wave = sin(u * 3 + h * 9) * 0.05 * v * size + 0.02
                var q = MeshBuilder.vertex(p + d * (u * w * (h > 0.6 ? 1 + 0.25 * v : 1)) + side * wave - Vec3(0, v * l, 0), side, paint); q.normal.w = v * 0.5; m.vertices.append(q)
            } }
            for y in 0..<3 { for x in 0..<3 { let i = UInt32(y * 4 + x); m.indices += [i, i + 1, i + 4, i + 1, i + 5, i + 4] } }
            b.add(m)
        }
    }

    /// Ground floor, 3.6 m high. Open: a lit counter with shelves behind; shut: a roller blind somebody has drawn on.
    static func shop(open: Bool) -> MeshBuilder {
        var k = CityKit(); let f: Float = -2.42
        k.block(Vec3(-2.42, 0, open ? f + 1.05 : f + 0.12), Vec3(2.42, 3.6, 2.42), open ? clay : slate, bevel: 0.05); k.block(Vec3(-2.54, 3.3, -2.6), Vec3(2.54, 3.62, 2.54), trim, bevel: 0.04)
        for s in [Float(-1), 1] { k.block(Vec3(s * 2.22 - 0.24, 0, f), Vec3(s * 2.22 + 0.24, 3.4, f + 1.2), open ? clay : slate, bevel: 0.04); k.window(Vec3(s * 2.42, 1.1, 0.9), Vec2(1.0, 1.3), yaw: -s * .pi / 2, lit: 0.5) }
        k.block(Vec3(-2.0, 2.68, f - 0.06), Vec3(2.0, 3.32, f + 0.2), dark, bevel: 0.03)
        k.window(Vec3(-1.2, 1.1, 2.42), Vec2(1.1, 1.25), yaw: .pi, lit: 0.4); k.door(Vec3(1.0, 0.05, 2.42), yaw: .pi, rust)
        let wall = open ? clay : slate; for (yaw, x) in [(Float.pi / 2, Float(-2.42)), (-.pi / 2, 2.42)] { k.seam(Vec3(x, 2.7, 0.5), Vec2(3.8, 0), yaw: yaw, wall); k.seam(Vec3(x, 0, -0.55), Vec2(0, 2.7), yaw: yaw, wall); k.bricks(Vec3(x, x < 0 ? 0.1 : 1.6, x < 0 ? 0.6 : 1.95), x < 0 ? 6 : 3, 7, yaw: yaw, seed: open ? 90 : 91, wall) }
        k.seam(Vec3(0, 2.7, 2.42), Vec2(4.7, 0), yaw: .pi, wall); k.bricks(Vec3(-1.7, 0.1, 2.42), 5, 7, yaw: .pi, seed: open ? 92 : 93, wall); k.bill(Vec3(2.0, 1.1, 2.42), 0.34, yaw: .pi, seed: open ? 13 : 6, lean: 0.05)
        if open {
            k.block(Vec3(-1.98, 2.55, f + 0.1), Vec3(1.98, 2.7, f + 1.1), trim, bevel: 0.02)
            k.glass(Vec3(1.98, 0.75, f + 1.02), Vec3(-3.96, 0, 0), Vec3(0, 1.8, 0), cells: Vec2(3, 1), .shop, lit: 0.95)
            k.block(Vec3(-1.98, 0, f + 0.9), Vec3(1.98, 0.78, f + 1.06), rust, bevel: 0.01)
            k.block(Vec3(-1.98, 0, f + 0.12), Vec3(1.1, 0.92, f + 0.55), clay, bevel: 0.03); k.block(Vec3(-2.0, 0.92, f - 0.02), Vec3(1.16, 1.0, f + 0.6), pale, bevel: 0.02)
            k.block(Vec3(-1.8, 2.50, f + 0.2), Vec3(1.8, 2.55, f + 0.3), warm(1.8), bevel: 0)
            for i in 0..<4 { k.b.lathe([Vec2(0, 0), Vec2(0.07, 0), Vec2(0.13, 0.10), Vec2(0.115, 0.10), Vec2(0, 0.05)], segments: 10, pale, .translation(Vec3(-1.7 + Float(i) * 0.32, 1.0, f + 0.25))) }
            for i in 0..<3 { let x = -1.5 + Float(i) * 0.95; k.rod(Vec3(x, 0, f - 0.42), Vec3(x, 0.55, f - 0.42), 0.03, iron); k.b.lathe([Vec2(0, 0.54), Vec2(0.17, 0.55), Vec2(0.18, 0.61), Vec2(0, 0.63)], segments: 10, cloth(0x7C4A44), .translation(Vec3(x, 0, f - 0.42))) }
        } else {
            for i in 0..<13 { let y = 0.12 + Float(i) * 0.195; k.block(Vec3(-1.98, y, f + 0.08), Vec3(0.9, y + 0.17, f + 0.16), iron, bevel: 0.02) }
            k.write(picture(.kettle), at: Vec3(-0.55, 1.4, f + 0.07), size: Vec2(1.0, 1.0), r: 0.016, cloth(0x9A8F80))
            k.door(Vec3(1.47, 0.05, f + 0.14), rust); k.block(Vec3(1.0, 2.0, f + 0.06), Vec3(1.94, 2.62, f + 0.2), slate, bevel: 0.01)
            k.block(Vec3(-2.0, 2.45, f - 0.02), Vec3(0.95, 2.68, f + 0.2), iron, bevel: 0.04); k.bill(Vec3(-2.22, 1.15, f), 0.36, seed: 3, lean: -0.05); k.bill(Vec3(2.22, 1.3, f), 0.34, seed: 9, lean: 0.04); k.bill(Vec3(2.25, 0.8, f), 0.30, seed: 14, lean: -0.08)
        }
        return k.done(shade: 0.4)
    }

    /// Lid for a stack, 5 x 5 m. 0: tank, aerial and coolers; 1: a kitchen garden under a string of bulbs.
    static func roof(garden: Bool) -> MeshBuilder {
        var k = CityKit(); let w: Float = 2.5
        k.block(Vec3(-w, 0, -w), Vec3(w, 0.16, w), slate, bevel: 0.03)
        for s in [Float(-1), 1] { k.block(Vec3(-w, 0.1, s * w - 0.1), Vec3(w, 0.72, s * w + 0.1), slate, bevel: 0.03); k.block(Vec3(s * w - 0.1, 0.1, -w), Vec3(s * w + 0.1, 0.72, w), slate, bevel: 0.03) }
        if garden {
            for (i, z) in [Float(-1.7), 0.1].enumerated() { k.block(Vec3(-1.9, 0.16, z - 0.4), Vec3(1.2, 0.62, z + 0.4), rust, bevel: 0.03); for j in 0..<6 { k.plant(Vec3(-1.6 + Float(j) * 0.5, 0.42, z), 1.2, leaves: 6, seed: i * 7 + j) } }
            for s in [Float(-1), 1] { k.rod(Vec3(s * 2.2, 0.16, 1.6), Vec3(s * 2.2, 2.7, 1.6), 0.04, iron); k.rod(Vec3(s * 2.2, 0.16, -2.2), Vec3(s * 2.2, 2.7, -2.2), 0.04, iron)
                let line = (0...8).map { let t = Float($0) / 8; return Vec3(s * 2.2, 2.65 - 0.5 * 4 * t * (1 - t), lerp(1.6, -2.2, t)) }; k.b.tube(line, radii: line.map { _ in 0.012 }, segments: 3, rubber); for p in line[1..<8] { k.b.bead(0.055, warm(2.2), .translation(p - Vec3(0, 0.07, 0))) } }
            k.block(Vec3(0.3, 0.16, 1.2), Vec3(1.9, 0.56, 1.75), clay, bevel: 0.03); k.block(Vec3(0.3, 0.5, 1.72), Vec3(1.9, 1.05, 1.82), clay, bevel: 0.03)
        } else {
            for (x, z) in [(Float(-1.5), Float(0.7)), (-0.3, 0.7), (-1.5, 1.9), (-0.3, 1.9)] { k.rod(Vec3(x, 0.1, z), Vec3(x, 1.2, z), 0.05, iron) }
            k.b.lathe([Vec2(0, 1.15), Vec2(0.85, 1.15), Vec2(0.88, 1.2), Vec2(0.88, 2.5), Vec2(0.8, 2.56), Vec2(0.3, 2.95), Vec2(0, 3.0)], segments: 16, rust, .translation(Vec3(-0.9, 0, 1.3))); for y in [Float(1.45), 2.2] { k.b.ring(0.89, 0.025, segments: 16, sides: 4, iron, .translation(Vec3(-0.9, y, 1.3))) }
            k.pipe([Vec3(-0.9, 1.2, 1.3), Vec3(-0.9, 0.3, 1.3), Vec3(0.6, 0.3, 1.3), Vec3(1.0, 0.16, 1.3)], 0.06, copper)
            k.cooler(Vec3(1.5, 0.55, -1.2), yaw: 0.0); k.cooler(Vec3(0.4, 0.55, -1.3), yaw: 0.1); k.block(Vec3(1.0, 0.1, 0.4), Vec3(2.1, 1.1, 1.7), pale, bevel: 0.04)
            k.rod(Vec3(1.9, 0.1, 2.1), Vec3(1.9, 4.6, 2.1), 0.03, iron); for (i, y) in [Float(3.2), 3.7, 4.2].enumerated() { k.rod(Vec3(1.9 - 0.7 + 0.15 * Float(i), y, 2.1), Vec3(1.9 + 0.7 - 0.15 * Float(i), y, 2.1), 0.014, iron, sides: 3) }
            k.b.bead(0.07, Paint(Pal.hex(0xFF6A4A), .glow, emissive: 3), .translation(Vec3(1.9, 4.68, 2.1)))
        }
        return k.done()
    }

    /// Eight-storey neighbour for the second row: 11 x 26 x 9 m, all four sides, no detail smaller than a hand rail.
    static func block() -> MeshBuilder {
        var k = CityKit(); let h: Float = 26, x: Float = 5.4, z: Float = 4.4
        k.block(Vec3(-x, -6, -z), Vec3(x, h, z), slate, bevel: 0.12)
        for s in [Float(-1), 1] {
            let lit: Float = 0.36
            for (a, w) in [(Float(-3.2), Float(3.6)), (2.6, 4.6)] {
                k.block(Vec3(a - w * 0.5 - 0.15, 1.0, s * z - 0.28), Vec3(a + w * 0.5 + 0.15, h - 1.2, s * z + 0.28), trim, bevel: 0.04)
                k.glass(Vec3(a - s * w * 0.5, 1.4, s * (z + 0.30)), Vec3(s * w, 0, 0), Vec3(0, h - 3, 0), cells: Vec2((w / 1.2).rounded(), 8), .tower, lit: lit, from: Vec2(a * 3 + 60, s * 20 + 60))
            }
            k.glass(Vec3(s * (x + 0.02), 1.4, s * 3.2), Vec3(0, 0, -s * 6.4), Vec3(0, h - 3, 0), cells: Vec2(5, 8), .tower, lit: lit, from: Vec2(90 + s * 10, 30))
        }
        for i in 1..<8 { let y = 1.4 + Float(i) * 2.875; k.block(Vec3(-x - 0.12, y - 0.10, -z - 0.45), Vec3(x + 0.12, y + 0.10, z + 0.45), trim, bevel: 0.02) }
        for (i, y) in [Float(6.9), 12.6, 15.5, 21.3].enumerated() { let s: Float = i % 2 == 0 ? 1 : -1; k.block(Vec3(s * 2.6 - 2.4, y, -z - 1.3), Vec3(s * 2.6 + 2.4, y + 0.9, -z - 0.4), [clay, plum, moss, rust][i], bevel: 0.04) }
        k.block(Vec3(-3.6, h, -2.6), Vec3(0.4, h + 2.2, 2.0), moss, bevel: 0.08); k.b.lathe([Vec2(0, h), Vec2(1.4, h), Vec2(1.4, h + 2.6), Vec2(0.4, h + 3.3), Vec2(0, h + 3.3)], segments: 14, rust, .translation(Vec3(2.9, 0, 0.6)))
        k.rod(Vec3(-3.2, h + 2, 1.6), Vec3(-3.2, h + 8, 1.6), 0.07, iron, sides: 5); k.b.bead(0.22, Paint(Pal.hex(0xFF6A4A), .glow, emissive: 4), .translation(Vec3(-3.2, h + 8.2, 1.6)))
        k.pipe([Vec3(x + 0.2, -6, -3.9), Vec3(x + 0.2, h, -3.9)], 0.18, copper)
        return k.done(shade: 0)
    }
    /// Tower for the haze, about 70 m, a few hundred triangles. 0: a stack of paper-lantern drums; 1: a seed pod on a stalk; 2: three leaning slabs.
    static func spire(_ kind: Int) -> MeshBuilder {
        var k = CityKit(); let beacon = Paint(Pal.hex(0xFF7A55), .glow, emissive: 5)
        switch kind {
        case 0:
            var y: Float = 0, r: Float = 9; k.b.lathe([Vec2(7, -30), Vec2(7, 0)], segments: 10, slate)
            for i in 0..<6 { let h = 13 - Float(i) * 1.1, n = r * 0.86; k.drum(r * 0.92, r, y + 0.8, y + h * 0.5, sides: 10, cells: Vec2(4, 3), lit: 0.34, turn: Float(i)); k.drum(r, n * 0.9, y + h * 0.5, y + h - 0.8, sides: 10, cells: Vec2(4, 3), lit: 0.30, turn: Float(i))
                k.b.lathe([Vec2(n * 0.6, y + h - 0.8), Vec2(n * 0.98, y + h - 0.8), Vec2(n * 0.98, y + h + 0.8), Vec2(n * 0.6, y + h + 0.8)], segments: 10, trim, .rotY(Float(i))); y += h; r = n }
            k.b.lathe([Vec2(r, y - 0.4), Vec2(r * 0.4, y + 2), Vec2(0.3, y + 9), Vec2(0, y + 9)], segments: 8, trim); k.b.bead(0.8, beacon, .translation(Vec3(0, y + 9.6, 0)))
        case 1:
            k.b.lathe([Vec2(5, -30), Vec2(3.4, 6), Vec2(2.8, 26), Vec2(4.5, 32)], segments: 10, slate)
            let p: [(Float, Float)] = [(4.5, 32), (8.5, 39), (10, 47), (8.8, 55), (5.4, 62), (2, 67)]
            for i in 0..<5 { k.drum(p[i].0, p[i + 1].0, p[i].1 + 0.5, p[i + 1].1 - 0.3, sides: 12, cells: Vec2(3, 3), lit: 0.38); k.b.ring(p[i].0, 0.45, segments: 12, sides: 4, trim, .translation(Vec3(0, p[i].1, 0))) }
            k.b.lathe([Vec2(2, 66.7), Vec2(0.5, 70), Vec2(0.2, 80), Vec2(0, 80)], segments: 6, trim); k.b.bead(0.8, beacon, .translation(Vec3(0, 80.6, 0)))
        default:
            for (i, s) in [(Vec3(9, 62, 6), Vec3(-6, 0, 2)), (Vec3(7, 48, 8), Vec3(4, 0, -3)), (Vec3(8, 36, 7), Vec3(1, 0, 7))].enumerated() {
                let (d, c) = s, lo = c - Vec3(d.x, 0, d.z) * 0.5, hi = c + Vec3(d.x, d.y * 2, d.z) * 0.5
                k.block(lo - Vec3(0, 30, 0), hi, [slate, plum, moss][i], bevel: 0.3); let rows = (d.y / 4).rounded()
                for s in [Float(-1), 1] {
                    k.glass(Vec3(c.x - s * d.x * 0.42, 2, c.z + s * (d.z * 0.5 + 0.05)), Vec3(s * d.x * 0.84, 0, 0), Vec3(0, d.y - 4, 0), cells: Vec2((d.x * 0.7).rounded(), rows), .tower, lit: 0.32, from: Vec2(Float(i) * 30, 50 + s * 20))
                    k.glass(Vec3(c.x + s * (d.x * 0.5 + 0.05), 2, c.z + s * d.z * 0.42), Vec3(0, 0, -s * d.z * 0.84), Vec3(0, d.y - 4, 0), cells: Vec2((d.z * 0.7).rounded(), rows), .tower, lit: 0.32, from: Vec2(Float(i) * 30 + 15, 50 + s * 20))
                }
                k.block(Vec3(c.x - d.x * 0.3, d.y, c.z - d.z * 0.3), Vec3(c.x + d.x * 0.2, d.y + 3, c.z + d.z * 0.3), trim, bevel: 0.1); k.rod(Vec3(c.x, d.y, c.z), Vec3(c.x, d.y + 10, c.z), 0.16, iron, sides: 4); if i == 0 { k.b.bead(0.8, beacon, .translation(Vec3(c.x, d.y + 10.5, c.z))) }
            }
        }
        return k.done(shade: 0)
    }
}
