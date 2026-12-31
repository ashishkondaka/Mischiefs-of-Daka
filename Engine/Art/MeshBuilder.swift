import Foundation
import simd

/// Small procedural modelling kit shared by the art library and the level builders.
/// Colours passed in are sRGB-ish design colours and converted to linear here.
nonisolated struct MeshBuilder {
    var mesh = MeshData()
    static func linear(_ c: Vec3) -> Vec3 { Vec3(powf(max(c.x, 0), 2.2), powf(max(c.y, 0), 2.2), powf(max(c.z, 0), 2.2)) }

    struct Paint {
        var color: Vec3; var surface: Surface = .matte; var emissive: Float = 0; var sway: Float = 0
        init(_ color: Vec3, _ surface: Surface = .matte, emissive: Float = 0, sway: Float = 0) { self.color = color; self.surface = surface; self.emissive = emissive; self.sway = sway }
    }
    static func vertex(_ p: Vec3, _ n: Vec3, _ paint: Paint) -> Vertex {
        Vertex(position: Vec4(p, Float(paint.surface.rawValue)), normal: Vec4(n.unit, paint.sway), color: Vec4(linear(paint.color), paint.emissive))
    }

    mutating func add(_ m: MeshData, _ t: simd_float4x4 = .identity) { mesh.append(m, t) }

    /// Surface of revolution around Y. `profile` is (radius, y) from BOTTOM to TOP. Smooth normals from geometry.
    mutating func lathe(_ profile: [Vec2], segments: Int = 20, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        mesh.append(Self.latheMesh(profile, segments: segments, paint), t)
    }
    static func latheMesh(_ profile: [Vec2], segments: Int, _ paint: Paint) -> MeshData {
        var m = MeshData()
        let circle = (0...segments).map { s -> Vec2 in let th = Float(s % segments) / Float(segments) * 2 * .pi; return Vec2(cos(th), sin(th)) }
        m.vertices.reserveCapacity(profile.count * circle.count)
        for (r, p) in profile.enumerated() {
            let a = profile[max(r - 1, 0)], b = profile[min(r + 1, profile.count - 1)], d = b - a
            for c in circle {
                var n = Vec3(d.y * c.x, -d.x, d.y * c.y)
                if n.length < 1e-6 { n = .up }
                m.vertices.append(vertex(Vec3(p.x * c.x, p.y, p.x * c.y), n, paint))
            }
        }
        let w = UInt32(segments + 1)
        for r in 0..<profile.count - 1 where profile[r] != profile[r + 1] {   // a repeated point makes a hard edge
            for s in 0..<UInt32(segments) {
                let a = UInt32(r) * w + s, b = a + 1, c = a + w, d = c + 1
                if profile[r].x > 1e-5 { m.indices += [a, c, b] }             // no slivers at the poles
                if profile[r + 1].x > 1e-5 { m.indices += [b, c, d] }
            }
        }
        return m
    }
    mutating func ellipsoid(_ radii: Vec3, rings: Int = 12, segments: Int = 18, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        let prof = (0...rings).map { i -> Vec2 in let a = Float(i) / Float(rings) * .pi - .pi / 2; return Vec2(max(cos(a), 0), sin(a)) }
        mesh.append(Self.latheMesh(prof, segments: segments, paint), t * .scale(radii))
    }
    /// Capped cylinder / cone frustum, base at y = 0.
    mutating func cylinder(bottom: Float, top: Float, height: Float, segments: Int = 16, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        mesh.append(Self.latheMesh([Vec2(bottom, 0), Vec2(top, height)], segments: segments, paint), t)
        disc(radius: top, segments: segments, paint, t * .translation(Vec3(0, height, 0)))
        disc(radius: bottom, segments: segments, paint, t * .rotX(.pi))
    }
    /// Flat disc facing +Y.
    mutating func disc(radius: Float, segments: Int = 16, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        guard radius > 1e-4 else { return }
        var m = MeshData(); m.vertices.append(Self.vertex(.zero, .up, paint))
        for s in 0...segments { let a = Float(s % segments) / Float(segments) * 2 * .pi; m.vertices.append(Self.vertex(Vec3(cos(a) * radius, 0, sin(a) * radius), .up, paint)) }
        for s in 1...UInt32(segments) { m.indices += [0, s + 1, s] }
        mesh.append(m, t)
    }
    /// Box with chamfered edges, centred at origin.
    mutating func box(_ size: Vec3, bevel: Float = 0.04, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        let h = size * 0.5, b = min(bevel, h.min() * 0.9)
        var m = MeshData()
        func quad(_ a: Vec3, _ b: Vec3, _ c: Vec3, _ d: Vec3) {
            var n = simd_cross(b - a, c - a); var q = [a, b, c, d]
            if simd_dot(n, a + b + c + d) < 0 { q.reverse(); n = -n }
            let i = UInt32(m.vertices.count); for p in q { m.vertices.append(Self.vertex(p, n, paint)) }
            m.indices += [i, i + 1, i + 2, i, i + 2, i + 3]
        }
        func tri(_ a: Vec3, _ b: Vec3, _ c: Vec3) {
            var n = simd_cross(b - a, c - a); var q = [a, b, c]
            if simd_dot(n, a + b + c) < 0 { q.reverse(); n = -n }
            let i = UInt32(m.vertices.count); for p in q { m.vertices.append(Self.vertex(p, n, paint)) }
            m.indices += [i, i + 1, i + 2]
        }
        func P(_ axis: Int, _ s: Vec3) -> Vec3 { var p = s * (h - b); p[axis] = s[axis] * h[axis]; return p }
        for ax in 0..<3 {
            let u = (ax + 1) % 3, v = (ax + 2) % 3
            for sg in [Float(-1), 1] {
                func S(_ x: Float, _ y: Float) -> Vec3 { var s = Vec3.zero; s[ax] = sg; s[u] = x; s[v] = y; return s }
                quad(P(ax, S(-1, -1)), P(ax, S(1, -1)), P(ax, S(1, 1)), P(ax, S(-1, 1)))
                if b > 0 { for sg2 in [Float(-1), 1] {
                    var s0 = Vec3.zero; s0[ax] = sg; s0[u] = sg2; s0[v] = -1; var s1 = s0; s1[v] = 1
                    quad(P(ax, s0), P(u, s0), P(u, s1), P(ax, s1))
                } }
            }
        }
        if b > 0 { for x in [Float(-1), 1] { for y in [Float(-1), 1] { for z in [Float(-1), 1] { let s = Vec3(x, y, z); tri(P(0, s), P(1, s), P(2, s)) } } } }
        mesh.append(m, t)
    }
    /// Tube along a polyline with per-point radii.
    mutating func tube(_ points: [Vec3], radii: [Float], segments: Int = 10, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        guard points.count > 1 else { return }
        var m = MeshData(); var side = Vec3.zero
        for (i, p) in points.enumerated() {
            let d = (points[min(i + 1, points.count - 1)] - points[max(i - 1, 0)]).unit
            if side == .zero { side = simd_cross(d, abs(d.y) < 0.9 ? .up : Vec3(1, 0, 0)).unit }
            side = (side - d * simd_dot(side, d)).unit
            let up = simd_cross(side, d)
            for s in 0...segments { let a = Float(s % segments) / Float(segments) * 2 * .pi; let n = side * cos(a) + up * sin(a); m.vertices.append(Self.vertex(p + n * radii[min(i, radii.count - 1)], n, paint)) }
        }
        let w = UInt32(segments + 1)
        for r in 0..<UInt32(points.count - 1) { for s in 0..<UInt32(segments) { let a = r * w + s, b = a + 1, c = a + w, d = c + 1; m.indices += [a, c, b, b, c, d] } }
        mesh.append(m, t)
    }
    /// Displace all vertices along normals with noise, then recompute smooth normals.
    mutating func roughen(amount: Float, frequency: Float, seed: Float = 0) {
        for i in mesh.vertices.indices {
            let p = mesh.vertices[i].position.xyz
            let q = p + mesh.vertices[i].normal.xyz * Noise.fbm(p * frequency + seed) * amount
            mesh.vertices[i].position = Vec4(q, mesh.vertices[i].position.w)
        }
        recomputeNormals()
    }
    /// Smooth, area-weighted normals, welding vertices that share a position. `start` limits it to vertices added from there on.
    mutating func recomputeNormals(from start: Int = 0) {
        var welded: [SIMD3<Int32>: Int] = [:]; welded.reserveCapacity(mesh.vertices.count - start)
        let ids = mesh.vertices[start...].map { v -> Int in
            let p = v.position.xyz * 2000
            let k = SIMD3<Int32>(Int32(p.x.rounded()), Int32(p.y.rounded()), Int32(p.z.rounded()))
            if let id = welded[k] { return id }
            welded[k] = welded.count; return welded.count - 1
        }
        var sums = [Vec3](repeating: .zero, count: welded.count), i = mesh.indices.count - 3
        while i >= 0, mesh.indices[i] >= start {                              // later vertices always own later triangles
            let a = Int(mesh.indices[i]), b = Int(mesh.indices[i + 1]), c = Int(mesh.indices[i + 2])
            let o = mesh.vertices[a].position.xyz, n = simd_cross(mesh.vertices[b].position.xyz - o, mesh.vertices[c].position.xyz - o)
            sums[ids[a - start]] += n; sums[ids[b - start]] += n; sums[ids[c - start]] += n; i -= 3
        }
        for j in start..<mesh.vertices.count {
            let n = sums[ids[j - start]].unit
            mesh.vertices[j].normal = Vec4(n == .zero ? .up : n, mesh.vertices[j].normal.w)
        }
    }
}
