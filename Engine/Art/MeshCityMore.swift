import Foundation
import simd

private typealias T = simd_float4x4

/// What gives the rows of Neverdusk their skyline and shows who lives there: pitched roofs, bolted-on rooms, the gate house, tanks, poles, the tram stop, carriers and the fish of light.
nonisolated extension CityKit {
    // MARK: Roofs and rooms

    /// Pitched tin roof for a stack, 5.5 x 5.5 m, ridge along X at 2.5 m, with a skylight somebody reads under.
    static func pitched() -> MeshBuilder {
        var k = CityKit(); let e: Float = 2.75, h: Float = 2.3, a = atan2(h, e), long = (h * h + e * e).squareRoot() + 0.12
        for s in [Float(-1), 1] {                                                                  // the gables, wall between the two slopes
            k.b.slab([Vec2(-2.45, 0), Vec2(2.45, 0), Vec2(2.45, 0.18), Vec2(0, 2.18), Vec2(-2.45, 0.18)], depth: 0.16, bevel: 0.02, clay, .translation(Vec3(s * 2.38, 0, 0)) * .rotY(.pi / 2)); k.window(Vec3(s * 2.46, 0.55, 0), Vec2(0.7, 0.8), yaw: -s * .pi / 2, lit: 0.8)
            let t = T.translation(Vec3(0, h + 0.06, 0)) * .rotY(s < 0 ? 0 : .pi) * .rotX(-a) * .translation(Vec3(0, 0, -long * 0.5))       // runs from the ridge down to -Z
            k.b.box(Vec3(5.6, 0.08, long), bevel: 0.02, rust, t); for i in 0..<19 { k.b.box(Vec3(0.09, 0.05, long - 0.02), bevel: 0.018, i % 7 == 3 ? iron : rust, t * .translation(Vec3(-2.7 + 0.3 * Float(i), 0.055, 0))) }
            k.block(Vec3(-2.7, -0.12, s * 2.83 - 0.09), Vec3(2.7, 0.04, s * 2.83 + 0.09), copper, bevel: 0.03)
            if s < 0 {
                let f = t * .translation(Vec3(0.9, 0.06, -0.1)); for x in [Float(-0.62), 0.62] { k.b.box(Vec3(0.09, 0.16, 1.3), bevel: 0.01, trim, f * .translation(Vec3(x, 0.05, 0))) }; for z in [Float(-0.65), 0.65] { k.b.box(Vec3(1.33, 0.16, 0.09), bevel: 0.01, trim, f * .translation(Vec3(0, 0.05, z))) }
                let o = (f * Vec4(0.58, 0.10, -0.6, 1)).xyz, u = (f * Vec4(-1.16, 0, 0, 0)).xyz, v = (f * Vec4(0, 0, 1.2, 0)).xyz; k.glass(o, u, v, cells: Vec2(2, 1), .home, lit: 0.97, from: Vec2(12, 5))
                k.b.box(Vec3(1.3, 0.03, 0.9), bevel: 0.01, pale, t * .translation(Vec3(-1.5, 0.10, 0.6)) * .rotY(0.05))                                       // a patch
            }
        }
        k.b.lathe([Vec2(0.10, -2.8), Vec2(0.13, -2.8), Vec2(0.13, 2.8), Vec2(0.10, 2.8)], segments: 8, iron, .translation(Vec3(0, h + 0.12, 0)) * .rotZ(.pi / 2))
        k.block(Vec3(-1.9, 1.2, 0.5), Vec3(-1.35, 3.2, 1.05), clay, bevel: 0.03); k.block(Vec3(-1.97, 3.12, 0.43), Vec3(-1.28, 3.26, 1.12), pale, bevel: 0.03); for z in [Float(0.65), 0.9] { k.b.lathe([Vec2(0.10, 0), Vec2(0.08, 0.3), Vec2(0.06, 0.3), Vec2(0, 0.2)], segments: 8, rust, .translation(Vec3(-1.62, 3.26, z))) }
        k.rod(Vec3(1.8, 1.2, 0.9), Vec3(1.8, 3.9, 0.9), 0.025, iron, sides: 5); for i in 0..<4 { k.rod(Vec3(1.4 + 0.06 * Float(i), 3.2 + 0.2 * Float(i), 0.9), Vec3(2.2 - 0.06 * Float(i), 3.2 + 0.2 * Float(i), 0.9), 0.012, iron, sides: 3) }
        return k.done()
    }
    /// Small round room bolted to a wall, 2.3 m wide, 2.3 tall, 1.6 deep to -Z; pivot = its foot on the wall.
    static func pod() -> MeshBuilder {
        var k = CityKit()
        k.b.softBox(Vec3(2.3, 2.2, 1.75), round: 0.45, cloth(0x5D6F6E).with(.matte), .translation(Vec3(0, 1.15, -0.72))); for x in [Float(-0.78), 0.78] { k.b.softBox(Vec3(0.10, 2.28, 1.83), round: 0.47, iron, .translation(Vec3(x, 1.15, -0.72))) }
        k.b.ring(0.68, 0.075, segments: 24, sides: 7, brass, .translation(Vec3(0, 1.28, -1.60)) * .rotX(.pi / 2)); k.b.disc(radius: 0.68, segments: 20, Paint(Pal.hex(0xEDAA62), .glow, emissive: 0.95), .translation(Vec3(0, 1.28, -1.612)) * .rotX(-.pi / 2))
        let shade = Paint(Pal.hex(0x2A2320)); for (c, r) in [(Vec2(0.18, 0.98), Float(0.24)), (Vec2(0.16, 1.30), 0.13)] { k.b.disc(radius: r, segments: 12, shade, .translation(Vec3(c.x, c.y, -1.63)) * .rotX(-.pi / 2)) }
        k.block(Vec3(-0.02, 0.62, -1.66), Vec3(0.02, 1.94, -1.62), trim, bevel: 0); k.block(Vec3(-0.66, 1.42, -1.66), Vec3(0.66, 1.46, -1.62), trim, bevel: 0); k.block(Vec3(-0.75, 0.42, -1.86), Vec3(0.75, 0.50, -1.45), pale, bevel: 0.02); for i in 0..<3 { k.plant(Vec3(-0.5 + 0.5 * Float(i), 0.5, -1.7), 0.62, leaves: 6, seed: 40 + i) }
        for s in [Float(-1), 1] { k.b.limb([Vec3(s * 0.75, 0.15, -1.25), Vec3(s * 0.75, -0.35, -0.75), Vec3(s * 0.75, -0.85, -0.02)], [0.07], steps: 6, segments: 6, rust); k.window(Vec3(s * 1.15, 0.9, -0.75), Vec2(0.45, 0.6), yaw: -s * .pi / 2, lit: 0.8, sill: false) }
        k.pipe([Vec3(-0.6, 2.2, -0.4), Vec3(-0.6, 2.75, -0.4), Vec3(-0.6, 2.85, -0.1)], 0.06, copper); k.pipe([Vec3(0.55, 0.1, -0.5), Vec3(0.55, -0.6, -0.35), Vec3(0.55, -0.7, 0)], 0.05, copper)
        return k.done(shade: 0.25)
    }
    /// House across the street: 9.4 m wide, 4 deep, 10 tall; the way through is 6.6 m wide and 4.6 high, along Z. Pivot = ground, middle.
    static func gateHouse() -> MeshBuilder {
        var k = CityKit(); let f: Float = -2
        for s in [Float(-1), 1] {
            k.block(Vec3(s * 4.0 - 0.7, 0, f), Vec3(s * 4.0 + 0.7, 4.9, 2), slate, bevel: 0.06); k.block(Vec3(s * 4.0 - 0.8, 0, f - 0.1), Vec3(s * 4.0 + 0.8, 0.7, 2.1), trim, bevel: 0.05); k.door(Vec3(s * 4.0, 0.05, f - 0.1), s < 0 ? rust : oak)
            for z in [f + 0.15, 1.85] { k.b.limb([Vec3(s * 3.35, 3.0, z), Vec3(s * 3.0, 4.0, z), Vec3(s * 2.1, 4.62, z)], [0.14, 0.12, 0.14], steps: 7, segments: 6, iron) }
            k.window(Vec3(s * 4.0, 2.7, f), Vec2(0.7, 1.1), lit: 0.8); k.window(Vec3(s * 4.0, 2.7, 2), Vec2(0.7, 1.1), yaw: .pi, lit: 0.8); k.window(Vec3(s * 4.7, 2.3, 0.2), Vec2(1.1, 1.3), yaw: -s * .pi / 2, lit: 0.5)
        }
        k.bricks(Vec3(-3.7, 1.3, f), 3, 8, seed: 31, slate); k.bricks(Vec3(4.1, 1.3, 2), 4, 6, yaw: .pi, seed: 32, slate); k.bricks(Vec3(-3.3, 0.8, 0.4), 5, 6, yaw: -.pi / 2, seed: 33, slate); k.bricks(Vec3(4.6, 6.6, -0.8), 6, 6, yaw: -.pi / 2, seed: 35, clay)
        k.block(Vec3(-4.85, 4.6, f - 0.15), Vec3(4.85, 4.95, 2.15), trim, bevel: 0.05); for i in 0..<9 { let x = -3.0 + 0.75 * Float(i); k.block(Vec3(x - 0.07, 4.42, f + 0.05), Vec3(x + 0.07, 4.62, 1.95), oak, bevel: 0.01) }
        k.block(Vec3(-4.6, 4.9, f), Vec3(4.6, 7.8, 2), clay, bevel: 0.05); k.block(Vec3(-4.8, 7.7, f - 0.2), Vec3(4.8, 7.95, 2.2), trim, bevel: 0.04)
        for (side, yaw) in [(f, Float(0)), (2, .pi)] {
            let o: Float = side < 0 ? -1 : 1
            for (i, x) in [Float(-3.6), 3.6].enumerated() { k.window(Vec3(x, 5.6, side), Vec2(1.2, 1.4), yaw: yaw, lit: i == 0 ? 0.9 : 0.4) }; k.window(Vec3(-o * 0.0, 5.45, side), Vec2(4.4, 1.65), cells: Vec2(5, 1), yaw: yaw, lit: 0.72)
            for x in [Float(-2.55), 2.55] { k.block(Vec3(x - 0.12, 4.95, min(side, side + o * 0.08)), Vec3(x + 0.12, 7.7, max(side, side + o * 0.08)), trim, bevel: 0.02) }
        }
        // The upper room, narrower and pushed to one side, under its own hat.
        k.block(Vec3(-3.4, 7.9, -1.5), Vec3(1.4, 9.7, 1.6), plum, bevel: 0.05); k.window(Vec3(-1.0, 8.35, -1.5), Vec2(2.6, 1.0), cells: Vec2(3, 1), lit: 0.7); k.window(Vec3(-1.0, 8.35, 1.6), Vec2(2.6, 1.0), cells: Vec2(3, 1), yaw: .pi, lit: 0.5)
        for s in [Float(-1), 1] { k.b.box(Vec3(5.4, 0.10, 2.05), bevel: 0.03, rust, .translation(Vec3(-1, 10.05, 0.05 + s * 0.92)) * .rotX(s * 0.34)); k.window(Vec3(-1 + s * 2.4, 8.4, 0), Vec2(0.8, 0.9), yaw: -s * .pi / 2, lit: 0.6) }
        k.b.lathe([Vec2(0.0, -2.75), Vec2(0.11, -2.75), Vec2(0.11, 2.75), Vec2(0, 2.75)], segments: 8, iron, .translation(Vec3(-1, 10.42, 0.05)) * .rotZ(.pi / 2))
        k.block(Vec3(1.8, 7.95, 0.2), Vec3(3.2, 8.9, 1.5), pale, bevel: 0.04); k.plant(Vec3(2.2, 7.95, -1.4), 1.5, leaves: 9, seed: 51); k.plant(Vec3(3.1, 7.95, -1.5), 1.2, leaves: 8, seed: 52); for i in 0..<6 { k.rod(Vec3(1.7 + 0.58 * Float(i), 7.95, f - 0.05), Vec3(1.7 + 0.58 * Float(i), 8.8, f - 0.05), 0.018, iron, sides: 4) }; k.rod(Vec3(1.6, 8.8, f - 0.05), Vec3(4.7, 8.8, f - 0.05), 0.028, iron, sides: 5)
        // Lamp under the arch, on a chain.
        k.rod(Vec3(0, 4.5, 0), Vec3(0, 3.9, 0), 0.016, iron, sides: 4); k.b.lathe([Vec2(0.05, 3.92), Vec2(0.36, 3.72), Vec2(0.38, 3.66), Vec2(0.30, 3.68), Vec2(0.04, 3.84)].reversed(), segments: 14, rust); k.b.puff(Vec3(0.17, 0.15, 0.17), 4, warm(4), .translation(Vec3(0, 3.62, 0)))
        return k.done(shade: 0.45)
    }
    /// Water tank on legs, 4.6 m; pivot = ground. For roofs and yards.
    static func tank() -> MeshBuilder {
        var k = CityKit(); let r: Float = 1.05
        for x in [Float(-1), 1] { for z in [Float(-1), 1] { k.rod(Vec3(x * 0.95, 0, z * 0.95), Vec3(x * 0.72, 1.8, z * 0.72), 0.055, iron); k.block(Vec3(x * 0.95 - 0.13, 0, z * 0.95 - 0.13), Vec3(x * 0.95 + 0.13, 0.06, z * 0.95 + 0.13), trim, bevel: 0.01) } }
        for (a, c) in [(Vec3(-0.93, 0.2, -0.93), Vec3(0.74, 1.6, -0.74)), (Vec3(0.93, 0.2, -0.93), Vec3(0.74, 1.6, 0.74)), (Vec3(0.93, 0.2, 0.93), Vec3(-0.74, 1.6, 0.74)), (Vec3(-0.93, 0.2, 0.93), Vec3(-0.74, 1.6, -0.74))] { k.rod(a, c, 0.018, rust, sides: 4) }
        k.b.lathe([Vec2(0, 1.78), Vec2(1.15, 1.78), Vec2(1.15, 1.9), Vec2(0, 1.9)], segments: 16, trim)
        for i in 0..<20 { let a = Float(i) / 20 * 2 * .pi; k.b.box(Vec3(0.335, 1.9, 0.09), bevel: 0.02, i % 6 == 4 ? cloth(0x6E5C46).with(.wood) : oak, .rotY(a) * .translation(Vec3(0, 2.85, -r + 0.03))) }
        for y in [Float(2.05), 2.75, 3.5] { k.b.ring(r + 0.035, 0.028, segments: 20, sides: 4, iron, .translation(Vec3(0, y, 0))) }
        k.b.lathe([Vec2(0, 3.74), Vec2(r + 0.14, 3.74), Vec2(r + 0.16, 3.80), Vec2(0.5, 4.25), Vec2(0.12, 4.42), Vec2(0.12, 4.56), Vec2(0, 4.6)], segments: 16, rust)
        k.pipe([Vec3(0.3, 1.8, 0), Vec3(0.3, 0.5, 0), Vec3(0.3, 0.3, 0.2), Vec3(0.3, 0.3, 1.2)], 0.06, copper); for i in 0..<9 { k.rod(Vec3(-0.18, 1.95 + 0.2 * Float(i), -r - 0.14), Vec3(0.18, 1.95 + 0.2 * Float(i), -r - 0.14), 0.013, iron, sides: 4) }; for s in [Float(-1), 1] { k.rod(Vec3(s * 0.18, 0, -r - 0.14), Vec3(s * 0.18, 3.8, -r - 0.14), 0.02, iron, sides: 4) }
        return k.done(shade: 0.3, ground: 0.15)
    }
    /// Risers for a wall, 1.4 m wide, 3.2 m tall (one floor), join end to end; pivot = foot on the wall, front to -Z.
    static func pipes() -> MeshBuilder {
        var k = CityKit()
        k.pipe([Vec3(-0.5, 0, -0.16), Vec3(-0.5, 3.2, -0.16)], 0.12, copper, sides: 10); k.pipe([Vec3(-0.2, 0, -0.10), Vec3(-0.2, 1.1, -0.10), Vec3(-0.05, 1.3, -0.10), Vec3(-0.05, 2.2, -0.10), Vec3(-0.2, 2.4, -0.10), Vec3(-0.2, 3.2, -0.10)], 0.06, rust); k.pipe([Vec3(0.2, 0, -0.12), Vec3(0.2, 3.2, -0.12)], 0.075, iron); k.pipe([Vec3(0.45, 3.2, -0.07), Vec3(0.45, 1.6, -0.07), Vec3(0.2, 1.4, -0.12)], 0.045, brass); k.pipe([Vec3(0.6, 0, -0.05), Vec3(0.6, 3.2, -0.05)], 0.022, rubber, sides: 5)
        for y in [Float(0.12), 1.7, 3.0] { k.b.ring(0.125, 0.03, segments: 12, sides: 5, copper, .translation(Vec3(-0.5, y, -0.16))) }; for y in [Float(0.55), 2.65] { k.block(Vec3(-0.7, y, -0.08), Vec3(0.7, y + 0.07, 0), iron, bevel: 0.01); for x in [Float(-0.5), 0.2] { k.block(Vec3(x - 0.16, y, -0.28), Vec3(x + 0.16, y + 0.07, -0.05), iron, bevel: 0.01) } }
        k.b.ring(0.12, 0.018, segments: 14, sides: 5, Paint(Pal.hex(0x8E4A3C), .metal), .translation(Vec3(0.2, 0.95, -0.27)) * .rotX(.pi / 2)); k.rod(Vec3(0.2, 0.95, -0.12), Vec3(0.2, 0.95, -0.28), 0.02, iron); for i in 0..<2 { let a = Float(i) * .pi / 2; k.rod(Vec3(0.2 - 0.11 * cos(a), 0.95 - 0.11 * sin(a), -0.27), Vec3(0.2 + 0.11 * cos(a), 0.95 + 0.11 * sin(a), -0.27), 0.012, iron, sides: 4) }
        k.b.lathe([Vec2(0, 0), Vec2(0.11, 0), Vec2(0.11, 0.05), Vec2(0, 0.06)], segments: 12, pale, .translation(Vec3(-0.05, 1.75, -0.16)) * .rotX(-.pi / 2))
        return k.done(shade: 0.2)
    }

    // MARK: Streets

    /// Cable hooks of the pole: left and right end of its lower arm; the upper arm sits 0.75 higher.
    static let poleHook = Vec3(0.95, 5.6, 0)
    /// Pole for cables, 7 m, arms along X.
    static func pole() -> MeshBuilder {
        var k = CityKit(); k.b.limb([Vec3(0, 0, 0), Vec3(0.02, 3, 0), Vec3(-0.02, 7, 0.02)], [0.15, 0.12, 0.10], steps: 5, segments: 9, oak); k.b.lathe([Vec2(0, 0), Vec2(0.32, 0), Vec2(0.3, 0.16), Vec2(0.17, 0.24), Vec2(0, 0.24)], segments: 10, slate)
        for (y, w) in [(Float(5.6), Float(1.0)), (6.35, 0.8)] { k.block(Vec3(-w, y - 0.09, -0.20), Vec3(w, y + 0.03, -0.08), oak, bevel: 0.015); for x in [-w + 0.05, -w * 0.45, w * 0.45, w - 0.05] { k.b.lathe([Vec2(0, 0), Vec2(0.03, 0), Vec2(0.065, 0.05), Vec2(0.03, 0.08), Vec2(0.055, 0.12), Vec2(0.02, 0.17), Vec2(0, 0.17)], segments: 8, Paint(Pal.hex(0x7E9A94), .eye), .translation(Vec3(x, y + 0.03, -0.14))) }; for s in [Float(-1), 1] { k.rod(Vec3(0, y - 0.5, -0.1), Vec3(s * w * 0.7, y - 0.06, -0.14), 0.02, iron, sides: 4) } }
        k.b.lathe([Vec2(0, 0), Vec2(0.23, 0), Vec2(0.25, 0.04), Vec2(0.25, 0.68), Vec2(0.21, 0.76), Vec2(0, 0.8)], segments: 12, pale, .translation(Vec3(0.36, 4.35, 0))); for i in 0..<3 { k.b.ring(0.255, 0.018, segments: 12, sides: 4, iron, .translation(Vec3(0.36, 4.5 + 0.2 * Float(i), 0))) }; k.pipe([Vec3(0.36, 5.1, 0), Vec3(0.3, 5.35, -0.05), Vec3(0.45, 5.62, -0.14)], 0.018, rubber, sides: 4)
        k.block(Vec3(-0.18, 1.5, -0.26), Vec3(0.18, 2.1, -0.1), pale, bevel: 0.02); k.pipe([Vec3(0, 2.1, -0.14), Vec3(0, 5.4, -0.14)], 0.02, rubber, sides: 4); k.bill(Vec3(0, 1.05, -0.14), 0.26, seed: 21, lean: 0.05); k.bill(Vec3(-0.13, 1.2, 0), 0.24, yaw: .pi / 2, seed: 18)
        for i in 0..<6 { let y = 2.5 + 0.4 * Float(i), s: Float = i % 2 == 0 ? 1 : -1; k.rod(Vec3(0, y, 0), Vec3(s * 0.28, y, 0.02), 0.014, iron, sides: 4) }
        return k.done(shade: 0.2, ground: 0.2)
    }
    /// Bench, 1.8 m, faces -Z.
    static func bench() -> MeshBuilder {
        var k = CityKit(); for i in 0..<4 { let z = -0.24 + 0.135 * Float(i); k.block(Vec3(-0.9, 0.42, z), Vec3(0.9, 0.46, z + 0.115), oak, bevel: 0.012) }; for i in 0..<3 { k.b.box(Vec3(1.8, 0.11, 0.035), bevel: 0.012, oak, .translation(Vec3(0, 0.60 + 0.15 * Float(i), 0.33 + 0.035 * Float(i)))) }
        for s in [Float(-1), 1] { k.b.limb([Vec3(s * 0.7, 0, -0.26), Vec3(s * 0.7, 0.36, -0.2), Vec3(s * 0.7, 0.40, 0.2), Vec3(s * 0.7, 0.98, 0.42)], [0.03], steps: 9, segments: 5, iron); k.rod(Vec3(s * 0.7, 0.38, 0.2), Vec3(s * 0.7, 0, 0.36), 0.03, iron, sides: 5) }
        return k.done(shade: 0.15, ground: 0.12)
    }
    /// Notice board full of bills, 1.9 m wide, 2 m tall, with its own lamp; faces -Z.
    static func notice() -> MeshBuilder {
        var k = CityKit(); for s in [Float(-1), 1] { k.rod(Vec3(s * 0.88, 0, 0.02), Vec3(s * 0.88, 2.0, 0.02), 0.045, iron) }; k.block(Vec3(-0.92, 0.6, -0.04), Vec3(0.92, 1.8, 0.04), oak, bevel: 0.02); k.b.box(Vec3(2.1, 0.05, 0.5), bevel: 0.015, rust, .translation(Vec3(0, 2.02, -0.06)) * .rotX(-0.14))
        for (i, (x, y, w)) in [(Float(-0.62), Float(1.12), Float(0.36)), (-0.2, 1.2, 0.34), (0.22, 1.08, 0.40), (0.65, 1.18, 0.34), (-0.58, 0.66, 0.30), (-0.16, 0.68, 0.32), (0.62, 0.68, 0.32)].enumerated() { k.bill(Vec3(x, y, -0.04), w, seed: 23 + i * 5, lean: 0.10 * sin(Float(i) * 2.3)); k.b.puff(Vec3(0.014, 0.014, 0.014), 2, brass, .translation(Vec3(x, y + w * 1.27, -0.066))) }
        k.block(Vec3(-0.7, 1.87, -0.2), Vec3(0.7, 1.90, -0.14), warm(2.4), bevel: 0); for i in 0..<3 { k.bill(Vec3(-0.5 + 0.5 * Float(i), 0.85, 0.04), 0.4, yaw: .pi, seed: 8 + i) }
        return k.done(shade: 0.2, ground: 0.2)
    }
    /// Heap of what the houses threw out, 1.6 m wide: sacks, a drum, a broken fan.
    static func bins() -> MeshBuilder {
        var k = CityKit(); k.b.lathe([Vec2(0, 0), Vec2(0.30, 0), Vec2(0.31, 0.03), Vec2(0.31, 0.28), Vec2(0.33, 0.31), Vec2(0.31, 0.34), Vec2(0.31, 0.6), Vec2(0.33, 0.63), Vec2(0.31, 0.66), Vec2(0.31, 0.9), Vec2(0.28, 0.9), Vec2(0.26, 0.7), Vec2(0, 0.7)], segments: 14, copper, .translation(Vec3(-0.5, 0, 0.1)))
        for (i, (p, s)) in [(Vec3(0.1, 0.24, 0.05), Float(0.34)), (Vec3(0.55, 0.2, -0.12), 0.30), (Vec3(0.32, 0.56, 0.08), 0.26)].enumerated() { k.b.puff(Vec3(s * 1.05, s * 0.78, s), 4, Paint(Pal.hex([0x3A4048, 0x51463F, 0x46505A][i]), .leather), .translation(p) * .rotY(Float(i))) { 1 + 0.07 * sin($0.x * 9 + $0.y * 7) }; k.b.lathe([Vec2(0.05, 0), Vec2(0.03, 0.05), Vec2(0.08, 0.13), Vec2(0, 0.12)], segments: 6, rubber, .translation(p + Vec3(0, s * 0.72, 0))) }
        k.b.ring(0.22, 0.025, segments: 14, sides: 4, iron, .translation(Vec3(-0.12, 0.24, -0.38)) * .rotX(1.25)); for i in 0..<3 { let a = Float(i) * 2.09; k.b.box(Vec3(0.17, 0.10, 0.015), bevel: 0, pale, .translation(Vec3(-0.12, 0.24, -0.38)) * .rotX(1.25 - .pi / 2) * .rotZ(a) * .translation(Vec3(0.11, 0, 0)) * .rotX(0.5)) }
        return k.done(shade: 0.2, ground: 0.2)
    }

    // MARK: Things that move

    /// Tram stop, 6 x 2.6 m: a low step (top at 0.18), a roof on two bent posts, bench, time table and a round sign. Open to -Z.
    static func tramStop() -> MeshBuilder {
        var k = CityKit(); k.block(Vec3(-3, 0, -1.3), Vec3(3, 0.18, 1.3), slate, bevel: 0.03); k.block(Vec3(-2.95, 0.1, -1.33), Vec3(2.95, 0.15, -1.29), Paint(Pal.hex(0xFFC98A), .glow, emissive: 1.4), bevel: 0)
        for x in [Float(-1.9), 1.9] { k.b.limb([Vec3(x, 0.15, 0.95), Vec3(x, 1.9, 1.0), Vec3(x, 2.65, 0.6), Vec3(x, 2.78, -0.9)], [0.085, 0.07, 0.05], steps: 11, segments: 7, iron); k.b.lathe([Vec2(0, 0.17), Vec2(0.17, 0.17), Vec2(0.15, 0.26), Vec2(0, 0.28)], segments: 8, trim, .translation(Vec3(x, 0, 0.95))) }
        for i in 0..<9 { let x = -2.4 + 0.6 * Float(i); k.b.box(Vec3(0.58, 0.05, 2.35), bevel: 0.012, i == 6 ? iron : copper, .translation(Vec3(x, 2.88, -0.12)) * .rotX(0.10)) }; k.block(Vec3(-2.75, 2.70, -1.36), Vec3(2.75, 2.86, -1.26), trim, bevel: 0.02); k.block(Vec3(-1.6, 2.68, -0.1), Vec3(1.6, 2.72, 0.02), warm(2.2), bevel: 0)
        k.block(Vec3(-1.86, 0.55, 1.0), Vec3(1.86, 2.1, 1.06), Paint(Pal.hex(0x34444A), .eye), bevel: 0.01); for y in [Float(0.5), 2.1] { k.block(Vec3(-1.9, y, 0.96), Vec3(1.9, y + 0.07, 1.10), trim, bevel: 0.01) }
        k.b.mesh.append(bench().mesh, .translation(Vec3(-0.7, 0.18, 0.42))); k.block(Vec3(0.75, 0.85, 0.92), Vec3(1.7, 1.95, 1.0), dark, bevel: 0.015); for r in 0..<4 { for c in 0..<3 { k.write(letter(r * 5 + c * 2 + 1), at: Vec3(1.5 - 0.27 * Float(c), 1.78 - 0.25 * Float(r), 0.905), size: Vec2(0.14, 0.15), r: 0.009, Paint(Pal.hex(0xE8B878), .glow, emissive: r == 0 ? 1.6 : 0.6)) } }
        k.rod(Vec3(2.75, 0.15, -0.95), Vec3(2.75, 3.7, -0.95), 0.05, iron); k.b.lathe([Vec2(0, -0.05), Vec2(0.42, -0.05), Vec2(0.45, 0), Vec2(0.42, 0.05), Vec2(0, 0.05)], segments: 22, dark, .translation(Vec3(2.75, 3.75, -0.95)) * .rotX(.pi / 2))
        let bell: [[Vec2]] = [[Vec2(-0.34, -0.2), Vec2(-0.24, -0.08), Vec2(-0.22, 0.12), Vec2(-0.1, 0.3), Vec2(0.1, 0.3), Vec2(0.22, 0.12), Vec2(0.24, -0.08), Vec2(0.34, -0.2), Vec2(-0.34, -0.2)], [Vec2(-0.07, -0.32), Vec2(0.07, -0.32)]]
        for yaw in [Float(0), .pi] { let t = T.trs(Vec3(2.75, 3.75, -0.95), yaw: yaw); k.write(bell + [(0...20).map { let a = Float($0) / 10 * .pi; return Vec2(cos(a), sin(a)) * 0.49 }], at: Vec3(0, 0, -0.07), size: Vec2(0.78, 0.78), r: 0.016, neon(2.2, Pal.hex(0xFFC078)), t) }
        return k.done(shade: 0.3)
    }
    /// Hand cart of a street cook, 2 m along X, 2.1 tall: two wheels, a pot, a lantern; pivot = ground.
    static func cart() -> MeshBuilder {
        var k = CityKit(); k.block(Vec3(-0.85, 0.42, -0.42), Vec3(0.75, 0.95, 0.42), oak, bevel: 0.03); k.block(Vec3(-0.92, 0.93, -0.5), Vec3(0.82, 1.0, 0.5), pale, bevel: 0.02); for x in [Float(-0.55), -0.02, 0.5] { k.block(Vec3(x - 0.22, 0.5, -0.45), Vec3(x + 0.22, 0.86, -0.41), rust, bevel: 0.015); k.b.puff(Vec3(0.02, 0.02, 0.02), 2, brass, .translation(Vec3(x, 0.68, -0.47))) }
        for s in [Float(-1), 1] { let c = Vec3(-0.15, 0.36, s * 0.52); k.b.ring(0.33, 0.035, segments: 20, sides: 6, rubber, .translation(c) * .rotX(.pi / 2)); k.b.lathe([Vec2(0, -0.05), Vec2(0.06, -0.05), Vec2(0.06, 0.05), Vec2(0, 0.05)], segments: 8, brass, .translation(c) * .rotX(.pi / 2)); for i in 0..<6 { let a = Float(i) / 6 * 2 * .pi; k.rod(c, c + Vec3(cos(a) * 0.32, sin(a) * 0.32, 0), 0.012, iron, sides: 4) }
            k.pipe([Vec3(0.7, 0.72, s * 0.34), Vec3(1.15, 0.88, s * 0.34), Vec3(1.3, 0.88, s * 0.34)], 0.022, iron, sides: 6); k.rod(Vec3(0.72, 0.45, s * 0.36), Vec3(0.78, 0, s * 0.36), 0.025, iron); for x in [Float(-0.8), 0.7] { k.rod(Vec3(x, 1.0, s * 0.42), Vec3(x, 1.95, s * 0.42), 0.018, iron, sides: 5) } }
        k.rod(Vec3(1.3, 0.88, -0.36), Vec3(1.3, 0.88, 0.36), 0.026, oak); for s in [Float(-1), 1] { for i in 0..<4 { k.b.box(Vec3(0.47, 0.03, 0.66), bevel: 0.008, i % 2 == 0 ? cloth(0x6F4640) : cloth(0x8C8474), .translation(Vec3(-0.76 + 0.47 * Float(i), 2.02, s * 0.29)) * .rotX(s * 0.32)) } }
        k.b.lathe([Vec2(0, 1.0), Vec2(0.2, 1.0), Vec2(0.25, 1.08), Vec2(0.25, 1.26), Vec2(0.23, 1.26), Vec2(0.2, 1.2), Vec2(0, 1.2)], segments: 14, copper, .translation(Vec3(-0.45, 0, 0.05))); for i in 0..<3 { k.b.lathe([Vec2(0, 0), Vec2(0.05, 0), Vec2(0.10, 0.07), Vec2(0.09, 0.07), Vec2(0, 0.03)], segments: 9, pale, .translation(Vec3(0.12, 1.0 + 0.035 * Float(i), -0.2))) }; k.b.lathe([Vec2(0, 0), Vec2(0.07, 0), Vec2(0.08, 0.18), Vec2(0.03, 0.25), Vec2(0, 0.25)], segments: 8, Paint(Pal.hex(0x59706A), .eye), .translation(Vec3(0.42, 1.0, 0.18)))
        k.b.ring(0.05, 0.01, segments: 8, sides: 3, iron, .translation(Vec3(-0.9, 1.82, 0)) * .rotX(.pi / 2)); k.b.puff(Vec3(0.11, 0.14, 0.11), 4, warm(2.6), .translation(Vec3(-0.9, 1.66, 0))); for y in [Float(1.53), 1.79] { k.b.lathe([Vec2(0, -0.015), Vec2(0.07, -0.015), Vec2(0.07, 0.015), Vec2(0, 0.015)], segments: 8, trim, .translation(Vec3(-0.9, y, 0))) }
        return k.done(shade: 0.2, ground: 0.2)
    }
    /// Floating pallet, 2.6 x 1.9 m, pivot = its flat top; two lift pods and a strip of light below. Good as a moving platform.
    static func carrier() -> MeshBuilder {
        var k = CityKit(); for i in 0..<5 { let x = -1.3 + 0.52 * Float(i); k.block(Vec3(x + 0.01, -0.08, -0.9), Vec3(x + 0.51, 0, 0.9), oak, bevel: 0.015) }
        for s in [Float(-1), 1] { k.block(Vec3(-1.3, -0.2, s * 0.92 - 0.05), Vec3(1.3, 0, s * 0.92 + 0.05), rust, bevel: 0.02); k.block(Vec3(-1.2, -0.15, s * 0.98 - 0.015), Vec3(1.2, -0.10, s * 0.98 + 0.01), Paint(Pal.hex(0xFFC98A), .glow, emissive: 1.6), bevel: 0)
            k.b.lathe([Vec2(0, -0.62), Vec2(0.22, -0.60), Vec2(0.40, -0.46), Vec2(0.44, -0.30), Vec2(0.36, -0.16), Vec2(0, -0.12)], segments: 16, iron, .translation(Vec3(s * 0.72, 0, 0))); k.b.ring(0.43, 0.035, segments: 18, sides: 5, Paint(mint, .glow, emissive: 1.7), .translation(Vec3(s * 0.72, -0.34, 0))); k.b.lathe([Vec2(0, -0.66), Vec2(0.17, -0.63), Vec2(0.17, -0.58), Vec2(0, -0.56)], segments: 12, Paint(mint, .glow, emissive: 2.2), .translation(Vec3(s * 0.72, 0, 0)))
            k.block(Vec3(-1.3, -0.24, s * 0.5 - 0.06), Vec3(1.3, -0.08, s * 0.5 + 0.06), trim, bevel: 0.02) }
        k.b.puff(Vec3(0.16, 0.12, 0.12), 3, brass, .translation(Vec3(-1.36, -0.14, 0))); k.b.puff(Vec3(0.05, 0.05, 0.05), 3, warm(4), .translation(Vec3(-1.5, -0.14, 0)))
        return k.done(shade: 0.2)
    }
    /// Fish of light, 3.2 m long, head to -Z, made of hoops and lines only, so that one looks through it; pivot = its middle. Tint gives the hue.
    static func fish() -> MeshBuilder {
        var k = CityKit(); let n = 13
        func size(_ u: Float) -> Vec2 { let s = powf(max(sin(powf(u, 0.70) * .pi), 0), 0.8); return Vec2(0.26 * s + 0.03, 0.62 * s + 0.05) }
        func at(_ u: Float, _ a: Float) -> Vec3 { let s = size(u); return Vec3(cos(a) * s.x, sin(a) * s.y, -1.5 + 2.35 * u) }
        for i in 1..<n { let u = Float(i) / Float(n); k.b.tube((0...14).map { at(u, Float($0) / 14 * 2 * .pi) }, radii: Array(repeating: 0.014 + 0.004 * Float(i % 2), count: 15), segments: 3, neon(i % 2 == 0 ? 2.2 : 1.1)) }
        for j in 0..<6 { let a = Float(j) / 6 * 2 * .pi + .pi / 2; k.b.tube((0...12).map { at(0.02 + 0.96 * Float($0) / 12, a) }, radii: Array(repeating: 0.012, count: 13), segments: 3, neon(1.5)) }
        func fin(_ o: Vec3, _ tips: [Vec3]) { for (i, t) in tips.enumerated() { k.rod(o, t, 0.013, neon(1.8), sides: 3); if i > 0 { k.rod(tips[i - 1], t, 0.010, neon(1.2), sides: 3) } } }
        fin(Vec3(0, 0, 0.82), [Vec3(0, 0.72, 1.62), Vec3(0.03, 0.42, 1.52), Vec3(0.04, 0.14, 1.36), Vec3(0.04, -0.14, 1.36), Vec3(0.03, -0.42, 1.52), Vec3(0, -0.72, 1.62)]); fin(Vec3(0, 0.60, -0.75), [Vec3(0, 1.0, -0.35), Vec3(0, 1.06, 0.0), Vec3(0, 0.92, 0.3), Vec3(0, 0.55, 0.35)])
        for s in [Float(-1), 1] { fin(Vec3(s * 0.24, -0.15, -0.75), [Vec3(s * 0.62, -0.30, -0.35), Vec3(s * 0.66, -0.48, -0.15), Vec3(s * 0.48, -0.58, -0.05)]); k.b.ring(0.075, 0.016, segments: 12, sides: 4, neon(3), .translation(Vec3(s * 0.225, 0.14, -1.14)) * .rotZ(.pi / 2)) }
        return k.done(shade: 0)
    }

    // MARK: Billboard frame

    /// Hook of board `i` of the billboard in the frame's space; `slat(i)` hangs there and turns about y.
    static func slatHook(_ i: Int) -> Vec3 { Vec3(-(Float(i) - Float(slats - 1) / 2) * slatWidth, 12.2, 0) }
    /// Frame for the eight boards, 17 m wide, 13.4 m tall, 2.4 m clear below, open behind; faces -Z; pivot = ground, middle.
    static func billboard() -> MeshBuilder {
        var k = CityKit(); let x: Float = 8.05
        for s in [Float(-1), 1] {
            k.block(Vec3(s * x - 0.22, 0, -0.22), Vec3(s * x + 0.22, 13.2, 0.22), iron, bevel: 0.05); k.block(Vec3(s * x - 0.6, 0, -0.6), Vec3(s * x + 0.6, 0.5, 0.6), slate, bevel: 0.06); k.rod(Vec3(s * x, 9.5, 0.1), Vec3(s * x, 0.2, 3.4), 0.10, iron, sides: 8); k.rod(Vec3(s * x, 5.0, 0.1), Vec3(s * x, 2.6, 2.45), 0.05, rust); k.block(Vec3(s * x - 0.4, 0, 3.0), Vec3(s * x + 0.4, 0.35, 3.8), slate, bevel: 0.05)
            k.b.puff(Vec3(0.12, 0.14, 0.12), 3, Paint(Pal.hex(0xFF7A55), .glow, emissive: 3), .translation(Vec3(s * x, 13.36, 0)))
        }
        for (y, h) in [(Float(12.8), Float(0.30)), (2.5, 0.28)] { k.block(Vec3(-x, y, -0.16), Vec3(x, y + h, 0.16), iron, bevel: 0.04) }; for i in 0..<slats { let p = slatHook(i); k.b.lathe([Vec2(0, 2.76), Vec2(0.16, 2.76), Vec2(0.13, 2.86), Vec2(0, 2.88)], segments: 10, brass, .translation(Vec3(p.x, 0, 0))); k.b.lathe([Vec2(0, 12.6), Vec2(0.14, 12.62), Vec2(0.17, 12.82), Vec2(0, 12.82)], segments: 10, brass, .translation(Vec3(p.x, 0, 0))) }
        k.block(Vec3(-x, 2.42, -1.15), Vec3(x, 2.50, -0.25), trim, bevel: 0.01); for z in [Float(-1.12)] { for y in [Float(3.0), 3.45] { k.rod(Vec3(-x, y, z), Vec3(x, y, z), 0.022, iron, sides: 5) }; for i in 0...10 { let px = -x + 2 * x * Float(i) / 10; k.rod(Vec3(px, 2.45, z), Vec3(px, 3.45, z), 0.022, iron, sides: 5) } }
        for i in 0..<5 { let px = -6.4 + 3.2 * Float(i); k.b.limb([Vec3(px, 13.05, -0.1), Vec3(px, 13.3, -0.8), Vec3(px, 13.0, -1.35)], [0.03], steps: 6, segments: 5, iron); k.b.lathe([Vec2(0.05, 0.16), Vec2(0.2, 0), Vec2(0.17, 0), Vec2(0.04, 0.12)].reversed(), segments: 10, rust, .translation(Vec3(px, 12.86, -1.38)) * .rotX(-0.5)); k.b.puff(Vec3(0.09, 0.07, 0.09), 3, warm(3), .translation(Vec3(px, 12.87, -1.36))) }
        for i in 0..<8 { k.rod(Vec3(x + 0.3, 0.6 + 0.32 * Float(i), -0.1), Vec3(x + 0.3, 0.6 + 0.32 * Float(i), 0.25), 0.015, iron, sides: 4) }
        return k.done(shade: 0)
    }
}
nonisolated extension MeshBuilder.Paint { func with(_ s: Surface) -> Self { var p = self; p.surface = s; return p } }
