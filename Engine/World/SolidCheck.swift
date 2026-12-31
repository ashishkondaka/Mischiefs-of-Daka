import Foundation
import simd

/// Finds closed pieces of collision that are inside out. Collision is one-sided, so such a piece lets the hero in and never out again.
enum SolidCheck {
    static func insideOut(_ m: MeshData) -> (closed: Int, wrong: [(lo: Vec3, hi: Vec3)]) {
        // Pieces are joined by place, not by index: flat faces bring their own corners.
        var corner: [SIMD3<Int32>: Int32] = [:], at: [Vec3] = [], id: [Int32] = []
        id.reserveCapacity(m.vertices.count)
        for v in m.vertices {
            let p = v.position.xyz, k = SIMD3<Int32>(Int32((p.x * 500).rounded()), Int32((p.y * 500).rounded()), Int32((p.z * 500).rounded()))
            if let i = corner[k] { id.append(i) } else { let i = Int32(at.count); corner[k] = i; at.append(p); id.append(i) }
        }
        var up = Array(at.indices)
        func root(_ i: Int) -> Int { var i = i; while up[i] != i { up[i] = up[up[i]]; i = up[i] }; return i }
        var faces: [SIMD3<Int32>] = []; faces.reserveCapacity(m.indices.count / 3)
        for t in stride(from: 0, to: m.indices.count - 2, by: 3) {
            let f = SIMD3(id[Int(m.indices[t])], id[Int(m.indices[t + 1])], id[Int(m.indices[t + 2])])
            guard f.x != f.y, f.y != f.z, f.z != f.x else { continue }
            faces.append(f); up[root(Int(f.x))] = root(Int(f.y)); up[root(Int(f.y))] = root(Int(f.z))
        }
        struct Piece { var volume: Float = 0, lo = Vec3(repeating: .infinity), hi = Vec3(repeating: -.infinity), open = false }
        var pieces: [Int: Piece] = [:], edges: [SIMD2<Int32>: Int] = [:]
        for f in faces {
            let r = root(Int(f.x)), a = at[Int(f.x)], b = at[Int(f.y)], c = at[Int(f.z)], o = at[r]
            var p = pieces[r] ?? Piece()
            p.volume += simd_dot(a - o, simd_cross(b - o, c - o)) / 6
            p.lo = simd_min(p.lo, simd_min(a, simd_min(b, c))); p.hi = simd_max(p.hi, simd_max(a, simd_max(b, c)))
            pieces[r] = p
            for (i, j) in [(f.x, f.y), (f.y, f.z), (f.z, f.x)] { edges[i < j ? SIMD2(i, j) : SIMD2(j, i), default: 0] += i < j ? 1 : -1 }
        }
        for (e, n) in edges where n != 0 { pieces[root(Int(e.x))]?.open = true }
        let closed = pieces.values.filter { !$0.open }
        return (closed.count, closed.filter { $0.volume < -1e-4 }.map { ($0.lo, $0.hi) })
    }
}
