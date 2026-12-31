import Foundation
import simd

private typealias T = simd_float4x4

/// What one walks, rides and floats on in Neverdusk: decks, bridges, stairs, ramps, rails for the hoverboard, the canal and its sluice.
/// Everything to stand on has one flat top; the sizes beside the MeshID cases are those of a plain box or wedge to collide with.
nonisolated extension CityKit {
    // MARK: Decks

    /// Slabs with open joints on a dark bed, tops exactly at y 0.
    private mutating func slabs(_ lo: Vec2, _ hi: Vec2, _ nx: Int, _ nz: Int, seed: Int = 0) {
        let d = (hi - lo) / Vec2(Float(nx), Float(nz))
        for x in 0..<nx { for z in 0..<nz {
            let h = Noise.hash(Int32(x), Int32(z), Int32(40 + seed)), p = lo + d * Vec2(Float(x), Float(z)), tone = Pal.hex(0x5A616C) * (0.86 + 0.26 * h)
            block(Vec3(p.x + 0.012, -0.14, p.y + 0.012), Vec3(p.x + d.x - 0.012, 0, p.y + d.y - 0.012), Paint(tone, Self.paving ?? .matte), bevel: 0.018)
        } }
    }
    /// Piece of street, 6 x 6 m, on a frame of beams.
    static func deck() -> MeshBuilder {
        var k = CityKit()
        k.block(Vec3(-2.86, -0.5, -2.86), Vec3(2.86, -0.07, 2.86), dark, bevel: 0.02); k.slabs(Vec2(-2.78, -2.78), Vec2(2.78, 2.78), 3, 5)
        for s in [Float(-1), 1] {
            k.block(Vec3(-3, -0.55, s * 2.89 - 0.11), Vec3(3, 0, s * 2.89 + 0.11), trim, bevel: 0.03); k.block(Vec3(s * 2.89 - 0.11, -0.55, -2.79), Vec3(s * 2.89 + 0.11, 0, 2.79), trim, bevel: 0.03)
            for x in 0..<4 { let c = -2.25 + 1.5 * Float(x); k.block(Vec3(c - 0.05, -0.42, s * 3.0 - 0.03), Vec3(c + 0.05, -0.12, s * 3.0 + 0.03), iron, bevel: 0.01); k.block(Vec3(s * 3.0 - 0.03, -0.42, c - 0.05), Vec3(s * 3.0 + 0.03, -0.12, c + 0.05), iron, bevel: 0.01) }
            k.block(Vec3(-2.8, -1.0, s * 1.5 - 0.14), Vec3(2.8, -0.5, s * 1.5 + 0.14), iron, bevel: 0.03); k.block(Vec3(-2.8, -1.06, s * 1.5 - 0.24), Vec3(2.8, -0.98, s * 1.5 + 0.24), iron, bevel: 0.01)
        }
        k.pipe([Vec3(-2.9, -0.72, 0.4), Vec3(1.2, -0.72, 0.4), Vec3(1.5, -0.86, 0.4), Vec3(1.5, -1.3, 0.4)], 0.09, copper); k.pipe([Vec3(-2.9, -0.66, -0.2), Vec3(2.9, -0.66, -0.2)], 0.05, rust)
        return k.done(shade: 0.4)
    }
    /// Footbridge, 8 m along Z and 2.4 m between the rails, hung from two bowed beams.
    static func bridge() -> MeshBuilder {
        var k = CityKit()
        for i in 0..<16 { let z = -4 + 0.5 * Float(i); k.block(Vec3(-1.22, -0.09, z + 0.012), Vec3(1.22, 0, z + 0.488), i % 5 == 2 ? cloth(0x6C5C46) : oak, bevel: 0.015) }
        for s in [Float(-1), 1] {
            k.block(Vec3(s * 1.28 - 0.08, -0.34, -4), Vec3(s * 1.28 + 0.08, 0.05, 4), trim, bevel: 0.03); k.block(Vec3(s * 0.6 - 0.06, -0.30, -4), Vec3(s * 0.6 + 0.06, -0.09, 4), iron, bevel: 0.02)
            func y(_ z: Float) -> Float { 0.98 + 0.55 * (1 - z * z / 16) }
            let bow = (0...12).map { let z = -4 + Float($0) / 12 * 8; return Vec3(s * 1.32, y(z), z) }; k.pipe(bow, 0.055, iron)
            for i in 0...8 { let z = -3.9 + Float(i) * 0.975; k.rod(Vec3(s * 1.32, 0, z), Vec3(s * 1.32, y(z), z), 0.022, iron, sides: 5); if i < 8 { k.rod(Vec3(s * 1.32, i % 2 == 0 ? 0.05 : y(z), z), Vec3(s * 1.32, i % 2 == 0 ? y(z + 0.975) : 0.05, z + 0.975), 0.011, iron, sides: 3) } }
            for z in [Float(-3.98), 3.98] { k.block(Vec3(s * 1.32 - 0.09, -0.3, z - 0.09), Vec3(s * 1.32 + 0.09, 1.2, z + 0.09), trim, bevel: 0.03); k.b.puff(Vec3(0.075, 0.09, 0.075), 3, warm(3), .translation(Vec3(s * 1.32, 1.3, z))) }
            k.block(Vec3(s * 1.16 - 0.015, 0.005, -3.8), Vec3(s * 1.16 + 0.015, 0.03, 3.8), Paint(Pal.hex(0xFFC98A), .glow, emissive: 1.2), bevel: 0)
        }
        for z in [Float(-3), -1, 1, 3] { k.block(Vec3(-1.25, -0.28, z - 0.06), Vec3(1.25, -0.10, z + 0.06), iron, bevel: 0.01) }
        return k.done(shade: 0.3)
    }

    // MARK: Up and down

    /// Eight steps between closed cheeks: 2.4 m wide, 1.6 m up over 2.8 m towards -Z; pivot = foot of the first step. Flights join end to end.
    static func stairs() -> MeshBuilder {
        var k = CityKit(); let n = 8, rise: Float = 0.2, run: Float = 0.35
        for i in 0..<n { let z = -Float(i) * run, y = Float(i + 1) * rise; k.block(Vec3(-1.18, y - 0.07, z - run - 0.02), Vec3(1.18, y, z + 0.03), pale, bevel: 0.018); k.block(Vec3(-1.16, max(y - 0.6, 0), z - run), Vec3(1.16, y - 0.07, z), dark, bevel: 0); k.block(Vec3(-1.05, y - 0.001, z - 0.03), Vec3(1.05, y + 0.006, z + 0.0), brass, bevel: 0) }
        k.block(Vec3(-1.18, 0, -2.79), Vec3(1.18, 1.53, -2.70), slate, bevel: 0.01)                                        // closed at the back
        for s in [Float(-1), 1] {
            let x = s * 1.27, cheek = [Vec2(-0.12, 0), Vec2(2.8, 0), Vec2(2.8, 1.72), Vec2(2.72, 1.72), Vec2(-0.12, 0.24)]          // z runs backwards: (distance climbed, height)
            k.b.slab(cheek, depth: 0.18, bevel: 0.025, slate, .translation(Vec3(x, 0, 0)) * .rotY(.pi / 2))
            k.pipe([Vec3(x, 0.98, 0.12), Vec3(x, 1.0, 0), Vec3(x, 2.6, -2.8)], 0.04, iron); for i in 0...3 { let t = Float(i) / 3 * 0.96 + 0.02; k.rod(Vec3(x, 0.2 + 1.55 * t, -2.8 * t), Vec3(x, 1.0 + 1.6 * t, -2.8 * t), 0.02, iron, sides: 5) }
            k.rod(Vec3(x, 0.6, 0), Vec3(x, 2.2, -2.8), 0.014, iron, sides: 4)
        }
        return k.done(shade: 0.35)
    }
    /// Outside stair along a wall, one floor high: landing 1.1 m deep at y 3.2, flight from the right foot to the left head. Pivot = foot of the wall, middle; juts to -Z. Turn every second one's x round.
    static func fireStair() -> MeshBuilder {
        var k = CityKit(); let z0: Float = -1.12, z1: Float = -0.10, steps = 15
        for i in 0..<steps { let t = (Float(i) + 0.5) / Float(steps), x = lerp(Float(1.9), -1.3, t), y = Float(i + 1) / Float(steps) * 3.2 - 0.04; k.block(Vec3(x - 0.12, y - 0.03, z0 + 0.05), Vec3(x + 0.12, y, z1 - 0.05), iron, bevel: 0) }
        for z in [z0 + 0.03, z1 - 0.03] { k.b.box(Vec3(4.55, 0.18, 0.04), bevel: 0.01, trim, .translation(Vec3(0.3, 1.62, z)) * .rotZ(-atan2(3.2, 3.2) * 1.0)) }
        k.pipe([Vec3(2.0, 0.95, z0), Vec3(-1.3, 4.2, z0), Vec3(-2.4, 4.2, z0), Vec3(-2.4, 4.2, z1)], 0.025, iron, sides: 5); for i in 0..<5 { let t = Float(i) / 4; k.rod(Vec3(lerp(1.9, -1.3, t), 3.2 * t, z0), Vec3(lerp(1.9, -1.3, t), 0.98 + 3.2 * t, z0), 0.016, iron, sides: 4) }
        k.block(Vec3(-2.45, 3.12, z0), Vec3(-1.25, 3.2, z1), iron, bevel: 0.01); for i in 0..<4 { let x = -2.4 + 0.36 * Float(i); k.rod(Vec3(x, 3.2, z0), Vec3(x, 4.2, z0), 0.014, iron, sides: 4) }
        for x in [Float(-2.35), -1.35] { k.rod(Vec3(x, 3.1, z0 + 0.1), Vec3(x, 2.2, 0), 0.03, trim, sides: 5) }; k.plant(Vec3(-2.15, 3.2, -0.45), 0.9, leaves: 7, seed: 31)
        return k.done(shade: 0)
    }
    /// Ramp for riders: 3 m wide, 1.2 m up over 3.6 m towards -Z, open drop behind; lit lip and chevrons. Pivot = foot of the slope.
    static func ramp() -> MeshBuilder {
        var k = CityKit(); let h: Float = 1.2, l: Float = 3.6
        k.b.slab([Vec2(0.15, 0), Vec2(l - 0.02, 0), Vec2(l - 0.02, h - 0.07)], depth: 2.7, bevel: 0.02, trim, .rotY(.pi / 2))
        let pitch = atan2(h, l), long = (h * h + l * l).squareRoot(), t = T.rotX(pitch)
        for i in 0..<6 { let z0 = -Float(i) * long / 6; k.b.box(Vec3(3.0, 0.06, long / 6 - 0.02), bevel: 0.015, slate, t * .translation(Vec3(0, -0.03, z0 - long / 12))) }
        for i in 0..<3 { for s in [Float(-1), 1] { k.b.box(Vec3(0.62, 0.012, 0.09), bevel: 0, Paint(mint, .glow, emissive: 1.1), t * .translation(Vec3(s * 0.24, 0.006, -0.95 - Float(i) * 0.75)) * .rotY(s * 0.62)) } }
        for s in [Float(-1), 1] {
            k.b.box(Vec3(0.10, 0.16, long), bevel: 0.025, rust, t * .translation(Vec3(s * 1.5, 0, -long * 0.5)))
            for z in [Float(-1.7), -3.45] { k.block(Vec3(s * 1.42 - 0.08, 0, z - 0.08), Vec3(s * 1.42 + 0.08, -z / l * h - 0.04, z + 0.08), iron, bevel: 0.02) }
        }
        k.block(Vec3(-1.5, h - 0.14, -l - 0.06), Vec3(1.5, h - 0.04, -l + 0.02), trim, bevel: 0.02); k.block(Vec3(-1.4, h - 0.11, -l - 0.09), Vec3(1.4, h - 0.07, -l - 0.05), Paint(Pal.hex(0xFFC98A), .glow, emissive: 1.8), bevel: 0)
        for i in 0..<4 { k.rod(Vec3(-1.3 + Float(i) * 0.65, 0, -l), Vec3(-0.65 + Float(i) * 0.65, h - 0.14, -l), 0.03, iron, sides: 5) }
        return k.done(shade: 0.3)
    }

    // MARK: Rails to glide along. The rider's line is the top of the tube: y 0.95 on posts, y 0 for the cable.

    static let glideTop: Float = 0.95
    /// Tube with a line of light under it, along `p`, and posts at `posts` (indices of `p`).
    private mutating func glide(_ p: [Vec3], posts: [Int]) {
        pipe(p, 0.075, Self.pale, sides: 10); let low = p.map { $0 - Vec3(0, 0.10, 0) }; pipe(low, 0.022, Paint(Self.mint, .glow, emissive: 1.5), sides: 5)
        for e in [p[0], p[p.count - 1]] { b.puff(Vec3(0.09, 0.09, 0.09), 3, Self.brass, .translation(e)) }
        for i in posts where p[i].y > 0.3 {
            let q = p[i]; b.lathe([Vec2(0, 0), Vec2(0.17, 0), Vec2(0.16, 0.05), Vec2(0.055, 0.12), Vec2(0.045, q.y - 0.22), Vec2(0.09, q.y - 0.06), Vec2(0, q.y - 0.04)], segments: 9, Self.trim, .translation(Vec3(q.x, 0, q.z)))
        }
    }
    static func glideRail() -> MeshBuilder { var k = CityKit(); let y = glideTop - 0.075; k.glide((0...6).map { Vec3(0, y, 3 - Float($0)) }, posts: [1, 3, 5]); return k.done(shade: 0) }
    static func glideBend() -> MeshBuilder { var k = CityKit(); let y = glideTop - 0.075; k.glide((0...12).map { let a = Float($0) / 12 * .pi / 2; return Vec3(4 - 4 * cos(a), y, -4 * sin(a)) }, posts: [2, 6, 10]); return k.done(shade: 0) }
    /// The end one gets on by: swings up from the ground towards -Z, 2.6 m long.
    static func glideStart() -> MeshBuilder { var k = CityKit(); let y = glideTop - 0.075; k.glide((0...10).map { let t = Float($0) / 10; return Vec3(0, lerp(0.05, y, smoothstep01(t)), -2.6 * t) }, posts: [7]); k.block(Vec3(-0.3, 0, -0.35), Vec3(0.3, 0.05, 0.35), trim, bevel: 0.02); return k.done(shade: 0) }
    /// Height of the gliding cable at `z` from its middle (-6 ... 6).
    static func cableTop(_ z: Float) -> Float { -0.55 * (1 - z * z / 36) }
    /// Heavy cable, 12 m along Z between two hooks at y 0, sagging 0.55 (see `cableTop`), with small lamps on its underside.
    static func glideCable() -> MeshBuilder {
        var k = CityKit(); let p = (0...16).map { let z = 6 - Float($0) * 0.75; return Vec3(0, cableTop(z) - 0.06, z) }
        k.pipe(p, 0.06, rubber, sides: 8); k.pipe(p.map { $0 - Vec3(0, 0.16 + 0.05 * cos($0.z * 2.09), 0) }, 0.016, copper, sides: 4)
        for i in stride(from: 1, to: 16, by: 2) { k.b.lathe([Vec2(0, -0.30), Vec2(0.035, -0.27), Vec2(0.035, -0.2), Vec2(0.085, -0.04), Vec2(0.085, 0.045), Vec2(0, 0.05)], segments: 7, trim, .translation(p[i])); k.b.bead(0.04, Paint(mint, .glow, emissive: 1.8), .translation(p[i] - Vec3(0, 0.33, 0))) }
        for s in [Float(-1), 1] { k.b.lathe([Vec2(0, -0.2), Vec2(0.13, -0.2), Vec2(0.15, 0), Vec2(0.13, 0.2), Vec2(0, 0.2)], segments: 10, brass, .translation(Vec3(0, -0.06, s * 5.95)) * .rotX(.pi / 2)) }
        return k.done(shade: 0)
    }

    // MARK: Canal

    /// Quay wall, 6 m along X, faces -Z; pivot = front edge of its top; 4.5 m deep, 0.8 m thick to +Z.
    static func canalWall() -> MeshBuilder {
        var k = CityKit(); let h: Float = 4.5
        k.block(Vec3(-3, -h, 0.12), Vec3(3, -0.24, 0.8), slate, bevel: 0.02)
        for (i, x) in [Float(-2.4), 0, 2.4].enumerated() { k.block(Vec3(x - 0.32, -h, -0.06), Vec3(x + 0.32, -0.3, 0.2), slate, bevel: 0.05); if i != 1 { k.b.ring(0.13, 0.025, segments: 12, sides: 5, rust, .translation(Vec3(x, -1.15, -0.10)) * .rotX(.pi / 2)) } }
        for r in 0..<4 { for c in 0..<4 { let w: Float = 0.86, x = (c < 2 ? -2.05 : 0.35) + Float(c % 2) * 0.88, y = -h + 0.25 + Float(r) * 0.98, tone = Pal.hex(0x59626E) * (0.82 + 0.3 * Noise.hash(Int32(r), Int32(c), 3)); k.block(Vec3(x, y, 0.05), Vec3(x + w, y + 0.94, 0.2), Paint(tone, paving ?? .stone), bevel: 0.025) } }
        for i in 0..<4 { let x = -3 + 1.5 * Float(i); k.block(Vec3(x + 0.01, -0.26, 0), Vec3(x + 1.49, 0.02, 0.8), pale, bevel: 0.03) }
        k.block(Vec3(-3, -3.7, -0.09), Vec3(3, -3.52, 0.12), Paint(Pal.hex(0x3E5248), .matte), bevel: 0.03); k.block(Vec3(-3, -h, -0.03), Vec3(3, -3.7, 0.12), Paint(Pal.hex(0x33443E), .matte), bevel: 0.01)
        for (x, y) in [(Float(-1.18), Float(-2.1)), (1.2, -2.7)] { k.b.lathe([Vec2(0.13, -0.30), Vec2(0.16, -0.30), Vec2(0.16, 0.1), Vec2(0.13, 0.1)], segments: 12, rust, .translation(Vec3(x, y, -0.02)) * .rotX(.pi / 2)); k.b.disc(radius: 0.14, segments: 12, dark, .translation(Vec3(x, y, 0.0)) * .rotX(-.pi / 2)); k.block(Vec3(x - 0.10, -3.6, -0.0), Vec3(x + 0.10, y - 0.16, 0.052), Paint(Pal.hex(0x3A4A40), .matte), bevel: 0) }
        for i in 0..<9 { let y = -0.55 - Float(i) * 0.36; k.pipe([Vec3(1.62, y, 0.05), Vec3(1.62, y, -0.16), Vec3(2.02, y, -0.16), Vec3(2.02, y, 0.05)], 0.018, rust, sides: 5) }
        for i in 0..<9 { let g = Noise.hash(Int32(i), 71, 2); k.b.blade(0.25 + 0.3 * g, [0.015, 0.05, 0.03, 0.01], curl: 0.9, i % 2 == 0 ? leaf : leafDark, .translation(Vec3(-1.7 + 0.12 * Float(i), -0.25, 0.04)) * .rotY(.pi + g) * .rotX(-1.0 - 0.7 * g)) }
        return k.done(shade: 0.35)
    }
    /// Where the sluice wheel sits on its frame, and how far the gate lifts.
    static let sluiceHub = Vec3(-2.75, 1.25, -0.72), sluiceLift: Float = 3.0
    /// Frame of the sluice, 7 m wide, 6.6 m tall, opening 4 m wide and 3.3 m high along Z; pivot = middle of the sill.
    static func sluice() -> MeshBuilder {
        var k = CityKit()
        for s in [Float(-1), 1] {
            k.block(Vec3(s * 2.75 - 0.75, -0.6, -0.6), Vec3(s * 2.75 + 0.75, 4.0, 0.6), slate, bevel: 0.08); k.block(Vec3(s * 2.75 - 0.85, 3.9, -0.7), Vec3(s * 2.75 + 0.85, 4.12, 0.7), pale, bevel: 0.04); k.block(Vec3(s * 2.75 - 0.85, -0.6, -0.75), Vec3(s * 2.75 + 0.85, 0.35, 0.75), moss, bevel: 0.06)
            for z in [Float(-0.2), 0.2] { k.block(Vec3(s * 2.02 - 0.08, 0, z - 0.05), Vec3(s * 2.02 + 0.08, 6.4, z + 0.05), rust, bevel: 0.01) }
            k.block(Vec3(s * 2.75 - 0.2, 4.1, -0.2), Vec3(s * 2.75 + 0.2, 6.3, 0.2), iron, bevel: 0.03); k.rod(Vec3(s * 3.3, 4.1, 0), Vec3(s * 2.2, 6.2, 0), 0.05, iron); k.b.lathe([Vec2(0, -0.22), Vec2(0.3, -0.22), Vec2(0.3, -0.18), Vec2(0.2, -0.15), Vec2(0.2, 0.15), Vec2(0.3, 0.18), Vec2(0.3, 0.22), Vec2(0, 0.22)], segments: 14, brass, .translation(Vec3(s * 1.2, 5.95, 0)) * .rotZ(.pi / 2))
            k.window(Vec3(s * 2.75, 1.9, 0.6), Vec2(0.6, 0.8), yaw: .pi, lit: 0.9); k.rod(Vec3(s * 1.2, 5.75, -0.2), Vec3(s * 1.2, 3.35, -0.2), 0.025, rubber, sides: 5)
        }
        k.window(Vec3(2.75, 1.9, -0.6), Vec2(0.6, 0.8), lit: 0.9)
        k.block(Vec3(-3.1, 6.2, -0.35), Vec3(3.1, 6.42, 0.35), trim, bevel: 0.04); k.block(Vec3(-1.6, 5.84, -0.12), Vec3(1.6, 6.05, 0.12), iron, bevel: 0.03); k.b.softBox(Vec3(1.0, 0.7, 0.8), round: 0.1, clay, .translation(Vec3(0, 6.74, 0))); k.b.puff(Vec3(0.12, 0.12, 0.12), 3, Paint(Pal.hex(0xFF8A5A), .glow, emissive: 3), .translation(Vec3(0, 7.2, 0)))
        k.block(Vec3(-2.2, -0.6, -0.5), Vec3(2.2, 0, 0.5), slate, bevel: 0.03)
        for i in 0..<9 { let y = 0.4 + Float(i) * 0.4; k.block(Vec3(1.99, y, -0.66), Vec3(2.13, y + (i % 2 == 0 ? 0.05 : 0.03), -0.6), pale, bevel: 0) }                               // the water gauge
        k.b.lathe([Vec2(0, 0), Vec2(0.24, 0), Vec2(0.20, 0.1), Vec2(0.10, 0.14), Vec2(0, 0.14)], segments: 12, brass, .translation(sluiceHub + Vec3(0, 0, 0.14)) * .rotX(-.pi / 2))
        k.pipe([sluiceHub + Vec3(0, 0.1, 0.1), Vec3(-2.75, 3.2, -0.68), Vec3(-2.75, 4.2, -0.68), Vec3(-2.4, 5.9, -0.3)], 0.045, brass)
        return k.done(shade: 0.4)
    }
    /// The gate itself, 4.1 x 3.3 m; pivot = middle of its foot; slides up by `sluiceLift`.
    static func sluiceGate() -> MeshBuilder {
        var k = CityKit(); k.block(Vec3(-2.05, 0, -0.05), Vec3(2.05, 3.3, 0.05), rust, bevel: 0.01)
        for z in [Float(-1), 1] { for i in 0..<4 { let y = 0.12 + Float(i) * 0.98; k.block(Vec3(-1.92, y, z * 0.10 - 0.06), Vec3(1.92, y + 0.14, z * 0.10 + 0.06), iron, bevel: 0.02) }; for x in [Float(-1.3), 0, 1.3] { k.block(Vec3(x - 0.06, 0.05, z * 0.08 - 0.05), Vec3(x + 0.06, 3.25, z * 0.08 + 0.05), iron, bevel: 0.015) } }
        k.block(Vec3(-2.05, -0.03, -0.09), Vec3(2.05, 0.10, 0.09), rubber, bevel: 0.03); for s in [Float(-1), 1] { k.b.ring(0.12, 0.03, segments: 12, sides: 5, brass, .translation(Vec3(s * 1.2, 3.38, 0)) * .rotX(.pi / 2)) }
        k.write(picture(.fish), at: Vec3(0, 1.72, -0.18), size: Vec2(1.5, 1.5), r: 0.022, cloth(0xB0A890))
        return k.done(shade: 0.25)
    }
    /// Hand wheel, r 0.62; pivot = hub, faces -Z, turns round z.
    static func sluiceWheel() -> MeshBuilder {
        var k = CityKit(); k.b.ring(0.58, 0.045, segments: 26, sides: 7, rust, .rotX(.pi / 2)); k.b.lathe([Vec2(0, -0.05), Vec2(0.11, -0.05), Vec2(0.13, 0.03), Vec2(0.07, 0.10), Vec2(0, 0.11)], segments: 12, brass, .rotX(-.pi / 2))
        for i in 0..<5 { let a = Float(i) / 5 * 2 * .pi; k.b.limb([.zero, Vec3(cos(a + 0.12) * 0.3, sin(a + 0.12) * 0.3, -0.02), Vec3(cos(a) * 0.58, sin(a) * 0.58, 0)], [0.04, 0.028], steps: 4, segments: 6, rust) }
        k.b.lathe([Vec2(0, 0), Vec2(0.035, 0), Vec2(0.045, 0.1), Vec2(0.04, 0.2), Vec2(0, 0.22)], segments: 8, oak, .translation(Vec3(0, 0.58, -0.03)) * .rotX(-.pi / 2)); return k.done(shade: 0)
    }
}
