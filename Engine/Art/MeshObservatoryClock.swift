import Foundation
import simd

/// The great sky clock of the observatory, stopped and frozen over: rings wide enough for a sled, gears, and the worlds they used to carry.
nonisolated extension MeshLibrary {
    private typealias T = simd_float4x4
    private static let patina = Paint(Rime.patina, .matte), patinaDark = Paint(Rime.patinaDark, .matte), bronze = Rime.bronze, bronzeDark = Rime.bronzeDark
    private static let steel = Rime.steel, stone = Paint(Rime.slate, .stone), stoneDark = Paint(Rime.slateDark, .stone)

    // MARK: Ring roads

    /// One eighth of the graduated ring, 4.4 m wide, radius 24 to the middle of the road. The deck is six strips of plate, so a broken end can be ragged.
    static func ringRoad(broken: Bool = false) -> MeshBuilder {
        var b = MeshBuilder(); let r = Observatory.ringRadius, a0 = -Float.pi / 8, a1 = Float.pi / 8, full = a1 - a0
        let cut: [Float] = broken ? [0.66, 0.78, 0.61, 0.57, 0.70, 0.52] : [1, 1, 1, 1, 1, 1], reach: Float = broken ? 0.50 : 1
        func end(_ u: Float) -> Float { a0 + full * u }
        for s in 0..<6 {                                                     // deck plates, frost painted into them
            let x = 2.1 - 0.7 * Float(s), n = max(Int(16 * cut[s]), 2), k = b.mark
            var frames = Observatory.arc(r, a0, end(cut[s]), n)
            if broken { frames[n] = frames[n] * .rotX(-0.10 - 0.05 * Float(s % 3)) * .translation(Vec3(0, -0.03, 0)) }
            b.sweep([Vec2(x, 0), Vec2(x - 0.35, 0), Vec2(x - 0.7, 0), Vec2(x - 0.7, -0.16), Vec2(x, -0.16)], frames, .init(Rime.patina * (s % 2 == 0 ? 0.92 : 1.0), .matte))
            b.patches(from: k, Rime.patinaDark, 0.55, scale: 0.7, seed: Float(s) * 3)
            b.blend(from: k, Rime.snow) { p, nrm in nrm.y > 0.5 ? smoothstep01(Noise.fbm(p * 0.45 + 9) * 2.4 + abs(simd_length(p.xz) - r) * 0.42 - 0.35) * 0.85 : 0 }
        }
        for (x, w, h, y) in [(Float(2.26), Float(0.30), Float(0.44), Float(-0.10)), (-2.26, 0.30, 0.44, -0.10)] { b.bar(w, h, at: Vec2(x, y), chamfer: 0.06, Observatory.arc(r, a0, end(broken ? (x > 0 ? 0.72 : 0.60) : 1), broken ? 12 : 18), bronze) }
        for x in [Float(-1.35), 1.35] {                                      // two deep girders carry it
            let f = Observatory.arc(r, a0, end(broken ? (x > 0 ? 0.62 : 0.55) : 1), broken ? 9 : 16)
            b.bar(0.12, 0.92, at: Vec2(x, -0.62), chamfer: 0, f, patinaDark); b.bar(0.46, 0.12, at: Vec2(x, -1.10), chamfer: 0.03, f, patinaDark)
        }
        for i in 0..<(broken ? 5 : 8) {                                      // cross frames, bolts, graduation
            let u = (Float(i) + 0.5) / 8, m = T.rotY(lerp(a0, a1, u)) * .translation(Vec3(0, 0, -r)) * .rotY(.pi / 2)
            b.box(Vec3(3.9, 0.16, 0.14), bevel: 0.02, patinaDark, m * .translation(Vec3(0, -0.26, 0)))
            b.brace(Vec3(-1.35, -1.04, 0), Vec3(1.35, -0.34, 0), 0.055, bronzeDark, m); b.brace(Vec3(1.35, -1.04, 0), Vec3(-1.35, -0.34, 0), 0.055, bronzeDark, m)
            for x in [Float(-2.26), 2.26] where !broken || i < 4 { b.rivet(0.075, bronze, m * .translation(Vec3(x, 0.115, 0))) }
        }
        for i in 0..<(broken ? 9 : 16) {
            let u = (Float(i) + 0.5) / 16, m = T.rotY(lerp(a0, a1, u)) * .translation(Vec3(0, 0, -r)) * .rotY(.pi / 2), long = i % 4 == 2
            b.inlay(Vec3(2.08, 0, 0), Vec3(long ? 1.05 : 1.55, 0, 0), long ? 0.13 : 0.07, bronze, m)
            if long { b.flatStar(0.30, bronze, m * .translation(Vec3(0.62, 0, 0))) }
        }
        b.band(r - 1.62, r - 1.54, from: a0, to: end(broken ? 0.52 : 1), segments: 16, bronze)
        if broken {                                                          // torn ends hang down
            for (x, l, a) in [(Float(1.5), Float(1.7), Float(-0.9)), (-1.4, 1.2, -1.2), (0.2, 0.9, -0.6)] {
                let m = T.rotY(end(reach + 0.04)) * .translation(Vec3(0, 0, -r)) * .rotY(.pi / 2) * .translation(Vec3(x, -0.35, 0)) * .rotX(a)
                b.box(Vec3(0.13, 0.13, l), bevel: 0.02, patinaDark, m * .translation(Vec3(0, 0, -l / 2)))
            }
        }
        let inner = r - 2.4
        for i in 0..<(broken ? 4 : 7) { let a = lerp(a0, a1, (Float(i) + 0.4) / 8), q = Vec3(-sin(a) * inner, -0.30, -cos(a) * inner), e = Vec3(-sin(a + 0.05) * inner, -0.30, -cos(a + 0.05) * inner); b.icicles(q, e, count: 5, length: 0.12...0.9, seed: Int32(i) + 11) }
        return b
    }

    /// Straight girder bridge from hub to ring: 12 m along Z, 3.2 m wide, deck at y 0.
    static func clockBridge() -> MeshBuilder {
        var b = MeshBuilder(); let f = Observatory.straight(12, 12)
        for i in 0..<16 { let z = -5.625 + 0.75 * Float(i), h = Noise.hash(Int32(i), 4, 4), k = b.mark; b.box(Vec3(2.9, 0.12, 0.70), bevel: 0.02, .init(Rime.patina * (0.86 + 0.2 * h), .matte), .translation(Vec3(0, -0.06, z))); b.blend(from: k, Rime.snow) { p, n in n.y > 0.5 ? smoothstep01(abs(p.x) * 0.5 - 0.35 + h * 0.5) * 0.8 : 0 } }
        for x in [Float(-1.5), 1.5] { b.bar(0.20, 0.32, at: Vec2(x, -0.08), chamfer: 0.05, f, bronze); b.bar(0.10, 0.75, at: Vec2(x * 0.8, -0.50), chamfer: 0, f, patinaDark); b.bar(0.34, 0.10, at: Vec2(x * 0.8, -0.90), f, patinaDark) }
        for i in 0..<6 { let z = -5 + 2 * Float(i); b.brace(Vec3(-1.2, -0.84, z - 0.7), Vec3(1.2, -0.20, z + 0.7), 0.05, bronzeDark); b.box(Vec3(2.5, 0.12, 0.12), bevel: 0.02, patinaDark, .translation(Vec3(0, -0.84, z))); for x in [Float(-1.5), 1.5] { b.rivet(0.06, bronze, .translation(Vec3(x, 0.075, z))) } }
        for x in [Float(-1.55), 1.55] { b.icicles(Vec3(x, -0.22, 5.6), Vec3(x, -0.22, -5.6), count: 13, length: 0.1...0.7, seed: x > 0 ? 5 : 8) }
        return b
    }

    /// Stone pier with a bronze yoke; the ring road rests in it with its deck at y 9.
    static func ringPier() -> MeshBuilder {
        var b = MeshBuilder()
        b.box(Vec3(3.4, 0.5, 3.4), bevel: 0.08, stoneDark, .translation(Vec3(0, 0.05, 0))); b.box(Vec3(2.9, 0.4, 2.9), bevel: 0.08, stone, .translation(Vec3(0, 0.48, 0)))
        for i in 0..<9 { let h = Noise.hash(Int32(i), 7, 1), y = 0.68 + 0.70 * Float(i), w = 2.25 - 0.09 * Float(i); b.box(Vec3(w, 0.68, w), bevel: 0.07, .init(Rime.slate * (0.88 + 0.26 * h), .stone), .translation(Vec3(0, y + 0.34, 0)) * .rotY((h - 0.5) * 0.05)) }
        b.box(Vec3(1.9, 0.34, 1.9), bevel: 0.06, bronzeDark, .translation(Vec3(0, 7.1, 0))); b.box(Vec3(3.9, 0.30, 0.9), bevel: 0.05, bronze, .translation(Vec3(0, 7.62, 0)))
        b.lathe([Vec2(0.62, 7.25), Vec2(0.46, 7.36), Vec2(0.62, 7.5)], segments: 16, bronze)
        for s in [Float(-1), 1] {                                            // arms of the yoke hold the edge beams
            b.limb([Vec3(1.8 * s, 7.62, 0), Vec3(2.62 * s, 7.80, 0), Vec3(2.72 * s, 8.5, 0), Vec3(2.62 * s, 9.02, 0)], [0.20, 0.17, 0.15, 0.13], steps: 7, segments: 8, bronze); b.puff(Vec3(repeating: 0.20), 2, bronze, .translation(Vec3(2.60 * s, 9.08, 0)))
            b.brace(Vec3(0.80 * s, 5.9, 0), Vec3(1.75 * s, 7.48, 0), 0.11, bronzeDark)
        }
        for z in [Float(-1), 1] { b.box(Vec3(0.55, 0.13, 0.5), bevel: 0.03, bronzeDark, .translation(Vec3(1.35 * z, 7.80, 0))) }
        b.rime(from: 0, 0.9, above: 0.6); b.icicles(Vec3(-1.8, 7.48, -0.44), Vec3(1.8, 7.48, -0.44), count: 12, length: 0.15...0.8, seed: 4)
        b.puff(Vec3(2.3, 0.42, 2.1), 5, .init(Rime.snow, .matte), .translation(Vec3(0.3, 0.02, 0.2))) { d in 1 + 0.16 * Noise.fbm(d * 1.9 + 2) }
        b.occlude(0.5, strength: 0.55, shade: Rime.shade); return b
    }

    /// Whole decorative ring of the orrery, radius 10, light enough to hang or stand upright.
    static func orreryRing() -> MeshBuilder {
        var b = MeshBuilder(); let r: Float = 10, f = Observatory.arc(r, 0, 2 * .pi, 88)
        b.bar(0.62, 0.34, chamfer: 0.10, f, caps: false, patina); b.bar(0.12, 0.46, at: Vec2(-0.42, 0), chamfer: 0.03, f, caps: false, bronze); b.bar(0.10, 0.40, at: Vec2(0.40, 0), chamfer: 0.03, f, caps: false, bronze)
        b.patches(from: 0, Rime.patinaDark, 0.4, scale: 0.6)
        for i in 0..<96 { let long = i % 8 == 0, m = T.rotY(Float(i) / 96 * 2 * .pi) * .translation(Vec3(0, 0, -r)); b.box(Vec3(long ? 0.09 : 0.045, 0.40, long ? 0.50 : 0.26), bevel: 0, long ? bronze : bronzeDark, m * .translation(Vec3(0, 0, long ? 0.02 : 0.10))) }
        for i in 0..<8 { let m = T.rotY((Float(i) + 0.5) / 8 * 2 * .pi) * .translation(Vec3(0, 0, -r)); b.softBox(Vec3(1.1, 0.62, 1.0), round: 0.12, patinaDark, m); for x in [Float(-0.34), 0.34] { for s in [Float(-1), 1] { b.rivet(0.10, bronze, m * .translation(Vec3(x, 0.30 * s, 0)) * .rotX(s > 0 ? 0 : .pi)) } } }
        b.rime(from: 0, 0.8, above: 0.55); return b
    }

    // MARK: Gears

    /// Spoked gear lying flat with its top at y 0, `teeth` around radius `r`.
    private static func gear(_ r: Float, teeth: Int, spokes: Int, thick h: Float, rim: Float, hub: Float) -> MeshBuilder {
        var b = MeshBuilder(); let tooth = 2 * Float.pi * r / Float(teeth), n = teeth * 2, y0 = -h, inner = r - rim
        b.lathe([Vec2(inner, y0), Vec2(r, y0), Vec2(r, y0), Vec2(r, 0), Vec2(r, 0), Vec2(inner, 0), Vec2(inner, 0), Vec2(inner, y0)], segments: n, bronze)
        for i in 0..<teeth {                                                 // tapered teeth
            let m = T.rotY(Float(i) / Float(teeth) * 2 * .pi) * .translation(Vec3(0, 0, -r)), d = tooth * 0.62, w0 = tooth * 0.30, w1 = tooth * 0.17
            b.sweep([Vec2(w0, 0.03), Vec2(w1, -d), Vec2(-w1, -d), Vec2(-w0, 0.03)], [T.translation(Vec3(0, y0 + 0.02, 0)) * .rotX(.pi / 2), T.translation(Vec3(0, -0.02, 0)) * .rotX(.pi / 2)], bronze, m)
        }
        for i in 0..<spokes {
            let m = T.rotY((Float(i) + 0.5) / Float(spokes) * 2 * .pi)
            var k = b.mark; b.box(Vec3(rim * 0.75, h * 0.62, inner - hub + 0.1), bevel: h * 0.12, patina, m * .translation(Vec3(0, -h * 0.40, -(inner + hub) / 2)))
            b.patches(from: k, Rime.patinaDark, 0.6, scale: 1.2); k = b.mark
            b.inlay(Vec3(0, 0, -hub - 0.05), Vec3(0, 0, -inner + 0.05), rim * 0.12, y: -h * 0.09 + 0.018, bronze, m)
        }
        b.band(inner + rim * 0.38, inner + rim * 0.50, segments: n, bronzeDark)
        b.lathe([Vec2(0, y0 - h * 0.35), Vec2(hub * 0.7, y0 - h * 0.35), Vec2(hub, y0), Vec2(hub, y0), Vec2(hub, -0.02), Vec2(hub * 0.92, 0), Vec2(hub * 0.92, 0), Vec2(0, 0)], segments: 24, patinaDark)
        b.band(0, hub * 0.32, segments: 16, y: 0.024, bronze); for i in 0..<6 { let a = Float(i) / 6 * 2 * .pi; b.rivet(hub * 0.09, bronze, .translation(Vec3(cos(a) * hub * 0.65, 0, sin(a) * hub * 0.65))) }
        b.blend(from: 0, Rime.snow) { p, n in n.y > 0.5 ? smoothstep01(Noise.fbm(p * 1.1 / max(r * 0.4, 0.6) + 3) * 2.4 - 0.1) * 0.75 : 0 }
        return b
    }
    static func gearSmall() -> MeshBuilder { gear(1.2, teeth: 16, spokes: 5, thick: 0.30, rim: 0.30, hub: 0.34) }
    static func gearLarge() -> MeshBuilder {
        var b = gear(3, teeth: 32, spokes: 6, thick: 0.42, rim: 0.72, hub: 0.80)
        for i in 0..<6 { let a = Float(i) / 6 * 2 * .pi, m = T.rotY(a); b.box(Vec3(2.45, 0.06, 1.55), bevel: 0.01, Rime.steel, m * .translation(Vec3(0, -0.10, -1.52))) }      // plates between the spokes: a floor
        return b
    }
    /// Upright group of three gears in an iron frame, with a chain and its two weights: a piece of the clock seen from the side.
    static func clockTrain() -> MeshBuilder {
        var b = MeshBuilder(); let big = gearLarge().mesh, small = gearSmall().mesh
        for x in [Float(-3.3), 3.3] { b.box(Vec3(0.40, 7.2, 0.7), bevel: 0.05, patinaDark, .translation(Vec3(x, 3.6, 0.1))); b.box(Vec3(0.95, 0.5, 1.5), bevel: 0.08, stoneDark, .translation(Vec3(x, 0.2, 0.1))); for y in [Float(1.6), 3.6, 5.6] { b.rivet(0.09, bronze, .translation(Vec3(x, y, -0.25)) * .rotX(-.pi / 2)) } }
        b.box(Vec3(7.4, 0.5, 0.8), bevel: 0.07, patinaDark, .translation(Vec3(0, 7.3, 0.1))); b.box(Vec3(6.6, 0.34, 0.6), bevel: 0.05, patinaDark, .translation(Vec3(0, 0.62, 0.1)))
        b.brace(Vec3(-3.2, 0.8, 0.45), Vec3(3.2, 7.1, 0.45), 0.10, bronzeDark); b.brace(Vec3(3.2, 0.8, 0.45), Vec3(-3.2, 7.1, 0.45), 0.10, bronzeDark)
        for (c, r, m, turn) in [(Vec3(-0.35, 4.0, -0.05), Float(0.80), big, Float(0.0)), (Vec3(2.45, 6.05, -0.30), 1, small, 0.12), (Vec3(2.62, 2.05, -0.10), 0.92, small, 0.05), (Vec3(-2.75, 1.65, -0.34), 0.62, small, 0.2)] {
            b.add(m, .translation(c) * .rotX(-.pi / 2) * .rotY(turn) * .scale(Vec3(r, r, r))); b.cylinder(bottom: 0.13, top: 0.13, height: 1.0, segments: 10, steel, .translation(c + Vec3(0, 0, -0.10)) * .rotX(.pi / 2))
        }
        for (x, y) in [(Float(-1.95), Float(2.2)), (-1.45, 1.35)] {          // weights on their chains
            for i in 0..<Int((7.0 - y) / 0.26) { b.ring(0.085, 0.022, segments: 8, sides: 4, steel, .translation(Vec3(x, y + 0.72 + 0.26 * Float(i) * 0.94, -0.62)) * .scale(Vec3(1, 1.5, 1)) * .rotY(i % 2 == 0 ? 0 : .pi / 2) * .rotX(.pi / 2)) }
            b.lathe([Vec2(0, 0), Vec2(0.16, 0.02), Vec2(0.20, 0.10), Vec2(0.20, 0.10), Vec2(0.20, 0.52), Vec2(0.20, 0.52), Vec2(0.13, 0.60), Vec2(0.04, 0.66), Vec2(0, 0.68)], segments: 14, bronze, .translation(Vec3(x, y, -0.62)))
        }
        b.rime(from: 0, 0.85, above: 0.6); b.icicles(Vec3(-3.4, 7.08, -0.28), Vec3(3.4, 7.08, -0.28), count: 26, length: 0.1...0.9, seed: 21)
        b.occlude(0.5, strength: 0.5, shade: Rime.shade); return b
    }

    // MARK: Worlds

    /// Meridian mount shared by the planets: half ring, axle and socket below.
    private static func mount(_ b: inout MeshBuilder, _ r: Float) {
        b.sweep([Vec2(0.05, -0.05), Vec2(0.05, 0.05), Vec2(-0.05, 0.05), Vec2(-0.05, -0.05)], Observatory.rib(r, -.pi / 2, .pi / 2, 18), bronze)
        for i in 1..<9 { let m = T.rotX(-.pi / 2 + Float(i) / 9 * .pi) * .translation(Vec3(0, 0, -r)); b.box(Vec3(0.15, 0.03, 0.14), bevel: 0, bronzeDark, m) }
        for s in [Float(-1), 1] { b.cylinder(bottom: 0.055, top: 0.055, height: r - 0.9, segments: 8, bronze, .translation(Vec3(0, s > 0 ? 0.92 : -r - 0.02, 0))) }
        b.lathe([Vec2(0, -r - 0.42), Vec2(0.16, -r - 0.42), Vec2(0.13, -r - 0.2), Vec2(0.20, -r - 0.12), Vec2(0.20, -r - 0.02), Vec2(0, -r + 0.04)], segments: 12, bronzeDark)
    }
    /// Banded world with a flat ring of its own.
    static func worldBanded() -> MeshBuilder {
        var b = MeshBuilder(); mount(&b, 1.34); var k = b.mark; let tilt = T.rotZ(0.32)
        b.puff(Vec3(repeating: 1), 13, .init(Rime.slatePale, .matte), tilt)
        b.blend(from: k, Pal.hex(0x7A5F4A)) { p, _ in let y = simd_dot(p, Vec3(-sin(0.32), cos(0.32), 0)); return smoothstep01(sin(y * 11 + Noise.fbm(p * 1.6) * 1.8) * 1.6) * 0.72 }
        b.blend(from: k, Rime.night) { p, _ in let y = simd_dot(p, Vec3(-sin(0.32), cos(0.32), 0)); return smoothstep01(1 - abs(y + 0.30) * 9) * 0.6 }
        b.rime(from: k, 0.95, above: 0.62, scale: 3); k = b.mark
        for (r0, r1, p) in [(Float(1.16), Float(1.27), bronze), (1.31, 1.62, patina), (1.66, 1.74, bronze)] { b.lathe([Vec2(r0, -0.022), Vec2(r1, -0.022), Vec2(r1, -0.022), Vec2(r1, 0.022), Vec2(r1, 0.022), Vec2(r0, 0.022), Vec2(r0, 0.022), Vec2(r0, -0.022)], segments: 56, p, tilt) }
        for i in 0..<4 { b.box(Vec3(0.72, 0.03, 0.05), bevel: 0, bronzeDark, tilt * .rotY(Float(i) * .pi / 2 + 0.4) * .translation(Vec3(1.38, 0, 0))) }
        b.blend(from: k, Rime.snow) { p, n in n.y > 0.6 ? smoothstep01(Noise.fbm(p * 1.7) * 2.2) * 0.6 : 0 }
        return b
    }
    /// Pocked stone moon, one bite missing, so that the bronze core shows.
    static func worldMoon() -> MeshBuilder {
        var b = MeshBuilder(); mount(&b, 1.26); let k = b.mark
        let pits = (0..<15).map { i -> (Vec3, Float) in let y = 1 - 2 * (Float(i) + 0.5) / 15, a = Float(i) * 2.4, q = sqrt(1 - y * y); return (Vec3(cos(a) * q, y, sin(a) * q), 0.13 + 0.17 * Noise.hash(Int32(i), 3, 3)) }
        b.puff(Vec3(repeating: 1), 15, .init(Rime.slatePale, .stone)) { d in
            var h: Float = 1 + 0.02 * Noise.fbm(d * 3); for (c, r) in pits { let x = simd_distance(d, c) / r; if x < 1.4 { h += x < 1 ? -0.075 * (1 - x * x) * r / 0.2 : 0.018 * (1.4 - x) / 0.4 } }
            return h
        }
        b.blend(from: k, Rime.slateDark) { p, _ in smoothstep01((0.985 - simd_length(p)) * 22) * 0.8 }; b.rime(from: k, 0.9, above: 0.6, scale: 3)
        for i in 0..<2 { b.ring(1.045, 0.028, segments: 52, sides: 4, bronze, .rotZ(0.5 + Float(i) * 1.7) * .rotX(0.4)) }
        return b
    }
    /// World of blue ice, split along its middle, with a cold lamp glass inside.
    static func worldIce() -> MeshBuilder {
        var b = MeshBuilder(); mount(&b, 1.26)
        for s in [Float(1), -1] {
            var m = MeshBuilder(); let k = m.mark; m.puff(Vec3(repeating: 1), 9, .init(Rime.iceDeep, .crystal)) { d in 1 + 0.035 * Noise.fbm(d * 2.4) }
            m.warp(from: k) { p in p.y < 0.02 ? Vec3(p.x * 0.96, 0.05 + 0.06 * Noise.value(p * 5) + p.y * 0.02, p.z * 0.96) : p }
            m.blend(from: k, Rime.snow) { p, n in smoothstep01((abs(p.y) - 0.55 + 0.2 * Noise.value(p * 4)) * 4) }; m.blend(from: k, Rime.ice) { p, _ in smoothstep01(Noise.fbm(p * 5) * 3 - 0.5) * 0.8 }
            b.add(MeshBuilder.faceted(m.mesh, jitter: 0.10), .rotZ(0.16 * s) * .scale(Vec3(1, s, 1)) * .translation(Vec3(0, 0.05, 0)))
        }
        b.puff(Vec3(0.62, 0.30, 0.62), 5, Rime.bronzeDark); b.ring(1.03, 0.05, segments: 48, sides: 5, bronze)
        return b
    }
    /// The lamp in the middle: a caged globe of old amber glass, out. Radius 2.
    static func orrerySun() -> MeshBuilder {
        var b = MeshBuilder(); let cage = Paint(Rime.bronze.color, .metal)       // only the glass glows, when the instance does
        b.puff(Vec3(repeating: 1.5), 12, .init(Pal.hex(0x6B5138), .crystal, emissive: 0.05)) { d in 1 + 0.02 * Noise.fbm(d * 3) }
        b.blend(from: 0, Pal.hex(0x33302F)) { p, _ in smoothstep01(Noise.fbm(p * 1.3 + 4) * 2.2 + 0.3) * 0.8 }; b.rime(from: 0, 0.9, above: 0.55, scale: 1.6)
        for i in 0..<8 { b.sweep([Vec2(0.055, -0.09), Vec2(0.055, 0.05), Vec2(-0.055, 0.05), Vec2(-0.055, -0.09)], Observatory.rib(1.88, -1.32, 1.32, 14), caps: false, cage, .rotY(Float(i) * .pi / 4)) }
        b.lathe([Vec2(1.80, -0.15), Vec2(2.0, -0.15), Vec2(2.0, -0.15), Vec2(2.0, 0.15), Vec2(2.0, 0.15), Vec2(1.80, 0.15), Vec2(1.80, 0.15), Vec2(1.80, -0.15)], segments: 48, patina); for i in 0..<16 { b.rivet(0.06, cage, .rotY((Float(i) + 0.5) / 16 * 2 * .pi) * .translation(Vec3(0, 0, -2.0)) * .rotX(-.pi / 2)) }
        for s in [Float(-1), 1] { b.lathe([Vec2(0.62, 1.70), Vec2(0.62, 1.86), Vec2(0.62, 1.86), Vec2(0.40, 1.98), Vec2(0.18, 2.06), Vec2(0.14, 2.5), Vec2(0.24, 2.56), Vec2(0.20, 2.70), Vec2(0, 2.74)], segments: 18, patinaDark, s > 0 ? .identity : .rotX(.pi)) }
        for i in 0..<10 { let a = Float(i) / 10 * 2 * .pi, q = Vec3(cos(a) * 1.99, -0.13, sin(a) * 1.99); b.icicles(q, q * 1.0 + Vec3(-sin(a) * 0.5, 0, cos(a) * 0.5), count: 3, length: 0.1...0.6, seed: Int32(i)) }
        return b
    }
    /// Arm that carries a world: 9 m to -Z from a collar around the column; the socket at its end takes a planet scaled as you like.
    static func orreryArm() -> MeshBuilder {
        var b = MeshBuilder()
        b.lathe([Vec2(0.78, -0.42), Vec2(1.02, -0.42), Vec2(1.02, -0.42), Vec2(1.02, 0.42), Vec2(1.02, 0.42), Vec2(0.78, 0.42), Vec2(0.78, 0.42), Vec2(0.78, -0.42)], segments: 28, patina); for y in [Float(-0.38), 0.38] { b.ring(1.02, 0.06, segments: 28, sides: 5, bronze, .translation(Vec3(0, y, 0))) }
        let f = (0...10).map { i -> T in let u = Float(i) / 10; return .translation(Vec3(0, 0.55 * sin(u * .pi), -0.95 - 7.75 * u)) * .rotX(0.22 * cos(u * .pi)) }
        b.bar(0.34, 0.12, at: Vec2(0, 0.24), f, bronze); b.bar(0.34, 0.12, at: Vec2(0, -0.24), f, bronze); b.bar(0.10, 0.40, chamfer: 0, f, patinaDark)
        for i in 1..<10 { b.box(Vec3(0.24, 0.44, 0.10), bevel: 0.02, patina, f[i]) }
        b.lathe([Vec2(0, -0.55), Vec2(0.20, -0.5), Vec2(0.42, -0.28), Vec2(0.46, 0.0), Vec2(0.46, 0.0), Vec2(0.40, 0.30), Vec2(0.28, 0.34), Vec2(0.28, 0.34), Vec2(0.24, 0.10), Vec2(0, 0.10)], segments: 20, bronze, .translation(Vec3(0, 0, -9)))
        b.puff(Vec3(0.42, 0.62, 0.55), 4, patinaDark, .translation(Vec3(0, -0.05, 1.45))); b.brace(Vec3(0, 0, 0.95), Vec3(0, 0, 1.3), 0.14, bronze)       // counterweight
        b.rime(from: 0, 0.8, above: 0.6); for i in 0..<10 { b.icicles(f[i].point(Vec3(0, -0.28, 0)), f[i + 1].point(Vec3(0, -0.28, 0)), count: 2, length: 0.12...0.8, seed: 31 + Int32(i)) }
        return b
    }
    /// Column of the sky clock: stone foot, a drum of three stacked gears, bronze shaft and the cup for the sun at y 11.
    static func orreryColumn() -> MeshBuilder {
        var b = MeshBuilder()
        b.lathe([Vec2(3.3, 0), Vec2(3.3, 0.28), Vec2(3.3, 0.28), Vec2(2.75, 0.28), Vec2(2.75, 0.28), Vec2(2.7, 0.62), Vec2(2.7, 0.62), Vec2(2.45, 0.62), Vec2(2.45, 0.62), Vec2(2.35, 1.05), Vec2(2.5, 1.22), Vec2(2.5, 1.32), Vec2(2.5, 1.32), Vec2(0, 1.32)], segments: 40, stone)
        for i in 0..<12 { let m = T.rotY(Float(i) / 12 * 2 * .pi); b.box(Vec3(0.34, 0.40, 0.10), bevel: 0.03, stoneDark, m * .translation(Vec3(0, 0.84, -2.44))); b.flatStar(0.12, bronze, m * .translation(Vec3(0, 0.84, -2.50)) * .rotX(-.pi / 2)) }
        let small = gearSmall().mesh, big = gearLarge().mesh
        b.add(big, .translation(Vec3(0, 1.95, 0)) * .scale(Vec3(0.62, 0.8, 0.62))); b.add(small, .translation(Vec3(0, 2.45, 0)) * .rotY(0.3) * .scale(Vec3(1.15, 1, 1.15))); b.add(small, .translation(Vec3(1.62, 2.42, 0.9)) * .scale(0.62)); b.cylinder(bottom: 0.12, top: 0.12, height: 1.1, segments: 10, steel, .translation(Vec3(1.62, 1.32, 0.9)))
        b.lathe([Vec2(0.95, 1.3), Vec2(0.95, 2.7), Vec2(0.78, 2.95), Vec2(0.72, 3.1), Vec2(0.72, 3.1), Vec2(0.70, 6.5), Vec2(0.70, 6.5), Vec2(0.82, 6.6), Vec2(0.82, 6.8), Vec2(0.62, 6.95), Vec2(0.58, 9.0), Vec2(0.58, 9.0), Vec2(0.74, 9.12), Vec2(0.74, 9.3), Vec2(0.46, 9.5), Vec2(0.34, 10.3), Vec2(0.62, 10.7), Vec2(0.70, 11.0), Vec2(0.70, 11.0), Vec2(0.52, 11.0), Vec2(0.30, 10.8), Vec2(0, 10.75)], segments: 24, patina)
        b.patches(from: 0, Rime.patinaDark, 0.25, scale: 0.9)
        for (y, r) in [(Float(3.15), Float(0.78)), (4.6, 0.76), (6.05, 0.76), (7.6, 0.66), (9.2, 0.78), (10.98, 0.66)] { b.ring(r, 0.07, segments: 28, sides: 6, bronze, .translation(Vec3(0, y, 0))) }
        for i in 0..<8 { let m = T.rotY(Float(i) / 8 * 2 * .pi); b.box(Vec3(0.09, 2.6, 0.07), bevel: 0.02, bronzeDark, m * .translation(Vec3(0, 4.8, -0.73))) }
        b.rime(from: 0, 0.85, above: 0.6); for i in 0..<12 { let a = Float(i) / 12 * 2 * .pi, q = Vec3(cos(a) * 0.80, 6.62, sin(a) * 0.80); b.icicles(q, q + Vec3(-sin(a), 0, cos(a)) * 0.35, count: 2, length: 0.1...0.7, seed: Int32(i) + 60) }
        b.occlude(0.5, strength: 0.5, shade: Rime.shade); return b
    }
}
