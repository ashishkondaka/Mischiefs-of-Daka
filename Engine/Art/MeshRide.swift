import Foundation
import simd

/// Joints and sizes of the rides, in ride space: origin on the ground under the middle, -Z forward. Meshes, poses and physics share them.
nonisolated enum RideShape {
    // Bike
    static let wheel: Float = 0.29, frontHub = Vec3(0, 0.29, -0.52), rearHub = Vec3(0, 0.29, 0.44), head = Vec3(0, 0.62, -0.35)
    static let crank = Vec3(0, 0.30, 0.04), crankArm: Float = 0.10, pedalOut: Float = 0.115, saddle = Vec3(0, 0.640, 0.215)
    static let grip = Vec3(0.205, 0.860, -0.165)
    // Board
    static let hover: Float = 0.35, stance = (front: Vec3(0.01, 0, -0.21), back: Vec3(0.0, 0, 0.22)), vane = Vec3(0.13, -0.05, 0.50)
    // Skiff
    static let skiffWheel: Float = 0.19, bowHub = Vec3(0, 0.19, -0.94), sternHub = Vec3(0.60, 0.19, 0.34), mast = Vec3(0, 0.30, -0.34)
    static let bench = Vec3(0, 0.30, 0.34), tiller = Vec3(0.16, 0.50, 0.16), sheet = Vec3(-0.17, 0.55, 0.10), footrest = Vec3(0.10, 0.25, -0.07)
    // Sled
    static let sledFoot = Vec3(0.13, 0.115, 0.50), hoop = Vec3(0.150, 0.745, 0.235)
    /// Where Daka's staff lies while both hands are busy: grip and direction. The lantern hangs out in front.
    static func staff(_ k: RideKind) -> (at: Vec3, up: Vec3) {
        switch k {
        case .bike, .hoverboard: (Vec3(0.105, 0.665, -0.33), Vec3(0.02, 0.44, -0.90).unit)
        case .skiff: (Vec3(0.20, 0.53, -0.72), Vec3(0.02, 0.36, -0.93).unit)
        case .sled: (Vec3(0.20, 0.58, -0.42), Vec3(0.02, 0.46, -0.89).unit)
        }
    }
}

nonisolated private extension MeshBuilder {
    /// Whittled wood: the knife leaves flat strokes.
    mutating func whittle(from k: Int, _ depth: Float = 0.10) {
        for i in k..<mark {
            let p = mesh.vertices[i].position.xyz, s = 1 + depth * (Noise.value(Vec3(p.x * 19, p.y * 31, p.z * 9)) + 0.5 * Noise.value(p * 47))
            mesh.vertices[i].color *= Vec4(s, s, s * 0.98, 1)
        }
    }
    /// Cord wound round a bar.
    mutating func binding(_ a: Vec3, _ b: Vec3, _ r: Float, _ turns: Int, _ paint: Paint) {
        for i in 0..<turns {
            let p = lerp(a, b, (Float(i) + 0.5) / Float(turns))
            ring(r, r * 0.22, segments: 10, sides: 5, paint, .translation(p) * simd_float4x4(simd_quatf(from: .up, to: (b - a).unit)))
        }
    }
    mutating func spokes(_ n: Int, from r0: Float, to r1: Float, _ w: Float, _ paint: Paint) {
        for i in 0..<n {
            let a = Float(i) / Float(n) * 2 * .pi, d = Vec3(0, cos(a), sin(a)), s: Float = i % 2 == 0 ? 0.018 : -0.018
            limb([d * r0 + Vec3(s, 0, 0), d * (r0 + r1) * 0.5 + Vec3(s * 0.6, 0, 0), d * r1], [w * 0.9, w * 1.35, w * 0.8], steps: 3, segments: 7, flat: 0.6, paint)
        }
    }
}

nonisolated extension MeshLibrary {
    private static let ash = Pal.hex(0xB98A56), ashDark = Pal.hex(0x7A5230), leatherTone = Pal.hex(0x6E3F28)

    // MARK: Bike

    static func rideWheel() -> MeshBuilder {
        var b = MeshBuilder(); let r = RideShape.wheel, side = simd_float4x4.rotZ(.pi / 2)
        b.ring(r - 0.020, 0.022, segments: 32, sides: 8, .init(Pal.hex(0x3A2C28), .leather), side)
        var k = b.mark; b.ring(r - 0.048, 0.017, segments: 32, sides: 7, flat: 1.5, .init(ash, .wood), side); b.whittle(from: k)
        k = b.mark; b.spokes(10, from: 0.03, to: r - 0.055, 0.0095, .init(ash * 1.06, .wood)); b.whittle(from: k)
        b.cylinder(bottom: 0.036, top: 0.036, height: 0.085, segments: 14, .init(Pal.brassDark, .metal), side * .translation(Vec3(0, -0.0425, 0)))
        for s in [Float(-1), 1] { b.ellipsoid(Vec3(0.014, 0.024, 0.024), rings: 6, segments: 10, .init(Pal.brass, .metal), .translation(Vec3(s * 0.045, 0, 0))) }
        for i in 0..<10 { let a = (Float(i) + 0.5) / 10 * 2 * .pi; b.bead(0.006, .init(Pal.brassLight, .metal), .translation(Vec3(0, cos(a), sin(a)) * (r - 0.064))) }
        return b
    }

    static func rideBike() -> MeshBuilder {
        var b = MeshBuilder()
        let head = RideShape.head, crank = RideShape.crank, hub = RideShape.rearHub, seat = RideShape.saddle, wood = MeshBuilder.Paint(ash, .wood)
        // One bent branch from the steering head to the crank, a second from the saddle down, a fork round the back wheel.
        var k = b.mark
        b.limb([head + Vec3(0, 0.03, 0.01), Vec3(0, 0.50, -0.20), Vec3(0, 0.355, -0.06), crank], [0.036, 0.040, 0.036, 0.040], steps: 12, segments: 10, flat: 0.82, wood)
        b.limb([head + Vec3(0, 0.065, 0.01), Vec3(0, 0.625, -0.13), Vec3(0, 0.545, 0.06), Vec3(0, 0.47, 0.17)], [0.028, 0.026, 0.024, 0.028], steps: 10, segments: 9, wood)
        b.limb([crank, Vec3(0, 0.44, 0.13), seat - Vec3(0, 0.045, 0.005)], [0.032, 0.027, 0.022], steps: 6, segments: 9, wood)
        for s in [Float(-1), 1] {
            b.limb([crank + Vec3(s * 0.02, 0, 0.02), Vec3(s * 0.058, 0.285, 0.18), hub + Vec3(s * 0.062, 0, 0)], [0.022, 0.018, 0.020], steps: 7, segments: 8, wood)
            b.limb([Vec3(s * 0.018, 0.475, 0.17), Vec3(s * 0.060, 0.42, 0.30), hub + Vec3(s * 0.062, 0.01, 0)], [0.017, 0.015, 0.018], steps: 7, segments: 8, wood)
            b.limb([Vec3(s * 0.055, 0.44, 0.27), Vec3(s * 0.095, 0.625, 0.36), Vec3(s * 0.095, 0.635, 0.66)], [0.011, 0.011, 0.011], steps: 8, segments: 7, .init(ash * 0.9, .wood))
            b.limb([Vec3(s * 0.095, 0.632, 0.58), hub + Vec3(s * 0.070, 0.02, 0.01)], [0.010, 0.010], steps: 1, segments: 6, .init(ash * 0.9, .wood))
            b.ellipsoid(Vec3(0.016, 0.026, 0.026), rings: 6, segments: 10, .init(Pal.brass, .metal), .translation(hub + Vec3(s * 0.076, 0, 0)))
        }
        b.whittle(from: k)
        // Bindings where the branches meet, as the maker had no nails.
        let cord = MeshBuilder.Paint(Pal.rope, .fabric)
        b.binding(Vec3(0, 0.44, 0.155), Vec3(0, 0.50, 0.175), 0.031, 4, cord); b.binding(Vec3(0, 0.345, -0.045), Vec3(0, 0.40, -0.10), 0.041, 4, cord)
        b.binding(head - Vec3(0, 0.050, 0.004), head + Vec3(0, 0.075, 0.012), 0.043, 3, .init(Pal.brassDark, .metal))
        // Mudguard, with a painted leaf at its end.
        k = b.mark
        let arc = (0...10).map { i -> Vec3 in let a = lerp(-0.75, 1.75, Float(i) / 10); return hub + Vec3(0, cos(a), sin(a)) * (RideShape.wheel + 0.032) }
        b.limb(arc, [0.044, 0.050, 0.036], steps: 10, segments: 8, flat: 0.16, side: Vec3(1, 0, 0), .init(Pal.tealDark, .wood)); b.mottle(from: k, 0.10, frequency: 14)
        // Rack with slats and a rolled blanket under two straps.
        for i in 0..<4 { b.softBox(Vec3(0.20, 0.014, 0.036), round: 0.005, .init(ash * (0.9 + 0.05 * Float(i % 2)), .wood), .translation(Vec3(0, 0.648, 0.40 + Float(i) * 0.078))) }
        k = b.mark
        b.limb([Vec3(-0.17, 0.715, 0.53), Vec3(0, 0.712, 0.53), Vec3(0.17, 0.715, 0.53)], [0.060, 0.065, 0.060], steps: 8, segments: 14, .init(Pal.coral * 0.82, .fabric))
        b.blend(from: k, Pal.cream) { p, _ in smoothstep01((abs(abs(p.x) - 0.115) - 0.013) / -0.004) }
        for s in [Float(-1), 1] { b.ring(0.068, 0.007, segments: 16, sides: 5, flat: 2, .init(leatherTone, .leather), .translation(Vec3(s * 0.062, 0.712, 0.53)) * .rotZ(.pi / 2)) }
        // Saddle: stitched leather on two coil springs.
        k = b.mark
        b.blob(Vec3(-0.12, 0.555, 0.045), Vec3(0.12, 0.695, 0.365), cell: 0.014, .init(leatherTone, .leather)) { p in
            let q = p - seat, wide = lerp(0.028, 0.088, smoothstep01((q.z + 0.10) / 0.16)), dip = 0.012 * cos(clamp(q.z / 0.14, -1, 1) * .pi / 2)
            return Sdf.join(Sdf.ball(q, Vec3(0, -0.022 - dip, 0.060), Vec3(0.090, 0.032, 0.075)), Sdf.capsule(q, Vec3(0, -0.026, 0.05), Vec3(0, -0.022, -0.125), min(wide, 0.045), 0.020), 0.04)
        }
        b.ramp(from: k, leatherTone * 0.55, leatherTone * 1.15, 0.585, 0.645)
        for s in [Float(-1), 1] { for i in 0..<4 { b.ring(0.016, 0.004, segments: 10, sides: 5, .init(Pal.iron, .metal), .translation(Vec3(s * 0.045, 0.563 + Float(i) * 0.012, 0.275))) } }
        // Chain, a little slack underneath. The wheels at its ends turn with crank and hub.
        for y in [Float(1), -1] {
            let n = 15
            for i in 0..<n {
                let u = (Float(i) + 0.5) / Float(n), z = lerp(crank.z, hub.z, u), r = lerp(0.056, 0.030, u), sag = y < 0 ? 0.018 * sin(u * .pi) : 0
                b.box(Vec3(0.010, 0.013, 0.021), bevel: 0.003, .init(Pal.iron * (i % 2 == 0 ? 1.1 : 0.8), .metal), .translation(Vec3(0.050, lerp(crank.y, hub.y, u) + y * r - sag, z)) * .rotX(y * 0.06))
            }
        }
        b.ring(0.030, 0.006, segments: 12, sides: 5, .init(Pal.iron, .metal), .translation(hub + Vec3(0.050, 0, 0)) * .rotZ(.pi / 2))
        // Leather loops for the staff.
        let s = RideShape.staff(.bike)
        for u in [Float(-0.30), 0.14] { b.ring(0.030, 0.006, segments: 12, sides: 5, flat: 2, .init(leatherTone, .leather), .translation(s.at + s.up * u) * simd_float4x4(simd_quatf(from: .up, to: s.up))) }
        b.limb([s.at - s.up * 0.30 + Vec3(-0.03, 0, 0), Vec3(0.05, 0.50, 0.05), Vec3(0.02, 0.50, 0.03)], [0.008, 0.008, 0.008], steps: 4, segments: 6, .init(leatherTone, .leather))
        b.occlude(0.09, strength: 0.55)
        return b
    }

    /// Origin at the steering head.
    static func rideBikeBar() -> MeshBuilder {
        var b = MeshBuilder(); let hub = RideShape.frontHub - RideShape.head, grip = RideShape.grip - RideShape.head, wood = MeshBuilder.Paint(ash, .wood)
        var k = b.mark
        for s in [Float(-1), 1] {
            b.limb([Vec3(s * 0.030, 0.0, 0), Vec3(s * 0.052, -0.10, -0.045), hub + Vec3(s * 0.054, 0.04, 0.012), hub + Vec3(s * 0.054, 0, 0)], [0.020, 0.021, 0.016, 0.017], steps: 9, segments: 9, wood)
            b.limb([Vec3(0, 0.200, 0.002), Vec3(s * 0.09, 0.250, -0.025), Vec3(s * 0.180, 0.258, 0.050), Vec3(grip.x * s, grip.y, grip.z - 0.02), Vec3(grip.x * s * 1.03, grip.y - 0.008, grip.z + 0.055)], [0.018, 0.015, 0.0135, 0.0135, 0.0135], steps: 14, segments: 9, wood)
            b.ellipsoid(Vec3(0.014, 0.024, 0.024), rings: 6, segments: 10, .init(Pal.brass, .metal), .translation(hub + Vec3(s * 0.066, 0, 0)))
        }
        b.limb([Vec3(0, -0.035, 0), Vec3(0, 0.215, 0.004)], [0.026, 0.020], steps: 2, segments: 10, wood); b.whittle(from: k)
        for s in [Float(-1), 1] {
            let a = Vec3(grip.x * s, grip.y, grip.z - 0.03), e = Vec3(grip.x * s * 1.03, grip.y - 0.008, grip.z + 0.062)
            b.limb([a, e], [0.019, 0.0195], steps: 1, segments: 10, .init(leatherTone, .leather)); b.binding(a, e, 0.0195, 7, .init(leatherTone * 0.75, .leather))
        }
        k = b.mark
        let arc = (0...8).map { i -> Vec3 in let a = lerp(-1.05, 0.62, Float(i) / 8); return hub + Vec3(0, cos(a), sin(a)) * (RideShape.wheel + 0.032) }
        b.limb(arc, [0.026, 0.046, 0.042], steps: 8, segments: 8, flat: 0.16, side: Vec3(1, 0, 0), .init(Pal.tealDark, .wood)); b.mottle(from: k, 0.10, frequency: 14)
        // The lamp: a brass acorn with a glowing kernel.
        let lamp = simd_float4x4.translation(Vec3(0, 0.045, -0.135)) * .rotX(-.pi / 2 - 0.10)
        b.limb([Vec3(0, 0.03, -0.01), Vec3(0, 0.045, -0.08)], [0.011, 0.012], steps: 1, segments: 7, .init(Pal.brassDark, .metal))
        b.lathe([Vec2(0, -0.075), Vec2(0.022, -0.072), Vec2(0.040, -0.045), Vec2(0.055, -0.008), Vec2(0.062, 0.022), Vec2(0.066, 0.026), Vec2(0.066, 0.036), Vec2(0.054, 0.038)], segments: 18, .init(Pal.brass, .metal), lamp)
        b.lathe([Vec2(0.055, 0.030), Vec2(0.046, 0.052), Vec2(0.026, 0.068), Vec2(0, 0.073)], segments: 16, .init(Pal.amberLight, .glow, emissive: 2.4), lamp)
        for i in 0..<3 { let a = Float(i) / 3 * 2 * .pi; b.limb([Vec3(cos(a) * 0.060, 0.034, sin(a) * 0.060), Vec3(cos(a) * 0.036, 0.066, sin(a) * 0.036), Vec3(0, 0.079, 0)], [0.0042], steps: 4, segments: 5, .init(Pal.brassDark, .metal), lamp) }
        // The bell, with its thumb lever.
        let bell = simd_float4x4.translation(Vec3(-0.105, 0.274, 0.000)) * .rotZ(0.25)
        b.lathe([Vec2(0.004, 0.004), Vec2(0.034, 0.004), Vec2(0.036, 0.010), Vec2(0.031, 0.026), Vec2(0.017, 0.038), Vec2(0, 0.041)], segments: 16, .init(Pal.brassLight, .metal), bell)
        b.ellipsoid(Vec3(repeating: 0.006), rings: 5, segments: 8, .init(Pal.brassDark, .metal), bell * .translation(Vec3(0, 0.044, 0)))
        b.limb([Vec3(-0.02, 0.006, 0.02), Vec3(-0.045, 0.012, 0.045)], [0.005, 0.007], steps: 1, segments: 6, .init(Pal.iron, .metal), bell)
        b.occlude(0.07, strength: 0.5)
        return b
    }

    static func rideCrank() -> MeshBuilder {
        var b = MeshBuilder(); let side = simd_float4x4.rotZ(.pi / 2), a = RideShape.crankArm
        b.ring(0.052, 0.007, segments: 20, sides: 6, .init(Pal.brassDark, .metal), .translation(Vec3(0.050, 0, 0)) * side)
        for i in 0..<14 { let g = Float(i) / 14 * 2 * .pi; b.box(Vec3(0.008, 0.012, 0.010), bevel: 0.002, .init(Pal.brass, .metal), .translation(Vec3(0.050, cos(g) * 0.060, sin(g) * 0.060)) * .rotX(g)) }
        for i in 0..<5 { let g = Float(i) / 5 * 2 * .pi; b.limb([Vec3(0.05, 0, 0), Vec3(0.050, cos(g) * 0.05, sin(g) * 0.05)], [0.008, 0.005], steps: 1, segments: 6, .init(Pal.brass, .metal)) }
        b.cylinder(bottom: 0.022, top: 0.022, height: 0.15, segments: 12, .init(Pal.iron, .metal), side * .translation(Vec3(0, -0.075, 0)))
        for s in [Float(-1), 1] { b.limb([Vec3(s * 0.072, 0, 0), Vec3(s * 0.080, s * a * 0.55, 0), Vec3(s * 0.080, s * a, 0)], [0.015, 0.011, 0.013], steps: 4, segments: 8, flat: 0.7, .init(ash * 0.9, .wood)) }
        return b
    }
    static func ridePedal() -> MeshBuilder {
        var b = MeshBuilder()
        b.softBox(Vec3(0.080, 0.020, 0.075), round: 0.007, .init(ash, .wood)); b.whittle(from: 0)
        for z in [Float(-0.026), 0.026] { b.box(Vec3(0.082, 0.024, 0.008), bevel: 0.002, .init(Pal.brassDark, .metal), .translation(Vec3(0, 0, z))) }
        return b
    }

    // MARK: Hoverboard

    /// The deck is a pane of an old shop sign, set in brass like a leaded window; below it three lantern coils breathe light.
    static func rideBoard() -> MeshBuilder {
        var b = MeshBuilder()
        // Outline of a long leaf with a blunt tail, seen from above; x right, y forward.
        let half: [(Float, Float)] = [(0.64, 0.02), (0.60, 0.062), (0.50, 0.108), (0.36, 0.145), (0.18, 0.166), (0.00, 0.170), (-0.18, 0.162), (-0.34, 0.146), (-0.48, 0.126), (-0.56, 0.102), (-0.59, 0.060)]
        let edge = half.map { Vec2($0.1, $0.0) } + half.reversed().map { Vec2(-$0.1, $0.0) }, ccw = Array(edge.reversed())
        func rise(_ z: Float) -> Float { 0.085 * powf(max(-z - 0.36, 0) / 0.28, 1.7) + 0.05 * powf(max(z - 0.40, 0) / 0.19, 1.6) }
        func flat(_ m: inout MeshBuilder, _ y: Float) { m.warp(from: 0) { p in Vec3(p.x, p.y + y + rise(p.z), p.z) } }
        let lay = simd_float4x4.rotX(-.pi / 2)
        // Glass.
        var glass = MeshBuilder()
        let inner = ccw.map { $0 * Vec2(0.90, 0.955) }
        var g = MeshData(); let rows = 26
        for i in 0...rows {
            let u = Float(i) / Float(rows), y = lerp(-0.560, 0.610, u); var w: Float = 0
            for j in 0..<(half.count - 1) where half[j].0 * 0.955 >= y && half[j + 1].0 * 0.955 <= y { let a = half[j], c = half[j + 1]; w = lerp(a.1, c.1, (a.0 * 0.955 - y) / max((a.0 - c.0) * 0.955, 1e-4)) * 0.93 }
            for x in [Float(-1), -0.5, 0, 0.5, 1] { g.vertices.append(MeshBuilder.vertex(Vec3(x * w, 0, -y), .up, .init(Pal.hex(0x1F5A63), .crystal, emissive: 0.05))) }
        }
        for i in 0..<UInt32(rows) { for j in 0..<UInt32(4) { let a = i * 5 + j, c = a + 5; g.indices += [a, a + 1, c + 1, a, c + 1, c] } }
        glass.add(g); flat(&glass, -0.004)
        // Faded lettering of no known script, still faintly alight.
        let k = glass.mark
        glass.blend(from: 0, Pal.hex(0xE0A04A), emissive: 0.55) { p, _ in
            let q = Vec2(p.x + 0.02 * sin(p.z * 9), p.z), band = abs(q.x - 0.035 * sin(p.z * 17)) < 0.016 && abs(p.z) < 0.34
            return band ? 1 : 0
        }
        b.add(glass.mesh); _ = k
        for (c, r) in [(Vec3(0, 0, -0.21), Float(0.060)), (Vec3(0, 0, 0.22), 0.060)] {                    // felt pads for the feet
            b.cylinder(bottom: r * 1.25, top: r * 1.15, height: 0.008, segments: 18, .init(Pal.hex(0x35313C), .fabric), .translation(c + Vec3(0, rise(c.z), 0)) * .scale(Vec3(1, 1, 1.25)))
            b.ring(r * 1.22, 0.004, segments: 20, sides: 5, .init(Pal.brassDark, .metal), .translation(c + Vec3(0, rise(c.z) + 0.006, 0)) * .scale(Vec3(1, 1, 1.25)))
        }
        // Brass rim and cames.
        var rim = MeshBuilder()
        let loop = (ccw + [ccw[0], ccw[1]]).map { Vec3($0.x, 0, -$0.y) }
        rim.limb(loop, [0.0165], steps: 64, segments: 8, flat: 1, side: .up, .init(Pal.brass, .metal))
        for z in [Float(-0.40), 0.02, 0.41] { rim.limb([Vec3(-0.135, 0.003, z - 0.03), Vec3(0, 0.004, z), Vec3(0.135, 0.003, z - 0.03)], [0.0065], steps: 4, segments: 6, flat: 0.6, side: Vec3(0, 0, 1), .init(Pal.brassDark, .metal)) }
        for i in 0..<14 { let q = Self.along(loop, Float(i) / 14); rim.ellipsoid(Vec3(repeating: 0.0075), rings: 5, segments: 8, .init(Pal.brassLight, .metal), .translation(q + Vec3(0, 0.014, 0))) }
        flat(&rim, 0); b.add(rim.mesh)
        // Keel: a dark tray that carries the coils.
        var tray = MeshBuilder(); tray.slab(inner, depth: 0.030, bevel: 0.012, .init(Pal.hex(0x3B3E4A), .metal), lay); flat(&tray, -0.026); b.add(tray.mesh)
        for (z, r) in [(Float(-0.27), Float(0.070)), (0.02, 0.088), (0.31, 0.076)] {
            let c = Vec3(0, -0.044, z)
            b.lathe([Vec2(0, -0.030), Vec2(r * 0.55, -0.028), Vec2(r * 0.95, -0.012), Vec2(r, 0.006)], segments: 20, .init(Pal.brassDark, .metal), .translation(c))
            b.ring(r * 0.98, 0.011, segments: 24, sides: 7, .init(Pal.amber, .glow, emissive: 2.0), .translation(c - Vec3(0, 0.004, 0)))
            b.ring(r * 0.50, 0.008, segments: 18, sides: 6, .init(Pal.amberLight, .glow, emissive: 2.4), .translation(c - Vec3(0, 0.029, 0)))
        }
        // A tin tail lamp and the wires somebody soldered in a hurry.
        b.limb([Vec3(0.055, -0.040, -0.20), Vec3(0.100, -0.052, -0.05), Vec3(0.060, -0.045, 0.24)], [0.006], steps: 8, segments: 6, .init(Pal.coralDark, .leather))
        b.limb([Vec3(-0.058, -0.040, -0.20), Vec3(-0.096, -0.055, 0.12), Vec3(-0.055, -0.045, 0.26)], [0.006], steps: 8, segments: 6, .init(Pal.tealDark, .leather))
        b.ellipsoid(Vec3(0.055, 0.014, 0.012), rings: 6, segments: 12, .init(Pal.coral, .glow, emissive: 1.4), .translation(Vec3(0, 0.036, 0.592)))
        return b
    }
    private static func along(_ p: [Vec3], _ u: Float) -> Vec3 { let x = u * Float(p.count - 2), i = Int(x); return lerp(p[i], p[i + 1], x - Float(i)) }

    static func rideVane() -> MeshBuilder {
        var b = MeshBuilder()
        b.slab([Vec2(0, 0.030), Vec2(-0.015, -0.045), Vec2(-0.145, -0.060), Vec2(-0.185, -0.020), Vec2(-0.110, 0.022)], depth: 0.010, bevel: 0.004, .init(Pal.hex(0x2B6F78), .crystal, emissive: 0.15), .rotY(.pi / 2))
        b.limb([Vec3(0, 0.032, 0), Vec3(0, -0.048, 0)], [0.009], steps: 1, segments: 8, .init(Pal.brass, .metal))
        b.limb([Vec3(0, 0.030, 0.002), Vec3(0, 0.024, 0.11), Vec3(0, -0.020, 0.187)], [0.006, 0.005, 0.004], steps: 6, segments: 6, .init(Pal.brass, .metal))
        return b
    }

    // MARK: Skiff

    static func rideSkiffWheel() -> MeshBuilder {
        var b = MeshBuilder(); let r = RideShape.skiffWheel, side = simd_float4x4.rotZ(.pi / 2)
        b.ring(r - 0.020, 0.023, segments: 26, sides: 8, flat: 1.25, .init(Pal.hex(0x463630), .leather), side)
        b.ring(r - 0.046, 0.012, segments: 26, sides: 6, flat: 1.8, .init(ash * 0.9, .wood), side)
        b.spokes(6, from: 0.025, to: r - 0.050, 0.011, .init(ash, .wood)); b.whittle(from: 0)
        b.cylinder(bottom: 0.034, top: 0.034, height: 0.075, segments: 12, .init(Pal.brassDark, .metal), side * .translation(Vec3(0, -0.0375, 0)))
        return b
    }

    static func rideSkiff() -> MeshBuilder {
        var b = MeshBuilder()
        // Clinker hull: five overlapping strakes a side, drawn as bands of a boat shape.
        let n = 22, strakes = 5
        func beam(_ u: Float) -> Float { 0.275 * powf(sin(clamp(u * 0.90 + 0.02, 0, 1) * .pi), 0.62) }                 // u 0 bow ... 1 stern
        func keel(_ u: Float) -> Float { 0.165 + 0.20 * powf(max(0.30 - u, 0) / 0.30, 2) + 0.05 * powf(max(u - 0.75, 0) / 0.25, 2) }
        func rail(_ u: Float) -> Float { 0.375 + 0.12 * powf(max(0.45 - u, 0) / 0.45, 2) + 0.045 * powf(max(u - 0.6, 0) / 0.4, 2) }
        func hull(_ u: Float, _ v: Float, _ s: Float) -> Vec3 { Vec3(s * beam(u) * powf(sin(v * .pi / 2), 0.75), lerp(keel(u), rail(u), powf(v, 1.35)), lerp(-0.98, 0.72, u)) }
        for s in [Float(-1), 1] { for k in 0..<strakes {
            var m = MeshData(); let v0 = Float(k) / Float(strakes), v1 = Float(k + 1) / Float(strakes) + 0.03, tone = Float([0.92, 1.06, 0.97, 1.03, 0.88][k])
            for i in 0...n {
                let u = Float(i) / Float(n), out = Vec3(s, -0.2, 0) * 0.010
                for (v, o) in [(v0, Float(1)), ((v0 + v1) / 2, 0.6), (v1, 0)] { m.vertices.append(MeshBuilder.vertex(hull(u, min(v, 1), s) + out * o, Vec3(s, -0.4, 0), .init(Pal.hex(0x3E6670) * tone, .wood))) }
                for v in [v0, (v0 + v1) / 2, v1] { let p = hull(u, min(v, 1), s); m.vertices.append(MeshBuilder.vertex(Vec3(p.x * 0.93, p.y + 0.008, p.z * 0.985), Vec3(-s, 0.5, 0), .init(ash * tone, .wood))) }
            }
            for i in 0..<UInt32(n) { let a = i * 6, c = a + 6; for j in 0..<UInt32(2) {
                let q: [UInt32] = [a + j, c + j, c + j + 1, a + j, c + j + 1, a + j + 1], w = q.map { $0 + 3 }
                func flip(_ t: [UInt32]) -> [UInt32] { [t[0], t[2], t[1], t[3], t[5], t[4]] }
                m.indices += s > 0 ? flip(q) : q; m.indices += s > 0 ? w : flip(w)
            } }
            var t = MeshBuilder(); t.mesh = m; t.recomputeNormals(); t.whittle(from: 0, 0.08); b.add(t.mesh)
        } }
        func gunwale(_ s: Float) -> [Vec3] { (0...n).map { hull(Float($0) / Float(n), 1, s) + Vec3(0, 0.010, 0) } }
        for s in [Float(-1), 1] { b.limb(gunwale(s), [0.016, 0.020, 0.018], steps: n, segments: 7, .init(ash * 1.05, .wood)) }
        b.limb([hull(0, 1, 1) * Vec3(0, 1, 1) + Vec3(0, 0.09, -0.10), hull(0, 0.6, 1) * Vec3(0, 1, 1) + Vec3(0, 0, -0.02), Vec3(0, 0.20, -0.72), Vec3(0, 0.150, 0), Vec3(0, 0.20, 0.72)], [0.018, 0.024, 0.024, 0.024, 0.018], steps: 18, segments: 8, .init(ash * 0.75, .wood))
        b.ellipsoid(Vec3(repeating: 0.030), rings: 8, segments: 12, .init(Pal.brass, .metal), .translation(Vec3(0, rail(0) + 0.115, -1.09)))
        // Transom, floor boards, bench with a cushion, mast step.
        b.softBox(Vec3(0.17, 0.20, 0.022), round: 0.008, .init(ash * 0.85, .wood), .translation(Vec3(0, 0.355, 0.715)))
        for x in [Float(-0.105), -0.035, 0.035, 0.105] { b.softBox(Vec3(0.064, 0.012, 0.86), round: 0.004, .init(ash * (x > 0 ? 0.95 : 0.88), .wood), .translation(Vec3(x, 0.232, 0.02))) }
        b.softBox(Vec3(0.46, 0.022, 0.20), round: 0.008, .init(ash, .wood), .translation(Vec3(0, 0.262, 0.36)))
        b.softBox(Vec3(0.30, 0.046, 0.18), round: 0.022, cuts: 1, .init(Pal.mustard * 0.8, .fabric), .translation(Vec3(0, 0.292, 0.36)))
        b.softBox(Vec3(0.50, 0.026, 0.12), round: 0.008, .init(ash * 0.9, .wood), .translation(Vec3(0, 0.350, RideShape.mast.z)))
        b.ring(0.034, 0.010, segments: 14, sides: 6, .init(Pal.brassDark, .metal), .translation(Vec3(0, 0.366, RideShape.mast.z)))
        // Outrigger: a sprung plank with the two wheels, and a small fork at the bow.
        let hub = RideShape.sternHub
        b.limb([Vec3(-hub.x + 0.05, hub.y + 0.015, hub.z), Vec3(-0.26, 0.185, hub.z), Vec3(0, 0.155, hub.z), Vec3(0.26, 0.185, hub.z), Vec3(hub.x - 0.05, hub.y + 0.015, hub.z)], [0.020, 0.030, 0.034, 0.030, 0.020], steps: 14, segments: 8, flat: 0.5, side: Vec3(0, 0, 1), .init(ash * 0.8, .wood))
        for s in [Float(-1), 1] {
            b.limb([Vec3(s * 0.24, 0.35, 0.10), Vec3(s * 0.42, 0.27, 0.22), Vec3(s * (hub.x - 0.09), hub.y + 0.03, hub.z)], [0.010], steps: 6, segments: 6, .init(Pal.iron, .metal))
            b.limb([Vec3(s * (hub.x - 0.07), hub.y, hub.z), Vec3(s * (hub.x + 0.05), hub.y, hub.z)], [0.014], steps: 1, segments: 8, .init(Pal.brassDark, .metal))
            b.binding(Vec3(s * 0.30, 0.185, hub.z), Vec3(s * 0.36, 0.187, hub.z), 0.030, 4, .init(Pal.rope, .fabric))
            b.limb([Vec3(s * 0.035, 0.38, -0.80), Vec3(s * 0.045, 0.30, -0.90), RideShape.bowHub + Vec3(s * 0.045, 0, 0)], [0.013], steps: 5, segments: 7, .init(Pal.iron, .metal))
        }
        // A coil of rope and a small locker, so somebody lives with this boat.
        for i in 0..<3 { b.ring(0.060 - Float(i) * 0.006, 0.011, segments: 18, sides: 6, .init(Pal.rope * (1 - 0.05 * Float(i)), .fabric), .translation(Vec3(0.02, 0.250 + Float(i) * 0.018, -0.56))) }
        b.softBox(Vec3(0.16, 0.10, 0.12), round: 0.012, .init(Pal.coralDark * 0.9, .wood), .translation(Vec3(-0.02, 0.29, 0.60)))
        b.softBox(Vec3(0.165, 0.014, 0.125), round: 0.005, .init(Pal.brass, .metal), .translation(Vec3(-0.02, 0.345, 0.60)))
        b.occlude(0.12, strength: 0.6)
        return b
    }

    /// Mast and sail; the pivot is the mast foot at `RideShape.mast`. `side` is where the wind presses the belly to.
    static func rideSail(_ side: Float) -> MeshBuilder {
        var b = MeshBuilder()
        let top: Float = 2.36
        b.limb([.zero, Vec3(0, 1.1, 0), Vec3(0, top - 0.06, 0.05)], [0.030, 0.026, 0.014], steps: 8, segments: 9, .init(ash, .wood)); b.whittle(from: 0)
        // The sail hangs between two spars like a folded wing; its foot is high enough for a head below it.
        func lower(_ u: Float) -> Vec3 { Vec3(0, 0.80 + 0.52 * u - 0.10 * sin(u * .pi), 0.02 + 1.12 * u) }
        func upper(_ u: Float) -> Vec3 { Vec3(0, 0.84 + 1.68 * powf(u, 0.86), 0.02 + 0.44 * u * u) }
        func cloth(_ u: Float, _ v: Float) -> Vec3 {
            var p = lerp(lower(u), upper(u), v); let leech = u * u * 0.16 * sin(v * .pi)                     // hollow trailing edge
            p.z -= leech; p.y -= leech * 0.3
            p.x = side * 0.30 * sin(powf(u, 0.8) * .pi * 0.86) * powf(sin(v * .pi), 0.8); return p
        }
        let n = 22, m = 16
        let patches: [(Vec2, Vec2, Vec3)] = [(Vec2(0.50, 0.33), Vec2(0.13, 0.11), Pal.coral * 0.85), (Vec2(0.74, 0.62), Vec2(0.09, 0.13), Pal.hex(0x5F7E88)), (Vec2(0.80, 0.22), Vec2(0.07, 0.09), Pal.mustard * 0.9), (Vec2(0.36, 0.70), Vec2(0.09, 0.09), Pal.hex(0x8A9A74))]
        for face in [Float(1), -1] {
            var c = MeshData()
            for i in 0...n { for j in 0...m {
                let u = 0.04 + 0.96 * Float(i) / Float(n), v = Float(j) / Float(m), q = Vec2(u, v), seam = abs(fmodf(v * 5 + 0.5, 1) - 0.5)
                var col = Pal.hex(0xD9CBB0) * (0.93 + 0.07 * Noise.value(Vec3(u * 7, v * 9, 3))) * (seam < 0.07 ? 0.86 : 1)
                for (at, size, tone) in patches where abs(q.x - at.x) < size.x && abs(q.y - at.y) < size.y { col = tone * (max(abs(q.x - at.x) / size.x, abs(q.y - at.y) / size.y) > 0.80 ? 0.72 : 1) }
                c.vertices.append(MeshBuilder.vertex(cloth(u, v) + Vec3(face * 0.004, 0, 0), Vec3(face, 0, 0), .init(col, .fabric)))
            } }
            let w = UInt32(m + 1)
            for i in 0..<UInt32(n) { for j in 0..<UInt32(m) { let a = i * w + j, d = a + w; c.indices += face > 0 ? [a, a + 1, d + 1, a, d + 1, d] : [a, d + 1, a + 1, a, d, d + 1] } }
            var t = MeshBuilder(); t.mesh = c; t.recomputeNormals(); b.add(t.mesh)
        }
        b.limb((0...8).map { lower(Float($0) / 8) - Vec3(0, 0.018, 0) }, [0.020, 0.019, 0.014], steps: 8, segments: 8, .init(ash * 0.95, .wood))
        b.limb((0...8).map { upper(Float($0) / 8) + Vec3(0, 0.012, -0.012) }, [0.019, 0.018, 0.012], steps: 8, segments: 8, .init(ash * 0.95, .wood))
        for u in [Float(0.12), 0.32, 0.52, 0.72, 0.92] { b.binding(lower(u) - Vec3(0, 0.018, 0.012), lower(u) + Vec3(0, -0.018, 0.012), 0.024, 2, .init(Pal.rope, .fabric)) }
        for y in [Float(0.78), 0.86, 1.40] { b.ring(0.034, 0.008, segments: 12, sides: 5, .init(Pal.brassDark, .metal), .translation(Vec3(0, y, 0.008))) }
        // Pennant.
        b.slab([Vec2(0, 0.045), Vec2(0, -0.045), Vec2(0.34, 0.004)].reversed().map { Vec2(-$0.x, $0.y) }.reversed(), depth: 0.006, bevel: 0.001, .init(Pal.coral, .fabric, sway: 0.5), .translation(Vec3(0, top - 0.04, 0.06)) * .rotY(.pi / 2))
        return b
    }

    // MARK: Sled

    static func rideSled() -> MeshBuilder {
        var b = MeshBuilder(); let pale = Pal.hex(0xC9B391), copper = Pal.hex(0xB9683F), frost = Pal.hex(0x9FD6EE)
        for s in [Float(-1), 1] {
            // Runner: copper sole with a cold line of light, a pale wooden blade above it, curling up in front.
            let sole: [Vec3] = [Vec3(s * 0.225, 0.028, 0.70), Vec3(s * 0.225, 0.014, 0.45), Vec3(s * 0.225, 0.012, -0.30), Vec3(s * 0.222, 0.055, -0.62), Vec3(s * 0.210, 0.200, -0.82), Vec3(s * 0.190, 0.370, -0.80), Vec3(s * 0.180, 0.420, -0.70), Vec3(s * 0.178, 0.385, -0.64)]
            b.limb(sole, [0.012, 0.013, 0.013, 0.014, 0.013, 0.011, 0.009, 0.010], steps: 30, segments: 8, flat: 1.25, side: Vec3(1, 0, 0), .init(copper, .metal))
            let k = b.mark
            b.limb(sole.prefix(5).map { $0 + Vec3(0, 0.030, $0.z < -0.5 ? 0.028 : 0) }, [0.017, 0.020, 0.020, 0.018, 0.012], steps: 22, segments: 8, flat: 1.2, side: Vec3(1, 0, 0), .init(pale, .wood)); b.whittle(from: k)
            b.limb([Vec3(s * 0.243, 0.030, 0.55), Vec3(s * 0.243, 0.028, -0.30), Vec3(s * 0.240, 0.070, -0.60)], [0.0045], steps: 10, segments: 5, .init(frost, .glow, emissive: 1.3))
            for z in [Float(0.30), -0.02, -0.34] {
                b.limb([Vec3(s * 0.222, 0.050, z), Vec3(s * 0.200, 0.15, z), Vec3(s * 0.175, 0.235, z)], [0.014, 0.012, 0.014], steps: 4, segments: 8, .init(pale * 0.92, .wood))
                b.binding(Vec3(s * 0.185, 0.200, z), Vec3(s * 0.177, 0.230, z), 0.016, 3, .init(Pal.rope, .fabric))
            }
            b.limb([Vec3(s * 0.178, 0.246, 0.36), Vec3(s * 0.178, 0.246, -0.40), Vec3(s * 0.172, 0.300, -0.60), Vec3(s * 0.178, 0.385, -0.655)], [0.015], steps: 14, segments: 8, .init(pale, .wood))
            // Foot plate on the runner's tail.
            b.softBox(Vec3(0.110, 0.016, 0.24), round: 0.006, .init(pale * 0.85, .wood), .translation(Vec3(s * RideShape.sledFoot.x, RideShape.sledFoot.y - 0.010, 0.50)))
            b.limb([Vec3(s * 0.21, 0.050, 0.60), Vec3(s * 0.18, 0.095, 0.58)], [0.012], steps: 1, segments: 6, .init(pale * 0.8, .wood)); b.limb([Vec3(s * 0.21, 0.050, 0.42), Vec3(s * 0.18, 0.095, 0.42)], [0.012], steps: 1, segments: 6, .init(pale * 0.8, .wood))
            for i in 0..<3 { b.box(Vec3(0.100, 0.006, 0.010), bevel: 0.002, .init(copper, .metal), .translation(Vec3(s * RideShape.sledFoot.x, RideShape.sledFoot.y + 0.001, 0.43 + Float(i) * 0.07))) }
        }
        b.limb([Vec3(-0.185, 0.400, -0.79), Vec3(0, 0.430, -0.835), Vec3(0.185, 0.400, -0.79)], [0.013], steps: 6, segments: 8, .init(pale, .wood))
        for i in 0..<6 { b.softBox(Vec3(0.40, 0.016, 0.078), round: 0.006, .init(pale * (i % 2 == 0 ? 1.0 : 0.92), .wood), .translation(Vec3(0, 0.262, 0.31 - Float(i) * 0.128))) }
        // The hoop he holds: one steamed bow from side to side, wrapped where the hands go.
        let h = RideShape.hoop
        let bow = [Vec3(-0.178, 0.25, 0.33), Vec3(-0.185, 0.50, 0.275), Vec3(-h.x - 0.01, h.y - 0.03, h.z), Vec3(0, h.y + 0.035, h.z - 0.03), Vec3(h.x + 0.01, h.y - 0.03, h.z), Vec3(0.185, 0.50, 0.275), Vec3(0.178, 0.25, 0.33)]
        let k = b.mark; b.limb(bow, [0.017, 0.015, 0.014, 0.014, 0.014, 0.015, 0.017], steps: 28, segments: 9, .init(pale, .wood)); b.whittle(from: k)
        for s in [Float(-1), 1] { b.limb([Vec3(s * (h.x + 0.012), h.y - 0.055, h.z + 0.005), Vec3(s * (h.x - 0.012), h.y - 0.008, h.z - 0.002), Vec3(s * (h.x - 0.060), h.y + 0.018, h.z - 0.014)], [0.019], steps: 6, segments: 9, .init(Pal.hex(0x3D4A78), .fabric)) }
        b.limb([Vec3(-0.182, 0.45, 0.285), Vec3(0.182, 0.45, 0.285)], [0.011], steps: 1, segments: 7, .init(pale * 0.9, .wood))
        // Load: a felt blanket roll, a star-stitched cushion and a frost lantern.
        var q = b.mark
        b.softBox(Vec3(0.33, 0.090, 0.36), round: 0.040, cuts: 3, .init(Pal.hex(0x3D4A78), .fabric), .translation(Vec3(0, 0.312, -0.12)))
        b.blend(from: q, Pal.hex(0xE9E3D2)) { p, n in let a = Vec2(p.x, p.z + 0.12), g = atan2(a.y, a.x), r = simd_length(a); return n.y > 0.6 && r < 0.055 + 0.055 * powf(abs(cos(g * 2)), 6) ? 1 : 0 }
        q = b.mark; b.limb([Vec3(-0.17, 0.352, 0.14), Vec3(0, 0.350, 0.14), Vec3(0.17, 0.352, 0.14)], [0.066, 0.070, 0.066], steps: 8, segments: 14, .init(Pal.hex(0x8B4B45), .fabric))
        b.blend(from: q, Pal.hex(0xE3D3B0)) { p, _ in abs(abs(p.x) - 0.12) < 0.012 ? 1 : 0 }
        for s in [Float(-1), 1] { b.ring(0.073, 0.007, segments: 16, sides: 5, flat: 2, .init(leatherTone, .leather), .translation(Vec3(s * 0.07, 0.350, 0.14)) * .rotZ(.pi / 2)) }
        let lamp = Vec3(-0.10, 0.270, -0.42)
        b.cylinder(bottom: 0.045, top: 0.040, height: 0.018, segments: 12, .init(copper, .metal), .translation(lamp)); b.ellipsoid(Vec3(0.034, 0.048, 0.034), rings: 8, segments: 12, .init(frost, .glow, emissive: 1.5), .translation(lamp + Vec3(0, 0.062, 0)))
        b.lathe([Vec2(0.044, 0), Vec2(0.030, 0.018), Vec2(0.010, 0.032), Vec2(0, 0.034)], segments: 12, .init(copper, .metal), .translation(lamp + Vec3(0, 0.106, 0)))
        for i in 0..<4 { let a = Float(i) / 4 * 2 * .pi + 0.4; b.limb([lamp + Vec3(cos(a) * 0.040, 0.01, sin(a) * 0.040), lamp + Vec3(cos(a) * 0.040, 0.11, sin(a) * 0.040)], [0.004], steps: 1, segments: 5, .init(copper, .metal)) }
        // Two small bells on the front bar.
        for s in [Float(-1), 1] { b.lathe([Vec2(0.020, 0), Vec2(0.016, 0.014), Vec2(0.010, 0.026), Vec2(0, 0.029)], segments: 10, .init(Pal.brassLight, .metal), .translation(Vec3(s * 0.05, 0.382, -0.828))) }
        b.occlude(0.10, strength: 0.6, ground: 0.02)
        return b
    }

    // MARK: Along the road

    static func boostStrip() -> MeshBuilder {
        var b = MeshBuilder()
        for s in [Float(-1), 1] { b.softBox(Vec3(0.10, 0.05, 2.9), round: 0.02, .init(Pal.brassDark, .metal), .translation(Vec3(s * 1.62, 0.0, 0))) }
        for i in 0..<3 {
            let z = 0.95 - Float(i) * 0.95, glow = 1.0 + 0.45 * Float(i)
            for s in [Float(-1), 1] {
                b.slab([Vec2(0, 0.40), Vec2(0, -0.02), Vec2(1.42, -0.62), Vec2(1.42, -0.26)].map { Vec2($0.x * s, $0.y) }.reversedIf(s > 0), depth: 0.03, bevel: 0.012, .init(Pal.amber, .glow, emissive: glow), .translation(Vec3(0, 0.012, z)) * .rotX(-.pi / 2))
            }
        }
        return b
    }

    static func rideStand() -> MeshBuilder {
        var b = MeshBuilder()
        var k = b.mark
        b.limb([Vec3(0, -0.2, 0), Vec3(0.015, 0.8, 0), Vec3(0, 1.62, 0)], [0.085, 0.066, 0.060], steps: 8, segments: 10, .init(ash * 0.8, .wood))
        b.limb([Vec3(-0.98, 0.0, 0.05), Vec3(-0.97, 0.38, 0.0), Vec3(-0.80, 0.46, 0), Vec3(0, 0.47, 0)], [0.046, 0.042, 0.038, 0.040], steps: 12, segments: 9, .init(ash * 0.85, .wood)); b.whittle(from: k, 0.16)
        for i in 0..<3 { let a = Float(i) * 2.1 + 0.5; b.puff(Vec3(0.13, 0.08, 0.12), 3, .init(Pal.stone * (0.9 + 0.1 * Float(i % 2)), .stone), .translation(Vec3(cos(a) * 0.14, 0.02, sin(a) * 0.14))) { 1 + 0.12 * Noise.value($0 * 3 + Float(i)) } }
        // A round board with a wheel burnt into it, under a small shingled roof with a lamp.
        k = b.mark
        b.cylinder(bottom: 0.20, top: 0.20, height: 0.035, segments: 22, .init(ash, .wood), .translation(Vec3(0, 1.18, -0.075)) * .rotX(-.pi / 2)); b.whittle(from: k)
        b.ring(0.125, 0.012, segments: 22, sides: 5, flat: 0.5, .init(Pal.tealDark, .wood), .translation(Vec3(0, 1.18, -0.112)) * .rotX(.pi / 2))
        for i in 0..<5 { let a = Float(i) / 5 * 2 * .pi; b.limb([Vec3(0, 1.18, -0.112), Vec3(sin(a) * 0.118, 1.18 + cos(a) * 0.118, -0.112)], [0.010, 0.007], steps: 1, segments: 5, flat: 0.5, .init(Pal.tealDark, .wood)) }
        for s in [Float(-1), 1] { for i in 0..<3 { b.softBox(Vec3(0.24, 0.022, 0.42 - Float(i) * 0.01), round: 0.008, .init(Pal.hex(0x5B6E72) * (0.9 + 0.08 * Float(i)), .wood), .translation(Vec3(s * (0.24 - Float(i) * 0.085), 1.535 + Float(i) * 0.062, -0.02)) * .rotZ(-s * 0.52)) } }
        b.limb([Vec3(0, 1.72, 0.22), Vec3(0, 1.73, -0.26)], [0.026], steps: 1, segments: 7, .init(ash * 0.7, .wood))
        b.ellipsoid(Vec3(0.034, 0.048, 0.034), rings: 7, segments: 10, .init(Pal.amberLight, .glow, emissive: 1.8), .translation(Vec3(0, 1.485, -0.20)))
        b.limb([Vec3(0, 1.60, -0.20), Vec3(0, 1.525, -0.20)], [0.008], steps: 1, segments: 5, .init(Pal.iron, .metal))
        b.occlude(0.2, strength: 0.6)
        return b
    }

    static func stuntRing() -> MeshBuilder {
        var b = MeshBuilder(); let face = simd_float4x4.rotX(.pi / 2)
        b.ring(1, 0.040, segments: 44, sides: 8, .init(Pal.brass, .metal), face); b.ring(0.955, 0.014, segments: 44, sides: 6, .init(Pal.amber, .glow, emissive: 1.8), face)
        for i in 0..<12 {
            let a = Float(i) / 12 * 2 * .pi, d = Vec3(cos(a), sin(a), 0)
            b.ellipsoid(Vec3(repeating: 0.052), rings: 7, segments: 10, .init(i % 3 == 0 ? Pal.amberLight : Pal.hex(0xE8B25A), .glow, emissive: i % 3 == 0 ? 2.6 : 1.3), .translation(d * 1.055))
            b.ring(0.036, 0.012, segments: 10, sides: 5, .init(Pal.brassDark, .metal), .translation(d * 1.022) * simd_float4x4(simd_quatf(from: .up, to: d)))
        }
        return b
    }
    static func trialPost() -> MeshBuilder {
        var b = MeshBuilder()
        b.limb([Vec3(0, -0.3, 0), Vec3(0, 2.6, 0)], [0.055, 0.035], steps: 3, segments: 8, .init(ash, .wood)); b.whittle(from: 0)
        for i in 0..<4 { b.ring(0.058 - Float(i) * 0.002, 0.012, segments: 12, sides: 5, flat: 2.4, .init(i % 2 == 0 ? Pal.coral : Pal.cream, .fabric), .translation(Vec3(0, 0.55 + Float(i) * 0.06, 0))) }
        b.ellipsoid(Vec3(repeating: 0.075), rings: 8, segments: 12, .init(Pal.amberLight, .glow, emissive: 2.0), .translation(Vec3(0, 2.66, 0)))
        b.slab([Vec2(0.03, 0.20), Vec2(0.03, -0.20), Vec2(0.52, -0.13), Vec2(0.38, 0), Vec2(0.52, 0.13)], depth: 0.014, bevel: 0.004, .init(Pal.coral, .fabric, sway: 0.35), .translation(Vec3(0, 2.32, 0)))
        return b
    }
}
nonisolated private extension Array { func reversedIf(_ yes: Bool) -> [Element] { yes ? reversed() : self } }
