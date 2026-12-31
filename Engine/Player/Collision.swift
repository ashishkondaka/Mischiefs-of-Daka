import Foundation
import simd

struct RayHit { var point: Vec3; var normal: Vec3; var distance: Float; var dynamicID: Int? }
struct ContactInfo {
    var grounded = false, groundNormal = Vec3.up, groundID: Int? = nil   // groundID = dynamic collider stood on
    var hitWall = false, wallNormal = Vec3.zero, hitCeiling = false
}

/// Triangle-soup world: static geometry in a uniform XZ grid + rigid moving meshes tested in local space.
final class CollisionWorld {
    private struct Dynamic { var id: Int; var grid: TriangleGrid; var transform: simd_float4x4; var inverse: simd_float4x4; var lo: Vec3; var hi: Vec3 }
    private var fixed: TriangleGrid
    private var dynamics: [Dynamic] = []
    private var slots: [Int: Int] = [:]
    /// World-space triangles near the current query. Reused, so queries do not allocate once warm.
    private var near = ContiguousArray<NearTriangle>()
    /// What the most recent `moveCapsule` call ended up standing on (footstep effects).
    private(set) var groundSurface: Surface = .matte

    private static let walkable = cos(Tuning.maxSlopeDegrees * .pi / 180)
    private static let slop: Float = 4e-4

    init(staticMesh: MeshData) { fixed = TriangleGrid(staticMesh) }

    // MARK: Dynamic colliders

    /// Add/replace a moving or removable collider. Pass nil mesh to remove. Transform must be rigid (rotation + translation).
    func setDynamic(id: Int, mesh: MeshData?, transform: simd_float4x4) {
        if let mesh, !mesh.isEmpty {
            let d = Dynamic(id: id, grid: TriangleGrid(mesh), transform: transform, inverse: transform.inverse, lo: .zero, hi: .zero)
            if let i = slots[id] { dynamics[i] = d } else { slots[id] = dynamics.count; dynamics.append(d) }
            moveDynamic(id: id, transform: transform)
        } else if let i = slots.removeValue(forKey: id) {
            dynamics.swapAt(i, dynamics.count - 1); dynamics.removeLast()
            if i < dynamics.count { slots[dynamics[i].id] = i }
        }
    }
    /// Cheap: only moves an existing dynamic collider.
    func moveDynamic(id: Int, transform: simd_float4x4) {
        guard let i = slots[id] else { return }
        let b = Self.bounds(dynamics[i].grid.lo, dynamics[i].grid.hi, through: transform)
        dynamics[i].transform = transform; dynamics[i].inverse = transform.inverse
        dynamics[i].lo = b.lo; dynamics[i].hi = b.hi
    }
    /// Current transform of a dynamic collider (to carry riders).
    func dynamicTransform(id: Int) -> simd_float4x4? { slots[id].map { dynamics[$0].transform } }

    private static func bounds(_ lo: Vec3, _ hi: Vec3, through t: simd_float4x4) -> (lo: Vec3, hi: Vec3) {
        let c = t.point((lo + hi) * 0.5), h = (hi - lo) * 0.5
        let e = simd_abs(t.columns.0.xyz) * h.x + simd_abs(t.columns.1.xyz) * h.y + simd_abs(t.columns.2.xyz) * h.z
        return (c - e, c + e)
    }

    // MARK: Queries

    /// Two-sided is NOT wanted: rays only hit front faces.
    func raycast(origin: Vec3, direction: Vec3, maxDistance: Float) -> RayHit? {
        let d = direction.unit
        guard d != .zero, maxDistance > 0 else { return nil }
        var best = maxDistance, normal = Vec3.zero, id: Int?
        if let h = fixed.raycast(origin, d, best) { best = h.t; normal = h.normal }
        for i in dynamics.indices where TriangleGrid.slab(origin, d, dynamics[i].lo, dynamics[i].hi, best) != nil {
            let inv = dynamics[i].inverse
            if let h = dynamics[i].grid.raycast(inv.point(origin), inv.direction(d), best) {
                best = h.t; normal = dynamics[i].transform.direction(h.normal); id = dynamics[i].id
            }
        }
        return normal == .zero ? nil : RayHit(point: origin + d * best, normal: normal, distance: best, dynamicID: id)
    }

    /// True when any surface, seen from either side, comes within `radius` of `center`.
    func sphereOverlaps(center: Vec3, radius: Float) -> Bool {
        gather(center - radius, center + radius)
        return near.contains { simd_length_squared(center - Self.closest(center, $0.a, $0.b, $0.c)) < radius * radius }
    }

    private func gather(_ lo: Vec3, _ hi: Vec3) {
        near.removeAll(keepingCapacity: true)
        fixed.gather(lo, hi) { near.append(NearTriangle($0.a, $0.b, $0.c, $0.n.xyz, slot: -1, surface: $0.n.w)) }
        for i in dynamics.indices where all(dynamics[i].lo .<= hi) && all(dynamics[i].hi .>= lo) {
            let t = dynamics[i].transform, box = Self.bounds(lo, hi, through: dynamics[i].inverse)
            dynamics[i].grid.gather(box.lo, box.hi) {
                near.append(NearTriangle(t.point($0.a), t.point($0.b), t.point($0.c), t.direction($0.n.xyz), slot: Int32(i), surface: $0.n.w))
            }
        }
    }

    // MARK: Character movement

    /// Move an upright capsule (feet = bottom point) by `delta` with sub-stepping (never tunnels), slide along walls, step up <= stepHeight,
    /// snap to ground when `snap` > 0 and it was grounded. Kills velocity into surfaces.
    func moveCapsule(feet: inout Vec3, radius: Float, height: Float, delta: Vec3, velocity: inout Vec3, stepHeight: Float, snap: Float) -> ContactInfo {
        var info = ContactInfo(), ground: Ground?
        let shape = Capsule(radius: radius, height: max(height, radius * 2))
        let steps = max(1, Int((delta.length / (radius * 0.5)).rounded(.up)))
        var d = delta / Float(steps)
        for i in 0..<steps {
            if i % 4 == 0 {                                                     // refresh the neighbourhood every couple of radii
                let reach = d * Float(min(4, steps - i)), pad = Vec3(radius * 2, max(stepHeight, snap) + 0.15, radius * 2)
                gather(simd_min(feet, feet + reach) - pad, simd_max(feet, feet + reach) + pad + Vec3(0, shape.height, 0))
            }
            if i == 0, snap > 0, velocity.y < 0.5, let g = drop(feet, radius, snap), g.walkable { ground = g; velocity.y = 0 }
            step(&feet, shape, &d, &velocity, stepHeight, snap, &ground, &info)
        }
        if let g = ground {
            info.grounded = true; info.groundNormal = g.normal
            info.groundID = g.slot >= 0 ? dynamics[Int(g.slot)].id : nil
            groundSurface = Surface(rawValue: Int(g.surface)) ?? .matte
        }
        return info
    }

    private struct Capsule { var radius: Float; var height: Float }
    private struct Ground { var distance: Float; var normal: Vec3; var slot: Int32; var surface: Float; var walkable: Bool }
    private struct Contact { var depth: Float; var normal: Vec3; var lift: Float; var slot: Int32; var surface: Float }

    private func step(_ feet: inout Vec3, _ shape: Capsule, _ d: inout Vec3, _ velocity: inout Vec3, _ stepHeight: Float, _ snap: Float,
                      _ ground: inout Ground?, _ info: inout ContactInfo) {
        let start = feet, wasGrounded = ground != nil
        if let g = ground { d.y = -(g.normal.x * d.x + g.normal.z * d.z) / g.normal.y }   // keep horizontal speed on slopes
        let wanted = d, arriving = velocity
        feet += d
        var wall = Vec3.zero, steepSupports = 0
        let residual = resolve(&feet, shape, &ground, &d, &velocity, &info, &wall, &steepSupports)
        if wall != .zero, stepHeight > 0, wasGrounded || velocity.y <= 0,
           let up = stepUp(from: start, shape, wanted, wall, wasGrounded ? stepHeight : min(stepHeight, 0.22)) {
            // The obstacle turned out to be a step: undo the wall response.
            feet = up.feet; ground = up.ground; info.hitWall = false
            d = wanted.flat; velocity = arriving.flat
            return
        }
        if residual > 0.01 { feet = start; d = Vec3(0, d.y, 0); velocity = Vec3(0, velocity.y, 0) }        // wedged: stay where it was valid
        if ground == nil, steepSupports > 1, wanted.y < -1e-3, start.y - feet.y < -wanted.y * 0.1 {
            // Held up by opposing steep faces (a V-shaped cleft): count it as footing so nobody gets stuck.
            ground = Ground(distance: 0, normal: .up, slot: -1, surface: 0, walkable: true); velocity.y = 0; d.y = 0
        }
        if ground != nil {
            if wasGrounded || snap > 0 {
                if let g = drop(feet, shape.radius, max(snap, 0.05)), g.walkable { feet.y -= g.distance; ground = g }
                else if wasGrounded { ground = nil; d.y = 0 }
            } else if let g = drop(feet, shape.radius, 0.05), g.walkable { feet.y -= max(g.distance, 0); ground = g }
        }
    }

    /// Deepest contact first: a face always wins over the shared edges of its neighbours, so seams between triangles never catch.
    private func resolve(_ feet: inout Vec3, _ shape: Capsule, _ ground: inout Ground?, _ d: inout Vec3, _ velocity: inout Vec3,
                         _ info: inout ContactInfo, _ wall: inout Vec3, _ steepSupports: inout Int) -> Float {
        var previous = Vec3.zero, previousPush: Float = 0
        for _ in 0..<10 {
            guard let c = deepest(feet, shape) else { return 0 }
            if c.normal.y >= Self.walkable {
                feet.y += c.lift
                if velocity.y <= 0.01 {
                    if ground == nil { ground = Ground(distance: 0, normal: c.normal, slot: c.slot, surface: c.surface, walkable: true) }
                    velocity.y = 0; d.y = max(d.y, 0)
                }
                continue
            }
            var n = c.normal, push = c.depth
            if c.normal.y < -0.7 { info.hitCeiling = true } else { info.hitWall = true; info.wallNormal = c.normal; wall = c.normal }
            if ground == nil, c.normal.y > 0.05, previous == .zero || simd_dot(c.normal, previous) < 0.95 { steepSupports += 1 }
            let side = c.normal.flat.length
            if ground != nil, side > 0.2 { n = c.normal.flat / side; push /= side }        // on foot, steep things act as vertical walls
            // Two planes: take the smallest move that clears both, so corners hold perfectly still.
            let facing = simd_dot(n, previous), slack = 1 - facing * facing, alone = push + previousPush * facing
            if previous == .zero || slack < 0.02 { feet += n * push }
            else if facing > 0, alone * facing >= previousPush { feet += n * alone - previous * previousPush; push = alone }
            else { push /= slack; feet += (n - previous * facing) * push }
            Self.clip(&velocity, n, previous); Self.clip(&d, n, previous)
            previous = n; previousPush = push
        }
        return deepest(feet, shape)?.depth ?? 0
    }

    private static func clip(_ v: inout Vec3, _ n: Vec3, _ other: Vec3) {
        let into = simd_dot(v, n)
        if into < 0 { v -= n * into }
        if simd_dot(v, other) < -1e-5, simd_dot(n, other) < 0.98 {                                                    // squeezed between two planes: only the crease is left
            let crease = simd_cross(n, other).unit
            v = crease * simd_dot(v, crease)
        }
    }

    private func stepUp(from start: Vec3, _ shape: Capsule, _ d: Vec3, _ wall: Vec3, _ height: Float) -> (feet: Vec3, ground: Ground)? {
        let toward = -wall.flat.unit
        guard simd_dot(d, toward) > 1e-5 else { return nil }
        var p = start + Vec3(0, height, 0)
        if let c = deepest(p, shape), c.depth > 0.01 { return nil }
        // Go far enough past the lip for the rounded foot to rest on it.
        p += d.flat + toward * (shape.radius * (1 - sqrt(1 - Self.walkable * Self.walkable)) + 0.012)
        if let c = deepest(p, shape), c.depth > 0.01 { return nil }
        guard let g = drop(p, shape.radius, height + 0.02, strict: true), g.walkable else { return nil }
        p.y -= g.distance
        guard p.y > start.y + 0.01, deepest(p, shape).map({ $0.depth < 0.01 }) ?? true else { return nil }
        return (p, g)
    }

    // MARK: Narrow phase

    private func deepest(_ feet: Vec3, _ shape: Capsule) -> Contact? {
        let r = shape.radius, low = feet + Vec3(0, r, 0), high = feet + Vec3(0, shape.height - r, 0)
        let lo = low - r, hi = high + r
        var best = Contact(depth: Self.slop, normal: .zero, lift: 0, slot: -1, surface: 0)
        near.withUnsafeBufferPointer { tris in
            for t in tris where all(t.lo .<= hi) && all(t.hi .>= lo) {
                let sLow = simd_dot(t.n, low - t.a), sHigh = simd_dot(t.n, high - t.a), sMin = min(sLow, sHigh)
                if sMin >= r - best.depth || max(sLow, sHigh) <= 0 { continue }
                let nearEnd = sLow <= sHigh ? low : high
                if sMin > 0, Self.inside(nearEnd - t.n * sMin, t) {
                    best = Contact(depth: r - sMin, normal: t.n, lift: (r - sMin) / max(t.n.y, 0.1), slot: t.slot, surface: t.surface)
                    continue
                }
                if sMin <= 0, Self.inside(low + (high - low) * (sLow / (sLow - sHigh)), t) { continue }   // passing through from behind
                var s = nearEnd, p = Self.closest(nearEnd, t.a, t.b, t.c), dd = simd_length_squared(s - p)
                for k in 0..<3 {
                    let (a, b) = t.edge(k)
                    let q = Self.closestOnSegments(low, high, a, b), l = simd_length_squared(q.0 - q.1)
                    if l < dd { (s, p) = q; dd = l }
                }
                let dist = sqrt(dd)
                guard r - dist > best.depth, dist > 1e-5, simd_dot(t.n, s - t.a) > 1e-5 else { continue }
                let side = simd_length_squared((s - p).flat)
                best = Contact(depth: r - dist, normal: (s - p) / dist, lift: sqrt(max(r * r - side, 0)) - (s.y - p.y), slot: t.slot, surface: t.surface)
            }
        }
        return best.normal == .zero ? nil : best
    }

    /// Exact downward cast of the capsule's lower sphere. Walkable when any floor is within `reach`; `strict` only accepts what is touched first.
    private func drop(_ feet: Vec3, _ r: Float, _ reach: Float, strict: Bool = false) -> Ground? {
        let c = feet + Vec3(0, r, 0)
        var first: Ground?, floor: Ground?
        near.withUnsafeBufferPointer { tris in
            for t in tris where t.n.y > 1e-3 && t.lo.x <= c.x + r && t.hi.x >= c.x - r && t.lo.z <= c.z + r && t.hi.z >= c.z - r
                && t.hi.y >= feet.y - reach && t.lo.y <= c.y {
                let s = simd_dot(t.n, c - t.a)
                if s <= 0 { continue }
                var fall = (s - r) / t.n.y, normal = t.n
                if !Self.inside(c - Vec3(0, fall, 0) - t.n * r, t) {
                    fall = .infinity
                    for k in 0..<3 {
                        let (a, b) = t.edge(k)
                        if let h = Self.fall(c, r, a, b), h.0 < fall { fall = h.0; normal = h.1 }
                    }
                }
                guard fall <= reach, fall > -0.2 else { continue }
                let g = Ground(distance: fall, normal: normal, slot: t.slot, surface: t.surface, walkable: normal.y >= Self.walkable)
                if fall < first?.distance ?? .infinity { first = g }
                if g.walkable, t.n.y >= Self.walkable, fall < floor?.distance ?? .infinity { floor = g }
            }
        }
        // With a floor in reach, a steep lip (stair edge, rock) is just something the foot rolls over: rest on it, keep the floor's normal.
        if let first, first.walkable || strict { return first }
        if var floor, let first { floor.distance = first.distance; return floor }
        return first
    }

    /// Distance a sphere can fall before touching segment ab, and the contact normal.
    private static func fall(_ c: Vec3, _ r: Float, _ a: Vec3, _ b: Vec3) -> (Float, Vec3)? {
        let e = b - a, w = c - a, ee = simd_length_squared(e)
        let wp = w - e * (simd_dot(w, e) / ee), up = Vec3.up - e * (e.y / ee), qa = simd_length_squared(up)
        if qa > 1e-6 {
            let qb = simd_dot(wp, up), disc = qb * qb - qa * (simd_length_squared(wp) - r * r)
            if disc < 0 { return nil }
            let t = (qb - sqrt(disc)) / qa, at = w - Vec3(0, t, 0), s = simd_dot(at, e) / ee
            if s >= 0, s <= 1 { return (t, (at - e * s) / r) }
        }
        let onA = fall(w, r), onB = fall(c - b, r)
        guard let onA, let onB else { return onA ?? onB }
        return onA.0 < onB.0 ? onA : onB
    }
    /// Same for a single point; `v` runs from the point to the sphere centre.
    private static func fall(_ v: Vec3, _ r: Float) -> (Float, Vec3)? {
        let k = r * r - v.x * v.x - v.z * v.z
        return k >= 0 ? (v.y - sqrt(k), Vec3(v.x, sqrt(k), v.z) / r) : nil
    }

    /// Is `p` (on the triangle's plane) inside its edges?
    private static func inside(_ p: Vec3, _ t: NearTriangle) -> Bool {
        simd_dot(simd_cross(t.b - t.a, p - t.a), t.n) >= 0 && simd_dot(simd_cross(t.c - t.b, p - t.b), t.n) >= 0 && simd_dot(simd_cross(t.a - t.c, p - t.c), t.n) >= 0
    }

    private static func closest(_ p: Vec3, _ a: Vec3, _ b: Vec3, _ c: Vec3) -> Vec3 {
        let ab = b - a, ac = c - a, ap = p - a, d1 = simd_dot(ab, ap), d2 = simd_dot(ac, ap)
        if d1 <= 0, d2 <= 0 { return a }
        let bp = p - b, d3 = simd_dot(ab, bp), d4 = simd_dot(ac, bp)
        if d3 >= 0, d4 <= d3 { return b }
        let vc = d1 * d4 - d3 * d2
        if vc <= 0, d1 >= 0, d3 <= 0 { return a + ab * (d1 / (d1 - d3)) }
        let cp = p - c, d5 = simd_dot(ab, cp), d6 = simd_dot(ac, cp)
        if d6 >= 0, d5 <= d6 { return c }
        let vb = d5 * d2 - d1 * d6
        if vb <= 0, d2 >= 0, d6 <= 0 { return a + ac * (d2 / (d2 - d6)) }
        let va = d3 * d6 - d5 * d4
        if va <= 0, d4 - d3 >= 0, d5 - d6 >= 0 { return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6))) }
        let k = 1 / (va + vb + vc)
        return a + ab * (vb * k) + ac * (vc * k)
    }

    /// Closest points between segments pq and ab.
    private static func closestOnSegments(_ p: Vec3, _ q: Vec3, _ a: Vec3, _ b: Vec3) -> (Vec3, Vec3) {
        let d1 = q - p, d2 = b - a, r = p - a, l1 = simd_length_squared(d1), l2 = simd_length_squared(d2), f = simd_dot(d2, r)
        if l1 < 1e-8 { return (p, a + d2 * clamp(f / l2, 0, 1)) }
        let c = simd_dot(d1, r), m = simd_dot(d1, d2), denom = l1 * l2 - m * m
        var s = denom > 1e-8 ? clamp((m * f - c * l2) / denom, 0, 1) : 0
        var t = (m * s + f) / l2
        if t < 0 { t = 0; s = clamp(-c / l1, 0, 1) } else if t > 1 { t = 1; s = clamp((m - c) / l1, 0, 1) }
        return (p + d1 * s, a + d2 * t)
    }
}

/// A triangle copied into world space for one query.
private struct NearTriangle {
    var a: Vec3, b: Vec3, c: Vec3, n: Vec3, lo: Vec3, hi: Vec3, slot: Int32, surface: Float
    init(_ a: Vec3, _ b: Vec3, _ c: Vec3, _ n: Vec3, slot: Int32, surface: Float) {
        self.a = a; self.b = b; self.c = c; self.n = n; self.slot = slot; self.surface = surface
        lo = simd_min(a, simd_min(b, c)); hi = simd_max(a, simd_max(b, c))
    }
    func edge(_ k: Int) -> (Vec3, Vec3) { k == 0 ? (a, b) : k == 1 ? (b, c) : (c, a) }
}

/// Static triangles bucketed by XZ cell (compressed rows, no per-cell arrays).
private struct TriangleGrid {
    struct Triangle { var a: Vec3, b: Vec3, c: Vec3, n: Vec4 }   // n.w = Surface raw value
    private(set) var lo = Vec3.zero, hi = Vec3.zero
    private var triangles = ContiguousArray<Triangle>()
    private var starts: ContiguousArray<Int32> = [0, 0], items = ContiguousArray<Int32>()
    private var stamps = ContiguousArray<UInt32>(), stamp: UInt32 = 0
    private var cell: Float = 1, size = SIMD2<Int32>(1, 1)

    init(_ mesh: MeshData) {
        triangles.reserveCapacity(mesh.indices.count / 3)
        var i = 0
        while i + 2 < mesh.indices.count {
            let va = mesh.vertices[Int(mesh.indices[i])], a = va.position.xyz
            let b = mesh.vertices[Int(mesh.indices[i + 1])].position.xyz, c = mesh.vertices[Int(mesh.indices[i + 2])].position.xyz
            i += 3
            let n = simd_cross(b - a, c - a), l = n.length
            guard l > 1e-7, l.isFinite else { continue }                      // slivers and lathe poles
            triangles.append(Triangle(a: a, b: b, c: c, n: Vec4(n / l, va.position.w)))
        }
        guard let f = triangles.first else { return }
        lo = f.a; hi = f.a
        for t in triangles { lo = simd_min(lo, simd_min(t.a, simd_min(t.b, t.c))); hi = simd_max(hi, simd_max(t.a, simd_max(t.b, t.c))) }
        stamps = ContiguousArray(repeating: 0, count: triangles.count)
        let span = hi - lo
        cell = triangles.count < 48 ? max(span.x, span.z, 0.5) + 0.01 : max(2, sqrt(max(span.x, 1) * max(span.z, 1) / 400_000), max(span.x, span.z) / 4096)
        if triangles.count >= 48, max(span.x, span.z) < 16 { cell = max(span.x, span.z) / 8 + 0.01 }
        size = SIMD2(Int32(span.x / cell) + 1, Int32(span.z / cell) + 1)

        // Counting sort of triangles into cells.
        let spans = triangles.map { cells(simd_min($0.a, simd_min($0.b, $0.c)), simd_max($0.a, simd_max($0.b, $0.c))) }
        let width = Int(size.x)
        func each(_ s: (lo: SIMD2<Int32>, hi: SIMD2<Int32>), _ body: (Int) -> Void) {
            for z in s.lo.y...s.hi.y { for x in s.lo.x...s.hi.x { body(Int(z) * width + Int(x)) } }
        }
        var next = ContiguousArray<Int32>(repeating: 0, count: width * Int(size.y) + 1)
        for s in spans { each(s) { next[$0 + 1] += 1 } }
        for k in 1..<next.count { next[k] += next[k - 1] }
        starts = next
        var filled = ContiguousArray<Int32>(repeating: 0, count: Int(next[next.count - 1]))
        for (i, s) in spans.enumerated() { each(s) { filled[Int(next[$0])] = Int32(i); next[$0] += 1 } }
        items = filled
    }

    private func cells(_ a: Vec3, _ b: Vec3) -> (lo: SIMD2<Int32>, hi: SIMD2<Int32>) {
        let top = SIMD2<Float>(Float(size.x - 1), Float(size.y - 1))
        let p = simd_clamp((a - lo).xz / cell, .zero, top), q = simd_clamp((b - lo).xz / cell, .zero, top)
        return (SIMD2(Int32(p.x), Int32(p.y)), SIMD2(Int32(q.x), Int32(q.y)))
    }

    /// Visits every triangle whose bounds touch the box exactly once.
    mutating func gather(_ a: Vec3, _ b: Vec3, _ body: (Triangle) -> Void) {
        guard !triangles.isEmpty, all(a .<= hi), all(b .>= lo) else { return }
        stamp &+= 1
        let r = cells(a, b)
        for z in r.lo.y...r.hi.y { for x in r.lo.x...r.hi.x {
            let k = Int(z) * Int(size.x) + Int(x)
            for j in Int(starts[k])..<Int(starts[k + 1]) {
                let i = Int(items[j])
                if stamps[i] == stamp { continue }
                stamps[i] = stamp
                let t = triangles[i]
                if all(simd_min(t.a, simd_min(t.b, t.c)) .<= b), all(simd_max(t.a, simd_max(t.b, t.c)) .>= a) { body(t) }
            }
        } }
    }

    /// Nearest front face along the ray, walking the grid cell by cell.
    func raycast(_ o: Vec3, _ d: Vec3, _ reach: Float) -> (t: Float, normal: Vec3)? {
        guard !triangles.isEmpty, let entry = Self.slab(o, d, lo, hi, reach) else { return nil }
        let p = (o + d * entry - lo).xz / cell, dir = d.xz
        var x = Int32(clamp(p.x, 0, Float(size.x - 1))), z = Int32(clamp(p.y, 0, Float(size.y - 1)))
        let sx: Int32 = dir.x > 0 ? 1 : -1, sz: Int32 = dir.y > 0 ? 1 : -1
        let dx = abs(dir.x) > 1e-8 ? cell / abs(dir.x) : .infinity, dz = abs(dir.y) > 1e-8 ? cell / abs(dir.y) : .infinity
        var tx = dx.isFinite ? (lo.x + Float(x + (sx > 0 ? 1 : 0)) * cell - o.x) / dir.x : .infinity
        var tz = dz.isFinite ? (lo.z + Float(z + (sz > 0 ? 1 : 0)) * cell - o.z) / dir.y : .infinity
        var best = reach, normal = Vec3.zero
        while x >= 0, z >= 0, x < size.x, z < size.y {
            let k = Int(z) * Int(size.x) + Int(x)
            for j in Int(starts[k])..<Int(starts[k + 1]) {
                let t = triangles[Int(items[j])], facing = simd_dot(d, t.n.xyz)
                if facing >= -1e-7 { continue }
                let dist = simd_dot(t.a - o, t.n.xyz) / facing
                if dist < 0 || dist >= best { continue }
                let q = o + d * dist, n = t.n.xyz
                // A hair of tolerance so rays cannot slip through shared edges.
                if simd_dot(simd_cross(t.b - t.a, q - t.a), n) >= -1e-5, simd_dot(simd_cross(t.c - t.b, q - t.b), n) >= -1e-5,
                   simd_dot(simd_cross(t.a - t.c, q - t.c), n) >= -1e-5 { best = dist; normal = n }
            }
            if min(tx, tz) > best { break }
            if tx < tz { x += sx; tx += dx } else { z += sz; tz += dz }
        }
        return normal == .zero ? nil : (best, normal)
    }

    /// Entry distance of a ray into a (slightly fattened) box, nil on a miss.
    static func slab(_ o: Vec3, _ d: Vec3, _ lo: Vec3, _ hi: Vec3, _ reach: Float) -> Float? {
        var t0: Float = 0, t1 = reach
        for k in 0..<3 {
            if abs(d[k]) < 1e-8 { if o[k] < lo[k] - 1e-3 || o[k] > hi[k] + 1e-3 { return nil }; continue }
            let a = (lo[k] - 1e-3 - o[k]) / d[k], b = (hi[k] + 1e-3 - o[k]) / d[k]
            t0 = max(t0, min(a, b)); t1 = min(t1, max(a, b))
        }
        return t0 <= t1 ? t0 : nil
    }
}
