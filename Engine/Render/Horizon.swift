import simd

/// Distant country in a few draws. The world is cut into tiles; seen from beyond the first `reach`, a tile's scenery and ground are one merged mesh each, simplified no further than
/// the usual tolerance allows at that distance, so the change (a dissolve, like every change of detail) cannot be made out. Plainer versions take over further out. They never leave memory.
nonisolated struct Horizon: Sendable {
    struct Tile: Sendable {
        var lo = Vec3(repeating: .infinity), hi = Vec3(repeating: -.infinity), ground = [Range<Int>](repeating: 0..<0, count: 3), scenery = [Range<Int>](repeating: 0..<0, count: 3)     // index ranges in the shared store, per version
        var bounds: BoundingSphere { BoundingSphere(center: (lo + hi) * 0.5, radius: simd_distance(lo, hi) * 0.5) }
        func distance(_ p: Vec3) -> Float { simd_distance(simd_clamp(p, lo, hi), p) }
    }
    static let reach: [Float] = [80, 160, 320], side: Float = 48
    private(set) var tiles: [Tile] = [], order: [Int] = [], ofChunk: [Int32] = [], ofProp: [Int32] = []                                // -1 = never merged

    private struct Baked: Sendable { var vertices: [GPUVertex] = [], indices: [UInt32] = [] }

    init() {}
    /// `plain`: the ground of a whole tile as one plainer mesh, for the last version, or nil when that saves nothing. `ground`: the heads of the terrain chains; `props`: in the order they have on the GPU, whose first is number 1 there.
    init(ground: [Int], props: [PropInstance], slots: [MeshID: Int], slices: [MeshSlice], shared: inout GeometryWriter, plain: @Sendable (_ chunks: [Int]) -> PackedMesh?, mesh: @Sendable (_ head: Int, _ level: Int, _ version: Int) -> PackedMesh) {
        struct Key: Hashable { var x, z: Int32 }
        var numbers: [Key: Int32] = [:]; ofChunk = Array(repeating: -1, count: ground.count); ofProp = Array(repeating: -1, count: props.count + 1); var chunks: [[Int]] = [], things: [[Int]] = []
        func tile(at p: Vec3) -> Int { let k = Key(x: Int32((p.x / Self.side).rounded(.down)), z: Int32((p.z / Self.side).rounded(.down))); if let n = numbers[k] { return Int(n) }
            numbers[k] = Int32(chunks.count); chunks.append([]); things.append([]); return chunks.count - 1 }
        for (n, head) in ground.enumerated() { let s = slices[head]; if s.solid.isEmpty { continue }; let t = tile(at: (s.boxMin + s.boxMax) * 0.5); chunks[t].append(n); ofChunk[n] = Int32(t) }
        var levels = [SIMD3<Int32>](repeating: SIMD3(-1, -1, -1), count: props.count)                                   // per version; -1 = too small to be seen from there
        for (i, p) in props.enumerated() {
            guard let head = slots[p.mesh] else { continue }
            let s = slices[head], b = s.bounds.transformed(by: p.transform), scale = max(b.radius / max(s.bounds.radius, 1e-4), 1e-4)
            // Giants keep their own detail, and so do walls of windows with a colour of their own, which a merged mesh has no room for.
            // Clouds are simplified so far that only the very same mesh shadows itself cleanly: they stay single as well.
            guard b.radius < 26, !s.chain.isCloud, p.tint.w > 0.99, !(s.glazed && simd_distance(p.tint.xyz, Vec3(1, 1, 1)) > 0.01) else { continue }
            let t = tile(at: b.center); ofProp[i + 1] = Int32(t); things[t].append(i)
            for (k, reach) in Self.reach.enumerated() where b.radius >= DrawListBuilder.worth(at: reach) * reach { levels[i][k] = Int32(s.chain.level(anywhere: DrawListBuilder.tolerance * reach / scale)) }
        }
        // Tiles in rows from start to finish, so that neighbours in view merge into one draw.
        tiles = Array(repeating: Tile(), count: chunks.count)
        for t in tiles.indices {
            for n in chunks[t] { let s = slices[ground[n]]; tiles[t].lo = simd_min(tiles[t].lo, s.boxMin); tiles[t].hi = simd_max(tiles[t].hi, s.boxMax) }
            for i in things[t] { let b = slices[slots[props[i].mesh] ?? 0].bounds.transformed(by: props[i].transform); tiles[t].lo = simd_min(tiles[t].lo, b.center - b.radius); tiles[t].hi = simd_max(tiles[t].hi, b.center + b.radius) }
        }
        order = numbers.sorted { ($0.key.z, $0.key.x) > ($1.key.z, $1.key.x) }.map { Int($0.value) }; let order = order, choice = levels
        let last = Self.reach.count - 1, fields = chunks, plains = Cores.map(order.count, PackedMesh?.none) { plain(fields[order[$0]]) }
        for (v, reach) in Self.reach.enumerated() { for (k, t) in order.enumerated() {
            if v == last, let p = plains[k] { let base = shared.add(vertices: p.vertices); tiles[t].ground[v] = shared.add(indices: p.indices[...], base: base); continue }
            // The ground's coarse levels are in the shared store already: only the list of triangles is new.
            let start = shared.indices.count
            for n in chunks[t] { let c = slices[ground[n]].chain, s = slices[c.slice(max(c.level(anywhere: DrawListBuilder.tolerance * reach), c.finest))]; _ = shared.repeat(s.solid) }
            tiles[t].ground[v] = start..<shared.indices.count
        } }
        let picks = things, heads = props.map { slots[$0.mesh] ?? 0 }, count = order.count
        let baked = Cores.map(count * Self.reach.count, Baked()) { k in
            var out = Baked(); let v = k / count
            for i in picks[order[k % count]] where choice[i][v] >= 0 { Self.bake(mesh(heads[i], Int(choice[i][v]), v), props[i], into: &out) }
            return out
        }
        let bases = baked.map { shared.add(vertices: $0.vertices) }
        for (k, b) in baked.enumerated() { tiles[order[k % count]].scenery[k / count] = shared.add(indices: b.indices[...], base: bases[k]) }
    }

    private static func bake(_ m: PackedMesh, _ p: PropInstance, into out: inout Baked) {
        let base = UInt32(out.vertices.count), t = p.transform, turn = simd_float3x3(t.columns.0.xyz, t.columns.1.xyz, t.columns.2.xyz), normals = turn.inverse.transpose, mirrored = simd_determinant(turn) < 0
        let tree = p.mesh == .treeRound || p.mesh == .treeTall || p.mesh == .treeBlossom || p.mesh == .treeElder, tint = Vec4(p.tint.xyz, 1), seat = t.columns.3
        // Signs and windows draw a number from where they stand; the merged mesh carries it in the fraction of the surface kind.
        let number = seat.x * 0.371 + seat.y * 0.613 + seat.z * 0.733, own = (number - number.rounded(.down)) * 0.49
        for packed in m.vertices {
            let v = packed.unpacked; var w = v; let kind = Int(v.position.w); w.position = Vec4(t.point(v.position.xyz), Float(kind == Surface.wood.rawValue && tree ? Surface.bark.rawValue : kind) + (kind > Surface.paving.rawValue ? own : 0))
            if kind != Surface.holo.rawValue { w.normal = Vec4((normals * v.normal.xyz).unit, v.normal.w) }
            if kind != Surface.pane.rawValue { w.color = v.color * tint }
            out.vertices.append(GPUVertex(w))
        }
        var i = 0
        while i + 2 < m.indices.count { let a = m.indices[i], b = m.indices[i + 1], c = m.indices[i + 2]; out.indices += [base + a, base + (mirrored ? c : b), base + (mirrored ? b : c)]; i += 3 }
    }
}
