import Foundation
import simd

/// Everything the renderer computes before it can show the world. Holds no GPU objects, so it can be made on any thread.
nonisolated struct PreparedWorld: Sendable {
    var geometry: PreparedGeometry, light: LightGrid
    init(meshes: [MeshID: MeshData], ground: [MeshData], props: [PropInstance]) {
        enum Half: Sendable { case none, geometry(PreparedGeometry), light(LightGrid) }
        let halves = Cores.map(2, Half.none) { $0 == 0 ? .geometry(PreparedGeometry(meshes: meshes, ground: ground, props: props)) : .light(LightGrid(meshes: meshes, ground: ground, props: props)) }
        guard case .geometry(let g) = halves[0], case .light(let l) = halves[1] else { preconditionFailure("both halves are made above") }
        geometry = g; light = l
    }
    /// The same without holding up the caller.
    @concurrent static func make(meshes: [MeshID: MeshData], ground: [MeshData], props: [PropInstance]) async -> PreparedWorld { PreparedWorld(meshes: meshes, ground: ground, props: props) }
}

/// The slow part of loading, free of the main actor: levels of detail, packing, and the choice of what stays in memory and what comes and goes.
nonisolated struct PreparedGeometry: Sendable {
    struct Loose: Sendable { var mesh: PackedMesh, owner: Piece.Owner, level, slice, head: Int }
    private(set) var slices: [MeshSlice] = [], slots: [MeshID: Int] = [:], ground: [Int] = [], shared = GeometryWriter(), pieces: [Loose] = []
    private(set) var props: [PropInstance] = [], horizon = Horizon(), rays = RayShapes()        // scenery grouped by mesh, so each group is one instanced draw

    /// Pieces smaller than this are not worth moving about.
    private static let smallest = 24_576
    private struct Ready { var packed = PackedMesh(MeshData()), slice = MeshSlice(), error: Float = 0 }
    /// One mesh with all its levels, packed where they are made, so that the loose ones never pile up. Only the plainest stays loose: the far distance simplifies it further.
    private struct Row {
        var facts = MeshFacts(), levels: [Ready] = [], plainest = MeshData()
        init() {}
        init(_ m: MeshData, _ facts: MeshFacts, _ steps: [MeshLOD.Step], lockEdges: Bool) {
            let coarse = MeshLOD.levels(m, steps, lockEdges); self.facts = facts; plainest = coarse.last?.mesh ?? m
            levels = ([MeshLOD.Level(mesh: m, error: 0)] + coarse).map { let p = PackedMesh($0.mesh); return Ready(packed: p, slice: MeshSlice($0.mesh, p, facts), error: $0.error) }
        }
    }

    init(meshes: [MeshID: MeshData], ground chunks: [MeshData], props scenery: [PropInstance]) {
        let library = meshes.sorted { $0.key.rawValue < $1.key.rawValue }.filter { !$0.value.isEmpty }, shapes = library.map(\.value)
        // Scenery and ground side by side; each spreads over the cores again.
        let halves = Cores.map(2, [Row]()) { side in
            if side == 0 { return Cores.map(shapes.count, Row()) { Row(shapes[$0], MeshFacts(shapes[$0]), MeshLOD.props, lockEdges: false) } }
            let blended = Self.blend(chunks).filter { !$0.isEmpty }.flatMap { Self.split($0) }.map { (Self.place($0), $0) }.sorted { $0.0 < $1.0 }.map(\.1)
            return Cores.map(blended.count, Row()) { Row(blended[$0], MeshFacts(), MeshLOD.terrain, lockEdges: true) }
        }
        let rows = halves[0] + halves[1], ready = rows.flatMap(\.levels)

        var stays: [(slice: Int, packed: Int, level: Int, ground: Bool)] = [], next = 0
        for (n, r) in rows.enumerated() {
            let head = slices.count, isGround = n >= library.count
            if isGround { ground.append(head) } else { slots[library[n].key] = head }
            for k in r.levels.indices {
                let x = ready[next], slot = slices.count; slices.append(x.slice); slices[head].chain.link(slot, k, error: x.error)
                if k < min(2, r.levels.count - 1), x.packed.bytes >= Self.smallest, x.packed.vertices.count < 65_536 {
                    pieces.append(Loose(mesh: x.packed, owner: isGround ? .ground(ground.count - 1) : .mesh(library[n].key), level: k, slice: slot, head: head)); slices[head].chain.finest = k + 1
                } else { stays.append((slot, next, k, isGround)) }
                next += 1
            }
            if r.facts.cloud { slices[head].chain.softness = 4.5 } else if r.facts.leafy { slices[head].chain.softness = slices[head].bounds.radius > 2 ? 1.4 : 0.85 } else if isGround { slices[head].chain.softness = 1.3 }
        }
        for s in stays where !s.ground {
            let p = ready[s.packed].packed; slices[s.slice].store = 0; slices[s.slice].baseVertex = shared.add(vertices: p.vertices)
            slices[s.slice].solid = shared.add(indices: p.indices[..<p.solid]); slices[s.slice].water = shared.add(indices: p.indices[p.solid...])
        }
        // Terrain is laid out level by level, so neighbours in the list merge into one draw.
        let bases = stays.map { $0.ground ? shared.add(vertices: ready[$0.packed].packed.vertices) : 0 }
        for water in [false, true] { for k in 0..<4 { for (s, base) in zip(stays, bases) where s.ground && s.level == k {
            let p = ready[s.packed].packed, range = shared.add(indices: water ? p.indices[p.solid...] : p.indices[..<p.solid], base: base); slices[s.slice].store = 0
            if water { slices[s.slice].water = range } else { slices[s.slice].solid = range }
        } } }
        // Rays make do with plain shapes: the simplest that strays less than a few centimetres, or a hand's breadth in a crown of leaves.
        if RayTracer.isWanted {
            var start = 0; rays = RayShapes(rows.enumerated().map { n, r in
                defer { start += r.levels.count }; let limit: Float = n >= library.count ? 0.06 : (r.facts.leafy ? 0.14 : 0.035), k = r.levels.lastIndex { $0.error <= limit } ?? 0
                return (n >= library.count ? ground[n - library.count] : slots[library[n].key] ?? -1, ready[start + k].packed)
            })
        }
        func order(_ p: PropInstance) -> Int { p.mesh.rawValue * 2 + (simd_determinant(p.transform) < 0 ? 1 : 0) }
        props = scenery.filter { slots[$0.mesh] != nil }.map { (order($0), $0) }.sorted { $0.0 < $1.0 }.map(\.1)
        // Crowns and bushes get two plainer versions still, with fewer and larger leaves, that only the distant tiles use.
        let leafy = rows.indices.filter { rows[$0].facts.leafy && $0 < library.count }, plain = MeshLOD.build(leafy.map { rows[$0].plainest }, steps: MeshLOD.crowns, lockEdges: false)
        var crowns: [Int: [PackedMesh]] = [:]; for (k, n) in leafy.enumerated() where !plain[k].isEmpty { crowns[slots[library[n].key] ?? -1] = plain[k].map { PackedMesh($0.mesh) } }
        let distant = crowns, all = slices
        horizon = Horizon(ground: ground, props: props, slots: slots, slices: all, shared: &shared, plain: { MeshLOD.plain($0.map { rows[library.count + $0].plainest }) }) { head, level, version in
            if version > 0, level == all[head].chain.last, let c = distant[head] { return c[min(version, c.count) - 1] }
            return ready[all[head].chain.slice(level)].packed
        }
    }

    /// Where a stretch of ground lies along a line that winds through the whole world without leaps, so that neighbours in memory are mostly neighbours in view.
    private static func place(_ m: MeshData) -> UInt64 {
        let b = m.bounds, c = (b.min + b.max) * 0.5; var x = UInt32(clamp(c.x / 12 + 512, 0, 1023)), y = UInt32(clamp(c.z / 12 + 512, 0, 1023)), d: UInt64 = 0, s: UInt32 = 512
        while s > 0 {
            let rx: UInt32 = x & s > 0 ? 1 : 0, ry: UInt32 = y & s > 0 ? 1 : 0; d += UInt64(s) * UInt64(s) * UInt64((3 * rx) ^ ry)
            if ry == 0 { if rx == 1 { x = 1023 - x; y = 1023 - y }; swap(&x, &y) }
            s /= 2
        }
        return d
    }

    /// Dense stretches of ground are cut into parts, so that only the one underfoot needs full detail. Cuts run between triangles and their edges stay locked: no gaps.
    private static func split(_ m: MeshData) -> [MeshData] {
        let b = m.bounds, size = b.max - b.min, axis = size.x > size.z ? 0 : 2
        guard m.indices.count > 3 * 9_000, size[axis] > 14 else { return [m] }
        let count = m.indices.count / 3
        func middle(_ t: Int) -> Float { (m.vertices[Int(m.indices[3 * t])].position[axis] + m.vertices[Int(m.indices[3 * t + 1])].position[axis] + m.vertices[Int(m.indices[3 * t + 2])].position[axis]) / 3 }
        let at = (b.min[axis] + b.max[axis]) * 0.5
        var halves = [MeshData(), MeshData()], maps = [[UInt32]](repeating: Array(repeating: .max, count: m.vertices.count), count: 2)
        for t in 0..<count { let h = middle(t) < at ? 0 : 1
            for k in 0..<3 { let i = Int(m.indices[3 * t + k])
                if maps[h][i] == .max { maps[h][i] = UInt32(halves[h].vertices.count); halves[h].vertices.append(m.vertices[i]) }
                halves[h].indices.append(maps[h][i]) }
        }
        return halves.filter { !$0.isEmpty }.flatMap { split($0) }
    }
    /// Turf, rock and bare ground usually arrive as separate triangles. Every shared corner learns the mix around it, stored in the
    /// fraction of position.w as (rock + 21 * bare) / 1000 with weights in twentieths, so the shader can draw soft ragged borders.
    private static func blend(_ meshes: [MeshData]) -> [MeshData] {
        struct Point: Hashable { var x, y, z: Int32 }
        func point(_ v: Vertex) -> Point {
            let q = simd_clamp(v.position.xyz * 200, Vec3(repeating: -1e9), Vec3(repeating: 1e9)).rounded(.toNearestOrEven); return Point(x: Int32(q.x), y: Int32(q.y), z: Int32(q.z))
        }
        func kind(_ v: Vertex) -> Int? { switch Surface(rawValue: Int(v.position.w)) { case .grass: 0; case .stone: 1; case .matte: 2; default: nil } }
        var sums: [Point: SIMD3<Float>] = [:]
        for m in meshes { for i in m.indices where Int(i) < m.vertices.count { let v = m.vertices[Int(i)]; if let k = kind(v) { sums[point(v), default: .zero][k] += 1 } } }
        return meshes.map { mesh in
            var m = mesh
            for i in m.vertices.indices {
                guard kind(m.vertices[i]) != nil, let s = sums[point(m.vertices[i])] else { continue }
                let share = (s / max(s.sum(), 1) * 20).rounded(.toNearestOrEven); guard share.max() < 20 else { continue }
                m.vertices[i].position.w += (min(share.y, 20) + 21 * min(share.z, 20)) / 1000
            }
            return m
        }
    }
}
