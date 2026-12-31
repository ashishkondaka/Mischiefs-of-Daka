import Foundation
import simd

private typealias T = simd_float4x4

/// The big machines of Neverdusk: the Choir Mast, the hanging tram, the cable car, houseboats, the engines that hold the streets up, and the billboard.
nonisolated extension CityKit {
    /// The Choir Mast, 47 m: a flower stalk on five bowed legs, with rings of horns for blossoms. One walks through beneath it.
    static func mast() -> MeshBuilder {
        var k = CityKit(); let steel = Paint(Pal.hex(0x3A4252), .metal), bone = Paint(Pal.hex(0x9FA3A6), .matte)
        for i in 0..<5 {
            let a = Float(i) / 5 * 2 * .pi + 0.31, d = Vec3(sin(a), 0, cos(a))
            k.b.limb([d * 7.2, d * 6.9 + Vec3(0, 3, 0), d * 4.6 + Vec3(0, 7.4, 0), d * 1.9 + Vec3(0, 11.5, 0), d * 0.9 + Vec3(0, 17, 0)], [0.62, 0.50, 0.42, 0.46, 0.3], steps: 11, segments: 8, steel)
            k.b.lathe([Vec2(0, 0), Vec2(1.15, 0), Vec2(1.05, 0.5), Vec2(0.75, 0.9), Vec2(0, 0.9)], segments: 10, slate, .translation(d * 7.2)); k.rod(d * 6.6 + Vec3(0, 3.8, 0), d * 1.0 + Vec3(0, 12.5, 0), 0.07, rubber, sides: 4)
            for j in 1..<5 { let h = Float(j) * 0.9 + 0.6; k.b.ring(0.60 - 0.02 * Float(j), 0.05, segments: 9, sides: 4, brass, .translation(d * 7.1 + Vec3(0, h, 0))) }
        }
        for (r, y) in [(Float(4.9), Float(7.0)), (2.6, 10.6)] { k.b.ring(r, 0.20, segments: 30, sides: 6, steel, .translation(Vec3(0, y, 0))) }
        k.b.lathe([Vec2(0, 9.8), Vec2(0.7, 10), Vec2(1.5, 12), Vec2(1.15, 16), Vec2(0.85, 24), Vec2(0.62, 33), Vec2(0.4, 42), Vec2(0.12, 47), Vec2(0, 47)], segments: 14, steel)
        k.drum(1.75, 1.75, 11.4, 12.9, sides: 10, cells: Vec2(1, 1), lit: 0.9)                                   // the watch room, always lit, nobody in
        k.b.lathe([Vec2(1.4, 12.9), Vec2(2.2, 12.95), Vec2(1.9, 13.3), Vec2(1.0, 13.9)], segments: 14, trim); k.b.lathe([Vec2(1.2, 10.9), Vec2(2.1, 11.3), Vec2(2.1, 11.45), Vec2(1.5, 11.45)], segments: 14, trim)
        // Five whorls of horns, tighter and smaller towards the top.
        for (i, (y, n, len, tilt)) in [(Float(17.2), 5, Float(4.0), Float(1.18)), (21.8, 6, 3.4, 1.28), (26.0, 5, 3.0, 1.12), (30.0, 6, 2.5, 1.22), (33.6, 5, 2.1, 1.02)].enumerated() {
            k.b.ring(1.25 - 0.13 * Float(i), 0.13, segments: 16, sides: 5, brass, .translation(Vec3(0, y - 0.3, 0)))
            for j in 0..<n { let a = (Float(j) + 0.37 * Float(i)) / Float(n) * 2 * .pi; k.horn(.translation(Vec3(0, y, 0)) * .rotY(a) * .rotX(tilt) * .translation(Vec3(0, 0.95 - 0.08 * Float(i), 0)), length: len, mouth: len * 0.42, bone, glow: 0.9, segments: 12) }
        }
        for (r, y) in [(Float(2.4), Float(38.6)), (1.7, 40.4), (1.0, 42)] { k.b.ring(r, 0.09, segments: 28, sides: 4, Paint(Pal.hex(0xDCEBFF), .glow, emissive: 3), .translation(Vec3(0, y, 0))); for i in 0..<3 { let a = Float(i) * 2.094; k.rod(Vec3(0, y - 1.2, 0), Vec3(sin(a) * r, y, cos(a) * r), 0.03, iron, sides: 3) } }
        k.b.bead(0.4, Paint(Pal.hex(0xFF7A55), .glow, emissive: 6), .translation(Vec3(0, 47.3, 0)))
        return k.done(shade: 0)
    }
    /// Hoop that carries the tram rail, one 12 m span along Z; pivot = middle of the rail's top.
    static func viaduct() -> MeshBuilder {
        var k = CityKit(); let steel = Paint(Pal.hex(0x343B48), .metal)
        k.block(Vec3(-0.35, -0.55, -6), Vec3(0.35, 0, 6), steel, bevel: 0.05); k.block(Vec3(-0.6, -0.75, -6), Vec3(0.6, -0.55, 6), trim, bevel: 0.03)
        for i in 0..<6 { let z = -5 + Float(i) * 2; k.b.limb([Vec3(-1.5, 0.9, z), Vec3(-1.1, 0.1, z), Vec3(0, -0.25, z), Vec3(1.1, 0.1, z), Vec3(1.5, 0.9, z)], [0.07], steps: 8, segments: 5, iron) }
        for s in [Float(-1), 1] { k.rod(Vec3(s * 1.5, 0.92, -6), Vec3(s * 1.5, 0.92, 6), 0.05, rubber, sides: 4); k.rod(Vec3(s * 1.28, 0.5, -6), Vec3(s * 1.28, 0.5, 6), 0.03, copper, sides: 4) }
        return k.done(shade: 0)
    }
    /// Pylon for rails and cables, 20 m, pivot = top; goes down.
    static func pylon() -> MeshBuilder {
        var k = CityKit(); let steel = Paint(Pal.hex(0x343B48), .metal)
        k.b.limb([Vec3(0, -0.6, 0), Vec3(0, -6, 0), Vec3(0, -14, 0), Vec3(0, -34, 0)], [0.42, 0.45, 0.55, 0.8], steps: 6, segments: 9, steel); k.b.limb([Vec3(-1.6, -0.4, 0), Vec3(-0.9, -1.6, 0), Vec3(0, -2.6, 0), Vec3(0.9, -1.6, 0), Vec3(1.6, -0.4, 0)], [0.16, 0.22, 0.16], steps: 10, segments: 6, steel)
        for y in [Float(-5), -9, -14] { k.b.ring(0.56, 0.07, segments: 10, sides: 4, brass, .translation(Vec3(0, y, 0))) }; k.block(Vec3(0.3, -8.4, -0.5), Vec3(0.9, -7.2, 0.3), pale, bevel: 0.03)
        return k.done(shade: 0)
    }
    /// Hanging tram, 9.5 m along Z, pivot = top of its hanger; its belly is 3.6 m below.
    static func tram() -> MeshBuilder {
        var k = CityKit(); let c = Vec3(0, -2.2, 0)
        k.b.softBox(Vec3(2.5, 2.5, 9.4), round: 0.55, cloth(0x6F7672).with(.matte), .translation(c)); k.b.softBox(Vec3(2.58, 0.5, 9.5), round: 0.2, cloth(0x6E4038).with(.matte), .translation(c - Vec3(0, 0.72, 0)))
        for s in [Float(-1), 1] {
            k.glass(Vec3(s * 1.262, -2.45, s * 3.9), Vec3(0, 0, -s * 7.8), Vec3(0, 1.05, 0), cells: Vec2(6, 1), .home, lit: 0.97, from: Vec2(20, 8)); k.glass(Vec3(-s * 0.85, -2.45, s * 4.712), Vec3(s * 1.7, 0, 0), Vec3(0, 1.0, 0), cells: Vec2(1, 1), .tower, lit: 1)
            k.b.puff(Vec3(0.14, 0.14, 0.08), 3, warm(6), .translation(Vec3(s * 0.7, -3.05, -4.7))); k.b.puff(Vec3(0.11, 0.11, 0.08), 3, Paint(Pal.hex(0xE05A48), .glow, emissive: 3), .translation(Vec3(s * 0.7, -3.05, 4.7)))
            k.block(Vec3(-0.5, -0.95, s * 3 - 0.5), Vec3(0.5, -0.1, s * 3 + 0.5), iron, bevel: 0.05); k.block(Vec3(-0.75, -0.25, s * 3 - 0.9), Vec3(0.75, 0.15, s * 3 + 0.9), trim, bevel: 0.05)
        }
        k.block(Vec3(-0.8, -3.52, -4.0), Vec3(0.8, -3.46, 4.0), Paint(Pal.hex(0xFFD9A0), .glow, emissive: 1.2), bevel: 0)
        return k.done(shade: 0)
    }
    /// Open cabin of the cable car and of the lifts: a 3 x 3 m grid to stand on (pivot = its top), four posts and a roof with a lamp.
    static func gondola(lift: Bool) -> MeshBuilder {
        var k = CityKit(); let paint = lift ? iron : cloth(0x7A3F35)
        k.block(Vec3(-1.5, -0.14, -1.5), Vec3(1.5, 0, 1.5), trim, bevel: 0.03); for i in 0..<10 { let z = -1.32 + Float(i) * 0.293; k.block(Vec3(-1.4, -0.02, z - 0.05), Vec3(1.4, 0.012, z + 0.05), iron, bevel: 0) }
        k.b.softBox(Vec3(3.14, 0.30, 3.14), round: 0.1, paint, .translation(Vec3(0, -0.24, 0)))
        for s in [Float(-1), 1] { k.block(Vec3(-1.5, -0.06, s * 1.5 - 0.05), Vec3(1.5, 0.005, s * 1.5 + 0.05), Paint(Pal.hex(0xFFC98A), .glow, emissive: 1.1), bevel: 0); k.block(Vec3(s * 1.5 - 0.05, -0.12, -1.5), Vec3(s * 1.5 + 0.05, 0.005, 1.5), Paint(Pal.hex(0xFFC98A), .glow, emissive: 1.1), bevel: 0) }
        if lift {
            k.b.lathe([Vec2(0, -1.2), Vec2(0.5, -1.15), Vec2(0.8, -0.7), Vec2(1.0, -0.38), Vec2(0, -0.38)], segments: 14, iron); k.b.lathe([Vec2(0, -1.26), Vec2(0.36, -1.22), Vec2(0.42, -1.14), Vec2(0, -1.14)], segments: 14, Paint(Pal.hex(0xBFEDE2), .glow, emissive: 2.5))
        } else {
            for x in [Float(-1), 1] { for z in [Float(-1), 1] { k.b.limb([Vec3(x * 1.42, 0, z * 1.42), Vec3(x * 1.46, 1.6, z * 1.46), Vec3(x * 1.1, 2.75, z * 1.1)], [0.045], steps: 6, segments: 6, iron) } }
            k.b.lathe([Vec2(0, 3.15), Vec2(0.9, 3.0), Vec2(1.75, 2.66), Vec2(1.72, 2.6), Vec2(0.8, 2.86), Vec2(0, 2.92)].reversed(), segments: 16, paint); k.b.puff(Vec3(0.17, 0.12, 0.17), 4, warm(4), .translation(Vec3(0, 2.76, 0)))
            k.rod(Vec3(0, 3.1, 0), Vec3(0, 4.4, 0), 0.07, iron); k.b.box(Vec3(0.24, 0.3, 1.5), bevel: 0.05, trim, .translation(Vec3(0, 4.45, 0)))
        }
        return k.done(shade: 0.25)
    }
    /// Boat left standing when the water went, now somebody's house: 8.5 x 3 m along Z, lists a little.
    static func houseboat() -> MeshBuilder {
        var k = CityKit(); let tilt = T.rotZ(0.05) * .rotX(0.02); var hull = MeshData(); let paint = cloth(0x4A5F62), band = cloth(0x7A4A3A)
        func side(_ v: Float) -> [Vec3] { (0...12).map { let u = Float($0) / 12 * 2 - 1, w = 1.5 * pow(max(1 - pow(abs(u), 3.2), 0), 0.5) + 0.02; return Vec3(w * (0.62 + 0.38 * v), 0.05 + v * (1.15 + 0.35 * u * u), u * 4.25) } }
        for s in [Float(-1), 1] { for r in 0..<4 { let a = side(Float(r) / 4), c = side(Float(r + 1) / 4), base = UInt32(hull.vertices.count)
            for i in 0...12 { let n = Vec3(s * 1, -0.25, a[i].z * 0.12).unit, p = r == 3 ? band : paint; hull.vertices.append(MeshBuilder.vertex(a[i] * Vec3(s, 1, 1), n, p)); hull.vertices.append(MeshBuilder.vertex(c[i] * Vec3(s, 1, 1), n, p)) }
            for i in 0..<UInt32(12) { let q = base + i * 2; hull.indices += [q, q + 1, q + 2, q + 1, q + 3, q + 2] } } }
        k.b.add(hull)
        k.block(Vec3(-1.15, 1.02, -3.6), Vec3(1.15, 1.12, 3.8), cloth(0x6A5A40), bevel: 0); k.block(Vec3(-1.05, 1.1, -1.4), Vec3(1.05, 2.7, 3.0), clay, bevel: 0.06); k.block(Vec3(-1.25, 2.66, -1.7), Vec3(1.25, 2.8, 3.2), trim, bevel: 0.03)
        for s in [Float(-1), 1] { for z in [Float(-0.4), 0.9, 2.2] { k.window(Vec3(s * 1.05, 1.55, z), Vec2(0.85, 0.75), yaw: -s * .pi / 2, lit: 0.8) } }
        k.window(Vec3(-0.45, 1.2, -1.4), Vec2(0.7, 1.35), lit: 0.95, sill: false); k.window(Vec3(0.5, 1.6, -1.4), Vec2(0.6, 0.7), lit: 0.95)
        k.pipe([Vec3(0.6, 2.7, 2.2), Vec3(0.6, 3.7, 2.2), Vec3(0.75, 3.85, 2.2)], 0.09, iron); k.wash(from: Vec3(0, 3.5, -3.7), to: Vec3(0, 2.9, -1.2), pieces: 4, seed: 5, size: 0.7); k.rod(Vec3(0, 1.1, -3.7), Vec3(0, 3.6, -3.7), 0.05, iron)
        for (i, z) in [Float(-3.0), -2.4, -2.0].enumerated() { k.plant(Vec3(i % 2 == 0 ? 0.7 : -0.75, 1.12, z), 1, leaves: 7, seed: i + 20) }
        for (i, z) in [Float(-2.4), 0.4, 2.9].enumerated() { for s in [Float(-1), 1] { k.b.limb([Vec3(s * 1.5, 0, z), Vec3(s * 1.05, 0.75, z)], [0.08], steps: 1, segments: 5, i == 1 ? rust : cloth(0x5A4A34)) } }
        k.b.puff(Vec3(0.12, 0.15, 0.12), 3, warm(4), .translation(Vec3(0, 2.45, -1.75)))
        var o = MeshBuilder(); o.mesh.append(k.done(shade: 0.3).mesh, tilt); return o
    }
    /// Lifting engine under a street: 5 m across, pivot = top (the underside of the deck); a ring of light shows that it runs.
    static func engine() -> MeshBuilder {
        var k = CityKit()
        k.b.lathe([Vec2(0, -7.5), Vec2(0.5, -7.3), Vec2(0.9, -6.0), Vec2(1.7, -4.8), Vec2(2.5, -3.6), Vec2(2.6, -2.6), Vec2(2.1, -1.8), Vec2(2.4, -0.8), Vec2(2.4, 0), Vec2(0, 0)], segments: 18, Paint(Pal.hex(0x3A404C), .metal))
        k.b.ring(2.62, 0.14, segments: 26, sides: 5, Paint(Pal.hex(0x9FE8DA), .glow, emissive: 2.2), .translation(Vec3(0, -3.1, 0))); k.b.lathe([Vec2(0, -7.72), Vec2(0.42, -7.5), Vec2(0.42, -7.3), Vec2(0, -7.3)], segments: 14, Paint(Pal.hex(0x9FE8DA), .glow, emissive: 3))
        for i in 0..<6 { let a = Float(i) / 6 * 2 * .pi, d = Vec3(sin(a), 0, cos(a)); k.b.limb([d * 3.2, d * 3.1 - Vec3(0, 1.5, 0), d * 2.3 - Vec3(0, 2.2, 0)], [0.16], steps: 5, segments: 5, iron) }
        return k.done(shade: 0)
    }
    /// Horn cluster on a street pole, 5 m: the thousand loudspeakers are everywhere.
    static func horns() -> MeshBuilder {
        var k = CityKit(); k.rod(Vec3(0, 0, 0), Vec3(0, 4.8, 0), 0.07, iron, sides: 8); k.b.lathe([Vec2(0, 0), Vec2(0.22, 0), Vec2(0.2, 0.2), Vec2(0.09, 0.4), Vec2(0, 0.4)], segments: 9, iron)
        for (i, y) in [Float(4.5), 4.0, 3.5].enumerated() { k.horn(.translation(Vec3(0, y, 0)) * .rotY(Float(i) * 2.2 + 0.4) * .rotX(1.42) * .translation(Vec3(0, 0.22, 0)), length: 0.8, mouth: 0.36, pale, glow: 0.7, segments: 12) }
        return k.done(shade: 0.2, ground: 0.2)
    }

    // MARK: The billboard

    static let slats = 8, slatWidth: Float = 1.9, slatHeight: Float = 9
    /// "Daylight, by the jar": the picture on the billboard, in metres from its middle; it never says that a real lantern stands behind it.
    private static let advert: [[Vec2]] = {
        func arc(_ c: Vec2, _ r: Vec2, _ from: Float, _ to: Float, _ k: Int) -> [Vec2] { (0...k).map { let a = (from + (to - from) * Float($0) / Float(k)) * .pi; return c + Vec2(cos(a), sin(a)) * r } }
        let c = Vec2(-3.6, -0.5)
        var out: [[Vec2]] = [[c + Vec2(-1, 3.1), c + Vec2(-1, 2.4), c + Vec2(-2.2, 1.5), c + Vec2(-2.4, 1), c + Vec2(-2.4, -2.6), c + Vec2(-2.0, -3), c + Vec2(2.0, -3), c + Vec2(2.4, -2.6), c + Vec2(2.4, 1), c + Vec2(2.2, 1.5), c + Vec2(1, 2.4), c + Vec2(1, 3.1), c + Vec2(-1, 3.1)], arc(c - Vec2(0, 0.7), Vec2(1.05, 1.05), 0, 2, 22)]
        for i in 0..<10 { let a = Float(i) / 10 * 2 * .pi, d = Vec2(cos(a), sin(a)); out.append([c - Vec2(0, 0.7) + d * 1.35, c - Vec2(0, 0.7) + d * (i % 2 == 0 ? 1.85 : 1.65)]) }
        for i in 0..<4 { out += CityKit.letter(3 + i * 4).map { $0.map { Vec2(1.0 + Float(i) * 1.75, 1.7) + $0 * Vec2(1.3, 1.7) } } }
        for i in 0..<6 { out += CityKit.letter(8 + i * 3).map { $0.map { Vec2(0.6 + Float(i) * 1.18, -0.9) + $0 * Vec2(0.8, 1.0) } } }
        return out + [[Vec2(0.1, -2.4), Vec2(7.0, -2.4)], arc(Vec2(3.5, -3.1), Vec2(3.2, 0.5), 1, 2, 12)]
    }()
    /// One upright board of it, `i` from the left as seen from the canal; pivot = top middle; the other side is bare tin, so a turning board winks.
    static func slat(_ i: Int) -> MeshBuilder {
        var k = CityKit(); let w = slatWidth, h = slatHeight, x0 = (Float(i) - Float(slats) / 2) * w, m = x0 + w * 0.5
        k.block(Vec3(-w * 0.5 + 0.02, -h, -0.08), Vec3(w * 0.5 - 0.02, 0, 0.08), Paint(Pal.hex(0x262A38), .matte), bevel: 0.02); k.rod(Vec3(0, 0, 0), Vec3(0, 0.6, 0), 0.09, iron, sides: 8); k.rod(Vec3(0, -h - 0.4, 0), Vec3(0, -h, 0), 0.07, iron, sides: 6)
        for y in 1..<5 { k.block(Vec3(-w * 0.5 + 0.1, -Float(y) * h / 5 - 0.04, 0.08), Vec3(w * 0.5 - 0.1, -Float(y) * h / 5 + 0.04, 0.12), iron, bevel: 0) }
        for (n, line) in advert.enumerated() {
            let warm = n < 12, paint = warm ? neon(n == 1 || n > 1 ? 7 : 4.5, Pal.hex(n == 0 ? 0xFFB9A0 : 0xFFC978)) : neon(4, Pal.hex(0xFF9D92))
            for (a, c) in zip(line, line.dropFirst()) {                                   // cut every tube at the edges of this board
                let lo = min(a.x, c.x), hi = max(a.x, c.x), l = x0 + 0.05, r = x0 + w - 0.05; guard hi > l, lo < r else { continue }
                func cut(_ p: Vec2, _ q: Vec2) -> Vec2 { let x = clamp(p.x, l, r); return abs(q.x - p.x) < 1e-4 ? p : Vec2(x, p.y + (q.y - p.y) * (x - p.x) / (q.x - p.x)) }
                let p = cut(a, c), q = cut(c, a); guard simd_distance(p, q) > 0.01 else { continue }
                k.rod(Vec3(-(p.x - m), p.y - h * 0.5, -0.15), Vec3(-(q.x - m), q.y - h * 0.5, -0.15), warm ? 0.055 : 0.045, paint, sides: 4)
            }
        }
        return k.done(shade: 0)
    }
}
