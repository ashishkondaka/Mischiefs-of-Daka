import Foundation
import simd

/// What the sled runs of the Skyhearth are built from: half-pipes that follow a road, rooms, way lamps and solid props.
extension TerrainKit {
    /// A part of the observatory kit with its collider.
    mutating func fixture(_ id: MeshID, _ t: simd_float4x4, tint: Vec3 = Vec3(1, 1, 1)) {
        prop(id, t, tint: tint)
        if let s = Observatory.solid(id) { var m = MeshData(); m.append(s, t); addCollider(m) }
    }
    /// The same, standing on the ground.
    mutating func fixture(_ id: MeshID, at p: Vec2, yaw: Float = 0, scale: Float = 1, sink: Float = 0, clear: Float = 0) {
        fixture(id, .trs(on(p, lift: -sink), yaw: yaw, scale: Vec3(repeating: scale)))
        if clear > 0 { keepOut.append(Vec3(p.x, p.y, clear)) }
    }

    /// Way lamps on both sides of a run in turn. They wake with the lamp of guest room `room`, where the run ends.
    mutating func wayLamps(_ r: RideRoad, room: Int, every gap: Float = 15, off: Float = 0.75) {
        let points = r.points(every: gap)
        for (k, p) in points.enumerated().dropFirst().dropLast() {
            let i = min(k * (r.line.count - 1) / (points.count - 1), r.line.count - 1), side: Float = k % 2 == 0 ? 1 : -1, right = r.right(at: i).flat.unit
            let q = p + right * side * (r.width * 0.5 + off); guard let y = ground.sample(q.xz, below: p.y + 3)?.y, abs(y - p.y) < 3 else { continue }
            wayLamp(Vec3(q.x, y - 0.08, q.z), yaw: yawOf(right * -side), room: room)
        }
    }
    mutating func wayLamp(_ p: Vec3, yaw: Float, room: Int) {
        let t = simd_float4x4.trs(p, yaw: yaw); prop(.frostLamp, t)
        let flame = t.point(Observatory.flame(.frostLamp)!.at)
        light(flame, radius: 7.5, color: Vec3(0.20, 0.36, 0.44)); Observatory.track.append(.init(flame: flame, room: room))
        noProps.append(Vec3(p.x, p.z, 0.8))
    }

    /// Half-pipe of blue ice along `r`: a floor of the road's own width, walls `wall` high, a snowy lip. Its ends open out flat into the ground they join.
    mutating func pipe(_ r: RideRoad, wall: Float = 2.5, depth: Float = 3.4) {
        guard r.line.count > 6 else { return }
        open(r)
        let n = r.line.count, f = r.width * 0.5, reach: Float = 2.7
        // Seen in the direction of travel, left to right: outside, lip, wall, floor, wall, lip, outside.
        let half: [(Vec2, Int)] = [(Vec2(0, 0), 0), (Vec2(f * 0.55, 0), 0), (Vec2(f, 0.03), 0)] + (1...6).map { k in let a = Float(k) / 6 * 1.36; return (Vec2(f + reach * sin(a), wall * (1 - cos(a)) / (1 - cos(1.36))), 0) }
            + [(Vec2(f + reach + 0.25, wall + 0.16), 1), (Vec2(f + reach + 0.85, wall + 0.05), 1), (Vec2(f + reach + 1.15, wall - 0.5), 2), (Vec2(f + reach + 0.9, -0.4), 2), (Vec2(f + 0.6, -depth * 0.6), 2), (Vec2(0, -depth), 2)]
        let row = half.reversed().map { (Vec2(-$0.0.x, $0.0.y), $0.1) } + half.dropFirst(), m = row.count
        var at = [Vec3](), from: Float = 0, run = [Float](repeating: 0, count: n)
        for i in 1..<n { from += simd_distance(r.line[i], r.line[i - 1]); run[i] = from }
        for i in 0..<n {
            let c = r.line[i], right = r.right(at: i), ahead = (r.line[min(i + 1, n - 1)] - r.line[max(i - 1, 0)]).unit, up = simd_cross(right, ahead).unit
            let end = min(run[i], from - run[i]), open = smoothstep01((end - 1) / 6), sink = 1 - smoothstep01(end / 3)
            for (q, _) in row {
                let out = max(abs(q.x) - f, 0), rough = q.y < 0 || out > reach + 0.5 ? Noise.value(Vec3(c.x * 0.35 + q.x, q.y, c.z * 0.35)) * 0.35 * open : 0
                at.append(c + right * (q.x + (q.x < 0 ? -rough : rough)) + up * (q.y > 0 ? q.y * open + lerp(-0.05, 0.07, open) : q.y * lerp(0.35, 1, open)) - Vec3(0, sink * (0.12 + 0.12 * min(out, 1)), 0))
            }
        }
        var normals = [Vec3](repeating: .zero, count: at.count)
        for i in 0..<(n - 1) { for k in 0..<(m - 1) {
            let a = i * m + k, b = a + 1, d = a + m, e = d + 1, face = simd_cross(at[b] - at[a], at[d] - at[a]) + simd_cross(at[d] - at[e], at[b] - at[e])
            for j in [a, b, d, e] { normals[j] += face }
        } }
        func part(_ k: Int) -> Int { max(row[k].1, row[k + 1].1) }
        var solid = MeshData()
        for kind in 0...2 {
            var mesh = MeshData(), slot = [Int: UInt32]()
            func corner(_ j: Int) -> UInt32 {
                if let s = slot[j] { return s }
                let p = at[j], nn = normals[j].unit, q = row[j % m].0, grain = 0.5 + 0.5 * Noise.value(Vec3(p.x * 0.5, p.y * 1.4, p.z * 0.5)), high = clamp(q.y / wall, 0, 1)
                let streak = smoothstep01(Noise.value(Vec3(q.x * 2.6, run[j / m] * 0.05, 3)) * 1.6)
                let paint: MeshBuilder.Paint = switch kind {
                case 0: .init(lerp(lerp(Rime.iceDeep, Rime.ice, 0.30 + 0.40 * grain + 0.25 * high), Rime.snow, 0.35 * streak * (1 - high)), .ice)
                case 1: .init(Rime.snow * (0.90 + 0.10 * grain), .snow)
                default: .init(lerp(Rime.iceDeep, Rime.slate, clamp(0.35 + 0.5 * grain - 0.15 * (p.y - r.line[j / m].y), 0, 1)), .stone)
                }
                let s = UInt32(mesh.vertices.count); slot[j] = s; mesh.vertices.append(MeshBuilder.vertex(p, nn, paint)); return s
            }
            for i in 0..<(n - 1) { for k in 0..<(m - 1) where part(k) == kind {
                let a = corner(i * m + k), b = corner(i * m + k + 1), d = corner((i + 1) * m + k), e = corner((i + 1) * m + k + 1); mesh.indices += [a, b, e, a, e, d]
            } }
            addVisual(mesh); if kind < 2 { solid.append(mesh, .identity) }
        }
        addCollider(solid)
    }

    /// Ground of a snowfield: packed snow, no turf.
    @discardableResult mutating func snowfield(_ isle: Isle, glide: Bool = true) -> Isle {
        snowed { $0.isle(isle) }; if glide { snow([isle.center], radius: max(isle.radius.x, isle.radius.y) + 1) }; return isle
    }
    /// A road that stands free, with banks of snow.
    /// Where it runs over an isle it lies a hand above the snow, and its ends sink in.
    mutating func snowRoad(_ r: RideRoad) {
        let ends = [r.line[0], r.line[r.line.count - 1]].filter { e in (ground.sample(e.xz, below: e.y + 1)?.y ?? -100) > e.y - 0.6 }
        snowed(lift: { p in ends.reduce(0.05) { min($0, lerp(-0.24, 0.05, smoothstep01((simd_distance(p.xz, $1.xz) - 2.5) / 5))) } }) { $0.causeway(r) }
        open(r)
    }
    /// Whatever `build` makes of turf and earth turns to snow; rock and ice stay.
    private mutating func snowed(lift: ((Vec3) -> Float)? = nil, _ build: (inout TerrainKit) -> Void) {
        var k = TerrainKit(theme: theme, min: Vec2(-60, -480), max: Vec2(200, -250), seed: rng.next()), l = LevelData(); build(&k); k.finish(into: &l)
        let bright = MeshBuilder.linear(theme.grass), low = MeshBuilder.linear(theme.grassDeep)
        func turn(_ m: MeshData) -> MeshData {
            var m = m
            for i in m.vertices.indices {
                let v = m.vertices[i], s = Surface(rawValue: Int(v.position.w)); 
                if s == .crystal { m.vertices[i].position.w = Float(Surface.ice.rawValue); m.vertices[i].color = Vec4(lerp(MeshBuilder.linear(Rime.iceDeep), MeshBuilder.linear(Rime.ice), 0.45), 0); continue }
                guard s == .grass || s == .matte else { continue }
                let p = v.position.xyz, drift = 0.5 + 0.5 * Noise.fbm(Vec3(p.x * 0.05, 11, p.z * 0.09), octaves: 2), up = smoothstep01((v.normal.y - 0.25) / 0.6)
                m.vertices[i].position.w = Float(Surface.snow.rawValue); m.vertices[i].color = Vec4(lerp(low, bright, clamp(0.35 + 0.65 * drift, 0, 1) * (0.45 + 0.55 * up)), 0)
            }
            return m
        }
        for c in l.chunks {
            var m = turn(c.mesh)
            if let lift { for i in m.vertices.indices { m.vertices[i].position.y += lift(m.vertices[i].position.xyz) } }
            addVisual(m)
        }
        addCollider(turn(l.collision))
    }
}

extension Observatory {
    /// Where a way lamp burns once the lamp of its guest room is lit. Sheet coordinates of the Skyhearth; filled while the level is built.
    struct WayLamp { var flame: Vec3, room: Int }
    static var track: [WayLamp] = []

    /// The nine guest rooms along the runs, in the order of `StoryScene.guests`: where the cell stands and what its open side faces, on the sheet.
    static let lodges: [(at: Vec2, facing: Vec2)] = [
        (Vec2(81.5, -283), Vec2(72, -281)),
        (Vec2(131, -295.5), Vec2(127, -286)),
        (Vec2(143.5, -372.5), Vec2(146, -358)), (Vec2(154.5, -373), Vec2(152, -358)),
        (Vec2(27, -354.4), Vec2(29.5, -343)),
        (Vec2(-27.2, -360), Vec2(-20.5, -368)),
        (Vec2(-22.5, -413), Vec2(-12, -412)),
        (Vec2(27.5, -441), Vec2(24, -431)),
        (Vec2(56, -399.5), Vec2(63, -393))]
    static func lodge(_ i: Int, floor y: Float) -> simd_float4x4 { let l = lodges[i], d = l.facing - l.at; return .trs(Vec3(l.at.x, y, l.at.y), yaw: yawOf(Vec3(d.x, 0, d.y))) }
    /// Where the quest puts the lamp that Daka lights: just inside the door, away from its leaf.
    static let doorstep = Vec3(1.05, 0, -1.05)
}
