import simd

/// The coarse solid picture of the world that `LightVolume` bakes from: the colour of every cell and how much of it is filled. Free of the main actor.
nonisolated struct LightGrid: Sendable {
    static let cell: Float = 2, spacing = Vec3(4, 3, 4)
    private(set) var corner = Vec3.zero, size = Vec3(1, 1, 1), step = Vec3(1, 1, 1), grid = SIMD3<Int>(1, 1, 1), count = SIMD3<Int>(1, 1, 1)
    private(set) var solid: [SIMD4<UInt8>] = [], wet: [UInt8] = []

    /// What one stretch of ground or scenery adds: its own box of cells, so that all cores can work at once.
    private struct Patch: Sendable {
        var lo = SIMD3<Int>.zero, n = SIMD3<Int>.zero, sums: [Vec4] = [], damp: [SIMD2<Int32>] = []
        init() {}
        init(from a: SIMD3<Int>, to b: SIMD3<Int>) { lo = a; n = b &- a &+ 1; sums = Array(repeating: .zero, count: n.x * n.y * n.z) }
        mutating func add(_ c: SIMD3<Int>, _ v: Vec4) { let q = c &- lo; sums[(q.z * n.y + q.y) * n.x + q.x] += v }
    }

    init(meshes: [MeshID: MeshData], ground: [MeshData], props: [PropInstance]) {
        var lo = Vec3(repeating: .infinity), hi = -lo
        for b in Cores.map(ground.count, (Vec3.zero, Vec3.zero), { let b = ground[$0].bounds; return (b.min, b.max) }).enumerated() where !ground[b.offset].isEmpty { lo = simd_min(lo, b.element.0); hi = simd_max(hi, b.element.1) }
        if lo.x > hi.x { lo = .zero; hi = Vec3(repeating: 8) }
        lo -= Vec3(6, 2, 6); hi += Vec3(6, 14, 6)
        let cells = simd_clamp(((hi - lo) / Self.cell).rounded(.up), Vec3(repeating: 4), Vec3(384, 128, 512)), grid = SIMD3<Int>(Int(cells.x), Int(cells.y), Int(cells.z))
        let size = hi - lo, step = size / cells, probes = simd_max((size / Self.spacing).rounded(.up), Vec3(repeating: 2)), count = SIMD3<Int>(Int(probes.x), Int(probes.y), Int(probes.z)), cellSize = size / probes, corner = lo
        @Sendable func cellOf(_ p: Vec3) -> SIMD3<Int>? {
            let q = (p - corner) / step; guard q.min() >= 0, q.x < cells.x, q.y < cells.y, q.z < cells.z else { return nil }; return SIMD3(Int(q.x), Int(q.y), Int(q.z))
        }
        @Sendable func box(_ a: Vec3, _ b: Vec3) -> Patch {
            let top = cells - 1, x = simd_clamp((a - corner) / step - 1, .zero, top), y = simd_clamp((b - corner) / step + 1, .zero, top); return Patch(from: SIMD3(Int(x.x), Int(x.y), Int(x.z)), to: SIMD3(Int(y.x), Int(y.y), Int(y.z)))
        }
        @Sendable func soak(_ p: Vec3, _ out: inout Patch) {
            let q = (p - corner) / cellSize
            for z in -1...1 { for y in -1...1 { for x in -1...1 {
                let c = SIMD3(Int(q.x) + x, Int(q.y) + y, Int(q.z) + z); guard c.min() >= 0, c.x < count.x, c.y < count.y, c.z < count.z else { continue }
                out.damp.append(SIMD2(Int32((c.z * count.y + c.y) * count.x + c.x), Int32(255 * (x == 0 && z == 0 ? 0.65 : 0.40) * (y == 0 ? 1 : 0.6))))
            } } }
        }
        let floors = Cores.map(ground.count, Patch()) { k in
            let m = ground[k]; if m.isEmpty { return Patch() }
            let b = m.bounds; var out = box(b.min, b.max), t = 0
            while t + 2 < m.indices.count {
                defer { t += 3 }
                let i = (Int(m.indices[t]), Int(m.indices[t + 1]), Int(m.indices[t + 2])); guard max(i.0, i.1, i.2) < m.vertices.count else { continue }
                let a = m.vertices[i.0], b = m.vertices[i.1], d = m.vertices[i.2], pa = a.position.xyz, ab = b.position.xyz - pa, ad = d.position.xyz - pa
                let kind = Int(a.position.w), water = kind == Surface.water.rawValue || kind == Surface.wet.rawValue; if kind == Surface.holo.rawValue { continue }
                let n = min(max(Int((max(ab.length, ad.length) / (Self.cell * 0.6)).rounded(.up)), 1), 40)
                for u in 0..<n { for v in 0..<(n - u) {
                    let x = (Float(u) + 0.33) / Float(n), y = (Float(v) + 0.33) / Float(n), p = pa + ab * x + ad * y
                    if water { soak(p, &out) } else if let c = cellOf(p) { out.add(c, Vec4(lerp(lerp(a.color.xyz, b.color.xyz, x), d.color.xyz, y) * 0.6, 0.6)) }
                } }
            }
            return out
        }
        // Scenery: a few corners of each mesh stand for the whole.
        struct Dot { var at, color: Vec3, fill: Float }
        var dots: [MeshID: (dots: [Dot], span: Float)] = [:]
        for (id, m) in meshes where id != .cloudPuff && id != .lanternString && !m.vertices.isEmpty {
            let b = m.bounds
            dots[id] = (stride(from: 0, to: m.vertices.count, by: max(m.vertices.count / 160, 1)).map { let v = m.vertices[$0], kind = Int(v.position.w)
                return Dot(at: v.position.xyz, color: kind == Surface.pane.rawValue ? Vec3(repeating: 0.05) : v.color.xyz, fill: kind == Surface.foliage.rawValue ? 0.10 : 0.25) }, (b.max - b.min).max())
        }
        var sums = [Vec4](repeating: .zero, count: grid.x * grid.y * grid.z), wet = [UInt8](repeating: 0, count: count.x * count.y * count.z)
        for f in floors where !f.sums.isEmpty {
            for z in 0..<f.n.z { for y in 0..<f.n.y { let from = (z * f.n.y + y) * f.n.x, to = ((z + f.lo.z) * grid.y + y + f.lo.y) * grid.x + f.lo.x; for x in 0..<f.n.x { sums[to + x] += f.sums[from + x] } } }
            for d in f.damp { wet[Int(d.x)] = max(wet[Int(d.x)], UInt8(d.y)) }
        }
        for p in props { guard let d = dots[p.mesh], d.span * p.transform.columns.1.xyz.length > 2.2 else { continue }
            for q in d.dots { if let c = cellOf(p.transform.point(q.at)) { sums[(c.z * grid.y + c.y) * grid.x + c.x] += Vec4(q.color * p.tint.xyz * q.fill, q.fill) } } }
        let filled = sums, row = grid.x * grid.y
        solid = Cores.map(grid.z, [SIMD4<UInt8>]()) { z in (z * row..<(z + 1) * row).map { i in
            let s = filled[i]; guard s.w > 0 else { return .zero }
            let c = simd_clamp(s.xyz / s.w, .zero, Vec3(repeating: 1)).squareRoot() * 255; return SIMD4(UInt8(c.x), UInt8(c.y), UInt8(c.z), UInt8(min(s.w, 1) * 255))
        } }.flatMap { $0 }
        self.corner = corner; self.size = size; self.step = step; self.grid = grid; self.count = count; self.wet = wet
    }
}
