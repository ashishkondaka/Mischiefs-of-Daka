import Foundation
import simd

/// A level timber deck; `c.y` is the walkable top. Local x / z turn with `yaw`.
struct Deck {
    var c: Vec3, size: Vec2, yaw: Float = 0
    init(_ c: Vec3, _ w: Float, _ d: Float, yaw: Float = 0) { self.c = c; size = Vec2(w, d); self.yaw = yaw }
    func at(_ x: Float, _ z: Float) -> Vec2 { simd_float4x4.trs(c, yaw: yaw).point(Vec3(x, 0, z)).xz }
    /// Where a line from the centre to `target` leaves the deck, pulled `inset` metres back.
    func edge(toward target: Vec2, inset: Float = 0) -> Vec2 {
        let d = target - c.xz, u = simd_normalize(d), r = yawRight(yaw).xz, f = yawForward(yaw).xz
        let reach = min(size.x * 0.5 / max(abs(simd_dot(u, r)), 1e-4), size.y * 0.5 / max(abs(simd_dot(u, f)), 1e-4))
        return c.xz + u * (reach - inset)
    }
}

/// Carpentry and geology of the sky harbour.
extension TerrainKit {
    /// Planks, edge beams and joists over a plain slab of collision; piles of `legs` metres below.
    mutating func deck(_ d: Deck, tint: Vec3 = Tar.plank, across: Bool = false, legs: Float = 2.4) {
        let m = simd_float4x4.trs(d.c, yaw: d.yaw), w = across ? d.size.y : d.size.x, l = across ? d.size.x : d.size.y, turn = m * (across ? .rotY(.pi / 2) : .identity)
        var slab = MeshBuilder(); slab.box(Vec3(d.size.x, 0.4, d.size.y), bevel: 0, .init(.zero, .wood), m * .translation(Vec3(0, -0.2, 0))); addCollider(slab.mesh)
        var b = MeshBuilder()
        let rows = max(Int((w / 0.40).rounded()), 1), pitch = w / Float(rows)
        for i in 0..<rows {
            var z = -l / 2, k = 0
            while z < l / 2 - 0.05 {
                var run = rng.range(3.4, 7.4); if l / 2 - z - run < 1.4 { run = l / 2 - z }
                let h = Noise.hash(Int32(i), Int32(k), Int32(d.c.x)), worn: Float = h > 0.93 ? 0.55 : 1
                plank(&b, Vec3((Float(i) + 0.5) * pitch - w / 2, -0.012 * h, z + run / 2), Vec2(pitch - 0.035, run - 0.03), tint * ((0.72 + 0.44 * h) * worn), turn)
                z += run; k += 1
            }
        }
        let beam = MeshBuilder.Paint(Tar.beam, .wood), pitchy = MeshBuilder.Paint(Tar.pitch, .wood)
        for s in [Float(-1), 1] {
            b.box(Vec3(d.size.x + 0.36, 0.42, 0.20), bevel: 0.03, beam, m * .translation(Vec3(0, -0.24, s * (d.size.y / 2 + 0.08))))
            b.box(Vec3(0.20, 0.42, d.size.y + 0.36), bevel: 0.03, beam, m * .translation(Vec3(s * (d.size.x / 2 + 0.08), -0.24, 0)))
        }
        b.box(Vec3(d.size.x - 0.1, 0.02, d.size.y - 0.1), bevel: 0, .init(Tar.pitch * 0.6, .wood), m * .translation(Vec3(0, -0.10, 0)))
        // Piles round the rim, braced crosswise.
        if legs > 0 { for side in 0..<4 {
            let along = side % 2 == 0 ? d.size.x : d.size.y, out = (side % 2 == 0 ? d.size.y : d.size.x) / 2 - 0.25, n = max(Int(along / 3.4), 1), r = m * .rotY(Float(side) * .pi / 2)
            for i in 0..<n {
                let x = (Float(i) + 0.5) / Float(n) * along - along / 2, next = x + along / Float(n)
                b.cylinder(bottom: 0.20, top: 0.17, height: legs + 0.4, segments: 7, pitchy, r * .translation(Vec3(x, -legs - 0.3, out)))
                if i < n - 1 { b.strut(Vec3(x, -0.5, out), Vec3(next, -legs + 0.2, out), 0.11, beam, r) }
            }
        } }
        addVisual(b.mesh)
        keepOut.append(Vec3(d.c.x, d.c.z, max(d.size.x, d.size.y) / 2))
    }
    /// A cleated plank way up from `a` to the edge of a higher deck at `b`.
    mutating func gangway(_ a: Vec3, _ b: Vec3, width w: Float = 2.2, tint: Vec3 = Tar.plankPale) {
        let d = b - a, l = d.length, m = simd_float4x4.trs((a + b) / 2, yaw: yawOf(d)) * .rotX(asin(d.y / l))
        var slab = MeshBuilder(); slab.box(Vec3(w, 0.2, l + 0.3), bevel: 0, .init(.zero, .wood), m * .translation(Vec3(0, -0.1, 0))); addCollider(slab.mesh)
        var v = MeshBuilder(); let n = max(Int(w / 0.42), 2), p = w / Float(n)
        for i in 0..<n { v.box(Vec3(p - 0.04, 0.09, l + 0.24), bevel: 0.012, .init(tint * rng.range(0.8, 1.08), .wood), m * .translation(Vec3((Float(i) + 0.5) * p - w / 2, -0.045, 0))) }
        for i in 0..<Int(l / 0.7) { v.box(Vec3(w - 0.3, 0.05, 0.09), bevel: 0.01, .init(Tar.beam, .wood), m * .translation(Vec3(0, 0.02, l / 2 - 0.5 - Float(i) * 0.7))) }
        for s in [Float(-1), 1] { v.box(Vec3(0.12, 0.24, l), bevel: 0.02, .init(Tar.beam, .wood), m * .translation(Vec3(s * (w / 2 - 0.12), -0.2, 0))) }
        addVisual(v.mesh)
    }
    /// Top and two long sides only: nobody sees the rest.
    private func plank(_ b: inout MeshBuilder, _ p: Vec3, _ s: Vec2, _ color: Vec3, _ t: simd_float4x4) {
        let x = s.x / 2, z = s.y / 2, e: Float = 0.03, top = MeshBuilder.Paint(color, .wood), side = MeshBuilder.Paint(color * 0.45, .wood); var m = MeshData()
        func quad(_ q: [Vec3], _ n: Vec3, _ paint: MeshBuilder.Paint) { let i = UInt32(m.vertices.count); m.vertices += q.map { MeshBuilder.vertex(p + $0, n, paint) }; m.indices += [i, i + 1, i + 2, i, i + 2, i + 3] }
        quad([Vec3(-x + e, 0, z), Vec3(x - e, 0, z), Vec3(x - e, 0, -z), Vec3(-x + e, 0, -z)], .up, top)
        quad([Vec3(x - e, 0, z), Vec3(x, -0.07, z), Vec3(x, -0.07, -z), Vec3(x - e, 0, -z)], Vec3(0.8, 0.6, 0), side)
        quad([Vec3(-x, -0.07, z), Vec3(-x + e, 0, z), Vec3(-x + e, 0, -z), Vec3(-x, -0.07, -z)], Vec3(-0.8, 0.6, 0), side)
        b.add(m, t)
    }

    /// Sea stack of six-sided basalt columns standing in the clouds. `top` is where the middle ends; columns step down around it.
    mutating func stack(_ top: Vec3, radius: Vec2, foot: Float = -26, column r: Float = 1.05, skirt: Float = 3.2, ragged: Float = 0.5, hollow: Bool = true, tint: Vec3 = Vec3(1, 1, 1)) {
        var m = MeshBuilder(); let nx = Int((radius.x + skirt) / (1.5 * r)) + 1, nz = Int((radius.y + skirt) / (1.732 * r)) + 1
        for i in -nx...nx { for j in -nz...nz {
            let p = Vec2(Float(i) * 1.5 * r, (Float(j) + (i & 1 == 0 ? 0 : 0.5)) * 1.732 * r), e = simd_length(p / radius), off = max(e - 1, 0) * radius.min()
            let h = Noise.hash(Int32(i), Int32(j), Int32(top.x + top.z))
            guard off < skirt, !hollow || e > 0.42, off < 0.01 || h > 0.18 else { continue }
            let y = top.y - ragged * h - (off > 0 ? 0.8 + off * (1.1 + 2.6 * h) : 0), low = foot + 6 * off * h
            guard y > low + 1 else { continue }
            let tone = (lerp(Vec3(0.215, 0.235, 0.27), Vec3(0.36, 0.35, 0.35), h) + (off > 0.01 ? Vec3(0.02, 0.03, 0.0) : .zero)) * tint, c = top.xz + p
            let ring = (0..<6).map { k -> Vec3 in let a = Float(k) * .pi / 3; return Vec3(c.x + cos(a) * r * 0.985, y + 0.10 * cos(a - h * 9), c.y + sin(a) * r * 0.985) }
            var d = MeshData()
            for k in 0..<6 {
                let a = ring[k], b = ring[(k + 1) % 6], n = Vec3(cos((Float(k) + 0.5) * .pi / 3), 0, sin((Float(k) + 0.5) * .pi / 3)), i0 = UInt32(d.vertices.count)
                for (yy, shade) in [(Float.infinity, Float(1)), (low, 0.32)] { for q in [a, b] { d.vertices.append(MeshBuilder.vertex(Vec3(q.x, min(q.y, yy), q.z), n, .init(tone * shade, .stone))) } }
                d.indices += [i0, i0 + 1, i0 + 3, i0, i0 + 3, i0 + 2]
            }
            let i0 = UInt32(d.vertices.count), cap = lerp(tone * 1.35, Vec3(0.42, 0.45, 0.30) * tint, smoothstep01(h * 1.6 - 0.5) * 0.55)
            d.vertices += ring.map { MeshBuilder.vertex($0, .up, .init(cap, .stone)) }
            for k in 1..<UInt32(5) { d.indices += [i0, i0 + k + 1, i0 + k] }
            m.add(d)
        } }
        addVisual(m.mesh)
        guard !hollow else { return }                                      // what carries a deck is never reached
        var c = MeshBuilder(); c.cylinder(bottom: 1, top: 1, height: top.y - ragged * 0.5 - foot, segments: 10, .init(.zero), .trs(Vec3(top.x, foot, top.z), yaw: 0, scale: Vec3(radius.x + 0.4 * r, 1, radius.y + 0.4 * r)))
        addCollider(c.mesh)
    }

    /// Hanging bridge whose planks and ropes move in the wind; what one stands on does not.
    mutating func ropeBridge(from a: Vec3, to b: Vec3, width: Float = 2.4, sag: Float = 0.5) {
        let d = (b - a).flat, n = max(Int(d.length / 0.42), 4), side = simd_cross(d.unit, .up)
        func at(_ t: Float) -> Vec3 { lerp(a, b, t) - Vec3(0, sag * 4 * t * (1 - t), 0) }
        var walk = MeshData()
        for i in 0...12 { let p = at(Float(i) / 12); for s in [Float(-1), 1] { walk.vertices.append(MeshBuilder.vertex(p + side * (s * width / 2), .up, .init(.zero))) } }
        for i in 0..<UInt32(12) { let q = i * 2; walk.indices += [q, q + 1, q + 3, q, q + 3, q + 2] }
        addCollider(walk)
        var m = MeshBuilder()
        for i in 0..<n {
            let t = (Float(i) + 0.5) / Float(n), h = Noise.hash(Int32(i), Int32(a.x), 3), k = 0.10 * sin(t * .pi)
            m.box(Vec3(width - 0.12 * h, 0.07, 0.35), bevel: 0.015, .init(Tar.plankPale * (0.68 + 0.4 * h), .wood, sway: k), .trs(at(t) - Vec3(0, 0.04, 0), yaw: yawOf(d) + 0.05 * (h - 0.5)))
        }
        for s in [Float(-1), 1] {
            let o = side * (s * width / 2), rope = Tar.rope * 0.9
            m.tube((0...10).map { at(Float($0) / 10) + o - Vec3(0, 0.08, 0) }, radii: [0.045], segments: 5, .init(rope, .fabric, sway: 0.08))
            m.tube((0...10).map { let t = Float($0) / 10; return at(t) + o + Vec3(0, 1.05 - 0.25 * sin(t * .pi), 0) }, radii: [0.045], segments: 5, .init(rope, .fabric, sway: 0.16))
            for i in 1..<max(Int(d.length / 1.1), 2) { let t = Float(i) / Float(max(Int(d.length / 1.1), 2)); m.rope(at(t) + o, at(t) + o + Vec3(0, 1.05 - 0.25 * sin(t * .pi), 0), 0.02, sway: 0.12, rope) }
            for p in [a, b] {
                m.cylinder(bottom: 0.17, top: 0.13, height: 2.0, segments: 7, .init(Tar.beam, .wood), .translation(p + o - Vec3(0, 0.6, 0)))
                m.ring(0.16, 0.045, segments: 10, sides: 4, .init(rope, .fabric), .translation(p + o + Vec3(0, 0.95, 0)))
                blocker(p + o, bottom: 0.17, top: 0.15, height: 1.3)
            }
        }
        addVisual(m.mesh)
    }

    /// Posts with two sagging ropes along an edge.
    mutating func railing(_ a: Vec3, _ b: Vec3) {
        let d = b - a, n = max(Int((d.length / 2.4).rounded()), 1); var m = MeshBuilder()
        for i in 0...n {
            let p = lerp(a, b, Float(i) / Float(n)), h = Noise.hash(Int32(p.x * 3), Int32(p.z * 3), 1)
            m.box(Vec3(0.17, 1.3, 0.17), bevel: 0.03, .init(Tar.beam * (0.9 + 0.3 * h), .wood), .translation(p + Vec3(0, 0.45, 0)) * .rotZ((h - 0.5) * 0.08))
            if i < n { let q = lerp(a, b, Float(i + 1) / Float(n)); for y in [Float(0.55), 0.98] { m.rope(p + Vec3(0, y, 0), q + Vec3(0, y, 0), sag: 0.10, 0.028, sway: 0.05) } }
        }
        addVisual(m.mesh)
        blocker(box: Vec3(0.2, 1.1, d.length), at: lerp(a, b, 0.5), yaw: yawOf(d))
    }
    /// Iron-capped mooring post, with a turn of rope.
    mutating func bollard(_ p: Vec2) {
        let q = on(p); var m = MeshBuilder()
        m.lathe([Vec2(0.20, -0.1), Vec2(0.17, 0.45), Vec2(0.25, 0.52), Vec2(0.25, 0.60), Vec2(0.12, 0.68), Vec2(0, 0.69)], segments: 10, .init(Pal.iron * 0.8, .metal), .translation(q))
        for i in 0..<3 { m.ring(0.20, 0.04, segments: 10, sides: 4, .init(Pal.rope * 0.75, .fabric), .translation(q + Vec3(0, 0.14 + 0.08 * Float(i), 0))) }
        addVisual(m.mesh); blocker(q, bottom: 0.22, top: 0.22, height: 0.65)
    }
    /// Lamp on a post, hanging towards `toward`.
    mutating func dockLamp(_ p: Vec2, toward: Vec2, below: Float, glow: Float = 1) {
        let q = on(p, below: below), yaw = yawOf(Vec3(toward.x - p.x, 0, toward.y - p.y))
        fit(.dockLamp, q, yaw: yaw)
        light(q + Vec3(0, 2.4, 0) + yawForward(yaw) * 0.6, radius: 7, color: Vec3(2.6, 1.45, 0.52) * glow)
    }
    /// A harbour part with its own collision, set down exactly at `p`.
    mutating func fit(_ id: MeshID, _ p: Vec3, yaw: Float = 0, scale s: Float = 1, tint: Vec3 = Vec3(1, 1, 1)) { fit(id, .trs(p, yaw: yaw, scale: Vec3(repeating: s)), tint: tint) }
    mutating func fit(_ id: MeshID, _ m: simd_float4x4, tint: Vec3 = Vec3(1, 1, 1)) {
        prop(id, m, tint: tint)
        if let solid = MeshLibrary.harbourSolid(id) { var o = MeshData(); o.append(solid, m); addCollider(o) }
    }
    /// A house on the floor at `p`, door to `facing`, with light on its doorstep.
    mutating func house(_ id: MeshID, _ p: Vec2, facing: Vec2, below: Float, scale s: Float = 1, tint: Vec3 = Vec3(1, 1, 1)) {
        let yaw = yawOf(Vec3(facing.x - p.x, 0, facing.y - p.y)), q = on(p, below: below)
        fit(id, q, yaw: yaw, scale: s, tint: tint); keepOut.append(Vec3(p.x, p.y, 3.4 * s))
        light(q + Vec3(0, 1.9, 0) + yawForward(yaw) * 3.4 * s, radius: 7.5, color: Vec3(2.6, 1.4, 0.5))
    }
    /// Great ship at her ropes: the open deck lies at height `p.y`; lines run to `posts`.
    mutating func moored(_ p: Vec3, yaw: Float, scale s: Float = 1, posts: [Vec3] = [], tint: Vec3 = Vec3(1, 1, 1)) {
        let m = simd_float4x4.trs(p + Vec3(0, 7.2 * s, 0), yaw: yaw, scale: Vec3(repeating: s))
        fit(.greatShip, m, tint: tint)
        var b = MeshBuilder()
        for (i, q) in posts.enumerated() { b.rope(m.point(Vec3(i % 2 == 0 ? -1.7 : 1.7, -6.9, i < 2 ? -4.6 : 4.8)), q, sag: 0.5, 0.045, sway: 0.1) }
        addVisual(b.mesh)
        light(m.point(Vec3(0, -5.6, 0.5)), radius: 11 * s, color: Vec3(2.0, 1.1, 0.42)); light(m.point(Vec3(0, -12, 0)), radius: 13 * s, color: Vec3(0.34, 0.40, 0.52))
    }
    /// A dry salt pan: a pale crust, cracked into plates, dirty and thin towards its rim. Lies a finger above level ground.
    mutating func salt(_ c: Vec3, radius r: Vec2, seed: Float = 4) {
        let step: Float = 1.15, nx = Int(r.x / step) + 1, nz = Int(r.y / step) + 1; var m = MeshData(), at: [SIMD2<Int32>: UInt32] = [:]
        func edge(_ p: Vec2) -> Float { simd_length((p - c.xz) / r) + 0.10 * Noise.value(Vec3(p.x * 0.11, seed, p.y * 0.11)) + 0.05 * Noise.value(Vec3(p.x * 0.4, seed, p.y * 0.4)) }
        /// Distance between the two nearest seeds of a jittered grid: small on the cracks.
        func crack(_ p: Vec2) -> (gap: Float, cell: Float) {
            let g = p / 4.2, b = SIMD2(floor(g.x), floor(g.y)); var a = (Float.infinity, Float.infinity, Float(0))
            for i in -1...1 { for j in -1...1 {
                let k = b + SIMD2(Float(i), Float(j)), h = Noise.hash(Int32(k.x), Int32(k.y), 7), d = simd_distance(g, k + Vec2(0.5 + 0.8 * (h - 0.5), 0.5 + 0.8 * (Noise.hash(Int32(k.x), Int32(k.y), 8) - 0.5)))
                if d < a.0 { a = (d, a.0, h) } else if d < a.1 { a.1 = d }
            } }
            return (a.1 - a.0, a.2)
        }
        func vertex(_ i: Int, _ j: Int) -> UInt32? {
            let key = SIMD2(Int32(i), Int32(j)); if let v = at[key] { return v }
            let jitter = Vec2(Noise.hash(key.x, key.y, 21) - 0.5, Noise.hash(key.x, key.y, 22) - 0.5) * 0.6, p = c.xz + (Vec2(Float(i), Float(j)) + jitter) * step, e = edge(p)
            guard e < 1 else { return nil }
            let k = crack(p), rim = smoothstep01((e - 0.70) / 0.3), line = 1 - smoothstep01(k.gap / 0.16)
            let color = lerp(lerp(Vec3(0.60, 0.585, 0.56) * (0.90 + 0.14 * k.cell), Vec3(0.43, 0.40, 0.385), line * 0.75), theme.path * 0.92, rim * 0.85)
            m.vertices.append(MeshBuilder.vertex(Vec3(p.x, c.y + 0.035 * (1 - smoothstep01((e - 0.88) / 0.12)) - 0.012, p.y), (Vec3(jitter.x, 5, jitter.y)).unit, .init(color, .matte)))
            at[key] = UInt32(m.vertices.count - 1); return at[key]
        }
        for i in -nx..<nx { for j in -nz..<nz {
            guard let a = vertex(i, j), let b = vertex(i + 1, j), let d = vertex(i, j + 1), let e = vertex(i + 1, j + 1) else { continue }
            m.indices += [a, d, e, a, e, b]
        } }
        addVisual(m)
        for i in -nx...nx { for j in -nz...nz where (i + j) % 2 == 0 { let p = c.xz + Vec2(Float(i), Float(j)) * step; if edge(p) < 0.93 { keepOut.append(Vec3(p.x, p.y, 1.3)) } } }
    }
    /// Cloth strung between masts over a stretch of deck: patched, sagging, alive in the wind.
    mutating func awning(_ a: Vec3, _ b: Vec3, _ c: Vec3, _ d: Vec3, seed: Int32, foot: Float, dark: Float = 1) {
        var m = MeshBuilder()
        m.cloth(a, b, c, d, belly: -0.55, sway: 0.35, cells: 8, color: { MeshLibrary.patchwork($0, 4, 3, seed: seed) * dark })
        for p in [a, b, c, d] {
            let q = Vec3(p.x, foot, p.z); m.cylinder(bottom: 0.13, top: 0.09, height: p.y - foot + 0.5, segments: 7, .init(Tar.beam, .wood), .translation(q)); blocker(q, bottom: 0.14, top: 0.14, height: 2.4)
        }
        addVisual(m.mesh)
    }
    /// A piece of storm coast: a level top on sheer walls that go down into the cloud, with basalt breaking out of them.
    @discardableResult mutating func headland(_ i: Isle, clusters n: Int) -> Isle {
        isle(i)
        for k in 0..<n {
            let a = (Float(k) + rng.range(0.1, 0.9)) / Float(n) * 2 * .pi, r = rng.range(1.4, 2.8), p = i.center.xz + Vec2(cos(a), sin(a)) * (i.rim(a) + 0.4)
            stack(Vec3(p.x, i.center.y - rng.range(1.8, 8), p.y), radius: Vec2(r, r * rng.range(0.7, 1.2)), column: 1.1, skirt: 2.6, ragged: 1.6, hollow: false)
        }
        return i
    }
    /// A pier to ride on: loose planks over three beams, posts and a slack rope on both sides. One surface to stand on.
    mutating func boardwalk(_ r: RideRoad) {
        open(r)
        var m = MeshBuilder(), solid = MeshData(); let w = r.width + 0.3, flat = simd_float4x4.identity
        var i = 0, along: Float = 0.1
        while i < r.line.count - 1 {
            let a = r.line[i], b = r.line[i + 1], len = simd_distance(a, b), d = (b - a).unit
            while along < len {
                let u = along / len, right = simd_normalize(lerp(r.right(at: i), r.right(at: i + 1), u)), up = simd_cross(right, d).unit, h = rng.range(0, 1), shift = right * rng.range(-0.06, 0.06)
                let t = simd_float4x4(columns: (Vec4(d, 0), Vec4(up, 0), Vec4(right, 0), Vec4(lerp(a, b, u) + shift - up * (0.015 * h), 1)))
                plank(&m, .zero, Vec2(0.54, w * (0.985 + 0.03 * h)), theme.wood * (h > 0.94 ? 0.6 : 0.76 + 0.36 * h), t); along += 0.58
            }
            along -= len; i += 1
        }
        for s in [Float(-1), 0, 1] { m.tube(stride(from: 0, to: r.line.count, by: 2).map { r.line[$0] + r.right(at: $0) * (s * w * 0.40) - Vec3(0, 0.30, 0) }, radii: [0.18], segments: 4, .init(Tar.beam, .wood), flat) }
        let n = max(Int(r.length / 6), 1), post = (0...n).map { min($0 * (r.line.count - 1) / n, r.line.count - 1) }
        for s in [Float(-1), 1] {
            let feet = post.map { r.line[$0] + r.right(at: $0) * (s * (w * 0.5 + 0.1)) }
            for (k, p) in feet.enumerated() {
                m.box(Vec3(0.2, 1.9, 0.2), bevel: 0, .init(Tar.beam, .wood), .translation(p + Vec3(0, 0.1, 0)) * .rotY(Float(k)))
                if k > 0 { m.rope(feet[k - 1] + Vec3(0, 0.92, 0), p + Vec3(0, 0.92, 0), sag: 0.2, 0.035, sway: 0.1) }
            }
        }
        addVisual(m.mesh)
        for k in r.line.indices { for s in [Float(-1), 1] { solid.vertices.append(MeshBuilder.vertex(r.line[k] + r.right(at: k) * (s * w * 0.5), .up, .init(theme.wood, .wood))) } }
        for k in 0..<UInt32(r.line.count - 1) { let q = k * 2; solid.indices += [q, q + 1, q + 3, q, q + 3, q + 2] }
        addCollider(solid)
    }
    /// Legs under a boarded road, down into the cloud; none where rock is already close below.
    mutating func trestles(under r: RideRoad, every gap: Float) {
        for i in marks(r, gap) {
            let p = r.line[i]; if let g = ground.sample(p.xz, below: p.y - 1.5), g.y > p.y - 9 { continue }
            prop(.pierTrestle, .trs(p - Vec3(0, 0.45, 0), yaw: yawOf(r.line[i + 1] - p)))
        }
    }
    /// Sea stacks that carry a road of rock.
    mutating func pillars(under r: RideRoad, every gap: Float) {
        for i in marks(r, gap) {
            let p = r.line[i]; if let g = ground.sample(p.xz, below: p.y - 9), g.y > p.y - 14 { continue }
            stack(p - Vec3(0, 3.4, 0), radius: Vec2(1.7, 1.7), column: 1.2, skirt: 2.4, ragged: 1.4, hollow: false)
        }
    }
    private func marks(_ r: RideRoad, _ gap: Float) -> [Int] {
        let n = max(Int(r.length / gap), 1); return (0..<n).map { min(Int((Float($0) + 0.5) / Float(n) * Float(r.line.count - 1)), r.line.count - 2) }
    }
}
