import Foundation
import simd

private typealias T = simd_float4x4

/// Lays out Neverdusk in its own street grid: r = metres to the right, f = metres up Noodle Street, both from just inside the city gate.
/// The street points straight at the Choir Mast, so the way to the keeper is in view from the first step.
/// Every district is drawn as if its own street began at (0, 0) with its floor at 6 m; `district` says where that is. Statics are in grid metres.
struct City {
    static let origin = Vec2(0, -146), ahead = Vec2(0.48818, -0.87274), right = Vec2(0.87274, 0.48818), yaw: Float = -0.50998
    static func at(_ r: Float, _ f: Float) -> Vec2 { origin + right * r + ahead * f }
    static func at(_ r: Float, _ f: Float, _ y: Float) -> Vec3 { let p = at(r, f); return Vec3(p.x, y, p.y) }
    /// Yaw in the world for a thing that faces: 0 up the street, .pi / 2 to the left, .pi back to the gate.
    static func face(_ a: Float) -> Float { wrapAngle(yaw + a) }
    /// Which way (right, ahead) such a thing looks.
    static func dir(_ a: Float) -> Vec2 { Vec2(-sin(a), cos(a)) }
    static let left: Float = .pi / 2, back: Float = .pi, toRight: Float = -.pi / 2
    private static let grid = T.trs(Vec3(origin.x, 0, origin.y), yaw: yaw)

    /// Where steam rises and where eaves drip, for the particles.
    private(set) static var vents: [Vec3] = [], eaves: [(a: Vec3, b: Vec3, fall: Float)] = []
    static func settle(_ c: City) { vents = c.steam; eaves = c.drips }

    /// One main colour to a block; warm white is for windows and lamps only.
    enum Hue { static let coral = Vec3(1.0, 0.34, 0.22), sea = Vec3(0.22, 0.95, 0.70), violet = Vec3(0.60, 0.42, 1.0), rose = Vec3(1.0, 0.40, 0.46), amber = Vec3(1.0, 0.60, 0.24), bone = Vec3(0.75, 0.88, 1.0), lamp = Vec3(2.7, 1.45, 0.62) }
    enum Ground: Float { case street = 0, roof = 1, grate = 2, bed = 3 }

    var a: RegionAuthor
    /// Where the district being drawn lies: (right, up, ahead).
    private(set) var home = Vec3.zero
    mutating func district(_ r: Float, _ up: Float, _ f: Float) { home = Vec3(r, up, f) }
    func spot(_ r: Float, _ f: Float) -> Vec2 { Self.at(r + home.x, f + home.z) }
    func spot(_ r: Float, _ f: Float, _ y: Float) -> Vec3 { Self.at(r + home.x, f + home.z, y + home.y) }
    private var steam: [Vec3] = [], drips: [(a: Vec3, b: Vec3, fall: Float)] = [], rng = SeededRandom(71)
    init(_ a: RegionAuthor) { self.a = a }

    // MARK: Ground

    private static func vertex(_ p: Vec3, _ n: Vec3, _ s: Surface, _ c: Vec3, _ w: Float) -> Vertex { Vertex(position: Vec4(p, Float(s.rawValue)), normal: Vec4(n, 0), color: Vec4(c, w)) }
    private mutating func plate(_ outline: [Vec2], y: Float, thick: Float, _ kind: Ground, wet: Bool, color: Vec3) {     // outline in (r, f), counter-clockwise seen from above
        var top = MeshData(), film = MeshData(); let c = outline.reduce(.zero, +) / Float(outline.count), paint = Vec3(powf(color.x, 2.2), powf(color.y, 2.2), powf(color.z, 2.2)), n = outline.count
        func p(_ q: Vec2, _ y: Float) -> Vec3 { spot(q.x, q.y, y) }
        for (up, h) in [(Float(1), y), (-1, y - thick)] {
            let base = UInt32(top.vertices.count); top.vertices.append(Self.vertex(p(c, h), Vec3(0, up, 0), .paving, paint * (up > 0 ? 1 : 0.5), up > 0 ? kind.rawValue : 3))
            for q in outline { top.vertices.append(Self.vertex(p(q, h), Vec3(0, up, 0), .paving, paint * (up > 0 ? 1 : 0.5), up > 0 ? kind.rawValue : 3)) }
            for i in 0..<UInt32(n) { let j = (i + 1) % UInt32(n); top.indices += up > 0 ? [base, base + 1 + i, base + 1 + j] : [base, base + 1 + j, base + 1 + i] }
        }
        for i in 0..<n {
            let q0 = outline[i], q1 = outline[(i + 1) % n], d = p(q1, 0) - p(q0, 0), out = Vec3(-d.z, 0, d.x).unit, sign: Float = simd_dot(out, p((q0 + q1) / 2, 0) - p(c, 0)) > 0 ? 1 : -1, base = UInt32(top.vertices.count)
            for (q, h) in [(q0, y), (q1, y), (q1, y - thick), (q0, y - thick)] { top.vertices.append(Self.vertex(p(q, h), out * sign, .paving, paint * (h == y ? 0.95 : 0.6), 3)) }
            top.indices += sign > 0 ? [base, base + 1, base + 2, base, base + 2, base + 3] : [base, base + 2, base + 1, base, base + 3, base + 2]
        }
        // Same facing for every triangle, whatever way round the outline came.
        for t in stride(from: 0, to: top.indices.count, by: 3) {
            let v = (0..<3).map { top.vertices[Int(top.indices[t + $0])] }
            if simd_dot(simd_cross(v[1].position.xyz - v[0].position.xyz, v[2].position.xyz - v[0].position.xyz), v[0].normal.xyz) < 0 { top.indices.swapAt(t + 1, t + 2) }
        }
        a.kit.addSolid(top)
        guard wet else { return }
        film.vertices = ([c] + outline).map { q in Self.vertex(p(c + (q - c) * 0.998, y + 0.018), .up, .wet, Vec3(repeating: 0.5), 0) }
        for i in 0..<UInt32(n) { film.indices += [0, 1 + i, 1 + (i + 1) % UInt32(n)] }
        a.kit.addVisual(film)
    }
    /// Rectangular deck; `y` is the walking height.
    mutating func deck(_ r: ClosedRange<Float>, _ f: ClosedRange<Float>, y: Float, thick: Float = 1, _ kind: Ground = .street, wet: Bool = true, color: UInt32 = 0x4A4D57, kerb: Bool = true) {
        plate([Vec2(r.lowerBound, f.lowerBound), Vec2(r.upperBound, f.lowerBound), Vec2(r.upperBound, f.upperBound), Vec2(r.lowerBound, f.upperBound)], y: y, thick: thick, kind, wet: wet, color: Pal.hex(color))
        guard kerb else { return }
        var b = MeshBuilder(); let w = r.upperBound - r.lowerBound, l = f.upperBound - f.lowerBound, mid = spot((r.lowerBound + r.upperBound) / 2, (f.lowerBound + f.upperBound) / 2, y), t = T.trs(mid, yaw: Self.yaw), paint = CityKit.trim
        for s in [Float(-1), 1] { b.box(Vec3(w + 0.16, 0.34, 0.22), bevel: 0.04, paint, t * .translation(Vec3(0, -0.13, s * (l * 0.5 - 0.03)))); b.box(Vec3(0.22, 0.34, l + 0.16), bevel: 0.04, paint, t * .translation(Vec3(s * (w * 0.5 - 0.03), -0.13, 0))) }
        a.kit.addVisual(b.mesh)
    }
    mutating func disc(_ c: Vec2, radius: Float, y: Float, thick: Float, clip z: Float, sides: Int = 40) {
        let u = Self.ahead, r = Self.right
        plate((0..<sides).map { let g = Float($0) / Float(sides) * 2 * .pi; var w = c + Vec2(cos(g), sin(g)) * radius; w.y = max(w.y, z); let d = w - Self.origin; return Vec2(simd_dot(d, r) - home.x, simd_dot(d, u) - home.z) }, y: y - home.y, thick: thick, .street, wet: true, color: Pal.hex(0x4A4D57))
    }
    /// Steps with a smooth ramp under the feet.
    mutating func stairs(_ p: Vec3, _ q: Vec3, width: Float) {        // (r, y, f)
        let from = spot(p.x, p.z, p.y), to = spot(q.x, q.z, q.y), n = max(Int(abs(to.y - from.y) / 0.24), 1), run = simd_distance(from.xz, to.xz) / Float(n), turn = yawOf(to - from); var b = MeshBuilder()
        for i in 0..<n { let c = lerp(from, to, (Float(i) + 0.5) / Float(n)); b.box(Vec3(width, 0.5, run + 0.04), bevel: 0.025, CityKit.pale, .trs(c - Vec3(0, 0.25, 0), yaw: turn)) }
        for s in [Float(-1), 1] { let o = yawRight(turn) * s * (width * 0.5 + 0.08); b.tube([from + o + Vec3(0, 0.95, 0), to + o + Vec3(0, 0.95, 0)], radii: [0.045, 0.045], segments: 6, CityKit.iron); for i in 0...4 { let c = lerp(from, to, Float(i) / 4) + o; b.tube([c - Vec3(0, 0.3, 0), c + Vec3(0, 0.95, 0)], radii: [0.035, 0.035], segments: 5, CityKit.iron) } }
        a.kit.addVisual(b.mesh)
        let side = yawRight(turn) * width * 0.5; var ramp = MeshData()
        for (c, s) in [(from, Float(-1)), (from, 1), (to, 1), (to, -1)] { ramp.vertices.append(Self.vertex(c + side * s, .up, .stone, .zero, 0)) }
        ramp.indices = [0, 1, 2, 0, 2, 3]; if simd_cross(ramp.vertices[1].position.xyz - from, ramp.vertices[2].position.xyz - from).y < 0 { ramp.indices = [0, 2, 1, 0, 3, 2] }
        a.kit.addCollider(ramp)
    }

    // MARK: Things

    mutating func put(_ id: MeshID, _ r: Float, _ f: Float, _ y: Float, face: Float = 0, scale: Float = 1, tint: Vec3 = Vec3(1, 1, 1), solid: Vec3? = nil) {
        a.kit.prop(id, .trs(spot(r, f, y), yaw: Self.face(face), scale: Vec3(repeating: scale)), tint: tint)
        if let solid { a.kit.blocker(box: solid * scale, at: spot(r, f, y), yaw: Self.face(face)) }
    }
    mutating func light(_ r: Float, _ f: Float, _ y: Float, _ color: Vec3, radius: Float = 8) { a.kit.light(spot(r, f, y), radius: radius, color: color) }
    /// Rooms stacked on a 5 x 5 m plot, each floor pushed a little out of line; its front is on the side of `face`.
    mutating func house(_ r: Float, _ f: Float, _ y: Float, face: Float, _ floors: [MeshID], roof: MeshID? = .cityRoof, tint: Vec3 = Vec3(1, 1, 1), shift: Float = 0.28) {
        var h = y; let out = Self.dir(face)
        for (i, id) in floors.enumerated() {
            let shop = id == .cityShopOpen || id == .cityShopShut, push = i == 0 ? 0 : (rng.unit() - 0.4) * shift, slide = i == 0 ? 0 : (rng.unit() - 0.5) * shift, t = tint * rng.range(0.86, 1.12)
            put(id, r + out.x * push + out.y * slide, f + out.y * push - out.x * slide, h, face: face, tint: t); h += shop ? 3.6 : 3.2
        }
        if let roof { put(roof, r, f, h, face: face, tint: tint) }
        a.kit.blocker(box: Vec3(4.96, h - y + (roof == nil ? 0 : 0.7), 4.96), at: spot(r, f, y), yaw: Self.face(face))
    }
    /// A sign and the light it throws.
    mutating func sign(_ id: MeshID, _ r: Float, _ f: Float, _ y: Float, face: Float, _ hue: Vec3, scale: Float = 1, glow: Float = 1.6) {
        put(id, r, f, y, face: face, scale: scale, tint: hue); let d = Self.dir(face); light(r + d.x * 1.4, f + d.y * 1.4, y - 0.6, hue * glow, radius: 8.5 * scale)
    }
    mutating func awning(_ r: Float, _ f: Float, _ y: Float, face: Float, tint: Vec3 = Vec3(1, 1, 1)) {
        put(.cityAwning, r, f, y, face: face, tint: tint); let d = Self.dir(face), c = Vec2(r, f) + d * 1.7, s = Vec2(d.y, -d.x) * 2.1
        drips.append((spot(c.x - s.x, c.y - s.y, y - 0.9), spot(c.x + s.x, c.y + s.y, y - 0.9), 3))
    }
    mutating func lamp(_ r: Float, _ f: Float, _ y: Float, face: Float) {
        put(.cityLamp, r, f, y, face: face, solid: Vec3(0.3, 3, 0.3)); let d = Self.dir(face); light(r + d.x * 0.75, f + d.y * 0.75, y + 3.0, Hue.lamp * 0.9, radius: 9)
    }
    mutating func vent(_ r: Float, _ f: Float, _ y: Float) { put(.cityVent, r, f, y, solid: Vec3(1.2, 0.34, 0.8)); steam.append(spot(r, f, y + 0.4)) }
    mutating func smoke(_ r: Float, _ f: Float, _ y: Float) { steam.append(spot(r, f, y)) }
    mutating func drip(_ p: Vec3, _ q: Vec3, fall: Float) { drips.append((spot(p.x, p.z, p.y), spot(q.x, q.z, q.y), fall)) }
    /// Rails between two points on a deck, in (r, f).
    mutating func rails(_ p: Vec2, _ q: Vec2, _ y: Float) {
        let d = q - p, l = simd_length(d), n = max(Int((l / 2.5).rounded()), 1), along = abs(d.x) > abs(d.y)
        for i in 0..<n { let c = p + d * ((Float(i) + 0.5) / Float(n)); a.kit.prop(.cityRail, .trs(spot(c.x, c.y, y), yaw: Self.face(along ? 0 : .pi / 2), scale: Vec3(l / Float(n) / 2.5, 1, 1))) }
        let c = (p + q) / 2; a.kit.blocker(box: Vec3(along ? l : 0.1, 1.05, along ? 0.1 : l), at: spot(c.x, c.y, y), yaw: Self.yaw)
    }
    /// Line of light along an edge that is meant to be jumped from or to.
    mutating func lip(_ p: Vec2, _ q: Vec2, _ y: Float, _ hue: Vec3 = Hue.amber) {
        let c = (p + q) / 2, d = q - p; a.kit.prop(.cityStrip, .trs(spot(c.x, c.y, y + 0.02), yaw: Self.face(abs(d.x) > abs(d.y) ? 0 : .pi / 2), scale: Vec3(simd_length(d) / 5, 0.7, 1)), tint: hue)
    }
    /// Cables from one hook to another.
    mutating func cables(_ p: Vec3, _ q: Vec3, _ id: MeshID = .cityCables, long: Float = 10) {
        let from = spot(p.x, p.z, p.y), to = spot(q.x, q.z, q.y), d = to - from; let l = d.length, flat = d.flat.length
        let turn = id == .cityLaundry ? yawOf(d) + .pi / 2 : yawOf(d)
        let pitch = atan2(d.y, flat); a.kit.prop(id, .translation((from + to) / 2) * .rotY(turn) * (id == .cityLaundry ? .rotZ(pitch) : .rotX(pitch)) * T.scale(id == .cityLaundry ? Vec3(l / long, 1, 1) : Vec3(1, l / 10, l / long)))
    }
    /// A fish of light circling over (r, f): it is part of the ground mesh but swims in the vertex shader.
    mutating func fish(_ r: Float, _ f: Float, _ y: Float, length l: Float, orbit: Float, phase: Float, _ hue: Vec3) {
        var m = MeshData(); let pivot = spot(r, f, y), n = 18, sides = 10
        func ring(_ u: Float) -> (Float, Float) { let k = pow(max(sin(pow(u, 0.72) * .pi), 0), 0.8); return (0.21 * l * k + 0.012 * l, 0.085 * l * k + 0.006 * l) }
        func add(_ along: Float, _ up: Float, _ out: Float, _ shade: Float) {
            let ang = phase + along * l / orbit, p = Vec3(cos(ang) * (orbit + out), up, sin(ang) * (orbit + out))
            m.vertices.append(Vertex(position: Vec4(pivot + p, Float(Surface.holo.rawValue)), normal: Vec4(-p.x, phase * 0.159, -p.z, 0), color: Vec4(hue * shade, clamp(along, 0, 1))))
        }
        for i in 0...n { let u = Float(i) / Float(n), (h, w) = ring(u); for s in 0...sides { let g = Float(s) / Float(sides) * 2 * .pi; let stripe: Float = fmodf(u * 9 + 0.18 * cos(g), 1) < 0.35 ? 1.5 : 0.75; add(u * 0.82, sin(g) * h, cos(g) * w, stripe) } }
        let row = UInt32(sides + 1); for i in 0..<UInt32(n) { for s in 0..<UInt32(sides) { let q = i * row + s; m.indices += [q, q + 1, q + row, q + 1, q + row + 1, q + row] } }
        func fin(_ pts: [(Float, Float, Float)]) { let base = UInt32(m.vertices.count); for p in pts { add(p.0, p.1 * l, p.2 * l, 1.15) }; for i in 1..<UInt32(pts.count - 1) { m.indices += [base, base + i, base + i + 1] } }
        fin([(0.80, 0, 0), (0.92, 0.16, 0.01), (1.10, 0.27, 0.02), (1.02, 0.10, 0), (0.95, 0, 0), (1.02, -0.10, 0), (1.08, -0.24, 0.02), (0.90, -0.13, 0.01)])
        fin([(0.26, 0.17, 0), (0.40, 0.33, 0), (0.62, 0.30, 0), (0.70, 0.10, 0), (0.48, 0.16, 0)]); fin([(0.24, -0.05, 0.07), (0.36, -0.14, 0.22), (0.46, -0.16, 0.20), (0.34, -0.05, 0.08)]); fin([(0.24, -0.05, -0.07), (0.36, -0.14, -0.22), (0.46, -0.16, -0.20), (0.34, -0.05, -0.08)])
        a.kit.addVisual(m)
    }

    // MARK: Route, in street metres

    mutating func walk(_ p: Vec2...) { let q = p.map { spot($0.x, $0.y) }; a.walk(q) }
    mutating func hop(_ r: Float, _ f: Float, _ y: Float, double: Bool = false) { a.jump(at: spot(r, f, y), double: double) }
    mutating func foe(_ k: EnemyKind, _ r: Float, _ f: Float, _ y: Float, leash: Float, as cast: GloamKind? = nil) { a.enemy(k, at: spot(r, f), leash: leash, below: y + home.y + 1, as: cast) }
    mutating func seeds(_ p: [Vec2], _ n: Int, _ y: Float) { let q = p.map { spot($0.x, $0.y) }; a.glimmers(q, count: n, below: y + home.y + 1.5) }
}
