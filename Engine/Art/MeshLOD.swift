import Foundation
import simd

/// Cheaper versions of a mesh for distant views, made while loading. Smooth parts lose triangles by quadric edge collapse onto existing
/// corners (so paint, surface kinds and normals stay exact); loose leaves are thinned out while the remaining ones grow to keep the crown full.
nonisolated enum MeshLOD {
    /// `ratio`: wanted share of the triangles. `error`: how far the shape may drift, as a share of the mesh size. `leaves`: share of loose leaves kept.
    struct Step { var ratio: Float, error: Double, leaves: Float }
    struct Level: Sendable { var mesh: MeshData; var error: Float }              // error in metres, for choosing the switch distance

    static let props = [Step(ratio: 0.42, error: 0.012, leaves: 0.45), Step(ratio: 0.14, error: 0.035, leaves: 0.17), Step(ratio: 0.04, error: 0.09, leaves: 0.05)]
    static let terrain = [Step(ratio: 0.55, error: 0.0006, leaves: 0.5), Step(ratio: 0.28, error: 0.0018, leaves: 0.18), Step(ratio: 0.12, error: 0.006, leaves: 0.05)]

    static let crowns = [Step(ratio: 0.32, error: 0.15, leaves: 0.28), Step(ratio: 0.2, error: 0.2, leaves: 0.17)]            // from the last level of `props`, for the far distance

    /// Levels for every mesh, on all cores. `lockEdges` keeps open borders exactly in place, so neighbouring terrain pieces never part.
    static func build(_ meshes: [MeshData], steps: [Step], lockEdges: Bool) -> [[Level]] {
        var out = [[Level]](repeating: [], count: meshes.count)
        out.withUnsafeMutableBufferPointer { p in
            nonisolated(unsafe) let slots = p
            DispatchQueue.concurrentPerform(iterations: meshes.count) { slots[$0] = levels(meshes[$0], steps, lockEdges) }
        }
        return out
    }

    /// Stretches of ground as one mesh for the far distance: the seams between them melt away.
    /// Nothing strays by a whole pixel, seen from where it is first used: not the outline either, so no gap opens towards the next one. Nil when little is saved.
    static func plain(_ ground: [MeshData]) -> PackedMesh? {
        var m = MeshData()
        for g in ground {
            let base = UInt32(m.vertices.count); m.vertices += g.vertices
            for t in stride(from: 0, to: g.indices.count - 2, by: 3) where !PackedMesh.blended.contains(Int(g.vertices[Int(g.indices[t])].position.w)) { for k in 0..<3 { m.indices.append(base + g.indices[t + k]) } }
        }
        let b = m.bounds, size = simd_length(b.max - b.min); guard m.indices.count >= 3 * 400, size > 1 else { return nil }
        return build([m], steps: [Step(ratio: 0.25, error: Double(0.26 / size), leaves: 1)], lockEdges: false)[0].last.map { PackedMesh($0.mesh) }
    }

    private static func surface(_ m: MeshData) -> Float {
        var sum: Float = 0
        for t in stride(from: 0, to: m.indices.count - 2, by: 3) { let a = m.vertices[Int(m.indices[t])].position.xyz; sum += simd_length(simd_cross(m.vertices[Int(m.indices[t + 1])].position.xyz - a, m.vertices[Int(m.indices[t + 2])].position.xyz - a)) }
        return sum
    }
    static func levels(_ m: MeshData, _ steps: [Step], _ lockEdges: Bool) -> [Level] {
        guard m.indices.count >= 3 * 48 else { return [] }
        var s = Simplifier(m, lockEdges: lockEdges), out: [Level] = [], last = m.indices.count / 3
        let whole = max(surface(m), 1e-6), plant = m.indices.reduce(0) { $0 + (Surface(rawValue: Int(m.vertices[Int($1)].position.w)) == .foliage ? 1 : 0) } > m.indices.count / 12
        for step in steps {
            s.reduce(to: max(Int(Float(s.originalSolid) * step.ratio), 36), error: step.error)      // below that, round things turn spiky for no gain
            var r = s.export(leaves: step.leaves); let count = r.mesh.indices.count / 3
            if !lockEdges, !plant, count <= 120 { let kept = surface(r.mesh) / whole; if kept < 0.7 { r.error *= min(0.7 / max(kept, 0.1) * 1.2, 2.5) } }      // thin poles and rails are falling flat: later
            guard count >= 8 else { break }
            if Float(count) < 0.78 * Float(last) { out.append(r); last = count }
        }
        return out
    }
}

/// Symmetric 4 x 4 error form; `w` is the area it was gathered from, so value / w is a mean squared distance.
nonisolated private struct Quadric {
    var d = SIMD4<Double>.zero, o = SIMD4<Double>.zero, b = SIMD4<Double>.zero          // (xx yy zz w), (xy xz yz c), (x y z -)
    init() {}
    init(normal n: SIMD3<Double>, through p: SIMD3<Double>, weight w: Double) {
        let k = -simd_dot(n, p)
        d = SIMD4(n.x * n.x, n.y * n.y, n.z * n.z, 1) * w; o = SIMD4(n.x * n.y, n.x * n.z, n.y * n.z, k * k) * w; b = SIMD4(n.x * k, n.y * k, n.z * k, 0) * w
    }
    static func += (a: inout Quadric, q: Quadric) { a.d += q.d; a.o += q.o; a.b += q.b }
    func error(at p: SIMD3<Double>, with q: Quadric) -> Double {
        let d = d + q.d, o = o + q.o, b = b + q.b, x = p * p
        let e = d.x * x.x + d.y * x.y + d.z * x.z + 2 * (o.x * p.x * p.y + o.y * p.x * p.z + o.z * p.y * p.z + b.x * p.x + b.y * p.y + b.z * p.z) + o.w
        return abs(e) / max(d.w, 1e-20)
    }
}

nonisolated private struct Simplifier {
    private let vertices: [Vertex]
    private let size: Double
    private var points: [SIMD3<Double>] = [], quadrics: [Quadric], paint: [SIMD3<Float>]     // per welded corner
    private var pointOf: [Int32]                                                             // vertex -> welded corner
    private var corners: [Int32] = []                                                        // live solid triangles, vertex ids
    private var leaves: [Range<Int>] = [], leafCorners: [Int32] = []                         // loose cards
    private let lockEdges: Bool
    private(set) var worst = 0.0
    let originalSolid: Int

    init(_ m: MeshData, lockEdges: Bool) {
        vertices = m.vertices; self.lockEdges = lockEdges
        var lo = SIMD3<Float>(repeating: .infinity), hi = -lo
        for v in m.vertices { let p = SIMD3(v.position.x, v.position.y, v.position.z); lo = simd_min(lo, p); hi = simd_max(hi, p) }
        let center = (lo + hi) * 0.5, extent = max(simd_length(hi - lo), 1e-3); size = Double(extent)

        // Weld by position (open addressing on a 0.1 mm grid).
        var bits = 4; while 1 << bits < m.vertices.count * 2 { bits += 1 }
        var table = [Int32](repeating: -1, count: 1 << bits), cells: [SIMD3<Int32>] = []
        pointOf = [Int32](repeating: 0, count: m.vertices.count); paint = []
        for (i, v) in m.vertices.enumerated() {
            let p = SIMD3(v.position.x, v.position.y, v.position.z), c = SIMD3<Int32>(simd_clamp(p * 10_000, SIMD3(repeating: -2e9), SIMD3(repeating: 2e9)).rounded(.toNearestOrEven))
            var h = Int(truncatingIfNeeded: (UInt64(UInt32(bitPattern: c.x)) &* 0x9E3779B97F4A7C15 ^ UInt64(UInt32(bitPattern: c.y)) &* 0xC2B2AE3D27D4EB4F ^ UInt64(UInt32(bitPattern: c.z)) &* 0x165667B19E3779F9) >> 24) & (table.count - 1)
            while table[h] >= 0, cells[Int(table[h])] != c { h = (h + 1) & (table.count - 1) }
            if table[h] < 0 { table[h] = Int32(cells.count); cells.append(c); points.append(SIMD3<Double>((p - center) / extent)); paint.append(SIMD3(v.color.x, v.color.y, v.color.z).squareRoot()) }
            pointOf[i] = table[h]
        }
        quadrics = Array(repeating: Quadric(), count: points.count)

        // Split loose leaves (up to six triangles on their own, and many of them) from the solid rest.
        var parent = Array(0..<Int32(points.count))
        func root(_ i: Int32) -> Int32 { var r = i; while parent[Int(r)] != r { parent[Int(r)] = parent[Int(parent[Int(r)])]; r = parent[Int(r)] }; return r }
        var good: [Int32] = []; good.reserveCapacity(m.indices.count)
        for t in stride(from: 0, to: m.indices.count - 2, by: 3) {
            let a = Int(m.indices[t]), b = Int(m.indices[t + 1]), c = Int(m.indices[t + 2])
            guard a < pointOf.count, b < pointOf.count, c < pointOf.count, pointOf[a] != pointOf[b], pointOf[b] != pointOf[c], pointOf[a] != pointOf[c] else { continue }
            good.append(Int32(a)); good.append(Int32(b)); good.append(Int32(c))
            let r = root(pointOf[a]); parent[Int(root(pointOf[b]))] = r; parent[Int(root(pointOf[c]))] = r
        }
        var sizes = [Int32](repeating: 0, count: points.count)
        for t in stride(from: 0, to: good.count, by: 3) { sizes[Int(root(pointOf[Int(good[t])]))] += 1 }
        var cards: [(root: Int32, first: Int)] = []
        let leafy = lockEdges || sizes.reduce(0) { $0 + ($1 > 0 && $1 <= 6 ? 1 : 0) } >= 24, foliage = Float(Surface.foliage.rawValue), glazed = Float(Surface.pane.rawValue)      // on terrain only grass that hangs over the edge is loose
        for t in stride(from: 0, to: good.count, by: 3) {
            let r = root(pointOf[Int(good[t])])
            if leafy, sizes[Int(r)] <= 6, m.vertices[Int(good[t])].position.w != glazed, !lockEdges || m.vertices[Int(good[t])].position.w == foliage { cards.append((r, t)) } else { corners.append(contentsOf: good[t..<t + 3]) }
        }
        cards.sort { ($0.root, $0.first) < ($1.root, $1.first) }
        for (i, c) in cards.enumerated() {
            if i == 0 || cards[i - 1].root != c.root { leaves.append(leafCorners.count..<leafCorners.count) }
            leafCorners.append(contentsOf: good[c.first..<c.first + 3]); leaves[leaves.count - 1] = leaves[leaves.count - 1].lowerBound..<leafCorners.count
        }
        originalSolid = corners.count / 3

        for t in stride(from: 0, to: corners.count, by: 3) {
            let i = SIMD3(Int(pointOf[Int(corners[t])]), Int(pointOf[Int(corners[t + 1])]), Int(pointOf[Int(corners[t + 2])])), p = points[i.x]
            let n = simd_cross(points[i.y] - p, points[i.z] - p), l = simd_length(n); guard l > 0 else { continue }
            let q = Quadric(normal: n / l, through: p, weight: l * 0.5)
            quadrics[i.x] += q; quadrics[i.y] += q; quadrics[i.z] += q
        }
        // Open borders get walls that hold the outline.
        let fans = Fans(corners, pointOf, points.count)
        for t in stride(from: 0, to: corners.count, by: 3) {
            for k in 0..<3 {
                let a = Int(pointOf[Int(corners[t + k])]), b = Int(pointOf[Int(corners[t + (k + 1) % 3])]), c = Int(pointOf[Int(corners[t + (k + 2) % 3])])
                guard fans.isOpen(a, b, corners, pointOf) else { continue }
                let e = points[b] - points[a], n = simd_cross(simd_cross(e, points[c] - points[a]), e), l = simd_length(n); guard l > 0 else { continue }
                let q = Quadric(normal: n / l, through: points[a], weight: simd_length_squared(e) * 2); quadrics[a] += q; quadrics[b] += q
            }
        }
    }

    /// Which triangle corners meet at each welded corner.
    private struct Fans {
        var start: [Int32], items: [Int32]
        init(_ corners: [Int32], _ pointOf: [Int32], _ count: Int) {
            start = [Int32](repeating: 0, count: count + 1); items = [Int32](repeating: 0, count: corners.count)
            for c in corners { start[Int(pointOf[Int(c)]) + 1] += 1 }
            for i in 0..<count { start[i + 1] += start[i] }
            var fill = start
            for (k, c) in corners.enumerated() { let p = Int(pointOf[Int(c)]); items[Int(fill[p])] = Int32(k); fill[p] += 1 }
        }
        @inline(__always) func around(_ p: Int) -> ArraySlice<Int32> { items[Int(start[p])..<Int(start[p + 1])] }
        /// True when the surface ends at this edge. A sheet modelled with a front and a back face counts as one surface.
        func isOpen(_ a: Int, _ b: Int, _ corners: [Int32], _ pointOf: [Int32]) -> Bool {
            var third = -1
            for k in around(a) {
                let t = Int(k) / 3 * 3, x = Int(pointOf[Int(corners[t])]), y = Int(pointOf[Int(corners[t + 1])]), z = Int(pointOf[Int(corners[t + 2])])
                guard x == b || y == b || z == b else { continue }
                let c = x &+ y &+ z &- a &- b
                if third >= 0, third != c { return false }
                third = c
            }
            return true
        }
    }
    private struct Collapse { var cost: Float, from: Int32, to: Int32 }

    mutating func reduce(to target: Int, error limit: Double) {
        let ceiling = limit * limit
        while corners.count / 3 > target {
            let fans = Fans(corners, pointOf, points.count)
            var kinds = [UInt16](repeating: 0, count: points.count), border = [Bool](repeating: false, count: points.count), list: [Collapse] = []
            for c in corners { kinds[Int(pointOf[Int(c)])] |= 1 << UInt16(min(max(vertices[Int(c)].position.w, 0), 15)) }
            var open = Set<UInt64>()
            for t in stride(from: 0, to: corners.count, by: 3) {
                for k in 0..<3 {
                    let a = pointOf[Int(corners[t + k])], b = pointOf[Int(corners[t + (k + 1) % 3])]
                    if fans.isOpen(Int(a), Int(b), corners, pointOf) { border[Int(a)] = true; border[Int(b)] = true; open.insert(UInt64(min(a, b)) << 32 | UInt64(max(a, b))) }
                }
            }
            func cost(_ u: Int, _ v: Int, _ isOpen: Bool) -> Double {
                guard kinds[u] & ~kinds[v] == 0, !border[u] || (isOpen && !lockEdges) else { return .infinity }
                return drift(u, v)
            }
            list.reserveCapacity(corners.count / 2)
            for t in stride(from: 0, to: corners.count, by: 3) {
                for k in 0..<3 {
                    let a = pointOf[Int(corners[t + k])], b = pointOf[Int(corners[t + (k + 1) % 3])], isOpen = border[Int(a)] && border[Int(b)] && open.contains(UInt64(min(a, b)) << 32 | UInt64(max(a, b)))
                    guard a < b || isOpen else { continue }
                    let ab = cost(Int(a), Int(b), isOpen), ba = cost(Int(b), Int(a), isOpen), best = min(ab, ba)
                    if best <= ceiling { list.append(ab <= ba ? Collapse(cost: Float(ab), from: a, to: b) : Collapse(cost: Float(ba), from: b, to: a)) }
                }
            }
            list.sort { $0.cost < $1.cost }
            let removals = corners.count / 3 - target, goal = list.isEmpty ? 0 : list[min(removals / 2, list.count - 1)].cost * 1.5 + 1e-12
            var moved = [Int32](repeating: -1, count: points.count), touched = [Bool](repeating: false, count: points.count), gone = 0
            for c in list {
                if c.cost > goal || gone >= removals { break }
                let u = Int(c.from), v = Int(c.to)
                if touched[u] || touched[v] || flips(u, v, fans, moved) { continue }
                for k in fans.around(u) {
                    let t = Int(k) / 3 * 3
                    if (0..<3).contains(where: { Int(pointOf[Int(corners[t + $0])]) == v }) { gone += 1 }
                }
                worst = max(worst, drift(u, v))
                quadrics[v] += quadrics[u]; moved[u] = c.to; touched[u] = true; touched[v] = true
            }
            if gone == 0 { break }
            // Re-point corners at the matching corner vertex of the surviving point, then drop collapsed triangles.
            var next: [Int32] = []; next.reserveCapacity(corners.count)
            for t in stride(from: 0, to: corners.count, by: 3) {
                var q = SIMD3(corners[t], corners[t + 1], corners[t + 2])
                for k in 0..<3 { let v = moved[Int(pointOf[Int(q[k])])]; if v >= 0 { q[k] = match(q[k], at: Int(v), fans) } }
                let a = pointOf[Int(q.x)], b = pointOf[Int(q.y)], c = pointOf[Int(q.z)]
                if a != b, b != c, a != c { next.append(q.x); next.append(q.y); next.append(q.z) }
            }
            corners = next
        }
    }
    /// Squared change from moving `u` onto `v`: how far the surface shifts, and how far painted detail smears.
    private func drift(_ u: Int, _ v: Int) -> Double {
        quadrics[u].error(at: points[v], with: quadrics[v]) + Double(simd_length_squared(paint[u] - paint[v])) * simd_length_squared(points[u] - points[v]) * 0.25
    }
    /// Would moving `u` onto `v` turn a triangle over?
    private func flips(_ u: Int, _ v: Int, _ fans: Fans, _ moved: [Int32]) -> Bool {
        for k in fans.around(u) {
            let t = Int(k) / 3 * 3, j = Int(k) - t; var a = Int(pointOf[Int(corners[t + (j + 1) % 3])]), b = Int(pointOf[Int(corners[t + (j + 2) % 3])])
            if moved[a] >= 0 { a = Int(moved[a]) }; if moved[b] >= 0 { b = Int(moved[b]) }
            if a == v || b == v || a == b { continue }
            let e = points[b] - points[a], old = simd_cross(e, points[u] - points[a]), new = simd_cross(e, points[v] - points[a])
            if simd_dot(old, new) <= 0.25 * simd_length(old) * simd_length(new) { return true }
        }
        return false
    }
    /// The vertex at `point` most like `i`: same surface kind, closest normal and paint.
    private func match(_ i: Int32, at point: Int, _ fans: Fans) -> Int32 {
        let me = vertices[Int(i)], kind = Int(me.position.w); var best = Int32(-1), score = -Float.infinity
        for k in fans.around(point) {
            let c = corners[Int(k)], o = vertices[Int(c)]; if c == best { continue }
            let n = me.normal * o.normal, d = me.color - o.color
            let s = n.x + n.y + n.z - simd_length(d) - (Int(o.position.w) == kind ? 0 : 10)
            if s > score { score = s; best = c }
        }
        return best >= 0 ? best : i
    }

    func export(leaves share: Float) -> MeshLOD.Level {
        var m = MeshData.empty, slot = [Int32](repeating: -1, count: vertices.count)
        m.indices.reserveCapacity(corners.count)
        for c in corners {
            if slot[Int(c)] < 0 { slot[Int(c)] = Int32(m.vertices.count); m.vertices.append(vertices[Int(c)]) }
            m.indices.append(UInt32(slot[Int(c)]))
        }
        // Golden-ratio picking keeps an even spread, and every coarser level is a subset of the finer one.
        let grow = min((0.92 / share).squareRoot(), 3.3); var reach: Float = 0
        for (i, r) in leaves.enumerated() where share >= 1 || (Float(i) * 0.618034).truncatingRemainder(dividingBy: 1) < share {
            var center = SIMD4<Float>.zero; for c in leafCorners[r] { center += vertices[Int(c)].position }
            center /= Float(r.count); let first = m.vertices.count
            for c in leafCorners[r] {
                var v = vertices[Int(c)]; let kind = v.position.w
                if share < 1 { v.position = center + (v.position - center) * grow; v.position.w = kind }
                if let k = m.vertices[first...].firstIndex(where: { $0.position == v.position && $0.normal == v.normal && $0.color == v.color }) { m.indices.append(UInt32(k)); continue }
                m.indices.append(UInt32(m.vertices.count)); m.vertices.append(v)
                if i < 64 { reach = max(reach, simd_length((v.position - center) * SIMD4(1, 1, 1, 0))) }
            }
        }
        // Missing leaves are noise rather than drift, and a leafy crown hides what happens under it. Petals and splinters of ice are looked at one by one.
        let drift = Float(worst.squareRoot() * size), foliage = leafCorners.first.map { Int(vertices[Int($0)].position.w) == Surface.foliage.rawValue } ?? false
        return MeshLOD.Level(mesh: m, error: leaves.isEmpty || lockEdges ? drift : foliage ? max(drift * 0.40, reach * 0.06) : max(drift, reach * 0.12))
    }
}
nonisolated private extension MeshData { static var empty: MeshData { MeshData() } }
