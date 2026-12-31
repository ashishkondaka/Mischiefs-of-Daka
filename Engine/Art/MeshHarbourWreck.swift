import Foundation
import simd

/// The stranded freighter, in pieces to climb through, and the ferry that still flies.
nonisolated extension MeshLibrary {
    private typealias T = simd_float4x4
    /// The freighter's hull: 18 m long, sunk one metre into the ground, hold floor at y 0.06, upper deck at y 2.7.
    static let wreckForm = HullForm(half: 9, beam: 3.2, height: 4.4)
    static let wreckHold: Float = 0.06, wreckDeckTop: Float = 2.7
    private static let wreckPaint = [Tar.pitch, Tar.pitch * 1.1, Tar.rust * 0.72, Tar.plank * 0.80, Tar.plank * 0.72, Tar.plank * 0.86, Tar.lime * 0.58, Tar.slate * 0.80, Tar.slate * 0.72]

    /// Inner half width of the hull at `u`, `y` metres above the ground.
    static func wreckWidth(_ u: Float, _ y: Float) -> Float {
        var lo: Float = 0, hi: Float = 1
        for _ in 0..<14 { let v = (lo + hi) / 2; if wreckForm.skin(u, v).y - 1 < y { lo = v } else { hi = v } }
        return max(wreckForm.skin(u, hi).x - 0.12, 0)
    }
    /// One third of the hull between `lo` and `hi`; `shift` brings its middle to z 0. `open` gives the planked spans of the upper deck for a plank (z, half width).
    private static func hold(_ lo: Float, _ hi: Float, shift: Float, seed: Int32, open: (Float, Float) -> [(Float, Float)], gap: @escaping (Float, Int, Float) -> Bool) -> MeshBuilder {
        var b = MeshBuilder(); let t = T.translation(Vec3(0, -1, shift))
        b.hull(half: 9, beam: 3.2, height: 4.4, strakes: 15, steps: 14, cut: lo...hi, torn: true, colors: wreckPaint, worn: true, t) { s, p, u in gap(s, p * 9 / 15, u + 0.012 * sin(Float(p) * 2.6)) }
        var u = lo + 0.05
        while u < hi - 0.02 { let g = Noise.hash(Int32(u * 100), seed, 2); if abs(u) < 0.93 { b.hullRib(wreckForm, u, to: 0.90 + 0.10 * g, 0.085, Tar.timber, t) }; u += 0.095 }
        let n = Int((hi - lo) * 9 / 0.42)
        for i in 0..<n {
            let z0 = -hi * 9 + (Float(i) + 0.5) * 0.42, h = Noise.hash(Int32(i), seed, 4), end = i == 0 || i == n - 1
            let f = wreckWidth(-z0 / 9, 0), w = wreckWidth(-z0 / 9, wreckDeckTop - 0.1)
            if f > 0.25, !(end && h > 0.5) { b.box(Vec3(f * 2, 0.10, 0.40), bevel: 0.015, .init(Tar.plank * (0.62 + 0.30 * h), .wood), .translation(Vec3(0, wreckHold - 0.05, z0 + shift))) }
            if w > 0.2, !(end && h < 0.6) { for (x0, x1) in open(z0 + shift, w) where x1 - x0 > 0.15 { b.box(Vec3(x1 - x0, 0.11, 0.40), bevel: 0.015, .init(Tar.plankPale * (0.72 + 0.32 * h), .wood), .translation(Vec3((x0 + x1) / 2, wreckDeckTop - 0.055, z0 + shift))) } }
            if i % 4 == 2, w > 0.3 { b.box(Vec3(w * 2, 0.20, 0.17), bevel: 0.02, Tar.timber, .translation(Vec3(0, wreckDeckTop - 0.22, z0 + shift + 0.1))) }
        }
        return b
    }
    /// Uneven break in the planking.
    private static func breach(_ s: Float, _ p: Int, _ u: Float, side: Float, _ strakes: ClosedRange<Int>, _ from: Float, _ to: Float) -> Bool {
        let j = 0.018 * (Noise.hash(Int32(p), Int32(side), 23) - 0.5) * 2; return s == side && strakes.contains(p) && u > from + j && u < to + j
    }
    static func wreckMiddle() -> MeshBuilder {
        var b = hold(-0.36, 0.36, shift: 0, seed: 3, open: { z, w in z > -1.5 && z < 0.9 ? [(-w, -0.7 + 0.25 * sin(z * 5))] : [(-w, w)] }) { s, p, u in breach(s, p, u, side: 1, 5...7, -0.13, 0.12) || breach(s, p, u, side: -1, 6...7, 0.10, 0.22) || breach(s, p, u, side: -1, 3...3, -0.30, -0.18) }
        b.crate(Vec3(1.1, 1.0, 1.1), Tar.plank, .trs(Vec3(0.55, wreckHold + 0.5, 0.2), yaw: 0.25)); b.barrel(Vec3(-1.6, wreckHold, 1.4), 0.36)
        b.strut(Vec3(1.2, 2.55, -1.3), Vec3(0.5, 1.7, -0.6), 0.12, Tar.timber); b.rope(Vec3(-0.6, 2.6, 0.1), Vec3(-0.5, 0.9, 0.2), 0.03)
        b.hangingLamp(Vec3(-1.2, 2.35, -1.2), 1.0)
        return b.weathered(0.7, ground: 0.4)
    }
    static func wreckStern() -> MeshBuilder {
        var b = hold(-1, -0.32, shift: -6, seed: 5, open: { _, w in [(-w, w)] }) { s, p, u in breach(s, p, u, side: -1, 5...6, -0.62, -0.50) }
        // Master's cabin, leaning, its flat roof a place to stand.
        let m = T.translation(Vec3(0, wreckDeckTop - 0.02, -0.2)) * .rotZ(0.02)
        b.boards(Vec3(3.0, 1.95, 2.7), Tar.teal * 0.95, seed: 61, m); b.deck(3.5, 3.2, thick: 0.13, Tar.slate, seed: 62, .translation(Vec3(0, wreckDeckTop + 2.06, -0.2)))
        b.door(0.95, 1.6, Tar.rust, pane: false, m * .translation(Vec3(-0.6, 0.02, -1.40))); b.window(Vec3(0.7, 1.15, -1.42), 0.8, 0.7, glow: 0.35, m); for s in [Float(-1), 1] { b.window(Vec3(0, 1.15, -1.57), 1.3, 0.7, glow: 0.25, m * .rotY(s * .pi / 2)) }
        for s in [Float(-1), 1] { for z in [Float(-1.7), 1.3] { b.strut(Vec3(1.65 * s, wreckDeckTop + 2.0, z), Vec3(1.65 * s, wreckDeckTop + 2.9, z), 0.10, Tar.timber) }; b.rope(Vec3(1.65 * s, wreckDeckTop + 2.8, -1.7), Vec3(1.65 * s, wreckDeckTop + 2.8, 1.3), sag: 0.25, 0.03) }
        b.box(Vec3(0.16, 3.6, 1.1), bevel: 0.04, .init(Tar.plank * 0.7, .wood), .translation(Vec3(0, 2.0, 3.55)) * .rotX(-0.05)); for y in [Float(1.2), 2.8] { b.box(Vec3(0.24, 0.12, 1.2), bevel: 0.02, Tar.irony, .translation(Vec3(0, y, 3.5))) }
        b.crate(Vec3(1.2, 1.0, 1.2), Tar.plankPale, .trs(Vec3(0.8, wreckHold + 0.5, -1.6), yaw: -0.3)); b.barrel(Vec3(-1.3, wreckHold, -0.6), 0.38)
        b.hangingLamp(Vec3(-1.5, wreckDeckTop + 1.75, -1.75), 1.0)
        return b.weathered(0.7, ground: 0.4)
    }
    static func wreckBow() -> MeshBuilder {
        var b = hold(0.32, 1, shift: 6, seed: 7, open: { z, w in z > 0.2 && z < 1.6 ? [(-w, Float(-0.55)), (Float(0.75), w)] : [(-w, w)] }) { s, p, u in breach(s, p, u, side: 1, 4...6, 0.50, 0.63) || breach(s, p, u, side: -1, 7...8, 0.42, 0.52) }
        b.limb([Vec3(0, 2.9, -0.6), Vec3(0, 3.9, -2.9), Vec3(0.05, 4.6, -4.7)], [0.20, 0.17, 0.13], steps: 4, segments: 9, Tar.timber)
        for i in 0..<5 { let a = Float(i) * 1.3; b.spike(Vec3(0.05 + 0.06 * cos(a), 4.6 + 0.06 * sin(a), -4.65), Vec3(0.05 + 0.11 * cos(a), 4.72 + 0.1 * sin(a), -5.0 - 0.12 * Float(i % 3)), 0.06, rings: 1, segments: 4, .init(Tar.plankPale, .wood)) }
        b.cylinder(bottom: 0.24, top: 0.22, height: 1.3, segments: 10, Tar.timber, .translation(Vec3(0, wreckDeckTop, 1.95))); b.ring(0.25, 0.05, segments: 14, sides: 5, Tar.line, .translation(Vec3(0, wreckDeckTop + 0.4, 1.95)))
        // Anchor hung at the shoulder, chain to the deck.
        let a = T.translation(Vec3(-2.35, 1.9, 0.6)) * .rotY(-1.25)
        b.limb([Vec3(0, -0.75, 0), Vec3(0, 0.55, 0)], [0.07], steps: 1, segments: 7, Tar.irony, a); b.limb([Vec3(-0.55, -0.35, 0), Vec3(-0.32, -0.72, 0), Vec3(0.32, -0.72, 0), Vec3(0.55, -0.35, 0)], [0.04, 0.08, 0.04], steps: 8, segments: 7, Tar.irony, a); b.limb([Vec3(0, 0.40, -0.40), Vec3(0, 0.40, 0.40)], [0.05], steps: 1, segments: 6, Tar.timber, a); b.ring(0.14, 0.03, segments: 12, sides: 5, Tar.irony, a * .translation(Vec3(0, 0.70, 0)) * .rotX(.pi / 2))
        for i in 0..<6 { b.ring(0.085, 0.022, segments: 9, sides: 4, Tar.irony, a * .translation(Vec3(0.05 * Float(i), 0.88 + 0.13 * Float(i), 0)) * .rotY(Float(i % 2) * .pi / 2) * .rotX(.pi / 2) * .scale(Vec3(0.75, 1, 1))) }
        return b.weathered(0.7, ground: 0.4)
    }
    /// Bare frames of a hull with a few strakes left: an arcade to run through along Z.
    static func wreckRibs() -> MeshBuilder {
        var b = MeshBuilder(); let t = T.translation(Vec3(0, -1, 0))
        b.hull(half: 9, beam: 3.2, height: 4.4, strakes: 9, steps: 16, cut: -0.42...0.42, torn: true, colors: wreckPaint, rail: false, worn: true, t) { s, p, u in !(p < 4 || Noise.hash(Int32(p), Int32(s), Int32((u + 1) * 5.5)) > 0.80) }
        for i in 0..<8 { let u = -0.385 + 0.11 * Float(i); for s in [Float(-1), 1] { let h = Noise.hash(Int32(i), Int32(s), 12); b.hullRib(wreckForm, u, sides: [s], to: 0.72 + 0.32 * h, 0.125, .init(Tar.beam * (0.95 + 0.35 * h), .wood), t) } }
        b.box(Vec3(0.55, 0.30, 7.3), bevel: 0.05, Tar.black, .translation(Vec3(0, -0.09, 0)))
        for i in 0..<15 { let h = Noise.hash(Int32(i), 7, 7); if h > 0.30 { b.box(Vec3(3.2 + h, 0.08, 0.40), bevel: 0.015, .init(Tar.plank * (0.60 + 0.35 * h), .wood), .translation(Vec3(0.4 * (h - 0.6), 0.02, -3.2 + 0.46 * Float(i))) * .rotY(0.06 * (h - 0.5))) } }
        for (z, w) in [(Float(-1.98), Float(2.6)), (1.98, 2.9)] { b.box(Vec3(w * 2 + 0.3, 0.2, 0.2), bevel: 0.03, Tar.timber, .translation(Vec3(0, 2.6, z)) * .rotZ(z > 0 ? 0.05 : -0.03)) }
        b.rope(Vec3(-2.4, 2.5, -1.98), Vec3(2.3, 2.7, 1.98), sag: 0.7, 0.035)
        return b.weathered(0.6, ground: 0.4)
    }
    /// Hoops of a fallen envelope with torn cloth, 7 m of vault along Z.
    static func wreckCanopy() -> MeshBuilder {
        var b = MeshBuilder()
        let hoops: [(z: Float, r: Float, lean: Float)] = [(-3.4, 3.7, 0.10), (-1.1, 4.15, -0.05), (1.2, 4.2, 0.04), (3.4, 3.85, -0.12)]
        func at(_ i: Int, _ a: Float, _ lift: Float = 0) -> Vec3 { let h = hoops[i], r = h.r + lift; return Vec3(cos(a) * r, sin(a) * r * 1.02 - 0.05, h.z + sin(a) * r * h.lean) }
        for i in 0..<4 { b.limb((0...18).map { at(i, -0.12 + (.pi + 0.24) * Float($0) / 18) }, [0.10], steps: 18, segments: 7, i % 2 == 0 ? Tar.timber : Tar.irony) }
        for k in 0..<9 { let a = 0.18 + (.pi - 0.36) * Float(k) / 8, stop = k == 3 ? 2 : k == 6 ? 1 : 3; b.limb((0...stop).map { at($0, a, 0.03) }, [0.055], steps: stop * 2, segments: 6, Tar.timber) }
        for i in 0..<3 { for k in 0..<8 {
            let h = Noise.hash(Int32(i), Int32(k), 33); if h < 0.20 { continue }
            let a0 = 0.18 + (.pi - 0.36) * Float(k) / 8, a1 = a0 + (.pi - 0.36) / 8, torn = h < 0.55, c = h > 0.88 ? Tar.ochre * 0.85 : h > 0.78 ? Tar.rust * 0.9 : Tar.sail * (0.62 + 0.3 * h)
            let p = at(i, a0, 0.10), q = at(i, a1, 0.10), r = at(i + 1, a1, 0.10), s = at(i + 1, a0, 0.10)
            if torn { b.cloth(p, q, lerp(q, r, 0.62) - Vec3(0, 0.35, 0), lerp(p, s, 0.45) - Vec3(0, 0.55, 0), belly: -0.10, sway: 0.35, cells: 4, color: { u in c * (0.9 + 0.12 * Noise.hash(Int32(u.x * 4), Int32(u.y * 4), 2)) }) } else { b.cloth(p, q, r, s, belly: -0.07, sway: 0.04, cells: 4, color: { u in c * (0.9 + 0.12 * Noise.hash(Int32(u.x * 4), Int32(u.y * 4), 2)) }) }
        } }
        for (x, z) in [(Float(-3.6), Float(-1.0)), (3.7, 1.6), (3.3, -3.0)] { b.puff(Vec3(0.55, 0.24, 0.65), 4, .init(Tar.sail * 0.7, .fabric), .translation(Vec3(x, 0.08, z))) { d in 1 + 0.18 * sin(d.x * 9 + d.z * 7) } }
        for i in 0..<3 { b.rope(at(i, 1.1), at(i + 1, 2.0), sag: 0.5, 0.025) }
        return b.weathered(0.7, ground: 0.4)
    }
    /// Piece of torn deck that can serve as a platform.
    static func wreckRaft() -> MeshBuilder {
        var b = MeshBuilder(); b.deck(3.7, 3.4, Tar.plankPale * 0.9, seed: 71, ragged: 0.75)
        for x in [Float(-1.2), 0, 1.2] { b.box(Vec3(0.2, 0.2, 3.3 + 0.3 * sin(x * 4)), bevel: 0.03, Tar.timber, .translation(Vec3(x, -0.22, 0.1 * x)) * .rotY(0.03 * x)) }
        for (x, z) in [(Float(-1.0), Float(-0.6)), (0.9, 0.7)] { b.puff(Vec3(0.75, 0.55, 0.75), 5, .init(x < 0 ? Tar.sail * 0.85 : Tar.ochre * 0.9, .fabric), .translation(Vec3(x, -0.80, z))) { d in 1 + 0.05 * cos(atan2(d.z, d.x) * 8) }; b.ring(0.74, 0.03, segments: 18, sides: 4, .init(Tar.pitch, .leather), .translation(Vec3(x, -0.78, z))) }
        b.rope(Vec3(-1.3, -0.1, 1.5), Vec3(-1.6, -1.6, 1.7), 0.03)
        return b.weathered(0.4)
    }
    /// Fallen mast along X with its yard, shrouds and what is left of the sail.
    static func wreckMast() -> MeshBuilder {
        var b = MeshBuilder()
        b.limb([Vec3(-4.4, 0.55, 0.1), Vec3(-0.5, 0.38, 0), Vec3(4.3, 0.22, -0.1)], [0.24, 0.21, 0.12], steps: 6, segments: 10, Tar.timber)
        for i in 0..<5 { let a = Float(i) * 1.27; b.spike(Vec3(-4.4, 0.55 + 0.12 * sin(a), 0.1 + 0.12 * cos(a)), Vec3(-4.85 - 0.1 * Float(i % 3), 0.58 + 0.2 * sin(a), 0.1 + 0.2 * cos(a)), 0.09, rings: 1, segments: 4, .init(Tar.plankPale, .wood)) }
        b.limb([Vec3(1.2, 0.25, -2.5), Vec3(1.5, 0.62, 0), Vec3(1.8, 0.85, 2.3)], [0.07, 0.11, 0.07], steps: 4, segments: 8, Tar.timber)
        b.lathe([Vec2(0.13, -0.08), Vec2(0.75, 0), Vec2(0.75, 0.10), Vec2(0.13, 0.12)], segments: 14, .init(Tar.plank * 0.8, .wood), .translation(Vec3(2.9, 0.30, -0.05)) * .rotZ(.pi / 2))
        let sail = b.mark; b.cloth(Vec3(1.22, 0.32, -2.4), Vec3(1.78, 0.92, 2.2), Vec3(-1.2, 0.10, 2.5), Vec3(-1.7, 0.10, -1.9), belly: 0.10, sway: 0.05, cells: 12, color: { patchwork($0, 4, 4, seed: 27) * 0.85 }); b.warp(from: sail) { p in p + Vec3(0, 0.20 * Noise.fbm(p * 1.3, octaves: 2) * smoothstep01((1.6 - p.x) / 1.5), 0) }
        for (z, x) in [(Float(-1.5), Float(-3.6)), (1.6, -3.2), (1.2, 0.6)] { b.rope(Vec3(2.9, 0.4, 0), Vec3(x, 0.03, z), sag: 0.12, 0.025) }
        for i in 0..<3 { b.ring(0.255, 0.04, segments: 14, sides: 5, Tar.irony, .translation(Vec3(-3.4 + 1.5 * Float(i), 0.50 - 0.05 * Float(i), 0.08 - 0.03 * Float(i))) * .rotZ(.pi / 2)) }
        return b.weathered(0.5, ground: 0.3)
    }
    /// Air screw of the freighter, half sunk, one blade snapped.
    static func wreckScrew() -> MeshBuilder {
        var b = MeshBuilder(); let m = T.translation(Vec3(0, 1.05, 0)) * .rotX(-0.28) * .rotZ(0.35)
        b.lathe([Vec2(0, -0.55), Vec2(0.26, -0.45), Vec2(0.40, -0.1), Vec2(0.40, 0.35), Vec2(0.16, 0.42), Vec2(0, 0.42)], segments: 16, Tar.brassy, m * .rotX(.pi / 2)); b.cylinder(bottom: 0.13, top: 0.13, height: 1.5, segments: 9, Tar.irony, m * .translation(Vec3(0, 0, 0.3)) * .rotX(.pi / 2))
        for k in 0..<4 {
            let l: Float = k == 1 ? 1.0 : 2.0, r = m * .rotZ(Float(k) * .pi / 2) * .translation(Vec3(0, 0.25, 0)) * .rotY(0.5)
            b.limb([Vec3(0, 0, 0), Vec3(0.05, l * 0.45, 0), Vec3(0, l, 0)], k == 1 ? [0.14, 0.34, 0.26] : [0.14, 0.36, 0.12], steps: 6, segments: 10, flat: 0.16, side: Vec3(1, 0, 0), .init(Tar.plank * 0.95, .wood), r)
            b.box(Vec3(0.34, 0.22, 0.12), bevel: 0.02, Tar.irony, r * .translation(Vec3(0, 0.18, 0)))
        }
        return b.weathered(0.4, ground: 0.5)
    }

    /// Ferry between two slim gasbags: flat deck at y 0, 3.4 x 9 m; nose to -Z.
    static func bagFerry() -> MeshBuilder {
        var b = MeshBuilder(); b.deck(3.4, 9, Tar.plank, seed: 81, ragged: 0.06)
        for s in [Float(-1), 1] {
            for (y, c) in [(Float(-0.20), Tar.teal), (-0.50, Tar.teal * 0.85), (-0.78, Tar.pitch * 1.1)] { b.box(Vec3(0.12, 0.30, 9.0 + y * 1.2), bevel: 0.02, .init(c, .wood), .translation(Vec3((1.70 + y * 0.25) * s, y, 0))) }
            b.gasbag(5.6, 1.25, gores: 12, bands: 9, fine: (3, 2), .translation(Vec3(1.75 * s, 4.55, 0))) { g, j in let h = Noise.hash(Int32(g), Int32(j), Int32(s) + 80); return h > 0.88 ? Tar.ochre * 0.9 : (j == 2 || j == 6) ? Tar.teal * 1.1 : Tar.sail * (0.68 + 0.32 * h) }
            for u in [Float(-0.55), 0, 0.5] { b.ring(MeshBuilder.bagRadius(u, 1.25) + 0.02, 0.045, segments: 26, sides: 5, .init(Tar.beam, .leather), .translation(Vec3(1.75 * s, 4.55, -u * 5.6)) * .rotX(.pi / 2)) }
            b.cloth(Vec3(1.75 * s, 4.6, 3.4), Vec3(1.75 * s, 4.6, 5.4), Vec3(1.75 * s, 6.4, 6.2), Vec3(1.75 * s, 6.3, 5.0), belly: 0.03, cells: 4, color: { q in Int(q.x * 4) % 2 == 0 ? Tar.rust : Tar.sail }); b.strut(Vec3(1.75 * s, 5.2, 4.5), Vec3(1.75 * s, 6.35, 5.05), 0.07, Tar.timber)
            for z in [Float(-3.1), 0, 3.1] { b.strut(Vec3(1.62 * s, -0.4, z), Vec3(1.62 * s, 3.45, z), 0.17, Tar.timber); b.strut(Vec3(1.62 * s, 2.5, z), Vec3(0.7 * s, 3.15, z), 0.11, Tar.timber) }
            for z in [Float(-1.55), 1.55] { b.rope(Vec3(1.62 * s, 0.92, z - 1.55), Vec3(1.62 * s, 0.92, z + 1.55), sag: 0.14, 0.035) }
            b.box(Vec3(0.45, 0.08, 2.4), bevel: 0.02, .init(Tar.plankPale, .wood), .translation(Vec3(1.28 * s, 0.48, 1.55))); for z in [Float(0.55), 2.55] { b.box(Vec3(0.38, 0.44, 0.09), bevel: 0.01, Tar.timber, .translation(Vec3(1.28 * s, 0.22, z))) }
        }
        for z in [Float(-3.1), 0, 3.1] { b.box(Vec3(4.2, 0.2, 0.2), bevel: 0.03, Tar.timber, .translation(Vec3(0, 3.35, z))); b.box(Vec3(3.4, 0.22, 0.2), bevel: 0.02, Tar.timber, .translation(Vec3(0, -0.24, z))) }
        for z in [Float(-4.35), 4.35] { b.box(Vec3(3.3, 0.6, 0.12), bevel: 0.02, .init(Tar.teal * 0.9, .wood), .translation(Vec3(0, -0.42, z))) }
        // Steering stand, screw under the stern, lamps fore and aft.
        b.box(Vec3(0.34, 0.85, 0.3), bevel: 0.03, Tar.timber, .translation(Vec3(0, 0.42, 3.55))); let wheel = T.translation(Vec3(0, 1.0, 3.30)) * .rotX(.pi / 2)
        b.ring(0.40, 0.032, segments: 20, sides: 5, .init(Tar.rust, .wood), wheel); for k in 0..<3 { let a = Float(k) / 3 * .pi, d = Vec3(cos(a), 0, sin(a)) * 0.52; b.strut(-d, d, 0.04, .init(Tar.plankPale, .wood), wheel) }; b.puff(Vec3(0.08, 0.06, 0.08), 2, Tar.brassy, wheel)
        b.lathe([Vec2(0, -0.4), Vec2(0.24, -0.25), Vec2(0.24, 0.35), Vec2(0, 0.5)], segments: 12, Tar.brassy, .translation(Vec3(0, -0.95, 3.9)) * .rotX(.pi / 2)); for k in 0..<4 { b.blade(0.95, [0.08, 0.20, 0.17, 0.05], .init(Tar.plankPale, .wood), .translation(Vec3(0, -0.95, 4.35)) * .rotZ(Float(k) * .pi / 2) * .rotY(0.5)) }
        for z in [Float(-3.1), 3.1] { b.hangingLamp(Vec3(0, 3.2, z), 1.1) }
        return b.weathered(0.6)
    }
}
