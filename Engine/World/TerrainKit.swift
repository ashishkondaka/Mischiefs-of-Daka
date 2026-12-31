import Foundation
import simd

// Shared toolkit for sculpting the floating isles. Typical use inside a region builder:
//
//   var kit = TerrainKit(theme: .meadow, min: Vec2(-60, -140), max: Vec2(60, 30), seed: 1)
//   kit.trails = [Trail([Vec2(0, 0), Vec2(4, -12)], width: 2.6)]        // BEFORE adding isles: paint is baked in
//   let home = kit.isle(Isle(Vec3(0, 0, 0), radius: Vec2(20, 16), features: [.hill(Vec2(8, 0), radius: 7, height: 3)]))
//   kit.prop(.treeRound, at: Vec2(6, 4))                                // sits exactly on the ground, trunk collides
//   kit.scatter([.flowerA, .fern], count: 80, on: home)
//   kit.grass(on: home, count: 9000)
//   kit.finish(into: &level)                                            // splits into culling chunks, appends collision
//
// Design colours are sRGB-ish, like MeshBuilder. Everything is deterministic for a given seed.

/// Palette of a region's land.
struct TerrainTheme {
    var grass = Vec3(0.34, 0.55, 0.26), grassWarm = Vec3(0.50, 0.62, 0.30), grassDeep = Vec3(0.19, 0.42, 0.27)
    var lip = Vec3(0.29, 0.50, 0.24)
    var path = Vec3(0.78, 0.64, 0.47), pathEdge = Vec3(0.40, 0.48, 0.27)
    var soil = Vec3(0.46, 0.33, 0.24)       // the dark bed right under the turf
    var rockLight = Vec3(0.80, 0.67, 0.52), rockMid = Vec3(0.62, 0.48, 0.40), rockDeep = Vec3(0.36, 0.30, 0.36)
    var stone = Vec3(0.74, 0.72, 0.68)
    var water = Vec3(0.26, 0.66, 0.78), foam = Vec3(0.90, 0.97, 0.98)
    var wood = Vec3(0.58, 0.40, 0.25)
    var glow: Float = 0                     // faint emissive in the grass, for night regions

    static let meadow = TerrainTheme()
    static let grotto = TerrainTheme(grass: Vec3(0.17, 0.46, 0.44), grassWarm: Vec3(0.27, 0.60, 0.52), grassDeep: Vec3(0.14, 0.36, 0.45), lip: Vec3(0.18, 0.50, 0.47),
                                     path: Vec3(0.62, 0.56, 0.72), pathEdge: Vec3(0.26, 0.45, 0.50), soil: Vec3(0.27, 0.22, 0.36),
                                     rockLight: Vec3(0.50, 0.46, 0.64), rockMid: Vec3(0.34, 0.30, 0.50), rockDeep: Vec3(0.18, 0.16, 0.32),
                                     stone: Vec3(0.55, 0.53, 0.70), water: Vec3(0.18, 0.62, 0.72), foam: Vec3(0.72, 0.96, 0.98), wood: Vec3(0.46, 0.34, 0.38), glow: 0.05)
}

/// A painted footpath. Grass and scatter keep off it.
struct Trail {
    let points: [Vec2], width: Float
    private let runs: [(first: Int, last: Int, lo: Vec2, hi: Vec2)]             // stretches of the line with their boxes, to pass over far ones quickly
    /// Points are rounded into a smooth curve that passes through each of them.
    init(_ p: [Vec2], width: Float = 2.6, smooth: Bool = true) {
        let line = smooth ? Curve.smooth(p) : p; points = line; self.width = width
        runs = stride(from: 0, to: max(line.count - 1, 1), by: 8).map { k in
            let last = min(k + 8, line.count - 1), part = line[k...max(last, k)]
            return (k, last, part.reduce(Vec2(repeating: .infinity)) { simd_min($0, $1) }, part.reduce(Vec2(repeating: -.infinity)) { simd_max($0, $1) })
        }
    }
    /// The distance from `p` to the edge of the trail, or `best` when nothing of it is nearer than that.
    fileprivate func distance(_ p: Vec2, best: Float) -> Float {
        var near = max(best + width * 0.5, 0), square = near * near; let old = square
        for r in runs where simd_length_squared(simd_max(simd_max(r.lo - p, p - r.hi), Vec2.zero)) < square {
            var a = points[r.first]
            if r.last <= r.first { square = min(square, simd_distance_squared(p, a)); continue }
            for i in r.first + 1...r.last { let b = points[i]; square = min(square, Curve.squareToSegment(p, a, b)); a = b }
        }
        if square < old { near = square.squareRoot(); return near - width * 0.5 }
        return best
    }
}

enum Curve {
    @inline(__always) static func squareToSegment(_ p: Vec2, _ a: Vec2, _ b: Vec2) -> Float { let d = b - a, t = min(max(simd_dot(p - a, d) / max(simd_length_squared(d), 1e-6), 0), 1); return simd_distance_squared(p, a + d * t) }
    /// Catmull-Rom through every control point.
    static func smooth<V: SIMD>(_ p: [V], steps: Int = 6) -> [V] where V.Scalar == Float {
        guard p.count > 2 else { return p }
        var out: [V] = []
        for i in 0..<(p.count - 1) {
            let a = p[max(i - 1, 0)], b = p[i], c = p[i + 1], d = p[min(i + 2, p.count - 1)]
            for s in 0..<steps {
                let t = Float(s) / Float(steps), t2 = t * t, t3 = t2 * t
                let k0 = 2 * b, k1 = (c - a) * t, k2 = (2 * a - 5 * b + 4 * c - d) * t2, k3 = (3 * b - a - 3 * c + d) * t3
                out.append((k0 + k1 + k2 + k3) * 0.5)
            }
        }
        out.append(p[p.count - 1]); return out
    }
    /// Distance from `p` to the polyline, with segment index and 0...1 position on that segment.
    static func nearest(_ p: Vec2, _ line: [Vec2]) -> (distance: Float, segment: Int, t: Float) { nearest(p, count: line.count) { line[$0] } }
    /// Same, seen from above.
    static func nearest(_ p: Vec2, _ line: [Vec3]) -> (distance: Float, segment: Int, t: Float) { nearest(p, count: line.count) { line[$0].xz } }
    @inline(__always) private static func nearest(_ p: Vec2, count: Int, _ at: (Int) -> Vec2) -> (distance: Float, segment: Int, t: Float) {
        guard count > 0 else { return (.infinity, 0, 0) }
        var a = at(0), best = (distance: simd_distance_squared(p, a), segment: 0, t: Float(0))
        for i in 1..<max(count, 2) where i < count {
            let b = at(i), d = b - a, t = min(max(simd_dot(p - a, d) / max(simd_length_squared(d), 1e-6), 0), 1), q = simd_distance_squared(p, a + d * t)
            if q < best.distance { best = (q, i - 1, t) }
            a = b
        }
        best.distance = best.distance.squareRoot(); return best
    }
    /// Like `nearest` for a long gentle line with many points: looks at every eighth point, then closely around the best.
    static func near(_ p: Vec2, _ line: [Vec3]) -> (distance: Float, segment: Int, t: Float) {
        guard line.count > 20 else { return nearest(p, line) }
        var best = 0, least = Float.infinity
        for i in stride(from: 0, to: line.count, by: 8) { let d = simd_distance_squared(p, line[i].xz); if d < least { least = d; best = i } }
        let lo = max(best - 8, 0), hi = min(best + 8, line.count - 1), n = nearest(p, count: hi - lo + 1) { line[lo + $0].xz }
        return (n.distance, n.segment + lo, n.t)
    }
    /// Evenly spaced points along a polyline.
    static func resample(_ line: [Vec2], spacing: Float) -> [Vec2] {
        guard var last = line.first else { return [] }
        var out = [last], need = spacing
        for p in line.dropFirst() {
            var left = simd_distance(last, p)
            while left >= need, left > 1e-5 { last += (p - last) * (need / left); left -= need; need = spacing; out.append(last) }
            need -= left; last = p
        }
        return out
    }
}

/// One floating island (or, with `mesa`, a cliff-sided plateau standing on another isle).
struct Isle {
    enum Feature {
        case flat(Vec2, radius: Float, y: Float, blend: Float = 3)              // level disc at absolute height y
        case hill(Vec2, radius: Float, height: Float)                           // smooth rounded hill added to the ground
        case road([Vec3], width: Float, blend: Float = 2.5)                     // graded ramp/road following absolute heights
        case track(RideRoad, blend: Float = 3)                                  // the same for a ride road, leaning into its bends
        case channel([Vec2], width: Float, depth: Float)                        // dip that follows the ground
        case river([Vec3], width: Float, depth: Float)                          // stream bed graded to absolute water levels; fill with `river(_:width:)`
        case bowl(Vec2, radius: Float, depth: Float)                            // pond / hollow
    }
    var center: Vec3                    // y = nominal ground height
    var radius: Vec2                    // half extents along local x / z
    var yaw: Float = 0
    var wobble: Float = 0.16            // outline irregularity, fraction of the radius
    var depth: Float = 16               // underside depth, or wall height for a mesa
    var mesa = false
    var bump: Float = 0.35              // height of gentle ground undulation
    var cell: Float = 1.1               // triangle size
    var seed: Float = 0
    var pins: [Vec2] = []               // world points the outline passes through exactly: use for jump edges and docks
    var features: [Feature] = [] { didSet { boxes = features.map(Self.box) } }
    private var boxes: [Vec4] = []      // min x, min z, max x, max z of what each feature can touch
    private static func box(_ f: Feature) -> Vec4 {
        func round(_ p: [Vec2], _ r: Float) -> Vec4 { let lo = p.reduce(Vec2(repeating: .infinity)) { simd_min($0, $1) } - r, hi = p.reduce(Vec2(repeating: -.infinity)) { simd_max($0, $1) } + r; return Vec4(lo.x, lo.y, hi.x, hi.y) }
        return switch f {
        case let .flat(c, r, _, blend): round([c], r + blend)
        case let .hill(c, r, _), let .bowl(c, r, _): round([c], r)
        case let .road(line, w, blend): round(line.map(\.xz), w * 0.5 + blend)
        case let .track(r, blend): round(r.line.map(\.xz), r.width * 0.5 + 0.3 + blend)
        case let .channel(line, w, _): round(line, w * 0.5)
        case let .river(line, w, _): round(line.map(\.xz), w * 0.5 + 4)
        }
    }
    /// Ground level inside an uneven circle round `center`: a sunken ring with an upright wall at its edge.
    struct Step { var radius: Float, y: Float, wobble: Float = 0.10 }
    var steps: [Step] = []              // inner to outer; roads and flats melt their walls
    var offset = Vec2.zero              // from `center` to the middle of the outline

    init(_ center: Vec3, radius: Vec2, yaw: Float = 0, wobble: Float = 0.16, depth: Float = 16, mesa: Bool = false, bump: Float = 0.35, cell: Float = 1.1, seed: Float? = nil, pins: [Vec2] = [], features: [Feature] = []) {
        self.center = center; self.radius = radius; self.yaw = yaw; self.wobble = wobble; self.depth = depth; self.mesa = mesa
        self.bump = bump; self.cell = cell; self.pins = pins; self.features = features; boxes = features.map(Self.box)
        self.seed = seed ?? fmodf(abs(center.x * 3.17 + center.z * 7.31), 97)
    }

    static let lipWidth: Float = 0.24   // how far the grass lip hangs past `rim`

    /// Outline radius in the world-space direction `a` (angle in the XZ plane, atan2(z, x)).
    func rim(_ a: Float) -> Float {
        let b = a + yaw, c = cos(b) / radius.x, s = sin(b) / radius.y, k = simd_length_squared(offset) == 0 ? .zero : Vec2(cos(yaw) * offset.x - sin(yaw) * offset.y, sin(yaw) * offset.x + cos(yaw) * offset.y) / radius
        let aa = c * c + s * s, bb = c * k.x + s * k.y
        let d = Vec3(cos(a), seed, sin(a))
        let n = 0.7 * Noise.value(Vec3(d.x * 1.3, seed, d.z * 1.3)) + 0.3 * Noise.value(Vec3(d.x * 3.4, seed + 9, d.z * 3.4))
        var r = ((bb + (bb * bb - aa * (simd_length_squared(k) - 1)).squareRoot()) / aa) * (1 + wobble * n)
        for p in pins {                                                     // ease towards the pin over a few metres of rim
            let v = p - center.xz, d = simd_length(v), off = abs(wrapAngle(a - atan2(v.y, v.x))) * d
            r = lerp(r, d, smoothstep01(1.25 - off / max(min(d * 0.7, 6), 1.5)))
        }
        return r
    }
    /// Point on the grass edge in the direction of `target`, pulled `inset` metres back onto land.
    func edge(toward target: Vec2, inset: Float = 0) -> Vec2 {
        let d = target - center.xz, a = atan2(d.y, d.x)
        return center.xz + Vec2(cos(a), sin(a)) * (rim(a) - inset)
    }
    /// Metres from the outline measured along the ray from the centre: positive inside.
    func inside(_ p: Vec2) -> Float {
        let d = p - center.xz; return rim(atan2(d.y, d.x)) - simd_length(d)
    }
    /// Distance from `center` to the wall of step `k` in direction `a`.
    func brink(_ k: Int, _ a: Float) -> Float {
        steps[k].radius * (1 + steps[k].wobble * (0.75 * Noise.value(Vec3(cos(a) * 1.4, seed + Float(k) * 5, sin(a) * 1.4)) + 0.25 * Noise.value(Vec3(cos(a) * 4, seed + Float(k) * 5, sin(a) * 4))))
    }
    func height(_ p: Vec2) -> Float {
        var h = center.y + (bump > 0 ? bump * 2 * Noise.fbm(Vec3(p.x * 0.09, seed, p.y * 0.09), octaves: 2) : 0)
        if let last = steps.last {
            let d = p - center.xz, r = simd_length(d), a = atan2(d.y, d.x)
            h = lerp(center.y, h, smoothstep01((r - last.radius) / 6))
            if let k = steps.indices.first(where: { r < brink($0, a) }) { h = steps[k].y }
        }
        for (f, b) in zip(features, boxes) where p.x > b.x && p.y > b.y && p.x < b.z && p.y < b.w {
            switch f {
            case let .flat(c, r, y, blend): h = lerp(h, y, smoothstep01(1 - (simd_distance(p, c) - r) / max(blend, 0.01)))
            case let .hill(c, r, top): h += top * smoothstep01(1 - simd_distance(p, c) / r)
            case let .road(line, width, blend):
                let n = Curve.nearest(p, line)
                guard line.count > 1, n.distance < width * 0.5 + blend else { continue }
                h = lerp(h, lerp(line[n.segment].y, line[n.segment + 1].y, n.t), smoothstep01(1 - (n.distance - width * 0.5) / blend))
            case let .track(r, blend):
                let n = Curve.near(p, r.line), half = r.width * 0.5 + 0.3 + 0.35 * cell
                guard r.line.count > 1, n.distance < half + blend else { continue }
                let a = r.line[n.segment], b = r.line[n.segment + 1], right = lerp(r.right(at: n.segment), r.right(at: n.segment + 1), n.t), side = simd_dot(p - lerp(a, b, n.t).xz, right.xz)
                h = lerp(h, lerp(a.y, b.y, n.t) + clamp(side, -half - 0.6, half + 0.6) * right.y, smoothstep01(1 - (n.distance - half) / blend))
            case let .channel(line, width, depth): h -= depth * smoothstep01(1.35 * (1 - Curve.nearest(p, line).distance / (width * 0.5)))
            case let .river(line, width, depth):
                let n = Curve.nearest(p, line), half = width * 0.5
                guard line.count > 1, n.distance < half + 4 else { continue }
                h = lerp(h, lerp(line[n.segment].y, line[n.segment + 1].y, n.t) + 0.22, smoothstep01(1 - (n.distance - half) / 4)) - (depth + 0.22) * smoothstep01(1.4 * (1 - n.distance / half))
            case let .bowl(c, r, depth): h -= depth * smoothstep01(1.5 * (1 - simd_distance(p, c) / r))
            }
        }
        return h
    }
}

/// Highest-walkable-surface lookup over everything solid, so things rest exactly on the ground.
struct GroundIndex {
    struct Sample { var y: Float; var normal: Vec3 }
    private let origin: Vec2, cell: Float = 2, nx: Int, nz: Int
    private var bins: [[UInt32]]
    private var tris: [(a: Vec3, b: Vec3, c: Vec3)] = []

    init(min lo: Vec2, max hi: Vec2) {
        origin = lo; nx = Swift.max(Int(((hi.x - lo.x) / 2).rounded(.up)), 1); nz = Swift.max(Int(((hi.y - lo.y) / 2).rounded(.up)), 1)
        bins = Array(repeating: [], count: nx * nz)
    }
    private func column(_ v: Float, _ n: Int) -> Int { Int(clamp(v, 0, Float(n - 1))) }
    mutating func insert(_ m: MeshData) {
        var i = 0
        while i + 2 < m.indices.count {
            let a = m.vertices[Int(m.indices[i])].position.xyz, b = m.vertices[Int(m.indices[i + 1])].position.xyz, c = m.vertices[Int(m.indices[i + 2])].position.xyz
            i += 3
            let n = simd_cross(b - a, c - a)
            guard n.y > 0.3 * n.length else { continue }
            let lo = (simd_min(a, simd_min(b, c)).xz - origin) / cell, hi = (simd_max(a, simd_max(b, c)).xz - origin) / cell
            let id = UInt32(tris.count); tris.append((a, b, c))
            for z in column(lo.y, nz)...column(hi.y, nz) { for x in column(lo.x, nx)...column(hi.x, nx) { bins[z * nx + x].append(id) } }
        }
    }
    /// Highest up-facing surface at `p` that is not above `ceiling`.
    func sample(_ p: Vec2, below ceiling: Float = .infinity) -> Sample? {
        let q = (p - origin) / cell
        guard q.x >= 0, q.y >= 0, q.x < Float(nx), q.y < Float(nz) else { return nil }
        var best: Sample?
        for id in bins[Int(q.y) * nx + Int(q.x)] {
            let (a, b, c) = tris[Int(id)]
            let e = b.xz - a.xz, f = c.xz - a.xz, d = p - a.xz, det = e.x * f.y - e.y * f.x
            guard abs(det) > 1e-9 else { continue }
            let u = (d.x * f.y - d.y * f.x) / det, v = (e.x * d.y - e.y * d.x) / det
            guard u >= -1e-4, v >= -1e-4, u + v <= 1.0001 else { continue }
            let y = a.y + (b.y - a.y) * u + (c.y - a.y) * v
            if y <= ceiling, y > best?.y ?? -.infinity { best = Sample(y: y, normal: simd_cross(b - a, c - a).unit) }
        }
        return best
    }
}

/// Circles on the map (x, z, radius) with fast "am I inside one" tests.
struct CircleIndex {
    private var bins: [SIMD2<Int32>: [Vec3]] = [:]
    private static let cell: Float = 4
    private static func bin(_ v: Vec2) -> SIMD2<Int32> { SIMD2(Int32(floor(v.x / cell)), Int32(floor(v.y / cell))) }
    mutating func append(_ c: Vec3) {
        let lo = Self.bin(Vec2(c.x, c.y) - c.z - 1), hi = Self.bin(Vec2(c.x, c.y) + c.z + 1)       // 1 m of slack covers any `margin`
        for y in lo.y...hi.y { for x in lo.x...hi.x { bins[SIMD2(x, y), default: []].append(c) } }
    }
    /// Grows every circle by `margin` (at most 1 m; negative shrinks).
    func covers(_ p: Vec2, margin: Float = 0) -> Bool {
        bins[Self.bin(p)]?.contains { let d = p - Vec2($0.x, $0.y), r = max($0.z + margin, 0); return simd_length_squared(d) < r * r } ?? false
    }
}

struct TerrainKit {
    let theme: TerrainTheme
    /// Footpaths. Set before adding isles.
    var trails: [Trail] = []
    /// Circles (xz + radius) that scatter and grass avoid. Extended automatically by props, water and objects placed with `keepOut`.
    var keepOut = CircleIndex()
    /// Circles only scattered props avoid; grass still grows there. `RegionAuthor` adds the walked route.
    var noProps = CircleIndex()
    /// Where the follow camera flies behind the walked route: nothing with a crown or cap may grow there.
    var noTrees = CircleIndex()
    private var lensYaw: Float = 0
    private(set) var ground: GroundIndex
    private(set) var props: [PropInstance] = []
    var blades: [GrassBlade] = []
    private(set) var lights: [PointLight] = []
    /// Roads, rails, wind and stunts for riders; filled by the helpers in RideKit.swift.
    var rides = RideMap()
    var rng: SeededRandom, lanes = 0, paved: [Vec3] = []
    private var seen = MeshData()       // drawn
    private var solid = MeshData()      // collided with

    init(theme: TerrainTheme, min: Vec2, max: Vec2, seed: UInt64) { self.theme = theme; ground = GroundIndex(min: min, max: max); rng = SeededRandom(seed) }

    // MARK: Queries

    /// Ground point under `p`. `below` picks a lower storey when something hangs overhead. Falls back to y = 0 off the land (the validator catches that).
    func on(_ p: Vec2, lift: Float = 0, below: Float = .infinity) -> Vec3 { Vec3(p.x, (ground.sample(p, below: below)?.y ?? 0) + lift, p.y) }
    func on(_ x: Float, _ z: Float, lift: Float = 0, below: Float = .infinity) -> Vec3 { on(Vec2(x, z), lift: lift, below: below) }
    /// Metres outside the nearest trail's edge (negative on the trail).
    func trailDistance(_ p: Vec2) -> Float { var best = Float.infinity; for t in trails { best = t.distance(p, best: best) }; return best }

    // MARK: Raw geometry

    /// Something both seen and stood on.
    mutating func addSolid(_ m: MeshData) { seen.append(m); addCollider(m) }
    mutating func addVisual(_ m: MeshData) { seen.append(m) }
    mutating func addCollider(_ m: MeshData) { solid.append(m); ground.insert(m) }
    mutating func light(_ p: Vec3, radius: Float, color: Vec3) { lights.append(PointLight(position: p, radius: radius, color: color)) }

    // MARK: Isles

    /// Sculpts the isle: ground with painted trails, overhanging grass lip and layered rock. Returns it for edge/scatter queries.
    @discardableResult mutating func isle(_ isle: Isle) -> Isle {
        let R = max(isle.radius.x, isle.radius.y), rings = max(Int((R / isle.cell).rounded()), 3)
        var pos: [Vec3] = [], ringStart: [Int] = [], ringCount: [Int] = []
        if isle.steps.isEmpty { for k in 0...rings {
            let f = Float(k) / Float(rings), n = k == 0 ? 1 : max(Int((2 * .pi * R * f / isle.cell * (k == rings ? 1.3 : 1)).rounded()), 6)      // a finer rim: it is the skyline
            ringStart.append(pos.count); ringCount.append(n)
            for j in 0..<n {
                let a = Float(j) / Float(n) * 2 * .pi, p = isle.center.xz + Vec2(cos(a), sin(a)) * isle.rim(a) * f
                pos.append(Vec3(p.x, isle.height(p), p.y))
            }
        } } else {                                                          // rows follow each terrace wall: one at its foot, one at its brow
            func row(_ n: Int, _ r: (Float) -> Float) {
                ringStart.append(pos.count); ringCount.append(n)
                for j in 0..<n { let a = Float(j) / Float(n) * 2 * .pi, p = isle.center.xz + Vec2(cos(a), sin(a)) * r(a); pos.append(Vec3(p.x, isle.height(p), p.y)) }
            }
            row(1) { _ in 0 }
            for k in 0...isle.steps.count {
                func inner(_ a: Float) -> Float { k == 0 ? 0 : isle.brink(k - 1, a) + 0.07 }
                func outer(_ a: Float) -> Float { k == isle.steps.count ? isle.rim(a) : isle.brink(k, a) - 0.07 }
                let last = k == isle.steps.count, from = k == 0 ? 0 : isle.steps[k - 1].radius, to = last ? (0..<24).map { isle.rim(Float($0) / 24 * 2 * .pi) }.reduce(0, +) / 24 : isle.steps[k].radius, m = max(Int(((to - from) / isle.cell).rounded()), 2)
                for i in (k == 0 ? 1 : 0)...m { let f = Float(i) / Float(m), fine: Float = i == 0 || i == m ? 0.62 : isle.cell; row(max(Int(2 * .pi * lerp(from, to, f) / fine), 8)) { lerp(inner($0), outer($0), f) } }
            }
        }
        var tris: [SIMD3<Int>] = []
        for k in 1..<ringStart.count {                                               // stitch rings of different counts by walking both by angle
            let a = ringStart[k - 1], na = ringCount[k - 1], b = ringStart[k], nb = ringCount[k]
            var i = 0, j = 0
            while i < (na == 1 ? 0 : na) || j < nb {
                let nextA = na == 1 ? Float.infinity : Float(i + 1) / Float(na), nextB = Float(j + 1) / Float(nb)
                if j < nb, nextB <= nextA { tris.append(SIMD3(a + i % na, b + (j + 1) % nb, b + j % nb)); j += 1 }
                else { tris.append(SIMD3(a + i % na, a + (i + 1) % na, b + j % nb)); i += 1 }
            }
        }
        addTop(pos, tris)
        addSkirt(isle, rim: Array(pos[(ringStart.last ?? 0)...]))
        return isle
    }

    private mutating func addTop(_ pos: [Vec3], _ tris: [SIMD3<Int>]) {
        var normals = [Vec3](repeating: .zero, count: pos.count)
        for t in tris { let n = simd_cross(pos[t.y] - pos[t.x], pos[t.z] - pos[t.x]); normals[t.x] += n; normals[t.y] += n; normals[t.z] += n }
        var onPath = [Float](repeating: 0, count: pos.count), colors = [Vec3](repeating: .zero, count: pos.count), turf = colors
        for i in pos.indices {
            let p = pos[i]; normals[i] = normals[i].unit
            onPath[i] = trails.isEmpty ? 0 : smoothstep01(0.5 - trailDistance(p.xz) / 0.9 + 0.35 * Noise.value(p * 0.9))
            colors[i] = groundColor(p, normals[i], onPath[i]); turf[i] = lerp(groundColor(p, normals[i], 0), theme.path * 0.70, smoothstep01(onPath[i] * 1.5 - 0.25))
        }
        // The mix of turf, rock and trodden earth lives in every corner (see StaticScene.blendTerrain for the code), so borders run where the land wants them and never along a triangle.
        var m = MeshData(), feet: [Surface] = []; m.vertices.reserveCapacity(pos.count); m.indices.reserveCapacity(tris.count * 3)
        for i in pos.indices {
            let bare = smoothstep01(onPath[i] * 1.7 - 0.35), rock = (1 - bare) * smoothstep01((0.70 - normals[i].y) / 0.12)
            let c = lerp(lerp(turf[i], colors[i], bare), colors[i], rock)
            var v = MeshBuilder.vertex(pos[i], normals[i], .init(c, .grass, emissive: theme.glow * (1 - bare) * (1 - rock)))
            v.position.w += ((min(rock, 0.95) * 20).rounded() + 21 * (min(bare, 0.95) * 20).rounded()) / 1000
            m.vertices.append(v); feet.append(rock > 0.5 ? .stone : bare > 0.5 ? .matte : .grass)
        }
        for t in tris { m.indices += [UInt32(t.x), UInt32(t.y), UInt32(t.z)] }
        addVisual(m)
        for i in feet.indices { m.vertices[i].position.w = Float(feet[i].rawValue) }       // what a footstep sounds like
        addCollider(m)
    }
    func groundColor(_ p: Vec3, _ n: Vec3, _ path: Float) -> Vec3 {
        let broad = Noise.fbm(Vec3(p.x, 0, p.z) * 0.06 + 5, octaves: 3), fine = Noise.value(Vec3(p.x, 3, p.z) * 0.45)
        var c = lerp(theme.grass, theme.grassWarm, smoothstep01(broad * 1.9 + 0.25 + fine * 0.2))
        c = lerp(c, theme.grassDeep, smoothstep01(-broad * 2.1 - 0.12 + (1 - n.y) * 1.6))
        let bare = smoothstep01((0.71 - n.y) / 0.08)                        // grass on whatever can be walked, rock where it cannot
        if bare > 0 {                                                       // layered beds with mossy ledges, like the cliffs below
            let bed = 0.5 + 0.5 * Noise.value(Vec3(p.x * 0.12, p.y * 1.5, p.z * 0.12)), moss = smoothstep01(Noise.value(Vec3(p.x * 0.5, p.y * 0.9 + 4, p.z * 0.5)) * 2.2 - 0.35)
            c = lerp(c, lerp(lerp(theme.rockMid, theme.rockLight, smoothstep01(bed * 1.6 - 0.3)) * lerp(0.82, 1.04, bed), theme.lip, moss * 0.75), bare)
        }
        guard path > 0 else { return c }
        let worn = 0.5 + 0.5 * Noise.value(Vec3(p.x, 7, p.z) * 0.8), damp = smoothstep01(Noise.value(Vec3(p.x, 11, p.z) * 0.23) * 2 - 0.35)          // trodden pale in the middle, damp and dark in patches
        return lerp(lerp(c, theme.pathEdge, min(path * 2, 1)), theme.path * (0.80 + 0.12 * fine + 0.18 * worn * path) * (1 - 0.22 * damp), smoothstep01(path * 1.6 - 0.5))
    }

    /// Turf rolling over the edge, a bed of dark soil, then rock in weathered layers with ledges and gullies, below the ring of rim points.
    /// Collision is a plain wall flush with the lip so nobody bumps their hood on it.
    private mutating func addSkirt(_ isle: Isle, rim: [Vec3]) {
        let n = rim.count, w = Isle.lipWidth
        let ray = rim.map { ($0 - isle.center).flat.unit }, out = isle.steps.isEmpty && isle.offset == .zero ? ray : (0..<n).map { i -> Vec3 in let d = rim[(i + 1) % n] - rim[(i + n - 1) % n]; return Vec3(d.z, 0, -d.x).unit }
        func ring(_ f: (Int) -> Vec3) -> [Vec3] { (0..<n).map(f) }
        let drip = (0..<n).map { i -> Float in 0.30 + 0.62 * powf(0.5 + 0.5 * Noise.value(rim[i] * 0.85 + isle.seed), 2) + 0.12 * Noise.value(rim[i] * 2.3) }
        // Where a path leaves the isle its lip is trodden down and as bare as the ground before it (the same measure as in `addTop`).
        let onPath = rim.map { trails.isEmpty ? 0 : smoothstep01(0.5 - trailDistance($0.xz) / 0.9 + 0.35 * Noise.value($0 * 0.9)) }, worn = onPath.map { smoothstep01($0 * 1.7 - 0.35) }
        let lipRings = [rim, ring { rim[$0] + out[$0] * w * 0.72 - Vec3(0, 0.035 + 0.15 * worn[$0], 0) }, ring { rim[$0] + out[$0] * w - Vec3(0, 0.12 + 0.18 * worn[$0], 0) },
                        ring { rim[$0] + out[$0] * (w * 0.42) - Vec3(0, max(drip[$0] * 0.72, 0.36 * worn[$0]), 0) }, ring { rim[$0] - out[$0] * 0.42 - Vec3(0, max(drip[$0], 0.4 * worn[$0]), 0) }]
        let shade: [Float] = [1, 1.0, 0.92, 0.55, 0.30]
        var brow = sleeve(lipRings) { r, i, p in
            let turf = r == 0 ? groundColor(p, .up, 0) : lerp(theme.lip, theme.grass, 0.35 + 0.35 * Noise.value(p * 0.7))
            return .init((worn[i] > 0 ? lerp(turf, groundColor(p, .up, onPath[i]), worn[i]) : turf) * lerp(shade[r], 1, worn[i] * 0.7), .grass, emissive: theme.glow * (1 - worn[i]))
        }
        for k in brow.vertices.indices { brow.vertices[k].position.w += 21 * (min(worn[k % n], 0.95) * 20).rounded() / 1000 }
        addVisual(brow)
        addFringe(rim, out, drip)

        // Rows come in beds: a ledge, its worn lip, the undercut beneath. The hidden underside of an isle gets by with fewer.
        let beds = isle.mesa ? max(Int((isle.depth / 1.7).rounded()), 1) : max(Int((isle.depth / (2.1 * max(isle.cell, 1))).rounded()), 3), tall = isle.mesa ? smoothstep01((isle.depth - 3.0) / 2.2) : 1
        var rows: [(t: Float, bed: Int, part: Int)] = []
        for b in 0..<beds {
            let low = !isle.mesa && Float(b) / Float(beds) > 0.55
            for (part, u) in (low ? [(0, Float(0)), (2, 0.45)] : [(0, 0), (1, 0.20), (2, 0.48)]) { rows.append(((Float(b) + u) / Float(beds), b, part)) }
        }
        rows.append((1, beds, 0))
        let tip = isle.center + Vec3(isle.offset.x, 0, isle.offset.y) + Vec3(Noise.value(Vec3(isle.seed, 1, 0)), 0, Noise.value(Vec3(0, 1, isle.seed))) * min(isle.radius.x, isle.radius.y) * 0.25, bedHeight = isle.depth / Float(beds)
        func ledge(_ i: Int, _ bed: Int) -> Float { smoothstep01(Noise.value(Vec3(rim[i].x * 0.24, Float(bed) * 3.7 + isle.seed, rim[i].z * 0.24)) * 1.5 + 0.42) }
        var rings: [[Vec3]] = []
        for row in rows {                                                       // a tilted bed never comes up through the turf
            rings.append(ring { i in
                let a = rim[i], t = row.t, root = a - out[i] * 0.3 - Vec3(0, 0.3, 0), tilt = t > 0 && t < 1 ? bedHeight * 0.55 * Noise.value(Vec3(a.x * 0.13, Float(row.bed) * 1.9 + isle.seed, a.z * 0.13)) : 0
                let shelf = ledge(i, row.bed), step: Float = row.bed == 0 && row.part == 0 ? 0 : [0.10 + 0.34 * shelf, 0.06 + 0.32 * shelf, -0.10 - 0.16 * shelf][row.part]
                let gully = max(Noise.value(Vec3(a.x * 0.42, isle.seed + row.t * isle.depth * 0.06, a.z * 0.42)) - 0.05, 0) * smoothstep01(t * 5), grain = Noise.value(Vec3(a.x, row.t * isle.depth, a.z) * 0.9) * 0.14
                if isle.mesa {
                    let k = lerp(0.35, 1, tall)
                    return Vec3(root.x, t > 0 ? min(root.y - isle.depth * t + tilt * k * 0.6, root.y - 0.12) : root.y, root.z) + out[i] * ((step + grain) * k + 0.12 * t + tall * (0.16 * t - gully * 0.75))
                }
                let fall = isle.depth * (0.72 + 0.28 * Noise.value(Vec3(out[i].x * 2.2, isle.seed, out[i].z * 2.2)))
                let y = lerp(root.y, isle.center.y - fall * (1 + 0.25 * (1 - t)), powf(t, 1.15)) + tilt, under = t > 0 ? min(y, root.y - 0.12) : y, keep = lerp(1 - t * t * 0.9, powf(1 - t, 0.7), smoothstep01(t * 2 - 0.4))
                let spread = simd_length((a - isle.center).flat), room = smoothstep01(t * 5), bulge = Noise.fbm(Vec3(a.x * 0.16, y * 0.10, a.z * 0.16) + isle.seed, octaves: 3) * 0.40
                let c = lerp(isle.center, tip, t)
                return Vec3(c.x, under, c.z) + ray[i] * max((spread - 0.3) * min(keep * (1 + bulge * room), 1.03 - 0.1 * t) + (step * 1.5 + grain * 1.6 - gully * 1.5) * (t < 1 ? min((1 - t) * 3, 1) : 0), 0)
            })
        }
        addVisual(used(sleeve(rings, thin: isle.mesa ? nil : rows.firstIndex { $0.t > 0.3 }) { r, i, p in
            let row = rows[r], down = rim[i].y - p.y, tone = 0.5 + 0.5 * Noise.value(Vec3(isle.seed, Float(row.bed) * 2.3, 4)), speck = Noise.value(p * 0.9), stain = smoothstep01(Noise.value(Vec3(p.x * 0.8, p.y * 0.07, p.z * 0.8)) * 1.8 - 0.1)
            var c = lerp(theme.rockMid, theme.rockLight, smoothstep01(tone * 1.4 - 0.2 + speck * 0.25))
            c = lerp(c * [1.10, 0.98, 0.66][row.part], theme.rockDeep, isle.mesa ? 0.22 * row.t : smoothstep01(row.t * 1.15 - 0.05))
            c *= 1 - 0.26 * stain
            if row.part == 0, row.bed > 0 { c = lerp(c, theme.lip * 0.85, 0.75 * smoothstep01(ledge(i, row.bed) * 1.3 - 0.35) * smoothstep01(Noise.value(p * 0.55 + 9) * 2 + 0.5) * (1 - smoothstep01(row.t * 1.3 - 0.2))) }      // moss settles on the shelves
            c = lerp(c, theme.soil, 0.9 * (1 - smoothstep01((down - 0.45 - 0.35 * speck) / 0.8)))
            return .init(r == 0 ? c * 0.6 : c, .stone)
        }))
        if isle.depth > 3 { addRoots(isle, rim, out) }
        let wall = isle.mesa ? isle.depth : min(isle.depth * 0.5, 5)
        addCollider(sleeve([rim, ring { rim[$0] + out[$0] * w - Vec3(0, 0.1, 0) }, ring { rim[$0] + out[$0] * w - Vec3(0, wall, 0) }]) { _, _, _ in .init(.zero) })
    }
    /// Long grass spilling over the brink in uneven drifts, and upright blades that break the outline of the edge.
    private mutating func addFringe(_ rim: [Vec3], _ out: [Vec3], _ drip: [Float]) {
        var m = MeshData(), r = SeededRandom(UInt64(abs(rim[0].x * 91 + rim[0].z * 57)) + 3)
        for i in rim.indices {
            let j = (i + 1) % rim.count, a = rim[i], b = rim[j], span = simd_distance(a, b), lush = smoothstep01(Noise.value(a * 0.55 + 4) * 1.4 + 0.45)
            for _ in 0..<Int(span * lerp(2, 7, lush) + r.unit()) {
                let u = r.unit(), d = lerp(out[i], out[j], u).unit, side = Vec3(-d.z, 0, d.x), p = lerp(a, b, u) + d * r.range(0.02, 0.17) - Vec3(0, 0.02, 0), l = lerp(drip[i], drip[j], u) * lerp(0.35, 0.95, lush) * r.range(0.6, 1.3) + 0.12, sway = side * r.range(-0.12, 0.12), wide = r.range(0.016, 0.034)
                let mid = p + d * r.range(0.09, 0.15) - Vec3(0, l * r.range(0.10, 0.24), 0) + sway * 0.4, tip = p + d * r.range(0.07, 0.15) - Vec3(0, l, 0) + sway, tone = r.range(0.72, 1.12), k = UInt32(m.vertices.count)
                for (q, c, move) in [(p, Float(0.85), Float(0)), (mid - side * wide, 0.95, 0.12), (mid + side * wide, 0.95, 0.12), (tip, 1.12, 0.35)] {
                    m.vertices.append(MeshBuilder.vertex(q, (d * 0.6 + .up).unit, .init(simd_min(lerp(theme.lip, theme.grass, 0.3 + 0.7 * u) * tone * c, Vec3(repeating: 1)), .foliage, emissive: theme.glow, sway: move)))
                }
                m.indices += [k, k + 1, k + 2, k + 1, k + 3, k + 2]
            }
            guard trailDistance(a.xz) > 0.5 else { continue }
            for _ in 0..<Int(span * 5 * lush + r.unit()) {
                let u = r.unit(), p = lerp(a, b, u) + lerp(out[i], out[j], u) * r.range(-0.35, 0.16)
                blades.append(GrassBlade(positionHeight: Vec4(p.x, p.y - 0.06, p.z, r.range(0.20, 0.46)), colorYaw: Vec4(MeshBuilder.linear(groundColor(p, .up, 0) * r.range(0.84, 1.08)), r.range(0, 2 * .pi))))
            }
        }
        addVisual(m)
    }
    /// Old roots that lost their soil, feeling their way down the rock.
    private mutating func addRoots(_ isle: Isle, _ rim: [Vec3], _ out: [Vec3]) {
        var m = MeshBuilder(), r = SeededRandom(UInt64(abs(rim[0].x * 37 + rim[0].z * 83)) + 11), at = r.range(0, 9), walked: Float = 0
        for i in rim.indices {
            walked += simd_distance(rim[i], rim[(i + 1) % rim.count]); guard walked > at else { continue }
            at = walked + r.range(3.5, 10)
            let d = out[i], side = Vec3(-d.z, 0, d.x) * r.range(-1, 1), l = min(r.range(0.9, 2.6), isle.depth * 0.45), p = rim[i] - Vec3(0, 0.34, 0)
            m.tube(Curve.smooth([p - d * 0.35, p + d * 0.10 - Vec3(0, 0.12, 0), p + d * 0.16 + side * 0.25 - Vec3(0, l * 0.45, 0), p + d * r.range(-0.1, 0.25) + side * 0.5 - Vec3(0, l, 0)], steps: 2), radii: [0.10, 0.10, 0.085, 0.07, 0.05, 0.03, 0.008], segments: 5, .init(lerp(theme.soil, theme.wood, 0.45), .bark))
        }
        addVisual(m.mesh)
    }

    /// Closed rings (counter-clockwise by atan2(z, x)) joined top to bottom, outward facing, smooth normals.
    /// Only the vertices some triangle needs.
    private func used(_ m: MeshData) -> MeshData {
        var place = [UInt32](repeating: .max, count: m.vertices.count), out = MeshData(); out.indices.reserveCapacity(m.indices.count)
        for i in m.indices {
            if place[Int(i)] == .max { place[Int(i)] = UInt32(out.vertices.count); out.vertices.append(m.vertices[Int(i)]) }
            out.indices.append(place[Int(i)])
        }
        return out
    }
    private func sleeve(_ rings: [[Vec3]], thin: Int? = nil, paint: (Int, Int, Vec3) -> MeshBuilder.Paint) -> MeshData {
        let n = rings[0].count
        var m = MeshData(), acc = [Vec3](repeating: .zero, count: rings.count * n)
        for r in 0..<(rings.count - 1) { for i in 0..<n {
            let j = (i + 1) % n, a = r * n + i, b = r * n + j, c = a + n, d = b + n, last = i & 1 == 0 && j == 0
            var faces = [(a, b, c), (b, d, c)]
            if let thin, r >= thin, !last {                                 // every other column from here down; the first such row fans out to meet the full one
                if i & 1 == 1 { continue }
                let k = (i + 2) % n, e = r * n + k, f = e + n
                faces = r == thin ? [(a, b, c), (b, e, f), (b, f, c)] : [(a, e, c), (e, f, c)]
            }
            for (x, y, z) in faces {
                let p = rings[x / n][x % n], q = rings[y / n][y % n], s = rings[z / n][z % n], f = simd_cross(q - p, s - p)
                guard f.length > 1e-7 else { continue }
                acc[x] += f; acc[y] += f; acc[z] += f; m.indices += [UInt32(x), UInt32(y), UInt32(z)]
            }
        } }
        for r in rings.indices { for i in 0..<n { m.vertices.append(MeshBuilder.vertex(rings[r][i], acc[r * n + i], paint(r, i, rings[r][i]))) } }
        return m
    }

    // MARK: Built things

    /// Drystone facing for every steep bank along `line`: uneven courses with a turf brow and living roots woven along the top. Reads both levels from the ground; banks under 0.45 m stay bare.
    mutating func dryWall(_ line: [Vec2], closed: Bool = false, below: Float = .infinity) {
        let pts = Curve.resample(closed ? line + [line[0]] : line, spacing: 0.3); guard pts.count > 3 else { return }
        struct Post { var p: Vec2, out: Vec2, lo: Float, hi: Float; var out3: Vec3 { Vec3(out.x, 0, out.y) } }
        let posts = pts.indices.map { i -> Post in
            let d = simd_normalize(pts[min(i + 1, pts.count - 1)] - pts[max(i - 1, 0)]), n = Vec2(d.y, -d.x)
            let a = ground.sample(pts[i] + n * 0.32, below: below)?.y ?? 0, b = ground.sample(pts[i] - n * 0.32, below: below)?.y ?? 0
            return Post(p: pts[i], out: a < b ? n : -n, lo: min(a, b), hi: max(a, b))
        }
        var m = MeshBuilder(), r = SeededRandom(UInt64(abs(line[0].x * 71 + line[0].y * 37)) + 7)
        func at(_ s: Float) -> Post { let x = clamp(s / 0.3, 0, Float(posts.count) - 1.001), i = Int(x), f = x - Float(i), a = posts[i], b = posts[i + 1]; return Post(p: a.p + (b.p - a.p) * f, out: simd_normalize(a.out + b.out + Vec2(1e-4, 0)), lo: lerp(a.lo, b.lo, f), hi: lerp(a.hi, b.hi, f)) }
        let length = Float(posts.count - 1) * 0.3, course: Float = 0.35
        let low = posts.map(\.lo).min() ?? 0, high = posts.map(\.hi).max() ?? 0
        for c in Int(floor(low / course)) - 1...Int(high / course) + 1 {
            var s = r.range(0, 0.5)
            while s < length - 0.2 {
                let w = min(r.range(0.40, 1.0), length - s), q = at(s + w * 0.5); s += w
                let y0 = max(Float(c) * course + 0.03 * Noise.value(Vec3(s * 0.7, Float(c), 1)), q.lo - 0.12), y1 = min(Float(c + 1) * course, q.hi - 0.05), tall = y1 - y0
                let l = at(s - w), e = at(s); guard min(q.hi - q.lo, l.hi - l.lo, e.hi - e.lo) > 0.45, tall > 0.10 else { continue }
                let out = Vec3(q.out.x, 0, q.out.y), up = (Vec3.up - out * 0.10).unit, damp = 1 - smoothstep01((y0 - q.lo) / 0.8), old = Noise.value(Vec3(q.p.x, Float(c), q.p.y) * 0.9)
                var tone = lerp(theme.stone, theme.rockMid, 0.30 + 0.25 * r.unit()) * (0.74 + 0.22 * r.unit()) * lerp(1, 0.72, damp)
                tone = lerp(tone, theme.lip * 0.95, 0.6 * smoothstep01(old * 2 + (q.hi - y1 < 0.3 ? 0.55 : -0.2)))
                m.pillow(Vec3(q.p.x, (y0 + y1) * 0.5, q.p.y) + out * (0.10 + 0.05 * r.unit() + 0.06 * damp), up: up, out: out, Vec2(w * 0.5 - 0.012, tall * 0.5 - 0.010), bulge: r.range(0.05, 0.11), .init(tone, .stone))
            }
        }
        var run: [Vec3] = [], widths: [Float] = [], pier: Float = -9, next = r.range(1, 3)                 // brow roots, and now and then one that climbs down
        func lay(_ b: inout MeshBuilder) {
            if run.count > 3 { for k in 0..<2 { let ph = Float(k) * .pi
                b.limb(run.indices.map { i in let a = Float(i) * 1.15 + ph; return run[i] + Vec3(0, 0.055 * sin(a), 0) + at(widths[i]).out3 * 0.06 * cos(a) }, [0.035, 0.075, 0.065, 0.08, 0.03], steps: max((run.count - 1) * 2 / 3, 3), segments: 4, .init(theme.wood * (k == 0 ? 0.66 : 0.52), .bark)) } }
            run = []; widths = []
        }
        for i in stride(from: 0, to: posts.count, by: 1) {
            let q = posts[i], s = Float(i) * 0.3, out = q.out3
            let ends = q.hi - q.lo > 0.5 && [i - 2, i + 2].contains { k in posts.indices.contains(k) ? posts[k].hi - posts[k].lo <= 0.5 : !closed }
            if ends, abs(s - pier) > 1 {                                         // a squat pier closes the masonry beside every ramp
                pier = s; let h = q.hi - q.lo + 0.62, t = simd_float4x4.translation(Vec3(q.p.x, q.lo - 0.35, q.p.y) + out * 0.10) * .rotY(yawOf(out))
                for (k, w) in [(0, Float(0.62)), (1, 0.54), (2, 0.60)] { let y0 = h * [0, 0.42, 0.86][k], y1 = h * [0.43, 0.87, 1.0][k]; m.softBox(Vec3(w, y1 - y0 - 0.02, w * 0.9), round: 0.09, cuts: 2, .init(lerp(theme.stone, k == 2 ? theme.lip : theme.rockMid, k == 2 ? 0.45 : 0.4) * (0.78 + 0.1 * r.unit()), .stone), t * .translation(Vec3(0, (y0 + y1) * 0.5, 0)) * .rotY(r.range(-0.12, 0.12))) }
            }
            if q.hi - q.lo > 0.5 { run.append(Vec3(q.p.x, q.hi + 0.01, q.p.y) + out * 0.15); widths.append(s) } else { lay(&m) }
            if s > next, q.hi - q.lo > 0.7 {
                next = s + r.range(1.6, 4.2); let side = Vec3(-out.z, 0, out.x) * r.range(-0.8, 0.8), h = q.hi - q.lo, top = Vec3(q.p.x, q.hi - 0.02, q.p.y) + out * 0.16
                m.limb([top - side * 0.4, top + out * 0.06 - Vec3(0, h * 0.25, 0), top + out * 0.05 + side * 0.35 - Vec3(0, h * 0.6, 0), top + out * 0.16 + side * 0.7 - Vec3(0, h, 0)], [0.085, 0.075, 0.05, 0.02], steps: 6, segments: 5, .init(theme.wood * 0.60, .bark))
                trailing(&m, from: top + side * 0.8 + out * 0.05, length: h * r.range(0.35, 0.8), out: out, &r)
            }
        }
        lay(&m); addVisual(m.mesh)
    }
    /// Facing for all terrace walls of a stepped isle.
    mutating func terraceWalls(_ isle: Isle) {
        for k in isle.steps.indices { let n = Int(isle.steps[k].radius * 9); dryWall((0..<n).map { let a = Float($0) / Float(n) * 2 * .pi; return isle.center.xz + Vec2(cos(a), sin(a)) * isle.brink(k, a) }, closed: true) }
    }

    /// Chunky cut-stone block; `top` is the centre of its walkable face.
    mutating func slab(_ top: Vec3, size: Vec2, thickness: Float = 0.7, yaw: Float = 0, tint: Float = 1) {
        var b = MeshBuilder(); let shade = tint * (0.95 + 0.1 * rng.unit())
        b.box(Vec3(size.x, thickness, size.y), bevel: min(0.12, thickness * 0.25), .init(theme.stone * shade, .stone), .trs(top - Vec3(0, thickness * 0.5, 0), yaw: yaw))
        addSolid(b.mesh)
    }
    /// Stone staircase; collision is a smooth ramp so feet glide up. Works for any rise, best under 35 degrees.
    mutating func stairs(from a: Vec3, to b: Vec3, width: Float) {
        let n = max(Int(abs(b.y - a.y) / 0.28), Int(simd_distance(a.xz, b.xz) / 0.9), 1), yaw = yawOf(b - a), run = simd_distance(a.xz, b.xz) / Float(n)
        var m = MeshBuilder()
        for i in 0..<n {
            let p = lerp(a, b, (Float(i) + 0.5) / Float(n)), shade = 0.92 + 0.14 * rng.unit()
            m.box(Vec3(width * (0.97 + 0.06 * rng.unit()), 0.6, run + 0.08), bevel: 0.05, .init(theme.stone * shade, .stone), .trs(p - Vec3(0, 0.3, 0), yaw: yaw))
        }
        addVisual(m.mesh)
        addCollider(strip([a, b], width: width, thickness: 1, .stone))
    }
    /// Plank bridge with rope rails. `sag` < 0 arches upward. Ends should rest ~0.5 m inside each bank.
    mutating func bridge(from a: Vec3, to b: Vec3, width: Float = 2.4, sag: Float = 0.5) {
        let length = simd_distance(a, b), n = max(Int(length / 0.42), 4), yaw = yawOf(b - a), side = yawRight(yaw)
        func deck(_ t: Float) -> Vec3 { lerp(a, b, t) - Vec3(0, sag * 4 * t * (1 - t), 0) }
        var m = MeshBuilder()
        for i in 0..<n {
            let t = (Float(i) + 0.5) / Float(n), slope = (deck(min(t + 0.01, 1)).y - deck(max(t - 0.01, 0)).y) / (0.02 * length)
            m.box(Vec3(width + rng.range(-0.12, 0.16), 0.13, length / Float(n) * 0.86), bevel: 0.03, .init(theme.wood * rng.range(0.85, 1.15), .wood),
                  .translation(deck(t) - Vec3(0, 0.065, 0)) * .rotY(yaw + rng.range(-0.02, 0.02)) * .rotX(atan(slope)))
        }
        let posts = max(Int(length / 2.6), 2)
        for s in [Float(-1), 1] {
            var rope: [Vec3] = []
            for i in 0...posts {
                let t = Float(i) / Float(posts), foot = deck(t) + side * s * (width * 0.5 + 0.02)
                m.cylinder(bottom: 0.09, top: 0.07, height: 1.25, segments: 7, .init(theme.wood * 0.75, .wood), .translation(foot - Vec3(0, 0.3, 0)))
                if i > 0, let last = rope.last { rope.append((last + foot + Vec3(0, 0.88, 0)) * 0.5 - Vec3(0, 0.2, 0)) }
                rope.append(foot + Vec3(0, 0.88, 0))
            }
            m.tube(Curve.smooth(rope, steps: 3), radii: [0.04], segments: 5, .init(theme.path * 0.9, .fabric))
        }
        addVisual(m.mesh)
        addCollider(strip((0...8).map { deck(Float($0) / 8) }, width: width + 0.1, thickness: 0.3, .wood))
    }
    /// Solid ribbon with a top, bottom and sides, following a centre line.
    private func strip(_ line: [Vec3], width: Float, thickness: Float, _ surface: Surface) -> MeshData {
        var m = MeshData()
        func quad(_ a: Vec3, _ b: Vec3, _ c: Vec3, _ d: Vec3) {
            let i = UInt32(m.vertices.count), n = simd_cross(b - a, c - a)
            for p in [a, b, c, d] { m.vertices.append(MeshBuilder.vertex(p, n, .init(.zero, surface))) }
            m.indices += [i, i + 1, i + 2, i, i + 2, i + 3]
        }
        let h = Vec3(0, thickness, 0)
        for i in 0..<(line.count - 1) {
            let r = yawRight(yawOf(line[i + 1] - line[i])) * width * 0.5, a = line[i], b = line[i + 1]
            quad(a - r, a + r, b + r, b - r); quad(b - r - h, b + r - h, a + r - h, a - r - h)
            quad(a + r, a + r - h, b + r - h, b + r); quad(b - r, b - r - h, a - r - h, a - r)
            if i == 0 { quad(a - r, a - r - h, a + r - h, a + r) }
            if i == line.count - 2 { quad(b + r, b + r - h, b - r - h, b - r) }
        }
        return m
    }

    /// What is left of a footbridge: a few planks, two posts and slack rope ends that mark a gap worth jumping. `lip` is the brink, `dir` points across.
    mutating func bridgeStub(at lip: Vec3, toward dir: Vec3, width: Float = 2.2) {
        let d = dir.flat.unit, side = simd_cross(d, .up), yaw = yawOf(d)
        var m = MeshBuilder()
        for i in 0..<4 { m.box(Vec3(width * rng.range(0.92, 1.06), 0.13, 0.36), bevel: 0.03, .init(theme.wood * rng.range(0.85, 1.15), .wood), .translation(lip + d * (0.28 - 0.42 * Float(i)) + Vec3(0, 0.02, 0)) * .rotY(yaw + rng.range(-0.05, 0.05)) * .rotX(i == 0 ? -0.1 : 0)) }
        for s in [Float(-1), 1] {
            let foot = lip - d * 0.55 + side * s * (width * 0.5 + 0.16), top = foot + Vec3(0, 1.05, 0)
            m.cylinder(bottom: 0.12, top: 0.09, height: 1.5, segments: 8, .init(theme.wood * 0.75, .wood), .trs(foot - Vec3(0, 0.35, 0)))
            m.tube(Curve.smooth([top - Vec3(0, 0.1, 0), top + d * 0.45 - Vec3(0, 0.45, 0), top + d * 0.75 - Vec3(0, 1.3, 0), top + d * 0.7 - Vec3(0, 2.1, 0)], steps: 3), radii: [0.04], segments: 5, .init(theme.path * 0.9, .fabric))
            blocker(foot, bottom: 0.13, top: 0.13, height: 1.1)
        }
        addVisual(m.mesh)
    }

    /// Climbable giant mushroom. `top` is the centre of the cap (nearly flat to 80 % of the radius); the stem reaches down to `foot`.
    mutating func mushroom(foot: Vec3, top: Vec3, radius r: Float, cap: Vec3, glow: Float = 0.35) {
        let profile = [Vec2(0.05, -0.34), Vec2(0.55, -0.36), Vec2(0.9, -0.42), Vec2(1, -0.36), Vec2(0.98, -0.24), Vec2(0.86, -0.12), Vec2(0.62, -0.04), Vec2(0.3, -0.01), Vec2(0, 0)].map { Vec2($0.x * r, $0.y * min(r, 3.4)) }
        var m = MeshBuilder()
        m.mesh.append(MeshBuilder.latheMesh(profile, segments: 30, .init(cap, .mushroom, emissive: glow * 0.35)), .translation(top))
        for i in m.mesh.vertices.indices {                                  // gills glow, rim darkens
            let y = (m.mesh.vertices[i].position.y - top.y) / min(r, 3.4), d = simd_length((m.mesh.vertices[i].position.xyz - top).flat) / r
            if y < -0.30 { m.mesh.vertices[i].color = Vec4(MeshBuilder.linear(lerp(Vec3(0.95, 0.85, 0.80), cap, 0.35)), glow * 2.2) }
            else { let c = m.mesh.vertices[i].color; m.mesh.vertices[i].color = Vec4(c.xyz * lerp(1.12, 0.72, d * d), c.w) }
        }
        for i in 0..<Int(6 + r * 2) {                                       // pale freckles, flush with the cap
            let a = Float(i) * 2.399 + top.x, d = (0.16 + 0.7 * (Float(i) / (6 + r * 2)).squareRoot()) * r, s = r * rng.range(0.05, 0.12)
            let paint = MeshBuilder.Paint(lerp(cap, Vec3(1, 0.97, 0.88), 0.72), .mushroom, emissive: glow * 0.8), c = Vec2(cos(a), sin(a)) * d, start = UInt32(m.mesh.vertices.count)
            func drape(_ q: Vec2, _ lift: Float) {
                let x = min(simd_length(q) / r, 0.97), k = max(profile.indices.dropFirst(5).first { profile[$0].x <= x * r } ?? 8, 5), o = profile[k - 1], n = profile[k]
                let y = lerp(n.y, o.y, (x * r - n.x) / max(o.x - n.x, 1e-4)), slope = (n.y - o.y) / max(o.x - n.x, 1e-4), out = Vec3(q.x, 0, q.y).unit
                m.mesh.vertices.append(MeshBuilder.vertex(top + Vec3(q.x, y + lift, q.y), (Vec3.up + out * slope).unit, paint))
            }
            drape(c, 0.05)
            for (k, lift) in [(Float(0.72), Float(0.045)), (1, -0.03)] { for j in 0..<14 { let b = Float(j) / 14 * 2 * .pi; drape(c + Vec2(cos(b), sin(b)) * s * k * (1 + 0.1 * sin(b * 3 + a)), lift) } }
            for j in 0..<UInt32(14) {
                let n = (j + 1) % 14, i0 = start + 1 + j, i1 = start + 1 + n, o0 = i0 + 14, o1 = i1 + 14
                m.mesh.indices += [start, i1, i0, i0, i1, o1, i0, o1, o0]
            }
        }
        let under = top - Vec3(0, 0.33 * min(r, 3.4), 0), lean = (foot - under).flat, w = max(0.32, r * 0.2)
        let stem = (0...6).map { i -> Vec3 in let t = Float(i) / 6; return Vec3(under.x, 0, under.z) + lean * smoothstep01(1 - t) + Vec3(0, lerp(foot.y - 0.4, under.y + 0.05, t), 0) }
        m.tube(stem, radii: [w * 1.5, w * 1.12, w, w * 0.94, w * 0.94, w * 1.05, w * 1.5], segments: 12, .init(lerp(Vec3(0.90, 0.86, 0.80), theme.stone, 0.25), .mushroom, emissive: glow * 0.12))
        addVisual(m.mesh)
        var c = MeshBuilder()
        c.mesh.append(MeshBuilder.latheMesh(profile, segments: 18, .init(.zero)), .translation(top))
        c.tube(stem, radii: [w * 1.2, w, w], segments: 8, .init(.zero))
        addCollider(c.mesh)
        keepOut.append(Vec3(foot.x, foot.z, w * 2))
    }

    /// Weathered natural arch spanning `span` metres across local X, opening along the yaw direction: layered rock with a mossy back and trailing green. Solid.
    mutating func arch(_ base: Vec3, yaw: Float, span: Float, height: Float, thickness: Float = 1.3, color: Vec3? = nil) {
        let t = simd_float4x4.trs(base, yaw: yaw), seed = base.x * 0.7 + base.z, n = 14
        let line = (0...n).map { i -> Vec3 in
            let a = Float(i) / Float(n) * .pi
            return Vec3(cos(a) * (span * 0.5 + thickness), powf(max(sin(a), 0), 0.72) * (height + thickness) - (i == 0 || i == n ? 1.2 : 0), 0)
        }
        let radii = (0...n).map { i in thickness * (1 + 0.42 * abs(cos(Float(i) / Float(n) * .pi)) + 0.16 * Noise.value(Vec3(Float(i) * 0.9, seed, 0))) }
        func stone(_ p: Vec3) -> Float {
            var d = Float(99)
            for i in 0..<n { d = min(d, Sdf.capsule(p * Vec3(1, 1, 0.86), line[i], line[i + 1], radii[i], radii[i + 1])) }
            let lay = p.y * 2.1 + Noise.value(p * 0.35 + seed) * 2.2, bed = abs(lay - lay.rounded()) * 2
            return d - thickness * (0.26 * Noise.fbm(p * (0.75 / thickness) + seed, octaves: 3) + 0.13 * smoothstep01(bed * 1.6 - 0.3)) + thickness * 0.10
        }
        let r = thickness * 1.9, k = max(thickness * 0.24, 0.22); var m = MeshBuilder()
        m.blob(Vec3(-span * 0.5 - thickness - r, -1.4, -r), Vec3(span * 0.5 + thickness + r, height + thickness + r, r), cell: k, .init(.one, .stone), sdf: stone)
        let light = color ?? theme.rockLight
        for i in m.mesh.vertices.indices {
            let v = m.mesh.vertices[i], p = v.position.xyz, lay = (p.y * 2.1 + Noise.value(p * 0.35 + seed) * 2.2).rounded(), top = smoothstep01((v.normal.y - 0.35) * 2.6 + Noise.value(p * 0.9) * 0.7)
            let c = lerp(theme.rockMid, light, 0.5 + 0.5 * Noise.value(Vec3(lay * 1.7, seed, 2))) * (0.92 + 0.14 * Noise.value(p * 1.1)) * lerp(0.62, 1, smoothstep01(v.normal.y * 0.8 + 0.9))
            m.mesh.vertices[i].color = Vec4(MeshBuilder.linear(lerp(c, theme.lip * 0.9, top * 0.9)), 0)
        }
        addVisual(moved(m.mesh, t))
        var vines = MeshBuilder(), pick = SeededRandom(UInt64(abs(seed * 13)) + 5)
        for i in 3...(n - 3) { for side in [Float(-1), 1] where pick.unit() < 0.6 {
            let q = line[i] + Vec3(pick.range(-0.5, 0.5), radii[i] * 0.55, side * radii[i] * 0.95), l = min(pick.range(0.6, 2.2), max(q.y - 2.6, 0.4))
            trailing(&vines, from: q, length: l, out: Vec3(0, 0, side), &pick)
        } }
        addVisual(moved(vines.mesh, t))
        var c = MeshBuilder(); c.tube(line, radii: radii, segments: 9, .init(.zero)); addCollider(moved(c.mesh, t))
    }
    private func moved(_ m: MeshData, _ t: simd_float4x4) -> MeshData { var o = MeshData(); o.append(m, t); return o }
    /// One hanging strand of leaves.
    private func trailing(_ b: inout MeshBuilder, from p: Vec3, length: Float, out: Vec3, _ r: inout SeededRandom) {
        let n = max(Int(length / 0.13), 3), side = simd_cross(.up, out).unit, wave = r.range(0, 6)
        for i in 0..<n {
            let u = Float(i) / Float(n), q = p + out * (0.10 * sin(u * 3)) + side * (0.09 * sin(u * 7 + wave)) - Vec3(0, u * length, 0), f: Float = i % 2 == 0 ? 1 : -1, l = 0.17 * (1.15 - 0.55 * u) * r.range(0.8, 1.2)
            let ax = (side * f * 0.8 + out * 0.45 - Vec3(0, 0.6, 0)).unit, w = simd_cross(ax, out).unit * l * 0.36, k = UInt32(b.mark), c = lerp(theme.lip, theme.grassWarm, u * 0.7) * r.range(0.85, 1.15)
            for (x, s) in [(q, Float(0.65)), (q + ax * l * 0.45 + w, 1), (q + ax * l, 1.2), (q + ax * l * 0.45 - w, 1)] { b.mesh.vertices.append(MeshBuilder.vertex(x, (out + .up * 0.5).unit, .init(c * s, .foliage, sway: 0.35 * u))) }
            b.mesh.indices += [k, k + 1, k + 2, k, k + 2, k + 3]
        }
    }
    /// Rough standing rock wall / buttress with a mossy crown; `base` is its ground centre.
    /// `pins` hold the outline where a gap must keep its exact width.
    mutating func crag(_ base: Vec3, size: Vec3, yaw: Float = 0, pins: [Vec2] = []) {
        let low = isle(Isle(base + Vec3(0, size.y * 0.8, 0), radius: Vec2(size.x, size.z) * 0.5, yaw: yaw, wobble: 0.28, depth: size.y * 0.8 + 0.8, mesa: true, bump: 0.55, cell: 0.75, pins: pins))
        let a = low.seed * 1.7, off = Vec3(cos(a) * size.x, 0, sin(a) * size.z) * 0.15
        isle(Isle(base + off + Vec3(0, size.y * 1.16, 0), radius: Vec2(size.x, size.z) * 0.29, yaw: yaw + 0.5, wobble: 0.34, depth: size.y * 0.5, mesa: true, bump: 0.5, cell: 0.7))
    }

    /// Stone arch and mossy buttresses that frame a region gate (the door itself is an object). `reach` = half width to close off.
    mutating func gateArch(at p: Vec3, yaw: Float, reach: Float) {
        let r = yawRight(yaw), w = reach - 2.7
        arch(p, yaw: yaw, span: 5, height: 4.7, thickness: 0.85, color: theme.stone)
        for s in [Float(-1), 1] {
            crag(p + r * s * (2.7 + w * 0.5), size: Vec3(w, 6.4, 2.6), yaw: -yaw)
            var wall = MeshBuilder(); wall.box(Vec3(7, 16, 1), bevel: 0, .init(.zero), .trs(p + r * s * (reach + 3) + Vec3(0, 2, 0), yaw: yaw))
            solid.append(wall.mesh)                                          // unseen: nobody air-dashes round the end of the wall
        }
        keepOut.append(Vec3(p.x, p.z, 2.6))
    }
    /// Cottage turned to look at `target`, with a simple collider.
    mutating func cottage(at p: Vec2, facing target: Vec2, scale s: Float = 1) {
        let yaw = yawOf(Vec3(target.x - p.x, 0, target.y - p.y)), q = on(p, lift: -0.08)
        prop(.cottage, .trs(q, yaw: yaw, scale: Vec3(repeating: s)))
        blocker(box: Vec3(4.15, 3.2, 3.7) * s, at: q, yaw: yaw)
    }
    /// One of the boat-roofed homes turned to look at `target`, with a shell one can climb about on.
    mutating func home(_ id: MeshID, at p: Vec2, facing target: Vec2, scale s: Float = 1, sink: Float = 0.06, below: Float = .infinity) {
        let t = simd_float4x4.trs(on(p, lift: -sink, below: below), yaw: yawOf(Vec3(target.x - p.x, 0, target.y - p.y)), scale: Vec3(repeating: s))
        prop(id, t); if let m = MeshLibrary.shell(id) { addCollider(moved(m, t)) }
    }
    /// Wooden mill race: water in a trough of boards along `line` (its floor), on splayed trestles wherever the ground lies more than a metre below. The rim can be walked.
    mutating func gutter(_ line: [Vec3], width w: Float = 0.95, trestle: Float = 4.2, bare: [Vec3] = []) {
        let pts = Curve.smooth(line, steps: 4); var m = MeshBuilder(), walked = trestle * 0.5
        for i in 0..<pts.count - 1 {
            let a = pts[i], b = pts[i + 1], d = b - a, l = d.length, t = simd_float4x4.translation((a + b) * 0.5) * .rotY(yawOf(d)) * .rotX(atan2(d.y, simd_length(d.xz))), side = yawRight(yawOf(d))
            m.box(Vec3(w, 0.08, l + 0.06), bevel: 0.015, .init(theme.wood * rng.range(0.62, 0.8), .wood), t)
            for s in [Float(-1), 1] {
                for (y, h) in [(Float(0.03), Float(0.19)), (0.225, 0.17)] { m.box(Vec3(0.075, h, l + 0.05), bevel: 0.02, .init(lerp(theme.wood, theme.lip, y > 0.1 ? 0.10 : 0.30) * rng.range(0.66, 1.0), .wood), t * .translation(Vec3(s * (w * 0.5 + rng.range(-0.01, 0.015)), y, 0))) }
                if i % 2 == 0 { m.box(Vec3(0.07, 0.52, 0.10), bevel: 0.02, .init(theme.wood * 0.62, .wood), t * .translation(Vec3(s * (w * 0.5 + 0.06), 0.10, 0))) }
                if rng.range(0, 1) < 0.42 { trailing(&m, from: (a + b) * 0.5 + side * s * (w * 0.5 + 0.07) + Vec3(0, 0.27, 0), length: rng.range(0.35, 1.0), out: side * s, &rng) }
            }
            if i % 2 == 0 { m.box(Vec3(w + 0.28, 0.10, 0.12), bevel: 0.02, .init(theme.wood * 0.7, .wood), t * .translation(Vec3(0, -0.09, 0))) }
            walked += l
            if walked > trestle, let g = ground.sample(a.xz, below: a.y - 1)?.y, a.y - g > 1, !bare.contains(where: { simd_distance($0.xz, a.xz) < $0.y }) {
                walked = 0; let h = a.y - g
                for s in [Float(-1), 1] {
                    let foot = on(a.xz + side.xz * s * (w * 0.5 + 0.12 + h * 0.10), lift: -0.25, below: a.y - 1), top = a + side * s * (w * 0.5 - 0.02) + Vec3(0, 0.05, 0)
                    m.limb([foot, lerp(foot, top, 0.5) + side * s * 0.05, top], [0.125, 0.10, 0.085], steps: 4, segments: 7, .init(theme.wood * 0.72, .bark)); blocker(foot, bottom: 0.13, top: 0.12, height: 1.6)
                }
                for y in stride(from: h * 0.34, to: h - 0.6, by: 1.5) { let u = y / h, half = w * 0.5 + 0.1 + (1 - u) * h * 0.10, c = Vec3(a.x, g + y, a.z); m.limb([c - side * (half + 0.12), c + side * (half + 0.12)], [0.055], steps: 1, segments: 6, .init(theme.wood * 0.8, .bark)) }
            }
        }
        addVisual(m.mesh)
        addVisual(ribbon(pts.map { $0 + Vec3(0, 0.17, 0) }, width: w * 0.86) { _, side in .init(lerp(theme.water, theme.foam, 0.05 + 0.10 * abs(side)), .water) })
        addCollider(strip(pts.map { $0 + Vec3(0, 0.12, 0) }, width: w + 0.15, thickness: 0.25, .wood))
    }
    /// Two rows of trees leaning over a path until their crowns meet.
    mutating func treeTunnel(along line: [Vec2], tree: MeshID, gap: Float, spacing: Float, lean: Float = 0.26, scale: Float = 1) {
        let pts = Curve.resample(Curve.smooth(line), spacing: spacing)
        for i in pts.indices {
            let d = pts[min(i + 1, pts.count - 1)] - pts[max(i - 1, 0)], dir = Vec3(d.x, 0, d.y).unit, side = simd_cross(dir, .up)
            for s in [Float(-1), 1] {
                let foot = on(pts[i] + side.xz * s * gap, lift: -0.15)
                guard ground.sample(foot.xz) != nil, !noTrees.covers(foot.xz, margin: 0.3) else { continue }
                let k = rng.range(0.88, 1.06) * scale
                prop(tree, .translation(foot) * .rotation(lean, dir * -s) * .rotY(rng.range(0, 6.28)) * .scale(k), tint: Vec3(repeating: rng.range(0.94, 1.06)))
                blocker(foot, bottom: 0.45 * k, top: 0.4 * k, height: 2.4)
            }
        }
    }
    /// A ring of cloud banks below and floating rocks around the play space.
    mutating func skyDressing(around c: Vec2, radius: Vec2, low: Float, clouds: Int, rocks: Int, tint: Vec3 = Vec3(1, 1, 1)) {
        for i in 0..<clouds {
            let a = Float(i) * 2.399, d = 0.25 + 0.95 * (Float(i) / Float(clouds)).squareRoot(), p = c + Vec2(cos(a), sin(a)) * radius * d
            prop(.cloudPuff, .trs(Vec3(p.x, low + rng.range(-4, 3), p.y), yaw: rng.range(0, 6.28), scale: Vec3(rng.range(1.8, 3.6), rng.range(1.2, 2), rng.range(1.6, 3))), tint: tint)
        }
        let gates = [Anchor.start, Anchor.meadowToGrotto, Anchor.grottoToCliffs, Anchor.cliffsToHearth, Anchor.hearthCenter]
        for i in 0..<rocks {                                                 // rocks keep well clear of anything one can stand on
            let a = Float(i) * 2.399 + 1, d = rng.range(0.9, 1.15), p = c + Vec2(cos(a), sin(a)) * radius * d, s = rng.range(0.7, 2.4), y = rng.range(low + 6, 16), yaw = rng.range(0, 6.28)
            let overLand = (0..<9).contains { k in ground.sample(p + (k == 0 ? .zero : Vec2(cos(Float(k)), sin(Float(k))) * (3 + s * 2))) != nil }
            if overLand || gates.contains(where: { simd_distance($0.xz, p) < 24 }) { continue }
            prop(.floatingRock, .trs(Vec3(p.x, y, p.y), yaw: yaw, scale: Vec3(repeating: s)), tint: lerp(Vec3(1, 1, 1), tint, 0.6))
        }
    }

    // MARK: Water

    /// Still water. Combine with an `Isle.Feature.bowl` underneath.
    mutating func pool(_ center: Vec3, radius: Float) {
        var m = MeshData(); let n = 36
        for r in 0...3 { for s in 0..<n {
            let a = Float(s) / Float(n) * 2 * .pi, d = radius * Float(r) / 3 * (1 + 0.06 * sin(a * 3 + center.x))
            m.vertices.append(MeshBuilder.vertex(center + Vec3(cos(a) * d, 0, sin(a) * d), .up, .init(lerp(theme.water, theme.foam, r == 3 ? 0.08 : 0), .water)))
        } }
        for r in 0..<3 { for s in 0..<n {
            let a = UInt32(r * n + s), b = UInt32(r * n + (s + 1) % n), c = a + UInt32(n), d = b + UInt32(n)
            m.indices += r == 0 ? [a, d, c] : [a, b, c, b, d, c]
        } }
        addVisual(m); keepOut.append(Vec3(center.x, center.z, radius))
    }
    /// Still water over all ground of `isle` that lies below `level` within `reach` of `line`: the shore is where the land comes up through it.
    mutating func lake(on isle: Isle, level: Float, around line: [Vec3], reach: Float) {
        let lo = line.reduce(Vec2(repeating: .infinity)) { simd_min($0, $1.xz) } - reach, hi = line.reduce(Vec2(repeating: -.infinity)) { simd_max($0, $1.xz) } + reach, step: Float = 1.2
        var m = MeshData(), index: [SIMD2<Int32>: UInt32] = [:]
        func wet(_ p: Vec2) -> Bool { isle.inside(p) > 0.2 && Curve.nearest(p, line).distance < reach && isle.height(p) < level }
        func corner(_ i: Int, _ j: Int) -> UInt32 {
            let k = SIMD2(Int32(i), Int32(j)); if let n = index[k] { return n }
            let p = lo + Vec2(Float(i), Float(j)) * step, n = UInt32(m.vertices.count), shallow = smoothstep01(1 - (level - isle.height(p)) / 0.5)
            m.vertices.append(MeshBuilder.vertex(Vec3(p.x, level, p.y), .up, .init(lerp(theme.water, theme.foam, 0.16 * shallow), .water))); index[k] = n; return n
        }
        for i in 0..<Int((hi.x - lo.x) / step) { for j in 0..<Int((hi.y - lo.y) / step) {
            guard [(0, 0), (1, 0), (0, 1), (1, 1)].contains(where: { wet(lo + Vec2(Float(i + $0.0), Float(j + $0.1)) * step) }) else { continue }
            let a = corner(i, j), b = corner(i + 1, j), c = corner(i + 1, j + 1), d = corner(i, j + 1); m.indices += [a, c, b, a, d, c]
        } }
        addVisual(m)
    }
    /// Water for a `.river` bed of the same line and width.
    mutating func river(_ line: [Vec3], width: Float) {
        addVisual(ribbon(line, width: width * 0.84) { _, side in .init(lerp(theme.water, theme.foam, 0.04 + 0.05 * abs(side)), .water) })
        for p in Curve.resample(line.map(\.xz), spacing: 1) { keepOut.append(Vec3(p.x, p.y, width * 0.42)) }
    }
    /// Stream ribbon lying `depth` above the bed of a matching `.channel`; never flows uphill.
    mutating func stream(_ line: [Vec2], width: Float, depth: Float) {
        var y = Float.infinity
        let pts = Curve.resample(line, spacing: 1.2).map { p -> Vec3 in y = min(y, on(p).y + depth); return Vec3(p.x, y, p.y) }
        addVisual(ribbon(pts, width: width) { _, side in .init(lerp(theme.water, theme.foam, 0.04 + 0.05 * abs(side)), .water) })
        for p in pts { keepOut.append(Vec3(p.x, p.z, width * 0.5 + 0.1)) }
    }
    /// Sheet of water pouring off an edge at `lip` in direction `dir`, thinning to mist after `drop` metres.
    mutating func waterfall(_ lip: Vec3, direction dir: Vec3, width: Float, drop: Float) {
        let d = dir.flat.unit
        let pts = (0...14).map { i -> Vec3 in let t = Float(i) / 14; return lip + d * (0.3 + 1.7 * t.squareRoot()) * (i == 0 ? 0 : 1) - Vec3(0, drop * t * t, 0) }
        for s in [Float(1), 0.55] {
            addVisual(ribbon(pts.map { $0 + d * (1 - s) * 0.5 }, width: width * s, across: Vec3(-d.z, 0, d.x), bow: width * s * 0.45) { t, side in .init(lerp(theme.water, theme.foam, clamp(0.3 + t * 0.6 + abs(side) * 0.25, 0, 1)), .water, emissive: 0.05) })
        }
    }
    /// `paint` gets (0...1 along, -1...1 across). `bow` curls the edges back so a falling sheet keeps its body when seen from the side.
    private func ribbon(_ pts: [Vec3], width: Float, across: Vec3? = nil, bow: Float = 0, paint: (Float, Float) -> MeshBuilder.Paint) -> MeshData {
        var m = MeshData(); guard pts.count > 1 else { return m }
        for (i, p) in pts.enumerated() {
            let d = (pts[min(i + 1, pts.count - 1)] - pts[max(i - 1, 0)]).unit, r = across ?? simd_cross(d, .up).unit, n = simd_cross(r, d).unit
            let back = simd_cross(.up, r) * bow
            for s in 0...4 { let x = Float(s) / 2 - 1; m.vertices.append(MeshBuilder.vertex(p + r * x * width * 0.5 - back * x * x, (n * width + r * x * bow * 2).unit, paint(Float(i) / Float(pts.count - 1), x))) }
        }
        for i in 0..<UInt32(pts.count - 1) { for s in 0..<UInt32(4) { let a = i * 5 + s, b = a + 1, c = a + 5, d = c + 1; m.indices += [a, b, d, a, d, c] } }
        return m
    }

    // MARK: Props and planting

    /// Simple frustum collider (bottom radius, top radius, height) for props with a solid core.
    static func core(_ id: MeshID) -> Vec3? {
        switch id {
        case .treeRound, .treeBlossom: Vec3(0.45, 0.32, 2.6)
        case .treeTall: Vec3(0.42, 0.28, 3)
        case .treeElder: Vec3(1.35, 1.0, 6)
        case .rockLarge: Vec3(1.15, 0.7, 1.9)
        case .mushroomGlowTall: Vec3(0.24, 0.18, 1.2)
        case .mushroomGiant: Vec3(0.95, 0.6, 6)
        case .crystalCluster: Vec3(0.6, 0.25, 1.2)
        case .ruinPillar: Vec3(0.55, 0.5, 2.6)
        case .windmillTower: Vec3(2.1, 1.5, 7)
        case .branchLamp: Vec3(0.16, 0.10, 2)
        case .fountainLamp: Vec3(2.35, 2.30, 0.62)
        case .cargo: Vec3(0.85, 0.7, 0.95)
        case .reedOrgan, .potRack: Vec3(0.5, 0.4, 1.5)
        default: nil
        }
    }
    /// Call for each leg of the route, in order. Follows the hero with a lazily turning camera and keeps crowns out of its way, both where it lags and where it has settled.
    mutating func keepLensClear(from a: Vec2, to b: Vec2) {
        let d = b - a, run = simd_length(d); guard run > 0.1 else { return }
        let want = yawOf(Vec3(d.x, 0, d.y)), n = max(Int(run / 0.9), 1)
        for i in 1...n {
            lensYaw = wrapAngle(lensYaw + sin(wrapAngle(want - lensYaw)) * 0.1 * run / Float(n))
            let q = a + d * (Float(i) / Float(n))
            for back in [Float(4.6), 8] { for yaw in [lensYaw, want] { let c = q - yawForward(yaw).xz * back; noTrees.append(Vec3(c.x, c.y, 2.9)) } }
        }
    }
    /// How far (0...1 m) a tall plant must stay outside `noTrees`; nil for things the camera looks over.
    private static func crown(_ id: MeshID) -> Float? {
        switch id {
        case .treeRound, .treeTall, .treeBlossom, .mushroomGiant: 1
        case .treeElder: -0.6                                                   // its crown begins far overhead
        case .mushroomGlowTall: -1.4
        default: nil
        }
    }
    /// Static scenery standing on the ground; solid things get their collider and a planting keep-out.
    mutating func prop(_ id: MeshID, at p: Vec2, yaw: Float = 0, scale s: Float = 1, sink: Float = 0.04, below: Float = .infinity, tint: Vec3 = Vec3(1, 1, 1)) {
        let q = on(p, lift: -sink * s, below: below)
        props.append(PropInstance(mesh: id, transform: .trs(q, yaw: yaw, scale: Vec3(repeating: s)), tint: Vec4(tint, 1)))
        guard let c = Self.core(id) else { return }
        blocker(q, bottom: c.x * s, top: c.y * s, height: c.z * s)
    }
    /// Scenery hanging in the air or needing a custom transform. No collider.
    mutating func prop(_ id: MeshID, _ t: simd_float4x4, tint: Vec3 = Vec3(1, 1, 1)) { props.append(PropInstance(mesh: id, transform: t, tint: Vec4(tint, 1))) }
    /// Invisible upright collider.
    mutating func blocker(_ base: Vec3, bottom: Float, top: Float, height: Float) {
        var b = MeshBuilder(); b.cylinder(bottom: bottom, top: top, height: height, segments: 8, .init(.zero), .translation(base))
        solid.append(b.mesh); keepOut.append(Vec3(base.x, base.z, bottom + 0.25))          // not indexed as ground: nothing gets planted on top
    }
    mutating func blocker(box size: Vec3, at base: Vec3, yaw: Float) {
        var b = MeshBuilder(); b.box(size, bevel: 0, .init(.zero), .trs(base + Vec3(0, size.y * 0.5, 0), yaw: yaw))
        solid.append(b.mesh); keepOut.append(Vec3(base.x, base.z, simd_length(size.xz) * 0.5))
    }

    /// Rule-based planting. `cluster` 0 = even, 1 = tight drifts following noise. `trailGap` = metres kept clear beside paths. `apart` = least distance between two of this call.
    mutating func scatter(_ ids: [MeshID], count: Int, on isle: Isle, spacing: Float = 1, trailGap: Float = 0.6, edgeGap: Float = 1, maxSlope: Float = 30, cluster: Float = 0.5, apart: Float = 0,
                          scale: ClosedRange<Float> = 0.8...1.25, tint: ((Vec3, inout SeededRandom) -> Vec3)? = nil, where rule: ((Vec3) -> Bool)? = nil) {
        guard !ids.isEmpty else { return }
        let minUp = cos(maxSlope * .pi / 180), phase = rng.range(0, 50), girth: Float = ids.contains { Self.core($0) != nil } ? 0.8 : 0          // trunks keep clear of what small growth may touch
        var placed = 0, tries = 0, spots: [Vec2] = []
        while placed < count, tries < count * 14 {
            tries += 1
            guard let p = randomPoint(on: isle, edgeGap: edgeGap) else { continue }
            if cluster > 0, Noise.value(Vec3(p.x * 0.17, phase, p.y * 0.17)) < cluster * 1.3 - 1 + rng.range(-0.25, 0.25) { continue }
            guard !keepOut.covers(p, margin: min(spacing * 0.4, 1)), !noProps.covers(p, margin: girth), trailDistance(p) > trailGap, let g = ground.sample(p), g.normal.y > minUp, g.y < isle.height(p) + 0.3 else { continue }
            let at = Vec3(p.x, g.y, p.y); if let rule, !rule(at) { continue }
            let id = ids[Int(rng.next() % UInt64(ids.count))]
            if let crown = Self.crown(id), noTrees.covers(p, margin: crown) { continue }
            if apart > 0 { if spots.contains(where: { simd_distance($0, p) < apart }) { continue }; spots.append(p) }
            prop(id, at: p, yaw: rng.range(0, 2 * .pi), scale: rng.range(scale.lowerBound, scale.upperBound), tint: tint?(at, &rng) ?? Vec3(repeating: rng.range(0.92, 1.08)))
            if spacing > 0.5, Self.core(id) == nil { keepOut.append(Vec3(p.x, p.y, spacing * 0.5)) }
            placed += 1
        }
    }
    /// Grass tufts, thicker in drifts and thinner near paths and edges.
    mutating func grass(on isle: Isle, count: Int, height: ClosedRange<Float> = 0.28...0.62) {
        var placed = 0, tries = 0
        while placed < count, tries < count * 4 {
            tries += 1
            guard let p = randomPoint(on: isle, edgeGap: 0.05) else { continue }
            let drift = 0.5 + 0.5 * Noise.value(Vec3(p.x * 0.2, isle.seed, p.y * 0.2))
            guard rng.unit() < 0.35 + 0.9 * drift else { continue }
            let trail = trailDistance(p)
            guard trail > 0.1 + 0.4 * rng.unit(), !keepOut.covers(p, margin: -0.25), let g = ground.sample(p), g.normal.y > 0.69, abs(g.y - isle.height(p)) < 0.25 else { continue }
            let h = lerp(height.lowerBound, height.upperBound, clamp(drift * 0.7 + rng.unit() * 0.45, 0, 1)) * lerp(0.55, 1, clamp(trail / 2, 0, 1))
            let c = groundColor(Vec3(p.x, g.y, p.y), g.normal, 0) * rng.range(0.88, 1.1)
            blades.append(GrassBlade(positionHeight: Vec4(p.x, g.y - 0.03, p.y, h), colorYaw: Vec4(MeshBuilder.linear(c), rng.range(0, 2 * .pi))))
            placed += 1
        }
    }
    /// Uniform by area inside the outline.
    private mutating func randomPoint(on isle: Isle, edgeGap: Float) -> Vec2? {
        let a = rng.range(0, 2 * .pi), r = isle.rim(a), most = max(isle.radius.x, isle.radius.y) * (1 + isle.wobble) + simd_length(isle.offset), d = most * rng.unit().squareRoot()
        return d < r - edgeGap ? isle.center.xz + Vec2(cos(a), sin(a)) * d : nil
    }
    /// A paved lane along a trail, flush enough to walk over. Visual only.
    mutating func paving(_ line: [Vec2], spacing: Float = 1.15, width: Float = 0.9) {
        for p in Curve.resample(line, spacing: spacing) {      // loose flagstones used to lie here; what is scattered later still counts on the numbers they drew
            let q = p + Vec2(rng.range(-0.3, 0.3), rng.range(-0.3, 0.3)) * width
            if let g = ground.sample(q), g.normal.y > 0.8 { _ = rng.range(0.3, 0.52); _ = rng.range(0.9, 1.08); _ = rng.range(0, 6.28) }
        }
        lane(line, half: width * 1.05)
    }

    // MARK: Output

    /// Hands everything to the level: visuals are cut into `chunk`-metre tiles for culling.
    func finish(into l: inout LevelData, chunk: Float = 44) {
        var tiles: [SIMD2<Int32>: [Int]] = [:], i = 0
        while i + 2 < seen.indices.count {
            let c = (seen.vertices[Int(seen.indices[i])].position.xyz + seen.vertices[Int(seen.indices[i + 1])].position.xyz + seen.vertices[Int(seen.indices[i + 2])].position.xyz) / 3
            tiles[SIMD2(Int32(floor(c.x / chunk)), Int32(floor(c.z / chunk))), default: []].append(i); i += 3
        }
        var remap = [UInt32](repeating: .max, count: seen.vertices.count)
        for key in tiles.keys.sorted(by: { ($0.x, $0.y) < ($1.x, $1.y) }) {
            var m = MeshData(); let list = tiles[key] ?? []; m.indices.reserveCapacity(list.count * 3)
            var used: [Int] = []
            for t in list { for k in 0..<3 {
                let v = Int(seen.indices[t + k])
                if remap[v] == .max { remap[v] = UInt32(m.vertices.count); m.vertices.append(seen.vertices[v]); used.append(v) }
                m.indices.append(remap[v])
            } }
            for v in used { remap[v] = .max }
            l.chunks.append(StaticChunk(mesh: m))
        }
        l.collision.append(solid)
        l.props += props; l.grass += blades; l.lights += lights; l.rides += rides; l.paved += paved
    }
}

/// Places gameplay things on finished terrain: hands out ids (region * 1000 + n), snaps everything to the ground and records the intended route.
struct RegionAuthor {
    let region: Int
    var kit: TerrainKit
    private(set) var path: [PathNode] = []
    private var pickups: [PickupSpawn] = [], enemies: [EnemySpawn] = [], objects: [ObjectSpawn] = [], platforms: [PlatformSpawn] = [], checkpoints: [CheckpointInfo] = []
    private var count = 0

    init(region: Int, kit: TerrainKit) { self.region = region; self.kit = kit }
    private mutating func newID() -> Int { count += 1; return region * 1000 + count }
    /// Skips ids of things that no longer exist, so what old saves have collected keeps its number.
    mutating func reserve(_ n: Int) { count += n }

    // MARK: Things

    /// `clear` is the radius kept free of planting.
    @discardableResult mutating func object(_ kind: ObjectKind, at p: Vec2, yaw: Float = 0, scale: Float = 1, clear: Float = 1.1, below: Float = .infinity) -> Vec3 {
        let q = kit.on(p, below: below)
        objects.append(ObjectSpawn(id: newID(), kind: kind, position: q, yaw: yaw, scale: scale))
        if clear > 0 { kit.keepOut.append(Vec3(p.x, p.y, clear)) }
        return q
    }
    /// Something that hangs in the air, such as windmill sails.
    mutating func object(_ kind: ObjectKind, at p: Vec3, yaw: Float, scale: Float = 1) { objects.append(ObjectSpawn(id: newID(), kind: kind, position: p, yaw: yaw, scale: scale)) }
    /// The player respawns at `p` facing `yaw`; the lamp post stands `side` metres to the right (negative = left).
    mutating func checkpoint(_ index: Int, at p: Vec2, yaw: Float, side: Float = 1.3, below: Float = .infinity) {
        let r = yawRight(yaw).xz
        object(.checkpoint(index: index), at: p + r * side, yaw: yaw, clear: 0.6, below: below)
        checkpoints.append(CheckpointInfo(index: index, position: kit.on(p, below: below), yaw: yaw, region: region))
    }
    /// Bouncy cap sunk into the turf so it can simply be walked onto.
    mutating func springcap(at p: Vec2, sunk: Float = 0.58, below: Float = .infinity) {
        let q = kit.on(p, lift: -sunk, below: below)
        objects.append(ObjectSpawn(id: newID(), kind: .springcap, position: q)); kit.keepOut.append(Vec3(p.x, p.y, 1.5))
    }
    /// `cast` puts one of the later Gloams in its place.
    mutating func enemy(_ kind: EnemyKind, at p: Vec2, leash: Float = 9, below: Float = .infinity, as cast: GloamKind? = nil) { kit.noProps.append(Vec3(p.x, p.y, 1.8)); enemies.append(EnemySpawn(id: newID(), kind: kind, position: kit.on(p, below: below), leash: leash, cast: cast)) }
    mutating func platform(_ mesh: MeshID, from a: Vec3, to b: Vec3, period: Float = 6, phase: Float = 0, group: Int = 0, yaw: Float = 0, spin: Float = 0, crumbles: Bool = false) -> Int {
        let id = newID()
        platforms.append(PlatformSpawn(id: id, mesh: mesh, a: a, b: b, period: period, phase: phase, group: group, yaw: yaw, spin: spin, crumbles: crumbles)); return id
    }
    mutating func pickup(_ kind: PickupKind, at p: Vec3) { kit.noProps.append(Vec3(p.x, p.z, 1)); pickups.append(PickupSpawn(id: newID(), kind: kind, position: p)) }
    mutating func pickup(_ kind: PickupKind, on p: Vec2, below: Float = .infinity) { pickup(kind, at: kit.on(p, lift: kind == .bigGlimmer ? 1.2 : 1, below: below)) }
    /// Evenly spaced along a curve, a metre above the ground.
    mutating func glimmers(_ line: [Vec2], count n: Int, below: Float = .infinity) {
        let pts = Curve.smooth(line), lengths = pts.indices.dropFirst().reduce(into: [Float(0)]) { $0.append(($0.last ?? 0) + simd_distance(pts[$1 - 1], pts[$1])) }
        guard let total = lengths.last, n > 0 else { return }
        for i in 0..<n {
            let d = n == 1 ? 0 : total * Float(i) / Float(n - 1), k = max((lengths.firstIndex { $0 >= d } ?? 1), 1), span = max(lengths[k] - lengths[k - 1], 1e-4)
            pickup(.glimmer, on: pts[k - 1] + (pts[k] - pts[k - 1]) * ((d - lengths[k - 1]) / span), below: below)
        }
    }
    /// A jump-shaped arc between two foot positions, rising `apex` above the higher end.
    mutating func glimmers(arc a: Vec3, _ b: Vec3, apex: Float, count n: Int) {
        for i in 0..<n {
            let t = (Float(i) + 0.5) / Float(n), top = max(a.y, b.y) + apex, k = 4 * t * (1 - t)
            pickup(.glimmer, at: Vec3(lerp(a.x, b.x, t), lerp(lerp(a.y, b.y, t), top, k) + 0.8, lerp(a.z, b.z, t)))
        }
    }
    mutating func glimmers(ring c: Vec2, radius: Float, count n: Int, below: Float = .infinity) {
        for i in 0..<n { let a = Float(i) / Float(n) * 2 * .pi; pickup(.glimmer, on: c + Vec2(cos(a), sin(a)) * radius, below: below) }
    }

    // MARK: Route (each node's `move` is how you get TO it from the previous one)

    /// First node, for routes that begin on ground another region built.
    mutating func begin(at p: Vec3) { add(p, .walk) }
    var here: Vec3 { path.last?.position ?? .zero }
    /// Walks the given points in straight lines, adding nodes at most `every` metres apart.
    mutating func walk(_ points: Vec2..., every: Float = 5.5) { walk(points, every: every) }
    mutating func walk(_ points: [Vec2], every: Float = 5.5) {
        for p in points {
            guard !path.isEmpty else { path.append(PathNode(position: kit.on(p))); continue }
            let a = here.xz, n = max(Int((simd_distance(a, p) / every).rounded(.up)), 1)
            for i in 1...n { let q = a + (p - a) * (Float(i) / Float(n)); add(kit.on(q, below: here.y + 2.2), .walk) }
            for i in 0...(n * 6) { let q = a + (p - a) * (Float(i) / Float(n * 6)); kit.noProps.append(Vec3(q.x, q.y, 1.25)) }
        }
    }
    /// Jump to a point on land; picks single or double jump from the rise and distance unless told.
    mutating func jump(to p: Vec2, double: Bool? = nil, below: Float? = nil) { jump(at: kit.on(p, below: below ?? here.y + 4), double: double) }
    mutating func jump(at q: Vec3, double: Bool? = nil) {
        let big = double ?? (q.y - here.y > 1.95 || simd_distance(q.xz, here.xz) > 5.2)
        add(q, big ? .doubleJump : .jump)
    }
    /// From a node beside a flush springcap (see `springcap`), walk over it and fly to `p`.
    mutating func spring(to p: Vec2) { add(kit.on(p, below: here.y + 8), .spring) }
    /// Next point along a ride road, at most 12 m on. Ridden if the ride is owned, walked otherwise.
    mutating func drive(to p: Vec3) { if simd_distance(p, here) > 0.5 { add(p, .drive) } }
    /// Waits at the dock until the platform is at its `a` end, then boards and rides to `b`.
    mutating func ride(_ id: Int) {
        guard let p = platforms.first(where: { $0.id == id }) else { return }
        add(p.a + (here - p.a).flat.unit, .waitFor(platformID: id)); add(p.b, .ride(platformID: id))
    }
    private mutating func add(_ p: Vec3, _ move: PathNode.Move) { if let last = path.last { kit.keepLensClear(from: last.position.xz, to: p.xz) }; path.append(PathNode(position: p, move: move)); kit.noProps.append(Vec3(p.x, p.z, 1.4)) }

    func finish(into l: inout LevelData) {
        kit.finish(into: &l)
        l.pickups += pickups; l.enemies += enemies; l.objects += objects; l.platforms += platforms; l.checkpoints += checkpoints; l.path += path
    }
}
