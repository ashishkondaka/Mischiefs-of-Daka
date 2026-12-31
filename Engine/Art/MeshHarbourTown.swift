import Foundation
import simd

/// Houses and landmarks of the sky harbour.
nonisolated extension MeshLibrary {
    private typealias T = simd_float4x4

    /// Rubble footing: one course of uneven stones around a rectangle, y -0.5 ... `h`.
    private static func footing(_ b: inout MeshBuilder, _ w: Float, _ d: Float, _ h: Float, seed: Int32) {
        for f in 0..<4 {
            let l = f % 2 == 0 ? w : d, o = f % 2 == 0 ? d : w, n = max(Int(l / 0.95), 3)
            for i in 0..<n { let g = Noise.hash(Int32(i), Int32(f), seed)
                b.box(Vec3(l / Float(n) * 0.97, h + 0.5 + 0.06 * g, 0.30), bevel: 0.06, .init(lerp(Tar.rockDark, Tar.rockPale, 0.25 + 0.6 * g), .stone), .rotY(Float(f) * .pi / 2) * .translation(Vec3((Float(i) + 0.5) * l / Float(n) - l / 2, (h - 0.5) / 2, -o / 2 - 0.02 - 0.04 * g))) }
        }
    }
    private static func stovepipe(_ b: inout MeshBuilder, _ p: Vec3, _ h: Float, _ r: Float = 0.17) {
        b.cylinder(bottom: r * 1.05, top: r, height: h, segments: 10, Tar.irony, .translation(p))
        for y in [h * 0.35, h * 0.8] { b.ring(r * 1.06, 0.025, segments: 12, sides: 4, Tar.brassy, .translation(p + Vec3(0, y, 0))) }
        b.lathe([Vec2(0, h + 0.06), Vec2(r * 2, h + 0.07), Vec2(r * 2.1, h + 0.11), Vec2(r * 0.6, h + 0.30), Vec2(0, h + 0.33)], segments: 10, Tar.irony, .translation(p))
        for a in 0..<3 { let q = Vec3(cos(Float(a) * 2.1), 0, sin(Float(a) * 2.1)) * r * 0.9; b.strut(p + q + Vec3(0, h - 0.05, 0), p + q + Vec3(0, h + 0.1, 0), 0.03, Tar.irony) }
    }
    /// Storm ropes over a roof with the ridge along Z, a stone at each end.
    private static func stormRopes(_ b: inout MeshBuilder, _ w: Float, _ h: Float, at zs: [Float], _ y: Float) {
        for (i, z) in zs.enumerated() { for s in [Float(-1), 1] {
            let e = Vec3(s * (w / 2 + 0.12), y - 0.02, z)
            b.rope(Vec3(0, y + h + 0.24, z), e + Vec3(0, 0.12, 0), 0.03); b.rope(e + Vec3(0, 0.12, 0), e - Vec3(0, 0.42, 0), 0.025)
            b.puff(Vec3(0.17, 0.21, 0.16) * (0.9 + 0.2 * Noise.hash(Int32(i), Int32(s), 9)), 2, .init(Tar.rockPale * 0.85, .stone), .translation(e - Vec3(0, 0.56, 0)))
        } }
    }

    /// Tall workshop of the sailmakers under an upturned hull; hoist beam in front, a mended sail drying on the side.
    static func sailLoft() -> MeshBuilder {
        var b = MeshBuilder()
        for x in [Float(-2.15), 2.15] { for z in [Float(-1.85), 1.85] { b.strut(Vec3(x * 1.05, -2.0, z * 1.05), Vec3(x, 0.4, z), 0.30, Tar.black) } }
        b.box(Vec3(4.9, 0.24, 4.3), bevel: 0.04, Tar.timber, .translation(Vec3(0, -0.06, 0)))
        b.boards(Vec3(4.4, 3.1, 3.8), Tar.plank * 0.9, seed: 1); b.boards(Vec3(5.0, 2.9, 4.4), Tar.teal, seed: 2, .translation(Vec3(0, 3.1, 0)))
        b.box(Vec3(5.2, 0.22, 4.6), bevel: 0.04, Tar.timber, .translation(Vec3(0, 3.08, 0)))
        for x in [Float(-2.2), 0.2, 2.2] { b.strut(Vec3(x, 2.2, -1.95), Vec3(x, 3.0, -2.25), 0.18, Tar.timber) }
        b.hull(half: 3.7, beam: 2.95, height: 2.6, strakes: 9, steps: 18, colors: [Tar.slate * 0.72, Tar.slate * 0.9, Tar.slate], .translation(Vec3(0, 8.45, 0)) * .rotZ(.pi))
        for (y, w) in [(Float(6.0), Float(4.9)), (6.6, 4.1), (7.2, 2.9)] { for z in [Float(-2.12), 2.12] { b.box(Vec3(w, 0.62, 0.10), bevel: 0, .init(Tar.teal * (0.82 + 0.05 * y / 6), .wood), .translation(Vec3(0, y + 0.3, z))) } }
        b.strut(Vec3(0, 7.0, 0), Vec3(0, 7.15, -4.6), 0.24, Tar.timber); b.strut(Vec3(0, 5.95, -2.2), Vec3(0, 7.0, -3.5), 0.14, Tar.timber)
        for x in [Float(-0.05), 0.05] { b.rope(Vec3(x, 7.0, -4.3), Vec3(x, 4.35, -4.3), 0.022) }
        b.lathe([Vec2(0, -0.12), Vec2(0.20, -0.10), Vec2(0.14, 0), Vec2(0.20, 0.10), Vec2(0, 0.12)], segments: 12, Tar.brassy, .translation(Vec3(0, 6.85, -4.3)) * .rotZ(.pi / 2))
        b.crate(Vec3(0.9, 0.62, 0.7), Tar.plankPale * 0.9, .translation(Vec3(0, 3.55, -4.3)))
        for x in [Float(-0.45), 0.45] { b.rope(Vec3(0, 4.62, -4.3), Vec3(x, 4.12, -4.62), 0.022); b.rope(Vec3(0, 4.62, -4.3), Vec3(x, 4.12, -3.98), 0.022) }
        b.door(1.1, 1.75, Tar.rust, .translation(Vec3(-1.05, 0.02, -1.95)))
        b.window(Vec3(1.0, 1.65, -1.96), 1.2, 1.0, shutters: Tar.teal); b.window(Vec3(0, 4.75, -2.27), 3.2, 1.4)
        for s in [Float(-1), 1] { b.window(Vec3(0, 4.75, -2.57), 1.4, 1.1, .rotY(s * .pi / 2)); b.window(Vec3(0.2, 1.6, -2.27), 0.9, 0.9, .rotY(s * .pi / 2)) }
        b.window(Vec3(0, 4.75, -2.27), 1.8, 1.1, .rotY(.pi))
        // The sail on its yard, laced to the wall.
        b.strut(Vec3(2.72, 6.05, -2.3), Vec3(2.72, 6.05, 2.3), 0.10, Tar.timber)
        b.cloth(Vec3(2.70, 6.0, -2.0), Vec3(2.70, 6.0, 2.0), Vec3(2.95, 2.0, 1.8), Vec3(2.95, 2.2, -1.8), belly: 0.1, sway: 0.25, cells: 8, color: { patchwork($0, 4, 4, seed: 9) })
        for i in 0..<9 { b.ring(0.08, 0.016, segments: 8, sides: 4, Tar.line, .translation(Vec3(2.72, 6.03, -1.95 + Float(i) * 0.49)) * .rotX(.pi / 2)) }
        stovepipe(&b, Vec3(1.5, 7.6, 1.5), 2.0)
        b.strut(Vec3(-2.3, 2.62, -1.9), Vec3(-2.3, 2.62, -2.7), 0.07, Tar.timber); b.hangingLamp(Vec3(-2.3, 2.48, -2.6), 1.3)
        return b.weathered(0.6, ground: 0.5)
    }

    /// Low shop of the ship's chandler: boat roof, striped awning, a counter hung with rope and lamps.
    static func chandlery() -> MeshBuilder {
        var b = MeshBuilder()
        footing(&b, 5.4, 3.6, 0.22, seed: 5)
        b.boards(Vec3(5.4, 2.6, 3.6), Tar.lime * 0.85, seed: 3)
        b.hull(half: 3.9, beam: 2.3, height: 1.9, strakes: 7, steps: 13, colors: [Tar.rust * 0.72, Tar.rust * 0.86, Tar.rust], .translation(Vec3(0, 4.35, 0)) * .rotY(.pi / 2) * .rotZ(.pi))
        for s in [Float(-1), 1] { b.gable(3.4, 1.35, Tar.lime * 0.8, seed: 12, .translation(Vec3(s * 2.62, 2.55, 0)) * .rotY(-s * .pi / 2)) }
        b.window(Vec3(-1.15, 1.45, -1.88), 2.3, 1.05)
        b.door(1.0, 1.7, Tar.teal, .translation(Vec3(1.5, 0.04, -1.86)))
        b.cloth(Vec3(-2.7, 2.55, -1.9), Vec3(0.5, 2.55, -1.9), Vec3(0.5, 2.05, -3.4), Vec3(-2.7, 2.05, -3.4), belly: 0.05, sway: 0.03, cells: 8, color: { q in Int(q.x * 8) % 2 == 0 ? Tar.ochre * 0.9 : Tar.sail })
        for i in 0..<8 { b.cloth(Vec3(-2.7 + Float(i) * 0.4, 2.06, -3.4), Vec3(-2.3 + Float(i) * 0.4, 2.06, -3.4), Vec3(-2.34 + Float(i) * 0.4, 1.80, -3.42), Vec3(-2.66 + Float(i) * 0.4, 1.80, -3.42), belly: 0.01, sway: 0.15, cells: 1, color: { _ in i % 2 == 0 ? Tar.ochre * 0.9 : Tar.sail }) }
        for x in [Float(-2.65), 0.45] { b.strut(Vec3(x, 0, -3.35), Vec3(x, 2.05, -3.35), 0.11, Tar.timber) }; b.strut(Vec3(-2.75, 2.04, -3.35), Vec3(0.55, 2.04, -3.35), 0.08, Tar.timber)
        b.box(Vec3(2.8, 0.10, 0.85), bevel: 0.02, .init(Tar.plankPale, .wood), .translation(Vec3(-1.1, 0.92, -2.5)))
        for i in 0..<7 { b.box(Vec3(0.34, 0.86, 0.6), bevel: 0.015, .init(Tar.plank * (0.8 + 0.08 * Float((i * 3) % 5)), .wood), .translation(Vec3(-2.15 + Float(i) * 0.35, 0.44, -2.5))) }
        for (i, x) in [Float(-2.1), -1.6, -0.5].enumerated() { for k in 0..<2 { b.ring(0.17 - 0.02 * Float(k), 0.055, segments: 14, sides: 6, .init(Tar.rope * (0.9 - 0.1 * Float(i % 2)), .fabric), .translation(Vec3(x, 1.03 + 0.10 * Float(k), -2.5))) } }
        for (x, c) in [(Float(-1.12), Tar.teal), (-0.92, Tar.rust), (0.05, Tar.ochre)] { b.lathe([Vec2(0, 0), Vec2(0.09, 0), Vec2(0.09, 0.2), Vec2(0.04, 0.26), Vec2(0.04, 0.32), Vec2(0, 0.32)], segments: 8, .init(c, .crystal), .translation(Vec3(x, 0.97, -2.42))) }
        for x in [Float(-2.1), -1.1, -0.1] { b.hangingLamp(Vec3(x, 1.96, -3.1), 0.85) }
        // Coils and blocks on the wall, barrels by the door, a brass anchor for a sign.
        for (x, y) in [(Float(2.35), Float(1.75)), (2.35, 1.15)] { b.ring(0.17, 0.05, segments: 14, sides: 5, Tar.line, .translation(Vec3(x, y, -2.0)) * .rotX(.pi / 2)) }
        for (x, r) in [(Float(2.95), Float(0.36)), (3.2, 0.28)] { b.barrel(Vec3(x, 0, x > 3 ? -0.9 : -1.6), r) }
        b.strut(Vec3(1.5, 2.45, -1.8), Vec3(1.5, 2.45, -3.0), 0.08, Tar.timber)
        for z in [Float(-2.35), -2.85] { b.rope(Vec3(1.5, 2.45, z), Vec3(1.5, 2.28, z), 0.014) }
        b.slab([Vec2(-0.42, -0.24), Vec2(0.42, -0.24), Vec2(0.48, 0), Vec2(0.42, 0.24), Vec2(-0.42, 0.24), Vec2(-0.48, 0)], depth: 0.06, bevel: 0.015, .init(Tar.teal * 0.9, .wood), .translation(Vec3(1.5, 2.04, -2.6)) * .rotY(.pi / 2))
        for s in [Float(-1), 1] { let m = T.translation(Vec3(1.5 + s * 0.045, 2.02, -2.6)) * .rotY(.pi / 2); b.limb([Vec3(0, -0.13, 0), Vec3(0, 0.12, 0)], [0.018], steps: 1, segments: 5, Tar.brassy, m); b.limb([Vec3(-0.13, -0.03, 0), Vec3(-0.07, -0.12, 0), Vec3(0.07, -0.12, 0), Vec3(0.13, -0.03, 0)], [0.012, 0.02, 0.012], steps: 6, segments: 5, Tar.brassy, m); b.ring(0.035, 0.012, segments: 8, sides: 4, Tar.brassy, m * .translation(Vec3(0, 0.155, 0)) * .rotX(.pi / 2)) }
        stovepipe(&b, Vec3(-1.6, 3.6, 0.7), 1.5)
        return b.weathered(0.5, ground: 0.4)
    }

    /// Fisher's cottage: rubble footing, limewashed boards, a steep shake roof held down with ropes and stones.
    static func harbourHouse() -> MeshBuilder {
        var b = MeshBuilder()
        footing(&b, 4.4, 4.8, 0.45, seed: 1)
        b.boards(Vec3(4.4, 2.55, 4.8), Tar.lime * 0.92, seed: 21)
        b.shakes(5.4, 5.9, 2.5, Tar.slate * 1.05, seed: 3, .translation(Vec3(0, 2.42, 0)))
        for s in [Float(0), .pi] { b.gable(4.5, 2.1, Tar.teal, seed: 8, .rotY(s) * .translation(Vec3(0, 2.50, -2.38))) }
        stormRopes(&b, 5.4, 2.5, at: [-1.7, 0.1, 1.8], 2.42)
        b.door(1.05, 1.7, Tar.rust, .translation(Vec3(0.95, 0.10, -2.45)))
        b.window(Vec3(-0.95, 1.55, -2.46), 1.1, 0.95, shutters: Tar.teal * 1.15); b.window(Vec3(0, 3.45, -2.50), 0.8, 0.7)
        for s in [Float(-1), 1] { b.window(Vec3(0.5 * s, 1.5, -2.26), 1.0, 0.9, shutters: Tar.teal * 1.15, .rotY(s * .pi / 2)) }
        // Porch roof on two posts, lamp, bench with boots, firewood.
        for x in [Float(0.15), 1.75] { b.strut(Vec3(x, 0, -3.35), Vec3(x, 2.05, -3.35), 0.11, Tar.timber) }
        for i in 0..<6 { b.box(Vec3(0.32, 0.05, 1.25), bevel: 0.01, .init(Tar.slate * (0.85 + 0.07 * Float((i * 2) % 5)), .wood), .translation(Vec3(0.05 + Float(i) * 0.36, 2.23, -2.92)) * .rotX(-0.22)) }
        b.box(Vec3(2.1, 0.09, 0.09), bevel: 0.01, Tar.timber, .translation(Vec3(0.95, 2.07, -3.35))); b.hangingLamp(Vec3(1.75, 1.95, -3.35), 0.95)
        b.box(Vec3(1.35, 0.08, 0.38), bevel: 0.02, .init(Tar.plankPale, .wood), .translation(Vec3(-1.0, 0.46, -2.85))); for x in [Float(-1.5), -0.5] { b.box(Vec3(0.09, 0.44, 0.34), bevel: 0.01, Tar.timber, .translation(Vec3(x, 0.21, -2.85))) }
        for x in [Float(-0.92), -0.70] { b.limb([Vec3(x, 0.80, -2.80), Vec3(x, 0.58, -2.80), Vec3(x, 0.56, -2.95)], [0.075, 0.07, 0.065], steps: 6, segments: 7, .init(Tar.ochre * 0.55, .leather)) }
        for r in 0..<4 { for i in 0..<(7 - r) { let g = Noise.hash(Int32(r), Int32(i), 6); b.cylinder(bottom: 0.115, top: 0.115, height: 0.62, segments: 7, .init(Tar.plank * (0.75 + 0.5 * g), .wood), .translation(Vec3(2.32, 0.12 + 0.20 * Float(r), -1.45 + 0.24 * Float(i) + 0.12 * Float(r) - 0.6)) * .rotZ(-.pi / 2)) } }
        stovepipe(&b, Vec3(-1.35, 3.6, 1.2), 1.8, 0.19)
        return b.weathered(0.55, ground: 0.5)
    }

    /// Round hut of bent staves roofed with the nose of an old gasbag.
    static func canvasHouse() -> MeshBuilder {
        var b = MeshBuilder()
        b.cylinder(bottom: 2.5, top: 2.45, height: 0.62, segments: 26, .init(Tar.rock * 0.9, .stone), .translation(Vec3(0, -0.5, 0)))
        b.cylinder(bottom: 2.02, top: 2.02, height: 2.0, segments: 26, .init(Tar.plank * 0.6, .wood), .translation(Vec3(0, 0.1, 0)))
        for i in 0..<30 { let a = Float(i) / 30 * 2 * .pi, g = Noise.hash(Int32(i), 4, 4); b.box(Vec3(0.415, 2.0, 0.09), bevel: 0, .init(Tar.plank * (0.78 + 0.36 * g), .wood), .rotY(a) * .translation(Vec3(0, 1.1, -2.06 - 0.03 * g))) }
        for y in [Float(0.45), 1.92] { b.ring(2.13, 0.055, segments: 34, sides: 5, Tar.irony, .translation(Vec3(0, y, 0))) }
        b.gasbag(2.35, 2.62, gores: 14, bands: 4, fine: (4, 3), full: 0.6, seam: 0.045, range: -0.04...0.985, .translation(Vec3(0, 2.02, 0)) * .rotX(.pi / 2)) { g, j in
            let h = Noise.hash(Int32(g), Int32(j), 15); return h > 0.88 ? Tar.ochre * 0.85 : h > 0.78 ? Tar.rust * 0.9 : g % 2 == 0 ? Tar.slate * (0.80 + 0.25 * h) : Tar.sail * (0.66 + 0.25 * h) }
        b.disc(radius: 2.55, segments: 28, .init(Tar.beam * 0.6, .wood), .translation(Vec3(0, 2.06, 0)) * .rotX(.pi)); b.ring(2.60, 0.07, segments: 34, sides: 6, .init(Tar.rope * 0.8, .fabric), .translation(Vec3(0, 2.03, 0)))
        for i in 0..<14 { let a = (Float(i) + 0.5) / 14 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)); b.rope(d * 2.62 + Vec3(0, 2.02, 0), d * 2.12 + Vec3(0, 1.45, 0), 0.02); b.strut(d * 2.10 + Vec3(0, 1.38, 0), d * 2.10 + Vec3(0, 1.56, 0), 0.05, Tar.timber) }
        b.lathe([Vec2(0.62, 4.02), Vec2(0.60, 4.18), Vec2(0.36, 4.32), Vec2(0.22, 4.34)], segments: 14, Tar.brassy); stovepipe(&b, Vec3(0, 4.2, 0), 0.9, 0.18)
        b.door(1.0, 1.65, Tar.teal * 1.1, .translation(Vec3(0, 0.12, -2.08)))
        for a in [Float(-1.05), 1.05, .pi] { b.window(Vec3(0, 1.25, -2.12), 0.72, 0.72, .rotY(a)) }
        // Eave over the door, lamp, a line of washing.
        b.cloth(Vec3(-0.8, 2.0, -2.45), Vec3(0.8, 2.0, -2.45), Vec3(0.7, 1.86, -3.2), Vec3(-0.7, 1.86, -3.2), belly: 0.03, sway: 0.04, cells: 4, color: { q in Int(q.x * 4) % 2 == 0 ? Tar.sail : Tar.teal * 1.1 }); for x in [Float(-0.7), 0.7] { b.strut(Vec3(x, 0, -3.18), Vec3(x, 1.88, -3.18), 0.08, Tar.timber) }
        b.hangingLamp(Vec3(-0.7, 1.80, -3.3), 0.85); b.barrel(Vec3(1.45, 0.05, -2.35), 0.33)
        return b.weathered(0.5, ground: 0.4)
    }

    /// Narrow lodging house, three storeys that have settled at different angles, with an outside stair.
    static func lodgingHouse() -> MeshBuilder {
        var b = MeshBuilder()
        footing(&b, 3.4, 3.6, 0.6, seed: 9)
        b.boards(Vec3(3.4, 2.5, 3.6), Tar.plank * 0.85, seed: 41)
        let m2 = T.translation(Vec3(0.10, 2.5, -0.06)) * .rotZ(-0.022), m3 = m2 * .translation(Vec3(-0.16, 2.42, 0.02)) * .rotZ(0.045)
        b.boards(Vec3(3.7, 2.4, 3.9), Tar.rust * 0.85, seed: 42, m2); b.boards(Vec3(3.5, 2.2, 3.7), Tar.lime * 0.9, seed: 43, m3)
        for (m, w, d) in [(m2, Float(3.9), Float(4.1)), (m3, 3.8, 4.0)] { b.box(Vec3(w, 0.2, d), bevel: 0.04, Tar.timber, m) }
        for x in [Float(-1.4), 1.4] { b.strut(Vec3(x, 1.85, -1.78), Vec3(x, 2.45, -2.0), 0.15, Tar.timber) }
        b.shakes(4.3, 4.8, 1.75, Tar.teal * 1.02, seed: 13, m3 * .translation(Vec3(0, 2.12, 0)))
        for s in [Float(0), .pi] { b.gable(3.6, 1.47, Tar.lime * 0.85, seed: 18, m3 * .rotY(s) * .translation(Vec3(0, 2.18, -1.84))) }
        b.door(1.0, 1.7, Tar.ochre * 0.7, .translation(Vec3(-0.75, 0.08, -1.85)))
        b.window(Vec3(0.85, 1.5, -1.86), 0.9, 0.85)
        for x in [Float(-0.85), 0.85] { b.window(Vec3(x, 1.35, -2.01), 0.85, 0.95, shutters: Tar.lime * 0.9, m2); b.window(Vec3(x, 1.2, -1.91), 0.75, 0.8, m3) }
        b.window(Vec3(0, 2.75, -1.92), 0.55, 0.5, m3)
        b.window(Vec3(0.3, 1.35, -1.91), 1.0, 0.95, m2 * .rotY(.pi / 2)); b.window(Vec3(0, 1.2, -1.81), 1.0, 0.8, m3 * .rotY(.pi / 2)); b.window(Vec3(0, 1.2, -1.81), 1.0, 0.8, m3 * .rotY(-.pi / 2))
        // Balcony box with a flower pot, stair along +X to a landing with a door.
        b.box(Vec3(1.2, 0.18, 0.28), bevel: 0.02, .init(Tar.plankPale, .wood), m3 * .translation(Vec3(0.85, 0.70, -2.10))); for i in 0..<6 { b.puff(Vec3(0.12, 0.13, 0.12), 2, .init([Tar.lichen, Tar.lichen * 0.8, Tar.rust * 1.3][i % 3], .foliage), m3 * .translation(Vec3(0.36 + 0.2 * Float(i), 0.86, -2.10))) }
        let side = T.translation(Vec3(1.98, 0, 0)) * .rotY(-.pi / 2)                          // local -Z points to +X of the house
        for i in 0..<10 { b.box(Vec3(0.34, 0.07, 0.85), bevel: 0.015, .init(Tar.plankPale * (0.85 + 0.06 * Float(i % 3)), .wood), .translation(Vec3(2.42, 0.22 + 0.25 * Float(i), -2.35 + 0.29 * Float(i))) * .rotY(.pi / 2)) }
        for x in [Float(2.02), 2.82] { b.strut(Vec3(x, -0.05, -2.62), Vec3(x, 2.45, 0.28), 0.12, Tar.timber) }
        b.box(Vec3(0.98, 0.10, 1.4), bevel: 0.02, .init(Tar.plank, .wood), .translation(Vec3(2.42, 2.50, 1.0))); for z in [Float(0.4), 1.6] { b.strut(Vec3(2.84, -0.4, z), Vec3(2.84, 3.4, z), 0.12, Tar.timber) }
        b.strut(Vec3(2.84, 0.85, -2.6), Vec3(2.84, 3.35, 0.4), 0.07, Tar.timber); b.strut(Vec3(2.84, -0.1, -2.6), Vec3(2.84, 0.9, -2.6), 0.10, Tar.timber); b.strut(Vec3(2.84, 3.35, 0.4), Vec3(2.84, 3.35, 1.6), 0.07, Tar.timber)
        b.door(0.9, 1.65, Tar.ochre * 0.8, pane: false, .translation(Vec3(0, 2.55, 1.0)) * side)
        b.hangingLamp(Vec3(-1.45, 2.30, -2.05), 1.0); stovepipe(&b, Vec3(-1.0, 7.6, 1.1), 1.9, 0.16)
        return b.weathered(0.55, ground: 0.5)
    }

    /// The harbour light: rubble base, boarded tower, gallery, a lamp room with a brass lens, and the yard for the storm signals.
    static func harbourLight() -> MeshBuilder {
        var b = MeshBuilder()
        for r in 0..<8 { let y = Float(r) * 0.56 - 0.5, rad = 2.95 - 0.085 * Float(r), n = 16; for i in 0..<n {
            let g = Noise.hash(Int32(i), Int32(r), 60), a = (Float(i) + (r % 2 == 0 ? 0 : 0.5)) / Float(n) * 2 * .pi
            b.box(Vec3(2 * .pi * rad / Float(n) * 0.985, 0.545, 0.5), bevel: 0.07, .init(lerp(Tar.rockDark, Tar.rockPale, 0.25 + 0.6 * g), .stone), .rotY(a) * .translation(Vec3(0, y + 0.28, -rad + 0.2 + 0.05 * g)))
        } }
        b.cylinder(bottom: 2.6, top: 2.2, height: 4.4, segments: 20, .init(Tar.rockDark * 0.7, .stone), .translation(Vec3(0, -0.4, 0)))
        b.lathe([Vec2(2.2, 3.9), Vec2(2.62, 3.95), Vec2(2.62, 4.15), Vec2(2.1, 4.22)], segments: 24, .init(Tar.rockPale, .stone))
        func rad(_ y: Float) -> Float { lerp(2.05, 1.22, pow((y - 4.1) / 8.6, 0.8)) }
        // Lapped boards, limewashed, with one broad tarred band.
        for i in 0..<21 { let y = 4.1 + Float(i) * 0.41, red = (8...13).contains(i), g = Noise.hash(Int32(i), 3, 3)
            b.lathe([Vec2(rad(y) + 0.10, y), Vec2(rad(y) + 0.10, y), Vec2(rad(y + 0.43) + 0.02, y + 0.43)], segments: 22, .init((red ? Tar.slate * 0.62 : Tar.lime) * (0.84 + 0.22 * g), .matte))
            b.lathe([Vec2(rad(y) - 0.1, y), Vec2(rad(y) + 0.10, y)], segments: 22, .init(Tar.beam * 0.6, .wood)) }
        for i in 0..<8 { let a = (Float(i) + 0.5) / 8 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)); b.strut(d * (rad(4.15) + 0.12) + Vec3(0, 4.1, 0), d * (rad(12.7) + 0.12) + Vec3(0, 12.7, 0), 0.16, Tar.timber) }
        for (y, a) in [(Float(5.6), Float(0.0)), (8.0, 1.2), (10.4, -1.0), (6.8, 3.3)] { b.window(Vec3(0, y, -rad(y) - 0.10), 0.62, 0.85, .rotY(a)) }
        b.door(1.1, 1.75, Tar.teal, .translation(Vec3(0, 0.55, -2.93))); for i in 0..<3 { b.box(Vec3(1.7 + 0.3 * Float(i), 0.2, 0.42), bevel: 0.04, .init(Tar.rockPale * 0.85, .stone), .translation(Vec3(0, 0.46 - 0.19 * Float(i), -3.35 - 0.36 * Float(i)))) }
        // Gallery.
        b.lathe([Vec2(1.2, 12.55), Vec2(2.15, 12.62), Vec2(2.2, 12.68), Vec2(2.2, 12.82), Vec2(2.15, 12.86), Vec2(0, 12.86)], segments: 26, .init(Tar.plank, .wood))
        for i in 0..<12 { let a = Float(i) / 12 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)); b.strut(d * 1.25 + Vec3(0, 11.6, 0), d * 2.05 + Vec3(0, 12.6, 0), 0.11, Tar.timber); b.strut(d * 2.10 + Vec3(0, 12.8, 0), d * 2.10 + Vec3(0, 13.75, 0), 0.07, Tar.irony) }
        for y in [Float(13.25), 13.75] { b.ring(2.10, 0.035, segments: 30, sides: 5, Tar.irony, .translation(Vec3(0, y, 0))) }
        // Lamp room: amber glass between ribs, a stepped lens, slate cap.
        b.cylinder(bottom: 1.18, top: 1.18, height: 0.55, segments: 16, .init(Tar.teal, .wood), .translation(Vec3(0, 12.84, 0)))
        b.lathe([Vec2(1.02, 13.36), Vec2(1.02, 15.0)], segments: 16, .init(Pal.hex(0xE9A24C), .glow, emissive: 1.1))
        b.lathe([Vec2(0, 13.5), Vec2(0.35, 13.5), Vec2(0.62, 13.8), Vec2(0.62, 14.5), Vec2(0.35, 14.85), Vec2(0, 14.85)], segments: 14, .init(Tar.lamp, .glow, emissive: 4))
        for i in 0..<8 { let a = Float(i) / 8 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)) * 1.08; b.strut(d + Vec3(0, 13.36, 0), d + Vec3(0, 15.04, 0), 0.08, Tar.irony) }
        for y in [Float(13.4), 13.95, 14.5, 15.0] { b.ring(1.08, 0.04, segments: 24, sides: 5, Tar.irony, .translation(Vec3(0, y, 0))) }
        b.lathe([Vec2(0.9, 15.0), Vec2(1.55, 14.98), Vec2(1.58, 15.06), Vec2(0.95, 15.62), Vec2(0.42, 16.1), Vec2(0.26, 16.2), Vec2(0.26, 16.42), Vec2(0, 16.62)], segments: 18, .init(Tar.slate * 0.85, .stone))
        b.strut(Vec3(0, 16.4, 0), Vec3(0, 17.7, 0), 0.06, Tar.irony)
        b.cloth(Vec3(0.05, 17.6, 0), Vec3(0.05, 17.05, 0), Vec3(1.25, 17.25, 0.1), Vec3(1.25, 17.4, 0.1), belly: 0.05, sway: 0.5, cells: 4, color: { _ in Tar.rust })
        // Signal yard with storm cones and a ball, keeper's lean-to with stores.
        b.strut(Vec3(1.2, 11.2, 0), Vec3(4.4, 13.0, 0), 0.14, Tar.timber); b.rope(Vec3(1.1, 14.9, 0), Vec3(4.3, 12.95, 0), 0.025)
        for (x, y, k) in [(Float(4.2), Float(11.7), 0), (4.2, 10.6, 1), (3.2, 10.9, 2)] {
            b.rope(Vec3(x, lerp(11.2, 13.0, (x - 1.2) / 3.2), 0), Vec3(x, y - 0.4, 0), 0.018)
            if k == 2 { b.puff(Vec3(repeating: 0.36), 4, .init(Tar.pitch * 1.3, .fabric), .translation(Vec3(x, y, 0))) } else { b.lathe([Vec2(0, -0.42), Vec2(0.42, -0.40), Vec2(0.40, -0.34), Vec2(0.03, 0.45), Vec2(0, 0.45)], segments: 12, .init(k == 0 ? Tar.rust : Tar.pitch * 1.3, .fabric), .translation(Vec3(x, y, 0))) }
        }
        let shed = T.translation(Vec3(3.35, 0, 0.6)); b.boards(Vec3(2.0, 1.9, 2.6), Tar.plank * 0.85, seed: 77, shed)
        for i in 0..<8 { b.box(Vec3(2.5, 0.06, 0.40), bevel: 0.01, .init(Tar.slate * (0.8 + 0.08 * Float((i * 3) % 5)), .wood), shed * .translation(Vec3(0.02, 2.12, -1.4 + 0.4 * Float(i))) * .rotZ(-0.26)) }
        b.door(0.95, 1.55, Tar.rust, pane: false, shed * .translation(Vec3(0, 0.04, -1.32))); b.barrel(Vec3(4.75, 0, -0.4), 0.36); b.crate(Vec3(repeating: 0.8), Tar.plankPale, .trs(Vec3(4.85, 0.4, 0.75), yaw: 0.3))
        b.hangingLamp(Vec3(-0.95, 2.55, -3.05), 1.1)
        return b.weathered(0.7, ground: 0.6)
    }
}
