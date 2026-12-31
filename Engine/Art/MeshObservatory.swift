import Foundation
import simd

// THE FROZEN OBSERVATORY, art kit of the fourth world. Parts are listed with sizes in MeshID.swift ("The frozen observatory").
//   MeshObservatory       palette, helpers, colliders, where flames go
//   MeshObservatoryClock  the stopped sky clock: ring roads, gears, planets
//   MeshObservatoryHall   dome, walls, telescope, star floor, stairs, pillars
//   MeshObservatoryRooms  nine guest rooms and their nine lamps
//   MeshObservatoryIce    half-pipes, banks, snow, icicles, frost flowers, the sled shed
// Paint is restrained on purpose: by moonlight everything reads as slate and rime, and a lamp brings out what little colour there is.

nonisolated enum Rime {
    static let slate = Pal.hex(0x53656F), slateDark = Pal.hex(0x32424D), slatePale = Pal.hex(0x84969D), snow = Pal.hex(0xD3E0E6), ice = Pal.hex(0x8FBECB), iceDeep = Pal.hex(0x3C7384)
    static let patina = Pal.hex(0x6B827C), patinaDark = Pal.hex(0x434F4D)
    static let oak = Pal.hex(0x6E5341), oakDark = Pal.hex(0x4A382E), linen = Pal.hex(0xC9C0AE), wool = Pal.hex(0x6B4A45), night = Pal.hex(0x1D2C38)
    static let shade = Vec3(0.32, 0.38, 0.50)
    // Metal has no colour of its own and turns black under a night sky. Pale, polished tones with a trace of glow keep it readable until a lamp comes near.
    static let bronze = MeshBuilder.Paint(Pal.hex(0xDCC095), .metal, emissive: 0.075), bronzeDark = MeshBuilder.Paint(Pal.hex(0xA8957B), .metal, emissive: 0.075), steel = MeshBuilder.Paint(Pal.hex(0xBFC9D0), .metal, emissive: 0.060)
}

nonisolated extension MeshBuilder {
    /// Snow and rime on whatever looks up.
    mutating func rime(from k: Int, _ amount: Float = 1, above n0: Float = 0.45, scale: Float = 1.3) {
        let c = Self.linear(Rime.snow)
        for i in k..<mark {
            let v = mesh.vertices[i], m = smoothstep01((v.normal.y - n0) / 0.35 + Noise.value(v.position.xyz * scale) * 0.7 - 0.1) * amount; if m <= 0 { continue }
            mesh.vertices[i].color = Vec4(lerp(v.color.xyz, c, m), v.color.w * (1 - m))
            if m > 0.5, v.position.w == Float(Surface.metal.rawValue) { mesh.vertices[i].position.w = Float(Surface.matte.rawValue) }      // frost is not metal
        }
    }
    /// Patches of verdigris, soot or frost, whatever the colour.
    mutating func patches(from k: Int, _ color: Vec3, _ amount: Float, scale: Float, seed: Float = 0) {
        blend(from: k, color) { p, _ in smoothstep01(0.5 + Noise.fbm(p * scale + seed) * 1.6) * amount }
    }
    /// Icicles along a line, hanging from it.
    mutating func icicles(_ a: Vec3, _ b: Vec3, count: Int, length: ClosedRange<Float>, seed: Int32 = 1, _ t: simd_float4x4 = .identity) {
        for i in 0..<count {
            let h = Noise.hash(Int32(i), seed, 31), g = Noise.hash(Int32(i), seed, 57), l = lerp(length.lowerBound, length.upperBound, h * h), p = lerp(a, b, (Float(i) + 0.2 + 0.6 * g) / Float(count)), r = 0.022 + 0.055 * l
            spike(p + Vec3(0, 0.03, 0), p - Vec3(0, l, 0), r, bend: Vec3(g - 0.5, 0, h - 0.5) * 0.06 * l, rings: l > 0.5 ? 3 : 2, segments: 5, .init(Rime.snow, .crystal), tip: Rime.ice, t)
        }
    }
    /// Extrudes an outline (x right, y up) along frames that look down their own -Z. Closed outlines may run either way round; open ones show their
    /// face to the left of travel, so a floor runs from +x to -x. Corners stay sharp unless `smooth`. Caps want a star-shaped outline.
    mutating func sweep(_ outline: [Vec2], _ frames: [simd_float4x4], closed: Bool = true, smooth: Bool = false, caps: Bool = true, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        var o = outline; let n = o.count
        if closed { var area: Float = 0; for i in 0..<n { let a = o[i], b = o[(i + 1) % n]; area += a.x * b.y - b.x * a.y }; if area < 0 { o.reverse() } }
        let edges = closed ? n : n - 1
        func normal(_ e: Int) -> Vec2 { let d = o[(e + 1) % n] - o[e % n], l = simd_length(d); return l < 1e-6 ? .zero : Vec2(d.y, -d.x) / l }
        var m = MeshData()
        for e in 0..<edges {
            var na = normal(e), nb = na
            if smooth { if closed || e > 0 { na = na + normal((e + n - 1) % n) }; if closed || e < edges - 1 { nb = nb + normal((e + 1) % n) } }
            let base = UInt32(m.vertices.count), a = o[e], b = o[(e + 1) % n]
            for f in frames {
                m.vertices.append(Self.vertex(f.point(Vec3(a.x, a.y, 0)), f.columns.0.xyz * na.x + f.columns.1.xyz * na.y, paint))
                m.vertices.append(Self.vertex(f.point(Vec3(b.x, b.y, 0)), f.columns.0.xyz * nb.x + f.columns.1.xyz * nb.y, paint))
            }
            for j in 0..<UInt32(frames.count - 1) { let a = base + j * 2, b = a + 1, c = a + 2, d = a + 3; m.indices += [a, c, b, b, c, d] }
        }
        if closed && caps {
            let c = o.reduce(.zero, +) / Float(n)
            for (f, s) in [(frames[0], Float(1)), (frames[frames.count - 1], -1)] {
                let base = UInt32(m.vertices.count), nz = f.columns.2.xyz * s
                m.vertices.append(Self.vertex(f.point(Vec3(c.x, c.y, 0)), nz, paint)); for p in o { m.vertices.append(Self.vertex(f.point(Vec3(p.x, p.y, 0)), nz, paint)) }
                for i in 0..<UInt32(n) { let a = base + 1 + i, b = base + 1 + (i + 1) % UInt32(n); m.indices += s > 0 ? [base, a, b] : [base, b, a] }
            }
        }
        mesh.append(m, t)
    }
    /// Bar with a rectangular, chamfered section along frames.
    mutating func bar(_ width: Float, _ height: Float, at c: Vec2 = .zero, chamfer: Float = 0.03, _ frames: [simd_float4x4], caps: Bool = true, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        let x = width / 2, y = height / 2, k = min(chamfer, min(x, y) * 0.8)
        let o = k > 0 ? [Vec2(x, -y + k), Vec2(x, y - k), Vec2(x - k, y), Vec2(-x + k, y), Vec2(-x, y - k), Vec2(-x, -y + k), Vec2(-x + k, -y), Vec2(x - k, -y)] : [Vec2(x, -y), Vec2(x, y), Vec2(-x, y), Vec2(-x, -y)]
        sweep(o.map { $0 + c }, frames, caps: caps, paint, t)
    }
    /// Squared strut from `a` to `b`.
    mutating func brace(_ a: Vec3, _ b: Vec3, _ w: Float, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        let d = b - a, l = d.length; guard l > 0.01 else { return }
        box(Vec3(w, l, w), bevel: w > 0.1 ? w * 0.14 : 0, paint, t * .translation((a + b) * 0.5) * .alignUp(d / l))
    }
    /// Domed rivet, 10 triangles, standing on y = 0.
    mutating func rivet(_ r: Float, _ paint: Paint, _ t: simd_float4x4) { lathe([Vec2(r, 0), Vec2(r * 0.75, r * 0.55), Vec2(0, r * 0.75)], segments: 6, paint, t) }
    /// Four-pointed star lying flat with its top at `y`, for inlays.
    mutating func flatStar(_ r: Float, inner: Float = 0.3, points: Int = 4, y: Float = 0.012, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        var m = MeshData(); let n = points * 2
        m.vertices.append(Self.vertex(Vec3(0, y, 0), .up, paint))
        for i in 0..<n { let a = Float(i) / Float(n) * 2 * .pi, q = i % 2 == 0 ? r : r * inner; m.vertices.append(Self.vertex(Vec3(sin(a) * q, y, cos(a) * q), .up, paint)) }
        for i in 1...UInt32(n) { m.indices += [0, i, i % UInt32(n) + 1] }
        mesh.append(m, t)
    }
    /// Flat strip lying on y with square ends, for inlaid lines.
    mutating func inlay(_ a: Vec3, _ b: Vec3, _ width: Float, y: Float = 0.018, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        let d = (b - a).unit, s = Vec3(d.z, 0, -d.x) * (width / 2), up = Vec3(0, y, 0); var m = MeshData()
        for p in [a + s, a - s, b - s, b + s] { m.vertices.append(Self.vertex(p + up, .up, paint)) }
        m.indices = simd_cross(m.vertices[1].position.xyz - m.vertices[0].position.xyz, m.vertices[2].position.xyz - m.vertices[0].position.xyz).y > 0 ? [0, 1, 2, 0, 2, 3] : [0, 2, 1, 0, 3, 2]
        mesh.append(m, t)
    }
    /// Flat ring band between two radii facing +Y; `from`...`to` in radians, 0 = -Z.
    mutating func band(_ r0: Float, _ r1: Float, from a0: Float = 0, to a1: Float = 2 * .pi, segments: Int = 48, y: Float = 0.018, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        var m = MeshData()
        for i in 0...segments { let a = lerp(a0, a1, Float(i) / Float(segments)), d = Vec3(-sin(a), 0, -cos(a)); for r in [r0, r1] { m.vertices.append(Self.vertex(d * r + Vec3(0, y, 0), .up, paint)) } }
        for i in 0..<UInt32(segments) { let a = i * 2; m.indices += [a, a + 1, a + 3, a, a + 3, a + 2] }
        mesh.append(m, t)
    }
}

/// Frames for `sweep`, colliders for what the hero rides and walks on, and where flames belong.
nonisolated enum Observatory {
    typealias T = simd_float4x4
    static let ringRadius: Float = 24, ringWidth: Float = 4.4, hallRadius: Float = 14, wallHeight: Float = 5

    /// Around the pivot at radius `r`, `a` counted from -Z against the clock (seen from above); +x of the frame points outwards.
    static func arc(_ r: Float, _ a0: Float, _ a1: Float, _ n: Int, y: Float = 0) -> [T] { (0...n).map { .rotY(lerp(a0, a1, Float($0) / Float(n))) * .translation(Vec3(0, y, -r)) * .rotY(.pi / 2) } }
    /// From the pivot along -Z, then turning left by `angle` at radius `r`. Mirror with scale x = -1 for a right turn.
    static func turn(_ r: Float, _ angle: Float, _ n: Int) -> [T] { (0...n).map { .translation(Vec3(-r, 0, 0)) * .rotY(angle * Float($0) / Float(n)) * .translation(Vec3(r, 0, 0)) } }
    static func straight(_ length: Float, _ n: Int) -> [T] { (0...n).map { .translation(Vec3(0, 0, length * (0.5 - Float($0) / Float(n)))) } }
    /// Upright circle around the pivot in the YZ plane, for ribs: `a` = 0 is the horizon towards -Z, .pi / 2 the zenith.
    static func rib(_ r: Float, _ a0: Float, _ a1: Float, _ n: Int) -> [T] { (0...n).map { .rotX(lerp(a0, a1, Float($0) / Float(n))) * .translation(Vec3(0, 0, -r)) * .rotX(.pi / 2) } }

    /// Two frames from -x to +x at half width `w`, for side views whose x runs towards +Z.
    static func across(_ w: Float) -> [T] { [.translation(Vec3(-w, 0, 0)) * .rotY(-.pi / 2), .translation(Vec3(w, 0, 0)) * .rotY(-.pi / 2)] }

    // MARK: Colliders

    /// Parts that hang or carry you with their top at y 0. The renderer darkens what is near y 0 as if it stood in the soil, which is wrong for these.
    static func hangs(_ id: MeshID) -> Bool {
        switch id {
        case .orreryRing, .orrerySun, .orreryArm, .worldBanded, .worldMoon, .worldIce, .ringRoad, .ringRoadBroken, .clockBridge, .gearSmall, .gearLarge, .brokenDome, .skyGlass, .starFloor, .starFloorArc, .starTile, .icicleRow: true
        default: false
        }
    }
    /// Simple solid for a part, in the part's own space: add it with `kit.addCollider`, transformed like the prop. Nil when nothing needs to be solid.
    static func solid(_ id: MeshID) -> MeshData? {
        var b = MeshBuilder(); let p = MeshBuilder.Paint(.zero, .stone)
        switch id {
        case .ringRoad: b.bar(ringWidth, 0.5, at: Vec2(0, -0.25), chamfer: 0, arc(ringRadius, -.pi / 8, .pi / 8, 12), p)
        case .ringRoadBroken: b.bar(ringWidth, 0.5, at: Vec2(0, -0.25), chamfer: 0, arc(ringRadius, -.pi / 8, .pi / 40, 9), p)
        case .clockBridge: b.box(Vec3(3.2, 0.5, 12), bevel: 0, p, .translation(Vec3(0, -0.25, 0)))
        case .gearSmall: b.cylinder(bottom: 1.2, top: 1.2, height: 0.36, segments: 16, p, .translation(Vec3(0, -0.36, 0)))
        case .gearLarge: b.cylinder(bottom: 3.0, top: 3.0, height: 0.5, segments: 24, p, .translation(Vec3(0, -0.5, 0)))
        case .icePipe: b.sweep(pipeInside + pipeOutside, straight(8, 1), caps: false, p)
        case .icePipeTurn: b.sweep(pipeInside + pipeOutside, turn(12, .pi / 4, 8), caps: false, p)
        case .iceBank: b.sweep(bankInside + bankOutside, turn(14, .pi / 4, 8), caps: false, p)
        case .iceKicker: b.sweep(kickerSide, across(2), p)
        case .fallenShutter: b.sweep([Vec2(1.25, 0), Vec2(-1.25, 0), Vec2(-1.25, -0.2), Vec2(1.25, -0.2)], shutterHump, p)
        case .starFloor: b.cylinder(bottom: 6, top: 6, height: 0.5, segments: 32, p, .translation(Vec3(0, -0.5, 0)))
        case .starFloorArc: b.bar(4, 0.5, at: Vec2(0, -0.25), chamfer: 0, arc(8, -.pi / 12, .pi / 12, 4), p)
        case .starTile: b.box(Vec3(4, 0.5, 4), bevel: 0, p, .translation(Vec3(0, -0.25, 0)))
        case .frostStairs: b.sweep([Vec2(2.7, 0), Vec2(-2.7, 2.4), Vec2(-2.7, 0)], across(2), p)
        case .hallWall: b.sweep([Vec2(-0.45, 0), Vec2(0.45, 0), Vec2(0.45, wallHeight), Vec2(-0.45, wallHeight)], arc(hallRadius, -.pi / 12, .pi / 12, 4), p)
        case .hallGate:
            for s in [Float(-1), 1] { b.sweep([Vec2(-0.5, 0), Vec2(0.6, 0), Vec2(0.6, 4.4), Vec2(-0.5, 4.4)], arc(hallRadius, s > 0 ? 0.128 : -.pi / 12, s > 0 ? .pi / 12 : -0.128, 1), p) }          // always a rising angle: a falling one turns the post inside out
        case .frostPillar: b.cylinder(bottom: 0.72, top: 0.58, height: 6, segments: 8, p)
        case .frostPillarBroken: b.cylinder(bottom: 0.72, top: 0.58, height: 2.3, segments: 8, p)
        case .skyGlassMount: b.cylinder(bottom: 3.3, top: 2.9, height: 1.2, segments: 16, p); for s in [Float(-1), 1] { b.box(Vec3(0.7, 6.2, 1.8), bevel: 0, p, .translation(Vec3(1.95 * s, 4.1, 0))) }
        case .orreryColumn: b.cylinder(bottom: 2.7, top: 2.3, height: 1.3, segments: 16, p); b.cylinder(bottom: 0.9, top: 0.7, height: 9, segments: 8, p, .translation(Vec3(0, 1.3, 0)))
        case .ringPier: b.cylinder(bottom: 1.5, top: 1.1, height: 7.4, segments: 8, p)
        case .roomBramwick, .roomGladwyn, .roomLongEdda, .roomLittleEdda, .roomTobit, .roomPlum, .roomRook, .roomMarnie, .roomDaka:
            b.box(Vec3(4.1, 0.4, 3.2), bevel: 0, p, .translation(Vec3(0, -0.2, 0))); b.box(Vec3(4.1, 3.6, 0.35), bevel: 0, p, .translation(Vec3(0, 1.8, 1.42)))
            for s in [Float(-1), 1] { b.box(Vec3(0.36, 3.2, 3.1), bevel: 0, p, .translation(Vec3(1.88 * s, 1.6, 0))) }
            b.box(Vec3(3.4, 0.7, 1.15), bevel: 0, p, .translation(Vec3(0, 0.35, 0.72)))                                  // the bed keeps the hero near the door
        case .sledShed:
            b.box(Vec3(5.0, 0.4, 3.9), bevel: 0, p, .translation(Vec3(0, -0.14, 0)))
            b.box(Vec3(5.2, 3.0, 0.3), bevel: 0, p, .translation(Vec3(0, 1.5, 1.9))); for s in [Float(-1), 1] { b.box(Vec3(0.3, 3.0, 4.0), bevel: 0, p, .translation(Vec3(2.45 * s, 1.5, 0))) }
            b.box(Vec3(5.8, 0.4, 4.6), bevel: 0, p, .translation(Vec3(0, 3.3, 0)))
        case .iceSpires: b.cylinder(bottom: 1.1, top: 0.3, height: 3.2, segments: 8, p)
        default: return nil
        }
        return b.mesh
    }
    // Sections shared by the ice and its colliders; insides run from +x to -x.
    static let pipeInside: [Vec2] = [Vec2(4.0, 2.75), Vec2(3.35, 2.75)] + (0...10).map { i in let a = Float(i) / 10 * .pi, c = cos(a); return Vec2(c * 2.5 + (c > 0 ? 0.75 : -0.75) * min(abs(c) * 6, 1), 2.72 - sin(a) * 2.5) } + [Vec2(-3.35, 2.75), Vec2(-4.0, 2.75)]
    static let pipeOutside: [Vec2] = [Vec2(-4.6, 1.7), Vec2(-5.3, 0), Vec2(5.3, 0), Vec2(4.6, 1.7)]
    /// Banked bend: low on the inside of the turn (-x), climbing to the outside.
    static let bankInside: [Vec2] = [Vec2(3.7, 2.62)] + (0...9).map { i in let u = 1 - Float(i) / 9, x = lerp(-3.0, 3.1, u); return Vec2(x, 0.20 + 2.4 * powf(max(u - 0.12, 0) / 0.88, 2.1)) } + [Vec2(-3.4, 0.36)]
    static let bankOutside: [Vec2] = [Vec2(-4.1, 0), Vec2(5.0, 0), Vec2(4.3, 1.6)]
    /// Seen from the side, x = towards the start: 5 m of run, 1.5 m of kick.
    static let kickerSide: [Vec2] = [Vec2(2.7, 0)] + (0...7).map { i in let u = Float(i) / 7; return Vec2(lerp(2.5, -2.3, u), 0.04 + 1.46 * u * u) } + [Vec2(-2.5, 1.40), Vec2(-2.7, 0)]
    static let shutterHump: [T] = (0...10).map { i in let a = lerp(-0.52, 0.52, Float(i) / 10); return .translation(Vec3(0, 7.8 * (cos(a) - cos(0.52)) + 0.12, -7.8 * sin(a))) * .rotX(-a) }

    // MARK: Flames

    /// Where the flame of a lamp sits, in the lamp's own space, and how large `lanternFlame` should be there.
    static func flame(_ id: MeshID) -> (at: Vec3, scale: Float)? {
        switch id {
        case .lampBramwick: (Vec3(0, 0.17, 0), 0.17)
        case .lampGladwyn: (Vec3(0, 0.16, 0), 0.17)
        case .lampLongEdda: (Vec3(0, 1.02, 0), 0.16)
        case .lampLittleEdda: (Vec3(0, 0.13, 0), 0.10)
        case .lampTobit: (Vec3(0, 0.30, 0), 0.14)
        case .lampPlum: (Vec3(0, 0.09, 0), 0.16)
        case .lampRook: (Vec3(0, 0.12, 0), 0.16)
        case .lampMarnie: (Vec3(0, 0.12, 0), 0.14)
        case .lampDaka: (Vec3(0, 0.17, 0), 0.18)
        case .frostLamp: (Vec3(0, 2.20, -0.52), 0.24)
        default: nil
        }
    }
    /// The bedside spot of each guest room, in the room's own space: stand the guest's lamp here.
    static let bedside = Vec3(1.22, 0.62, 0.86)
    static let rooms: [(room: MeshID, lamp: MeshID)] = [(.roomBramwick, .lampBramwick), (.roomGladwyn, .lampGladwyn), (.roomLongEdda, .lampLongEdda), (.roomLittleEdda, .lampLittleEdda), (.roomTobit, .lampTobit), (.roomPlum, .lampPlum), (.roomRook, .lampRook), (.roomMarnie, .lampMarnie), (.roomDaka, .lampDaka)]
}
