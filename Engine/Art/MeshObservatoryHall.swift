import Foundation
import simd

/// The building itself: a round hall of radius 14 under a broken dome, the great telescope, star-map floors, stairs and pillars.
nonisolated extension MeshLibrary {
    private typealias T = simd_float4x4
    private static let patina = Paint(Rime.patina, .matte), patinaDark = Paint(Rime.patinaDark, .matte), bronze = Rime.bronze, bronzeDark = Rime.bronzeDark
    private static let steel = Rime.steel, stone = Paint(Rime.slate, .stone), stoneDark = Paint(Rime.slateDark, .stone), snow = Paint(Rime.snow, .matte)

    // MARK: Dome

    /// Curved plate of a sphere between two bearings and two heights, both faces and edges. `lift` pushes it out, `bend` curls its lower edge.
    private static func plate(_ b: inout MeshBuilder, _ r: Float, _ a0: Float, _ a1: Float, _ e0: Float, _ e1: Float, thick: Float = 0.09, cells: Int = 3, bend: Float = 0, _ paint: Paint, inside: Paint) {
        func at(_ i: Int, _ j: Int, _ q: Float) -> Vec3 {
            let u = Float(i) / Float(cells), v = Float(j) / Float(cells), a = lerp(a0, a1, u), e = lerp(e0, e1, v), c = q + bend * (1 - v) * (1 - v) * (0.4 + 0.6 * u)
            return Vec3(-sin(a) * cos(e), sin(e), -cos(a) * cos(e)) * c
        }
        var m = MeshData()
        for (q, s, p) in [(r, Float(1), paint), (r - thick, -1, inside)] {
            let base = UInt32(m.vertices.count), w = UInt32(cells + 1)
            for i in 0...cells { for j in 0...cells { let x = at(i, j, q); m.vertices.append(MeshBuilder.vertex(x, x * s, p)) } }
            for i in 0..<UInt32(cells) { for j in 0..<UInt32(cells) { let a = base + i * w + j, b = a + w, c = b + 1, d = a + 1; m.indices += s > 0 ? [a, c, b, a, d, c] : [a, b, c, a, c, d] } }
        }
        for k in 0..<4 { for i in 0..<cells {                                // the four edges
            func e(_ t: Int, _ q: Float) -> Vec3 { k == 0 ? at(t, 0, q) : k == 1 ? at(cells, t, q) : k == 2 ? at(cells - t, cells, q) : at(0, cells - t, q) }
            let p = [e(i, r), e(i + 1, r), e(i + 1, r - thick), e(i, r - thick)], mid = at(cells / 2, cells / 2, r); var n = simd_cross(p[1] - p[0], p[2] - p[0]).unit; let out = simd_dot(n, p[0] - mid) > 0; if !out { n = -n }
            let base = UInt32(m.vertices.count); for x in p { m.vertices.append(MeshBuilder.vertex(x, n, paint)) }; m.indices += out ? [base, base + 1, base + 2, base, base + 2, base + 3] : [base, base + 2, base + 1, base, base + 3, base + 2]
        } }
        b.add(m)
    }

    /// The broken dome, radius 14, standing on y 0 at its springing line. The slit looks to -Z; the plates have fallen in on the side of +X.
    static func brokenDome() -> MeshBuilder {
        var b = MeshBuilder(); let r = Observatory.hallRadius, slit: Float = 0.17, n = 16, step = 2 * Float.pi / Float(n)
        let outer = Paint(Rime.patina, .matte), inner = Paint(Rime.slate, .matte)
        // Ribs, deep T sections; two of them are broken off.
        for i in 0..<n {
            let a = (Float(i) + 0.5) * step, broken = i == 11 || i == 12, top: Float = broken ? (i == 11 ? 0.72 : 0.50) : 1.34, f = Observatory.rib(r - 0.16, -0.02, top, broken ? 7 : 12)
            b.bar(0.40, 0.12, at: Vec2(0, -0.10), chamfer: 0.03, f, bronzeDark, .rotY(a)); b.bar(0.12, 0.46, at: Vec2(0, 0.20), chamfer: 0, f, patinaDark, .rotY(a))
            b.box(Vec3(0.72, 0.6, 0.95), bevel: 0.06, patinaDark, .rotY(a) * .translation(Vec3(0, 0.18, -r + 0.18)))
            for y in [Float(0.06), 0.34] { b.rivet(0.07, bronze, .rotY(a) * .translation(Vec3(0, y, -r - 0.29)) * .rotX(-.pi / 2)) }
        }
        // Hoops.
        for (e, w) in [(Float(0.42), Float(0.16)), (0.86, 0.14)] { b.bar(w, 0.20, chamfer: 0.03, Observatory.arc((r - 0.34) * cos(e), slit + 0.06, 2 * .pi * (e > 0.6 ? 0.655 : 0.70), 36, y: (r - 0.34) * sin(e)), patinaDark) }
        b.bar(0.9, 0.42, at: Vec2(0, -0.12), chamfer: 0.06, Observatory.arc(r, 0, 2 * .pi, 48), caps: false, bronzeDark)      // the ring it turns on
        b.bar(0.36, 0.40, chamfer: 0.05, Observatory.arc((r - 0.2) * cos(1.34), 0, 2 * .pi, 26, y: (r - 0.2) * sin(1.34)), caps: false, bronze)
        // Plates, four courses. The wound: gone, or hanging loose at its rim.
        let courses: [(Float, Float)] = [(0.03, 0.40), (0.42, 0.84), (0.87, 1.14), (1.15, 1.33)]
        for i in 0..<n { for (j, c) in courses.enumerated() {
            let a = Float(i) * step, h = Noise.hash(Int32(i), Int32(j), 12); if i == 0 { continue }                      // the slit
            let wound = abs(Float(i) - 11.8) / 2.6 + abs(Float(j) - 1.4) / 3.4; if wound < 0.95 { continue }
            let loose = wound < 1.35 && h > 0.35, k = b.mark
            plate(&b, r + (j % 2 == 0 ? 0.0 : 0.05), a - step / 2 + 0.012, a + step / 2 - 0.012, c.0, loose ? lerp(c.0, c.1, 0.55 + 0.4 * h) : c.1, bend: loose ? 0.5 + 0.6 * h : 0, .init(outer.color * (0.88 + 0.22 * h), .matte), inside: inner)
            b.patches(from: k, Rime.patinaDark, 0.6, scale: 0.35, seed: h * 9)
        } }
        // Rails of the slit and its two shutters: one half open, one jammed askew.
        for s in [Float(-1), 1] {
            let f = Observatory.rib(r + 0.16, 0.0, 1.42, 12); b.bar(0.34, 0.34, at: Vec2(0, 0), chamfer: 0.06, f, bronze, .rotY(-s * (slit + 0.045)))
        }
        for (s, slide, tilt) in [(Float(1), Float(0.30), Float(0)), (-1, 0.42, 0.10)] {
            for (j, c) in [(Float(0.06), Float(0.46)), (0.49, 0.90), (0.93, 1.30)].enumerated() {
                var p = MeshBuilder(); let k = p.mark, wide: Float = 0.21 / max(cos(c.0 * 0.8), 0.5); plate(&p, r + 0.42, -wide / 2, wide / 2, c.0, c.1, thick: 0.12, cells: 4, .init(Rime.slatePale * (0.80 + 0.08 * Float(j)), .matte), inside: inner)
                p.patches(from: k, Rime.slateDark, 0.4, scale: 0.6, seed: s)
                b.add(p.mesh, .rotY(s * slide / max(cos(c.0 * 0.6), 0.6)) * .rotZ(tilt * s))
            }
            b.bar(0.10, 0.12, at: Vec2(0, -0.10), chamfer: 0, Observatory.rib(r + 0.42, 0.06, 1.28, 10), bronze, .rotY(s * slide) * .rotZ(tilt * s))
        }
        b.lathe([Vec2(0, 13.60), Vec2(2.9, 13.58), Vec2(3.0, 13.72), Vec2(2.4, 14.0), Vec2(1.0, 14.35), Vec2(0.55, 14.5), Vec2(0.55, 14.5), Vec2(0.45, 15.1), Vec2(0.62, 15.3), Vec2(0.30, 15.7), Vec2(0.07, 15.9), Vec2(0.05, 17.4), Vec2(0, 17.42)], segments: 26, patina)
        b.flatStar(0.55, inner: 0.24, points: 5, y: 0.03, bronze, .translation(Vec3(0, 17.2, 0)) * .rotX(.pi / 2)); b.flatStar(0.55, inner: 0.24, points: 5, y: 0.03, bronze, .translation(Vec3(0, 17.2, 0)) * .rotX(-.pi / 2))
        b.rime(from: 0, 0.95, above: 0.62, scale: 0.8)
        for i in 0..<30 { let a = Float(i) / 30 * 2 * .pi, q = Vec3(cos(a) * (r + 0.40), -0.30, sin(a) * (r + 0.40)); b.icicles(q, q + Vec3(-sin(a), 0, cos(a)) * 2.4, count: 3, length: 0.15...1.3, seed: Int32(i) + 100) }
        b.icicles(Vec3(4.6, 9.8, 7.4), Vec3(9.4, 9.0, 2.2), count: 9, length: 0.3...1.5, seed: 77)
        return b
    }
    /// A leaf of the shutter that has come down: 2.5 m wide, 8 m long, lying hump up. A sled jumps off it nicely.
    static func fallenShutter() -> MeshBuilder {
        var b = MeshBuilder(); let f = Observatory.shutterHump
        for i in 0..<5 { let x = 1.25 - 0.5 * Float(i), k = b.mark; b.sweep([Vec2(x - 0.02, 0), Vec2(x - 0.48, 0), Vec2(x - 0.48, -0.10), Vec2(x - 0.02, -0.10)], f, .init(Rime.patina * (0.9 + 0.07 * Float(i % 3)), .matte)); b.patches(from: k, Rime.patinaDark, 0.6, scale: 0.9, seed: Float(i)) }
        for x in [Float(-1.25), 1.25] { b.bar(0.16, 0.24, at: Vec2(x, -0.04), chamfer: 0.04, f, bronze) }
        for i in [0, 3, 7, 10] { b.box(Vec3(2.5, 0.14, 0.20), bevel: 0.03, bronzeDark, f[i] * .translation(Vec3(0, -0.12, 0))); for x in [Float(-0.75), -0.25, 0.25, 0.75] { b.rivet(0.045, bronze, f[i] * .translation(Vec3(x, 0, 0))) } }
        b.rime(from: 0, 0.9, above: 0.75, scale: 0.9)
        for (x, z, s) in [(Float(-0.7), Float(3.6), Float(1.0)), (0.9, 3.4, 0.8), (0.2, -3.8, 1.1), (-1.3, -3.2, 0.7)] { b.puff(Vec3(0.95, 0.26, 0.8) * s, 4, snow, .translation(Vec3(x, 0.0, z))) { d in 1 + 0.15 * Noise.fbm(d * 2 + x) } }
        return b
    }

    // MARK: Walls of the hall

    private static func courses(_ b: inout MeshBuilder, from y0: Float, to y1: Float, _ a0: Float, _ a1: Float, blocks: Int, rows: Int, depth: Float = 0.80, skip: (Float, Float) -> Bool = { _, _ in false }) {
        let r = Observatory.hallRadius, h = (y1 - y0) / Float(rows)
        for j in 0..<rows { for i in 0...blocks {
            let shift: Float = j % 2 == 0 ? 0 : 0.5, u0 = max((Float(i) - shift) / Float(blocks), 0), u1 = min((Float(i) + 1 - shift) / Float(blocks), 1); guard u1 - u0 > 0.02 else { continue }
            let a = lerp(a0, a1, (u0 + u1) / 2), y = y0 + h * (Float(j) + 0.5), s = Noise.hash(Int32(i), Int32(j), Int32(a0 * 40) + 5), w = (a1 - a0) * (u1 - u0) * r; if skip(a, y) { continue }
            b.box(Vec3(w - 0.015, h - 0.012, depth + 0.07 * s), bevel: 0.035, .init(Rime.slate * (0.82 + 0.34 * s), .stone), .rotY(a) * .translation(Vec3(0, y, -r)))
        } }
    }
    /// Bay of the round hall: 30 degrees of a circle of radius 14, 5 m tall, with a round window. Pivot in the middle of the hall, so twelve turned copies close the ring.
    static func hallWall() -> MeshBuilder {
        var b = MeshBuilder(); let r = Observatory.hallRadius, q = Float.pi / 12, eye = Vec3(0, 2.75, 0)
        b.bar(1.15, 0.5, at: Vec2(0, 0.25), chamfer: 0.08, Observatory.arc(r, -q, q, 5), stoneDark)
        courses(&b, from: 0.5, to: 4.45, -q, q, blocks: 6, rows: 8) { a, y in simd_length(Vec2(a * 14, y - eye.y)) < 1.05 }
        b.bar(0.62, 3.95, at: Vec2(0, 2.47), chamfer: 0, Observatory.arc(r, -q, -0.075, 2), stoneDark); b.bar(0.62, 3.95, at: Vec2(0, 2.47), chamfer: 0, Observatory.arc(r, 0.075, q, 2), stoneDark)
        b.bar(0.62, 1.30, at: Vec2(0, 1.15), chamfer: 0, Observatory.arc(r, -0.08, 0.08, 1), stoneDark); b.bar(0.62, 0.78, at: Vec2(0, 4.10), chamfer: 0, Observatory.arc(r, -0.08, 0.08, 1), stoneDark)
        let m = T.translation(Vec3(0, eye.y, -r)) * .rotX(.pi / 2)            // round window: stone ring, bronze star bars, old glass
        b.lathe([Vec2(0.86, -0.52), Vec2(1.12, -0.52), Vec2(1.24, -0.44), Vec2(1.24, -0.44), Vec2(1.24, 0.44), Vec2(1.24, 0.44), Vec2(1.12, 0.52), Vec2(0.86, 0.52), Vec2(0.86, 0.52), Vec2(0.86, -0.52)], segments: 28, .init(Rime.slatePale, .stone), m)
        b.cylinder(bottom: 0.88, top: 0.88, height: 0.05, segments: 24, .init(Rime.night * 1.3, .crystal), m * .translation(Vec3(0, -0.02, 0)))
        for i in 0..<4 { b.box(Vec3(1.74, 0.14, 0.055), bevel: 0.01, bronze, m * .rotY(Float(i) / 4 * .pi)) }; b.ring(0.40, 0.045, segments: 22, sides: 5, bronze, m)
        for s in [Float(-1), 1] {                                            // half pilasters, whole once the neighbour stands
            let p = T.rotY(-s * q) * .translation(Vec3(0, 0, -r)); b.box(Vec3(0.72, 4.0, 1.24), bevel: 0.06, stone, p * .translation(Vec3(0, 2.4, 0))); b.box(Vec3(0.95, 0.42, 1.48), bevel: 0.08, .init(Rime.slatePale, .stone), p * .translation(Vec3(0, 4.42, 0))); b.box(Vec3(0.95, 0.62, 1.48), bevel: 0.08, stoneDark, p * .translation(Vec3(0, 0.31, 0)))
        }
        b.bar(1.45, 0.26, at: Vec2(0, 4.72), chamfer: 0.07, Observatory.arc(r, -q, q, 5), .init(Rime.slatePale, .stone)); b.bar(1.1, 0.16, at: Vec2(0, 4.92), chamfer: 0.03, Observatory.arc(r, -q, q, 5), bronzeDark)
        b.rime(from: 0, 0.95, above: 0.6)
        for s in [Float(-1), 1] { let e = r + 0.70 * s; for i in 0..<5 { let a0 = lerp(-q, q, Float(i) / 5), a1 = lerp(-q, q, Float(i + 1) / 5); b.icicles(Vec3(-sin(a0) * e, 4.62, -cos(a0) * e), Vec3(-sin(a1) * e, 4.62, -cos(a1) * e), count: 4, length: 0.1...0.7, seed: Int32(i) + (s > 0 ? 40 : 50)) } }
        for i in 0..<3 { let a = lerp(-q, q, (Float(i) + 0.5) / 3); b.puff(Vec3(1.5, 0.36, 0.55), 4, snow, .rotY(a) * .translation(Vec3(0, 0.0, -r - 0.75))) { d in 1 + 0.2 * Noise.fbm(d * 2 + a) } }
        b.occlude(0.45, strength: 0.5, shade: Rime.shade); return b
    }
    /// Bay with a gate: opening 3.6 m wide and 4.1 m tall under a stone arch. Same pivot as `hallWall`.
    static func hallGate() -> MeshBuilder {
        var b = MeshBuilder(); let r = Observatory.hallRadius, q = Float.pi / 12, half: Float = 1.8, spring: Float = 2.3
        for s in [Float(-1), 1] {
            let a0 = s > 0 ? half / r : -q, a1 = s > 0 ? q : -half / r
            b.bar(1.15, 0.5, at: Vec2(0, 0.25), chamfer: 0.08, Observatory.arc(r, a0, a1, 2), stoneDark); b.bar(0.62, 3.9, at: Vec2(0, 2.45), chamfer: 0, Observatory.arc(r, a0, a1, 2), stoneDark); courses(&b, from: 0.5, to: 4.45, a0, a1, blocks: 2, rows: 8)
            let p = T.rotY(-s * q) * .translation(Vec3(0, 0, -r)); b.box(Vec3(0.72, 4.0, 1.24), bevel: 0.06, stone, p * .translation(Vec3(0, 2.4, 0))); b.box(Vec3(0.95, 0.42, 1.48), bevel: 0.08, .init(Rime.slatePale, .stone), p * .translation(Vec3(0, 4.42, 0))); b.box(Vec3(0.95, 0.62, 1.48), bevel: 0.08, stoneDark, p * .translation(Vec3(0, 0.31, 0)))
            for j in 0..<5 { let h = Noise.hash(Int32(j), Int32(s), 9); b.box(Vec3(0.40 + 0.10 * Float(j % 2), 0.45, 1.36), bevel: 0.05, .init(Rime.slatePale * (0.86 + 0.2 * h), .stone), .translation(Vec3(s * (half + 0.20), 0.24 + 0.46 * Float(j), -r + 0.1))) }
        }
        for i in 0..<11 {                                                    // voussoirs; the keystone carries a star
            let a = (Float(i) + 0.5) / 11 * .pi, h = Noise.hash(Int32(i), 3, 8), key = i == 5
            b.box(Vec3(0.50, key ? 0.78 : 0.56, key ? 1.52 : 1.36), bevel: 0.05, .init(Rime.slatePale * (0.86 + 0.22 * h), .stone), .translation(Vec3(-cos(a) * (half + 0.24), spring + sin(a) * (half + 0.24), -r + 0.1)) * .rotZ(.pi / 2 - a))
        }
        for s in [Float(-1), 1] { b.flatStar(0.26, inner: 0.35, points: 4, y: 0.80, bronze, .translation(Vec3(0, spring + half + 0.28, -r + 0.1)) * .rotX(s * .pi / 2)) }
        for (x, y) in [(Float(-1.55), Float(3.95)), (1.55, 3.95), (-1.1, 4.32), (1.1, 4.32)] { b.box(Vec3(0.9, 0.5, 0.9), bevel: 0.04, stone, .translation(Vec3(x, y + 0.08, -r + 0.05))) }
        b.bar(1.45, 0.26, at: Vec2(0, 4.72), chamfer: 0.07, Observatory.arc(r, -q, q, 5), .init(Rime.slatePale, .stone)); b.bar(1.1, 0.16, at: Vec2(0, 4.92), chamfer: 0.03, Observatory.arc(r, -q, q, 5), bronzeDark)
        b.rime(from: 0, 0.95, above: 0.6)
        for i in 0..<9 { let a = (0.18 + 0.08 * Float(i)) * .pi, p = Vec3(-cos(a) * (half - 0.03), spring + sin(a) * (half - 0.03) + 0.04, -r - 0.5); b.icicles(p, p + Vec3(0.3, 0, 0), count: 2, length: 0.1...0.6, seed: Int32(i) + 14) }
        b.occlude(0.45, strength: 0.5, shade: Rime.shade); return b
    }

    // MARK: Telescope

    /// The great telescope, 17 m; pivot = trunnion; looks along -Z.
    static func skyGlass() -> MeshBuilder {
        var b = MeshBuilder(); let along = T.rotX(-.pi / 2)
        b.lathe([Vec2(0.0, -6.5), Vec2(0.24, -6.5), Vec2(0.30, -6.35), Vec2(0.22, -6.2), Vec2(0.22, -5.7), Vec2(0.40, -5.6), Vec2(0.40, -5.6), Vec2(0.44, -4.7), Vec2(0.44, -4.7), Vec2(0.62, -4.55), Vec2(0.66, -2.6), Vec2(0.66, -2.6), Vec2(1.02, -2.2), Vec2(1.10, -2.0), Vec2(1.10, -2.0), Vec2(1.12, 3.2), Vec2(1.12, 3.2), Vec2(1.40, 3.6), Vec2(1.40, 3.6), Vec2(1.44, 9.4), Vec2(1.44, 9.4), Vec2(1.66, 9.6), Vec2(1.70, 10.9), Vec2(1.70, 10.9), Vec2(1.50, 10.9), Vec2(1.50, 10.9), Vec2(1.42, 10.0), Vec2(0, 9.9)], segments: 32, patina, along)
        b.patches(from: 0, Rime.patinaDark, 0.55, scale: 0.7)
        for (y, r) in [(Float(-5.6), Float(0.44)), (-4.62, 0.62), (-2.45, 0.84), (-1.0, 1.13), (1.5, 1.14), (3.45, 1.34), (5.6, 1.44), (7.6, 1.45), (9.5, 1.60), (10.9, 1.62)] { b.lathe([Vec2(r - 0.05, y - 0.13), Vec2(r + 0.09, y - 0.10), Vec2(r + 0.09, y + 0.10), Vec2(r - 0.05, y + 0.13)], segments: 32, bronze, along) }
        for i in 0..<8 { let a = Float(i) / 8 * 2 * .pi, c = cos(a), s = sin(a); b.brace(Vec3(c * 1.13, s * 1.13, 0.9), Vec3(c * 1.15, s * 1.15, -3.0), 0.06, bronzeDark); b.brace(Vec3(c * 1.43, s * 1.43, -3.8), Vec3(c * 1.46, s * 1.46, -9.4), 0.06, bronzeDark) }
        b.lathe([Vec2(0, 10.32), Vec2(0.8, 10.26), Vec2(1.44, 10.06)], segments: 28, .init(Rime.iceDeep * 0.7, .crystal), along)
        for s in [Float(-1), 1] { b.cylinder(bottom: 0.62, top: 0.50, height: 0.50, segments: 20, bronzeDark, .translation(Vec3(1.05 * s, 0, 0)) * .rotZ(-s * .pi / 2)); b.cylinder(bottom: 0.26, top: 0.26, height: 1.3, segments: 14, steel, .translation(Vec3(1.2 * s, 0, 0)) * .rotZ(-s * .pi / 2)) }
        // Finder scope on top, focus wheel, and the strap somebody wound round the eyepiece against the cold.
        b.lathe([Vec2(0, -1.4), Vec2(0.09, -1.4), Vec2(0.09, -1.4), Vec2(0.11, 0.6), Vec2(0.17, 0.7), Vec2(0.17, 1.5), Vec2(0.17, 1.5), Vec2(0.13, 1.5), Vec2(0, 1.4)], segments: 14, bronze, .translation(Vec3(0, 1.55, 1.2)) * along); for z in [Float(1.9), 0.4] { b.box(Vec3(0.10, 0.45, 0.14), bevel: 0.02, patinaDark, .translation(Vec3(0, 1.30, z))) }
        b.ring(0.34, 0.035, segments: 18, sides: 6, bronze, .translation(Vec3(0.58, 0, 5.15)) * .rotZ(.pi / 2)); for i in 0..<3 { b.box(Vec3(0.03, 0.66, 0.04), bevel: 0, bronzeDark, .translation(Vec3(0.58, 0, 5.15)) * .rotX(Float(i) / 3 * .pi)) }; b.cylinder(bottom: 0.05, top: 0.05, height: 0.3, segments: 8, bronzeDark, .translation(Vec3(0.35, 0, 5.15)) * .rotZ(-.pi / 2))
        for i in 0..<4 { b.ring(0.235, 0.045, segments: 16, sides: 5, .init(Rime.wool, .fabric), .translation(Vec3(0, 0, 5.82 + 0.085 * Float(i))) * .rotX(.pi / 2 + 0.08)) }; b.softBox(Vec3(0.13, 0.42, 0.03), round: 0.012, .init(Rime.wool, .fabric), .translation(Vec3(0.18, -0.32, 6.0)) * .rotZ(0.2))
        b.rime(from: 0, 0.95, above: 0.55, scale: 0.9); b.icicles(Vec3(0, -1.42, -3.7), Vec3(0, -1.46, -9.3), count: 15, length: 0.2...1.3, seed: 6); b.icicles(Vec3(0, -1.64, -9.7), Vec3(0, -1.68, -10.8), count: 5, length: 0.3...1.1, seed: 9)
        return b
    }
    /// Its mount: stone drum, toothed turntable and fork. Trunnion at y 7, pivot = ground.
    static func skyGlassMount() -> MeshBuilder {
        var b = MeshBuilder()
        b.lathe([Vec2(3.5, 0), Vec2(3.5, 0.3), Vec2(3.5, 0.3), Vec2(3.1, 0.3), Vec2(3.1, 0.3), Vec2(3.0, 0.95), Vec2(3.15, 1.1), Vec2(3.15, 1.2), Vec2(3.15, 1.2), Vec2(0, 1.2)], segments: 44, stone)
        for i in 0..<20 { let m = T.rotY(Float(i) / 20 * 2 * .pi); b.box(Vec3(0.06, 0.60, 0.05), bevel: 0, stoneDark, m * .translation(Vec3(0, 0.62, -3.07))) }
        b.add(gearLarge().mesh, .translation(Vec3(0, 1.56, 0)) * .scale(Vec3(0.90, 0.8, 0.90))); b.lathe([Vec2(1.9, 1.4), Vec2(1.9, 1.85), Vec2(1.7, 2.0), Vec2(1.7, 2.0), Vec2(0, 2.0)], segments: 30, patinaDark)
        b.box(Vec3(4.6, 0.55, 1.7), bevel: 0.10, patina, .translation(Vec3(0, 2.2, 0)))
        for s in [Float(-1), 1] {
            b.sweep([Vec2(0.85, 2.3), Vec2(0.52, 6.6), Vec2(0.30, 7.0), Vec2(-0.30, 7.0), Vec2(-0.52, 6.6), Vec2(-0.85, 2.3)], [T.translation(Vec3(1.68 * s - 0.22, 0, 0)) * .rotY(-.pi / 2), T.translation(Vec3(1.68 * s + 0.22, 0, 0)) * .rotY(-.pi / 2)], patina)
            b.lathe([Vec2(0.34, -0.30), Vec2(0.78, -0.30), Vec2(0.78, -0.30), Vec2(0.78, 0.30), Vec2(0.78, 0.30), Vec2(0.34, 0.30)], segments: 26, bronze, .translation(Vec3(1.68 * s, 7, 0)) * .rotZ(.pi / 2))
            for z in [Float(-1), 1] { b.brace(Vec3(1.68 * s + 0.24 * s, 2.5, 0.66 * z), Vec3(1.68 * s + 0.24 * s, 6.3, 0.40 * z), 0.12, bronzeDark) }
            for y in [Float(3.3), 4.4, 5.5] { b.brace(Vec3(1.68 * s + 0.24 * s, y - 0.42, -0.55), Vec3(1.68 * s + 0.24 * s, y + 0.42, 0.55), 0.08, bronzeDark) }
        }
        b.cylinder(bottom: 0.10, top: 0.10, height: 1.0, segments: 8, steel, .translation(Vec3(-2.9, 1.2, 0.9))); b.ring(0.42, 0.045, segments: 20, sides: 6, bronze, .translation(Vec3(-2.9, 2.2, 0.9)) * .rotX(0.5)); for i in 0..<2 { b.box(Vec3(0.80, 0.04, 0.05), bevel: 0, bronze, .translation(Vec3(-2.9, 2.2, 0.9)) * .rotX(0.5) * .rotY(Float(i) * .pi / 2)) }
        b.rime(from: 0, 0.95, above: 0.6); b.icicles(Vec3(-2.2, 1.95, -0.82), Vec3(2.2, 1.95, -0.82), count: 14, length: 0.1...0.7, seed: 3)
        b.occlude(0.5, strength: 0.5, shade: Rime.shade); return b
    }
    /// Small brass spyglass on a tripod, 1.5 m tall; looks to -Z.
    static func spyglass() -> MeshBuilder {
        var b = MeshBuilder(); let m = T.translation(Vec3(0, 1.22, 0)) * .rotX(0.34) * .rotX(-.pi / 2)
        for i in 0..<3 { let a = Float(i) / 3 * 2 * .pi + 0.5; b.brace(Vec3(cos(a) * 0.06, 1.14, sin(a) * 0.06), Vec3(cos(a) * 0.42, 0, sin(a) * 0.42), 0.045, .init(Rime.oak, .wood)); b.rivet(0.03, bronze, .translation(Vec3(cos(a) * 0.09, 1.08, sin(a) * 0.09))) }
        b.cylinder(bottom: 0.09, top: 0.07, height: 0.10, segments: 12, bronzeDark, .translation(Vec3(0, 1.08, 0)))
        b.lathe([Vec2(0, -0.52), Vec2(0.045, -0.52), Vec2(0.032, -0.46), Vec2(0.034, -0.22), Vec2(0.034, -0.22), Vec2(0.055, -0.21), Vec2(0.055, 0.12), Vec2(0.055, 0.12), Vec2(0.075, 0.14), Vec2(0.08, 0.56), Vec2(0.098, 0.58), Vec2(0.098, 0.64), Vec2(0.08, 0.64), Vec2(0, 0.60)], segments: 16, bronze, m)
        b.rime(from: 0, 0.7, above: 0.6, scale: 6); return b
    }

    // MARK: Star floors

    /// Constellations drawn for this floor only: x, z in 0...1 of a unit disc, and which stars are joined.
    private static let figures: [(stars: [Vec2], lines: [(Int, Int)])] = [
        ([Vec2(-0.10, -0.75), Vec2(0.05, -0.55), Vec2(0.24, -0.62), Vec2(0.30, -0.38), Vec2(0.10, -0.32)], [(0, 1), (1, 2), (2, 3), (3, 4), (4, 1)]),                       // the lantern
        ([Vec2(0.50, -0.20), Vec2(0.68, -0.05), Vec2(0.60, 0.16), Vec2(0.42, 0.10), Vec2(0.55, 0.38)], [(0, 1), (1, 2), (2, 3), (3, 0), (2, 4)]),                            // the bell
        ([Vec2(-0.05, 0.42), Vec2(0.14, 0.52), Vec2(0.02, 0.70), Vec2(-0.20, 0.66), Vec2(-0.30, 0.50)], [(0, 1), (1, 2), (2, 3), (3, 4)]),                                     // the ladle
        ([Vec2(-0.40, 0.16), Vec2(-0.62, 0.22), Vec2(-0.70, 0.02), Vec2(-0.52, -0.12), Vec2(-0.66, -0.32), Vec2(-0.44, -0.42)], [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (3, 0)])]    // the moth
    /// Round star map, 12 m across: slabs of dark stone with bronze let into them. Flat top at y 0.
    static func starFloor() -> MeshBuilder {
        var b = MeshBuilder()
        for (j, r) in [(Float(0), Float(1.5)), (1.5, 3.0), (3.0, 4.5), (4.5, 6.0)].enumerated() {
            let n = [1, 8, 12, 16][j]
            if j == 0 { b.lathe([Vec2(0, -0.35), Vec2(1.49, -0.35), Vec2(1.49, -0.35), Vec2(1.49, -0.02), Vec2(1.47, 0), Vec2(1.47, 0), Vec2(0, 0)], segments: 32, .init(Rime.slateDark, .stone)); continue }
            for i in 0..<n {
                let h = Noise.hash(Int32(i), Int32(j), 61), a = 2 * .pi / Float(n), f = Observatory.arc((r.0 + r.1) / 2, a * Float(i) + 0.010 / r.1 * 3, a * Float(i + 1), j == 3 ? 4 : 5), w = r.1 - r.0, k = b.mark
                b.sweep([Vec2(w / 2 - 0.01, -0.35), Vec2(w / 2 - 0.01, -0.02), Vec2(w / 2 - 0.03, 0), Vec2(0.0, 0), Vec2(-w / 2 + 0.03, 0), Vec2(-w / 2 + 0.01, -0.02), Vec2(-w / 2 + 0.01, -0.35)], f, .init(lerp(Rime.slateDark, Rime.slate, 0.15 + 0.75 * h), .stone))
                b.blend(from: k, Rime.snow) { p, nn in nn.y > 0.8 ? smoothstep01(Noise.fbm(p * 0.6 + 2) * 2.2 + simd_length(p.xz) * 0.12 - 0.62) * 0.8 : 0 }
            }
        }
        for (r, w) in [(Float(1.5), Float(0.09)), (4.5, 0.09), (5.72, 0.05)] { b.band(r - w / 2, r + w / 2, segments: 56, bronze) }
        for i in 0..<48 { let m = T.rotY(Float(i) / 48 * 2 * .pi), long = i % 4 == 0; b.inlay(Vec3(0, 0, -5.70), Vec3(0, 0, long ? -5.25 : -5.50), long ? 0.06 : 0.035, bronze, m) }
        b.flatStar(1.30, inner: 0.30, points: 8, bronze); b.flatStar(0.55, inner: 0.45, points: 8, y: 0.026, .init(Rime.iceDeep, .crystal))
        for f in figures { let p = f.stars.map { Vec3($0.x, 0, $0.y) * 5.7 }; for (i, j) in f.lines { let d = (p[j] - p[i]).unit * 0.24; b.inlay(p[i] + d, p[j] - d, 0.035, Rime.steel) }; for (i, q) in p.enumerated() { b.flatStar(i % 2 == 0 ? 0.24 : 0.16, y: 0.024, bronze, .translation(q) * .rotY(Float(i))) } }
        return b
    }
    /// Curved slab to widen the round floor: 30 degrees between radius 6 and 10, same pivot as `starFloor`. Twelve make the ring.
    static func starFloorArc() -> MeshBuilder {
        var b = MeshBuilder(); let q = Float.pi / 12
        for j in 0..<2 { for i in 0..<2 {
            let h = Noise.hash(Int32(i), Int32(j), 71), a = lerp(-q, q, Float(i) / 2), k = b.mark
            b.sweep([Vec2(0.99, -0.35), Vec2(0.99, -0.02), Vec2(0.97, 0), Vec2(0, 0), Vec2(-0.97, 0), Vec2(-0.99, -0.02), Vec2(-0.99, -0.35)], Observatory.arc(7 + 2 * Float(j), a + 0.0015, a + q - 0.0015, 5), .init(lerp(Rime.slateDark, Rime.slate, 0.2 + 0.7 * h), .stone))
            b.blend(from: k, Rime.snow) { p, nn in nn.y > 0.8 ? smoothstep01(Noise.fbm(Vec3(p.x, 0, p.z + 10) * 0.7 + 5) * 2.2 + simd_length(p.xz) * 0.06 - 0.45) * 0.8 : 0 }
        } }
        b.band(7.96, 8.04, from: -q, to: q, segments: 8, bronze); b.band(9.62, 9.68, from: -q, to: q, segments: 8, bronze)
        let s = [Vec3(-1.5, 0, -8.7), Vec3(-0.5, 0, -9.2), Vec3(0.55, 0, -8.6), Vec3(1.4, 0, -9.1), Vec3(0.3, 0, -7.2), Vec3(-0.9, 0, -6.8)]
        for (i, j) in [(0, 1), (1, 2), (2, 3), (4, 5)] { let d = (s[j] - s[i]).unit * 0.22; b.inlay(s[i] + d, s[j] - d, 0.035, Rime.steel) }; for (i, p) in s.enumerated() { b.flatStar(i % 3 == 0 ? 0.24 : 0.16, y: 0.024, bronze, .translation(p) * .rotY(Float(i))) }
        return b
    }
    /// Square floor piece, 4 x 4 m, with a compass star. Flat top at y 0.
    static func starTile() -> MeshBuilder {
        var b = MeshBuilder()
        for i in 0..<4 { for j in 0..<4 { let h = Noise.hash(Int32(i), Int32(j), 81), k = b.mark; b.box(Vec3(0.985, 0.34, 0.985), bevel: 0.022, .init(lerp(Rime.slateDark, Rime.slate, 0.2 + 0.8 * h), .stone), .translation(Vec3(Float(i) - 1.5, -0.17, Float(j) - 1.5))); b.blend(from: k, Rime.snow) { p, n in n.y > 0.8 ? smoothstep01(Noise.fbm(p * 0.9 + 1) * 2.6 - 0.35) * 0.7 : 0 } } }
        for m in [Float(0), 0.5, 1, 1.5].map({ T.rotY($0 * .pi) }) { b.inlay(Vec3(-1.86, 0, -1.86), Vec3(1.86, 0, -1.86), 0.05, bronze, m) }
        b.band(1.06, 1.12, segments: 36, bronze); b.flatStar(1.0, inner: 0.26, points: 4, y: 0.022, bronze); b.flatStar(0.60, inner: 0.38, points: 4, y: 0.026, Rime.steel, .rotY(.pi / 4))
        return b
    }

    // MARK: Stairs and pillars

    /// Eight steps, 4 m wide, up 2.4 m over 5.4 m towards -Z; bottom edge at z +2.7. Ice has run down one side.
    static func frostStairs() -> MeshBuilder {
        var b = MeshBuilder()
        for i in 0..<8 {
            let h = Noise.hash(Int32(i), 2, 91), z = 2.7 - 0.675 * (Float(i) + 0.5), y = 0.3 * Float(i + 1), k = b.mark, split = -0.6 + 1.2 * h
            for (x0, x1) in [(Float(-1.98), split), (split, 1.98)] { b.box(Vec3(x1 - x0 - 0.012, 0.30, 0.76), bevel: 0.045, .init(Rime.slate * (0.90 + 0.2 * h + (x0 < 0 ? 0.05 : 0)), .stone), .translation(Vec3((x0 + x1) / 2, y - 0.15, z - 0.02))) }
            if i > 0 { b.box(Vec3(3.8, y - 0.28, 0.66), bevel: 0, stoneDark, .translation(Vec3(0, (y - 0.28) / 2, z))) }
            b.blend(from: k, Rime.snow) { p, n in n.y > 0.5 ? smoothstep01(abs(p.x) * 0.55 - 0.42 + Noise.value(p * 2) * 0.35 - (p.z - z + 0.3) * 0.5) * 0.9 : 0 }
        }
        for s in [Float(-1), 1] {
            b.sweep([Vec2(2.95, 0), Vec2(2.95, 0.42), Vec2(2.55, 0.52), Vec2(-2.45, 2.74), Vec2(-2.75, 2.74), Vec2(-2.75, 0)], [T.translation(Vec3(2.16 * s - 0.19, 0, 0)) * .rotY(-.pi / 2), T.translation(Vec3(2.16 * s + 0.19, 0, 0)) * .rotY(-.pi / 2)], stoneDark)
            b.box(Vec3(0.56, 0.90, 0.56), bevel: 0.06, .init(Rime.slatePale, .stone), .translation(Vec3(2.16 * s, 0.45, 2.85))); b.puff(Vec3(0.27, 0.27, 0.27), 4, bronze, .translation(Vec3(2.16 * s, 1.12, 2.85))); b.cylinder(bottom: 0.17, top: 0.12, height: 0.10, segments: 12, bronzeDark, .translation(Vec3(2.16 * s, 0.88, 2.85)))
        }
        // A frozen spill runs down one side, clear of the middle; one skin over all the steps, thin at its rim.
        var skin: [Vec2] = [Vec2(2.98, 0)]; for i in 0..<8 { let z = 2.7 - 0.675 * Float(i), y = 0.3 * Float(i + 1); skin += [Vec2(z + 0.10, y - 0.16), Vec2(z + 0.08, y - 0.02), Vec2(z - 0.04, y + 0.06), Vec2(z - 0.40, y + 0.045)] }; skin.append(Vec2(-2.70, 2.43)); skin.append(Vec2(-2.70, 2.2)); skin.append(Vec2(2.4, 0))
        let k = b.mark; b.sweep(skin, (0...4).map { .translation(Vec3(1.02 + 0.24 * Float($0), 0, 0)) * .rotY(-.pi / 2) }, smooth: true, .init(Rime.ice, .crystal))
        b.warp(from: k) { p in let rim = 1 - smoothstep01((p.x - 1.02) / 0.42), wave = Noise.fbm(Vec3(3, p.z * 1.3, p.y)); return Vec3(p.x - rim * 0.55 * wave, p.y - rim * 0.13, p.z - rim * 0.10) }; b.recomputeNormals(from: k)
        b.blend(from: k, Rime.snow) { p, n in smoothstep01(Noise.fbm(p * 3) * 2 + n.y * 0.4) * 0.6 }
        b.rime(from: 0, 0.4, above: 0.75); b.occlude(0.35, strength: 0.45, shade: Rime.shade); return b
    }
    private static func pillar(_ height: Float, broken: Bool) -> MeshBuilder {
        var b = MeshBuilder(); let shaft: Float = broken ? 1.62 : 4.5
        b.box(Vec3(1.55, 0.34, 1.55), bevel: 0.07, stoneDark, .translation(Vec3(0, 0.17, 0))); b.lathe([Vec2(0.74, 0.32), Vec2(0.76, 0.42), Vec2(0.70, 0.52), Vec2(0.58, 0.58), Vec2(0.62, 0.68), Vec2(0.56, 0.74)], segments: 28, stone)
        var m = MeshBuilder(); let k = m.mark                                 // fluted shaft
        let rows = broken ? 5 : 8, w = 40; var d = MeshData()
        for j in 0...rows { for i in 0...w { let a = Float(i % w) / Float(w) * 2 * .pi, u = Float(j) / Float(rows), y = 0.70 + shaft * u + (broken && j == rows ? 0.34 * Noise.value(Vec3(cos(a) * 1.7, 3, sin(a) * 1.7)) + 0.16 * cos(a - 1) : 0), r = lerp(0.55, 0.47, broken ? u * 0.36 : u) * (1 - 0.055 * (0.5 + 0.5 * cos(Float(i) / 4 * 2 * .pi))); d.vertices.append(MeshBuilder.vertex(Vec3(cos(a) * r, y, sin(a) * r), Vec3(cos(a), 0, sin(a)), stone)) } }
        for j in 0..<UInt32(rows) { for i in 0..<UInt32(w) { let a = j * UInt32(w + 1) + i, c = a + UInt32(w + 1); d.indices += [a, c, a + 1, a + 1, c, c + 1] } }
        m.mesh = d; m.recomputeNormals(from: k); m.patches(from: k, Rime.slateDark, 0.5, scale: 0.8, seed: height); b.add(m.mesh)
        if broken {
            var top = MeshData(); let c = Vec3(0.02, 0.70 + shaft - 0.10, 0.03); top.vertices.append(MeshBuilder.vertex(c, .up, .init(Rime.slatePale, .stone)))
            for v in d.vertices.suffix(w + 1) { top.vertices.append(MeshBuilder.vertex(v.position.xyz, .up, .init(Rime.slatePale, .stone))) }
            for i in 1...UInt32(w) { top.indices += [0, i + 1, i] }
            b.add(top); for (p, r, s) in [(Vec3(1.15, 0.36, 0.5), Vec3(0.42, 0.36, 0.38), UInt64(3)), (Vec3(-0.9, 0.2, 0.95), Vec3(0.26, 0.22, 0.24), 5)] { let rock = Sdf.Boulder(r, faces: 12, seed: s); b.blob(-r * 1.15, r * 1.15, cell: r.x * 0.30, .init(Rime.slate, .stone), .translation(p), sdf: { rock($0) }) }
        } else {
            b.ring(0.50, 0.055, segments: 28, sides: 6, bronze, .translation(Vec3(0, 5.2, 0))); b.lathe([Vec2(0.47, 5.15), Vec2(0.52, 5.32), Vec2(0.72, 5.52), Vec2(0.78, 5.62), Vec2(0.78, 5.62), Vec2(0.70, 5.68)], segments: 28, .init(Rime.slatePale, .stone)); b.box(Vec3(1.65, 0.36, 1.65), bevel: 0.07, stoneDark, .translation(Vec3(0, 5.82, 0)))
            for i in 0..<4 { b.flatStar(0.17, bronze, .rotY(Float(i) * .pi / 2) * .translation(Vec3(0, 5.82, -0.826)) * .rotX(-.pi / 2)) }
            b.icicles(Vec3(-0.75, 5.66, -0.8), Vec3(0.75, 5.66, -0.8), count: 8, length: 0.12...0.7, seed: 71); b.icicles(Vec3(0.8, 5.66, -0.7), Vec3(0.8, 5.66, 0.7), count: 7, length: 0.12...0.6, seed: 72)
        }
        b.ring(0.545, 0.05, segments: 28, sides: 6, bronze, .translation(Vec3(0, 0.86, 0)))
        b.puff(Vec3(1.15, 0.26, 1.0), 4, snow, .translation(Vec3(-0.25, 0.0, 0.35))) { d in 1 + 0.15 * Noise.fbm(d * 2 + height) }
        b.rime(from: 0, 0.9, above: 0.6); b.occlude(0.35, strength: 0.5, shade: Rime.shade); return b
    }
    static func frostPillar() -> MeshBuilder { pillar(6, broken: false) }
    static func frostPillarBroken() -> MeshBuilder { pillar(2.4, broken: true) }
    /// Bronze railing, 3 m along X, 1 m tall.
    static func starRail() -> MeshBuilder {
        var b = MeshBuilder()
        for x in [Float(-1.44), 1.44] { b.box(Vec3(0.26, 0.16, 0.26), bevel: 0.03, stoneDark, .translation(Vec3(x, 0.08, 0))); b.box(Vec3(0.12, 0.90, 0.12), bevel: 0.02, patinaDark, .translation(Vec3(x, 0.55, 0))); b.puff(Vec3(repeating: 0.095), 3, bronze, .translation(Vec3(x, 1.07, 0))) }
        b.limb([Vec3(-1.42, 0.93, 0), Vec3(1.42, 0.93, 0)], [0.045], steps: 1, segments: 8, bronze); b.limb([Vec3(-1.42, 0.20, 0), Vec3(1.42, 0.20, 0)], [0.03], steps: 1, segments: 6, bronzeDark)
        for i in 0..<5 { let x = -1.12 + 0.56 * Float(i); b.ring(0.255, 0.018, segments: 20, sides: 5, bronzeDark, .translation(Vec3(x, 0.565, 0)) * .rotX(.pi / 2)); b.puff(Vec3(0.06, 0.06, 0.06), 2, patina, .translation(Vec3(x + 0.05, 0.60, 0))); b.brace(Vec3(x + 0.28, 0.2, 0), Vec3(x + 0.28, 0.92, 0), 0.022, bronzeDark) }
        b.rime(from: 0, 0.95, above: 0.4, scale: 3); b.icicles(Vec3(-1.3, 0.90, 0), Vec3(1.3, 0.90, 0), count: 14, length: 0.05...0.32, seed: 19); return b
    }
}
