import Foundation
import simd

/// What the winter built round the observatory: runs for the sled, drifts, icicles, frost flowers, and the shed the sled lives in.
nonisolated extension MeshLibrary {
    private typealias T = simd_float4x4
    private static let bronze = Rime.bronze, bronzeDark = Rime.bronzeDark, steel = Rime.steel, snow = Paint(Rime.snow, .matte), oak = Paint(Rime.oak, .wood), oakDark = Paint(Rime.oakDark, .wood)

    // MARK: Runs

    /// Polished ice inside, packed snow outside. The ice is one smooth sheet, so the sled's reflections do not break.
    private static func run(_ inside: [Vec2], _ outside: [Vec2], lips: Int, _ frames: [T], wear: Float) -> MeshBuilder {
        var b = MeshBuilder(); var k = b.mark; let ice = Array(inside[lips..<(inside.count - lips)])
        b.sweep(ice, frames, closed: false, smooth: true, .init(Rime.iceDeep, .ice)); b.recomputeNormals(from: k)
        // White where runners have scraped, deep and clear between; snow creeping over the edges.
        let deep = inside.map(\.y).min() ?? 0, high = inside.map(\.y).max() ?? 1, n = ice.count - 1
        for i in k..<b.mark {                                                // the sweep lays down two corners per frame and edge
            let q = i - k, e = q / (frames.count * 2), side = q % 2, c = ice[min(e + side, n)], p = b.mesh.vertices[i].position.xyz, noise = Noise.fbm(p * 0.7 + 3)
            let up = (c.y - deep) / (high - deep), scrape = smoothstep01(0.5 + sin(c.x * 6.3 + noise * 2) * 0.8) * smoothstep01(1.2 - abs(c.x - wear) * 0.5) * 0.55, frost = smoothstep01((up - 0.55 + noise * 0.55) * 2.6)
            let tone = lerp(lerp(MeshBuilder.linear(Rime.iceDeep), MeshBuilder.linear(Rime.ice), scrape), MeshBuilder.linear(Rime.snow), frost); b.mesh.vertices[i].color = Vec4(tone, 0)
        }
        k = b.mark                                                           // berm: lips and flanks of packed snow, lumpy but straight at both ends
        let out = [inside[inside.count - 1 - lips]] + inside[(inside.count - lips)...] + outside + inside[..<lips] + [inside[lips]]
        var soft: [Vec2] = [out[0]]; for i in 1..<out.count { let a = out[i - 1], d = out[i] - a, m = max(Int(simd_length(d) / 0.9), 1); if a.y < 0.01, out[i].y < 0.01 { soft.append(out[i]); continue }; for j in 1...m { soft.append(a + d * (Float(j) / Float(m))) } }
        b.sweep(soft, frames, closed: false, smooth: true, snow)
        for i in k..<b.mark {
            let q = i - k, f = (q / 2) % frames.count, p = b.mesh.vertices[i].position.xyz, o = b.mesh.vertices[i].normal.xyz; if f == 0 || f == frames.count - 1 || p.y < 0.02 { continue }
            let c = soft[min(q / (frames.count * 2) + q % 2, soft.count - 1)]; if simd_distance(c, soft[0]) < 0.01 || simd_distance(c, soft[soft.count - 1]) < 0.01 { continue }
            let e = (Noise.fbm(p * 0.85) * 0.26 + 0.02) * min(simd_distance(c, out[0]), 1); b.mesh.vertices[i].position += Vec4(Vec3(o.x, abs(o.y) * 0.4, o.z) * e, 0)
        }
        b.recomputeNormals(from: k); b.blend(from: k, Rime.ice) { p, nn in smoothstep01(0.55 - nn.y + Noise.value(p) * 0.4) * 0.45 }; b.blend(from: k, Rime.slatePale) { p, nn in smoothstep01(0.7 - p.y) * (nn.y < 0.6 ? 0.45 : 0) }
        for (f, s) in [(frames[0], Float(1)), (frames[frames.count - 1], -1)] {      // cut ends show the layers
            var m = MeshData(); let nz = f.columns.2.xyz * s, foot = outside.map(\.x).min() ?? 0, wide = (outside.map(\.x).max() ?? 0) - foot
            let whole = outside.filter { $0.y > 0 && $0.x > 0 } + inside + outside.filter { $0.y > 0 && $0.x <= 0 }, rim = [Vec2(foot + wide, 0)] + whole + [Vec2(foot, 0)]
            for p in rim { for y in [p.y, 0] { m.vertices.append(MeshBuilder.vertex(f.point(Vec3(p.x, y, 0)), nz, .init(y == 0 ? Rime.slatePale : Rime.ice, .crystal))) } }
            for i in 0..<UInt32(rim.count - 1) { let a = i * 2; m.indices += s > 0 ? [a, a + 2, a + 1, a + 1, a + 2, a + 3] : [a, a + 1, a + 2, a + 1, a + 3, a + 2] }
            b.add(m)
        }
        return b
    }
    /// Half-pipe, 8 m along Z, 6.5 m between the lips, 2.75 m deep. Pieces join end to end.
    static func icePipe() -> MeshBuilder {
        var b = run(Observatory.pipeInside, Observatory.pipeOutside, lips: 2, Observatory.straight(8, 10), wear: 0)
        for (x, z, l) in [(Float(4.6), Float(1.8), Float(1.0)), (-4.7, -1.2, 0.8), (-4.5, 2.6, 0.6)] { spire(&b, Vec3(x, 1.2, z), l + 0.7, 0.24, lean: x > 0 ? -0.35 : 0.35) }
        return b
    }
    /// The same pipe turning left through 45 degrees at radius 12: enters at the pivot heading -Z. Mirror it (scale x -1) for a right turn.
    static func icePipeTurn() -> MeshBuilder { run(Observatory.pipeInside, Observatory.pipeOutside, lips: 2, Observatory.turn(12, .pi / 4, 14), wear: 1.6) }
    /// Banked left turn of 45 degrees at radius 14, 6.5 m wide, 2.6 m high on the outside.
    static func iceBank() -> MeshBuilder {
        var b = run(Observatory.bankInside, Observatory.bankOutside, lips: 1, Observatory.turn(14, .pi / 4, 14), wear: 1.0)
        let f = Observatory.turn(14, .pi / 4, 6)
        for i in 1..<6 { b.box(Vec3(0.13, 1.35, 0.13), bevel: 0.02, oakDark, f[i] * .translation(Vec3(3.98, 3.0, 0)) * .rotZ(-0.06)); b.box(Vec3(0.17, 0.07, 0.17), bevel: 0.015, snow, f[i] * .translation(Vec3(4.02, 3.70, 0)) * .rotZ(-0.06)); if i < 5 { b.brace((f[i] * .translation(Vec3(3.99, 3.35, 0))).columns.3.xyz, (f[i + 1] * .translation(Vec3(3.99, 3.28 + 0.12 * Float(i % 2), 0))).columns.3.xyz, 0.09, oak) } }
        return b
    }
    /// Kicker: 5 m run, 4 m wide, throws the sled off at 1.5 m.
    static func iceKicker() -> MeshBuilder {
        var b = MeshBuilder(); let top = Array(Observatory.kickerSide.dropFirst().dropLast(2)); var frames: [T] = []
        for i in 0..<top.count { let d = simd_normalize(top[min(i + 1, top.count - 1)] - top[max(i - 1, 0)]); frames.append(.translation(Vec3(0, top[i].y, top[i].x)) * .rotX(atan2(d.y, -d.x))) }
        let xs = (0...8).map { 1.95 - 3.9 * Float($0) / 8 }; var k = b.mark
        b.sweep(xs.map { Vec2($0, 0) }, frames, closed: false, smooth: true, .init(Rime.iceDeep, .ice))
        b.blend(from: k, Rime.ice) { p, _ in smoothstep01(0.4 + sin(p.x * 7) * 0.8) * 0.6 }; b.blend(from: k, Rime.snow) { p, _ in smoothstep01((abs(p.x) - 1.35 + Noise.fbm(p) * 0.5) * 3) }
        k = b.mark
        for s in [Float(-1), 1] {                                            // snow flanks
            var m = MeshData(); let n = top.count
            for (i, p) in top.enumerated() { for j in 0...3 { let v = Float(j) / 3, w = i == 0 ? 0.15 : 0.55 * (0.5 + 0.5 * p.y); m.vertices.append(MeshBuilder.vertex(Vec3(s * (1.95 + w * v + (j == 1 ? 0.1 : 0)), p.y * (1 - v * v), p.x), Vec3(s, 0.5, 0), snow)) } }
            for i in 0..<UInt32(n - 1) { for j in 0..<UInt32(3) { let a = i * 4 + j, c = a + 4; m.indices += s > 0 ? [a, a + 1, c, a + 1, c + 1, c] : [a, c, a + 1, a + 1, c, c + 1] } }
            b.add(m)
        }
        b.recomputeNormals(from: k); b.blend(from: k, Rime.ice) { p, _ in smoothstep01(0.5 + Noise.fbm(p * 1.4)) * 0.35 }
        for i in 0..<6 { let h = Noise.hash(Int32(i), 4, 14), x = -1.95 + 0.65 * (Float(i) + 0.5); b.box(Vec3(0.64, 0.46, 0.42), bevel: 0.05, .init(Rime.ice * (0.8 + 0.2 * h), .crystal), .translation(Vec3(x, 1.18, -2.18))); b.box(Vec3(0.64, 0.98, 0.42), bevel: 0.05, .init(Rime.iceDeep * (0.9 + 0.3 * h), .crystal), .translation(Vec3(x, 0.47, -2.20))) }
        for s in [Float(-1), 1] { b.box(Vec3(0.62, 1.35, 0.44), bevel: 0.08, .init(Rime.iceDeep, .crystal), .translation(Vec3(2.18 * s, 0.6, -2.16))) }
        b.icicles(Vec3(-1.9, 1.42, -2.42), Vec3(1.9, 1.42, -2.42), count: 14, length: 0.1...0.6, seed: 40)
        for s in [Float(-1), 1] { b.box(Vec3(0.09, 1.5, 0.09), bevel: 0.015, oakDark, .translation(Vec3(2.25 * s, 2.0, -2.1))); b.blade(0.5, [0.14, 0.12, 0.001], curl: 0.3, .init(Rime.wool, .fabric, sway: 0.4), .translation(Vec3(2.25 * s, 2.55, -2.1)) * .rotZ(-.pi / 2)) }
        return b
    }

    // MARK: Ice and snow

    private static func spire(_ b: inout MeshBuilder, _ p: Vec3, _ l: Float, _ r: Float, lean: Float = 0, turn: Float = 0) {
        var m = MeshBuilder(); m.lathe([Vec2(r * 0.85, -0.3), Vec2(r, l * 0.25), Vec2(r * 0.78, l * 0.72), Vec2(0, l)], segments: 6, .init(Rime.iceDeep, .crystal))
        m.warp(from: 0) { q in Vec3(q.x + 0.05 * l * Noise.value(q * 1.7 + p), q.y, q.z * 0.78) }; m.ramp(from: 0, Rime.iceDeep, Rime.snow, -l * 0.1, l * 1.05)
        b.add(MeshBuilder.faceted(m.mesh, jitter: 0.14), .translation(p) * .rotY(turn) * .rotZ(lean))
    }
    /// Splinters of ice pressed out of the ground, 3 m across, up to 4 m tall.
    static func iceSpires() -> MeshBuilder {
        var b = MeshBuilder()
        for i in 0..<12 { let h = Noise.hash(Int32(i), 2, 40), a = Float(i) * 2.4, r: Float = i == 0 ? 0 : 0.35 + 0.085 * Float(i), l: Float = i == 0 ? 4 : max(3.3 - r * 2.0, 0.5) + h * 0.8; spire(&b, Vec3(cos(a) * r, 0, sin(a) * r), l, 0.13 + 0.075 * l, lean: -(0.06 + r * 0.30), turn: -a) }
        b.puff(Vec3(1.7, 0.30, 1.6), 5, snow) { d in 1 + 0.2 * Noise.fbm(d * 2 + 7) }; return b
    }
    /// Low drift, 3.2 m wide, 0.6 m high.
    static func snowDrift() -> MeshBuilder { drift(Vec3(1.6, 0.6, 1.1), seed: 3) }
    /// Long wind-cut drift, 6 m along X, 1.3 m high with a curling crest to -Z: hides the ends of runs.
    static func snowBank() -> MeshBuilder {
        var b = drift(Vec3(3.0, 1.15, 1.5), seed: 11, n: 10)
        b.warp(from: 0) { p in let t = smoothstep01(p.y / 1.15); return Vec3(p.x, p.y, p.z - 0.62 * t * t * (1 - abs(p.x) / 3.4)) }
        b.mesh.vertices.indices.forEach { b.mesh.vertices[$0].color = Vec4(MeshBuilder.linear(Rime.snow), 0) }; b.blend(from: 0, Rime.ice) { p, n in smoothstep01(0.45 - n.y) * 0.7 }; b.blend(from: 0, Rime.slatePale) { p, _ in smoothstep01(0.5 + sin(p.y * 16 + p.x * 0.8) * 0.5) * 0.10 }; return b
    }
    private static func drift(_ r: Vec3, seed: Float, n: Int = 7) -> MeshBuilder {
        var b = MeshBuilder(); b.puff(r, n, snow, .translation(Vec3(0, -0.02, 0))) { d in 1 + 0.16 * Noise.fbm(d * 1.7 + seed) }
        b.mesh.indices = b.mesh.indices.chunked3 { t in t.contains { b.mesh.vertices[Int($0)].position.y > -0.16 } }      // nothing under the ground
        b.blend(from: 0, Rime.ice) { _, nn in smoothstep01(0.62 - nn.y) * 0.55 }; return b
    }
    /// A row of icicles, 3 m along X, hanging up to 1.6 m from y 0, on a lip of snow.
    static func icicleRow() -> MeshBuilder {
        var b = MeshBuilder(); b.softBox(Vec3(3.0, 0.22, 0.34), round: 0.10, cuts: 5, snow, .translation(Vec3(0, 0.02, 0))); b.warp(from: 0) { p in p + Vec3(0, 0.10 * Noise.fbm(p * 1.8), 0.08 * Noise.fbm(p * 1.4 + 4)) }; b.blend(from: 0, Rime.ice) { _, n in smoothstep01(0.2 - n.y) * 0.7 }
        for i in 0..<11 { let h = Noise.hash(Int32(i), 8, 21), l = 0.25 + 1.35 * h * h, x = -1.35 + 0.27 * Float(i); b.limb([Vec3(x, 0.02, 0), Vec3(x + 0.02, -l * 0.35, 0.01), Vec3(x + 0.03 * h, -l * 0.7, 0), Vec3(x, -l, 0)], [0.045 + 0.055 * l, 0.03 + 0.04 * l, 0.02 + 0.015 * l, 0.004], steps: 6, segments: 7, .init(lerp(Rime.iceDeep, Rime.ice, 0.5 + 0.5 * h), .crystal)) }
        b.icicles(Vec3(-1.4, -0.03, -0.10), Vec3(1.4, -0.03, -0.10), count: 13, length: 0.10...0.45, seed: 3); b.icicles(Vec3(-1.4, -0.03, 0.10), Vec3(1.4, -0.03, 0.10), count: 13, length: 0.10...0.45, seed: 5); return b
    }
    private static func flower(_ b: inout MeshBuilder, _ p: Vec3, _ s: Float, seed: Int32) {
        let petal = Paint(Rime.ice, .crystal), t = T.translation(p) * .rotY(Float(seed) * 1.3) * .rotX(0.16 * Float(seed % 3) - 0.1) * .scale(s)
        b.spike(Vec3(0, -0.05, 0), Vec3(0.02, 0.30, 0), 0.020, segments: 5, .init(Rime.iceDeep, .crystal), t)
        for (n, tilt, l, y) in [(6, Float(1.12), Float(0.24), Float(0.24)), (5, 0.62, 0.17, 0.26)] { for i in 0..<n {
            let m = t * .translation(Vec3(0.018, y, 0)) * .rotY((Float(i) + (n == 5 ? 0.5 : 0)) / Float(n) * 2 * .pi) * .rotX(tilt)
            b.blade(l, [0.010, 0.050, 0.034, 0.001], curl: -0.5, fold: 0.5, petal, tip: Rime.snow, m); b.spike(Vec3(0.02, l * 0.45, 0), Vec3(0.085, l * 0.72, 0), 0.010, rings: 1, segments: 3, petal, tip: Rime.snow, m); b.spike(Vec3(-0.02, l * 0.45, 0), Vec3(-0.085, l * 0.72, 0), 0.010, rings: 1, segments: 3, petal, tip: Rime.snow, m)
        } }
        b.bead(0.026, .init(Rime.snow, .crystal, emissive: 0.12), t * .translation(Vec3(0.02, 0.30, 0)))
    }
    /// One frost flower, 0.45 m, grown from rime.
    static func frostFlower() -> MeshBuilder { var b = MeshBuilder(); flower(&b, .zero, 1.35, seed: 1); b.puff(Vec3(0.16, 0.035, 0.15), 2, snow); return b }
    /// A patch of them with frosted grass blades, 1.6 m across.
    static func frostPatch() -> MeshBuilder {
        var b = MeshBuilder(); b.puff(Vec3(0.80, 0.06, 0.72), 4, snow) { d in 1 + 0.25 * Noise.fbm(d * 2.4) }
        for i in 0..<6 { let a = Float(i) * 2.4 + 0.3, r = 0.16 + 0.085 * Float(i), h = Noise.hash(Int32(i), 1, 17); flower(&b, Vec3(cos(a) * r, 0.02, sin(a) * r), 0.75 + 0.6 * h, seed: Int32(i) + 2) }
        for i in 0..<22 { let a = Float(i) * 2.4, r = 0.10 + 0.030 * Float(i), h = Noise.hash(Int32(i), 9, 17); b.spike(Vec3(cos(a) * r, 0, sin(a) * r), Vec3(cos(a) * (r + 0.08), 0.12 + 0.20 * h, sin(a) * (r + 0.08)), 0.014, segments: 3, .init(Rime.iceDeep, .crystal), tip: Rime.snow) }
        return b
    }
    /// Way lamp of the sled runs, 2.7 m, lamp hanging to -Z. Flame at (0, 2.20, -0.52).
    static func frostLamp() -> MeshBuilder {
        var b = MeshBuilder()
        b.lathe([Vec2(0.30, 0), Vec2(0.30, 0.12), Vec2(0.30, 0.12), Vec2(0.17, 0.20), Vec2(0.13, 0.42), Vec2(0.15, 0.46), Vec2(0.15, 0.52), Vec2(0.075, 0.60)], segments: 14, .init(Rime.patinaDark, .matte))
        b.limb([Vec3(0, 0.5, 0), Vec3(0, 1.7, 0), Vec3(0, 2.45, -0.04), Vec3(0, 2.74, -0.28), Vec3(0, 2.68, -0.52)], [0.062, 0.05, 0.045, 0.04, 0.034], steps: 12, segments: 8, .init(Rime.patina, .matte)); for y in [Float(1.0), 1.9] { b.ring(0.065, 0.02, segments: 14, sides: 5, bronze, .translation(Vec3(0, y, 0))) }
        let c = T.translation(Vec3(0, 2.16, -0.52)); cage(&b, c, r: 0.15, height: 0.36, bars: 6, roof: 0.21, bronze); b.ring(0.045, 0.012, segments: 10, sides: 4, bronze, .translation(Vec3(0, 2.66, -0.52)) * .rotX(.pi / 2))
        b.rime(from: 0, 0.95, above: 0.4, scale: 4); b.puff(Vec3(0.20, 0.075, 0.20), 3, snow, .translation(Vec3(0, 2.60, -0.52))); b.puff(Vec3(0.52, 0.16, 0.48), 4, snow, .translation(Vec3(0.05, 0, 0.05))); b.icicles(Vec3(-0.17, 2.51, -0.70), Vec3(0.17, 2.51, -0.70), count: 5, length: 0.05...0.22, seed: 3); return b
    }
    /// Lantern cage: floor plate at y 0, bars, roof cone. No glass, so the flame inside stays bright.
    static func cage(_ b: inout MeshBuilder, _ t: simd_float4x4, r: Float, height h: Float, bars: Int, roof: Float, _ paint: MeshBuilder.Paint) {
        b.lathe([Vec2(0, -0.10 * r), Vec2(r * 1.12, -0.10 * r), Vec2(r * 1.12, 0.06 * r), Vec2(r * 0.9, 0.14 * r), Vec2(0, 0.14 * r)], segments: max(bars * 2, 12), paint, t)
        for i in 0..<bars { let a = (Float(i) + 0.5) / Float(bars) * 2 * .pi, d = Vec3(cos(a), 0, sin(a)); b.brace(d * r, d * r * 0.92 + Vec3(0, h, 0), r * 0.13, paint, t) }
        b.lathe([Vec2(r * 0.6, h - r * 0.05), Vec2(roof, h - r * 0.10), Vec2(roof, h), Vec2(roof, h), Vec2(roof * 0.52, h + roof * 0.42), Vec2(roof * 0.30, h + roof * 0.52), Vec2(roof * 0.30, h + roof * 0.52), Vec2(roof * 0.24, h + roof * 0.72), Vec2(0, h + roof * 0.78)], segments: max(bars * 2, 12), paint, t)
    }

    // MARK: Sled shed

    /// Open timber shed for the frost sled: 5.2 x 4 m, 4.2 m to the ridge, open to -Z. The floor in the middle is free for the sled; pivot = ground.
    static func sledShed() -> MeshBuilder {
        var b = MeshBuilder(); let w: Float = 2.45, d: Float = 1.9, eave: Float = 2.55, ridge: Float = 3.95
        for i in 0..<9 { let h = Noise.hash(Int32(i), 1, 33), k = b.mark; b.box(Vec3(0.555, 0.10, 3.9), bevel: 0.015, .init(Rime.oak * (0.75 + 0.3 * h), .wood), .translation(Vec3(-2.24 + 0.56 * Float(i), 0.01, 0))); b.blend(from: k, Rime.snow) { p, n in n.y > 0.5 ? smoothstep01(-p.z - 0.9 + Noise.fbm(p * 1.5)) * 0.9 : 0 } }
        for x in [-w, w] { for z in [-d, 0, d] { b.box(Vec3(0.24, eave + (z == 0 ? 0 : 0.05), 0.24), bevel: 0.03, oakDark, .translation(Vec3(x, eave / 2, z))); b.box(Vec3(0.42, 0.22, 0.42), bevel: 0.05, .init(Rime.slate, .stone), .translation(Vec3(x, 0.06, z))) }; b.box(Vec3(0.24, 0.24, 4.5), bevel: 0.03, oakDark, .translation(Vec3(x, eave + 0.08, 0))) }
        // Boarded sides and back, a few boards replaced, one missing.
        func boards(_ n: Int, _ at: (Int) -> (T, Float), skip: Int) { for i in 0..<n where i != skip { let h = Noise.hash(Int32(i), Int32(n), 35), (t, high) = at(i); b.box(Vec3(0.345, high - 0.05 * h, 0.055), bevel: 0, .init(lerp(Rime.oak, h > 0.8 ? Rime.slatePale : Rime.oakDark, h * 0.8) * 1.45, .wood), t * .rotZ((h - 0.5) * 0.02)) } }
        for x in [-w, w] { boards(10, { i in (.translation(Vec3(x + (x > 0 ? 0.09 : -0.09), 1.33, -1.62 + 0.36 * Float(i))) * .rotY(.pi / 2), 2.4) }, skip: x > 0 ? 3 : -1) }
        boards(13, { i in let x = -2.16 + 0.36 * Float(i), top = lerp(ridge, eave, abs(x) / w) - 0.12; return (.translation(Vec3(x, top / 2 + 0.06, d + 0.10)), top) }, skip: 4)
        for z in [-d - 0.02, d - 0.05] { b.box(Vec3(5.1, 0.24, 0.22), bevel: 0.03, oakDark, .translation(Vec3(0, eave + 0.08, z))); b.brace(Vec3(0, eave + 0.1, z), Vec3(0, ridge - 0.1, z), 0.18, oakDark); for s in [Float(-1), 1] { b.brace(Vec3(s * 2.65, eave + 0.02, z), Vec3(0, ridge - 0.02, z), 0.20, oakDark); b.brace(Vec3(s * w, 1.8, z), Vec3(s * 1.7, eave + 0.02, z), 0.13, oakDark) } }
        // Roof: overlapping shingles under old snow.
        let slope = atan2(ridge - eave, w), run: Float = 3.20
        for s in [Float(-1), 1] {
            let m = T.translation(Vec3(0, ridge + 0.10, 0)) * .rotZ(-s * slope) * .scale(Vec3(s, 1, 1))
            b.box(Vec3(run, 0.07, 4.9), bevel: 0.01, oakDark, m * .translation(Vec3(run / 2 - 0.05, 0.02, 0)))
            for r in 0..<6 { for c in 0..<8 { let h = Noise.hash(Int32(r * 9 + c), Int32(s), 36); if h > 0.95 { continue }; b.box(Vec3(0.66, 0.05, 0.60), bevel: 0, .init(lerp(Rime.oak, Rime.slate, 0.25 + 0.6 * h) * 0.9, .wood), m * .translation(Vec3(0.30 + 0.52 * Float(r), 0.085 + 0.012 * h, -2.14 + 0.61 * Float(c) + (r % 2 == 0 ? 0 : 0.10) - 0.05)) * .rotZ(0.055 + 0.02 * h)) } }
            let k = b.mark; b.softBox(Vec3(run * 0.86, 0.26, 4.7), round: 0.12, cuts: 4, snow, m * .translation(Vec3(run * 0.45, 0.22, 0)))
            b.warp(from: k) { p in p + Vec3(0, (Noise.fbm(p * 0.9 + s) - 0.25) * 0.26 * smoothstep01((2.6 - abs(p.x)) * 2 + 0.4), 0.18 * Noise.fbm(p * 0.8 + 5)) }; b.blend(from: k, Rime.ice) { _, n in smoothstep01(0.45 - n.y) * 0.6 }
            let e = m.point(Vec3(run - 0.08, 0, 0)); b.icicles(Vec3(e.x, e.y, -2.35), Vec3(e.x, e.y, 2.35), count: 13, length: 0.08...0.75, seed: s > 0 ? 51 : 52)
        }
        b.box(Vec3(0.24, 0.20, 5.0), bevel: 0.05, oakDark, .translation(Vec3(0, ridge + 0.14, 0)))
        // Who works here: spare runners on pegs, a workbench with a vice and a wax pot, rope, a broom, and a mug.
        for (i, y) in [Float(1.45), 1.95].enumerated() { b.limb([Vec3(-1.9 + 0.1 * Float(i), y, d - 0.12), Vec3(-0.6, y - 0.04, d - 0.12), Vec3(0.15, y, d - 0.12), Vec3(0.42, y + 0.24, d - 0.12)], [0.035], steps: 10, segments: 6, i == 0 ? steel : oak); for x in [Float(-1.5), -0.1] { b.brace(Vec3(x, y - 0.06, d + 0.05), Vec3(x, y - 0.06, d - 0.22), 0.05, oakDark) } }
        b.box(Vec3(0.78, 0.09, 2.3), bevel: 0.02, oak, .translation(Vec3(1.92, 0.88, 0.62))); for z in [Float(-0.36), 1.6] { b.box(Vec3(0.64, 0.84, 0.11), bevel: 0.02, oakDark, .translation(Vec3(1.92, 0.42, z))) }
        b.box(Vec3(0.16, 0.18, 0.13), bevel: 0.03, steel, .translation(Vec3(1.68, 1.01, -0.24))); b.box(Vec3(0.05, 0.18, 0.13), bevel: 0.02, steel, .translation(Vec3(1.53, 1.01, -0.24))); b.cylinder(bottom: 0.018, top: 0.018, height: 0.30, segments: 6, steel, .translation(Vec3(1.60, 0.98, -0.24)) * .rotZ(.pi / 2)); b.cylinder(bottom: 0.012, top: 0.012, height: 0.22, segments: 5, steel, .translation(Vec3(1.33, 0.88, -0.24)))
        b.lathe([Vec2(0, 0), Vec2(0.11, 0), Vec2(0.13, 0.17), Vec2(0.14, 0.18), Vec2(0.115, 0.17), Vec2(0.10, 0.11), Vec2(0, 0.11)], segments: 14, bronzeDark, .translation(Vec3(1.95, 0.925, 0.45))); b.lathe([Vec2(0, 0), Vec2(0.05, 0), Vec2(0.055, 0.12), Vec2(0.045, 0.12), Vec2(0, 0.03)], segments: 10, .init(Rime.linen, .matte), .translation(Vec3(2.08, 0.925, 0.95))); b.ring(0.035, 0.009, segments: 10, sides: 4, .init(Rime.linen, .matte), .translation(Vec3(2.02, 0.985, 0.95)) * .rotX(.pi / 2))
        for i in 0..<3 { b.ring(0.20 - 0.012 * Float(i), 0.028, segments: 18, sides: 5, .init(Rime.linen * 0.8, .fabric), .translation(Vec3(-w + 0.17 + 0.035 * Float(i), 1.52 - 0.02 * Float(i), 0.75)) * .rotZ(.pi / 2)) }; b.brace(Vec3(-w + 0.1, 1.72, 0.75), Vec3(-w + 0.34, 1.75, 0.75), 0.04, oakDark)
        b.brace(Vec3(-2.12, 0.42, -1.05), Vec3(-2.28, 1.75, -1.1), 0.035, oak); for i in 0..<9 { let a = Float(i) * 0.7; b.spike(Vec3(-2.11, 0.46, -1.05), Vec3(-2.08 + 0.12 * cos(a), 0.09, -1.05 + 0.12 * sin(a)), 0.03, rings: 1, segments: 4, .init(Rime.linen * 0.7, .fabric)) }
        b.cylinder(bottom: 0.25, top: 0.27, height: 0.55, segments: 14, oak, .translation(Vec3(-1.95, 0.05, 1.45))); for y in [Float(0.18), 0.46] { b.ring(0.268, 0.016, segments: 16, sides: 4, steel, .translation(Vec3(-1.95, y, 1.45))) }
        // Sign over the door: a sled runner and a star.
        b.softBox(Vec3(1.3, 0.42, 0.07), round: 0.03, oak, .translation(Vec3(0, 2.98, -d - 0.20))); b.limb([Vec3(-0.45, 2.90, -d - 0.25), Vec3(0.10, 2.88, -d - 0.25), Vec3(0.34, 2.95, -d - 0.25), Vec3(0.38, 3.08, -d - 0.25)], [0.022], steps: 8, segments: 5, bronze); b.flatStar(0.10, inner: 0.35, y: 0.045, bronze, .translation(Vec3(-0.28, 3.04, -d - 0.20)) * .rotX(-.pi / 2)); b.limb([Vec3(-0.36, 2.91, -d - 0.25), Vec3(0.24, 2.92, -d - 0.25)], [0.014], steps: 1, segments: 4, bronze)
        for (x, z, s) in [(Float(-2.75), Float(-1.2), Float(1)), (2.8, 0.7, 1.1), (-2.6, 1.6, 0.9), (0.9, 2.25, 1.2)] { b.puff(Vec3(0.55, 0.42, 1.0) * s, 4, snow, .translation(Vec3(x, 0, z)) * .rotY(abs(x) < 1 ? .pi / 2 : 0)) { d in 1 + 0.2 * Noise.fbm(d * 2 + x) } }
        b.occlude(0.45, strength: 0.6, shade: Rime.shade); return b
    }
}

nonisolated private extension Array where Element == UInt32 {
    /// Keeps the triangles for which `keep` holds.
    func chunked3(_ keep: (ArraySlice<UInt32>) -> Bool) -> [UInt32] { var out: [UInt32] = []; for i in stride(from: 0, to: count - 2, by: 3) where keep(self[i..<i + 3]) { out += self[i..<i + 3] }; return out }
}
