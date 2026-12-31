import Foundation
import simd

// Building for riders. A road is drawn once as a `RideRoad` and then either
//   let r = RideRoad.along([a, b, c], width: 6)
//   kit.causeway(r)                                       // stands free in the air, with verges and rock below, or on trestles
// or shaped into an isle:
//   kit.trails.append(r.trail)                            // before the isle
//   kit.isle(Isle(..., features: [r.feature]))
//   kit.open(r)                                           // tells riders, planting and validator about it
// The numbers that hold for all roads are in `RideRules` and in README.md.

/// Limits for roads on the main path. They sit well inside what every ride can do.
enum RideRules {
    static let minWidth: Float = 4.5, minRadius: Float = 13, maxSlope: Float = 0.30          // rise per metre
    static let giftReach: Float = 3.2                                                         // a gift stand is received from here
    static let maxStep: Float = 0.24                                                          // bump between two points half a metre apart
    static let maxDrive: Float = 14                                                           // between two `.drive` nodes
    /// Widest gap to build on the level: three quarters of what a full hop at cruising speed clears, a tap for the hoverboard.
    static func gap(_ k: RideKind) -> Float { switch k { case .bike: 7; case .hoverboard: 10; case .skiff: 13; case .sled: 6.5 } }
    /// The same for a landing `rise` metres higher (or lower, when negative). nil = too high to land on.
    static func gap(_ k: RideKind, rise: Float) -> Float? { rise > 0.9 ? nil : gap(k) - (rise > 0 ? rise * 3 : max(rise, -8) * 0.5) }
}

extension RideRoad {
    /// A smooth road through `points`, evenly spaced and banked into its curves.
    static func along(_ points: [Vec3], width: Float = 5.5, surface: RideSurface = .earth, lean: Float = 1) -> RideRoad {
        var r = RideRoad(line: even(Curve.smooth(points, steps: 10), 1.8), width: width, surface: surface)
        let n = r.line.count
        var raw = (0..<n).map { i in clamp(-r.bend(at: i) * 2.2 * lean, -0.16, 0.16) }
        for _ in 0..<4 { raw = (0..<n).map { i in (raw[max(i - 1, 0)] + raw[i] * 2 + raw[min(i + 1, n - 1)]) / 4 } }
        for i in 0..<n { raw[i] *= smoothstep01((Float(min(i, n - 1 - i)) - 3) / 6) }           // level where it meets other ground
        r.bank = raw; return r
    }
    private static func even(_ p: [Vec3], _ gap: Float) -> [Vec3] {
        let total = zip(p, p.dropFirst()).reduce(Float(0)) { $0 + simd_distance($1.0, $1.1) }, step = total / max((total / gap).rounded(), 1)
        guard var last = p.first else { return [] }
        var out = [last], need = step
        for q in p.dropFirst() {
            var left = simd_distance(last, q)
            while left >= need, left > 1e-5 { last += (q - last) * (need / left); left -= need; need = step; out.append(last) }
            need -= left; last = q
        }
        if let end = p.last, simd_distance(out[out.count - 1], end) > step * 0.4 { out.append(end) } else if let end = p.last { out[out.count - 1] = end }
        return out
    }
    /// Curvature seen from above, 1/metres, positive to the left; averaged over about 7 m.
    func bend(at i: Int) -> Float {
        let a = line[max(i - 2, 0)], b = line[i], c = line[min(i + 2, line.count - 1)], u = (b - a).flat, v = (c - b).flat
        guard u.length > 0.1, v.length > 0.1 else { return 0 }
        return wrapAngle(yawOf(v) - yawOf(u)) / ((u.length + v.length) * 0.5)
    }
    func slope(at i: Int) -> Float { let d = line[min(i + 1, line.count - 1)] - line[max(i - 1, 0)]; return d.y / max(d.flat.length, 0.01) }
    /// The painted way for `TerrainKit.trails`.
    var trail: Trail { Trail(Curve.resample(line.map(\.xz), spacing: 3), width: width, smooth: false) }
    /// Grades an isle to the road.
    var feature: Isle.Feature { .road(line, width: width + 0.6, blend: 3.5) }
    /// Points at about every `gap` metres, for the route and for things that stand along the road.
    func points(every gap: Float) -> [Vec3] {
        let n = max(Int((length / gap).rounded(.up)), 1); return (0...n).map { line[min($0 * (line.count - 1) / n, line.count - 1)] }
    }
    func right(at i: Int) -> Vec3 {
        let r = yawRight(yawOf(line[min(i + 1, line.count - 1)] - line[max(i - 1, 0)])), b = i < bank.count ? bank[i] : 0
        return r * cos(b) - Vec3(0, sin(b), 0)
    }
}

extension TerrainKit {
    /// Tells riders about a road that is already part of the ground, and keeps planting off it.
    mutating func open(_ r: RideRoad) {
        rides.roads.append(r)
        for p in r.points(every: 1.6) { noProps.append(Vec3(p.x, p.z, r.width * 0.5 + 0.5)) }
    }

    enum RoadStyle { case ridge, boards }
    /// A road that stands free. `.ridge` is a long thin isle with grassy verges; `.boards` are planks on beams with a rope on both sides.
    /// Let both ends reach 3 to 5 m into the ground they join, at its height.
    mutating func causeway(_ r: RideRoad, style: RoadStyle = .ridge, verge: Float = 1.7, depth: Float = 5.5) {
        guard r.line.count > 2 else { return }
        open(r)
        switch style { case .ridge: ridge(r, verge: verge, depth: depth); case .boards: boards(r) }
    }

    private func paint(_ s: RideSurface) -> (color: Vec3, surface: Surface) {
        switch s {
        case .grass: (theme.grass, .grass)
        case .boards: (theme.wood, .wood)
        case .stone, .rail: (theme.stone, .stone)
        case .metal: (theme.stone * 0.7, .metal)
        case .ice: (Vec3(0.66, 0.82, 0.92), .crystal)
        case .snow: (Vec3(0.88, 0.90, 0.95), .matte)
        case .earth, .water, .air: (theme.path, .matte)
        }
    }

    private mutating func ridge(_ r: RideRoad, verge: Float, depth: Float) {
        let n = r.line.count, h = r.width * 0.5, w = h + verge, look = paint(r.surface), seed = r.line[0].x * 0.31 + r.line[0].z * 0.17
        let cut: [Float] = [-w, -h - verge * 0.55, -h - 0.12, -h + 0.25, -h * 0.55, -h * 0.2, h * 0.2, h * 0.55, h - 0.25, h + 0.12, h + verge * 0.55, w]
        // The last metres sink a hand's breadth into the ground they join and take its colour, so nothing pokes through.
        var from = [Float](repeating: 0, count: n), to = from
        for i in 1..<n { from[i] = from[i - 1] + simd_distance(r.line[i], r.line[i - 1]); to[n - 1 - i] = to[n - i] + simd_distance(r.line[n - i], r.line[n - 1 - i]) }
        let join = (0..<n).map { 1 - smoothstep01(min(from[$0], to[$0]) / 3) }
        var top: [[Vec3]] = []
        for i in 0..<n {
            let c = r.line[i], right = r.right(at: i), end = smoothstep01(Float(min(i, n - 1 - i)) / 3)
            top.append(cut.map { x in
                let out = max(abs(x) - h, 0) / verge, wob = x < 0 ? Noise.value(Vec3(c.x * 0.16, seed, c.z * 0.16)) : Noise.value(Vec3(c.x * 0.16, seed + 20, c.z * 0.16))
                let reach = x * (out > 0 ? 1 + out * 0.10 * wob : 1)
                return c + right * reach + Vec3(0, (out > 0 ? 0.10 + 0.08 * wob - 0.16 * out * out : -0.02 * (1 - abs(x) / h)) * end - join[i] * (0.30 + 0.10 * out), 0)
            })
        }
        var road = MeshData(), turf = MeshData(), solid = MeshData()
        let m = cut.count
        var normals = [Vec3](repeating: .zero, count: n * m)
        func at(_ i: Int, _ k: Int) -> Vec3 { top[i][k] }
        for i in 0..<(n - 1) { for k in 0..<(m - 1) {
            let a = at(i, k), b = at(i, k + 1), c = at(i + 1, k + 1), d = at(i + 1, k), f = simd_cross(b - a, d - a) + simd_cross(d - c, b - c)
            for j in [i * m + k, i * m + k + 1, (i + 1) * m + k, (i + 1) * m + k + 1] { normals[j] += f }
        } }
        for i in 0..<n { for k in 0..<m {
            let p = at(i, k), nn = normals[i * m + k].unit, x = abs(cut[k]), rut = smoothstep01(1 - abs(x - h * 0.38) / (h * 0.3)), worn = 0.5 + 0.5 * Noise.value(Vec3(p.x, 7, p.z) * 0.7)
            var c = look.color * (0.80 + 0.20 * worn - 0.10 * rut + 0.05 * Noise.value(p * 2.1))
            if r.surface == .earth { c = lerp(c, theme.pathEdge, smoothstep01((x - h * 0.8) / (h * 0.35)) * 0.8) }
            if r.surface == .earth || r.surface == .grass { c = lerp(c, groundColor(p, nn, 0), smoothstep01((x - h * 0.93) / 0.4)) }
            c = lerp(c, groundColor(p, nn, 0), join[i] * smoothstep01((x - h * 0.25) / (h * 0.45)))
            road.vertices.append(MeshBuilder.vertex(p, nn, .init(c, look.surface)))
            turf.vertices.append(MeshBuilder.vertex(p, nn, .init(r.surface == .snow || r.surface == .ice ? lerp(Vec3(0.90, 0.92, 0.97) * (0.9 + 0.1 * worn), groundColor(p, nn, 0), join[i]) : groundColor(p, nn, 0), r.surface == .snow || r.surface == .ice ? .matte : .grass, emissive: r.surface == .snow || r.surface == .ice ? 0 : theme.glow)))
        } }
        for i in 0..<(n - 1) { for k in 0..<(m - 1) {
            let a = UInt32(i * m + k), b = a + 1, d = a + UInt32(m), c = d + 1, tri = [a, b, c, a, c, d]
            if k >= 2, k <= m - 4 { road.indices += tri } else { turf.indices += tri }
        } }
        addVisual(compact(road)); addVisual(compact(turf))

        // Below the verge: a turf lip, then rock in beds that narrows to a keel.
        let rows: [(t: Float, x: Float)] = [(0, 1), (0.02, 1.05), (0.06, 1.03), (0.12, 0.93), (0.30, 0.86), (0.48, 0.66), (0.70, 0.42), (1, 0.06)]
        func deep(_ i: Int) -> Float { depth * (0.75 + 0.5 * Noise.value(Vec3(r.line[i].x * 0.07, seed + 3, r.line[i].z * 0.07))) * lerp(0.45, 1, smoothstep01(Float(min(i, n - 1 - i)) / 4)) }
        let cold = r.surface == .snow || r.surface == .ice, lip = cold ? Vec3(0.74, 0.78, 0.88) : lerp(theme.lip, theme.grass, 0.4)
        for side in [Float(-1), 1] {
            var rock = MeshData()
            let q = rows.count
            for i in 0..<n {
                let e = side < 0 ? top[i][0] : top[i][m - 1], out = (e - r.line[i]).flat, d = deep(i)
                for (j, row) in rows.enumerated() {
                    let rough = j < 2 ? 0 : Noise.value(Vec3(e.x * 0.45, row.t * d * 0.8 + seed, e.z * 0.45)) * 0.34 + 0.22 * Noise.value(Vec3(e.x * 0.2, Float(j) * 3, e.z * 0.2))
                    rock.vertices.append(MeshBuilder.vertex(Vec3(r.line[i].x, e.y, r.line[i].z) + out * row.x + out.unit * rough - Vec3(0, row.t * d, 0), .up, .init(.one, .stone)))
                }
            }
            for i in 0..<(n - 1) { for j in 0..<(q - 1) {
                let a = UInt32(i * q + j), b = a + 1, c = a + UInt32(q), d = c + 1
                rock.indices += side > 0 ? [a, b, d, a, d, c] : [a, d, b, a, c, d]
            } }
            shade(&rock) { p, nn, v in
                let t = rows[v % q].t, j = v % q
                if j < 4 { return .init(lip * [1, 0.95, 0.72, 0.42][j], cold ? .matte : .grass, emissive: cold ? 0 : theme.glow) }
                return .init(groundColor(p, Vec3(1, 0, 0), 0) * lerp(1.0, 0.55, t), .stone)
            }
            addVisual(rock)
        }
        // Closed ends, for brinks one can see from the air.
        for i in [0, n - 1] {
            var cap = MeshData(); let keel = r.line[i] - Vec3(0, deep(i), 0), out: Vec3 = ((i == 0 ? r.line[0] - r.line[1] : r.line[n - 1] - r.line[n - 2])).flat.unit
            for k in 0..<(m - 1) {
                let a = top[i][k], b = top[i][k + 1], mid = lerp(keel, r.line[i], 0.45), s = UInt32(cap.vertices.count)
                let la = lerp(a, mid, 0.5) - Vec3(0, 0.6, 0), lb = lerp(b, mid, 0.5) - Vec3(0, 0.6, 0)
                for p in [a, b, lb, la, keel] { cap.vertices.append(MeshBuilder.vertex(p, out, .init(p == a || p == b ? theme.lip * 0.8 : groundColor(p, Vec3(1, 0, 0), 0) * 0.8, .stone))) }
                cap.indices += i == 0 ? [s, s + 2, s + 1, s, s + 3, s + 2, s + 3, s + 4, s + 2] : [s, s + 1, s + 2, s, s + 2, s + 3, s + 3, s + 2, s + 4]
            }
            addVisual(cap)
        }
        // Collision: the top and plain sides.
        func quad(_ a: Vec3, _ b: Vec3, _ c: Vec3, _ d: Vec3) {
            let s = UInt32(solid.vertices.count), nn = simd_cross(b - a, c - a).unit
            for p in [a, b, c, d] { solid.vertices.append(MeshBuilder.vertex(p, nn, .init(look.color, look.surface))) }
            solid.indices += [s, s + 1, s + 2, s, s + 2, s + 3]
        }
        let track = [0, 2, 5, 6, 9, 11], drop = Vec3(0, 1.6, 0)
        for i in 0..<(n - 1) {
            for (a, b) in zip(track, track.dropFirst()) { quad(at(i, a), at(i, b), at(i + 1, b), at(i + 1, a)) }
            quad(at(i, 0) - drop, at(i, 0), at(i + 1, 0), at(i + 1, 0) - drop); quad(at(i, m - 1), at(i, m - 1) - drop, at(i + 1, m - 1) - drop, at(i + 1, m - 1))
        }
        quad(at(0, m - 1), at(0, 0), at(0, 0) - drop, at(0, m - 1) - drop); quad(at(n - 1, 0), at(n - 1, m - 1), at(n - 1, m - 1) - drop, at(n - 1, 0) - drop)
        addCollider(solid)
        if r.surface == .earth || r.surface == .grass { verges(r, verge: verge) }
    }
    private func compact(_ m: MeshData) -> MeshData {
        var map = [UInt32](repeating: .max, count: m.vertices.count), o = MeshData()
        for i in m.indices { if map[Int(i)] == .max { map[Int(i)] = UInt32(o.vertices.count); o.vertices.append(m.vertices[Int(i)]) }; o.indices.append(map[Int(i)]) }
        return o
    }
    private func shade(_ m: inout MeshData, _ paint: (Vec3, Vec3, Int) -> MeshBuilder.Paint) {
        var nn = [Vec3](repeating: .zero, count: m.vertices.count), i = 0
        while i + 2 < m.indices.count {
            let a = Int(m.indices[i]), b = Int(m.indices[i + 1]), c = Int(m.indices[i + 2]), p = m.vertices[a].position.xyz, f = simd_cross(m.vertices[b].position.xyz - p, m.vertices[c].position.xyz - p)
            nn[a] += f; nn[b] += f; nn[c] += f; i += 3
        }
        for v in nn.indices { let p = m.vertices[v].position.xyz; m.vertices[v] = MeshBuilder.vertex(p, nn[v].unit, paint(p, nn[v].unit, v)) }
    }
    /// Grass and small growth on both verges.
    private mutating func verges(_ r: RideRoad, verge: Float) {
        for i in 0..<(r.line.count - 1) {
            let right = r.right(at: i), d = r.line[i + 1] - r.line[i]
            for _ in 0..<34 {
                let s: Float = rng.unit() < 0.5 ? -1 : 1, x = r.width * 0.5 + 0.05 + rng.unit() * (verge - 0.1), q = r.line[i] + d * rng.unit() + right * s * x
                guard Noise.value(Vec3(q.x * 0.3, 2, q.z * 0.3)) > -0.45, let g = ground.sample(q.xz, below: q.y + 0.6), abs(g.y - q.y) < 0.6 else { continue }
                let tall = lerp(0.20, 0.52, rng.unit()) * lerp(0.6, 1, (x - r.width * 0.5) / verge), c = groundColor(q, .up, 0) * rng.range(0.88, 1.1)
                blades.append(GrassBlade(positionHeight: Vec4(q.x, g.y - 0.03, q.z, tall), colorYaw: Vec4(MeshBuilder.linear(c), rng.range(0, 2 * .pi))))
            }
        }
    }
    /// Sets things on both sides of a road, `gap` metres apart, `off` metres outside its edge.
    mutating func roadside(_ r: RideRoad, _ ids: [MeshID], every gap: Float, off: ClosedRange<Float> = 0.7...1.3, scale: ClosedRange<Float> = 0.7...1.1, tint: Vec3 = Vec3(1, 1, 1)) {
        guard !ids.isEmpty else { return }
        for (k, p) in r.points(every: gap).enumerated().dropFirst().dropLast() {
            let i = min(k * (r.line.count - 1) / max(Int((r.length / gap).rounded(.up)), 1), r.line.count - 1), s: Float = rng.unit() < 0.5 ? -1 : 1
            let q = p + r.right(at: i) * s * (r.width * 0.5 + rng.range(off.lowerBound, off.upperBound))
            guard ground.sample(q.xz, below: p.y + 0.8) != nil, !keepOut.covers(q.xz) else { continue }
            prop(ids[Int(rng.next() % UInt64(ids.count))], at: q.xz, yaw: rng.range(0, 6.28), scale: rng.range(scale.lowerBound, scale.upperBound), below: p.y + 0.8, tint: tint * rng.range(0.92, 1.06))
        }
    }

    private mutating func boards(_ r: RideRoad) {
        var m = MeshBuilder(), solid = MeshData()
        let look = paint(r.surface), w = r.width + 0.3, thick: Float = 0.16
        var i = 0, along: Float = 0
        while i < r.line.count - 1 {                                          // planks
            let a = r.line[i], b = r.line[i + 1], len = simd_distance(a, b)
            while along < len {
                let p = lerp(a, b, along / len), d = (b - a).unit, right = simd_normalize(lerp(r.right(at: i), r.right(at: i + 1), along / len)), up = simd_cross(right, d).unit
                let long = w * rng.range(0.985, 1.03), t = simd_float4x4(columns: (Vec4(right, 0), Vec4(up, 0), Vec4(-d, 0), Vec4(p - up * thick * 0.5, 1)))
                m.box(Vec3(long, thick, 0.46), bevel: 0, .init(look.color * rng.range(0.80, 1.12), look.surface), t)
                along += 0.5
            }
            along -= len; i += 1
        }
        for s in [Float(-1), 0, 1] {                                           // beams
            let line = r.line.indices.map { r.line[$0] + r.right(at: $0) * s * w * 0.40 - Vec3(0, 0.34, 0) }
            m.tube(line, radii: [0.16], segments: 5, .init(look.color * 0.6, look.surface))
        }
        for (k, p) in r.points(every: 6).enumerated() {                        // posts, cross ties and rope
            let j = min(k * (r.line.count - 1) / max(Int((r.length / 6).rounded(.up)), 1), r.line.count - 1), right = r.right(at: j)
            for s in [Float(-1), 1] {
                let foot = p + right * s * (w * 0.5 + 0.1)
                m.cylinder(bottom: 0.12, top: 0.09, height: 2.7, segments: 7, .init(look.color * 0.72, look.surface), .translation(foot - Vec3(0, 1.7, 0)))
                m.ellipsoid(Vec3(repeating: 0.12), rings: 4, segments: 7, .init(theme.path, .fabric), .translation(foot + Vec3(0, 1.0, 0)))
            }
            m.tube([p + right * (w * 0.5) - Vec3(0, 0.5, 0), p - right * (w * 0.5) - Vec3(0, 1.6, 0)], radii: [0.07], segments: 5, .init(look.color * 0.6, look.surface))
        }
        for s in [Float(-1), 1] {
            let pts = r.points(every: 6), step = max(Int((r.length / 6).rounded(.up)), 1); var rope: [Vec3] = []
            for k in 0..<(pts.count - 1) { for u in 0..<4 {
                let t = Float(u) / 4, j = min(k * (r.line.count - 1) / step, r.line.count - 1), j2 = min((k + 1) * (r.line.count - 1) / step, r.line.count - 1)
                let x = Float(j) + Float(j2 - j) * t, lo = Int(x), q = lerp(r.line[lo], r.line[min(lo + 1, r.line.count - 1)], x - Float(lo))
                rope.append(q + r.right(at: lo) * s * (w * 0.5 + 0.1) + Vec3(0, 0.92 - 0.9 * t * (1 - t), 0))
            } }
            if rope.count > 1 { m.tube(rope, radii: [0.035], segments: 4, .init(theme.path * 0.9, .fabric)) }
        }
        addVisual(m.mesh)
        func quad(_ a: Vec3, _ b: Vec3, _ c: Vec3, _ d: Vec3) {
            let s = UInt32(solid.vertices.count), nn = simd_cross(b - a, c - a).unit
            for p in [a, b, c, d] { solid.vertices.append(MeshBuilder.vertex(p, nn, .init(look.color, look.surface))) }
            solid.indices += [s, s + 1, s + 2, s, s + 2, s + 3]
        }
        for i in 0..<(r.line.count - 1) {
            let a = r.line[i], b = r.line[i + 1], ra = r.right(at: i) * w * 0.5, rb = r.right(at: i + 1) * w * 0.5, h = Vec3(0, 0.4, 0)
            quad(a - ra, a + ra, b + rb, b - rb); quad(a - ra - h, a - ra, b - rb, b - rb - h); quad(a + ra, a + ra - h, b + rb - h, b + rb)
        }
        addCollider(solid)
    }

    // MARK: Things on and beside the road

    /// A wedge to take off from. `p` is the foot, on the ground; it rises to `height` over `length` metres along `yaw`.
    mutating func ramp(at p: Vec3, yaw: Float, length l: Float = 5, height h: Float = 1.3, width w: Float = 4) {
        let f = yawForward(yaw), r = yawRight(yaw) * w * 0.5, n = 6
        var m = MeshBuilder()
        func top(_ t: Float) -> Vec3 { p + f * l * t + Vec3(0, h * t * t * (1.5 - 0.5 * t) - 0.03 * (1 - t), 0) }          // starts flat so nobody bumps into it
        for i in 0..<(n * 2) {
            let a = Float(i) / Float(n * 2), b = Float(i + 1) / Float(n * 2), q = (top(a) + top(b)) * 0.5, d = top(b) - top(a)
            m.box(Vec3(w, 0.12, d.length * 0.94), bevel: 0.02, .init(theme.wood * rng.range(0.85, 1.12), .wood), .translation(q - Vec3(0, 0.05, 0)) * .rotY(yaw) * .rotX(asin(clamp(d.y / d.length, -1, 1))))
        }
        for s in [Float(-0.9), 0.9] {
            m.tube([p + r * s + Vec3(0, -0.1, 0), top(0.5) + r * s - Vec3(0, 0.2, 0), top(1) + r * s - Vec3(0, 0.2, 0)], radii: [0.09], segments: 6, .init(theme.wood * 0.7, .wood))
            m.cylinder(bottom: 0.11, top: 0.09, height: h + 0.3, segments: 7, .init(theme.wood * 0.7, .wood), .translation(top(0.96) + r * s - Vec3(0, h + 0.4, 0)))
        }
        addVisual(m.mesh)
        var c = MeshData()
        func quad(_ a: Vec3, _ b: Vec3, _ e: Vec3, _ g: Vec3) {
            let s = UInt32(c.vertices.count), nn = simd_cross(b - a, e - a).unit
            for q in [a, b, e, g] { c.vertices.append(MeshBuilder.vertex(q, nn, .init(theme.wood, .wood))) }
            c.indices += [s, s + 1, s + 2, s, s + 2, s + 3]
        }
        for i in 0..<n {
            let a = top(Float(i) / Float(n)), b = top(Float(i + 1) / Float(n)), da = Vec3(0, a.y - p.y + 0.5, 0), db = Vec3(0, b.y - p.y + 0.5, 0)
            quad(a - r, a + r, b + r, b - r); quad(a - r - da, a - r, b - r, b - r - db); quad(a + r, a + r - da, b + r - db, b + r)
        }
        let e = top(1), d = Vec3(0, h + 0.5, 0); quad(e + r, e + r - d, e - r - d, e - r)
        addCollider(c)
        for k in 0...4 { let q = p + f * l * Float(k) / 4; noProps.append(Vec3(q.x, q.z, w * 0.5 + 0.8)) }
    }
    /// The ride flies from `a` to `b`. Checked against what it can really reach.
    mutating func leap(from a: Vec3, to b: Vec3, by kind: RideKind) { rides.leaps.append(RideLeap(from: a, to: b, kind: kind)) }

    /// Rail or cable for the hoverboard. `posts` sets a mast under it every so many metres; 0 = none. `shown` false = something already built.
    mutating func rail(_ points: [Vec3], posts gap: Float = 7, shown: Bool = true, tint: Vec3 = Vec3(0.75, 0.55, 0.30)) {
        let line = Curve.smooth(points, steps: 5)
        rides.rails.append(RideRail(line: line, shown: shown)); guard shown else { return }
        var m = MeshBuilder()
        m.tube(line, radii: [0.075], segments: 8, .init(tint, .metal)); m.tube(line.map { $0 - Vec3(0, 0.16, 0) }, radii: [0.028], segments: 5, .init(tint, .glow, emissive: 1.1))
        if gap > 0 {
            for p in RideRoad(line: line, width: 1).points(every: gap) {
                let foot = ground.sample(p.xz, below: p.y - 0.2)?.y ?? p.y - 3, tall = min(p.y - foot, 5)
                m.cylinder(bottom: 0.08, top: 0.055, height: tall, segments: 7, .init(tint * 0.6, .metal), .translation(p - Vec3(0, tall, 0)))
            }
        }
        addVisual(m.mesh)
    }
    /// Water that carries the hoverboard, `level` = surface. Draw the water itself with `river` or `pool`.
    mutating func rideWater(_ line: [Vec3], radius: Float, level: Float) { rides.water.append(RideArea(line: line.count > 1 ? line : line + line, radius: radius, level: level)) }
    /// Air that pushes the skiff along `points` with up to `speed` metres per second, up to 9 m above and below the line.
    mutating func windLane(_ points: [Vec3], radius: Float = 5, speed: Float = 8) { rides.wind.append(RideArea(line: Curve.smooth(points, steps: 5), radius: radius, speed: speed)) }
    /// Smooth or loose ground: ice slides, snow is soft. The picture comes from a road with `.ice`/`.snow` or from the isle.
    mutating func ice(_ line: [Vec3], radius: Float) { rides.ice.append(RideArea(line: line.count > 1 ? line : line + line, radius: radius)) }
    mutating func snow(_ line: [Vec3], radius: Float) { rides.snow.append(RideArea(line: line.count > 1 ? line : line + line, radius: radius)) }
    mutating func boostStrip(at p: Vec3, yaw: Float) {
        rides.strips.append(BoostStrip(position: p, yaw: yaw)); noProps.append(Vec3(p.x, p.z, 2.2))
        let n = ground.sample(p.xz, below: p.y + 1)?.normal ?? .up
        prop(.boostStrip, .translation(p + Vec3(0, 0.03, 0)) * .alignUp(n) * .rotY(yaw))
    }
    /// A hoop to fly through. `id` = region * 1000 + 950...979, used once.
    mutating func stuntRing(_ id: Int, at p: Vec3, yaw: Float, radius: Float = 1.7, reward: Int = 10) { rides.goals.append(StuntGoal(id: id, kind: .ring(yaw: yaw, radius: radius), position: p, reward: reward)) }
    /// A ring painted on the ground to land on after a jump.
    mutating func stuntLanding(_ id: Int, at p: Vec3, radius: Float = 2.2, reward: Int = 10) { rides.goals.append(StuntGoal(id: id, kind: .land(radius: radius), position: p, reward: reward)) }
    /// Gates against the clock. `id` = region * 1000 + 980...989. `par` seconds pays the reward.
    mutating func trial(_ id: Int, _ name: String, gates: [Vec3], par: Float, reward: Int = 25) { rides.trials.append(RideTrial(id: id, name: name, gates: gates, par: par, reward: reward)) }
    /// A stand for this world's ride. `gift` marks where Daka gets it: put that one on the main road, within 2.5 m of the path.
    /// `y` = height of the ground when another world built it.
    mutating func rideStand(_ kind: RideKind, at p: Vec2, yaw: Float, gift: Bool = false, y: Float? = nil) {
        let q = y.map { Vec3(p.x, $0, p.y) } ?? on(p); rides.stands.append(RideStand(kind: kind, position: q, yaw: yaw, gift: gift)); keepOut.append(Vec3(p.x, p.y, 1.6))
        prop(.rideStand, .trs(q, yaw: yaw)); blocker(q + yawRight(yaw) * 1.0, bottom: 0.2, top: 0.15, height: 1.2)
    }
    /// Feet only. With a guardian, until it is freed.
    mutating func noRide(_ c: Vec3, radius: Float, height: Float = 6, until g: Guardian? = nil) { rides.quiet.append(NoRide(center: c, radius: radius, height: height, until: g)) }
}

extension TerrainKit {
    /// Keeps planting off everybody and everything the tale needs in `region`. Call it before anything is planted.
    mutating func makeRoom(region: Int) {
        let o = Anchor.sheet[region]
        for s in QuestPlaces.census { keepOut.append(Vec3(s.hint.x - o.x, s.hint.z - o.z, s.radius + 0.9)) }
    }
}

extension RegionAuthor {
    /// Rides the whole road; the route continues at its far end.
    mutating func drive(_ r: RideRoad, every gap: Float = 9) { for p in r.points(every: gap) { drive(to: p) } }
}
