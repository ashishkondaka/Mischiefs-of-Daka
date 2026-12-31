import simd

/// The paved lanes of the villages: a ribbon of setts that follows a trail and the lie of the land, with its verges under the earth.
extension TerrainKit {
    /// Metres between two rows of corners. Seven rows are one length of the picture, and a multiple of 1/32 keeps the positions along the lane exact in half precision.
    static let laneRow: Float = 11 / 32
    /// `half`: from the middle to the verge. The spare numbers of a corner carry its place on the lane: sway = across and glow = along, both below zero so that
    /// nothing takes them for wind or light; the fraction of the surface kind = how paved it is, in twentieths.
    mutating func lane(_ line: [Vec2], half: Float) {
        let points = Curve.resample(Curve.smooth(line, steps: 4), spacing: Self.laneRow), columns: [(at: Float, paved: Float)] = [(-1.3, 0), (-1.1, 0.1), (-0.72, 0.6), (-0.35, 1), (0, 1), (0.35, 1), (0.72, 0.6), (1.1, 0.1), (1.3, 0)]
        guard points.count > 6 else { return }
        let lift = 0.026 + 0.004 * Float(lanes % 4); lanes += 1                 // lanes that meet lie a finger's breadth apart
        var m = MeshData(), last: UInt32?, strip = 0
        for (i, p) in points.enumerated() {
            guard let middle = ground.sample(p), middle.normal.y > 0.8 else { last = nil; continue }
            let ahead = points[min(i + 2, points.count - 1)] - points[max(i - 2, 0)], side = simd_normalize(Vec2(-ahead.y, ahead.x) + Vec2(1e-6, 0))
            if i % 3 == 0 { paved.append(Vec3(p.x, middle.y, p.y)) }
            if last == nil || strip > 25 * 7 {                                  // start again before the numbers get too large for half precision
                if let l = last { for v in l..<l + UInt32(columns.count) { var again = m.vertices[Int(v)]; again.color.w = 0; m.vertices.append(again) }; last = UInt32(m.vertices.count - columns.count) }
                strip = last == nil ? 0 : 1
            }
            let first = UInt32(m.vertices.count), end = min(Float(min(i, points.count - 1 - i)) * Self.laneRow / 1.1, 1), ragged = 1 + 0.14 * Noise.value(Vec3(p.x, 5, p.y) * 0.9)
            for c in columns {
                let away = c.at * half * ragged, q = p + side * away; var paved = c.paved * end, at = Vec3(q.x, middle.y - 0.08, q.y), n = middle.normal
                if let g = ground.sample(q, below: middle.y + 0.6), g.normal.y > 0.8, abs(g.y - middle.y) < 0.12 + 0.45 * abs(away) { at.y = g.y; n = g.normal } else { paved = 0 }
                at.y += paved > 0 ? lift + 0.012 * paved : -0.05
                m.vertices.append(Vertex(position: Vec4(at, Float(Surface.cobble.rawValue) + (paved * 20).rounded() / 1000), normal: Vec4(n, away - 2.5), color: Vec4(MeshBuilder.linear(lerp(verge(at, n), theme.path * 0.88, paved)), -Float(strip) * Self.laneRow)))
            }
            if let last { for c in 0..<UInt32(columns.count - 1) { let a = last + c, b = first + c; m.indices += [a, a + 1, b, a + 1, b + 1, b] } }
            last = first; strip += 1
        }
        addVisual(m)
    }
    /// The colour the land itself has here (as in `addTop`), so that the earth at the verge goes over into it.
    private func verge(_ p: Vec3, _ n: Vec3) -> Vec3 {
        let worn = trails.isEmpty ? 0 : smoothstep01(0.5 - trailDistance(p.xz) / 0.9 + 0.35 * Noise.value(p * 0.9))
        return lerp(lerp(groundColor(p, n, 0), theme.path * 0.70, smoothstep01(worn * 1.5 - 0.25)), groundColor(p, n, worn), smoothstep01(worn * 1.7 - 0.35))
    }
}
