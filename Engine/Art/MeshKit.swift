import Foundation
import simd

/// Storybook palette (sRGB design colours).
nonisolated enum Pal {
    static func hex(_ h: UInt32) -> Vec3 { Vec3(Float(h >> 16 & 255), Float(h >> 8 & 255), Float(h & 255)) / 255 }
    // Hero
    static let acorn = hex(0x9A5A2B), acornLight = hex(0xD79A52), acornDark = hex(0x5A3118)
    static let teal = hex(0x2A9A94), tealDark = hex(0x12545E), tealLight = hex(0x62C9B4)
    static let cream = hex(0xFBEBC8), skin = hex(0xFFD3A6), blush = hex(0xF58A78), coral = hex(0xE8623F), coralDark = hex(0xA8362B)
    static let amber = hex(0xFFB02E), amberLight = hex(0xFFE08A), mustard = hex(0xE3A93A)
    // Gloams
    static let ink = hex(0x2A1B4A), inkDark = hex(0x120A26), inkLight = hex(0x6B4BB0), inkRim = hex(0xB07BE8)
    static let moonEye = hex(0xFFF09A), magenta = hex(0xFF4FA3)
    // Materials
    static let wood = hex(0xA9713F), woodLight = hex(0xD9A566), woodDark = hex(0x6A4022), rope = hex(0xE2C48C)
    static let stone = hex(0x94908A), stoneLight = hex(0xC6BDA4), stoneDark = hex(0x57566A), moss = hex(0x7FA84A)
    static let brass = hex(0xD9A441), brassDark = hex(0x7D4F22), brassLight = hex(0xF7CB6C), iron = hex(0x565B6B)
    static let leaf = hex(0x5DA63F), leafLight = hex(0xB9DB5C), leafDark = hex(0x2A6A3E)
    static let plaster = hex(0xF7E6C4), glass = hex(0xFFE7A8), rune = hex(0x7CF3E0)
}

/// Signed-distance helpers for `MeshBuilder.blob`.
nonisolated enum Sdf {
    static func ball(_ p: Vec3, _ c: Vec3, _ r: Vec3) -> Float {
        let q = (p - c) / r, k = simd_length(q)
        return k < 1e-4 ? -r.min() : k * (k - 1) / max(simd_length(q / r), 1e-4)
    }
    static func capsule(_ p: Vec3, _ a: Vec3, _ b: Vec3, _ ra: Float, _ rb: Float) -> Float {
        let d = b - a, h = clamp(simd_dot(p - a, d) / simd_dot(d, d), 0, 1)
        return simd_length(p - a - d * h) - lerp(ra, rb, h)
    }
    static func box(_ p: Vec3, _ c: Vec3, _ half: Vec3, round r: Float) -> Float {
        let q = abs(p - c) - half + r
        return simd_length(simd_max(q, .zero)) + min(q.max(), 0) - r
    }
    /// Smooth union / subtraction with blend width `k`.
    static func join(_ a: Float, _ b: Float, _ k: Float) -> Float { let h = max(k - abs(a - b), 0) / k; return min(a, b) - h * h * k * 0.25 }
    static func cut(_ a: Float, _ b: Float, _ k: Float) -> Float { -join(-a, b, k) }
    /// Random chiselled boulder: rounded intersection of tilted planes around an ellipsoid.
    struct Boulder {
        private var planes: [Vec4] = []; let radii: Vec3
        init(_ radii: Vec3, faces: Int = 16, seed: UInt64) {
            self.radii = radii; var rng = SeededRandom(seed)
            for i in 0..<faces {                                              // Fibonacci directions, jittered
                let y = 1 - 2 * (Float(i) + 0.5) / Float(faces), a = Float(i) * 2.39996 + rng.range(-0.35, 0.35), r = sqrt(max(1 - y * y, 0))
                planes.append(Vec4(Vec3(cos(a) * r, y + rng.range(-0.15, 0.15), sin(a) * r).unit, rng.range(0.70, 0.90)))
            }
        }
        func callAsFunction(_ p: Vec3) -> Float {
            let q = p / radii; var d: Float = -1
            for f in planes { d = -Sdf.join(-d, f.w - simd_dot(q, f.xyz), 0.05) }
            d = -Sdf.join(-d, 1.06 - simd_length(q), 0.08)                    // no long spurs where planes meet
            return d * radii.min()
        }
    }
}

/// Extra modelling tools for the art library. `mark` + `...(from:)` calls act on whatever was added since the mark.
nonisolated extension MeshBuilder {
    var mark: Int { mesh.vertices.count }

    // MARK: Painting

    /// Vertical (or other axis) colour ramp.
    mutating func ramp(from k: Int, _ lo: Vec3, _ hi: Vec3, _ y0: Float, _ y1: Float, axis: Int = 1) {
        let a = Self.linear(lo), b = Self.linear(hi)
        for i in k..<mark { mesh.vertices[i].color = Vec4(lerp(a, b, smoothstep01((mesh.vertices[i].position[axis] - y0) / (y1 - y0))), mesh.vertices[i].color.w) }
    }
    /// Blend towards `color` by a 0...1 mask of (position, normal).
    mutating func blend(from k: Int, _ color: Vec3, emissive: Float? = nil, _ mask: (Vec3, Vec3) -> Float) {
        let c = Self.linear(color)
        for i in k..<mark {
            let v = mesh.vertices[i], m = clamp(mask(v.position.xyz, v.normal.xyz), 0, 1)
            if m > 0 { mesh.vertices[i].color = Vec4(lerp(v.color.xyz, c, m), emissive.map { lerp(v.color.w, $0, m) } ?? v.color.w) }
        }
    }
    /// Gentle painterly value variation.
    mutating func mottle(from k: Int, _ amount: Float, frequency: Float, seed: Float = 0) {
        for i in k..<mark { let s = 1 + amount * Noise.fbm(mesh.vertices[i].position.xyz * frequency + seed, octaves: 2) * 1.6; mesh.vertices[i].color *= Vec4(s, s, s, 1) }
    }
    /// Wind weight growing from 0 at y0 to `peak` at y1.
    mutating func sway(from k: Int, _ y0: Float, _ y1: Float, _ peak: Float) {
        for i in k..<mark { mesh.vertices[i].normal.w = peak * smoothstep01((mesh.vertices[i].position.y - y0) / (y1 - y0)) }
    }

    // MARK: Shaping

    /// Move vertices, then rebuild smooth normals for them.
    mutating func warp(from k: Int, _ f: (Vec3) -> Vec3) {
        for i in k..<mark { mesh.vertices[i].position = Vec4(f(mesh.vertices[i].position.xyz), mesh.vertices[i].position.w) }
        recomputeNormals(from: k)
    }
    /// Flat-shaded facets (gems, crystals).
    static func faceted(_ m: MeshData, jitter: Float = 0) -> MeshData {
        var out = MeshData(); var i = 0
        out.vertices.reserveCapacity(m.indices.count)
        while i + 2 < m.indices.count {
            var t = (0..<3).map { m.vertices[Int(m.indices[i + $0])] }
            let n = simd_cross(t[1].position.xyz - t[0].position.xyz, t[2].position.xyz - t[0].position.xyz).unit
            let s = 1 + jitter * (Noise.hash(Int32(n.x * 97), Int32(n.y * 89), Int32(n.z * 83)) * 2 - 1)
            for j in 0..<3 { t[j].normal = Vec4(n, t[j].normal.w); t[j].color *= Vec4(s, s, s, 1) }
            out.indices += [UInt32(out.vertices.count), UInt32(out.vertices.count + 1), UInt32(out.vertices.count + 2)]
            out.vertices += t; i += 3
        }
        return out
    }
    /// Catmull-Rom resampling for organic curves.
    static func curve(_ p: [Vec3], _ count: Int) -> [Vec3] {
        (0...count).map { i in
            let x = Float(i) / Float(count) * Float(p.count - 1), s = min(Int(x), p.count - 2), t = x - Float(s)
            let a = p[max(s - 1, 0)], b = p[s], c = p[s + 1], d = p[min(s + 2, p.count - 1)]
            let u = (c - a) * t, v = (a * 2 - b * 5 + c * 4 - d) * (t * t), w = (b * 3 - a - c * 3 + d) * (t * t * t)
            return b + (u + v + w) * 0.5
        }
    }

    // MARK: Primitives

    /// Tube with rounded ends along a smooth curve through `points`. `flat` squashes the section along its second axis.
    mutating func limb(_ points: [Vec3], _ radii: [Float], steps: Int = 6, segments: Int = 10, flat: Float = 1, side: Vec3? = nil, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        let path = steps == points.count - 1 ? points : Self.curve(points, steps)
        func radius(_ u: Float) -> Float { let x = u * Float(radii.count - 1), s = min(Int(x), max(radii.count - 2, 0)); return radii.count == 1 ? radii[0] : lerp(radii[s], radii[s + 1], x - Float(s)) }
        var pts: [Vec3] = [], rs: [Float] = []
        let d0 = (path[1] - path[0]).unit, d1 = (path[path.count - 1] - path[path.count - 2]).unit, r0 = radius(0), r1 = radius(1)
        for a in [Float(0), 0.5, 0.87] where r0 > 1e-3 { pts.append(path[0] - d0 * r0 * cos(asin(a))); rs.append(r0 * a) }
        for (i, p) in path.enumerated() { pts.append(p); rs.append(radius(Float(i) / Float(path.count - 1))) }
        for a in [Float(0.87), 0.5, 0] where r1 > 1e-3 { pts.append(path[path.count - 1] + d1 * r1 * cos(asin(a))); rs.append(r1 * a) }
        var m = MeshData(), s = side ?? simd_cross(d0, abs(d0.y) < 0.9 ? .up : Vec3(1, 0, 0)).unit
        for (i, p) in pts.enumerated() {
            let d = (pts[min(i + 1, pts.count - 1)] - pts[max(i - 1, 0)]).unit
            s = (s - d * simd_dot(s, d)).unit
            let up = simd_cross(s, d)
            for j in 0...segments {
                let a = Float(j % segments) / Float(segments) * 2 * .pi, c = cos(a), sn = sin(a)
                let n = i == 0 ? -d : i == pts.count - 1 ? d : s * (c * flat) + up * sn
                m.vertices.append(Self.vertex(p + (s * c + up * (sn * flat)) * rs[i], n, paint))
            }
        }
        let w = UInt32(segments + 1)
        for r in 0..<pts.count - 1 { for j in 0..<UInt32(segments) {
            let a = UInt32(r) * w + j, b = a + 1, c = a + w, e = c + 1
            if rs[r] > 1e-5 { m.indices += [a, c, b] }
            if rs[r + 1] > 1e-5 { m.indices += [b, c, e] }
        } }
        mesh.append(m, t)
    }
    /// Open-based cone for thorns, claws, tufts: cheap, meant to be rooted inside another part. `bend` bows the middle.
    mutating func spike(_ a: Vec3, _ b: Vec3, _ r: Float, bend: Vec3 = .zero, rings: Int = 2, segments: Int = 6, _ paint: Paint, tip: Vec3? = nil, _ t: simd_float4x4 = .identity) {
        let c0 = Self.linear(paint.color), c1 = Self.linear(tip ?? paint.color), axis = (b - a).unit, w = UInt32(segments + 1)
        var side = simd_cross(axis, abs(axis.y) < 0.9 ? .up : Vec3(1, 0, 0)).unit, m = MeshData()
        for i in 0...rings {
            let u = Float(i) / Float(rings), d = (b - a + bend * (4 - 8 * u)).unit, p = lerp(a, b, u) + bend * (4 * u * (1 - u)), rad = r * powf(1 - u, 0.8)
            side = (side - d * simd_dot(side, d)).unit
            let up = simd_cross(d, side)
            for j in 0...segments {
                let g = Float(j % segments) / Float(segments) * 2 * .pi, n = side * cos(g) + up * sin(g)
                var v = Self.vertex(p + n * rad, n + axis * (r / simd_distance(a, b)), paint); v.color = Vec4(lerp(c0, c1, u), paint.emissive); m.vertices.append(v)
            }
            guard i < rings else { continue }
            for j in 0..<UInt32(segments) { let a = UInt32(i) * w + j, c = a + w; m.indices += i == rings - 1 ? [a, a + 1, c] : [a, a + 1, c, a + 1, c + 1, c] }
        }
        mesh.append(m, t)
    }
    /// Closed ring (torus) around Y; `flat` scales its height.
    mutating func ring(_ major: Float, _ minor: Float, segments: Int = 20, sides: Int = 8, flat: Float = 1, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        let prof = (0...sides).map { i -> Vec2 in let a = Float(i % sides) / Float(sides) * 2 * .pi; return Vec2(major + cos(a) * minor, sin(a) * minor * flat) }
        var m = Self.latheMesh(prof, segments: segments, paint)
        let w = segments + 1                                                  // the profile is a loop, so wrap its end normals
        for s in 0..<w { let n = Vec4(m.vertices[s].position.x, 0, m.vertices[s].position.z, 0).xyz.unit; for r in [0, sides] { m.vertices[r * w + s].normal = Vec4(n, paint.sway) } }
        mesh.append(m, t)
    }
    /// Soft-cornered box centred at the origin. `cuts` adds interior divisions for warping.
    mutating func softBox(_ size: Vec3, round: Float, cuts: Int = 0, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        let h = size * 0.5, r = min(round, h.min() * 0.98), inner = h - r
        var m = MeshData()
        for ax in 0..<3 { for sg in [Float(-1), 1] {
            let u = (ax + 1) % 3, v = (ax + 2) % 3
            func lines(_ a: Int) -> [Float] { [-h[a]] + (0...cuts + 1).map { lerp(-inner[a], inner[a], Float($0) / Float(cuts + 1)) } + [h[a]] }
            let us = lines(u), vs = lines(v), base = UInt32(m.vertices.count), w = UInt32(vs.count)
            for x in us { for y in vs {
                var q = Vec3.zero; q[ax] = sg * h[ax]; q[u] = x; q[v] = y
                let c = simd_clamp(q, -inner, inner), n = (q - c).unit
                m.vertices.append(Self.vertex(c + n * r, n, paint))
            } }
            for i in 0..<UInt32(us.count - 1) { for j in 0..<w - 1 {
                let a = base + i * w + j, b = a + w, c = b + 1, d = a + 1
                m.indices += sg > 0 ? [a, b, c, a, c, d] : [a, c, b, a, d, c]
            } }
        } }
        mesh.append(m, t)
    }
    /// Evenly tessellated ellipsoid (12 n^2 triangles) with an optional warp of the unit direction -> radius multiplier.
    mutating func puff(_ radii: Vec3, _ n: Int = 5, _ paint: Paint, _ t: simd_float4x4 = .identity, bump: ((Vec3) -> Float)? = nil) {
        var b = MeshBuilder(); let w = UInt32(n + 1)
        for ax in 0..<3 { for sg in [Float(-1), 1] {
            let u = (ax + 1) % 3, v = (ax + 2) % 3, base = UInt32(b.mesh.vertices.count)
            for i in 0...n { for j in 0...n {
                var q = Vec3.zero; q[ax] = sg
                q[u] = tan((Float(i) / Float(n) - 0.5) * .pi / 2); q[v] = tan((Float(j) / Float(n) - 0.5) * .pi / 2)
                let d = (q.unit * 4096).rounded(.toNearestOrEven) / 4096          // shared face borders land on identical points
                b.mesh.vertices.append(Self.vertex(d * radii * (bump?(d) ?? 1), d / radii, paint))
            } }
            for i in 0..<UInt32(n) { for j in 0..<UInt32(n) {
                let a = base + i * w + j, e = a + w, c = e + 1, d = a + 1
                b.mesh.indices += sg > 0 ? [a, e, c, a, c, d] : [a, c, e, a, d, c]
            } }
        } }
        if bump != nil { b.recomputeNormals() }
        mesh.append(b.mesh, t)
    }
    /// Two-sided blade growing along +Y, facing +Z, curling towards +Z. `widths` are half-widths from base to tip.
    mutating func blade(_ length: Float, _ widths: [Float], curl: Float = 0, fold: Float = 0.25, _ paint: Paint, tip: Vec3? = nil, _ t: simd_float4x4 = .identity) {
        let n = widths.count - 1, c0 = Self.linear(paint.color), c1 = Self.linear(tip ?? paint.color)
        var spine: [(p: Vec3, d: Vec3)] = [], p = Vec3.zero
        for i in 0...n { let a = curl * Float(i) / Float(n); let d = Vec3(0, cos(a), sin(a)); spine.append((p, d)); p += d * (length / Float(n)) }
        var m = MeshData()
        for sg in [Float(1), -1] {
            let base = UInt32(m.vertices.count)
            for (i, s) in spine.enumerated() {
                let nrm = simd_cross(Vec3(1, 0, 0), s.d), w = widths[i], col = lerp(c0, c1, Float(i) / Float(n))
                for x in [Float(-1), 0, 1] {
                    var v = Self.vertex(s.p + Vec3(x * w, 0, 0) + nrm * (abs(x) * w * fold), (nrm - Vec3(x * fold, 0, 0)) * sg, paint)
                    v.color = Vec4(x == 0 ? col * 0.82 : col, paint.emissive); m.vertices.append(v)
                }
            }
            for i in 0..<UInt32(n) { for j in 0..<UInt32(2) {
                let a = base + i * 3 + j, b = a + 1, c = a + 3, d = c + 1
                let q: [UInt32] = widths[Int(i) + 1] < 1e-4 ? [a, b, d] : widths[Int(i)] < 1e-4 ? [b, d, c] : [a, b, d, a, d, c]
                var k = 0; while k < q.count { m.indices += sg > 0 ? [q[k], q[k + 1], q[k + 2]] : [q[k], q[k + 2], q[k + 1]]; k += 3 }
            } }
        }
        mesh.append(m, t)
    }
    /// Extruded star-shaped outline (CCW seen from +Z), centred on z = 0, with a bevelled rim. `dome` puffs the faces out.
    mutating func slab(_ outline: [Vec2], depth: Float, bevel: Float = 0.02, dome: Float = 0, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        let n = outline.count, c = outline.reduce(.zero, +) / Float(n)
        var m = MeshData()
        func out(_ i: Int) -> Vec2 { let d = outline[(i + 1) % n] - outline[(i + n - 1) % n]; return simd_normalize(Vec2(d.y, -d.x)) }
        for sg in [Float(1), -1] {
            let base = UInt32(m.vertices.count), z = sg * depth / 2
            m.vertices.append(Self.vertex(Vec3(c.x, c.y, z + sg * dome), Vec3(0, 0, sg), paint))
            for i in 0..<n { let p = outline[i] - out(i) * bevel; m.vertices.append(Self.vertex(Vec3(p.x, p.y, z), Vec3(0, 0, sg), paint)) }
            for i in 0..<UInt32(n) { let a = base + 1 + i, b = base + 1 + (i + 1) % UInt32(n); m.indices += sg > 0 ? [base, a, b] : [base, b, a] }
        }
        for i in 0..<n {                                                      // rim: bevel, wall, bevel; split normals only where the outline turns sharply
            let j = (i + 1) % n, e = outline[j] - outline[i], flat = simd_normalize(Vec2(e.y, -e.x))
            let base = UInt32(m.vertices.count)
            for k in [i, j] {
                let o = out(k), nn = simd_dot(o, flat) > 0.86 ? o : flat, p = outline[k], q = p - o * bevel
                for (a, z, nz) in [(q, depth / 2, Float(0.7)), (p, depth / 2 - bevel, 0.3), (p, -depth / 2 + bevel, -0.3), (q, -depth / 2, -0.7)] { m.vertices.append(Self.vertex(Vec3(a.x, a.y, z), Vec3(nn.x, nn.y, nz), paint)) }
            }
            for r in 0..<UInt32(3) { let a = base + r, b = a + 4; m.indices += [a, a + 1, b + 1, a, b + 1, b] }
        }
        mesh.append(m, t)
    }
    /// Smooth isosurface of `sdf` (negative inside) by surface nets.
    mutating func blob(_ lo: Vec3, _ hi: Vec3, cell: Float, _ paint: Paint, _ t: simd_float4x4 = .identity, sdf: (Vec3) -> Float) {
        let dim = SIMD3<Int>(Int(((hi.x - lo.x) / cell).rounded(.up)) + 1, Int(((hi.y - lo.y) / cell).rounded(.up)) + 1, Int(((hi.z - lo.z) / cell).rounded(.up)) + 1)
        let step = SIMD3<Int>(1, dim.x, dim.x * dim.y)
        var val = [Float](repeating: 0, count: dim.x * dim.y * dim.z), cells = [UInt32](repeating: .max, count: val.count)
        func pos(_ i: Int, _ j: Int, _ k: Int) -> Vec3 { lo + Vec3(Float(i), Float(j), Float(k)) * cell }
        for k in 0..<dim.z { for j in 0..<dim.y { for i in 0..<dim.x { val[i + j * step.y + k * step.z] = sdf(pos(i, j, k)) } } }
        var m = MeshData()
        for k in 0..<dim.z - 1 { for j in 0..<dim.y - 1 { for i in 0..<dim.x - 1 {
            let o = i + j * step.y + k * step.z
            var sum = Vec3.zero, count: Float = 0
            for ax in 0..<3 {
                let u = (ax + 1) % 3, v = (ax + 2) % 3
                for c in 0..<4 {
                    let a = o + (c & 1) * step[u] + (c >> 1) * step[v], va = val[a], vb = val[a + step[ax]]
                    if (va < 0) != (vb < 0) { var q = Vec3.zero; q[ax] = va / (va - vb); q[u] = Float(c & 1); q[v] = Float(c >> 1); sum += q; count += 1 }
                }
            }
            guard count > 0 else { continue }
            var p = pos(i, j, k) + sum / count * cell                         // one Newton step pulls the vertex onto the surface
            let e = cell * 0.2, d = sdf(p)
            let g = Vec3(sdf(p + Vec3(e, 0, 0)) - d, sdf(p + Vec3(0, e, 0)) - d, sdf(p + Vec3(0, 0, e)) - d) / e
            let move = g * (d / max(simd_length_squared(g), 0.2)), l = simd_length(move)
            p -= l > cell * 0.35 ? move * (cell * 0.35 / l) : move
            cells[o] = UInt32(m.vertices.count); m.vertices.append(Self.vertex(p, g, paint))
        } } }
        for k in 0..<dim.z - 1 { for j in 0..<dim.y - 1 { for i in 0..<dim.x - 1 {
            let o = i + j * step.y + k * step.z, at0 = SIMD3<Int>(i, j, k)
            for ax in 0..<3 where at0[(ax + 1) % 3] > 0 && at0[(ax + 2) % 3] > 0 {
                let inside = val[o] < 0
                guard inside != (val[o + step[ax]] < 0) else { continue }
                let u = step[(ax + 1) % 3], v = step[(ax + 2) % 3]
                var q = [cells[o - u - v], cells[o - v], cells[o], cells[o - u]]
                if !inside { q.reverse() }
                func at(_ n: Int) -> Vec3 { m.vertices[Int(q[n])].position.xyz }
                m.indices += simd_distance_squared(at(0), at(2)) < simd_distance_squared(at(1), at(3)) ? [q[0], q[1], q[2], q[0], q[2], q[3]] : [q[1], q[2], q[3], q[1], q[3], q[0]]
            }
        } } }
        var b = MeshBuilder(); b.mesh = m; b.recomputeNormals()
        mesh.append(b.mesh, t)
    }

    /// Tiny smooth-shaded drop or bud (12 tris), pointed at both ends.
    /// Front of a hand-laid stone: a soft cushion with rounded corners, open at the back. `half` is its half width and height.
    mutating func pillow(_ c: Vec3, up: Vec3, out: Vec3, _ half: Vec2, bulge: Float, _ paint: Paint) {
        let side = simd_cross(up, out).unit, k = UInt32(mark), d = min(half.x, half.y) * 0.46
        var rim = paint; rim.color *= Vec3(0.74, 0.72, 0.74)                      // the edge lies in shade
        for (inner, h) in [(false, half), (true, half - d)] { for (x, y) in [(Float(-1), Float(-1)), (1, -1), (1, 1), (-1, 1)] {
            mesh.vertices.append(Self.vertex(c + side * (x * h.x) + up * (y * h.y) + out * (inner ? bulge : -0.07), inner ? (out + side * x * 0.22 + up * y * 0.22).unit : (out * 0.6 + side * x + up * y).unit, inner ? paint : rim))
        } }
        mesh.indices += [k + 4, k + 5, k + 6, k + 4, k + 6, k + 7]
        for i in UInt32(0)..<4 { let n = (i + 1) % 4; mesh.indices += [k + i, k + n, k + 4 + n, k + i, k + 4 + n, k + 4 + i] }
    }
    mutating func bead(_ r: Float, long: Float = 1.3, _ paint: Paint, _ t: simd_float4x4 = .identity) { lathe([Vec2(0, -r * long), Vec2(r, -r * 0.15), Vec2(0, r * long)], segments: 6, paint, t) }

    // MARK: Finishing

    /// Paints ambient occlusion from the mesh's own geometry: triangles are splatted into a coarse grid, and each vertex
    /// looks along its normal for nearby surface. `ground` also darkens towards y = 0.
    mutating func occlude(_ reach: Float, strength: Float = 0.75, shade: Vec3 = Vec3(0.30, 0.24, 0.42), ground: Float = 0) {
        let b = mesh.bounds, cell = max(reach / 3, (b.max - b.min).max() / 44), lo = b.min - cell * 1.5
        let d = (b.max - b.min) / cell + 4, nx = Int(d.x), ny = Int(d.y), nz = Int(d.z)
        var grid = [Float](repeating: 0, count: nx * ny * nz)
        var i = 0
        while i + 2 < mesh.indices.count {
            let a = mesh.vertices[Int(mesh.indices[i])].position.xyz, e1 = mesh.vertices[Int(mesh.indices[i + 1])].position.xyz - a, e2 = mesh.vertices[Int(mesh.indices[i + 2])].position.xyz - a
            let area = simd_length(simd_cross(e1, e2)) * 0.5 / (cell * cell), n = min(max(Int(area * 3), 1), 64)
            for s in 0..<n {
                var u = fmodf(0.5 + Float(s) * 0.7549, 1), v = fmodf(0.5 + Float(s) * 0.5698, 1)
                if u + v > 1 { u = 1 - u; v = 1 - v }
                let q = (a + e1 * u + e2 * v - lo) / cell
                grid[Int(q.x) + nx * (Int(q.y) + ny * Int(q.z))] += area / Float(n)
            }
            i += 3
        }
        func sample(_ p: Vec3) -> Float {
            let q = (p - lo) / cell - 0.5, f = floor(q), w = q - f, x = Int(f.x), y = Int(f.y), z = Int(f.z)
            guard x >= 0, y >= 0, z >= 0, x + 1 < nx, y + 1 < ny, z + 1 < nz else { return 0 }
            var r: Float = 0
            for c in 0..<8 {
                let dx = c & 1, dy = c >> 1 & 1, dz = c >> 2
                let k = (dx == 1 ? w.x : 1 - w.x) * (dy == 1 ? w.y : 1 - w.y) * (dz == 1 ? w.z : 1 - w.z)
                r += k * min(grid[x + dx + nx * (y + dy + ny * (z + dz))], 1)
            }
            return r
        }
        for j in mesh.vertices.indices where mesh.vertices[j].color.w < 0.3 {
            let p = mesh.vertices[j].position.xyz, n = mesh.vertices[j].normal.xyz
            var ao = sample(p + n * (cell * 1.7)) * 0.45 + sample(p + n * (cell * 2.6)) * 0.35 + sample(p + n * (cell * 3.6)) * 0.3
            if ground > 0 { ao = max(ao, 0.75 * (1 - smoothstep01(p.y / ground)) * (n.y > 0.7 ? 0.5 : 1)) }
            mesh.vertices[j].color *= Vec4(lerp(Vec3(repeating: 1), shade, clamp(ao * 1.3, 0, 1) * strength), 1)
        }
    }
    /// Drops slivers and gives any triangle whose shared normals disagree with its face its own flat corner, so shading is always consistent.
    mutating func seal() {
        var kept: [UInt32] = []; kept.reserveCapacity(mesh.indices.count)
        var i = 0
        while i + 2 < mesh.indices.count {
            var t = [mesh.indices[i], mesh.indices[i + 1], mesh.indices[i + 2]]; i += 3
            let p = t.map { mesh.vertices[Int($0)].position.xyz }, c = simd_cross(p[1] - p[0], p[2] - p[0])
            if simd_length_squared(c) < 2e-12 { continue }
            let n = c.unit
            for k in 0..<3 where simd_dot(n, mesh.vertices[Int(t[k])].normal.xyz) < 0.05 {
                var v = mesh.vertices[Int(t[k])]; v.normal = Vec4(n, v.normal.w)
                t[k] = UInt32(mesh.vertices.count); mesh.vertices.append(v)
            }
            kept += t
        }
        mesh.indices = kept
    }
}
nonisolated extension Sdf {
    /// Walks from outside along `dir` to the surface; returns a frame whose -Z points out of it (for pinning faces onto bodies).
    static func pin(_ from: Vec3, _ dir: Vec3, _ sdf: (Vec3) -> Float) -> simd_float4x4 {
        var p = from; let d = dir.unit
        for _ in 0..<48 { let s = sdf(p); if s < 0.001 { break }; p += d * s * 0.8 }
        let e: Float = 0.01, n = Vec3(sdf(p + Vec3(e, 0, 0)) - sdf(p - Vec3(e, 0, 0)), sdf(p + Vec3(0, e, 0)) - sdf(p - Vec3(0, e, 0)), sdf(p + Vec3(0, 0, e)) - sdf(p - Vec3(0, 0, e))).unit
        let z = -n, x = simd_cross(.up, z).unit, y = simd_cross(z, x)
        return simd_float4x4(columns: (Vec4(x, 0), Vec4(y, 0), Vec4(z, 0), Vec4(p, 1)))
    }
}
