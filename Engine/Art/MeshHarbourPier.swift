import Foundation
import simd

/// Piers, bridges and gear of the sky harbour.
nonisolated extension MeshLibrary {
    private typealias T = simd_float4x4

    private static func pile(_ b: inout MeshBuilder, _ x: Float, _ z: Float, top: Float, bottom: Float, _ r: Float = 0.17) {
        b.cylinder(bottom: r * 1.25, top: r, height: top - bottom, segments: 9, Tar.black, .translation(Vec3(x, bottom, z)))
        if top > 0.1 { b.lathe([Vec2(r * 1.12, top - 0.30), Vec2(r * 1.14, top - 0.05), Vec2(r * 0.8, top + 0.05), Vec2(0, top + 0.07)], segments: 9, .init(Tar.lime * 0.7, .wood), .translation(Vec3(x, 0, z))); for y in [top - 0.46, top - 0.38] { b.ring(r * 1.04, 0.045, segments: 12, sides: 5, Tar.line, .translation(Vec3(x, y, z))) } }
        else { b.ring(r * 1.1, 0.05, segments: 12, sides: 5, Tar.line, .translation(Vec3(x, top - 0.7, z))) }
    }
    private static func trestle(_ b: inout MeshBuilder, _ w: Float, _ z: Float, deep: Float) {
        for x in [-w, w] { pile(&b, x, z, top: -0.30, bottom: -deep) }
        b.strut(Vec3(-w, -1.1, z + 0.14), Vec3(w, -2.9, z + 0.14), 0.13, Tar.timber); b.strut(Vec3(w, -1.1, z - 0.14), Vec3(-w, -2.9, z - 0.14), 0.13, Tar.timber)
        b.strut(Vec3(-w - 0.35, -0.42, z), Vec3(w + 0.35, -0.42, z), 0.26, Tar.timber)
    }
    static func pierDeck() -> MeshBuilder {
        var b = MeshBuilder(); b.deck(4, 6, Tar.plank, seed: 51)
        for x in [Float(-1.7), 0, 1.7] { b.box(Vec3(0.24, 0.22, 5.98), bevel: 0.03, Tar.timber, .translation(Vec3(x, -0.23, 0))) }
        for z in [Float(-1.6), 1.6] { trestle(&b, 1.55, z, deep: 6) }
        return b.weathered(0.5)
    }
    static func pierNarrow() -> MeshBuilder {
        var b = MeshBuilder(); b.deck(2, 5, thick: 0.10, Tar.plankPale * 0.92, seed: 55, ragged: 0.16)
        for x in [Float(-0.75), 0.75] { b.box(Vec3(0.18, 0.18, 4.98), bevel: 0.03, Tar.timber, .translation(Vec3(x, -0.19, 0))) }
        trestle(&b, 0.75, 0, deep: 5)
        return b.weathered(0.45)
    }
    /// Broad end of a pier: cut corners, mooring posts, rope fenders, a ladder over the edge.
    static func pierHead() -> MeshBuilder {
        var b = MeshBuilder()
        let n = 19, s = 8 / Float(n)
        for i in 0..<n { let z = (Float(i) + 0.5) * s - 4, w = 8 - 2 * max(-z - 2.6, 0) * 1.15, h = Noise.hash(Int32(i), 52, 1); b.box(Vec3(w - 0.08 * h, 0.13, s * 0.955), bevel: 0.02, .init(Tar.plank * (0.80 + 0.32 * h), .wood), .translation(Vec3(0, -0.065, z))) }
        for x in [Float(-2.4), 0, 2.4] { b.box(Vec3(0.26, 0.24, 7.9), bevel: 0.03, Tar.timber, .translation(Vec3(x, -0.25, 0))) }; for x in [Float(-3.7), 3.7] { b.box(Vec3(0.26, 0.24, 6.3), bevel: 0.03, Tar.timber, .translation(Vec3(x, -0.25, 0.8))) }
        for z in [Float(-2.0), 0.6, 3.2] { trestle(&b, 3.2, z, deep: 7) }
        for x in [Float(-3.72), 3.72] { for z in [Float(-2.0), 3.2] { pile(&b, x, z, top: 0.95, bottom: -2.4, 0.20) } }; for x in [Float(-2.2), 2.2] { pile(&b, x, -3.72, top: 0.95, bottom: -2.4, 0.20) }
        for x in [Float(-1.1), 1.1] { b.limb([Vec3(x, -0.35, -4.12), Vec3(x, -1.35, -4.16)], [0.17, 0.21, 0.17], steps: 4, segments: 9, .init(Tar.rope * 0.75, .fabric)); b.rope(Vec3(x, -0.05, -4.0), Vec3(x, -0.4, -4.12), 0.03) }
        for z in [Float(0.2), 0.8] { b.strut(Vec3(4.08, 0.55, z), Vec3(4.08, -3.0, z), 0.09, Tar.timber) }; for i in 0..<9 { b.box(Vec3(0.09, 0.07, 0.66), bevel: 0, .init(Tar.plankPale, .wood), .translation(Vec3(4.08, 0.38 - 0.38 * Float(i), 0.5))) }
        for (i, x) in [Float(-2.2), 2.2].enumerated() { b.ring(0.36, 0.05, segments: 18, sides: 5, Tar.line, .translation(Vec3(x * 0.86, 0.05, -2.9 + 0.3 * Float(i)))); b.ring(0.25, 0.05, segments: 16, sides: 5, Tar.line, .translation(Vec3(x * 0.86, 0.05, -2.9 + 0.3 * Float(i)))) }
        return b.weathered(0.5)
    }
    /// Ten steps, 2 m up towards +Z.
    static func pierSteps() -> MeshBuilder {
        var b = MeshBuilder()
        for i in 0..<10 { let h = Noise.hash(Int32(i), 53, 1); b.box(Vec3(2.3, 0.11, 0.42), bevel: 0.02, .init(Tar.plankPale * (0.78 + 0.32 * h), .wood), .translation(Vec3(0, 0.145 + 0.2 * Float(i), 0.2 + 0.36 * Float(i)))) }
        for x in [Float(-1.08), 1.08] {
            b.strut(Vec3(x, -0.16, -0.05), Vec3(x, 1.84, 3.55), 0.20, Tar.timber); b.strut(Vec3(x, -0.6, 3.4), Vec3(x, 1.8, 3.4), 0.18, Tar.black)
            let y = x * 1.06; for (z, h) in [(Float(0.15), Float(0.1)), (3.45, 1.95)] { b.strut(Vec3(y, h - 0.3, z), Vec3(y, h + 0.95, z), 0.13, Tar.timber) }
            b.rope(Vec3(y, 0.98, 0.15), Vec3(y, 2.83, 3.45), sag: 0.12, 0.035)
        }
        return b.weathered(0.4)
    }
    /// Three posts with two ropes, 4 m along X.
    static func pierRail() -> MeshBuilder {
        var b = MeshBuilder()
        for x in [Float(-1.95), 0, 1.95] { b.strut(Vec3(x, -0.35, 0), Vec3(x + 0.03 * sin(x * 7), 0.95, 0), 0.13, Tar.timber); b.box(Vec3(0.18, 0.07, 0.18), bevel: 0.02, .init(Tar.lime * 0.8, .wood), .translation(Vec3(x + 0.03 * sin(x * 7), 0.98, 0))) }
        for (y, g) in [(Float(0.86), Float(0.09)), (0.48, 0.07)] { for x in [Float(-1.95), 0] { b.rope(Vec3(x, y, 0), Vec3(x + 1.95, y, 0), sag: g, 0.03) }; for x in [Float(-1.95), 0, 1.95] { b.ring(0.095, 0.03, segments: 10, sides: 4, Tar.line, .translation(Vec3(x, y, 0))) } }
        return b.weathered(0.3)
    }
    /// Boarding plank with foot battens, 5 m along Z.
    static func gangplank() -> MeshBuilder {
        var b = MeshBuilder()
        for i in 0..<3 { let h = Noise.hash(Int32(i), 54, 1); b.box(Vec3(0.39, 0.09, 5 - 0.12 * h), bevel: 0.02, .init(Tar.plankPale * (0.80 + 0.28 * h), .wood), .translation(Vec3(0.4 * Float(i - 1), -0.045, 0))) }
        for z in [Float(-2.1), 0, 2.1] { b.box(Vec3(1.3, 0.10, 0.2), bevel: 0.02, Tar.timber, .translation(Vec3(0, -0.14, z))) }
        for i in 0..<9 { b.box(Vec3(1.0, 0.03, 0.07), bevel: 0, Tar.timber, .translation(Vec3(0, 0.01, -2.2 + 0.55 * Float(i)))) }
        for z in [Float(-2.4), 2.4] { for x in [Float(-0.5), 0.5] { b.ring(0.10, 0.025, segments: 10, sides: 4, Tar.irony, .translation(Vec3(x, -0.02, z)) * .rotZ(.pi / 2)) } }
        return b.weathered(0.3)
    }
    /// Rope bridge, 8 m along Z: level planks, hand ropes that hang between the end posts.
    static func ropeBridge() -> MeshBuilder {
        var b = MeshBuilder()
        b.deck(1.7, 7.96, thick: 0.08, Tar.plankPale * 0.9, seed: 56, ragged: 0.22)
        for x in [Float(-0.72), 0.72] { b.tube([Vec3(x, -0.12, -4), Vec3(x, -0.12, 4)], radii: [0.045], segments: 6, Tar.line)
            for z in [Float(-3.95), 3.95] { b.strut(Vec3(x * 1.32, -0.7, z), Vec3(x * 1.38, 1.30, z), 0.20, Tar.timber); for y in [Float(1.02), 1.09] { b.ring(0.15, 0.035, segments: 10, sides: 4, Tar.line, .translation(Vec3(x * 1.36, y, z))) } }
            func hand(_ z: Float) -> Vec3 { Vec3(x * 1.36, 1.06 - 0.30 * (1 - z * z / 15.6), z) }
            b.tube((0...12).map { hand(-3.95 + 7.9 * Float($0) / 12) }, radii: [0.04], segments: 6, Tar.line)
            for i in 1..<12 { let z = -3.95 + 7.9 * Float(i) / 12; b.rope(hand(z), Vec3(x * 1.08, -0.08, z + (i % 2 == 0 ? 0.22 : -0.22)), 0.016) }
        }
        return b.weathered(0.35)
    }

    // MARK: Gear

    /// Hand winch: drum with rope between two frames, spoked wheels to turn it.
    static func harbourWinch() -> MeshBuilder {
        var b = MeshBuilder()
        for z in [Float(-0.5), 0.5] { b.box(Vec3(1.9, 0.18, 0.2), bevel: 0.03, Tar.timber, .translation(Vec3(0, 0.09, z))) }
        for x in [Float(-0.68), 0.68] { for z in [Float(-1), 1] { b.strut(Vec3(x, 0.1, z * 0.52), Vec3(x, 1.08, z * 0.06), 0.15, Tar.timber) }; b.box(Vec3(0.2, 0.26, 0.3), bevel: 0.03, Tar.irony, .translation(Vec3(x, 1.0, 0))) }
        let m = T.translation(Vec3(0, 1.0, 0)) * .rotZ(.pi / 2)
        b.cylinder(bottom: 0.05, top: 0.05, height: 2.1, segments: 8, Tar.irony, m * .translation(Vec3(0, -1.05, 0))); b.cylinder(bottom: 0.22, top: 0.22, height: 1.1, segments: 12, .init(Tar.plank, .wood), m * .translation(Vec3(0, -0.55, 0)))
        for y in [Float(-0.55), 0.55] { b.cylinder(bottom: 0.38, top: 0.38, height: 0.06, segments: 16, Tar.irony, m * .translation(Vec3(0, y - 0.03, 0))) }
        for i in 0..<9 { b.ring(0.27, 0.055, segments: 16, sides: 5, .init(Tar.rope * (0.85 + 0.12 * Float(i % 2)), .fabric), m * .translation(Vec3(0, -0.44 + 0.11 * Float(i), 0))) }
        for y in [Float(-0.98), 0.98] { b.ring(0.50, 0.035, segments: 20, sides: 5, .init(Tar.rust, .wood), m * .translation(Vec3(0, y, 0))); for k in 0..<3 { let a = Float(k) / 3 * .pi, d = Vec3(cos(a), 0, sin(a)) * 0.66; b.strut(Vec3(0, y, 0) - d, Vec3(0, y, 0) + d, 0.055, .init(Tar.plankPale, .wood), m) } }
        b.rope(Vec3(0.1, 0.75, -0.12), Vec3(0.15, 0.03, -1.3), sag: 0.10, 0.045)
        return b.weathered(0.3, ground: 0.2)
    }
    static func harbourCrate() -> MeshBuilder { var b = MeshBuilder(); b.crate(Vec3(1.2, 1.0, 1.2), Tar.plank, .translation(Vec3(0, 0.5, 0))); b.rope(Vec3(-0.61, 0.98, 0.1), Vec3(-0.61, 0.02, 0.1), 0.025); b.rope(Vec3(0.61, 0.98, 0.1), Vec3(0.61, 0.02, 0.1), 0.025); b.rope(Vec3(-0.62, 1.01, 0.1), Vec3(0.62, 1.01, 0.1), 0.025); return b.weathered(0.3, ground: 0.2) }
    static func harbourBarrel() -> MeshBuilder { var b = MeshBuilder(); b.barrel(.zero, 0.40); return b.weathered(0.25, ground: 0.2) }
    static func ropeCoil() -> MeshBuilder { var b = MeshBuilder(); for i in 0..<4 { b.ring(0.46 - 0.05 * Float(i % 2), 0.075, segments: 20, sides: 6, .init(Tar.rope * (0.8 + 0.07 * Float(i)), .fabric), .translation(Vec3(0.02 * Float(i % 2), 0.07 + 0.12 * Float(i), 0))) }; b.limb([Vec3(0.44, 0.45, 0), Vec3(0.62, 0.2, 0.15), Vec3(0.75, 0.06, 0.45), Vec3(0.55, 0.06, 0.8)], [0.06], steps: 9, segments: 6, Tar.line); return b.weathered(0.25, ground: 0.2) }
    /// Rolled sails on a low trestle.
    static func sailRolls() -> MeshBuilder {
        var b = MeshBuilder()
        for z in [Float(-0.8), 0.8] { b.box(Vec3(1.5, 0.14, 0.16), bevel: 0.02, Tar.timber, .translation(Vec3(0, 0.20, z))); for x in [Float(-0.68), 0.68] { b.strut(Vec3(x, 0, z), Vec3(x, 0.55, z), 0.10, Tar.timber) } }
        for (i, p) in [Vec2(-0.42, 0.45), Vec2(0, 0.45), Vec2(0.42, 0.45), Vec2(-0.21, 0.80), Vec2(0.21, 0.80), Vec2(0, 1.15)].enumerated() {
            let c = [Tar.sail, Tar.rust, Tar.sail * 0.85, Tar.ochre * 0.9, Tar.sail * 0.95, Tar.slate * 1.2][i], o = 0.08 * sin(Float(i) * 2.3)
            b.limb([Vec3(p.x, p.y, -1.25 + o), Vec3(p.x, p.y + 0.01, 0), Vec3(p.x, p.y, 1.25 + o)], [0.19, 0.215, 0.19], steps: 4, segments: 10, .init(c, .fabric)); for z in [Float(-0.7), 0.7] { b.ring(0.205, 0.024, segments: 11, sides: 3, Tar.line, .translation(Vec3(p.x, p.y, z + o)) * .rotX(.pi / 2)) }
        }
        return b.weathered(0.3, ground: 0.2)
    }
    /// Nets drying over a rail, floats along the edge.
    static func netRack() -> MeshBuilder {
        var b = MeshBuilder()
        for x in [Float(-1.7), 1.7] { for z in [Float(-1), 1] { b.strut(Vec3(x, -0.1, z * 0.75), Vec3(x, 2.15, -z * 0.10), 0.11, Tar.timber) } }
        b.limb([Vec3(-2.05, 2.0, 0), Vec3(2.05, 2.02, 0)], [0.07], steps: 1, segments: 7, Tar.timber)
        for s in [Float(-1), 1] {
            b.net(Vec3(-1.5, 2.06, 0.05 * s), Vec3(1.45, 2.06, 0.05 * s), Vec3(1.6, s > 0 ? 0.30 : 0.75, 0.70 * s), Vec3(-1.55, s > 0 ? 0.42 : 0.6, 0.75 * s), gap: 0.24, sag: 0.10, s > 0 ? Tar.rope * 0.75 : Tar.teal * 1.1)
            for i in 0..<6 { b.puff(Vec3(0.085, 0.085, 0.085), 2, .init(i % 2 == 0 ? Tar.ochre : Tar.rust, .wood), .translation(Vec3(-1.3 + 0.54 * Float(i), (s > 0 ? 0.30 : 0.60) - 0.03 * Float(i % 3), 0.74 * s))) }
        }
        return b.weathered(0.3)
    }
    /// Wicker pots with a net thrown over them.
    static func wickerPots() -> MeshBuilder {
        var b = MeshBuilder()
        for (i, m) in [T.translation(Vec3(-0.5, 0, 0)), .translation(Vec3(0.42, 0, 0.12)), .translation(Vec3(-0.08, 0.62, 0.05)) * .rotY(0.6)].enumerated() {
            b.lathe([Vec2(0.38, 0), Vec2(0.42, 0.18), Vec2(0.38, 0.42), Vec2(0.20, 0.58), Vec2(0.13, 0.62), Vec2(0.10, 0.55), Vec2(0, 0.5)], segments: 14, .init(Tar.plank * 0.62, .fabric), m)
            for k in 0..<5 { b.ring([0.395, 0.425, 0.40, 0.30, 0.15][k], 0.024, segments: 13, sides: 3, .init(Tar.plankPale * 0.95, .wood), m * .translation(Vec3(0, [0.03, 0.20, 0.38, 0.52, 0.62][k], 0))) }
            for k in 0..<10 { let a = Float(k) / 10 * 2 * .pi + Float(i), d = Vec3(cos(a), 0, sin(a)); b.tube([d * 0.40, d * 0.44 + Vec3(0, 0.18, 0), d * 0.40 + Vec3(0, 0.42, 0), d * 0.16 + Vec3(0, 0.61, 0)], radii: [0.020], segments: 3, .init(Tar.plankPale * 0.8, .wood), m) }
        }
        b.limb([Vec3(0.85, 0.05, -0.3), Vec3(0.6, 0.06, -0.62), Vec3(0.1, 0.06, -0.55), Vec3(-0.3, 0.06, -0.75)], [0.04], steps: 9, segments: 5, Tar.line); b.puff(Vec3(0.11, 0.11, 0.11), 3, .init(Tar.rust, .wood), .translation(Vec3(-0.42, 0.11, -0.78)))
        return b.weathered(0.25, ground: 0.2)
    }
    /// Iron bell under a little roof, rung in fog.
    static func fogBell() -> MeshBuilder {
        var b = MeshBuilder()
        for x in [Float(-0.6), 0.6] { b.strut(Vec3(x * 1.25, -0.1, 0), Vec3(x, 2.35, 0), 0.16, Tar.timber); b.strut(Vec3(x * 1.2, 0.05, -0.5), Vec3(x * 1.08, 1.0, 0), 0.09, Tar.timber); b.strut(Vec3(x * 1.2, 0.05, 0.5), Vec3(x * 1.08, 1.0, 0), 0.09, Tar.timber) }
        b.box(Vec3(1.6, 0.18, 0.18), bevel: 0.03, Tar.timber, .translation(Vec3(0, 2.25, 0))); b.shakes(1.2, 1.9, 0.5, Tar.slate, seed: 6, .translation(Vec3(0, 2.36, 0)) * .rotY(.pi / 2))
        b.lathe([Vec2(0.30, 1.42), Vec2(0.36, 1.40), Vec2(0.37, 1.46), Vec2(0.27, 1.66), Vec2(0.22, 1.92), Vec2(0.12, 2.06), Vec2(0, 2.10)], segments: 16, Tar.brassy); b.lathe([Vec2(0, 1.98), Vec2(0.16, 1.92), Vec2(0.24, 1.62), Vec2(0.30, 1.42)].reversed(), segments: 16, .init(Tar.brass * 0.45, .metal))
        b.ring(0.255, 0.016, segments: 16, sides: 4, .init(Tar.iron, .metal), .translation(Vec3(0, 1.74, 0))); b.rope(Vec3(0, 1.95, 0), Vec3(0, 0.95, -0.05), 0.022); b.puff(Vec3(0.075, 0.09, 0.075), 2, Tar.irony, .translation(Vec3(0, 1.42, -0.02))); b.puff(Vec3(0.05, 0.09, 0.05), 2, Tar.line, .translation(Vec3(0, 0.92, -0.05)))
        return b.weathered(0.3)
    }

    // MARK: Wind

    private static func ribbon(_ b: inout MeshBuilder, _ p: Vec3, _ length: Float, _ w: Float, _ colors: [Vec3], phase: Float, _ t: T = .identity) {
        let n = 14
        for f in [Float(1), -1] {
            let k = b.mark; var m = MeshData()
            for i in 0..<n { let c = colors[i * colors.count / n]; for j in [i, i + 1] { let u = Float(j) / Float(n), h = w * (1 - 0.55 * u) / 2, q = p + Vec3(u * length, 0.16 * sin(u * 7 + phase) * u - 0.25 * u * u, 0.30 * sin(u * 8.5 + phase * 1.7) * u); for y in [-h, h] { m.vertices.append(MeshBuilder.vertex(q + Vec3(0, y, 0), Vec3(0, 0, f), .init(c, .fabric, sway: 0.25 + 0.75 * u))) } }
                let q = UInt32(i * 4); m.indices += f > 0 ? [q, q + 2, q + 1, q + 1, q + 2, q + 3] : [q, q + 1, q + 2, q + 1, q + 3, q + 2] }
            b.add(m, t); b.recomputeNormals(from: k)
        }
    }
    /// Pole with three long streamers; the wind lane runs to +X.
    static func laneStreamer() -> MeshBuilder {
        var b = MeshBuilder()
        b.cylinder(bottom: 0.13, top: 0.055, height: 4.7, segments: 8, Tar.timber, .translation(Vec3(0, -0.3, 0))); b.puff(Vec3(repeating: 0.10), 2, Tar.brassy, .translation(Vec3(0, 4.45, 0)))
        for a in 0..<3 { let d = Vec3(cos(Float(a) * 2.1), 0, sin(Float(a) * 2.1)); b.strut(d * 0.55 - Vec3(0, 0.1, 0), Vec3(0, 1.0, 0), 0.08, Tar.black) }
        for (i, y) in [Float(4.15), 3.65, 3.15].enumerated() { b.ring(0.085, 0.03, segments: 10, sides: 4, Tar.line, .translation(Vec3(0, y, 0))); ribbon(&b, Vec3(0.08, y, 0), 3.0 - 0.5 * Float(i), 0.34, i == 1 ? [Tar.sail, Tar.sail * 0.85] : [Tar.rust * 1.1, Tar.rust, Tar.ochre], phase: Float(i) * 1.9) }
        return b.weathered(0.3)
    }
    /// Small box kite on the wind, with a long tail; flies towards +X.
    static func laneKite() -> MeshBuilder {
        var b = MeshBuilder()
        let c = [Vec2(0, 0.42), Vec2(0.42, 0), Vec2(0, -0.42), Vec2(-0.42, 0)]
        for i in 0..<4 { let p = c[i], q = c[(i + 1) % 4]; b.strut(Vec3(-0.75, p.x, p.y), Vec3(0.75, p.x, p.y), 0.035, Tar.timber)
            for (x, tone) in [(Float(-0.72), Tar.rust), (0.26, Tar.sail)] { b.cloth(Vec3(x, p.x, p.y), Vec3(x, q.x, q.y), Vec3(x + 0.46, q.x, q.y), Vec3(x + 0.46, p.x, p.y), belly: 0.01, cells: 2, color: { _ in tone * (0.85 + 0.08 * Float(i)) }) } }
        for x in [Float(-0.5), 0.5] { b.strut(Vec3(x, 0.42, 0), Vec3(x, -0.42, 0), 0.025, Tar.timber); b.strut(Vec3(x, 0, 0.42), Vec3(x, 0, -0.42), 0.025, Tar.timber) }
        ribbon(&b, Vec3(0.75, 0, 0), 3.2, 0.24, [Tar.ochre, Tar.sail, Tar.ochre, Tar.rust], phase: 0.6)
        return b.weathered(0.25)
    }
    /// Regatta mark: a striped float bag in a net, pennant above, sinker below; rides the air at its pivot.
    static func regattaBuoy() -> MeshBuilder {
        var b = MeshBuilder()
        b.gasbag(0.95, 0.80, gores: 12, bands: 5, fine: (3, 2), full: 0.5, seam: 0.05, .rotX(.pi / 2)) { _, j in j == 2 ? Tar.sail : Tar.rust * (0.92 + 0.05 * Float(j)) }
        for i in 0..<6 { let a = Float(i) / 6 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)); b.tube((0...8).map { let u = -0.95 + 1.87 * Float($0) / 8, r = MeshBuilder.bagRadius(u, 0.80, 0.5) + 0.02; return d * r + Vec3(0, u * 0.95, 0) }, radii: [0.02], segments: 4, Tar.line); b.rope(d * 0.25 - Vec3(0, 0.88, 0), Vec3(0, -1.5, 0), 0.018) }
        b.ring(0.82, 0.045, segments: 24, sides: 5, Tar.line, .translation(Vec3(0, 0.0, 0)))
        b.strut(Vec3(0, 0.85, 0), Vec3(0, 2.6, 0), 0.05, Tar.timber); b.cloth(Vec3(0.03, 2.55, 0), Vec3(0.03, 2.0, 0), Vec3(1.15, 2.22, 0.1), Vec3(1.15, 2.33, 0.1), belly: 0.07, sway: 0.7, cells: 5, color: { q in Int(q.y * 5) % 2 == 0 ? Tar.ochre : Tar.pitch * 1.4 })
        b.rope(Vec3(0, -1.5, 0), Vec3(0, -2.6, 0), 0.03); b.lathe([Vec2(0, -3.05), Vec2(0.20, -2.95), Vec2(0.24, -2.75), Vec2(0.10, -2.58), Vec2(0, -2.56)], segments: 10, Tar.irony); b.hangingLamp(Vec3(0, -1.55, 0), 0.8)
        return b.weathered(0.35)
    }
    /// Regatta gate: two masts on float bags with bunting between; the course runs along Z through an opening 7 m wide.
    static func regattaGate() -> MeshBuilder {
        var b = MeshBuilder()
        for s in [Float(-1), 1] {
            let x = 4 * s
            b.gasbag(1.7, 0.78, gores: 12, bands: 6, fine: (3, 2), full: 0.5, .translation(Vec3(x, 0, 0))) { g, j in (j + g / 6) % 2 == 0 ? Tar.rust : Tar.sail * 0.95 }
            for z in [Float(-0.8), 0.5] { b.ring(MeshBuilder.bagRadius(-z / 1.7, 0.78, 0.5) + 0.02, 0.035, segments: 18, sides: 4, .init(Tar.pitch, .leather), .translation(Vec3(x, 0, z)) * .rotX(.pi / 2)) }
            b.box(Vec3(0.5, 0.14, 1.6), bevel: 0.03, Tar.timber, .translation(Vec3(x, 0.80, 0))); b.cylinder(bottom: 0.12, top: 0.06, height: 5.4, segments: 8, Tar.timber, .translation(Vec3(x, 0.8, 0)))
            for z in [Float(-0.7), 0.7] { b.rope(Vec3(x, 4.6, 0), Vec3(x, 0.85, z), 0.02) }; b.puff(Vec3(repeating: 0.12), 2, Tar.brassy, .translation(Vec3(x, 6.25, 0))); b.hangingLamp(Vec3(x - 0.35 * s, 3.3, 0), 1.2); b.strut(Vec3(x, 3.38, 0), Vec3(x - 0.42 * s, 3.42, 0), 0.05, Tar.timber)
        }
        func line(_ u: Float) -> Vec3 { Vec3(-4 + 8 * u, 5.95 - 3.0 * u * (1 - u), 0) }
        b.tube((0...16).map { line(Float($0) / 16) }, radii: [0.03], segments: 5, Tar.line)
        for i in 0..<13 { let p = line((Float(i) + 0.6) / 13.6), q = line((Float(i) + 1.25) / 13.6), m = (p + q) * 0.5, c = [Tar.rust, Tar.sail, Tar.teal * 1.2, Tar.ochre][i % 4]
            b.cloth(p, q, Vec3(m.x + 0.05, m.y - 0.62, 0.02), Vec3(m.x - 0.05, m.y - 0.62, 0.02), belly: 0.03, sway: 0.5, cells: 2, color: { _ in c }) }
        return b.weathered(0.4)
    }

    // MARK: Birds

    /// Gale tern: slate back, pale breast, windswept crest; stands on y 0, faces -Z.
    private static func tern(_ b: inout MeshBuilder, flying: Bool, _ t: T) {
        let k = b.mark, slate = Tar.slate * 0.95, pale = Pal.hex(0xCDC4B2)
        let body = flying ? T.translation(.zero) : T.translation(Vec3(0, 0.27, 0)) * .rotX(0.35)
        b.puff(Vec3(0.105, 0.11, 0.21), 4, .init(pale, .hair), body) { d in 1 - 0.22 * max(d.z, 0) }
        b.puff(Vec3(0.080, 0.078, 0.085), 3, .init(pale, .hair), .translation(flying ? Vec3(0, 0.05, -0.20) : Vec3(0, 0.44, -0.14)))
        let h = flying ? Vec3(0, 0.05, -0.20) : Vec3(0, 0.44, -0.14)
        b.puff(Vec3(0.070, 0.05, 0.080), 2, .init(slate * 0.55, .hair), .translation(h + Vec3(0, 0.040, 0.012)))
        for (i, x) in [Float(-0.02), 0.02, 0].enumerated() { b.spike(h + Vec3(x, 0.06, 0.02), h + Vec3(x * 1.8, 0.10 + 0.02 * Float(i), 0.15 + 0.02 * Float(i)), 0.022, rings: 1, segments: 4, .init(slate * 0.55, .hair)) }
        b.spike(h + Vec3(0, -0.005, -0.06), h + Vec3(0, -0.03, -0.20), 0.026, rings: 2, segments: 5, .init(Tar.ochre * 1.2, .matte)); for x in [Float(-0.064), 0.064] { b.puff(Vec3(repeating: 0.013), 1, .init(Vec3(repeating: 0.05), .eye), .translation(h + Vec3(x, 0.012, -0.04))) }
        for s in [Float(-1), 1] {
            if flying { b.limb([Vec3(0.05 * s, 0.05, -0.02), Vec3(0.32 * s, 0.15, -0.06), Vec3(0.72 * s, 0.10, 0.10)], [0.085, 0.10, 0.01], steps: 6, segments: 6, flat: 0.22, side: Vec3(0, 0, 1), .init(slate, .hair)) }
            else { b.puff(Vec3(0.030, 0.085, 0.215), 3, .init(slate, .hair), .translation(Vec3(0.098 * s, 0.285, 0.05)) * .rotX(0.32)); b.limb([Vec3(0.04 * s, 0.18, 0.01), Vec3(0.04 * s, 0.01, 0)], [0.012], steps: 1, segments: 4, .init(Tar.ochre, .matte)); b.box(Vec3(0.05, 0.012, 0.09), bevel: 0, .init(Tar.ochre, .matte), .translation(Vec3(0.04 * s, 0.006, -0.02))) }
            b.blade(0.24, [0.045, 0.04, 0.012], .init(slate * 0.8, .hair), .translation(flying ? Vec3(0.03 * s, 0.01, 0.17) : Vec3(0.03 * s, 0.21, 0.17)) * .rotY(0.18 * s) * .rotX(flying ? .pi / 2 : 1.85))
        }
        for i in k..<b.mark { let v = b.mesh.vertices[i]; b.mesh.vertices[i].position = Vec4(t.point(v.position.xyz), v.position.w); b.mesh.vertices[i].normal = Vec4(t.direction(v.normal.xyz).unit, v.normal.w) }
    }
    static func ternStanding() -> MeshBuilder { var b = MeshBuilder(); tern(&b, flying: false, .identity); return b }
    static func ternGliding() -> MeshBuilder { var b = MeshBuilder(); tern(&b, flying: true, .identity); return b }
    /// Two worn mooring posts lashed together, a tern on each.
    static func ternPosts() -> MeshBuilder {
        var b = MeshBuilder()
        pile(&b, 0, 0, top: 1.45, bottom: -0.6, 0.17); pile(&b, 0.42, 0.18, top: 1.0, bottom: -0.6, 0.16); b.ring(0.40, 0.045, segments: 18, sides: 5, Tar.line, .translation(Vec3(0.2, 0.7, 0.08)) * .scale(Vec3(1, 1, 0.65)))
        var out = b.weathered(0.3)
        tern(&out, flying: false, .trs(Vec3(0, 1.52, 0), yaw: 0.3)); tern(&out, flying: false, .trs(Vec3(0.42, 1.07, 0.18), yaw: -1.2, scale: Vec3(repeating: 0.92)))
        return out
    }

    /// Trestle under a pier. The struts are plain boxes: it is always seen from some way off, and often.
    static func pierTrestle() -> MeshBuilder {
        var b = MeshBuilder(); let h: Float = 48, n = 10, beam = MeshBuilder.Paint(Tar.pitch * 1.15, .wood), thin = MeshBuilder.Paint(Tar.beam, .wood)
        func half(_ y: Float) -> Float { 1.6 * (1 + 0.05 * y) }
        func bar(_ p: Vec3, _ q: Vec3, _ w: Float, _ paint: MeshBuilder.Paint, _ t: simd_float4x4 = .identity) { b.tube([p, q], radii: [w * 0.62], segments: 4, paint, t) }
        for x in [Float(-1), 1] { for z in [Float(-1), 1] { bar(Vec3(x * half(0), 0, z * half(0)), Vec3(x * half(h), -h, z * half(h)), 0.30, beam) } }
        for k in 0..<n { for a in 0..<4 {
            let y0 = h * Float(k) / Float(n) + 0.3, y1 = h * Float(k + 1) / Float(n), r = simd_float4x4.rotY(Float(a) * .pi / 2)
            bar(Vec3(-half(y0), -y0, half(y0)), Vec3(half(y1), -y1, half(y1)), 0.20, thin, r); bar(Vec3(-half(y1), -y1, half(y1)), Vec3(half(y1), -y1, half(y1)), 0.24, thin, r)
        } }
        return b
    }
}
