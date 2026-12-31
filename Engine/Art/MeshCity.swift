import Foundation
import simd

private typealias T = simd_float4x4

/// Building blocks of Neverdusk, the city that forgot what night is for: how its windows, tubes and letters are made.
/// The buildings themselves are in MeshCityHomes, the street things in MeshCityStreet and the big machines in MeshCityWorks.
/// Pivots are on the ground in the middle unless noted, fronts face -Z.
nonisolated struct CityKit {
    typealias Paint = MeshBuilder.Paint
    var b = MeshBuilder()

    // MARK: Paints. Seven parts of dark mass, a few worn colours, and light only where somebody lives.

    /// Materials that only the renderer of a night city knows are found by name; without them plain ones stand in, and the windows are modelled out.
    static func special(_ name: String) -> Surface? { Surface.allCases.first { "\($0)" == name } }
    static let paving = special("paving"), tubes = special("neon"), panes = special("pane")
    static let slate = Paint(Pal.hex(0x5E6775)), plum = Paint(Pal.hex(0x665A6C)), moss = Paint(Pal.hex(0x566A61)), clay = Paint(Pal.hex(0x84695A))
    static let trim = Paint(Pal.hex(0x2B303B), .matte), dark = Paint(Pal.hex(0x1D212B), .matte), iron = Paint(Pal.hex(0x3D4450), .metal), rust = Paint(Pal.hex(0x6A4433), .metal), pale = Paint(Pal.hex(0x8D8F90), .matte)
    static let brass = Paint(Pal.hex(0x9A7440), .metal), rubber = Paint(Pal.hex(0x14171E), .leather), copper = Paint(Pal.hex(0x5E8074), .metal)
    static let oak = Paint(Pal.hex(0x5C4636), .wood), mint = Pal.hex(0x8FD8C8)
    static let leaf = Paint(Pal.hex(0x3E6B48), .foliage), leafDark = Paint(Pal.hex(0x28503C), .foliage)
    static func cloth(_ h: UInt32) -> Paint { Paint(Pal.hex(h), .fabric) }
    static func warm(_ e: Float) -> Paint { Paint(Pal.hex(0xFFB76A), .glow, emissive: e) }
    /// Lit glass tube. White here: every sign gets its hue from the tint of its instance.
    static func neon(_ e: Float = 2.4, _ c: Vec3 = Vec3(1, 1, 1)) -> Paint { Paint(c, tubes ?? .glow, emissive: e) }

    // MARK: Solids

    /// Box between two corners.
    mutating func block(_ lo: Vec3, _ hi: Vec3, _ paint: Paint, bevel: Float = 0.03) { b.box(hi - lo, bevel: bevel, paint, .translation((lo + hi) * 0.5)) }
    mutating func rod(_ a: Vec3, _ c: Vec3, _ r: Float, _ paint: Paint, sides: Int = 6) { b.tube([a, c], radii: [r, r], segments: sides, paint) }
    mutating func pipe(_ p: [Vec3], _ r: Float, _ paint: Paint, sides: Int = 7) { b.tube(p, radii: p.map { _ in r }, segments: sides, paint) }

    /// Upright ribs of tin on a wall: `at` = lower middle of the sheet on the wall, front to -Z turned by `yaw`.
    mutating func tin(_ at: Vec3, _ size: Vec2, yaw: Float = 0, step: Float = 0.24, _ paint: Paint) {
        let t = T.trs(at, yaw: yaw), n = max(Int(size.x / step), 1)
        b.box(Vec3(size.x, size.y, 0.05), bevel: 0.01, paint, t * .translation(Vec3(0, size.y * 0.5, -0.02)))
        for i in 0..<n { b.box(Vec3(step * 0.42, size.y - 0.03, 0.05), bevel: 0.018, paint, t * .translation(Vec3((Float(i) + 0.5) / Float(n) * size.x - size.x * 0.5, size.y * 0.5, -0.055))) }
    }
    /// Plaster that came off a wall: the brickwork behind it, `cols` x `rows`, ragged at the rim; same place and turn as `tin`.
    mutating func bricks(_ at: Vec3, _ cols: Int, _ rows: Int, yaw: Float = 0, seed: Int, _ wall: Paint) {
        let t = T.trs(at, yaw: yaw), w: Float = 0.23, h: Float = 0.10
        for r in 0..<rows { for c in 0..<cols {
            let n = Noise.hash(Int32(c), Int32(r), Int32(seed)), u = (Float(c) + 0.5) / Float(cols) * 2 - 1, v = (Float(r) + 0.5) / Float(rows) * 2 - 1
            guard u * u + v * v < 0.75 + 0.75 * n else { continue }
            var p = Paint(lerp(Pal.hex(0x6A4A40), Pal.hex(0x4E4448), n)); p.color = p.color * (0.8 + 0.3 * Noise.hash(Int32(c), Int32(r), Int32(seed + 9)))
            b.box(Vec3(w - 0.014, h - 0.014, 0.03), bevel: 0, p, t * .translation(Vec3((Float(c) - Float(cols) * 0.5 + (r % 2 == 0 ? 0.25 : 0.75)) * w, (Float(r) + 0.5) * h, -0.004 - 0.010 * n)))
        } }
    }
    /// Seam between two panels of a wall, along the wall (`size.x`) or upright (`size.y`).
    mutating func seam(_ at: Vec3, _ size: Vec2, yaw: Float = 0, _ wall: Paint) { var p = wall; p.color = p.color * 0.55; b.box(Vec3(max(size.x, 0.022), max(size.y, 0.022), 0.012), bevel: 0, p, T.trs(at, yaw: yaw) * .translation(Vec3(0, size.y * 0.5, -0.003))) }
    /// A bill in the letters of the city, pasted on a wall; same place and turn as `tin`.
    mutating func bill(_ at: Vec3, _ w: Float, yaw: Float = 0, seed: Int, lean: Float = 0) {
        let t = T.trs(at, yaw: yaw) * .rotZ(lean), paper = Self.cloth([0x9C9686, 0x8C5A4A, 0x55706C, 0xA08850][seed % 4]), ink = Paint(Pal.hex(seed % 4 == 0 ? 0x4A2E2A : 0x23262C))
        b.box(Vec3(w, w * 1.35, 0.012), bevel: 0, paper, t * .translation(Vec3(0, w * 0.675, -0.012)))
        write(Self.letter(seed), at: Vec3(0, w * 0.86, -0.022), size: Vec2(w * 0.6, w * 0.6), r: w * 0.035, ink, t)
        for i in 0..<2 { b.box(Vec3(w * (0.7 - 0.2 * Float(i)), w * 0.05, 0.006), bevel: 0, ink, t * .translation(Vec3(0, w * (0.36 - 0.13 * Float(i)), -0.021))) }
    }

    // MARK: Windows (see `paneAt` in Shaders.msl)

    enum Glass: Float { case home = 0, tower = 1, shop = 2 }
    /// A sheet of `cells` windows from the lower left corner `o` along `u` and `v`; `lit` is the share with somebody in.
    mutating func glass(_ o: Vec3, _ u: Vec3, _ v: Vec3, cells: Vec2, _ kind: Glass, lit: Float, from: Vec2 = .zero) {
        guard let pane = Self.panes else { room(o, u, v, cells: cells, kind, lit: lit, from: from); return }
        let n = simd_cross(u, v).unit, base = UInt32(b.mesh.vertices.count), mark = kind.rawValue + clamp(lit, 0.01, 0.98)
        for (x, y) in [(Float(0), Float(0)), (1, 0), (1, 1), (0, 1)] {
            b.mesh.vertices.append(Vertex(position: Vec4(o + u * x + v * y, Float(pane.rawValue)), normal: Vec4(n, 0), color: Vec4(from.x + cells.x * x, from.y + cells.y * y, mark, 0)))
        }
        b.mesh.indices += [base, base + 1, base + 2, base, base + 2, base + 3]
    }
    /// The same sheet out of plain materials: dark glass, lit rooms that are brighter near their lamp, curtains, blinds, shelves and who lives there.
    private mutating func room(_ o: Vec3, _ u: Vec3, _ v: Vec3, cells: Vec2, _ kind: Glass, lit: Float, from: Vec2) {
        let n = simd_cross(u, v).unit, nx = max(Int(cells.x.rounded()), 1), ny = max(Int(cells.y.rounded()), 1), cu = u / Float(nx), cv = v / Float(ny), wide = cu.length, high = cv.length
        let glassy = Paint(Pal.hex(0x1B2431), .eye), shade = Paint(Pal.hex(0x2A2320), .matte)
        func sheet(_ a: Vec2, _ c: Vec2, _ at: Vec3, out: Float, columns: Int = 2, rows: Int = 2, _ paint: (Vec2) -> Paint) {       // never fewer than eight triangles, so that the cheaper versions keep it whole
            var m = MeshData()
            for y in 0...rows { for x in 0...columns { let q = Vec2(lerp(a.x, c.x, Float(x) / Float(columns)), lerp(a.y, c.y, Float(y) / Float(rows))); m.vertices.append(MeshBuilder.vertex(at + cu * q.x + cv * q.y + n * out, n, paint(q))) } }
            for y in 0..<UInt32(rows) { for x in 0..<UInt32(columns) { let i = y * UInt32(columns + 1) + x, j = i + UInt32(columns + 1); m.indices += [i, i + 1, j + 1, i, j + 1, j] } }
            b.add(m)
        }
        func shape(_ at: Vec3, _ c: Vec2, _ outline: [Vec2], _ paint: Paint) {                                              // a flat shadow, in metres from `c`
            var m = MeshData(); let mid = outline.reduce(.zero, +) / Float(outline.count), eu = cu / wide, ev = cv / high, p = at + cu * c.x + cv * c.y + n * 0.022
            for q in [mid] + outline { m.vertices.append(MeshBuilder.vertex(p + eu * q.x + ev * q.y, n, paint)) }
            for i in 0..<UInt32(outline.count) { m.indices += [0, 1 + i, 1 + (i + 1) % UInt32(outline.count)] }
            b.add(m)
        }
        if kind == .tower { sheet(.zero, Vec2(Float(nx), Float(ny)), o, out: 0) { _ in glassy } }
        for y in 0..<ny { for x in 0..<nx {
            func h(_ k: Int32) -> Float { Noise.hash(Int32(from.x) + Int32(x), Int32(from.y) + Int32(y), k) }
            let at = o + cu * Float(x) + cv * Float(y), on = h(1) < lit, screen = h(2) > 0.90
            let warm = screen ? Pal.hex(0x86B4D8) : lerp(Pal.hex(0xE89A50), Pal.hex(0xF2C48A), h(3)), power: Float = kind == .shop ? 1.25 : 0.95
            func light(_ q: Vec2) -> Paint { let k = 0.55 + 0.45 * smoothstep01(q.y / 0.9); return Paint(warm * k, .glow, emissive: power * (0.55 + 0.65 * q.y)) }
            if kind == .tower { if on { sheet(Vec2(0.17, 0.20), Vec2(0.83, 0.80), at, out: 0.03) { light($0) } } else if h(4) < 0.3 { sheet(Vec2(0.17, 0.20), Vec2(0.83, 0.80), at, out: 0.03) { _ in Paint(Pal.hex(0x39424F)) } }; continue }
            guard on else { sheet(.zero, Vec2(1, 1), at, out: 0) { _ in glassy }; if h(5) < 0.5 { sheet(Vec2(0.03, 0.02), Vec2(0.03 + 0.2 + 0.2 * h(6), 0.98), at, out: -0.012) { _ in Self.cloth(0x4A4650) } }; continue }
            sheet(.zero, Vec2(1, 1), at, out: 0, columns: 2, rows: 3) { light($0) }
            if kind == .shop {
                for r in 0..<3 {
                    let base = 0.06 + Float(r) * 0.30, n = 7; sheet(Vec2(0.03, base - 0.03), Vec2(0.97, base), at, out: 0.05) { _ in shade }
                    for i in 0..<n where Noise.hash(Int32(i + x * 9), Int32(r), 11) > 0.18 {
                        let g = Noise.hash(Int32(i + x * 9), Int32(r), 12), k = Noise.hash(Int32(i + x * 9), Int32(r), 13), c = (Float(i) + 0.5) / Float(n) * 0.92 + 0.04, w = 0.025 + 0.03 * k, t = 0.09 + 0.12 * g
                        sheet(Vec2(c - w, base), Vec2(c + w, base + t), at, out: 0.045) { _ in Self.cloth([0x8A4C3A, 0x59706A, 0xA88652, 0x4C5566, 0x8C7F74][Int(g * 4.99)]) }
                    }
                }
                continue
            }
            let g = h(7), who = h(8)
            if g < 0.40 { for s in [Float(0), 1] { let w = 0.14 + 0.16 * h(9); sheet(Vec2(s == 0 ? 0 : 1 - w, 0), Vec2(s == 0 ? w : 1, 1), at, out: 0.03, columns: 4) { q in let f = 0.72 + 0.28 * sin(q.x * 70); return Paint(warm * 0.52 * f, .glow, emissive: 0.30 * f) } } }
            else if g < 0.55 { for i in 0..<5 { let y = 0.96 - Float(i) * 0.085; sheet(Vec2(0.02, y - 0.05), Vec2(0.98, y), at, out: 0.03) { _ in Paint(warm * 0.45, .glow, emissive: 0.22) } } }
            if high > 1, who < 0.22 {
                let c = Vec2(0.36 + 0.28 * h(10), 0), s = high * 0.5; shape(at, c, [Vec2(-0.26, 0), Vec2(0.26, 0), Vec2(0.25, 0.62), Vec2(0.17, 0.78), Vec2(0.06, 0.84), Vec2(-0.06, 0.84), Vec2(-0.17, 0.78), Vec2(-0.25, 0.62)].map { $0 * s }, shade)
                shape(at, c, (0..<9).map { let a = Float($0) / 9 * 2 * .pi; return Vec2(cos(a) * 0.13, 0.99 + sin(a) * 0.16) * s }, shade)
            } else if who < 0.38 {                                                                                              // a cat on the sill
                let c = Vec2(0.70, 0); shape(at, c, [Vec2(-0.10, 0), Vec2(0.12, 0), Vec2(0.13, 0.10), Vec2(0.08, 0.22), Vec2(0.075, 0.37), Vec2(0.045, 0.325), Vec2(-0.015, 0.325), Vec2(-0.045, 0.37), Vec2(-0.055, 0.24), Vec2(-0.09, 0.12)], shade)
                shape(at, c, [Vec2(-0.09, 0), Vec2(-0.05, 0.04), Vec2(-0.17, 0.05), Vec2(-0.24, 0.14), Vec2(-0.21, 0.20), Vec2(-0.26, 0.18), Vec2(-0.27, 0.10), Vec2(-0.20, 0)], shade)
            } else if who < 0.56 {                                                                                              // a pot with long leaves
                let c = Vec2(0.25, 0); shape(at, c, [Vec2(-0.09, 0), Vec2(0.09, 0), Vec2(0.11, 0.17), Vec2(0.04, 0.20), Vec2(-0.04, 0.20), Vec2(-0.11, 0.17)], shade)
                shape(at, c, [Vec2(0, 0.18), Vec2(0.17, 0.30), Vec2(0.07, 0.31), Vec2(0.16, 0.50), Vec2(0.03, 0.38), Vec2(-0.03, 0.58), Vec2(-0.05, 0.38), Vec2(-0.17, 0.46), Vec2(-0.09, 0.31), Vec2(-0.18, 0.27)], shade)
            }
            if wide > 0.8 { let e = 0.022 / wide; sheet(Vec2(0.5 - e, 0), Vec2(0.5 + e, 1), at, out: 0.045) { _ in Self.trim } }
        } }
        if kind != .tower { for x in 1..<max(nx, 2) where nx > 1 { b.box(Vec3(0.06, high * Float(ny), 0.06), bevel: 0, Self.trim, Self.frame(o + cu * Float(x) + v * 0.5 + n * 0.03, n)) } }
    }
    /// Places a thing at `p` with its front (-Z) along `n`, upright.
    static func frame(_ p: Vec3, _ n: Vec3) -> simd_float4x4 { .trs(p, yaw: atan2(-n.x, -n.z)) }
    /// Window with a frame that stands proud of the wall, on the side `yaw` turns to (0 = front). `at` = lower middle on the wall.
    mutating func window(_ at: Vec3, _ size: Vec2, cells: Vec2 = Vec2(1, 1), yaw: Float = 0, lit: Float = 0.5, _ kind: Glass = .home, sill: Bool = true) {
        let t = T.trs(at, yaw: yaw), d: Float = 0.10, w: Float = 0.07
        let left = (t * Vec4(size.x * 0.5, 0, -0.02, 1)).xyz, right = (t * Vec4(-size.x * 0.5, 0, -0.02, 1)).xyz
        glass(left, right - left, Vec3(0, size.y, 0), cells: cells, kind, lit: lit, from: Vec2((at.x * 3).rounded() + 40, (at.y * 5).rounded() + 40))
        for s in [Float(-1), 1] { b.box(Vec3(w, size.y + w, d), bevel: 0, Self.trim, t * .translation(Vec3(s * size.x * 0.5, size.y * 0.5, -d * 0.5))) }
        b.box(Vec3(size.x + w, w, d), bevel: 0, Self.trim, t * .translation(Vec3(0, size.y, -d * 0.5)))
        b.box(Vec3(size.x + (sill ? 0.24 : w), w, sill ? 0.22 : d), bevel: 0, sill ? Self.pale : Self.trim, t * .translation(Vec3(0, 0, sill ? -0.11 : -d * 0.5)))
    }
    /// Eight or so flat sides with windows all round: `rows` of glass between two heights and radii.
    mutating func drum(_ r0: Float, _ r1: Float, _ y0: Float, _ y1: Float, sides: Int, cells: Vec2, lit: Float, turn: Float = 0) {
        for i in 0..<sides {
            let a = (Float(i) / Float(sides)) * 2 * .pi + turn, c = (Float(i + 1) / Float(sides)) * 2 * .pi + turn
            let p = Vec3(sin(a) * r0, y0, cos(a) * r0), q = Vec3(sin(c) * r0, y0, cos(c) * r0), top = Vec3(sin(a) * r1, y1, cos(a) * r1)
            glass(p, q - p, top - p, cells: cells, .tower, lit: lit, from: Vec2(Float(i) * 17, y0.rounded()))
        }
    }

    // MARK: Letters

    /// The script of Neverdusk: every letter is a stem, a bowl and a seed, put together by number. It says nothing in any language of ours.
    static func letter(_ n: Int) -> [[Vec2]] {
        func arc(_ c: Vec2, _ r: Vec2, _ from: Float, _ to: Float, _ k: Int = 6) -> [Vec2] { (0...k).map { let a = lerp(from, to, Float($0) / Float(k)) * .pi; return c + Vec2(cos(a), sin(a)) * r } }
        let stems: [[Vec2]] = [[Vec2(-0.3, -0.5), Vec2(-0.3, 0.5)], [Vec2(0.3, -0.5), Vec2(0.3, 0.32), Vec2(0.12, 0.5)], [Vec2(0, -0.5), Vec2(0, 0.12)], [Vec2(-0.34, 0.5), Vec2(0.34, 0.5)], arc(Vec2(0, 0.5), Vec2(0.36, 0.42), 1, 2)]
        let bowls: [[Vec2]] = [arc(Vec2(-0.02, -0.14), Vec2(0.34, 0.34), 0.55, 2.2), arc(Vec2(0.02, 0.05), Vec2(0.30, 0.30), 0, 1.9, 8), arc(Vec2(0, -0.5), Vec2(0.36, 0.44), 0, 1), arc(Vec2(0.05, 0), Vec2(0.34, 0.46), 0.62, 1.5), [Vec2(-0.36, -0.1), Vec2(0, 0.14), Vec2(0.36, -0.1)], arc(Vec2(0.0, -0.22), Vec2(0.32, 0.26), 1, 2.5)]
        let seeds: [Vec2] = [Vec2(0.32, 0.44), Vec2(0, -0.12), Vec2(-0.34, 0.12), Vec2(0.34, -0.42), Vec2(0, 0.36)]
        let s = seeds[(n * 3 + n / 7) % seeds.count]
        return [stems[n % stems.count], bowls[(n * 5 + n / 5) % bowls.count], [s + Vec2(-0.05, 0), s + Vec2(0.05, 0)]]
    }
    enum Picture { case bowl, moth, parcel, kettle, umbrella, bed, fish, jar }
    static func picture(_ p: Picture) -> [[Vec2]] {
        func arc(_ c: Vec2, _ r: Vec2, _ from: Float, _ to: Float, _ k: Int = 8) -> [Vec2] { (0...k).map { let a = lerp(from, to, Float($0) / Float(k)) * .pi; return c + Vec2(cos(a), sin(a)) * r } }
        switch p {
        case .bowl: return [arc(Vec2(0, -0.02), Vec2(0.46, 0.44), 1, 2) + [Vec2(-0.46, -0.02)], [Vec2(-0.2, 0.12), Vec2(-0.13, 0.25), Vec2(-0.22, 0.38), Vec2(-0.15, 0.5)], [Vec2(0.1, 0.12), Vec2(0.17, 0.25), Vec2(0.08, 0.38), Vec2(0.15, 0.5)]]
        case .moth: return [arc(Vec2(0.24, 0.14), Vec2(0.24, 0.28), -1, 0.9), arc(Vec2(-0.24, 0.14), Vec2(0.24, 0.28), 0.1, 2), arc(Vec2(0.16, -0.26), Vec2(0.16, 0.18), -1, 0.8), arc(Vec2(-0.16, -0.26), Vec2(0.16, 0.18), 0.2, 2), [Vec2(0, 0.3), Vec2(0, -0.44)]]
        case .parcel: return [[Vec2(-0.4, -0.4), Vec2(0.4, -0.4), Vec2(0.4, 0.24), Vec2(-0.4, 0.24), Vec2(-0.4, -0.4)], [Vec2(0, -0.4), Vec2(0, 0.24)], arc(Vec2(0.16, 0.36), Vec2(0.16, 0.12), -1, 1), arc(Vec2(-0.16, 0.36), Vec2(0.16, 0.12), 0, 2)]
        case .kettle: return [arc(Vec2(0, -0.12), Vec2(0.36, 0.34), -0.25, 1.25, 10) + [Vec2(0.26, -0.36)], arc(Vec2(0, 0.2), Vec2(0.24, 0.28), 0, 1), [Vec2(0.34, -0.06), Vec2(0.52, 0.18)], [Vec2(-0.06, 0.26), Vec2(0.06, 0.26)]]
        case .umbrella: return [arc(Vec2(0, 0), Vec2(0.5, 0.46), 0, 1), arc(Vec2(0.25, 0), Vec2(0.25, 0.1), 0, 1, 4) + arc(Vec2(-0.25, 0), Vec2(0.25, 0.1), 0, 1, 4), [Vec2(0, 0.46), Vec2(0, -0.4)] + arc(Vec2(-0.09, -0.4), Vec2(0.09, 0.1), 2, 1, 4)]
        case .bed: return [[Vec2(-0.5, 0.2), Vec2(-0.5, -0.36)], [Vec2(-0.5, -0.2), Vec2(0.5, -0.2), Vec2(0.5, -0.36)], arc(Vec2(0.12, -0.18), Vec2(0.36, 0.26), 0, 1), arc(Vec2(-0.34, 0), Vec2(0.1, 0.1), -1, 1, 6), arc(Vec2(0.2, 0.36), Vec2(0.14, 0.14), 0.4, 1.7, 6)]
        case .fish: return [arc(Vec2(-0.08, 0), Vec2(0.36, 0.26), 0.12, 1.88, 12) + [Vec2(0.5, 0.24), Vec2(0.42, 0), Vec2(0.5, -0.24), Vec2(0.234, 0.09)], [Vec2(-0.28, 0.07), Vec2(-0.22, 0.07)], arc(Vec2(-0.1, 0), Vec2(0.1, 0.16), -0.4, 0.4, 4)]
        case .jar: return [[Vec2(-0.2, 0.42), Vec2(-0.2, 0.3), Vec2(-0.34, 0.18), Vec2(-0.34, -0.4), Vec2(0.34, -0.4), Vec2(0.34, 0.18), Vec2(0.2, 0.3), Vec2(0.2, 0.42), Vec2(-0.2, 0.42)], arc(Vec2(0, -0.1), Vec2(0.14, 0.14), -1, 1)] + (0..<6).map { let a = Float($0) / 6 * 2 * .pi; return [Vec2(0, -0.1) + Vec2(cos(a), sin(a)) * 0.2, Vec2(0, -0.1) + Vec2(cos(a), sin(a)) * 0.26] }
        }
    }
    /// Bends glass tubes along flat lines: `c` middle, `size` metres per unit, facing -Z of `t`. Seen from the front, +x of the drawing is to the right.
    mutating func write(_ lines: [[Vec2]], at c: Vec3, size: Vec2, r: Float = 0.028, _ paint: Paint = neon(), _ t: simd_float4x4 = .identity) {
        for l in lines where l.count > 1 { b.tube(l.map { c + Vec3(-$0.x * size.x, $0.y * size.y, 0) }, radii: l.map { _ in r }, segments: 4, paint, t) }
    }

    // MARK: Small things

    mutating func horn(_ t: simd_float4x4, length: Float, mouth: Float, _ paint: Paint = pale, glow: Float = 0, segments: Int = 14) {       // opens to +Y of `t`
        b.lathe([Vec2(0, -length * 0.22), Vec2(mouth * 0.30, -length * 0.20), Vec2(mouth * 0.30, 0), Vec2(mouth * 0.17, length * 0.05), Vec2(mouth * 0.24, length * 0.42), Vec2(mouth * 0.52, length * 0.78), Vec2(mouth, length), Vec2(mouth * 0.93, length * 0.99)], segments: segments, paint, t)
        b.lathe([Vec2(0, length * 0.42), Vec2(mouth * 0.2, length * 0.44), Vec2(mouth * 0.47, length * 0.79), Vec2(mouth * 0.93, length * 0.99)], segments: segments, Self.dark, t)
        if glow > 0 { b.ring(mouth * 0.97, mouth * 0.045, segments: segments, sides: 4, Paint(Pal.hex(0xE8F2FF), .glow, emissive: glow), t * .translation(Vec3(0, length, 0))) }
    }
    /// Pot of something green; `n` leaves.
    mutating func plant(_ p: Vec3, _ s: Float, leaves n: Int = 7, seed: Int = 0, pot: Paint = clay) {
        b.lathe([Vec2(0, 0), Vec2(0.11, 0), Vec2(0.16, 0.22), Vec2(0.13, 0.22), Vec2(0, 0.19)], segments: 8, pot, .translation(p) * .scale(s))
        for i in 0..<n {
            let h = Noise.hash(Int32(i), Int32(seed), 7), a = Float(i) * 2.4 + h
            b.blade((0.34 + 0.3 * h) * s, [0.02 * s, 0.075 * s, 0.05 * s, 0.01], curl: 0.35 + 0.3 * h, i % 3 == 0 ? Self.leafDark : Self.leaf, .translation(p + Vec3(0, 0.18 * s, 0)) * .rotY(a) * .rotX(-0.35 - 0.5 * h))
        }
    }
    /// Cooler box with a round grille.
    mutating func cooler(_ p: Vec3, yaw: Float = 0) {
        let t = T.trs(p, yaw: yaw)
        b.box(Vec3(0.86, 0.6, 0.36), bevel: 0.03, Self.pale, t); b.lathe([Vec2(0.21, 0), Vec2(0.23, 0.02), Vec2(0.23, 0.035), Vec2(0.19, 0.03)], segments: 14, Self.trim, t * .translation(Vec3(-0.14, 0, -0.18)) * .rotX(-.pi / 2))
        b.disc(radius: 0.2, segments: 14, Self.dark, t * .translation(Vec3(-0.14, 0, -0.186)) * .rotX(-.pi / 2))
        for i in 0..<3 { b.box(Vec3(0.4, 0.018, 0.02), bevel: 0, Self.trim, t * .translation(Vec3(-0.14, Float(i - 1) * 0.1, -0.20))) }
        for s in [Float(-1), 1] { b.box(Vec3(0.04, 0.05, 0.42), bevel: 0, Self.iron, t * .translation(Vec3(s * 0.32, -0.33, 0.03))) }
    }

    // MARK: Finishing

    /// Tells the panel pattern which way each wall runs (a prop knows nothing of the street grid) and shades the corners.
    mutating func done(shade reach: Float = 0.35, ground: Float = 0) -> MeshBuilder {
        let panel = Self.paving?.rawValue ?? -1, pane = Self.panes?.rawValue ?? -1
        if panel >= 0 { for i in b.mesh.vertices.indices where Int(b.mesh.vertices[i].position.w) == panel { b.mesh.vertices[i].color.w = 0 } }
        if reach > 0 {
            let panes = b.mesh.vertices.indices.filter { Int(b.mesh.vertices[$0].position.w) == pane }, raw = panes.map { b.mesh.vertices[$0].color }
            b.occlude(reach, strength: 0.70, shade: Vec3(0.38, 0.38, 0.46), ground: ground)
            for (i, c) in zip(panes, raw) { b.mesh.vertices[i].color = c }
        }
        if panel >= 0 { for i in b.mesh.vertices.indices where Int(b.mesh.vertices[i].position.w) == panel { let n = b.mesh.vertices[i].normal; b.mesh.vertices[i].color.w = abs(n.y) > 0.7 ? 6 : (abs(n.x) > 0.7 ? 5 : 4) } }
        return b
    }
}
