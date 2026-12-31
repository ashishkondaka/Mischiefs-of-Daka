import Foundation
import simd

/// Colours of Galehitch: tarred timber, slate, patched sailcloth, a little brass.
nonisolated enum Tar {
    static let plank = Pal.hex(0x85705A), plankPale = Pal.hex(0xA08D72), beam = Pal.hex(0x4A3C33), pitch = Pal.hex(0x2F2A2C)
    static let slate = Pal.hex(0x5A605F), rust = Pal.hex(0x744538), ochre = Pal.hex(0x8F7750), sail = Pal.hex(0xB3A88F), teal = Pal.hex(0x3E5353)
    static let lamp = Pal.hex(0xFFC46A), lime = Pal.hex(0xA8A192), brass = Pal.hex(0xA98046), iron = Pal.hex(0x4B4E57), rope = Pal.hex(0xA8956F)
    static let timber = MeshBuilder.Paint(beam, .wood), black = MeshBuilder.Paint(pitch, .wood), brassy = MeshBuilder.Paint(brass, .metal), irony = MeshBuilder.Paint(iron, .metal), line = MeshBuilder.Paint(rope, .fabric)
    /// Stone of the storm coast.
    static let rock = Pal.hex(0x5F5C5A), rockPale = Pal.hex(0x7E776D), rockDark = Pal.hex(0x3D3C42), lichen = Pal.hex(0x7B7C52)
}

/// Shape of a clinker hull along Z, bow at -Z, keel at y 0. `u` runs from stern (-1) to bow (+1), `v` from keel (0) to rail (1).
nonisolated struct HullForm {
    var half: Float, beam: Float, height: Float
    func wide(_ u: Float) -> Float { beam * pow(max(1 - pow(abs(u - 0.06) / (u > 0.06 ? 0.94 : 1.06), 2.5), 0), 0.6) + 0.04 }
    func skin(_ u: Float, _ v: Float, inset: Float = 0) -> Vec3 {
        let a = v * .pi / 2, top = height * (1 + 0.24 * u * u + max(u - 0.5, 0) * 0.35), k = height * 0.6 * pow(abs(u), 3.4), c = pow(max(cos(a), 0), 0.72)
        return Vec3(pow(sin(a), 0.86) * max(wide(u) - inset, 0.02), lerp(top, k + inset, c), -u * half)
    }
}

nonisolated extension MeshBuilder {
    /// Squared timber from `a` to `b`.
    mutating func strut(_ a: Vec3, _ b: Vec3, _ w: Float, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        let d = b - a, l = d.length; guard l > 0.01 else { return }
        box(Vec3(w, l, w), bevel: w > 0.16 ? w * 0.13 : 0, paint, t * .translation((a + b) * 0.5) * .alignUp(d / l))
    }
    /// Rope that hangs `sag` metres in the middle.
    mutating func rope(_ a: Vec3, _ b: Vec3, sag: Float = 0, _ r: Float = 0.03, sway: Float = 0, _ color: Vec3 = Tar.rope, _ t: simd_float4x4 = .identity) {
        let n = sag > 0 ? 7 : 1
        tube((0...n).map { let u = Float($0) / Float(n); return lerp(a, b, u) - Vec3(0, sag * 4 * u * (1 - u), 0) }, radii: [r], segments: 5, .init(color, .fabric, sway: sway), t)
    }
    /// Clinker-built hull (see `HullForm`), both faces. `cut` keeps only a part from stern (-1) to bow (+1); `torn` makes ragged ends there.
    /// `colors` run from keel to rail. `gap` leaves planking out: (side -1 or +1, strake, u).
    mutating func hull(half: Float, beam: Float, height: Float, strakes: Int = 8, steps: Int = 20, cut: ClosedRange<Float> = -1...1, torn: Bool = false, colors: [Vec3], surface: Surface = .matte, rail: Bool = true, worn: Bool = false, _ t: simd_float4x4 = .identity, gap: ((Float, Int, Float) -> Bool)? = nil) {
        let form = HullForm(half: half, beam: beam, height: height)
        for s in [Float(-1), 1] { for p in 0..<strakes {
            let v0 = Float(p) / Float(strakes), v1 = min(Float(p + 1) / Float(strakes) + 0.015, 1), h = Noise.hash(Int32(p), Int32(s), Int32(strakes)), h2 = Noise.hash(Int32(p), Int32(s), 77)
            let paint = Paint(colors[min(p * colors.count / strakes, colors.count - 1)] * (0.80 + 0.30 * h), surface)
            let lo = torn && cut.lowerBound > -1 ? cut.lowerBound + 0.09 * h : cut.lowerBound, hi = torn && cut.upperBound < 1 ? cut.upperBound - 0.09 * h2 : cut.upperBound
            func at(_ i: Int) -> Float { lerp(lo, hi, Float(i) / Float(steps)) }
            func corner(_ u: Float, _ v: Float, _ lift: Float) -> (Vec3, Vec3) { var q = form.skin(u, v); q.x *= s; let d = Vec3(q.x, (q.y - height) * 0.8, 0).unit; return (q + d * lift, d) }
            var start = 0
            while start < steps {                                            // one strip for every unbroken run of planking
                if gap?(s, p, (at(start) + at(start + 1)) * 0.5) == true { start += 1; continue }
                var end = start + 1; while end < steps, gap?(s, p, (at(end) + at(end + 1)) * 0.5) != true { end += 1 }
                for face in [Float(1), -1] {
                    let k = mark; var m = MeshData()
                    for i in start...end { for (v, lift) in [(v0, Float(0.05)), (v1, 0)] { let (q, d) = corner(at(i), v, face > 0 ? lift : lift - 0.10); m.vertices.append(Self.vertex(q, d * face, paint)) } }
                    if worn {                                                // single planks with butt joints, each weathered its own way
                        m.vertices = (start..<end).flatMap { i -> [Vertex] in
                            let tone = 0.84 + 0.28 * Noise.hash(Int32((i + p * 5) / 4), Int32(p), Int32(s) * 3 + 40), a = (i - start) * 2
                            return m.vertices[a..<a + 4].map { var v = $0; v.color *= Vec4(tone, tone, tone, 1); return v }
                        }
                    }
                    for i in 0..<UInt32(end - start) { let a = i * (worn ? 4 : 2), q: [UInt32] = [a, a + 2, a + 1, a + 1, a + 2, a + 3]; m.indices += s * face > 0 ? q : [q[0], q[2], q[1], q[3], q[5], q[4]] }
                    add(m, t); recomputeNormals(from: k)
                }
                for (i, z) in [(start, Float(1)), (end, -1)] where abs(at(i)) < 0.995 {      // sawn or broken plank ends
                    var m = MeshData(); let dark = Paint(paint.color * 1.25, surface)
                    for (v, l) in [(v0, Float(0.05)), (v1, 0), (v1, -0.10), (v0, -0.05)] { m.vertices.append(Self.vertex(corner(at(i), v, l).0, Vec3(0, 0, z), dark)) }
                    m.indices = s * z > 0 ? [0, 1, 2, 0, 2, 3] : [0, 2, 1, 0, 3, 2]; add(m, t)
                }
                start = end
            }
        } }
        if rail { for s in [Float(-1), 1] {
            tube((0...steps).map { var q = form.skin(lerp(cut.lowerBound + (torn ? 0.05 : 0), cut.upperBound - (torn ? 0.05 : 0), Float($0) / Float(steps)), 1); q.x *= s; return q + Vec3(0, 0.04, 0) }, radii: [0.09], segments: 6, .init(Tar.beam, .wood), t)
        } }
        for u in [Float(-1), 1] where u == (u < 0 ? cut.lowerBound : cut.upperBound) { limb((0...6).map { form.skin(u, Float($0) / 6) * Vec3(0, 1, 1) + Vec3(0, $0 == 6 ? 0.12 : 0, 0) }, [0.12], steps: 6, segments: 6, .init(Tar.beam, .wood), t) }      // stem and stern post
        limb((0...steps).map { form.skin(lerp(cut.lowerBound, cut.upperBound, Float($0) / Float(steps)), 0) - Vec3(0, 0.05, 0) }, [0.13], steps: steps, segments: 6, .init(Tar.pitch, .wood), t)
    }
    /// Curved frame timbers inside a hull.
    mutating func hullRib(_ form: HullForm, _ u: Float, sides: [Float] = [-1, 1], to top: Float = 1, _ w: Float = 0.10, _ paint: Paint, _ t: simd_float4x4 = .identity) {
        for s in sides { limb((0...7).map { var q = form.skin(u, 0.05 + (top - 0.05) * Float($0) / 7, inset: 0.20); q.x *= s; return q }, [w], steps: 7, segments: 6, paint, t) }
    }
    /// Planks lying side by side along Z, each along X, flat tops at y 0. `ragged` varies their length, `skip` leaves some out.
    mutating func deck(_ width: Float, _ length: Float, thick: Float = 0.12, _ color: Vec3, seed: Int32, ragged: Float = 0.10, bevel: Float = 0.02, _ t: simd_float4x4 = .identity, skip: (Int) -> Bool = { _ in false }) {
        let n = max(Int((length / 0.42).rounded()), 1), s = length / Float(n)
        for i in 0..<n where !skip(i) {
            let h = Noise.hash(Int32(i), seed, 1), g = Noise.hash(Int32(i), seed, 2)
            box(Vec3(width - ragged * h, thick, s * 0.955), bevel: bevel, .init(color * (0.78 + 0.34 * h), .wood), t * .translation(Vec3((g - 0.5) * ragged, -thick / 2, (Float(i) + 0.5) * s - length / 2)))
        }
    }
    /// Plank door on a wall that faces -Z, with frame, hinges, ring and doorstep; `t` = foot of the door on the wall.
    mutating func door(_ w: Float = 1.0, _ h: Float = 1.7, _ color: Vec3, pane: Bool = true, _ t: simd_float4x4) {
        for i in 0..<4 { let g = Noise.hash(Int32(i), 31, Int32(h * 9)); box(Vec3(w / 4 * 0.94, h, 0.08), bevel: 0.012, .init(color * (0.82 + 0.32 * g), .wood), t * .translation(Vec3((Float(i) - 1.5) * w / 4, h / 2 + 0.06, -0.06))) }
        for x in [-w / 2 - 0.08, w / 2 + 0.08] { box(Vec3(0.16, h + 0.1, 0.18), bevel: 0.02, Tar.timber, t * .translation(Vec3(x, h / 2 + 0.05, -0.08))) }
        box(Vec3(w + 0.52, 0.18, 0.24), bevel: 0.03, Tar.timber, t * .translation(Vec3(0, h + 0.17, -0.09)))
        for y in [Float(0.28), h - 0.22] { box(Vec3(w * 0.72, 0.07, 0.03), bevel: 0, Tar.irony, t * .translation(Vec3(-w * 0.12, y + 0.06, -0.11))) }
        ring(0.07, 0.014, segments: 10, sides: 4, Tar.brassy, t * .translation(Vec3(w * 0.34, h * 0.48, -0.125)) * .rotX(.pi / 2))
        box(Vec3(w + 0.3, 0.14, 0.42), bevel: 0.03, .init(Tar.rockPale * 0.8, .stone), t * .translation(Vec3(0, 0.02, -0.22)))
        if pane { box(Vec3(0.26, 0.26, 0.05), bevel: 0, .init(Tar.lamp, .glow, emissive: 0.8), t * .translation(Vec3(0, h * 0.78, -0.09))); for a in [Float(0), .pi / 2] { box(Vec3(0.34, 0.04, 0.05), bevel: 0, Tar.timber, t * .translation(Vec3(0, h * 0.78, -0.11)) * .rotZ(a)) } }
    }
    /// Shake roof with the ridge along Z: `w` across the eaves, `d` along the ridge, `h` high, eaves at y 0.
    mutating func shakes(_ w: Float, _ d: Float, _ h: Float, _ color: Vec3, seed: Int32, bare: Float = 0.05, _ t: simd_float4x4 = .identity) {
        let l = sqrt(w * w / 4 + h * h), tilt = atan2(h, w / 2), rows = Int(l / 0.50), cols = Int(d / 0.56)
        for s in [Float(-1), 1] {
            let face = t * .translation(Vec3(s * w / 2, 0, 0)) * .rotZ(-s * tilt) * .scale(Vec3(-s, 1, 1))      // x runs up the slope from the eave
            box(Vec3(l, 0.10, d - 0.10), bevel: 0, .init(Tar.beam * 0.7, .wood), face * .translation(Vec3(l / 2, -0.03, 0)))
            for r in 0..<rows { for c in 0..<cols {
                let a = Noise.hash(Int32(r), Int32(c), seed + Int32(s)), b = Noise.hash(Int32(c), Int32(r), seed + 40)
                if b < bare { continue }
                let x = (Float(r) + 0.5) * l / Float(rows), z = (Float(c) + 0.5 + (r % 2 == 0 ? 0.12 : -0.12)) * (d - 0.1) / Float(cols) - (d - 0.1) / 2
                box(Vec3(0.62, 0.05, d / Float(cols) * 0.93), bevel: 0, .init(color * (0.70 + 0.50 * a), .wood), face * .translation(Vec3(x - 0.04 + 0.05 * b, 0.075, z)) * .rotZ(-0.075))
            } }
            for z in [-d / 2, d / 2] { box(Vec3(l + 0.16, 0.24, 0.09), bevel: 0.02, Tar.timber, face * .translation(Vec3(l / 2 - 0.02, 0.0, z))) }
        }
        box(Vec3(0.24, 0.16, d + 0.24), bevel: 0.04, Tar.timber, t * .translation(Vec3(0, h + 0.10, 0)))
    }
    /// Boarded triangle under a gable, facing -Z.
    mutating func gable(_ w: Float, _ h: Float, _ color: Vec3, seed: Int32, _ t: simd_float4x4) {
        let n = max(Int(w / 0.68), 2) * 2, s = w / Float(n)                     // even, so that the peak falls between two boards
        for i in 0..<n {
            let x0 = Float(i) * s - w / 2 + 0.008, x1 = x0 + s - 0.016, g = Noise.hash(Int32(i), seed, 3), z = -0.05 - 0.03 * g, paint = Paint(color * (0.76 + 0.36 * g), .wood)
            func top(_ x: Float) -> Float { h * (1 - abs(x) / (w / 2)) }
            let q = [Vec3(x0, 0, z), Vec3(x1, 0, z), Vec3(x1, top(x1), z), Vec3(x0, top(x0), z)], back = q.map { Vec3($0.x, $0.y, 0.05) }
            var m = MeshData()
            for (f, nn) in [([q[0], q[3], q[2], q[1]], Vec3(0, 0, -1)), ([back[0], back[1], back[2], back[3]], Vec3(0, 0, 1)), ([q[0], back[0], back[3], q[3]], Vec3(-1, 0, 0)), ([q[1], q[2], back[2], back[1]], Vec3(1, 0, 0))] { let k = UInt32(m.vertices.count); for p in f { m.vertices.append(Self.vertex(p, nn, paint)) }; m.indices += [k, k + 1, k + 2, k, k + 2, k + 3] }
            add(m, t)
        }
    }
    /// Sewn gasbag along Z, nose at -Z: every panel its own piece of cloth, seams drawn in. `range` keeps a part of it (tail -1 ... nose 1).
    mutating func gasbag(_ half: Float, _ wide: Float, gores: Int = 16, bands: Int = 9, fine: (Int, Int) = (4, 3), full: Float = 0.56, seam: Float = 0.055, range: ClosedRange<Float> = -1...1, _ t: simd_float4x4 = .identity, tone: (Int, Int) -> Vec3) {
        func skin(_ a: Float, _ u: Float) -> Vec3 { let r = Self.bagRadius(u, wide, full) * (1 - seam * pow(abs(cos(a * Float(gores) / 2)), 5)); return Vec3(cos(a) * r, sin(a) * r, -u * half) }
        let w = UInt32(fine.0 + 1), s0 = acos(-range.lowerBound), s1 = acos(-range.upperBound)
        for j in 0..<bands { for g in 0..<gores {
            let c = tone(g, j); var m = MeshData()
            for y in 0...fine.1 { for x in 0...fine.0 {
                let u = -cos(lerp(s0, s1, (Float(j) + Float(y) / Float(fine.1)) / Float(bands))), a = (Float(g) + Float(x) / Float(fine.0)) / Float(gores) * 2 * .pi, e: Float = 0.02
                let nn = simd_cross(skin(a + e, u) - skin(a - e, u), skin(a, min(u + e, 1)) - skin(a, max(u - e, -1)))
                m.vertices.append(Self.vertex(skin(a, u), simd_dot(nn, Vec3(cos(a), sin(a), 0)) < 0 ? -nn.unit : nn.length > 1e-6 ? nn.unit : Vec3(0, 0, u > 0 ? -1 : 1), .init(c, .fabric)))
            } }
            for y in 0..<UInt32(fine.1) { for x in 0..<w - 1 { let q = y * w + x; m.indices += [q, q + 1, q + w + 1, q, q + w + 1, q + w] } }
            add(m, t)
        } }
    }
    static func bagRadius(_ u: Float, _ wide: Float, _ full: Float = 0.56) -> Float { wide * pow(max(1 - pow(abs(u + 0.08) / (u > -0.08 ? 1.08 : 0.92), 2.3), 0), full) }
    /// Knotted net between four corners, `gap` metres mesh, hanging `sag` in the middle.
    mutating func net(_ a: Vec3, _ b: Vec3, _ c: Vec3, _ d: Vec3, gap: Float = 0.22, sag: Float = 0.12, _ color: Vec3 = Tar.rope * 0.8, _ t: simd_float4x4 = .identity) {
        let nu = max(Int((b - a).length / gap), 2), nv = max(Int((d - a).length / gap), 2)
        func at(_ u: Float, _ v: Float) -> Vec3 { lerp(lerp(a, b, u), lerp(d, c, u), v) - Vec3(0, sag * 4 * u * (1 - u) * (0.4 + 0.6 * v) + 0.02 * sin(u * 23 + v * 17), 0) }
        for i in 0...nu { let u = Float(i) / Float(nu); tube((0...4).map { at(u, Float($0) / 4) }, radii: [i % nu == 0 ? 0.028 : 0.013], segments: 3, .init(color, .fabric), t) }
        for i in 0...nv { let v = Float(i) / Float(nv); tube((0...6).map { at(Float($0) / 6, v) }, radii: [i % nv == 0 ? 0.028 : 0.013], segments: 3, .init(color, .fabric), t) }
    }
    /// Nailed crate centred at the origin of `t`.
    mutating func crate(_ s: Vec3, _ color: Vec3, _ t: simd_float4x4) {
        box(s * 0.94, bevel: 0, .init(color * 0.72, .wood), t)
        for f in 0..<4 {
            let r = t * .rotY(Float(f) * .pi / 2), w = f % 2 == 0 ? s.x : s.z, d = f % 2 == 0 ? s.z : s.x
            for q in [Float(-0.5), 0.5] {
                box(Vec3(0.13, s.y, 0.07), bevel: 0, .init(color, .wood), r * .translation(Vec3(q * (w - 0.13), 0, -d * 0.48)))
                box(Vec3(w, 0.13, 0.07), bevel: 0, .init(color * 1.08, .wood), r * .translation(Vec3(0, q * (s.y - 0.13), -d * 0.485)))
            }
        }
        for q in [Float(-0.36), 0, 0.36] { box(Vec3(s.x * 0.96, 0.05, s.z * 0.27), bevel: 0, .init(color * (0.95 + 0.2 * q), .wood), t * .translation(Vec3(0, s.y * 0.48, q * s.z * 0.9))) }
    }
    /// Closes every harbour part: painterly variation, salt on what faces up, soft shade in corners.
    mutating func weathered(_ reach: Float = 0.5, ground: Float = 0, salt: Float = 0.22, _ strength: Float = 0.62) -> MeshBuilder {
        let pale = Self.linear(Tar.lime)
        for i in mesh.vertices.indices where mesh.vertices[i].color.w < 0.3 {
            let v = mesh.vertices[i], n = Noise.fbm(v.position.xyz * 0.8, octaves: 2), up = smoothstep01((v.normal.y - 0.5) / 0.45) * salt * (0.75 + n)
            mesh.vertices[i].color = Vec4(lerp(v.color.xyz * (1 + 0.16 * n), pale, clamp(up, 0, 1)), v.color.w)
        }
        occlude(reach, strength: strength, shade: Vec3(0.42, 0.38, 0.45), ground: ground)
        return self
    }
    /// Cloth between four corners, both faces, bulging along its normal; `sway` grows away from the first edge.
    mutating func cloth(_ a: Vec3, _ b: Vec3, _ c: Vec3, _ d: Vec3, belly: Float = 0.2, sway: Float = 0, cells: Int = 6, color: (Vec2) -> Vec3, _ t: simd_float4x4 = .identity) {
        let n = simd_cross(b - a, d - a).unit
        func at(_ u: Float, _ v: Float) -> Vec3 { lerp(lerp(a, b, u), lerp(d, c, u), v) + n * (belly * 4 * sin(u * .pi) * v * (1.1 - v)) }
        var m = MeshData(); let s = 1 / Float(cells)
        for j in 0..<cells { for i in 0..<cells {                            // every cell keeps its own colour: patches have edges
            let tone = color(Vec2((Float(i) + 0.5) * s, (Float(j) + 0.5) * s))
            for f in [Float(1), -1] {
                let q = UInt32(m.vertices.count)
                for (di, dj) in [(0, 0), (1, 0), (1, 1), (0, 1)] {
                    let u = Float(i + di) * s, v = Float(j + dj) * s, nn = simd_cross(at(u + 0.02, v) - at(u - 0.02, v), at(u, v + 0.02) - at(u, v - 0.02)).unit * f
                    m.vertices.append(Self.vertex(at(u, v) + nn * 0.012, nn, .init(tone, .fabric, sway: sway * v)))
                }
                m.indices += f > 0 ? [q, q + 1, q + 2, q, q + 2, q + 3] : [q, q + 2, q + 1, q, q + 3, q + 2]
            }
        } }
        add(m, t)
    }
    /// Hooded lamp hanging at `p`.
    mutating func hangingLamp(_ p: Vec3, _ s: Float = 1, _ t: simd_float4x4 = .identity) {
        let m = t * .translation(p) * .scale(s)
        lathe([Vec2(0, -0.36), Vec2(0.10, -0.35), Vec2(0.13, -0.18), Vec2(0.09, -0.04), Vec2(0, -0.03)], segments: 10, .init(Tar.lamp, .glow, emissive: 2.6), m)
        lathe([Vec2(0.0, -0.40), Vec2(0.13, -0.39), Vec2(0.12, -0.35), Vec2(0, -0.35)], segments: 10, .init(Pal.brassDark, .metal), m)
        lathe([Vec2(0.24, -0.10), Vec2(0.20, -0.03), Vec2(0.06, 0.05), Vec2(0.03, 0.13), Vec2(0, 0.14)], segments: 12, .init(Tar.brass, .metal), m)
    }
    /// Lit window with a sill, `w` wide and `h` tall, facing -Z; every pane has its own light. `shutters` hang open beside it.
    mutating func window(_ p: Vec3, _ w: Float, _ h: Float, glow: Float = 0.85, shutters: Vec3? = nil, _ t: simd_float4x4 = .identity) {
        let m = t * .translation(p), cols = w > 1.9 ? 4 : w > 1.1 ? 3 : 2
        for i in 0..<cols { for j in 0..<2 {
            let g = Noise.hash(Int32(i + Int(w * 10)), Int32(j), Int32(h * 10 + p.x * 3)), pw = w / Float(cols), ph = h / 2
            box(Vec3(pw, ph, 0.04), bevel: 0, .init(lerp(Pal.hex(0xB0672E), Pal.hex(0xE8A050), g), .glow, emissive: glow * (0.35 + 0.65 * g)), m * .translation(Vec3((Float(i) + 0.5) * pw - w / 2, (Float(j) - 0.5) * ph, 0)))
        } }
        for i in 0...cols { let edge = i % cols == 0; box(Vec3(edge ? 0.11 : 0.05, h + 0.1, edge ? 0.14 : 0.09), bevel: 0, Tar.timber, m * .translation(Vec3(Float(i) / Float(cols) * w - w / 2, 0, -0.02))) }
        box(Vec3(w + 0.1, 0.05, 0.09), bevel: 0, Tar.timber, m * .translation(Vec3(0, 0, -0.02)))
        box(Vec3(w + 0.26, 0.12, 0.17), bevel: 0.02, Tar.timber, m * .translation(Vec3(0, h / 2 + 0.05, -0.04)))
        box(Vec3(w + 0.30, 0.09, 0.26), bevel: 0.02, .init(Tar.plankPale, .wood), m * .translation(Vec3(0, -h / 2 - 0.05, -0.08)))
        if let c = shutters { for x in [Float(-1), 1] { for k in 0..<2 { box(Vec3(0.17, h + 0.04, 0.05), bevel: 0, .init(c * (k == 0 ? 0.9 : 1.08), .wood), m * .translation(Vec3(x * (w / 2 + 0.17 + 0.18 * Float(k)), 0, -0.05 - 0.02 * Float(k)))) }
            box(Vec3(0.36, 0.08, 0.04), bevel: 0, .init(c * 0.7, .wood), m * .translation(Vec3(x * (w / 2 + 0.26), h * 0.28, -0.11))) } }
    }
    /// Weatherboarded box standing on y 0.
    mutating func boards(_ size: Vec3, _ color: Vec3, seed: Int32, _ t: simd_float4x4 = .identity) {
        box(size - Vec3(0.12, 0, 0.12), bevel: 0, .init(color * 0.6, .wood), t * .translation(Vec3(0, size.y / 2, 0)))
        for (turn, w, d) in [(Float(0), size.x, size.z), (.pi / 2, size.z, size.x), (.pi, size.x, size.z), (-.pi / 2, size.z, size.x)] {
            let n = max(Int(w / 0.40), 3), s = w / Float(n)
            for i in 0..<n {
                let h = Noise.hash(Int32(i), seed, Int32(turn * 3)), out = 0.03 + 0.03 * Noise.hash(Int32(i), seed, 7 + Int32(turn))
                box(Vec3(s * 0.95, size.y - 0.06 * h, 0.08), bevel: 0, .init(color * (0.76 + 0.36 * h), .wood), t * .rotY(turn) * .translation(Vec3((Float(i) + 0.5) * s - w / 2, size.y / 2, -d / 2 + 0.04 - out)))
            }
        }
        for x in [-size.x / 2, size.x / 2] { for z in [-size.z / 2, size.z / 2] { box(Vec3(0.24, size.y + 0.05, 0.24), bevel: 0.03, .init(Tar.beam, .wood), t * .translation(Vec3(x, size.y / 2, z))) } }
    }
}

nonisolated extension MeshLibrary {
    private typealias T = simd_float4x4
    private static let beam = Tar.timber, pitch = Tar.black, brassy = Tar.brassy
    private static let hullPaint = [Tar.pitch, Tar.pitch, Tar.rust * 0.8, Tar.plank, Tar.plank, Tar.sail * 0.9, Tar.slate]

    /// Moored freight ship: ribbed, patched envelope with a gondola slung below.
    static func greatShip() -> MeshBuilder {
        var b = MeshBuilder()
        let half: Float = 13, wide: Float = 4.3, gores = 16
        func radius(_ u: Float) -> Float { MeshBuilder.bagRadius(u, wide) }
        func skin(_ a: Float, _ u: Float, _ lift: Float = 0) -> Vec3 { let r = radius(u) * (1 - 0.055 * pow(abs(cos(a * Float(gores) / 2)), 5)) + lift; return Vec3(cos(a) * r, sin(a) * r, -u * half) }
        b.gasbag(half, wide) { g, j in let h = Noise.hash(Int32(g), Int32(j), 5); return h > 0.92 ? Tar.ochre * 0.9 : h > 0.84 ? Tar.rust * 0.95 : h > 0.75 ? Tar.slate * 1.15 : Tar.sail * (0.70 + 0.36 * h) }
        b.blend(from: 0, Tar.beam) { p, _ in smoothstep01(0.4 - p.y * 0.35) * 0.30 }
        // Hoops, a net of ropes, nose cap.
        for u in [Float(-0.72), -0.42, -0.1, 0.24, 0.56, 0.82] { b.ring(radius(u) + 0.03, 0.07, segments: 40, sides: 5, .init(Tar.beam, .leather), .translation(Vec3(0, 0, -u * half)) * .rotX(.pi / 2)) }
        for i in 0..<8 { let a = (Float(i) + 0.5) / 8 * 2 * .pi; b.tube((0...14).map { skin(a, lerp(-0.93, 0.93, Float($0) / 14), 0.05) }, radii: [0.035], segments: 4, .init(Tar.rope * 0.6, .fabric)) }
        b.lathe([Vec2(0, 0.95), Vec2(0.5, 0.75), Vec2(1.15, 0.25), Vec2(1.55, -0.45), Vec2(1.5, -0.5)].reversed(), segments: 20, brassy, .translation(Vec3(0, 0, -half + 0.35)) * .rotX(-.pi / 2))
        // Tail fins of ribbed cloth.
        for i in 0..<4 {
            let m = T.translation(Vec3(0, 0, half * 0.70)) * .rotZ(Float(i) * .pi / 2 + .pi / 4)
            b.cloth(Vec3(2.0, 0, -2.6), Vec3(1.1, 0, 4.4), Vec3(4.6, 0, 5.2), Vec3(4.7, 0, 1.4), belly: 0.05, cells: 5, color: { q in Int(q.x * 5) % 2 == 0 ? Tar.rust : Tar.ochre }, m)
            for z in [Float(1.4), 3.2, 5.2] { b.strut(Vec3(1.2, 0, z - 1.0), Vec3(4.7, 0, z), 0.12, beam, m) }
        }
        // Gondola with lit stern windows, deck, stern house, two air screws.
        let g = T.translation(Vec3(0, -9.2, 0))
        b.hull(half: 7, beam: 1.9, height: 2.3, strakes: 7, steps: 18, colors: hullPaint, g)
        b.box(Vec3(3.0, 0.12, 10.4), bevel: 0, .init(Tar.plankPale, .wood), g * .translation(Vec3(0, 1.95, 0.4)))
        b.boards(Vec3(2.7, 2.0, 3.0), Tar.teal, seed: 4, g * .translation(Vec3(0, 2.0, 3.6)))
        b.hull(half: 2.1, beam: 1.65, height: 1.0, strakes: 4, steps: 10, colors: [Tar.slate, Tar.slate * 0.8], g * .translation(Vec3(0, 5.05, 3.6)) * .rotZ(.pi))
        b.window(Vec3(-0.6, 1.1, -1.56), 0.75, 0.8, g * .translation(Vec3(0, 2.0, 3.6))); b.window(Vec3(0.6, 1.1, -1.56), 0.75, 0.8, g * .translation(Vec3(0, 2.0, 3.6)))
        for s in [Float(-1), 1] {
            b.window(Vec3(0, 1.1, -1.42), 1.5, 0.8, g * .translation(Vec3(0, 2.0, 3.6)) * .rotY(s * .pi / 2))
            for z in [Float(-4.6), -1.6, 1.6, 4.8] { b.rope(Vec3(1.72 * s, 2.5, z) + Vec3(0, -9.2, 0), Vec3(2.7 * s, -3.1, z * 1.25), 0.045); b.rope(Vec3(1.72 * s, 2.5, z) + Vec3(0, -9.2, 0), Vec3(1.4 * s, -3.9, z * 1.25 + 1.7), 0.03) }
            let p = Vec3(2.9 * s, -7.7, 2.2)
            b.strut(Vec3(1.6 * s, -7.2, 1.4), p, 0.14, beam); b.lathe([Vec2(0, -0.5), Vec2(0.32, -0.3), Vec2(0.36, 0.3), Vec2(0, 0.6)], segments: 12, brassy, .translation(p) * .rotX(.pi / 2))
            for k in 0..<4 { b.blade(1.25, [0.10, 0.24, 0.20, 0.06], .init(Tar.plankPale, .wood), .translation(p + Vec3(0, 0, 0.55)) * .rotZ(Float(k) * .pi / 2 + s) * .rotY(0.5)) }
            b.hangingLamp(Vec3(1.9 * s, -6.5, -3.4)); b.hangingLamp(Vec3(1.8 * s, -6.6, 5.4))
        }
        b.limb([Vec3(0, -6.6, -6.6), Vec3(0, -5.9, -8.4), Vec3(0, -5.4, -9.8)], [0.16, 0.12, 0.05], steps: 4, segments: 8, beam)
        b = b.weathered()
        for i in b.mesh.vertices.indices where b.mesh.vertices[i].color.w == 0 { b.mesh.vertices[i].color.w = 0.085 }       // evening light held in the cloth: the shaded underside stays readable
        return b
    }

    /// Small lugger with a patched square sail.
    static func skiff() -> MeshBuilder {
        var b = MeshBuilder()
        b.hull(half: 2.6, beam: 0.9, height: 1.0, strakes: 5, steps: 12, colors: [Tar.pitch, Tar.rust, Tar.plank, Tar.sail])
        b.box(Vec3(1.5, 0.08, 3.8), bevel: 0, .init(Tar.plank, .wood), .translation(Vec3(0, 0.6, 0.1)))
        b.strut(Vec3(0, 0.4, -0.3), Vec3(0, 5.2, 0.1), 0.13, beam); b.strut(Vec3(-1.7, 4.4, 0), Vec3(1.7, 4.9, 0), 0.09, beam); b.strut(Vec3(-1.5, 1.5, 0), Vec3(1.5, 1.4, 0), 0.08, beam)
        b.cloth(Vec3(-1.7, 4.4, 0), Vec3(1.7, 4.9, 0), Vec3(1.5, 1.4, 0), Vec3(-1.5, 1.5, 0), belly: 0.22, sway: 0.05, cells: 8, color: { q in patchwork(q, 4, 3) })
        for s in [Float(-1), 1] { b.rope(Vec3(0, 5.1, 0.1), Vec3(0.85 * s, 1.0, 1.4), 0.018); b.ellipsoid(Vec3(0.42, 0.42, 1.5), rings: 7, segments: 10, .init(Tar.ochre, .fabric), .translation(Vec3(1.2 * s, 0.35, 0))) }
        b.hangingLamp(Vec3(0, 1.9, 2.4)); b.strut(Vec3(0, 0.9, 2.45), Vec3(0, 2.0, 2.45), 0.05, beam)
        return b.weathered()
    }
    /// Cloth sewn from squares of old sails.
    static func patchwork(_ q: Vec2, _ nx: Float, _ ny: Float, seed: Int32 = 1) -> Vec3 {
        let h = Noise.hash(Int32(q.x * nx * 0.999), Int32(q.y * ny * 0.999), seed)
        return h > 0.80 ? Tar.rust : h > 0.62 ? Tar.ochre : h > 0.52 ? Tar.slate * 1.05 : Tar.sail * (0.8 + 0.35 * h)
    }

    /// Treadwheel crane, 8 m tall, jib to -Z with a crate in a sling.
    static func harbourCrane() -> MeshBuilder {
        var b = MeshBuilder()
        for x in [Float(-1), 1] { for z in [Float(-1), 1] { b.strut(Vec3(x * 1.5, -0.4, z * 1.5), Vec3(x * 0.6, 6.4, z * 0.6), 0.24, beam) } }
        for (y, w) in [(Float(1.2), Float(1.36)), (3.2, 1.07), (5.2, 0.78)] { for a in 0..<4 { let m = T.rotY(Float(a) * .pi / 2); b.strut(Vec3(-w, y, w), Vec3(w, y, w), 0.15, beam, m); b.strut(Vec3(-w, y, w), Vec3(w * 0.8, y + 1.9, w * 0.8), 0.10, pitch, m) } }
        b.box(Vec3(1.9, 0.22, 1.9), bevel: 0.03, .init(Tar.plank, .wood), .translation(Vec3(0, 6.45, 0)))
        b.strut(Vec3(0, 6.4, 1.4), Vec3(0, 8.9, -5.6), 0.30, .init(Tar.rust, .wood)); b.strut(Vec3(0, 6.6, 0), Vec3(0, 9.2, 0.6), 0.22, beam)
        b.rope(Vec3(0, 9.1, 0.6), Vec3(0, 8.9, -5.4), 0.035); b.rope(Vec3(0, 9.1, 0.6), Vec3(0, 6.4, 1.4), 0.035)
        b.rope(Vec3(0, 8.75, -5.5), Vec3(0, 4.2, -5.5), 0.035); b.ring(0.24, 0.05, segments: 12, sides: 5, brassy, .translation(Vec3(0, 8.7, -5.5)) * .rotZ(.pi / 2))
        b.crate(Vec3(1.2, 0.95, 1.2), Tar.plankPale, .translation(Vec3(0, 2.9, -5.5)) * .rotY(0.4))
        for x in [Float(-0.55), 0.55] { for z in [Float(-0.55), 0.55] { b.rope(Vec3(0, 4.2, -5.5), T.rotY(0.4).point(Vec3(x, 0.5, z)) + Vec3(0, 2.9, -5.5), 0.022) } }
        // The wheel somebody walks in.
        let hub = T.translation(Vec3(1.75, 2.5, 0)) * .rotZ(.pi / 2)
        for y in [Float(-0.4), 0.4] { b.ring(1.55, 0.09, segments: 28, sides: 5, beam, hub * .translation(Vec3(0, y, 0))) }
        for i in 0..<16 { let a = Float(i) / 16 * 2 * .pi, c = Vec3(cos(a), 0, sin(a)); b.strut(c * 1.5 - Vec3(0, 0.45, 0), c * 1.5 + Vec3(0, 0.45, 0), 0.13, .init(Tar.plank, .wood), hub); if i % 4 == 0 { for y in [Float(-0.4), 0.4] { b.strut(Vec3(0, y, 0), c * 1.5 + Vec3(0, y, 0), 0.10, beam, hub) } } }
        b.hangingLamp(Vec3(0, 8.0, -3.6), 1.2)
        return b.weathered()
    }

    /// Mast that holds ships by the nose: 14 m, lamp on top, crow's nest, flags.
    static func mooringMast() -> MeshBuilder {
        var b = MeshBuilder()
        b.cylinder(bottom: 0.42, top: 0.16, height: 13.2, segments: 10, .init(Tar.beam, .wood), .translation(Vec3(0, -0.4, 0)))
        for i in 0..<3 { let a = Float(i) / 3 * 2 * .pi, p = Vec3(cos(a), 0, sin(a)); b.strut(p * 1.7 - Vec3(0, 0.3, 0), p * 0.2 + Vec3(0, 4.2, 0), 0.20, pitch); b.rope(p * 0.2 + Vec3(0, 11, 0), p * 2.6, 0.025) }
        for i in 0..<16 { let a = Float(i) * 0.9, y = 1.0 + Float(i) * 0.52; b.strut(Vec3(0, y, 0), Vec3(cos(a) * 0.62, y, sin(a) * 0.62), 0.07, .init(Tar.plankPale, .wood)) }
        b.lathe([Vec2(0.4, 9.3), Vec2(0.95, 9.45), Vec2(1.05, 10.2), Vec2(0.98, 10.2), Vec2(0.88, 9.55), Vec2(0, 9.5)], segments: 14, .init(Tar.plank, .wood))
        for y in [Float(9.62), 10.1] { b.ring(1.04, 0.05, segments: 20, sides: 5, brassy, .translation(Vec3(0, y, 0))) }
        b.ring(0.75, 0.10, segments: 22, sides: 6, brassy, .translation(Vec3(0, 11.6, 0)) * .rotX(.pi / 2))
        b.hangingLamp(Vec3(0, 13.35, 0), 1.9)
        for (y, c, l) in [(Float(8.6), Tar.rust, Float(1.9)), (7.7, Tar.ochre, 1.5)] { b.cloth(Vec3(0.2, y, 0), Vec3(0.2, y - 0.7, 0), Vec3(l, y - 0.55, 0.15), Vec3(l, y - 0.1, 0.1), belly: 0.08, sway: 0.7, cells: 5, color: { q in abs(q.y - 0.5) < 0.17 ? Tar.sail : c }) }
        return b.weathered()
    }

    static func dockLamp() -> MeshBuilder {
        var b = MeshBuilder()
        b.cylinder(bottom: 0.13, top: 0.08, height: 3.0, segments: 8, beam, .translation(Vec3(0, -0.2, 0)))
        b.limb([Vec3(0, 2.6, 0), Vec3(0, 3.0, -0.12), Vec3(0, 3.05, -0.6)], [0.06, 0.05, 0.04], steps: 6, segments: 6, .init(Pal.brassDark, .metal)); b.strut(Vec3(0, 2.3, 0), Vec3(0, 2.98, -0.45), 0.05, beam)
        for y in [Float(0.1), 2.4] { b.ring(0.13, 0.035, segments: 12, sides: 5, brassy, .translation(Vec3(0, y, 0))) }
        b.hangingLamp(Vec3(0, 2.92, -0.6), 1.25)
        b.ring(0.20, 0.05, segments: 14, sides: 5, .init(Tar.rope * 0.8, .fabric), .translation(Vec3(0.05, 1.25, -0.13)) * .rotX(.pi / 2 - 0.1))
        return b.weathered()
    }
    /// Crates, barrels, a coil of rope and a tarpaulin, 2.6 m across.
    static func cargoPile() -> MeshBuilder {
        var b = MeshBuilder()
        for (p, s, y, c) in [(Vec3(-0.55, 0, 0.2), Float(1.05), Float(0.15), Tar.plank), (Vec3(0.55, 0, 0.45), 0.9, -0.3, Tar.plankPale), (Vec3(-0.4, 1.05, 0.25), 0.72, 0.6, Tar.teal)] {
            b.crate(Vec3(s, s, s), c, .trs(p + Vec3(0, s / 2, 0), yaw: y))
        }
        b.barrel(Vec3(0.75, 0, -0.5), 0.36); b.barrel(Vec3(0.1, 0, -0.85), 0.32)
        for i in 0..<3 { b.ring(0.32 - 0.03 * Float(i), 0.07, segments: 18, sides: 6, .init(Tar.rope * (0.7 + 0.08 * Float(i)), .fabric), .translation(Vec3(-0.75, 0.07 + 0.12 * Float(i), -0.8))) }
        return b.weathered()
    }
    /// Striped sock that shows the wind, 5.6 m; blows to +X.
    static func windsock() -> MeshBuilder {
        var b = MeshBuilder()
        b.cylinder(bottom: 0.12, top: 0.06, height: 5.6, segments: 8, beam, .translation(Vec3(0, -0.2, 0))); b.puff(Vec3(repeating: 0.11), 2, brassy, .translation(Vec3(0, 5.45, 0)))
        b.ring(0.42, 0.035, segments: 18, sides: 5, brassy, .translation(Vec3(0.30, 4.9, 0)) * .rotZ(.pi / 2)); b.strut(Vec3(0, 5.2, 0), Vec3(0.3, 5.3, 0), 0.05, beam)
        let n = 9, sides = 12, w = UInt32(sides + 1)
        for f in [Float(1), -1] {
            let k = b.mark, base = UInt32(k)
            for j in 0...n { let u = Float(j) / Float(n), r = (0.42 - 0.24 * u) * (f > 0 ? 1 : 0.96); for i in 0...sides { let a = Float(i) / Float(sides) * 2 * .pi, d = Vec3(0, cos(a), sin(a))
                b.mesh.vertices.append(MeshBuilder.vertex(Vec3(0.3 + u * 2.6, 4.9 - 0.5 * u * u, 0) + d * r, d * f, .init(j / 2 % 2 == 0 ? Tar.rust : Tar.sail, .fabric, sway: 0.9 * u))) } }
            for j in 0..<UInt32(n) { for i in 0..<UInt32(sides) { let q = base + j * w + i; b.mesh.indices += f > 0 ? [q, q + w + 1, q + w, q, q + 1, q + w + 1] : [q, q + w, q + w + 1, q, q + w + 1, q + 1] } }
            b.recomputeNormals(from: k)
        }
        return b.weathered()
    }

    // MARK: Things that carry the hero: walkable top at y 0, 3 m square

    private static func planking(_ b: inout MeshBuilder, _ color: Vec3, seed: Int32) {
        for i in 0..<7 { let h = Noise.hash(Int32(i), seed, 1); b.box(Vec3(2.98 - 0.10 * h, 0.12, 0.405), bevel: 0.025, .init(color * (0.80 + 0.32 * h), .wood), .translation(Vec3(0.04 * h, -0.06, (Float(i) - 3) * 0.428))) }
        for x in [Float(-1.15), 0, 1.15] { b.box(Vec3(0.2, 0.2, 3.0), bevel: 0.03, beam, .translation(Vec3(x, -0.22, 0))) }
    }
    /// Raft that rides a wind lane: float bags below, patched sail on its windward side.
    static func windSled() -> MeshBuilder {
        var b = MeshBuilder(); planking(&b, Tar.plank, seed: 1)
        for x in [Float(-1.0), 1.0] { b.ellipsoid(Vec3(0.5, 0.42, 1.75), rings: 9, segments: 14, .init(x < 0 ? Tar.ochre : Tar.rust, .fabric), .translation(Vec3(x, -0.68, 0))); for z in [Float(-0.9), 0, 0.9] { b.ring(0.47, 0.035, segments: 16, sides: 4, .init(Tar.pitch, .leather), .translation(Vec3(x, -0.66, z)) * .rotX(.pi / 2)) } }
        b.strut(Vec3(-1.4, -0.2, 0.3), Vec3(-1.4, 3.5, 0.3), 0.12, beam); b.strut(Vec3(-1.4, 3.3, -1.2), Vec3(-1.4, 3.45, 1.7), 0.08, beam)
        b.cloth(Vec3(-1.42, 3.3, -1.15), Vec3(-1.42, 3.45, 1.65), Vec3(-1.42, 0.7, 1.5), Vec3(-1.42, 0.6, -1.0), belly: -0.16, sway: 0.08, cells: 7, color: { patchwork($0, 3, 3, seed: 4) })
        for z in [Float(-1.4), 1.4] { b.strut(Vec3(1.4, -0.1, z), Vec3(1.4, 0.75, z), 0.10, beam) }; b.rope(Vec3(1.4, 0.7, -1.4), Vec3(1.4, 0.7, 1.4), sag: 0.14)
        b.hangingLamp(Vec3(-1.4, 3.25, -1.35), 0.9)
        return b.weathered()
    }
    /// Pallet kept up by three leaky bags.
    static func cargoPallet() -> MeshBuilder {
        var b = MeshBuilder(); planking(&b, Tar.plankPale, seed: 6)
        for (i, p) in [Vec3(-0.7, -1.0, -0.6), Vec3(0.75, -0.95, -0.2), Vec3(-0.1, -1.05, 0.8)].enumerated() { b.puff(Vec3(0.72, 0.70, 0.72), 5, .init([Tar.sail, Tar.rust, Tar.ochre][i], .fabric), .translation(p)) { d in 1 + 0.05 * cos(atan2(d.z, d.x) * 8) }; b.ring(0.71, 0.03, segments: 18, sides: 4, .init(Tar.pitch, .leather), .translation(p)) }
        for x in [Float(-1.42), 1.42] { for z in [Float(-1.42), 1.42] { b.rope(Vec3(x, -0.05, z), Vec3(x * 0.3, -1.7, z * 0.3), 0.03) } }
        return b.weathered()
    }
    /// Iron-bound platform of the harbour lift, rails on two sides.
    static func liftCage() -> MeshBuilder {
        var b = MeshBuilder(); planking(&b, Tar.plank * 0.9, seed: 8)
        for z in [Float(-1.46), 1.46] { b.box(Vec3(3.04, 0.26, 0.10), bevel: 0.02, brassy, .translation(Vec3(0, -0.14, z))) }
        for x in [Float(-1.42), 1.42] { b.box(Vec3(0.12, 0.32, 3.0), bevel: 0.02, brassy, .translation(Vec3(x * 1.03, -0.16, 0))); for z in [Float(-1.35), 0, 1.35] { b.strut(Vec3(x, 0, z), Vec3(x, 0.95, z), 0.09, beam) }; b.strut(Vec3(x, 0.92, -1.4), Vec3(x, 0.92, 1.4), 0.09, .init(Tar.rust, .wood)) }
        b.ring(1.0, 0.05, segments: 26, sides: 4, flat: 0.4, brassy)
        b.lathe([Vec2(0, -1.5), Vec2(0.35, -1.35), Vec2(0.9, -0.5), Vec2(0.95, -0.3)], segments: 14, .init(Tar.iron, .metal))
        return b.weathered()
    }
}

nonisolated extension MeshBuilder {
    mutating func barrel(_ p: Vec3, _ r: Float) {
        lathe([Vec2(0, 0), Vec2(r * 0.82, 0), Vec2(r * 0.95, r * 0.6), Vec2(r, r * 1.2), Vec2(r * 0.95, r * 1.8), Vec2(r * 0.82, r * 2.4), Vec2(r * 0.74, r * 2.4), Vec2(r * 0.74, r * 2.3), Vec2(0, r * 2.3)], segments: 14, .init(Tar.plank * 0.9, .wood), .translation(p))
        for y in [Float(0.45), 1.95] { ring(r * 0.95, 0.03, segments: 16, sides: 4, .init(Tar.iron, .metal), .translation(p + Vec3(0, r * y, 0))) }
    }
}
