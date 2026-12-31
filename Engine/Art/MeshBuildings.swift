import Foundation
import simd

private typealias T = simd_float4x4

/// Village and ruin architecture. Fronts face -Z.
nonisolated extension MeshLibrary {
    // MARK: Details

    /// Round-topped outline, counter-clockwise seen from +Z, base centred on the origin.
    private static func archway(_ w: Float, _ h: Float, _ n: Int = 9) -> [Vec2] {
        let r = w * 0.5; return [Vec2(-r, 0), Vec2(r, 0)] + (0...n).map { let a = Float($0) / Float(n) * .pi; return Vec2(cos(a) * r, h - r + sin(a) * r) }
    }
    /// Plank door in a stone surround with strap hinges, a ring handle and a peephole. `t`: foot of the door, front -Z.
    private static func door(_ b: inout MeshBuilder, _ w: Float, _ h: Float, tone: Vec3, seed: Int, _ t: T) {
        let turn = t * .rotY(.pi), k = b.mark, r = w * 0.5
        b.slab(archway(w, h), depth: 0.10, bevel: 0.02, Paint(tone, .wood), turn)
        b.ramp(from: k, tone * 0.55, tone, t.position.y, t.position.y + h)
        for i in 1..<4 { let x = (Float(i) / 4 - 0.5) * w; b.box(Vec3(0.022, h - r * (1 - sqrt(max(1 - pow(x / r, 2), 0))) - 0.04, 0.03), bevel: 0.006, Paint(tone * 0.4, .wood), t * .translation(Vec3(x, (h - r * (1 - sqrt(max(1 - pow(x / r, 2), 0)))) * 0.5, -0.048))) }
        for y in [h * 0.24, h * 0.66] { b.limb([Vec3(-r * 0.92, y, -0.065), Vec3(r * 0.1, y, -0.07), Vec3(r * 0.45, y + 0.05, -0.065)], [0.035, 0.03, 0.012], steps: 3, segments: 5, Paint(Pal.iron, .metal), t) }
        b.ring(0.065, 0.016, segments: 10, sides: 5, Paint(Pal.brass, .metal), t * .translation(Vec3(r * 0.62, h * 0.44, -0.085)) * .rotX(.pi / 2))
        b.puff(Vec3(0.12, 0.12, 0.03), 3, Paint(Pal.glass, .glow, emissive: 1.4), t * .translation(Vec3(0, h * 0.78, -0.05)))
        b.ring(0.125, 0.028, segments: 12, sides: 5, Paint(Pal.brass, .metal), t * .translation(Vec3(0, h * 0.78, -0.06)) * .rotX(.pi / 2))
        let stones = 9
        for i in 0..<stones {                                                    // surround
            let u = (Float(i) + 0.5) / Float(stones), side = h - r, arc = .pi * (r + 0.09), total = side * 2 + arc, d = u * total
            let (p, a): (Vec2, Float) = d < side ? (Vec2(r + 0.09, d), 0) : d > side + arc ? (Vec2(-r - 0.09, total - d), .pi) : { let g = (d - side) / (r + 0.09); return (Vec2(cos(g), sin(g)) * (r + 0.09) + Vec2(0, h - r), g) }()
            block(&b, Vec3(0.21, total / Float(stones) * 0.93, 0.24), seed: seed + i, round: 0.045, fine: 0, t * .translation(Vec3(p.x, p.y, -0.02)) * .rotZ(a))
        }
    }
    /// Round glowing window with crossed glazing bars. `t`: centre, front -Z.
    private static func porthole(_ b: inout MeshBuilder, _ r: Float, _ t: T) {
        let k = b.mark
        b.puff(Vec3(r, r, 0.07), 3, Paint(Pal.glass, .glow, emissive: 1.5), t)
        let c = t.position
        b.blend(from: k, Pal.hex(0xFF9A3C)) { p, _ in smoothstep01(simd_distance(p, c) / r - 0.25) * 0.8 }
        b.ring(r * 1.04, r * 0.15, segments: 16, sides: 5, Paint(Pal.wood, .wood), t * .translation(Vec3(0, 0, -0.02)) * .rotX(.pi / 2))
        for q in [Float(0), .pi / 2] { b.box(Vec3(0.045, r * 2, 0.05), bevel: 0.012, Paint(Pal.wood, .wood), t * .translation(Vec3(0, 0, -0.075)) * .rotZ(q)) }
    }
    /// Curled stalk crowning a cap roof.
    private static func stem(_ b: inout MeshBuilder, _ s: Float, _ t: T) {
        let k = b.mark
        b.limb([Vec3(0, -0.12, 0), Vec3(0.02, 0.22, 0), Vec3(0.16, 0.46, 0), Vec3(0.36, 0.44, 0), Vec3(0.38, 0.28, 0), Vec3(0.28, 0.26, 0)].map { $0 * s }, [0.12 * s, 0.075 * s, 0.05 * s, 0.045 * s, 0.035 * s], steps: 13, segments: 7, Paint(Pal.wood, .wood), t)
        b.ramp(from: k, Pal.woodDark, Pal.wood, t.position.y, t.position.y + 0.4 * s)
        b.blade(0.55 * s, [0.04, 0.17, 0.13, 0].map { $0 * s }, curl: 0.8, Paint(Pal.leaf, .foliage, sway: 0.12), tip: Pal.leafLight, t * .translation(Vec3(0.02, 0.2, 0) * s) * .rotZ(1.15))
    }
    /// Ring of footing stones following `edge(angle)`.
    private static func footing(_ b: inout MeshBuilder, _ n: Int, height: Float, seed: Int, skip: (Float) -> Bool = { _ in false }, edge: (Float) -> Vec3) {
        for i in 0..<n {
            let a = Float(i) / Float(n) * 2 * .pi, d = .pi / Float(n), p = edge(a), q = edge(a + d) - edge(a - d)
            if skip(a) { continue }
            let h = height * (0.85 + 0.4 * Noise.hash(Int32(i), Int32(seed), 3))
            block(&b, Vec3(simd_length(q) * 0.98, h, 0.34), seed: seed + i, round: 0.07, moss: 0.7, fine: 0, .translation(p + Vec3(0, h * 0.5 - 0.12, 0)) * .rotY(atan2(-q.z, q.x)))
        }
    }

    // MARK: Homes

    static func cottage() -> MeshBuilder {
        var b = MeshBuilder()
        // Plump plaster walls.
        var k = b.mark
        b.softBox(Vec3(4.0, 3.0, 3.5), round: 0.75, cuts: 4, Paint(Pal.plaster), .translation(Vec3(0, 1.35, 0)))
        b.warp(from: k) { p in let m = 1 + 0.045 * sin(clamp(p.y / 2.7, 0, 1) * .pi) - 0.03 * p.y / 2.7 + 0.012 * Noise.value(p * 1.3); return Vec3(p.x * m, p.y, p.z * m) }
        b.ramp(from: k, Pal.hex(0xD9AE84), Pal.hex(0xFFF0CF), 0, 2.3)
        b.mottle(from: k, 0.09, frequency: 1.1)
        footing(&b, 16, height: 0.46, seed: 40, skip: { abs(wrapAngle($0 - 1.5 * .pi)) < 0.25 }) { a in
            let c = cos(a), s = sin(a), f = powf(powf(abs(c), 4) + powf(abs(s), 4), -0.25); return Vec3(c * f * 1.98, 0, s * f * 1.74)
        }
        // Timber frame.
        for (x, z) in [(Float(-1.72), Float(-1.50)), (1.72, -1.50), (-1.72, 1.50), (1.72, 1.50)] { let k = b.mark; b.limb([Vec3(x, 0.2, z), Vec3(x * 1.03, 1.3, z * 1.03), Vec3(x * 0.98, 2.6, z * 0.98)], [0.15, 0.13, 0.13], steps: 3, segments: 6, Paint(Pal.wood, .wood)); b.ramp(from: k, Pal.woodDark, Pal.wood, 0, 2.2) }
        for (z, y) in [(Float(-1.80), Float(2.32)), (1.80, 2.32)] { plank(&b, Vec3(3.4, 0.17, 0.12), seed: 5 + Int(z), fine: 0, .translation(Vec3(0, y, z))) }
        for s in [Float(-1), 1] { plank(&b, Vec3(0.12, 0.17, 2.8), seed: s > 0 ? 9 : 10, fine: 0, .translation(Vec3(s * 2.04, 2.32, 0))) }
        for (x, r) in [(Float(-0.75), Float(0.55)), (0.75, -0.55)] { plank(&b, Vec3(0.13, 1.75, 0.10), seed: 14 + Int(r * 4), fine: 0, .translation(Vec3(x, 1.38, 1.845)) * .rotZ(r)) }
        // Door, step and porch lamp.
        door(&b, 0.98, 1.78, tone: Pal.teal, seed: 70, .translation(Vec3(0.55, 0.02, -1.80)))
        block(&b, Vec3(1.35, 0.20, 0.62), seed: 91, round: 0.08, .translation(Vec3(0.55, -0.02, -2.12)))
        b.limb([Vec3(-0.42, 1.92, -1.72), Vec3(-0.42, 2.02, -2.02), Vec3(-0.42, 1.92, -2.14)], [0.03, 0.022], steps: 5, segments: 5, Paint(Pal.iron, .metal))
        lamp(&b, height: 0.36, emissive: 2.4, segments: 8, .translation(Vec3(-0.42, 1.72, -2.14)))
        // Windows with flower boxes.
        for (p, yaw, r) in [(Vec3(-1.08, 1.30, -1.83), Float(0), Float(0.36)), (Vec3(2.03, 1.42, 0.1), -.pi / 2, 0.40), (Vec3(-2.03, 1.42, -0.1), .pi / 2, 0.40), (Vec3(0, 1.45, 1.86), .pi, 0.36)] {
            let t = T.translation(p) * .rotY(yaw)
            porthole(&b, r, t)
            guard yaw != .pi else { continue }
            plank(&b, Vec3(0.95, 0.20, 0.26), seed: Int(r * 100), fine: 0, t * .translation(Vec3(0, -r - 0.22, -0.13)))
            for i in 0..<6 {
                let x = (Float(i) / 5 - 0.5) * 0.8, y = -r - 0.10 + 0.05 * Float(i % 2), z: Float = -0.16 + 0.05 * Float(i % 3 - 1)
                b.puff(Vec3(0.10, 0.08, 0.10), 1, Paint(i % 2 == 0 ? Pal.leaf : Pal.leafDark, .foliage), t * .translation(Vec3(x, y, z)))
                b.bead(0.062, long: 0.9, Paint([Pal.coral, Pal.hex(0xFFD6E4), Pal.amber][i % 3], .foliage), t * .translation(Vec3(x, y + 0.10, z - 0.03)))
            }
        }
        // Acorn-cap roof, slouching to one side.
        k = b.mark
        acornCap(&b, radius: 2.72, height: 2.55, rows: 5, count: 12, dark: Pal.hex(0x6E2A2A), mid: Pal.hex(0xC4563A), light: Pal.hex(0xF39A5E), .translation(Vec3(0, 2.42, 0)))
        func slouch(_ p: Vec3) -> Vec3 {
            let h = max(p.y - 2.42, 0) / 2.55, eave = p.y < 2.6 ? 0.07 * cos(atan2(p.z, p.x) * 4) : 0
            return Vec3(p.x * 1.05 + 0.55 * h * h * h, p.y + eave + 0.42 * h * h * h, p.z * 0.96 + 0.12 * h * h)
        }
        b.warp(from: k, slouch)
        b.blend(from: k, Pal.hex(0x8DB84C)) { p, n in 0.9 * smoothstep01((n.y - 0.25) * 2) * smoothstep01(Noise.value(p * 1.0 + 4) * 6 - 1.3) }
        stem(&b, 1.15, .translation(Vec3(0.53, 5.36, 0.12)) * .rotZ(-0.35))
        // Attic dormer eye in the roof front.
        b.lathe([Vec2(0, 0), Vec2(0.47, 0), Vec2(0.45, 1.55), Vec2(0.45, 1.55), Vec2(0, 1.55)], segments: 16, Paint(Pal.plaster), .translation(Vec3(0, 3.40, -1.20)) * .rotX(-.pi / 2))
        porthole(&b, 0.31, .translation(Vec3(0, 3.40, -2.76)))
        k = b.mark
        b.limb((0...8).map { let a = Float($0) / 8 * .pi * 1.3 - 0.15 * .pi; return Vec3(cos(a) * 0.52, 3.40 + sin(a) * 0.50, -2.62) }, [0.12, 0.20, 0.12], steps: 9, segments: 7, Paint(Pal.hex(0xC4563A), .wood))
        b.ramp(from: k, Pal.hex(0x8A3428), Pal.hex(0xF39A5E), 3.1, 4.05)
        // Crooked chimney.
        for i in 0..<5 { let y = 3.35 + Float(i) * 0.36; block(&b, Vec3(0.56 - 0.02 * Float(i), 0.37, 0.52), seed: 120 + i, round: 0.06, moss: i == 4 ? 0.5 : 0, fine: 0, .translation(Vec3(-1.35 - 0.05 * Float(i * i) * 0.35, y, 0.55)) * .rotY(0.2 * Float(i)) * .rotZ(0.03 * Float(i))) }
        b.lathe([Vec2(0, 0), Vec2(0.20, 0), Vec2(0.16, 0.12), Vec2(0.15, 0.30), Vec2(0.20, 0.36), Vec2(0.12, 0.38), Vec2(0.10, 0.2), Vec2(0, 0.18)], segments: 12, Paint(Pal.hex(0xC86A44), .stone), .translation(Vec3(-1.63, 4.95, 0.55)) * .rotZ(0.12))
        // Ivy on one corner.
        vine(&b, [Vec3(1.86, 0.1, -1.70), Vec3(1.93, 0.6, -1.66), Vec3(1.86, 1.1, -1.76), Vec3(1.98, 1.6, -1.64), Vec3(1.88, 2.1, -1.74), Vec3(1.94, 2.45, -1.62)], out: { _ in Vec3(0.6, 0, -0.8) }, leaf: 0.26, radius: 0.035, seed: 5)
        b.occlude(0.5, strength: 0.7, shade: Pal.hex(0x6A3F4A), ground: 0.5)
        return b
    }

    /// Rotor hub belongs at `windmillHub`.
    static func windmillTower() -> MeshBuilder {
        var b = MeshBuilder()
        b.lathe([Vec2(0, -0.1), Vec2(2.02, -0.1), Vec2(1.98, 0.6), Vec2(1.84, 1.6), Vec2(1.74, 2.6), Vec2(1.67, 3.6), Vec2(1.60, 4.6), Vec2(1.54, 5.6), Vec2(1.52, 6.4), Vec2(1.56, 7.1), Vec2(0, 7.2)], segments: 36, Paint(Pal.plaster))
        b.warp(from: 0) { p in p + Vec3(p.x, 0, p.z).unit * 0.035 * Noise.value(p * 1.2) }
        b.ramp(from: 0, Pal.hex(0xCFA27C), Pal.hex(0xFFF0CF), 0, 5)
        b.mottle(from: 0, 0.09, frequency: 0.9)
        footing(&b, 14, height: 0.62, seed: 200, skip: { abs(wrapAngle($0 - 1.5 * .pi)) < 0.3 }) { a in Vec3(cos(a), 0, sin(a)) * 1.98 }
        for (a, y) in [(Float(0.7), Float(2.4)), (2.6, 3.7), (3.9, 1.7), (5.7, 3.4), (1.6, 5.2), (0.1, 4.6)] {          // bare stones where plaster fell
            let r = lerp(1.95, 1.53, y / 6), d = Vec3(cos(a), 0, sin(a))
            block(&b, Vec3(0.46, 0.26, 0.16), seed: Int(y * 10), round: 0.05, fine: 0, .translation(d * (r - 0.03) + Vec3(0, y, 0)) * .rotY(-a - .pi / 2))
            block(&b, Vec3(0.34, 0.22, 0.16), seed: Int(y * 11), round: 0.05, fine: 0, .translation(Vec3(cos(a + 0.16), 0, sin(a + 0.16)) * (r - 0.02) + Vec3(0, y - 0.27, 0)) * .rotY(-a - 0.16 - .pi / 2))
        }
        for (y, r) in [(Float(3.05), Float(1.72)), (6.55, 1.55)] { let k = b.mark; b.ring(r, 0.10, segments: 32, sides: 6, Paint(Pal.wood, .wood), .translation(Vec3(0, y, 0))); b.mottle(from: k, 0.25, frequency: 1.5, seed: y) }
        door(&b, 1.05, 1.95, tone: Pal.hex(0xB5482F), seed: 240, .translation(Vec3(0, 0, -2.02)))
        block(&b, Vec3(1.5, 0.22, 0.6), seed: 260, round: 0.08, .translation(Vec3(0, -0.02, -2.32)))
        porthole(&b, 0.34, .translation(Vec3(0, 4.15, -1.66)) * .rotX(-0.06))
        porthole(&b, 0.30, .rotY(2.1) * .translation(Vec3(0, 3.9, -1.68)))
        porthole(&b, 0.30, .rotY(-2.1) * .translation(Vec3(0, 5.3, -1.58)))
        // Cap roof, tail beam and the axle that carries the sails.
        let k = b.mark
        acornCap(&b, radius: 1.98, height: 2.1, rows: 5, count: 10, dark: Pal.hex(0x1F4A5A), mid: Pal.hex(0x2F8A90), light: Pal.hex(0x7CCBB4), .translation(Vec3(0, 7.05, 0)))
        b.warp(from: k) { p in let h = max(p.y - 7.05, 0) / 2.1; return p + Vec3(0, 0.30 * h * h * h, 0.40 * h * h * h) }
        stem(&b, 0.9, .translation(Vec3(0, 9.40, 0.40)) * .rotY(-.pi / 2) * .rotZ(-0.2))
        let hub = windmillHub
        for (z, r) in [(hub.z + 1.18, Float(0.48)), (hub.z + 0.62, 0.34)] { let k = b.mark; b.limb([Vec3(0, hub.y, z + 0.5), Vec3(0, hub.y, z)], [r, r], steps: 1, segments: 14, Paint(Pal.wood, .wood)); b.ramp(from: k, Pal.woodDark, Pal.woodLight, hub.y - r, hub.y + r) }
        b.ring(0.37, 0.05, segments: 16, sides: 6, Paint(Pal.brass, .metal), .translation(Vec3(0, hub.y, hub.z + 0.62)) * .rotX(.pi / 2))
        b.limb([Vec3(0, hub.y, 0), Vec3(0, hub.y, hub.z + 0.25)], [0.18], steps: 1, segments: 10, Paint(Pal.woodDark, .wood))
        vine(&b, (0...8).map { let u = Float($0) / 8, a: Float = 0.5 + 0.12 * sin(u * 9); return Vec3(cos(a), 0, sin(a)) * lerp(2.02, 1.60, u) + Vec3(0, 0.1 + u * 4.2, 0) }, out: { Vec3($0.x, 0, $0.z) }, leaf: 0.34, radius: 0.045, seed: 8)
        b.occlude(0.6, strength: 0.65, shade: Pal.hex(0x6A3F4A), ground: 0.7)
        return b
    }

    // MARK: Village dressing

    /// 2 m long along X; sections placed 2 m apart join into one rail.
    static func fenceSection() -> MeshBuilder {
        var b = MeshBuilder()
        for (i, x) in [Float(-0.5), 0.5].enumerated() {
            let h: Float = i == 0 ? 1.02 : 0.95, k = b.mark
            b.limb([Vec3(x, -0.15, 0), Vec3(x + 0.02, h * 0.5, 0.01), Vec3(x - 0.01, h, 0)], [0.085, 0.075, 0.07], steps: 3, segments: 8, Paint(Pal.wood, .wood))
            b.ramp(from: k, Pal.woodDark, Pal.woodLight, 0, h)
            for y in [Float(0.40), 0.74] { b.ring(0.105, 0.022, segments: 9, sides: 5, Paint(Pal.rope, .fabric), .translation(Vec3(x, y, -0.035)) * .rotX(0.35)) }
        }
        for (i, y) in [Float(0.40), 0.74].enumerated() {
            let k = b.mark, bow: Float = i == 0 ? -0.035 : 0.03
            b.limb([Vec3(-1.03, y, -0.09), Vec3(0, y + bow, -0.085), Vec3(1.03, y, -0.09)], [0.052, 0.062, 0.052], steps: 4, segments: 7, Paint(Pal.wood, .wood))
            b.mottle(from: k, 0.25, frequency: 2.3, seed: Float(i))
        }
        b.occlude(0.12, strength: 0.6, ground: 0.18)
        return b
    }
    /// Two bent poles 5 m apart with a swag of paper lanterns between them, along X.
    static func lanternString() -> MeshBuilder {
        var b = MeshBuilder()
        for s in [Float(-1), 1] {
            let k = b.mark
            b.limb([Vec3(s * 2.5, -0.2, 0), Vec3(s * 2.62, 1.5, 0), Vec3(s * 2.5, 2.9, 0), Vec3(s * 2.24, 3.12, 0)], [0.085, 0.065, 0.05, 0.035], steps: 8, segments: 8, Paint(Pal.wood, .wood))
            b.ramp(from: k, Pal.woodDark, Pal.woodLight, 0, 2.8)
            b.puff(Vec3(0.07, 0.07, 0.07), 2, Paint(Pal.brass, .metal), .translation(Vec3(s * 2.22, 3.12, 0)))
            for y in [Float(0.9), 0.98, 1.06] { b.ring(0.085, 0.022, segments: 9, sides: 5, Paint(Pal.coral, .fabric), .translation(Vec3(s * 2.59, y, 0))) }
        }
        func rope(_ u: Float) -> Vec3 { Vec3(lerp(-2.24, 2.24, u), 3.08 - 0.62 * 4 * u * (1 - u), 0.03 * sin(u * 9)) }
        b.limb((0...12).map { rope(Float($0) / 12) }, [0.016], steps: 12, segments: 5, Paint(Pal.rope, .fabric, sway: 0.05))
        for (i, tone) in [Pal.hex(0xD9774F), Pal.hex(0xF2CE8C), Pal.hex(0x8FB3A2), Pal.hex(0xE8B06A), Pal.hex(0xF5DFB0), Pal.hex(0xC98A72)].enumerated() {
            let p = rope((Float(i) + 0.7) / 6.4), round = i % 2 == 0, h: Float = round ? 0.17 : 0.23, r: Float = round ? 0.19 : 0.14, t = T.translation(p - Vec3(0, h + 0.10, 0))
            let k = b.mark
            b.lathe([Vec2(0, -h), Vec2(r * 0.5, -h), Vec2(r * 0.9, -h * 0.55), Vec2(r, 0), Vec2(r * 0.9, h * 0.55), Vec2(r * 0.5, h), Vec2(0, h)], segments: 14, Paint(tone, .fabric, emissive: 0.8, sway: 0.10), t)
            b.warp(from: k) { q in let a = atan2(q.z - p.z, q.x - p.x), m = 1 + 0.05 * cos(a * 7); return Vec3(p.x + (q.x - p.x) * m, q.y, p.z + (q.z - p.z) * m) }
            b.blend(from: k, tone * 0.6) { q, _ in abs(q.y - (p.y - h - 0.10)) > h * 0.8 ? 0.8 : 0 }
            for y in [-h, h] { b.lathe([Vec2(0, -0.025), Vec2(r * 0.55, -0.025), Vec2(r * 0.55, 0.025), Vec2(0, 0.025)], segments: 10, Paint(Pal.woodDark, .wood, sway: 0.10), t * .translation(Vec3(0, y, 0))) }
            b.limb([p, p - Vec3(0, 0.11, 0)], [0.010], steps: 1, segments: 4, Paint(Pal.rope, .fabric, sway: 0.08))
            b.bead(0.03, long: 3, Paint(Pal.coral, .fabric, sway: 0.14), t * .translation(Vec3(0, -h - 0.10, 0)))
        }
        return b
    }

    // MARK: Boat-roofed village

    /// An upturned clinker hull: gunwales on low walls, keel as the ridge, square stern at -Z, pointed bow at +Z.
    private struct Hull {
        var length: Float, beam: Float, wall: Float, top: Float
        func half(_ s: Float) -> Float { beam * (s < 0.4 ? lerp(0.84, 1, smoothstep01(s / 0.4)) : powf(max(cos((s - 0.4) / 0.6 * .pi / 2), 0), 0.72)) + 0.03 }
        func eave(_ s: Float) -> Float { wall * (1 - 0.16 * (2 * s - 1) * (2 * s - 1) - 0.42 * powf(max(s - 0.55, 0) / 0.45, 2)) }
        func ridge(_ s: Float) -> Float { let k = max(s - 0.62, 0) / 0.38; return eave(s) + 0.1 + (top - eave(s) - 0.1) * (1 - k * k * 0.95).squareRoot() * (1 + 0.05 * powf(1 - s, 3)) }
        /// `u` runs from one gunwale (0) over the keel (0.5) to the other (1).
        func point(_ s: Float, _ u: Float) -> Vec3 {
            let a = min(u, 1 - u) * .pi, x = half(s) * powf(max(cos(a), 0), 0.74), y = eave(s) + (ridge(s) - eave(s)) * powf(max(sin(a), 0), 0.86)
            return Vec3(u < 0.5 ? x : -x, y, (s - 0.5) * length)
        }
        /// Stern cross-section, counter-clockwise seen from +Z, standing on the ground.
        func gable(_ s: Float, inset k: Float, floor: Float = 0) -> [Vec2] { [Vec2(-half(s) + k, floor), Vec2(half(s) - k, floor)] + (0...12).map { let p = point(s, Float($0) / 12), m = Vec2(0, eave(s) + 0.3); return m + (Vec2(p.x, p.y) - m) * (1 - k / half(s)) } }
    }
    /// Lapped planking over any surface `point(along, girth)`; girth 0...1 has its high line at 0.5. Each strake keeps its own tone, butt joints break the runs.
    private static func strakes(_ b: inout MeshBuilder, stations n: Int, strakes m: Int, lap: Float = 0.055, from s0: Float = 0, to s1: Float = 1, tones: (Vec3, Vec3), accent: (Int, Vec3)? = nil, seed: Int32, _ point: (Float, Float) -> Vec3) {
        let e: Float = 0.004, mid = point(0.45, 0.5), lo = point(0.45, 0), hub = Vec3(0, (mid.y + lo.y) * 0.5, (mid.z + lo.z) * 0.5)
        func normal(_ s: Float, _ u: Float) -> Vec3 {
            let p = point(s, u), c = simd_cross(point(min(s + e, 1), u) - point(max(s - e, 0), u), point(s, min(u + e, 1)) - point(s, max(u - e, 0)))
            let q = c.length > 1e-9 ? c.unit : Vec3(p.x, 0.2, 0).unit, away = p - Vec3(hub.x, abs(mid.z - lo.z) > 0.3 ? p.y : hub.y, abs(mid.z - lo.z) > 0.3 ? hub.z : p.z); return simd_dot(q, away) < 0 ? -q : q
        }
        for side in [Float(-1), 1] { for k in 0..<m {
            let rows: [(v: Float, lift: Float, face: Bool)] = [(0, 0, true), (0.5, lap * 0.7, true), (1, lap, true), (1, lap, false), (1, -0.02, false)]
            let base = UInt32(b.mark), shift = Noise.hash(Int32(k), seed, side > 0 ? 3 : 8)
            for i in 0...n {
                let s = lerp(s0, s1, Float(i) / Float(n)), board = Int32(floor(s * 2.3 + shift * 2)), h = Noise.hash(Int32(k) * 2 + (side > 0 ? 1 : 0), board, seed)
                let tone = accent?.0 == k ? accent!.1 * lerp(0.8, 1.08, h) : lerp(tones.0, tones.1, h)
                for r in rows {
                    let g = (Float(k) + r.v) / Float(m), u = 0.5 + side * g * 0.5, nn = normal(s, clamp(u, 0.003, 0.997)), p = point(s, u) + nn * r.lift
                    let down = (point(s, clamp(u + side * 0.01, 0, 1)) - point(s, clamp(u - side * 0.01, 0, 1))).unit
                    b.mesh.vertices.append(MeshBuilder.vertex(p, r.face ? (nn + down * (r.v - 0.5) * 0.35).unit : down, Paint(tone * (r.face ? 0.86 + 0.16 * r.v : 0.42), .wood)))
                }
            }
            for i in 0..<UInt32(n) { for r in [UInt32(0), 1, 3] {
                let a = base + i * 5 + r, c = a + 5, p = [a, c, c + 1].map { b.mesh.vertices[Int($0)].position.xyz }, f = simd_cross(p[1] - p[0], p[2] - p[0])
                b.mesh.indices += simd_dot(f, b.mesh.vertices[Int(a)].normal.xyz + b.mesh.vertices[Int(c + 1)].normal.xyz) > 0 ? [a, c, c + 1, a, c + 1, a + 1] : [a, c + 1, c, a, a + 1, c + 1]
            } }
        } }
    }
    /// Boards filling a gable; `outline` counter-clockwise seen from +Z, front towards -Z.
    private static func boards(_ b: inout MeshBuilder, _ outline: [Vec2], z: Float, tones: (Vec3, Vec3), seed: Int32) {
        let k = b.mark
        b.slab(outline, depth: 0.12, bevel: 0.01, Paint(tones.0, .wood), .translation(Vec3(0, 0, z)))
        let x0 = outline.map(\.x).min() ?? 0, x1 = outline.map(\.x).max() ?? 1, n = max(Int((x1 - x0) / 0.30), 3)
        func top(_ x: Float) -> Float { var y: Float = 0; for i in outline.indices { let p = outline[i], q = outline[(i + 1) % outline.count]; if (p.x - x) * (q.x - x) <= 0, abs(p.x - q.x) > 1e-4 { y = max(y, lerp(p.y, q.y, (x - p.x) / (q.x - p.x))) } }; return y }
        for i in 0..<n {
            let w = (x1 - x0) / Float(n), x = x0 + (Float(i) + 0.5) * w, h = min(top(x - w * 0.4), top(x + w * 0.4)), g = Noise.hash(Int32(i), seed, 4); guard h > 0.3 else { continue }
            b.box(Vec3(w * 0.93, h, 0.07), bevel: 0.018, Paint(lerp(tones.0, tones.1, g), .wood), .translation(Vec3(x, h * 0.5, z - 0.08 - 0.02 * g)))
        }
        b.ramp(from: k, tones.0 * 0.62, tones.0, -0.1, 0.5); b.mottle(from: k, 0.16, frequency: 1.6, seed: Float(seed))
        for i in k..<b.mark where b.mesh.vertices[i].position.y > 0.5 { let v = b.mesh.vertices[i], x = v.position.x, g = Noise.hash(Int32(((x - x0) / (x1 - x0) * Float(n)).rounded(.down)), seed, 9); b.mesh.vertices[i].color *= Vec4(Vec3(repeating: 0.82 + 0.30 * g), 1) }
    }
    /// Keel beam that sweeps out over the gable in a curl with a lamp hanging from it.
    private static func keel(_ b: inout MeshBuilder, _ h: Hull, tone: Vec3, reach: Float, curl: Float, lampSize: Float = 0.52) {
        let k = b.mark, y = h.ridge(0), z = -h.length * 0.5
        let ridge = stride(from: Float(0.98), through: 0.06, by: -0.115).map { h.point($0, 0.5) + Vec3(0, 0.05, 0) }
        b.limb(ridge + [Vec3(0, y + 0.06, z - 0.05), Vec3(0, y + 0.18, z - reach * 0.55), Vec3(0, y + 0.18 + curl * 0.45, z - reach), Vec3(0, y + 0.10 + curl, z - reach * 0.86), Vec3(0, y + curl * 0.86, z - reach * 0.55), Vec3(0, y + curl * 0.60, z - reach * 0.60)], [0.06, 0.12, 0.13, 0.13, 0.13, 0.13, 0.12, 0.11, 0.08, 0.05], steps: 34, segments: 7, Paint(tone, .wood))
        b.mottle(from: k, 0.2, frequency: 1.4)
        let hook = Vec3(0, y + 0.10, z - reach * 0.62)
        b.limb([hook, hook - Vec3(0, 0.34, 0)], [0.013], steps: 1, segments: 4, Paint(Pal.iron, .metal))
        lamp(&b, height: lampSize, emissive: 2.6, .translation(hook - Vec3(0, 0.34 + lampSize * 0.5, 0)))
    }
    /// Cob wall under the eaves with a stone foot, following the plan of the hull.
    private static func underwall(_ b: inout MeshBuilder, _ h: Hull, inset: Float, tone: Vec3, seed: Int) {
        let n = 14
        for side in [Float(-1), 1] {
            let base = UInt32(b.mark)
            for i in 0...n {
                let s = lerp(0.05, 0.985, Float(i) / Float(n)), x = max(h.half(s) - inset, 0.02) * side, z = (s - 0.5) * h.length - (s > 0.8 ? (s - 0.8) * inset * 4 : 0), t = max(h.half(s - 0.02) - h.half(s + 0.015), 0) / (0.035 * h.length)
                for (j, y) in [-0.25, 0.25, 0.8, h.eave(s) + 0.22].enumerated() {
                    let g = Vec3(side, 0, t).unit, p = Vec3(x, y, z) + g * (0.05 * Noise.value(Vec3(x, y, z) * 1.6) + (j == 0 ? 0.08 : 0))
                    b.mesh.vertices.append(MeshBuilder.vertex(p, g, Paint(lerp(tone * 0.58, tone, [0, 0.45, 0.9, 0.72][j]) * (0.94 + 0.10 * Noise.value(p * 1.1)))))
                }
            }
            for i in 0..<UInt32(n) { for j in 0..<UInt32(3) { let a = base + i * 4 + j, c = a + 4; b.mesh.indices += side > 0 ? [a, a + 1, c + 1, a, c + 1, c] : [a, c + 1, a + 1, a, c, c + 1] } }
            for i in 0..<9 {
                let s = 0.05 + Float(i) * 0.105, p = Vec3((h.half(s) - inset + 0.10) * side, 0, (s - 0.5) * h.length), q = Vec3((h.half(s + 0.05) - inset + 0.10) * side, 0, (s + 0.05 - 0.5) * h.length) - p
                block(&b, Vec3(h.length * 0.102, 0.42 * (0.8 + 0.5 * Noise.hash(Int32(i), Int32(seed), 2)), 0.30), seed: seed + i, round: 0.07, moss: 0.8, fine: 0, .translation(p + Vec3(0, 0.08, 0)) * .rotY(atan2(-q.z, q.x)))
            }
        }
    }
    private static func stovepipe(_ b: inout MeshBuilder, _ foot: Vec3, height h: Float, lean: Vec3) {
        b.limb([foot - Vec3(0, 0.3, 0), foot + Vec3(0, h * 0.45, 0) + lean * 0.4, foot + Vec3(0, h, 0) + lean], [0.105], steps: 6, segments: 9, Paint(Pal.iron * 0.72, .metal))
        for u in [Float(0.12), 0.62] { b.ring(0.125, 0.026, segments: 10, sides: 5, Paint(Pal.brassDark, .metal), .translation(foot + Vec3(0, h * u, 0) + lean * u)) }
        b.lathe([Vec2(0, 0.24), Vec2(0.10, 0.20), Vec2(0.25, 0.06), Vec2(0.26, 0.02), Vec2(0.0, 0.08)], segments: 12, Paint(Pal.iron * 0.6, .metal), .translation(foot + Vec3(0, h + 0.05, 0) + lean) * .rotX(0.12))
    }
    private static let small = Hull(length: 6.0, beam: 2.25, wall: 1.42, top: 3.75), great = Hull(length: 12.5, beam: 3.35, wall: 1.15, top: 5.6)

    /// Family home under an old fishing hull: `old` planks weathered or painted, `paint` for the sheer strake and the door.
    private static func hullHome(tones: (Vec3, Vec3), paint: Vec3, door tone: Vec3, seed: Int, window: Bool) -> MeshBuilder {
        var b = MeshBuilder(); let h = small, z = -h.length * 0.5
        underwall(&b, h, inset: 0.34, tone: Pal.hex(0xE2CBA2), seed: seed)
        var k = b.mark
        strakes(&b, stations: 16, strakes: 8, tones: tones, accent: (6, paint), seed: Int32(seed)) { h.point($0, $1) }
        b.mottle(from: k, 0.20, frequency: 1.7, seed: Float(seed))
        b.blend(from: k, Pal.moss * 0.72) { p, n in smoothstep01(Noise.value(p * 0.8 + Float(seed)) * 2.2 + (n.y - 0.75) * 1.1 + max(p.z, 0) * 0.10) * 0.85 }
        k = b.mark                                                              // dark underside, seen from below the eaves
        strakes(&b, stations: 8, strakes: 2, lap: 0, tones: (Pal.woodDark * 0.45, Pal.woodDark * 0.55), seed: 1) { let p = h.point($0, $1); return Vec3(p.x * 0.965, p.y - 0.07, p.z) }
        for i in stride(from: 0, to: b.mesh.indices.count, by: 3) where Int(b.mesh.indices[i]) >= k { b.mesh.indices.swapAt(i + 1, i + 2) }
        for i in k..<b.mark { let n = b.mesh.vertices[i].normal; b.mesh.vertices[i].normal = Vec4(-n.xyz, n.w) }
        boards(&b, h.gable(0.06, inset: 0.12), z: z + 0.42, tones: (Pal.hex(0x8A6440), Pal.hex(0xB98D58)), seed: Int32(seed))
        k = b.mark                                                              // transom frame
        b.limb((0...14).map { h.point(0, Float($0) / 14) + Vec3(0, -0.02, -0.02) }, [0.085], steps: 14, segments: 6, flat: 1.4, Paint(paint * 0.85, .wood)); b.mottle(from: k, 0.25, frequency: 2)
        door(&b, 1.10, 2.02, tone: tone, seed: seed + 40, .translation(Vec3(0.30, 0, z + 0.28)))
        block(&b, Vec3(1.7, 0.22, 0.8), seed: seed + 60, round: 0.08, .translation(Vec3(0.30, -0.04, z - 0.10)))
        porthole(&b, 0.34, .translation(Vec3(-0.98, 1.36, z + 0.29))); porthole(&b, 0.24, .translation(Vec3(0, 2.86, z + 0.29)))
        for s in [Float(-1), 1] where window || s > 0 { let p = h.point(0.40, s > 0 ? 0.24 : 0.76); porthole(&b, 0.36, .translation(p + Vec3(s * 0.08, 0.02, 0)) * .rotY(-s * .pi / 2) * .rotX(0.72)) }
        keel(&b, h, tone: Pal.woodDark, reach: 1.15, curl: 0.85)
        stovepipe(&b, h.point(0.52, 0.60) + Vec3(0, 0, 0), height: 1.15, lean: Vec3(-0.12, 0, 0.08))
        vine(&b, (0...8).map { let u = Float($0) / 8; return h.point(0.06 + 0.10 * u + 0.03 * sin(u * 7), 0.02 + 0.30 * u) + Vec3(0.05, 0.03, 0) }, out: { Vec3($0.x, 0.8, -0.4) }, leaf: 0.24, radius: 0.03, seed: UInt64(seed))
        b.occlude(0.55, strength: 0.72, shade: Pal.hex(0x4A3A52), ground: 0.5)
        return b
    }
    static func hullHouse() -> MeshBuilder { hullHome(tones: (Pal.hex(0x6B5140), Pal.hex(0x9A7A58)), paint: Pal.hex(0xB98A34), door: Pal.hex(0x8E3F2E), seed: 71, window: true) }
    static func hullHouseTeal() -> MeshBuilder { hullHome(tones: (Pal.hex(0x3F6A6C), Pal.hex(0x76938A)), paint: Pal.hex(0xD8C9A6), door: Pal.hex(0xC48A32), seed: 133, window: false) }

    /// The village boathouse: a long ship set over an old dry slip, open at the stern, ribs and all.
    static func longBoat() -> MeshBuilder {
        var b = MeshBuilder(); let h = great, z = -h.length * 0.5
        var k = b.mark
        strakes(&b, stations: 26, strakes: 11, lap: 0.07, tones: (Pal.hex(0x5E4A42), Pal.hex(0x8D7560)), accent: (9, Pal.hex(0x9C4634)), seed: 21) { h.point($0, $1) }
        b.mottle(from: k, 0.22, frequency: 1.1, seed: 3)
        b.blend(from: k, Pal.moss * 0.70) { p, n in smoothstep01(Noise.value(p * 0.55 + 7) * 2.2 + (n.y - 0.7) * 1.0) * 0.9 }
        k = b.mark
        strakes(&b, stations: 20, strakes: 7, lap: 0.03, tones: (Pal.hex(0x5C4030), Pal.hex(0x7A5840)), seed: 5) { let p = h.point($0, $1); return Vec3(p.x * 0.96, p.y - 0.10, p.z) }
        for i in stride(from: 0, to: b.mesh.indices.count, by: 3) where Int(b.mesh.indices[i]) >= k { b.mesh.indices.swapAt(i + 1, i + 2) }
        for i in k..<b.mark { let n = b.mesh.vertices[i].normal; b.mesh.vertices[i].normal = Vec4(-n.xyz, n.w) }
        for i in 0...9 { let s = 0.012 + Float(i) * 0.098, k = b.mark; b.limb((0...14).map { let p = h.point(s, Float($0) / 14); return Vec3(p.x * 0.93, p.y - 0.18, p.z) }, [0.10], steps: 14, segments: 5, Paint(Pal.wood, .wood)); b.mottle(from: k, 0.3, frequency: 1.5, seed: Float(i)) }
        for s in [Float(0.16), 0.36, 0.56] { let y = h.eave(s) + 1.5, x = h.half(s) * 0.83; plank(&b, Vec3(x * 2, 0.20, 0.22), seed: Int(s * 100), .translation(Vec3(0, y, (s - 0.5) * h.length))); lamp(&b, height: 0.5, emissive: 2.4, .translation(Vec3(s == 0.36 ? -0.9 : 0.8, y - 0.62, (s - 0.5) * h.length))); b.limb([Vec3(s == 0.36 ? -0.9 : 0.8, y, (s - 0.5) * h.length), Vec3(s == 0.36 ? -0.9 : 0.8, y - 0.4, (s - 0.5) * h.length)], [0.013], steps: 1, segments: 4, Paint(Pal.iron, .metal)) }
        for side in [Float(-1), 1] {                                            // gunwale rail and the props that hold it
            k = b.mark
            b.limb((0...14).map { h.point(Float($0) / 14 * 0.97, side > 0 ? 0 : 1) }, [0.13], steps: 14, segments: 6, Paint(Pal.woodDark, .wood)); b.mottle(from: k, 0.25, frequency: 1.3)
            for s in [Float(0.02), 0.2, 0.38, 0.56, 0.74] { let p = h.point(s, side > 0 ? 0 : 1); block(&b, Vec3(0.62, 0.34, 0.62), seed: Int(s * 80) + 300, round: 0.08, moss: 0.7, fine: 0, .translation(Vec3(p.x, 0.05, p.z))); b.limb([Vec3(p.x + side * 0.1, 0.1, p.z), Vec3(p.x, p.y + 0.02, p.z)], [0.15, 0.12], steps: 2, segments: 7, Paint(Pal.wood, .wood)) }
        }
        k = b.mark
        b.limb((0...18).map { h.point(0, Float($0) / 18) + Vec3(0, 0, -0.04) }, [0.15], steps: 18, segments: 7, flat: 1.4, Paint(Pal.hex(0x9C4634) * 0.9, .wood)); b.mottle(from: k, 0.25, frequency: 1.5)
        k = b.mark                                                              // the old name board, worn to a pictogram: a lamp between two waves
        b.softBox(Vec3(2.1, 0.62, 0.12), round: 0.05, cuts: 1, Paint(Pal.hex(0x4B3A34), .wood), .translation(Vec3(0, h.ridge(0) - 0.95, z - 0.10)))
        for s in [Float(-1), 1] { b.limb((0...8).map { Vec3(s * (0.36 + 0.07 * Float($0)), h.ridge(0) - 0.98 + 0.08 * sin(Float($0) * 1.4), z - 0.18) }, [0.035], steps: 8, segments: 5, Paint(Pal.hex(0xE7CF98), .wood)) }
        b.puff(Vec3(0.12, 0.17, 0.05), 3, Paint(Pal.amberLight, .glow, emissive: 1.6), .translation(Vec3(0, h.ridge(0) - 0.95, z - 0.17)))
        keel(&b, h, tone: Pal.woodDark, reach: 1.9, curl: 1.5, lampSize: 0.85)
        vine(&b, (0...13).map { let u = Float($0) / 13; return h.point(0.03 + 0.16 * u + 0.03 * sin(u * 8), 0.98 - 0.34 * u) + Vec3(-0.06, 0.05, 0) }, out: { Vec3($0.x, 0.8, -0.4) }, leaf: 0.34, radius: 0.04, seed: 12)
        b.occlude(0.9, strength: 0.75, shade: Pal.hex(0x3E3450), ground: 0.4)
        return b
    }

    /// Daka's home: a slim boat stood on its stern. The prow leans out over the door and carries the lamp by which the village knows the house.
    static func lampHouse() -> MeshBuilder {
        var b = MeshBuilder(); let tall: Float = 6.9
        func half(_ s: Float) -> Float { 1.72 * (s < 0.32 ? lerp(0.86, 1, smoothstep01(s / 0.32)) : powf(max(cos((s - 0.32) / 0.68 * .pi / 2), 0), 0.80)) + 0.02 }
        func front(_ s: Float) -> Float { -0.55 - 1.55 * powf(max(s, 0), 3.2) }
        func point(_ s: Float, _ u: Float) -> Vec3 {
            let a = u * .pi, w = half(s), deep = 0.35 + 1.75 * powf(w / 1.74, 0.8) * (s > 0.9 ? max(1 - (s - 0.9) * 5, 0.4) : 1)
            return Vec3(cos(a) * w * (1 + 0.06 * sin(a)), s * tall, front(s) + powf(max(sin(a), 0), 0.8) * deep)
        }
        var k = b.mark
        strakes(&b, stations: 20, strakes: 8, tones: (Pal.hex(0x7C5A3E), Pal.hex(0xB48A5C)), accent: (7, Pal.hex(0x2F7E7C)), seed: 9, point)
        b.mottle(from: k, 0.18, frequency: 1.5)
        b.blend(from: k, Pal.moss * 0.75) { p, n in smoothstep01(Noise.value(p * 0.9 + 3) * 2.4 - 0.4 + (1 - p.y / 2.2) * 0.8) * 0.8 }
        b.ramp(from: k, Pal.hex(0x6B5A4A), Pal.hex(0x6B5A4A), -10, -9)
        let rows = 12, outline = (0...rows).map { i -> Vec2 in let s = Float(i) / Float(rows) * 0.93; return Vec2(half(s) - 0.10, s * tall) }
        for i in 0..<rows * 2 {                                                 // deck side closed with level boards, following the lean
            let s = (Float(i) + 0.5) / Float(rows * 2) * 0.93, w = half(s) - 0.05, h = tall * 0.93 / Float(rows * 2), tilt = atan2(front(s + 0.02) - front(s - 0.02), 0.04 * tall)
            b.box(Vec3(w * 2, h * 1.02, 0.09), bevel: 0.018, Paint(lerp(Pal.hex(0x9B7449), Pal.hex(0xCBA069), Noise.hash(Int32(i), 3, 2)), .wood), .translation(Vec3(0, s * tall, front(s) + 0.20)) * .rotX(tilt))
        }
        _ = outline
        for side in [Float(0), 1] { k = b.mark; b.limb((0...16).map { point(Float($0) / 16, side) }, [0.10, 0.09, 0.07], steps: 16, segments: 6, Paint(Pal.hex(0x2F7E7C), .wood)); b.mottle(from: k, 0.25, frequency: 1.8) }
        k = b.mark                                                              // keel up the back, curling over the top into the lamp bough
        let tip = point(1, 0.5)
        b.limb((0...12).map { point(Float($0) / 12, 0.5) + Vec3(0, 0, 0.06) } + [tip + Vec3(0, 0.42, -0.42), tip + Vec3(0, 0.55, -0.95), tip + Vec3(0, 0.30, -1.38), tip + Vec3(0, 0.02, -1.30)], [0.15, 0.13, 0.12, 0.10, 0.08, 0.04], steps: 30, segments: 8, Paint(Pal.woodDark, .wood)); b.mottle(from: k, 0.2, frequency: 1.5)
        let hook = tip + Vec3(0, 0.44, -1.10)
        b.limb([hook, hook - Vec3(0, 0.5, 0)], [0.016], steps: 1, segments: 5, Paint(Pal.iron, .metal)); lamp(&b, height: 0.95, emissive: 3.2, .translation(hook - Vec3(0, 0.98, 0)))
        door(&b, 1.08, 2.0, tone: Pal.hex(0x2C6E70), seed: 520, .translation(Vec3(0, 0, front(0.1) + 0.06)))
        block(&b, Vec3(1.8, 0.24, 0.9), seed: 540, round: 0.09, .translation(Vec3(0, -0.04, front(0) - 0.40)))
        porthole(&b, 0.46, .translation(Vec3(0, 3.02, front(0.44) + 0.05)) * .rotX(0.10)); porthole(&b, 0.27, .translation(Vec3(0, 4.55, front(0.66) + 0.04)) * .rotX(0.34))
        for s in [Float(-1), 1] { let p = point(0.42, s > 0 ? 0.17 : 0.83); porthole(&b, 0.30, .translation(p + Vec3(s * 0.05, 0, 0.02)) * .rotY(-s * (.pi / 2 + 0.35))) }
        let shelf = Vec3(0, 2.36, front(0.34) - 0.06)                           // flower shelf under the big window
        plank(&b, Vec3(1.7, 0.10, 0.46), seed: 77, .translation(shelf - Vec3(0, 0, 0.12)))
        for (i, x) in [Float(-0.62), -0.2, 0.26, 0.64].enumerated() { b.lathe([Vec2(0, 0), Vec2(0.10, 0), Vec2(0.14, 0.18), Vec2(0.12, 0.19), Vec2(0, 0.17)], segments: 9, Paint(Pal.hex(0xB0603E), .stone), .translation(shelf + Vec3(x, 0.05, -0.14))); b.puff(Vec3(0.17, 0.14, 0.15), 2, Paint([Pal.leaf, Pal.leafDark][i % 2], .foliage, sway: 0.05), .translation(shelf + Vec3(x, 0.32, -0.14))); b.puff(Vec3(repeating: 0.05), 2, Paint([Pal.cream, Pal.coral, Pal.mustard, Pal.cream][i], .foliage), .translation(shelf + Vec3(x + 0.06, 0.43, -0.20))) }
        for i in 0..<11 { let a = Float(i) / 10 * .pi, p = Vec3(cos(a) * 1.72, 0, front(0) + sin(a) * 1.95); block(&b, Vec3(0.66, 0.36 + 0.14 * Noise.hash(Int32(i), 4, 4), 0.42), seed: 560 + i, round: 0.08, moss: 0.8, fine: 0, .translation(p + Vec3(0, 0.08, 0)) * .rotY(-a + .pi / 2)) }
        // Work bench lean-to with lamps waiting for repair.
        for (x, z, h) in [(Float(-3.15), Float(-0.8), Float(1.95)), (-3.15, 1.0, 2.15)] { b.limb([Vec3(x, -0.1, z), Vec3(x + 0.03, h, z)], [0.08, 0.065], steps: 2, segments: 6, Paint(Pal.wood, .wood)) }
        for i in 0..<8 { plank(&b, Vec3(1.75, 0.06, 0.30), seed: 580 + i, fine: 0, .translation(Vec3(-2.35, 2.36, -0.95 + Float(i) * 0.29)) * .rotZ(0.24) * .rotX(-0.03)) }
        plank(&b, Vec3(0.75, 0.10, 1.7), seed: 595, .translation(Vec3(-2.62, 0.88, 0.05))); for z in [Float(-0.6), 0.75] { plank(&b, Vec3(0.09, 0.9, 0.09), seed: 596, fine: 0, .translation(Vec3(-2.9, 0.42, z))) }
        lamp(&b, height: 0.44, emissive: 0.15, .translation(Vec3(-2.62, 1.16, -0.40))); lamp(&b, height: 0.34, emissive: 1.8, .translation(Vec3(-2.55, 1.11, 0.15))); lamp(&b, height: 0.40, emissive: 0.1, .translation(Vec3(-2.64, 1.10, 0.62)) * .rotZ(1.35))
        lamp(&b, height: 0.42, emissive: 2.2, .translation(Vec3(-3.0, 1.62, -0.92)))
        vine(&b, (0...10).map { let u = Float($0) / 10; return point(0.02 + 0.52 * u, 0.86 + 0.06 * sin(u * 6)) + Vec3(-0.07, 0, 0.03) }, out: { Vec3($0.x, 0.1, $0.z) }, leaf: 0.27, radius: 0.035, seed: 15)
        b.occlude(0.5, strength: 0.7, shade: Pal.hex(0x4A3A52), ground: 0.5)
        return b
    }

    /// Seed-head of a giant poppy, dried, hollowed and lived in: ribbed shell, crown of curled rays, warm light through the pores under the crown.
    static func podHouse() -> MeshBuilder {
        var b = MeshBuilder()
        func radius(_ y: Float) -> Float { let t = y / 3.7; return 0.42 + 1.75 * powf(max(sin(powf(clamp(t, 0, 1), 0.72) * .pi), 0), 0.62) }
        func ribs(_ a: Float, _ y: Float) -> Float { 1 + (0.10 * powf(abs(cos(a * 6)), 0.6) - 0.05) * smoothstep01(y * 1.4) }
        var k = b.mark
        b.lathe([Vec2(0, -0.1)] + (0...22).map { let y = Float($0) / 22 * 3.62; return Vec2(max(radius(y), y < 1 ? 1.45 : 0), y - (y == 0 ? 0.1 : 0)) } + [Vec2(0, 3.66)], segments: 72, Paint(Pal.hex(0xC49A5E), .wood))
        b.warp(from: k) { p in let m = ribs(atan2(p.z, p.x), p.y) * (1 + 0.02 * Noise.value(p * 1.1)); return Vec3(p.x * m + 0.10 * smoothstep01(p.y / 4), p.y, p.z * m) }
        b.ramp(from: k, Pal.hex(0x7E5C3C), Pal.hex(0xD3AE6E), 0, 2.6); b.mottle(from: k, 0.16, frequency: 1.4)
        b.blend(from: k, Pal.hex(0x8C8F55)) { p, _ in smoothstep01(Noise.value(p * 0.8 + 2) * 1.6 + p.y * 0.16 - 0.5) * 0.7 }
        b.blend(from: k, Pal.hex(0x6B4A30)) { p, _ in powf(1 - abs(cos(atan2(p.z, p.x - 0.05) * 6)), 5) * 0.55 }
        for i in 0..<12 {                                                       // pores
            let a = (Float(i) + 0.5) / 12 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)), y: Float = 3.12, r = radius(y) * 1.0
            b.puff(Vec3(0.11, 0.17, 0.05), 3, Paint(Pal.glass, .glow, emissive: 1.8), .translation(d * r + Vec3(0.09, y, 0)) * .rotY(-a - .pi / 2) * .rotX(0.75))
        }
        k = b.mark                                                              // crown
        b.lathe([Vec2(0, 3.50), Vec2(0.62, 3.52), Vec2(1.02, 3.66), Vec2(1.18, 3.80), Vec2(1.05, 3.86), Vec2(0.5, 3.84), Vec2(0, 3.98)], segments: 36, Paint(Pal.hex(0x8D7143), .bark), .translation(Vec3(0.10, 0, 0)))
        for i in 0..<12 { let a = Float(i) / 12 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)), w = 0.10 * Noise.hash(Int32(i), 2, 2); b.limb([d * 0.4 + Vec3(0.1, 3.86, 0), d * 0.95 + Vec3(0.1, 3.92, 0), d * 1.42 + Vec3(0.1, 4.05 + w, 0), d * 1.62 + Vec3(0.1, 4.34 + w, 0), d * 1.50 + Vec3(0.1, 4.50 + w, 0)], [0.10, 0.14, 0.12, 0.06, 0.02], steps: 8, segments: 6, flat: 0.55, Paint(Pal.hex(0xA98A50), .bark)) }
        b.ramp(from: k, Pal.hex(0x6E5433), Pal.hex(0xD8BD7E), 3.5, 4.4)
        door(&b, 1.06, 1.95, tone: Pal.hex(0x6C7F3B), seed: 610, .translation(Vec3(0, 0, -2.36)))
        k = b.mark                                                              // porch: a split husk folded over the door
        for side in [Float(-1), 1] { b.limb([Vec3(side * 0.98, -0.1, -2.25), Vec3(side * 1.02, 1.0, -2.34), Vec3(side * 0.72, 1.95, -2.42), Vec3(side * 0.06, 2.42, -2.55), Vec3(-side * 0.12, 2.62, -2.80)], [0.20, 0.22, 0.20, 0.13, 0.03], steps: 14, segments: 8, flat: 0.8, Paint(Pal.hex(0xA98A50), .wood)) }
        b.softBox(Vec3(1.7, 2.0, 1.1), round: 0.3, cuts: 2, Paint(Pal.hex(0x7E5C3C), .wood), .translation(Vec3(0, 0.95, -1.78))); b.ramp(from: k, Pal.hex(0x6E5433), Pal.hex(0xC7A768), 0, 2.4)
        block(&b, Vec3(1.7, 0.22, 0.7), seed: 640, round: 0.08, .translation(Vec3(0, -0.04, -2.72)))
        for (a, y) in [(Float(-0.62), Float(1.75)), (3.76, 1.85), (1.2, 2.0)] { let d = Vec3(cos(a), 0, sin(a)), r = radius(y) * 1.01; porthole(&b, 0.33, .translation(d * r + Vec3(0.05, y, 0)) * .rotY(-a - .pi / 2)) }
        footing(&b, 15, height: 0.42, seed: 650, skip: { abs(wrapAngle($0 - 1.5 * .pi)) < 0.42 }) { Vec3(cos($0), 0, sin($0)) * 1.62 }
        k = b.mark; b.limb([Vec3(0.9, 2.35, -1.80), Vec3(1.15, 2.75, -2.3), Vec3(1.15, 2.95, -2.7), Vec3(1.12, 2.75, -2.85)], [0.07, 0.05, 0.03], steps: 8, segments: 6, Paint(Pal.woodDark, .wood))
        lamp(&b, height: 0.46, emissive: 2.5, .translation(Vec3(1.12, 2.42, -2.85)))
        stovepipe(&b, Vec3(-0.9, 2.95, 0.9), height: 1.5, lean: Vec3(-0.25, 0, 0.1))
        vine(&b, (0...9).map { let u = Float($0) / 9, a: Float = 0.35 + 0.3 * u + 0.08 * sin(u * 9), y = 0.1 + u * 3.0; return Vec3(cos(a), 0, sin(a)) * radius(max(y, 0.7)) * 1.06 + Vec3(0.05, y, 0) }, out: { Vec3($0.x, 0, $0.z) }, leaf: 0.28, radius: 0.04, seed: 44)
        b.occlude(0.5, strength: 0.7, shade: Pal.hex(0x4A3A42), ground: 0.6)
        return b
    }

    /// Hedge-layer's home: living roots plaited over a turf dome, two ways and tied where they cross.
    static func rootHouse() -> MeshBuilder {
        var b = MeshBuilder(); let r = Vec3(2.35, 2.75, 2.2)
        var k = b.mark
        b.puff(r * 0.95, 7, Paint(Pal.hex(0x5D7E3C), .grass), .translation(Vec3(0, 0.05, 0))) { d in 1 + 0.05 * Noise.value(d * 3) }
        b.warp(from: k) { Vec3($0.x, max($0.y, -0.2), $0.z) }
        b.ramp(from: k, Pal.hex(0x3E5A30), Pal.hex(0x83A24C), 0, 2.6); b.mottle(from: k, 0.18, frequency: 2)
        for way in [Float(-1), 1] { for i in 0..<9 {
            let a0 = (Float(i) + (way > 0 ? 0.25 : 0.6)) / 9 * 2 * .pi, k = b.mark, thick: Float = 0.105 + 0.05 * Noise.hash(Int32(i), way > 0 ? 1 : 2, 6)
            let path = (0...12).map { j -> Vec3 in let u = Float(j) / 12, a = a0 + way * u * 1.35, e = powf(u, 0.9) * .pi / 2 * 0.93, lift = 1 + 0.035 * way * cos(u * .pi * 5) + (j == 0 ? 0.10 : 0.02); return Vec3(cos(a) * cos(e) * r.x, sin(e) * r.y - (j == 0 ? 0.25 : 0), sin(a) * cos(e) * r.z) * lift }
            if path[1...7].contains(where: { $0.z < -1.2 && abs($0.x) < 0.72 && $0.y < 2.0 }) { b.limb(Array(path[7...]), [thick * 0.8, thick * 0.5], steps: 8, segments: 6, Paint(Pal.wood, .bark)) }
            else { b.limb(path, [thick * 1.5, thick * 1.05, thick, thick * 0.8, thick * 0.5], steps: 18, segments: 6, Paint(Pal.wood, .bark)) }
            b.ramp(from: k, Pal.hex(0x5A4030), Pal.hex(0xA68158), 0, 2.4); b.mottle(from: k, 0.2, frequency: 1.6, seed: Float(i))
        } }
        k = b.mark                                                              // almond-shaped door between two roots that lean together
        b.lathe([Vec2(0, 0), Vec2(0.90, 0), Vec2(0.94, 0.06), Vec2(0.94, 1.0), Vec2(0, 1.0)], segments: 26, Paint(Pal.hex(0x4D3526), .wood), .translation(Vec3(0, 0.94, -1.30)) * .rotX(-.pi / 2))
        b.lathe([Vec2(0, 0.10), Vec2(0.74, 0.08), Vec2(0.82, 0.02), Vec2(0.82, -0.05), Vec2(0, -0.05)], segments: 26, Paint(Pal.hex(0x9A5A34), .wood), .translation(Vec3(0, 0.94, -2.30)) * .rotX(-.pi / 2))
        for i in -2...2 { b.box(Vec3(0.02, 1.6 * (1 - 0.09 * Float(i * i)), 0.03), bevel: 0.005, Paint(Pal.hex(0x4A2A1A), .wood), .translation(Vec3(Float(i) * 0.27, 0.94, -2.40))) }
        porthole(&b, 0.16, .translation(Vec3(0, 1.22, -2.40)))
        b.warp(from: k) { p in let y = 0.94 + (p.y - 0.94) * 1.24 + 0.16; return Vec3(p.x * (0.84 - 0.42 * smoothstep01((y - 1.35) / 0.95)), y, p.z) }
        for i in k..<b.mark where b.mesh.vertices[i].color.w < 0.1 { b.mesh.vertices[i].color *= Vec4(Vec3(repeating: 0.62 + 0.45 * smoothstep01(b.mesh.vertices[i].position.y / 1.8)), 1) }
        k = b.mark
        for side in [Float(-1), 1] { b.limb([Vec3(side * 0.86, -0.25, -2.42), Vec3(side * 0.88, 0.7, -2.36), Vec3(side * 0.62, 1.55, -2.38), Vec3(side * 0.08, 2.18, -2.42), Vec3(-side * 0.42, 2.52, -2.10), Vec3(-side * 0.75, 2.42, -1.55)], [0.19, 0.15, 0.13, 0.11, 0.08, 0.04], steps: 18, segments: 7, Paint(Pal.wood, .bark)) }
        b.ramp(from: k, Pal.hex(0x5A4030), Pal.hex(0xA68158), 0, 2.2)
        b.limb([Vec3(0.30, 0.78, -2.46), Vec3(0.34, 0.98, -2.50), Vec3(0.28, 1.16, -2.46)], [0.022], steps: 4, segments: 6, Paint(Pal.brass, .metal))
        block(&b, Vec3(1.7, 0.22, 0.8), seed: 700, round: 0.08, .translation(Vec3(0, -0.03, -2.72)))
        for (a, e) in [(Float(-0.72), Float(0.42)), (3.86, 0.42), (0.9, 0.5)] { let d = Vec3(cos(a) * cos(e) * r.x, sin(e) * r.y, sin(a) * cos(e) * r.z); porthole(&b, 0.36, .translation(d * 1.02) * .rotY(-a - .pi / 2) * .rotX(0.35)) }
        b.limb([Vec3(-0.75, 2.05, -1.85), Vec3(-0.95, 2.6, -2.35), Vec3(-0.85, 2.72, -2.75), Vec3(-0.72, 2.55, -2.80)], [0.08, 0.05, 0.025], steps: 8, segments: 6, Paint(Pal.wood, .bark)); lamp(&b, height: 0.46, emissive: 2.5, .translation(Vec3(-0.74, 2.22, -2.80)))
        k = b.mark                                                              // hawthorn sapling growing out of the crown
        b.limb([Vec3(0.2, 2.5, 0.2), Vec3(0.35, 3.3, 0.25), Vec3(0.1, 4.0, 0.15)], [0.13, 0.09, 0.05], steps: 6, segments: 6, Paint(Pal.wood, .bark)); b.limb([Vec3(0.32, 3.2, 0.24), Vec3(0.9, 3.8, 0.1)], [0.06, 0.03], steps: 3, segments: 5, Paint(Pal.wood, .bark))
        for (c, s) in [(Vec3(0.05, 4.35, 0.15), Float(0.62)), (Vec3(0.95, 3.95, 0.05), 0.46), (Vec3(-0.45, 3.95, 0.35), 0.44)] { var leaf = SeededRandom(UInt64(s * 900)); let q = b.mark; b.puff(Vec3(s, s * 0.72, s), 3, Paint(Pal.leafDark, .foliage, sway: 0.12), .translation(c)) { 1 + 0.2 * Noise.value($0 * 3) }; b.ramp(from: q, Pal.hex(0x2E5A36), Pal.hex(0x6E9A48), c.y - s, c.y + s)
            for _ in 0..<46 { let d = Vec3(leaf.range(-1, 1), leaf.range(-0.5, 1), leaf.range(-1, 1)).unit; b.blade(0.22, [0.02, 0.07, 0.05, 0], curl: 0.7, Paint(lerp(Pal.leafDark, Pal.leaf, leaf.unit()), .foliage, sway: 0.18), tip: Pal.hex(0xA9C25E), .translation(c + d * s * 0.92) * .alignUp(d) * .rotY(leaf.range(0, 6)) * .rotX(0.9)) } }
        footing(&b, 14, height: 0.34, seed: 720, skip: { abs(wrapAngle($0 - 1.5 * .pi)) < 0.5 }) { Vec3(cos($0) * 2.38, 0, sin($0) * 2.24) }
        b.occlude(0.5, strength: 0.7, shade: Pal.hex(0x3A3A42), ground: 0.5)
        return b
    }

    /// Simple walkable shells for the homes above.
    static func shell(_ id: MeshID) -> MeshData? {
        var b = MeshBuilder(); let none = Paint(.zero)
        func roof(_ h: Hull, open: Bool) {
            let n = 9, m = 10, base = UInt32(b.mark), w = UInt32(m + 1)
            for i in 0...n { for j in 0...m { b.mesh.vertices.append(MeshBuilder.vertex(h.point(Float(i) / Float(n), Float(j) / Float(m)) + Vec3(0, 0.05, 0), .up, none)) } }
            for i in 0..<UInt32(n) { for j in 0..<UInt32(m) { let a = base + i * w + j, c = a + w; b.mesh.indices += [a, a + 1, c + 1, a, c + 1, c]; if open { b.mesh.indices += [a, c + 1, a + 1, a, c, c + 1] } } }
        }
        switch id {
        case .hullHouse, .hullHouseTeal:
            roof(small, open: false); b.slab(small.gable(0.06, inset: 0.05, floor: -0.4), depth: 0.3, bevel: 0.01, none, .translation(Vec3(0, 0, -2.55)))
            b.box(Vec3(3.7, 2.2, 4.2), bevel: 0, none, .translation(Vec3(0, 0.6, -0.5))); b.box(Vec3(2.0, 1.7, 1.9), bevel: 0, none, .translation(Vec3(0, 0.4, 2.0)))
        case .longBoat: roof(great, open: true)
        case .lampHouse: b.lathe([Vec2(0, -0.3), Vec2(1.75, -0.3), Vec2(1.85, 2.2), Vec2(1.3, 4.6), Vec2(0.3, 6.9), Vec2(0, 6.9)], segments: 12, none, .translation(Vec3(0, 0, 0.35))); b.box(Vec3(1.5, 0.1, 2.3), bevel: 0, none, .translation(Vec3(-2.4, 2.36, 0.05)) * .rotZ(0.24)); b.box(Vec3(0.8, 0.95, 1.7), bevel: 0, none, .translation(Vec3(-2.62, 0.45, 0.05)))
        case .podHouse: b.lathe([Vec2(0, -0.3), Vec2(1.65, -0.3), Vec2(2.2, 1.6), Vec2(1.7, 3.0), Vec2(1.1, 3.5), Vec2(1.3, 3.88), Vec2(0, 3.98)], segments: 16, none, .translation(Vec3(0.05, 0, 0))); b.box(Vec3(1.9, 2.3, 1.2), bevel: 0, none, .translation(Vec3(0, 0.9, -1.9)))
        case .rootHouse: b.ellipsoid(Vec3(2.42, 2.82, 2.27), rings: 8, segments: 16, none); b.box(Vec3(1.9, 1.95, 1.2), bevel: 0, none, .translation(Vec3(0, 0.95, -1.75)))
        default: return nil
        }
        return b.mesh
    }

    // MARK: Ruins

    static func ruinPillar() -> MeshBuilder {
        var b = MeshBuilder()
        block(&b, Vec3(1.26, 0.30, 1.26), seed: 301, round: 0.08, moss: 0.6, .translation(Vec3(0, 0.08, 0)))
        var k = b.mark
        b.lathe([Vec2(0, 0.16), Vec2(0.60, 0.16), Vec2(0.62, 0.26), Vec2(0.54, 0.36), Vec2(0.50, 0.42)], segments: 28, Paint(Pal.stoneLight, .stone))
        // Fluted drums, snapped off at a slant.
        let ys: [Float] = [0.36, 0.42, 0.90, 1.40, 1.46, 1.52, 2.00, 2.50, 2.56, 2.62, 3.05, 3.45]
        b.lathe([Vec2(0, 0.3)] + ys.map { y in Vec2((y == 1.46 || y == 2.56 ? 0.415 : 0.47) - 0.018 * y, y) } + [Vec2(0.24, 3.5), Vec2(0, 3.5)], segments: 40, Paint(Pal.stoneLight, .stone))
        b.warp(from: k) { p in
            let a = atan2(p.z, p.x), r = simd_length(p.xz), flute = p.y > 0.4 && r > 0.3 ? 1 - 0.09 * (0.5 + 0.5 * cos(a * 10)) : 1
            let cut = 3.02 + 0.55 * p.x + 0.35 * p.z + 0.22 * Noise.value(p * Vec3(4, 0, 4) + 3), lean: Float = p.y > 1.46 ? 0.03 : 0, twist: Float = p.y > 2.56 ? 0.05 : 0
            return Vec3(p.x * flute + lean + twist, p.y > 2.6 ? 2.6 + (p.y - 2.6) * max((cut - 2.6) / 0.9, 0.05) : p.y, p.z * flute - twist)
        }
        b.ramp(from: k, Pal.stoneDark, Pal.stoneLight, -0.1, 1.9)
        b.mottle(from: k, 0.14, frequency: 1.9)
        b.blend(from: k, Pal.hex(0xE8D9B4)) { p, n in p.y > 2.75 && n.y > 0.5 ? 0.7 : 0 }                       // fresh break
        b.blend(from: k, Pal.moss) { p, n in 0.8 * smoothstep01(Noise.value(p * 1.8 + 6) * 3 - 0.5) }
        k = b.mark
        for i in 0..<5 { let a = Float(i) / 5 * 2 * .pi + 0.5; b.puff(Vec3(0.045, 0.11, 0.03), 2, Paint(Pal.rune, .glow, emissive: 0.9), .rotY(a) * .translation(Vec3(0, 1.72, -0.445))) }
        vine(&b, (0...11).map { let u = Float($0) / 11, a = 0.6 + u * 5.4; return Vec3(cos(a), 0, sin(a)) * (0.49 - 0.05 * u) + Vec3(0, 0.25 + 2.2 * u, 0) }, out: { Vec3($0.x, 0, $0.z) }, leaf: 0.24, radius: 0.035, seed: 9)
        for (p, s, y) in [(Vec3(0.86, 0.10, -0.42), Vec3(0.48, 0.34, 0.40), Float(0.6)), (Vec3(-0.72, 0.05, -0.66), Vec3(0.30, 0.24, 0.28), 1.9)] { block(&b, s, seed: Int(y * 50), round: 0.09, moss: 0.6, .translation(p) * .rotY(y) * .rotZ(0.25)) }
        b.occlude(0.28, strength: 0.65, ground: 0.35)
        return b
    }
    /// About 4 m long, 2.6 m tall at its high end.
    static func ruinWall() -> MeshBuilder {
        var b = MeshBuilder(); var rng = SeededRandom(31), n = 0
        for (row, right) in [Float(2.05), 2.0, 1.45, 0.75, -0.15, -0.85].enumerated() {
            var x: Float = -2.0 + (row % 2 == 0 ? 0 : 0.02), first = row % 2 == 1
            while x < right - 0.15 {
                let w = min(first ? 0.36 : rng.range(0.62, 0.86), right - x), y = Float(row) * 0.43 + 0.17; first = false
                block(&b, Vec3(w * 0.985, 0.43, 0.54 + rng.range(-0.05, 0.05)), seed: 400 + n, round: 0.06, moss: x + w > right - 0.1 || row == 5 ? 0.95 : 0.35, .translation(Vec3(x + w * 0.5, y, rng.range(-0.03, 0.03))) * .rotY(rng.range(-0.03, 0.03)) * .rotZ(x + w > right - 0.1 && row > 1 ? -0.05 : 0))
                x += w; n += 1
            }
        }
        for (p, s, y) in [(Vec3(1.72, 0.10, -0.62), Vec3(0.52, 0.36, 0.42), Float(0.7)), (Vec3(1.10, 0.06, 0.66), Vec3(0.40, 0.30, 0.36), 2.1)] { block(&b, s, seed: Int(y * 90), round: 0.09, moss: 0.7, .translation(p) * .rotY(y) * .rotX(0.2)) }
        for (i, x) in [Float(-1.6), -1.15, 0.35].enumerated() { let top: Float = i == 2 ? 1.72 : 2.55; vine(&b, (0...6).map { let u = Float($0) / 6; return Vec3(x + 0.10 * sin(u * 6 + x), top - u * (1.1 + 0.3 * Float(i % 2)), -0.30 - 0.03 * sin(u * 5)) }, out: { _ in Vec3(0, 0, -1) }, leaf: 0.26, radius: 0.032, seed: UInt64(i + 20)) }
        b.occlude(0.22, strength: 0.7, ground: 0.3)
        return b
    }
}
