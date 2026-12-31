import Foundation
import simd

/// The elevated streets between the districts of Neverdusk, the drained canal, and everything the hoverboard can lock onto.
/// All points here are grid metres (right, up, ahead), never moved by `district`.
extension City {
    static func road(_ p: [Vec3], width: Float = 6) -> RideRoad { .along(p.map { at($0.x, $0.z, $0.y) }, width: width, surface: .stone) }
    /// Grid metres of a point of the sheet.
    static func grid(_ p: Vec3) -> Vec3 { let d = p.xz - origin; return Vec3(simd_dot(d, right), p.y, simd_dot(d, ahead)) }

    private static func vertex(_ p: Vec3, _ n: Vec3, _ s: Surface, _ c: Vec3, _ w: Float) -> Vertex { Vertex(position: Vec4(p, Float(s.rawValue)), normal: Vec4(n, 0), color: Vec4(powf(c.x, 2.2), powf(c.y, 2.2), powf(c.z, 2.2), w)) }

    /// Lays a street along `r`: wet paving between low kerbs on a dark girder, engines below. Where a deck already carries it, only riders hear of it.
    /// `lamps` metres between lamps (0 = none), `hue` the little lights in the kerb.
    mutating func street(_ r: RideRoad, lamps: Float = 27, hue: Vec3 = Hue.lamp, engines: Bool = true) {
        let n = r.line.count, h = r.width * 0.5, edge = h + 0.55
        let bare = r.line.indices.map { i in [-0.42, 0, 0.42].contains { x in let p = r.line[i] + r.right(at: i) * (Float(x) * r.width); return a.kit.ground.sample(p.xz, below: p.y + 0.4).map { p.y - $0.y > 0.14 } ?? true } }
        a.kit.open(r)
        // Across: outer edge of the kerb, its top, its foot, and the roadway.
        let cut: [(x: Float, y: Float)] = [(-edge, 0.14), (-h - 0.08, 0.14), (-h, 0), (-h * 0.5, 0.012), (0, 0.02), (h * 0.5, 0.012), (h, 0), (h + 0.08, 0.14), (edge, 0.14)]
        var top = MeshData(), film = MeshData(), solid = MeshData(), body = MeshBuilder()
        func at(_ i: Int, _ x: Float, _ y: Float) -> Vec3 {
            let meet = bare[i] ? 0 : Float(0.05); return r.line[i] + r.right(at: i) * x + Vec3(0, y - meet, 0)
        }
        func strip(_ m: inout MeshData, _ i: Int, _ a: (Float, Float), _ b: (Float, Float), _ paint: (Vec3, Vec3) -> Vertex) {
            let p = [at(i, a.0, a.1), at(i, b.0, b.1), at(i + 1, b.0, b.1), at(i + 1, a.0, a.1)], nn = simd_cross(p[1] - p[0], p[3] - p[0]).unit, s = UInt32(m.vertices.count)
            m.vertices += p.map { paint($0, nn) }; m.indices += [s, s + 1, s + 2, s, s + 2, s + 3]
        }
        let paving = Pal.hex(0x464953), stone = Pal.hex(0x3A3E48), dark = Pal.hex(0x262A33)
        for i in 0..<(n - 1) where bare[i] || bare[i + 1] {
            for k in 0..<(cut.count - 1) {
                let p = cut[k], q = cut[k + 1], kerb = k < 2 || k > 5
                strip(&top, i, (p.x, p.y), (q.x, q.y)) { Self.vertex($0, $1, kerb ? .matte : .paving, kerb ? stone * 1.25 : paving, 0) }
                if !kerb { strip(&film, i, (p.x, p.y + 0.018), (q.x, q.y + 0.018)) { v, nn in Vertex(position: Vec4(v, Float(Surface.wet.rawValue)), normal: Vec4(nn, 0), color: Vec4(0.5, 0.5, 0.5, 0)) } }
            }
            // The girder: a deep lip, then a belly drawn in.
            let under: [(Float, Float)] = [(-edge, 0.14), (-edge, -0.42), (-h * 0.72, -0.66), (-h * 0.42, -1.5), (h * 0.42, -1.5), (h * 0.72, -0.66), (edge, -0.42), (edge, 0.14)]
            for k in 0..<(under.count - 1) { strip(&top, i, under[k + 1], under[k]) { Self.vertex($0, $1, .paving, k == 0 || k == 6 ? stone : dark, 3) } }
            for (p, q) in [((-edge, Float(0.14)), (-h, Float(0))), ((-h, 0), (h, 0)), ((h, 0), (edge, 0.14))] { strip(&solid, i, p, q) { Self.vertex($0, $1, .stone, .zero, 0) } }
            strip(&solid, i, (-edge, -1), (-edge, 0.14)) { Self.vertex($0, $1, .stone, .zero, 0) }; strip(&solid, i, (edge, 0.14), (edge, -1)) { Self.vertex($0, $1, .stone, .zero, 0) }; strip(&solid, i, (edge, -1), (-edge, -1)) { Self.vertex($0, $1, .stone, .zero, 0) }
        }
        a.kit.addVisual(top); a.kit.addVisual(film); a.kit.addCollider(solid)
        // Ribs, kerb lights, lamps, engines.
        var along: Float = 0, rib: Float = 2, spark: Float = 4, lamp = lamps * 0.6, engine: Float = 9, side: Float = 1
        for i in 1..<(n - 1) {
            let d = r.line[i + 1] - r.line[i]; along += d.length; guard bare[i], bare[i - 1], bare[i + 1] else { continue }
            let yaw = yawOf(d), t = simd_float4x4.trs(r.line[i], yaw: yaw) * .rotZ(-(i < r.bank.count ? r.bank[i] : 0))
            if along > rib { rib = along + 5.2; for s in [Float(-1), 1] { body.box(Vec3(0.34, 0.95, 0.42), bevel: 0.05, CityKit.trim, t * .translation(Vec3(s * (edge - 0.02), -0.42, 0))) }; body.box(Vec3(h * 1.5, 0.22, 0.34), bevel: 0.03, CityKit.trim, t * .translation(Vec3(0, -1.5, 0))) }
            if along > spark { spark = along + 5.2; for s in [Float(-1), 1] { body.box(Vec3(0.10, 0.045, 0.62), bevel: 0.015, CityKit.neon(1.7, hue / max(hue.max(), 1) * 0.9), t * .translation(Vec3(s * (h + 0.28), 0.15, 0))) } }
            if lamps > 0, along > lamp {
                lamp = along + lamps; let out = r.right(at: i) * side, foot = r.line[i] + out * (edge + 0.05) + Vec3(0, 0.02, 0), turn = yawOf(-out)
                body.box(Vec3(0.7, 0.5, 0.7), bevel: 0.06, CityKit.trim, .trs(foot - Vec3(0, 0.24, 0), yaw: yaw))
                a.kit.prop(.cityLamp, .trs(foot, yaw: turn)); a.kit.blocker(foot, bottom: 0.12, top: 0.08, height: 3.4); a.kit.light(foot - out * 0.8 + Vec3(0, 3, 0), radius: 10, color: Hue.lamp * 0.95); side = -side
            }
            if engines, along > engine { engine = along + 26; a.kit.prop(.cityEngine, .trs(r.line[i] - Vec3(0, 1.2, 0), yaw: yaw, scale: Vec3(repeating: 0.82))) }
        }
        a.kit.addVisual(body.mesh)
    }

    /// A handrail along one side of a street (`side` -1 left, 1 right) between two shares of its length; the board can ride it.
    mutating func handrail(_ r: RideRoad, _ from: Float, _ to: Float, side: Float, height: Float = 0.85, tint: Vec3 = Vec3(0.34, 0.38, 0.46)) {
        let n = Float(r.line.count - 1), i0 = Int(from * n), i1 = Int(to * n), x = side * (r.width * 0.5 + 0.34)
        a.kit.rail(stride(from: i0, through: i1, by: 3).map { r.line[$0] + r.right(at: $0) * x + Vec3(0, height + 0.12, 0) }, posts: 3.4, tint: tint)
    }
    /// A cable or beam somewhere in town, in grid metres; `built` when something else already shows it.
    mutating func cableway(_ p: [Vec3], built: Bool = false, posts: Float = 0) { a.kit.rail(p.map { Self.at($0.x, $0.z, $0.y) }, posts: posts, shown: !built, tint: Vec3(0.42, 0.46, 0.55)) }

    /// The canal along r at `f`: a flat bed with curved sides the board can carve up, quay walls above. `bed` gives the floor at each r.
    mutating func canal(from r0: Float, to r1: Float, f: Float, wall: Float = 4.6, bed: (Float) -> Float) {
        let flat: Float = 3.3, step: Float = 3, n = Int(((r1 - r0) / step).rounded()), arc = 7
        var top = MeshData(), solid = MeshData(), film = MeshData()
        // Across, from the left lip to the right one: up a quarter pipe that ends steep.
        let half: [(Float, Float)] = (0...arc).map { let g = Float($0) / Float(arc) * 0.92; return (flat + sin(g) * 3.3, (1 - cos(g)) * 3.3) }
        let cut = half.reversed().map { (-$0.0, $0.1) } + [(-flat * 0.5, 0), (flat * 0.5, 0)] + half
        func p(_ i: Int, _ k: Int) -> Vec3 { let x = r0 + Float(i) * step; return Self.at(x, f + cut[k].0, bed(x) + cut[k].1) }
        let paint = Pal.hex(0x3C4147)
        for i in 0..<n { for k in 0..<(cut.count - 1) {
            let q = [p(i, k), p(i + 1, k), p(i + 1, k + 1), p(i, k + 1)]; var nn = simd_cross(q[1] - q[0], q[3] - q[0]).unit; let flip = nn.y < 0; if flip { nn = -nn }
            // Smooth over the curve: the normal of an edge is the mean of its two faces, worked out from the profile itself.
            func normal(_ k: Int) -> Vec3 { let l = cut[max(k - 1, 0)], m = cut[min(k + 1, cut.count - 1)], d = Vec2(m.0 - l.0, m.1 - l.1), u = Self.ahead; return (Vec3(0, d.x, 0) - Vec3(u.x, 0, u.y) * d.y).unit }
            let nk = [normal(k), normal(k), normal(k + 1), normal(k + 1)], s = UInt32(top.vertices.count), tri = flip ? [s, s + 2, s + 1, s, s + 3, s + 2] : [s, s + 1, s + 2, s, s + 2, s + 3]
            for j in 0..<4 { top.vertices.append(Self.vertex(q[j], nk[j], .paving, paint * (nn.y < 0.8 ? 1.12 : 1), 3)); solid.vertices.append(Self.vertex(q[j], nn, .stone, .zero, 0)) }
            top.indices += tri; solid.indices += tri
            if nn.y > 0.97 { let g = UInt32(film.vertices.count); film.vertices += q.map { Vertex(position: Vec4($0 + Vec3(0, 0.02, 0), Float(Surface.wet.rawValue)), normal: Vec4(0, 1, 0, 0), color: Vec4(0.5, 0.5, 0.5, 0)) }; film.indices += tri.map { $0 - s + g } }
        } }
        a.kit.addVisual(top); a.kit.addVisual(film); a.kit.addCollider(solid)
        for i in 0..<Int(((r1 - r0) / 6).rounded()) { for s in [Float(-1), 1] {
            let x = r0 + 3 + Float(i) * 6; a.kit.prop(.cityCanalWall, .trs(Self.at(x, f + s * 6.0, wall), yaw: Self.face(s > 0 ? .pi : 0)))
        } }
        for s in [Float(-1), 1] { a.kit.blocker(box: Vec3(r1 - r0, wall + 2, 0.8), at: Self.at((r0 + r1) / 2, f + s * 6.5, -2), yaw: Self.yaw) }
    }
    /// Shallow water between two r in the canal.
    mutating func shallows(_ r0: Float, _ r1: Float, f: Float, level: Float, half: Float = 4.4) {
        var m = MeshData(); let n = Int((r1 - r0) / 3), c = Vec3(1.6, 0.10, 0.13)                          // red over one: this film is a pool everywhere
        for i in 0...n { for s in [Float(-1), 0, 1] { m.vertices.append(MeshBuilder.vertex(Self.at(lerp(r0, r1, Float(i) / Float(n)), f + s * half, level), .up, .init(c, .wet))) } }
        for i in 0..<UInt32(n) { for k in 0..<UInt32(2) { let q = i * 3 + k; m.indices += [q, q + 3, q + 4, q, q + 4, q + 1] } }
        if simd_cross(m.vertices[3].position.xyz - m.vertices[0].position.xyz, m.vertices[4].position.xyz - m.vertices[0].position.xyz).y < 0 { for t in stride(from: 0, to: m.indices.count, by: 3) { m.indices.swapAt(t + 1, t + 2) } }
        a.kit.addVisual(m); a.kit.rideWater([Self.at(r0, f, level), Self.at(r1, f, level)], radius: half + 1, level: level)
    }
    /// The hanging tram from p to q (grid metres of the running face): beams, pylons to the depths, two cars, and a rail on top for riders.
    mutating func tramline(_ p: Vec3, _ q: Vec3, pylons: [Float], period: Float) {
        let from = Self.at(p.x, p.z, p.y), to = Self.at(q.x, q.z, q.y), d = to - from, l = d.length, n = max(Int((l / 12).rounded()), 1), yaw = yawOf(d), pitch = asin(clamp(d.y / l, -1, 1))
        for i in 0..<n { a.kit.prop(.cityViaduct, .translation(from + d * ((Float(i) + 0.5) / Float(n))) * .rotY(yaw) * .rotX(pitch) * .scale(Vec3(1, 1, l / Float(n) / 12))) }
        for t in pylons { a.kit.prop(.cityPylon, .trs(from + d * t, yaw: yaw)) }
        let u = d.unit * 5
        for k in 0..<2 { let s = Float(k); _ = a.platform(.cityTram, from: from + u + d * 0.52 * s, to: from + u + d * (0.40 + 0.52 * s), period: period, phase: 0.3 * s, yaw: yaw) }
        a.kit.rail((0...n).map { from + d * (Float($0) / Float(n)) + Vec3(0, 1.08, 0) }, posts: 0, shown: true, tint: Vec3(0.30, 0.34, 0.42))
        var b = MeshBuilder(); b.box(Vec3(0.9, 1.5, l), bevel: 0, .init(.zero), .translation((from + to) * 0.5 + Vec3(0, 0.22, 0)) * .rotY(yaw) * .rotX(pitch)); a.kit.addCollider(b.mesh)
    }
}
