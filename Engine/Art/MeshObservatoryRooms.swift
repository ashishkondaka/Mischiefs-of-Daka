import Foundation
import simd

/// Nine lamplighters slept off the stairs of the observatory. Every room is the same stone cell; what stands in it tells whose it was.
/// The cloth keeps its colour, but only a lamp brings it out.
nonisolated extension MeshLibrary {
    private typealias T = simd_float4x4
    private static let bronze = Rime.bronze, bronzeDark = Rime.bronzeDark, steel = Rime.steel, snow = Paint(Rime.snow, .matte)
    private static let oak = Paint(Rime.oak, .wood), oakDark = Paint(Rime.oakDark, .wood), linen = Paint(Rime.linen, .fabric), paper = Paint(Pal.hex(0xBDB49F), .matte)

    // MARK: Cell

    private static let half: Float = 1.70, back: Float = 1.25, front: Float = -1.45, spring: Float = 1.80, rise: Float = 1.25
    private static func vault(_ a: Float, _ out: Float = 0) -> Vec2 { Vec2(-cos(a) * (half + out), spring + sin(a) * (rise + out)) }

    /// Stone cell with a vaulted ceiling, 4.1 m wide, 3.2 m deep, 3.6 m tall, open to -Z, with a door leaf that stands open on the left.
    private static func cell(_ letter: Character, wall: Vec3, trim: Vec3, frost: Float = 1, seed: Int32) -> MeshBuilder {
        var b = MeshBuilder(); let depth = back - front, mid = (back + front) / 2
        func outline(_ out: Float) -> [Vec2] { [Vec2(-half - out, 0)] + (0...10).map { vault(Float($0) / 10 * .pi, out) } + [Vec2(half + out, 0)] }
        let along = [T.translation(Vec3(0, 0, back + 0.02)), .translation(Vec3(0, 0, mid)), .translation(Vec3(0, 0, front + 0.05))]
        var k = b.mark; b.sweep(outline(0), along, closed: false, smooth: true, .init(wall, .matte)); b.blend(from: k, trim) { p, _ in p.y < 0.95 ? 1 : 0 }     // painted plaster, panelled below
        b.patches(from: k, Rime.slateDark, 0.45, scale: 0.9, seed: Float(seed)); b.blend(from: k, Rime.snow) { p, _ in smoothstep01((-0.75 - p.z) * 1.4 + Noise.fbm(p * 2) * 0.6) * 0.6 * frost }
        for s in [Float(-1), 1] {
            for i in 0..<5 { b.box(Vec3(0.05, 0.86, 0.51), bevel: 0, .init(trim * (0.92 + 0.12 * Noise.hash(Int32(i), Int32(s), seed)), .wood), .translation(Vec3(s * (half - 0.015), 0.46, front + 0.30 + 0.53 * Float(i)))) }
            b.box(Vec3(0.09, 0.07, depth), bevel: 0.015, oak, .translation(Vec3(s * (half - 0.03), 0.95, mid)))
        }
        for i in 0..<7 { b.box(Vec3(0.465, 0.86, 0.05), bevel: 0, .init(trim * (0.92 + 0.12 * Noise.hash(Int32(i), 5, seed)), .wood), .translation(Vec3(-1.44 + 0.48 * Float(i), 0.46, back - 0.015))) }; b.box(Vec3(half * 2, 0.07, 0.09), bevel: 0.015, oak, .translation(Vec3(0, 0.95, back - 0.03)))
        // Back wall as one piece, then the outer shell: courses of stone, a vault of copper sheets, snow.
        var wallFace = MeshData(); let o = outline(0.02); wallFace.vertices.append(MeshBuilder.vertex(Vec3(0, 1.4, back), Vec3(0, 0, -1), .init(wall, .matte))); for p in o { wallFace.vertices.append(MeshBuilder.vertex(Vec3(p.x, p.y, back), Vec3(0, 0, -1), .init(wall * 0.94, .matte))) }
        for i in 1...UInt32(o.count) { wallFace.indices += [0, i, i % UInt32(o.count) + 1] }; b.add(wallFace)
        for s in [Float(-1), 1] { for j in 0..<5 { for i in 0..<3 { let h = Noise.hash(Int32(i), Int32(j), seed + Int32(s)), z0 = max(front + 0.02 + (Float(i) - (j % 2 == 0 ? 0 : 0.5)) * 1.1, front + 0.02), z1 = min(front + 0.02 + (Float(i) + (j % 2 == 0 ? 1 : 0.5)) * 1.1, back + 0.30); if z1 - z0 < 0.05 { continue }; b.box(Vec3(0.33 + 0.05 * h, 0.40, z1 - z0 - 0.012), bevel: 0.035, .init(Rime.slate * (0.80 + 0.32 * h), .stone), .translation(Vec3(s * (half + 0.20), 0.20 + 0.41 * Float(j) - 0.02, (z0 + z1) / 2))) } } }
        k = b.mark; b.sweep([Vec2(-half - 0.36, spring + 0.10)] + (0...10).map { vault(Float($0) / 10 * .pi, 0.36) } + [Vec2(half + 0.36, spring + 0.10), Vec2(half + 0.02, spring - 0.02)] + (0...10).map { vault(.pi - Float($0) / 10 * .pi, 0.03) } + [Vec2(-half - 0.02, spring - 0.02)], [.translation(Vec3(0, 0, back + 0.30)), .translation(Vec3(0, 0, mid)), .translation(Vec3(0, 0, front + 0.02))], caps: false, .init(Rime.patina, .matte)); b.patches(from: k, Rime.patinaDark, 0.6, scale: 1.0, seed: Float(seed))
        for i in 0..<5 { let z = lerp(front + 0.12, back + 0.22, Float(i) / 4); b.sweep([Vec2(0.03, -0.02), Vec2(0.03, 0.05), Vec2(-0.03, 0.05), Vec2(-0.03, -0.02)], (0...10).map { q in let a = Float(q) / 10 * .pi, p = vault(a, 0.36); return .translation(Vec3(p.x, p.y, z)) * T(columns: (Vec4(0, 0, 1, 0), Vec4(-cos(a), sin(a), 0, 0), Vec4(-sin(a), -cos(a), 0, 0), Vec4(0, 0, 0, 1))) }, caps: false, .init(Rime.patinaDark, .matte)) }
        b.box(Vec3(half * 2 + 0.6, spring + 0.1, 0.30), bevel: 0.03, .init(Rime.slate * 0.9, .stone), .translation(Vec3(0, spring / 2, back + 0.17))); b.slab((0...10).map { let p = vault(.pi - Float($0) / 10 * .pi, 0.30); return Vec2(p.x, p.y) }, depth: 0.28, bevel: 0.02, .init(Rime.slate * 0.9, .stone), .translation(Vec3(0, 0, back + 0.17)))
        b.ring(0.34, 0.07, segments: 18, sides: 6, .init(Rime.slatePale, .stone), .translation(Vec3(-0.6, 2.05, back + 0.32)) * .rotX(.pi / 2))
        // Round window over the bed, both sides.
        b.cylinder(bottom: 0.30, top: 0.30, height: 0.36, segments: 18, .init(Pal.hex(0x51707E), .crystal), .translation(Vec3(-0.6, 2.05, back - 0.02)) * .rotX(.pi / 2)); b.ring(0.31, 0.045, segments: 20, sides: 6, oak, .translation(Vec3(-0.6, 2.05, back - 0.03)) * .rotX(.pi / 2)); for a in [Float(0), .pi / 2] { b.box(Vec3(0.62, 0.03, 0.03), bevel: 0, oak, .translation(Vec3(-0.6, 2.05, back - 0.045)) * .rotZ(a)) }
        // Arch of the doorway, sill, floor boards.
        for i in 0..<11 { let a = (Float(i) + 0.5) / 11 * .pi, p = vault(a, 0.17), h = Noise.hash(Int32(i), 3, seed); b.box(Vec3(0.60, i == 5 ? 0.52 : 0.42, i == 5 ? 0.42 : 0.34), bevel: 0.05, .init(Rime.slatePale * (0.78 + 0.26 * h), .stone), .translation(Vec3(p.x, p.y, front - 0.02)) * .rotZ(atan2(cos(a) * rise, sin(a) * half))) }
        for s in [Float(-1), 1] { for j in 0..<4 { let h = Noise.hash(Int32(j), Int32(s), seed); b.box(Vec3(0.42 + 0.06 * Float(j % 2), 0.44, 0.36), bevel: 0.045, .init(Rime.slatePale * (0.78 + 0.26 * h), .stone), .translation(Vec3(s * (half + 0.17), 0.22 + 0.45 * Float(j), front - 0.02))) } }
        b.box(Vec3(half * 2 + 0.8, 0.40, depth + 0.45), bevel: 0.05, .init(Rime.slateDark, .stone), .translation(Vec3(0, -0.225, mid + 0.06)))
        for i in 0..<7 { let h = Noise.hash(Int32(i), 7, seed); b.box(Vec3(0.478, 0.05, depth), bevel: 0, .init(Rime.oak * (0.74 + 0.3 * h), .wood), .translation(Vec3(-1.46 + 0.487 * Float(i), -0.015, mid))) }
        // Door leaf, 1.7 m, round-topped, opened outwards; the letter is on a board over the arch, where nobody can shut it away.
        let door = T.translation(Vec3(-half - 0.02, 0.02, front - 0.18)) * .rotY(1.95) * .translation(Vec3(0.50, 0, 0)); var leaf: [Vec2] = [Vec2(-0.48, 0), Vec2(0.48, 0), Vec2(0.48, 1.28)]; leaf += (1..<8).map { let a = Float($0) / 8 * .pi; return Vec2(cos(a) * 0.48, 1.28 + sin(a) * 0.42) }; leaf.append(Vec2(-0.48, 1.28))
        b.slab(leaf, depth: 0.07, bevel: 0.014, .init(trim, .wood), door); for y in [Float(0.35), 1.15] { b.box(Vec3(0.84, 0.10, 0.11), bevel: 0.015, bronzeDark, door * .translation(Vec3(-0.03, y, 0))) }; for x in [Float(-0.16), 0.16] { b.box(Vec3(0.022, 1.42, 0.078), bevel: 0, oakDark, door * .translation(Vec3(x, 0.76, 0))) }; for z in [Float(-0.075), 0.075] { b.puff(Vec3(repeating: 0.045), 2, bronze, door * .translation(Vec3(0.36, 0.78, z))) }
        let sign = T.translation(Vec3(0, spring + rise + 0.27, front - 0.26)); b.cylinder(bottom: 0.30, top: 0.30, height: 0.07, segments: 24, .init(trim * 0.8, .wood), sign * .translation(Vec3(0, 0, 0.035)) * .rotX(-.pi / 2)); b.ring(0.30, 0.028, segments: 20, sides: 5, bronze, sign * .rotX(.pi / 2)); write(&b, letter, 0.30, 0.026, .init(Pal.hex(0xC4B48E), .matte), sign * .translation(Vec3(0, 0, -0.042)))
        // Snow on the roof and what the wind has carried in.
        let top = (0...8).map { i in let u = Float(i) / 8; return vault((0.20 + 0.56 * u) * .pi, 0.37 + 0.24 * sqrt(max(1 - (u * 2 - 1) * (u * 2 - 1), 0))) }, under = (0...4).map { vault((0.76 - 0.14 * Float($0)) * .pi, 0.33) }
        k = b.mark; b.sweep((top + under).reversed(), (0...5).map { .translation(Vec3(0, 0, lerp(back + 0.26, front + 0.22, Float($0) / 5))) }, smooth: true, snow); b.warp(from: k) { p in p.y > spring + 0.6 ? p + Vec3(0, 0.10 * Noise.fbm(p * 1.6 + Float(seed)), 0.16 * Noise.fbm(p * 1.3 + 4 + Float(seed))) : p }; b.recomputeNormals(from: k); b.blend(from: k, Rime.ice) { _, n in smoothstep01(0.35 - n.y) * 0.5 }
        b.rime(from: 0, 0.55 * max(frost, 0.4), above: 0.8, scale: 2.2)
        if frost > 0.1 { for i in 0..<6 { let h = Noise.hash(Int32(i), 9, seed), x = -1.45 + 0.58 * Float(i); b.puff(Vec3(0.44 + 0.2 * h, (0.08 + 0.10 * h) * frost, 0.34 + 0.2 * h * frost), 3, snow, .translation(Vec3(x, 0.0, front + 0.02 + 0.1 * h))) } }
        for i in 0..<9 { let a = (0.14 + 0.09 * Float(i)) * .pi, p = vault(a, -0.02); if Noise.hash(Int32(i), 4, seed) < 0.25 { continue }; b.icicles(Vec3(p.x - 0.12, p.y + 0.02, front - 0.16), Vec3(p.x + 0.12, p.y + 0.02, front - 0.16), count: 2, length: 0.06...(0.18 + 0.34 * frost), seed: Int32(i) + seed) }
        return b
    }

    // MARK: Furniture

    /// Bed along the back wall from x0 to x1, with a mattress, pillow and blanket. `sag` for heavy sleepers, `rumple` for people in a hurry.
    private static func bed(_ b: inout MeshBuilder, _ x0: Float = -1.60, _ x1: Float = 0.75, width: Float = 0.92, y: Float = 0.34, blanket: Vec3, stripe: Vec3, sag: Float = 0, rumple: Float = 0.3, pillow: Float = 1, turned: Bool = false, seed: Float = 0) {
        let z = back - 0.08 - width / 2, l = x1 - x0, c = (x0 + x1) / 2
        for x in [x0, x1] { let h: Float = x == x0 ? y + 0.62 : y + 0.34; b.softBox(Vec3(0.09, h, width + 0.06), round: 0.035, oak, .translation(Vec3(x, h / 2, z))); b.softBox(Vec3(0.13, 0.08, width + 0.12), round: 0.035, oakDark, .translation(Vec3(x, h, z))) }
        for s in [Float(-1), 1] { b.box(Vec3(l, 0.18, 0.06), bevel: 0.015, oak, .translation(Vec3(c, y - 0.10, z + s * (width / 2 - 0.02)))) }
        func dip(_ p: Vec3) -> Float { let u = (p.x - x0) / l; return sag * sin(clamp(u, 0, 1) * .pi) * (1 - 0.3 * abs(p.z - z) / width) }
        var k = b.mark; b.softBox(Vec3(l - 0.1, 0.22, width - 0.06), round: 0.08, cuts: 2, linen, .translation(Vec3(c, y + 0.08, z))); b.warp(from: k) { p in p - Vec3(0, dip(p), 0) }
        for i in 0..<Int(ceilf(pillow)) { b.puff(Vec3(0.23, 0.10, 0.31) * (0.9 + 0.12 * pillow), 4, linen, .translation(Vec3(x0 + 0.33 + 0.05 * Float(i), y + 0.25 + 0.14 * Float(i) - sag * 0.4, z)) * .rotZ(0.12 + 0.18 * Float(i))) { d in 1 + 0.10 * Noise.fbm(d * 2.4 + Float(i)) } }
        // Blanket: a thick sheet draped over the front edge.
        k = b.mark; let bx0 = x0 + (turned ? 0.98 : 0.62), bl = x1 - 0.07 - bx0, n = 14, w = 9; var m = MeshData()
        func at(_ u: Float, _ v: Float) -> Vec3 {
            let across = v * (width + 0.34), over = max(across - width + 0.02, 0), x = bx0 + bl * u; let r = Noise.fbm(Vec3(x * 2.1, across * 2.6, seed)) * rumple
            return Vec3(x + (turned && u == 0 ? 0 : r * 0.05), y + 0.215 + r * 0.10 + 0.03 * sin(min(across / width, 1) * .pi) - over * 0.98 - (over > 0 ? 0 : dip(Vec3(x, 0, z))), back - 0.10 - min(across, width - 0.02) - 0.035 * smoothstep01(over * 12) - r * 0.03)
        }
        for i in 0...n { for j in 0...w { m.vertices.append(MeshBuilder.vertex(at(Float(i) / Float(n), Float(j) / Float(w)), .up, .init(blanket, .fabric))) } }
        for i in 0..<UInt32(n) { for j in 0..<UInt32(w) { let a = i * UInt32(w + 1) + j, c = a + UInt32(w + 1); m.indices += [a, a + 1, c, a + 1, c + 1, c] } }
        if let t = m.indices.first, simd_cross(m.vertices[Int(m.indices[1])].position.xyz - m.vertices[Int(t)].position.xyz, m.vertices[Int(m.indices[2])].position.xyz - m.vertices[Int(t)].position.xyz).y < 0 { for i in stride(from: 0, to: m.indices.count, by: 3) { m.indices.swapAt(i + 1, i + 2) } }
        b.add(m); b.recomputeNormals(from: k); b.blend(from: k, stripe) { p, _ in sin((p.x - bx0) * 15) > 0.55 ? 1 : 0 }
        b.softBox(Vec3(0.20, 0.05, width + 0.02), round: 0.022, linen, .translation(Vec3(bx0 + 0.02, y + 0.225 - dip(Vec3(bx0, 0, z)), z - 0.01)))
        if turned { b.softBox(Vec3(0.42, 0.06, width), round: 0.025, .init(stripe, .fabric), .translation(Vec3(bx0 + 0.18, y + 0.265, z - 0.01))) }
    }
    /// Night table; its top is `Observatory.bedside`.
    private static func table(_ b: inout MeshBuilder, _ paint: MeshBuilder.Paint = oak) {
        let c = Observatory.bedside; b.cylinder(bottom: 0.27, top: 0.27, height: 0.045, segments: 20, paint, .translation(Vec3(c.x, c.y - 0.045, c.z))); b.cylinder(bottom: 0.21, top: 0.21, height: 0.03, segments: 14, oakDark, .translation(Vec3(c.x, 0.20, c.z)))
        for i in 0..<3 { let a = Float(i) * 2.094 + 0.5; b.brace(Vec3(c.x + cos(a) * 0.17, c.y - 0.03, c.z + sin(a) * 0.17), Vec3(c.x + cos(a) * 0.22, 0, c.z + sin(a) * 0.22), 0.042, oakDark) }
    }
    private static func shelf(_ b: inout MeshBuilder, _ x0: Float, _ x1: Float, _ y: Float, deep: Float = 0.24) { b.box(Vec3(x1 - x0, 0.045, deep), bevel: 0.01, oak, .translation(Vec3((x0 + x1) / 2, y - 0.0225, back - deep / 2 - 0.01))); for x in [x0 + 0.12, x1 - 0.12] { b.brace(Vec3(x, y - 0.04, back - deep * 0.8), Vec3(x, y - 0.20, back - 0.03), 0.03, oakDark) } }
    private static func books(_ b: inout MeshBuilder, _ p: Vec3, _ n: Int, seed: Int32, _ tones: [Vec3], turn: Float = 0) { var x: Float = 0; for i in 0..<n { let h = Noise.hash(Int32(i), seed, 6), w = 0.045 + 0.04 * h, t = 0.20 + 0.10 * Noise.hash(Int32(i), seed, 7), lean: Float = i == n - 1 ? -0.22 : 0; b.box(Vec3(w - 0.004, t, 0.16), bevel: 0.008, .init(tones[i % tones.count] * (0.8 + 0.4 * h), .fabric), .translation(p) * .rotY(turn) * .translation(Vec3(x + w / 2 + (lean < 0 ? 0.03 : 0), t / 2, 0)) * .rotZ(lean * -1)); x += w } }
    private static func boots(_ b: inout MeshBuilder, _ p: Vec3, _ s: Float, tall: Float = 0.24, _ color: Vec3, turn: Float = 0) { for x in [Float(-0.10), 0.10] { let m = T.translation(p) * .rotY(turn + x) * .translation(Vec3(x * s, 0, 0)) * .scale(s); b.puff(Vec3(0.068, 0.062, 0.13), 3, .init(color, .leather), m * .translation(Vec3(0, 0.058, -0.05))); b.lathe([Vec2(0.060, 0.03), Vec2(0.062, tall), Vec2(0.072, tall + 0.015), Vec2(0.055, tall + 0.015), Vec2(0.045, 0.10), Vec2(0, 0.09)], segments: 10, .init(color, .leather), m * .translation(Vec3(0, 0, 0.03))); b.box(Vec3(0.125, 0.025, 0.25), bevel: 0.008, .init(color * 0.5, .leather), m * .translation(Vec3(0, 0.012, -0.03))) } }
    private static func candle(_ b: inout MeshBuilder, _ p: Vec3, _ h: Float, _ r: Float = 0.026) { b.lathe([Vec2(r * 1.7, 0), Vec2(r * 1.5, 0.012), Vec2(r, 0.02), Vec2(r * 0.95, h), Vec2(r * 0.6, h - 0.008), Vec2(0, h - 0.01)], segments: 9, .init(Rime.linen, .matte), .translation(p)); b.brace(p + Vec3(0, h - 0.01, 0), p + Vec3(0.004, h + 0.025, 0), 0.006, .init(Rime.night, .matte)) }
    private static func peg(_ b: inout MeshBuilder, _ p: Vec3, _ dir: Vec3) { b.brace(p, p + dir * 0.10 + Vec3(0, 0.02, 0), 0.028, bronzeDark) }
    /// Cloth hanging from a point, slim folds, `w` wide at the hem.
    private static func hanging(_ b: inout MeshBuilder, _ p: Vec3, _ w: Float, _ l: Float, _ color: Vec3, turn: Float = 0, flat: Float = 0.35) {
        let k = b.mark; b.lathe([Vec2(0.0, 0.02), Vec2(0.05, 0), Vec2(w * 0.62, -l * 0.14), Vec2(w * 0.72, -l * 0.5), Vec2(w, -l), Vec2(w * 0.9, -l), Vec2(w * 0.6, -l * 0.5), Vec2(0, -l * 0.3)].reversed(), segments: 22, .init(color, .fabric))
        b.warp(from: k) { q in let a = atan2(q.z, q.x), f = 1 + 0.16 * sin(a * 6 + 1) * min(-q.y / l * 1.4, 1); return Vec3(q.x * f, q.y, q.z * f * flat) }
        let t = T.translation(p) * .rotY(turn); for i in k..<b.mark { b.mesh.vertices[i].position = Vec4(t.point(b.mesh.vertices[i].position.xyz), b.mesh.vertices[i].position.w) }; b.recomputeNormals(from: k)
    }
    /// Letters painted with a round brush; faces -Z, `h` tall, centred.
    private static func write(_ b: inout MeshBuilder, _ c: Character, _ h: Float, _ r: Float, _ paint: MeshBuilder.Paint, _ t: simd_float4x4) {
        let strokes: [[Vec2]] = switch c {
        case "B": [[Vec2(-0.28, 0.5), Vec2(-0.28, -0.5)], [Vec2(-0.28, 0.48), Vec2(0.14, 0.44), Vec2(0.20, 0.20), Vec2(-0.24, 0.05)], [Vec2(-0.24, 0.05), Vec2(0.24, -0.02), Vec2(0.28, -0.36), Vec2(-0.28, -0.48)]]
        case "G": [[Vec2(0.30, 0.34), Vec2(0.02, 0.52), Vec2(-0.32, 0.18), Vec2(-0.30, -0.26), Vec2(0.02, -0.50), Vec2(0.32, -0.30), Vec2(0.32, -0.02)], [Vec2(0.38, -0.02), Vec2(0.06, -0.02)], [Vec2(0.30, 0.34), Vec2(0.36, 0.52)]]
        case "E": [[Vec2(-0.24, 0.5), Vec2(-0.24, -0.5)], [Vec2(-0.24, 0.48), Vec2(0.28, 0.48)], [Vec2(-0.24, 0.02), Vec2(0.18, 0.02)], [Vec2(-0.24, -0.48), Vec2(0.30, -0.48)]]
        case "e": [[Vec2(-0.20, 0.0), Vec2(0.20, 0.04), Vec2(0.04, 0.28), Vec2(-0.22, 0.10), Vec2(-0.14, -0.24), Vec2(0.20, -0.22)]]
        case "T": [[Vec2(-0.32, 0.46), Vec2(0.32, 0.48)], [Vec2(0, 0.46), Vec2(0.02, -0.5)]]
        case "P": [[Vec2(-0.24, 0.5), Vec2(-0.24, -0.5)], [Vec2(-0.24, 0.48), Vec2(0.20, 0.44), Vec2(0.24, 0.10), Vec2(-0.22, -0.02)]]
        case "R": [[Vec2(-0.26, 0.5), Vec2(-0.26, -0.5)], [Vec2(-0.26, 0.48), Vec2(0.18, 0.44), Vec2(0.20, 0.12), Vec2(-0.22, 0.0)], [Vec2(-0.08, 0.0), Vec2(0.28, -0.5)]]
        case "M": [[Vec2(-0.34, -0.5), Vec2(-0.28, 0.48), Vec2(0.0, -0.12), Vec2(0.28, 0.48), Vec2(0.34, -0.5)]]
        case "D": [[Vec2(-0.26, 0.5), Vec2(-0.26, -0.5)], [Vec2(-0.26, 0.48), Vec2(0.10, 0.46), Vec2(0.34, 0.16), Vec2(0.34, -0.16), Vec2(0.10, -0.46), Vec2(-0.26, -0.48)]]
        default: [[Vec2(-0.32, -0.5), Vec2(0.0, 0.5), Vec2(0.32, -0.5)], [Vec2(-0.20, -0.14), Vec2(0.20, -0.14)]]
        }
        for s in strokes { let p = s.map { Vec3(-$0.x * h, $0.y * h, 0) }; b.limb(p, [r], steps: c == "M" || (c == "A" && s.count == 3) ? p.count - 1 : s.count > 2 ? 9 : 1, segments: 6, flat: 1, paint, t * .scale(Vec3(1, 1, 0.5))) }
    }

    // MARK: The nine

    /// Mondays and Tuesdays. Snored; the bell over his bed wears a sock.
    static func roomBramwick() -> MeshBuilder {
        var b = cell("B", wall: Pal.hex(0x7D7159), trim: Pal.hex(0x5E5238), seed: 21); bed(&b, blanket: Pal.hex(0x7A5A34), stripe: Pal.hex(0x9A8A66), sag: 0.13, rumple: 1.0, pillow: 3, seed: 1); table(&b)
        b.brace(Vec3(-1.15, 2.72, 0.75), Vec3(-1.15, 2.98, 0.75), 0.03, oakDark); b.tube([Vec3(-1.15, 2.8, 0.75), Vec3(-1.13, 2.45, 0.75)], radii: [0.012], segments: 5, linen); b.lathe([Vec2(0.17, 2.14), Vec2(0.15, 2.18), Vec2(0.10, 2.36), Vec2(0.03, 2.46), Vec2(0, 2.46)], segments: 16, bronze, .translation(Vec3(-1.13, 0, 0.75)))
        b.puff(Vec3(0.175, 0.10, 0.175), 4, .init(Pal.hex(0x77484A), .fabric), .translation(Vec3(-1.13, 2.14, 0.75))) { d in 1 + 0.08 * sin(atan2(d.z, d.x) * 9) }; b.limb([Vec3(-1.13, 2.10, 0.70), Vec3(-1.05, 1.96, 0.66), Vec3(-1.08, 1.86, 0.56)], [0.05, 0.045, 0.035], steps: 5, segments: 8, .init(Pal.hex(0x77484A), .fabric))
        boots(&b, Vec3(-0.9, 0.01, 0.0), 1.25, tall: 0.05, Pal.hex(0x6F4A3C), turn: 0.3)                              // slippers
        for i in 0..<7 { b.softBox(Vec3(0.15, 0.17, 0.02), round: 0.008, i < 2 ? .init(Pal.hex(0xA9874A), .matte) : paper, .translation(Vec3(0.24 + 0.17 * Float(i), 1.72 - 0.01 * Float(i % 3), back - 0.03))) }; b.box(Vec3(1.30, 0.04, 0.03), bevel: 0.008, oak, .translation(Vec3(0.75, 1.84, back - 0.03)))      // the week, two days his
        b.limb([Vec3(-1.62, 0.98, 0.46), Vec3(-1.61, 1.12, 0.44), Vec3(-1.52, 1.16, 0.38), Vec3(-1.45, 1.0, 0.34)], [0.12, 0.09, 0.05, 0.02], steps: 7, segments: 9, .init(Pal.hex(0x77484A), .fabric)); b.puff(Vec3(repeating: 0.045), 2, linen, .translation(Vec3(-1.45, 0.98, 0.34)))
        b.lathe([Vec2(0, 0), Vec2(0.09, 0), Vec2(0.11, 0.18), Vec2(0.09, 0.24), Vec2(0.075, 0.24), Vec2(0, 0.05)], segments: 12, .init(Rime.slatePale, .matte), .translation(Vec3(1.38, 0.0, 0.15))); return finish(b)
    }
    /// Wednesdays. Lettered the doors: easel, paints, boards that were not good enough.
    static func roomGladwyn() -> MeshBuilder {
        var b = cell("G", wall: Pal.hex(0x667380), trim: Pal.hex(0x384C5E), seed: 22); bed(&b, blanket: Pal.hex(0x3E5468), stripe: Pal.hex(0xA59C84), rumple: 0.2, seed: 2); table(&b)
        let e = T.translation(Vec3(-1.02, 0.02, -0.30)) * .rotY(-0.62)
        for x in [Float(-0.26), 0.26] { b.brace(Vec3(x * 1.2, 0, -0.10), Vec3(x * 0.3, 1.42, 0.06), 0.035, oak, e) }; b.brace(Vec3(0, 0, 0.38), Vec3(0, 1.32, 0.07), 0.03, oak, e); b.box(Vec3(0.62, 0.04, 0.09), bevel: 0.01, oak, e * .translation(Vec3(0, 0.56, -0.07)))
        b.softBox(Vec3(0.60, 0.60, 0.035), round: 0.015, .init(Pal.hex(0x384C5E), .wood), e * .translation(Vec3(0, 0.89, -0.05)) * .rotX(-0.10)); write(&b, "G", 0.44, 0.030, .init(Pal.hex(0xC4B48E), .matte), e * .translation(Vec3(0, 0.89, -0.078)) * .rotX(-0.10))
        shelf(&b, 0.15, 1.45, 1.62); for i in 0..<6 { let h = Noise.hash(Int32(i), 2, 88), c = [Pal.hex(0x7A4038), Pal.hex(0xA9874A), Pal.hex(0x3E5468), Pal.hex(0x5A7260), Pal.hex(0xC4B48E), Pal.hex(0x4A3A50)][i], q = Vec3(0.28 + 0.19 * Float(i), 1.62, back - 0.14); b.lathe([Vec2(0, 0), Vec2(0.06, 0), Vec2(0.062, 0.11 + 0.04 * h), Vec2(0.068, 0.115 + 0.04 * h), Vec2(0.054, 0.115 + 0.04 * h), Vec2(0.052, 0.09)], segments: 12, bronzeDark, .translation(q)); b.disc(radius: 0.054, segments: 12, .init(c, .matte), .translation(q + Vec3(0, 0.095 + 0.03 * h, 0))); b.brace(q + Vec3(0.05, 0.09, -0.05), q + Vec3(0.056, 0.02, -0.062), 0.018, .init(c, .matte)) }
        for (i, c) in ["B", "R", "T"].enumerated() { let m = T.translation(Vec3(1.52 - 0.05 * Float(i), 0.24, -0.35 - 0.10 * Float(i))) * .rotY(.pi / 2 - 0.1) * .rotX(-0.20 - 0.05 * Float(i)); b.softBox(Vec3(0.46, 0.46, 0.03), round: 0.012, .init(lerp(Pal.hex(0x384C5E), Rime.oak, Float(i) * 0.4), .wood), m); if i == 2 { write(&b, Character(c), 0.30, 0.022, .init(Pal.hex(0xC4B48E), .matte), m * .translation(Vec3(0, 0, -0.022))) } }
        b.lathe([Vec2(0, 0), Vec2(0.05, 0), Vec2(0.055, 0.12), Vec2(0.045, 0.12), Vec2(0, 0.03)], segments: 10, .init(Rime.slatePale, .matte), .translation(Observatory.bedside + Vec3(0.16, 0, -0.08))); for i in 0..<4 { let a = Float(i) * 1.6; b.brace(Observatory.bedside + Vec3(0.16, 0.04, -0.08), Observatory.bedside + Vec3(0.16 + 0.05 * cos(a), 0.26, -0.08 + 0.05 * sin(a)), 0.010, oak); b.puff(Vec3(0.012, 0.028, 0.012), 1, linen, .translation(Observatory.bedside + Vec3(0.16 + 0.054 * cos(a), 0.275, -0.08 + 0.054 * sin(a)))) }
        return finish(b)
    }
    /// Never needed the ladder: the bed goes on through the wall.
    static func roomLongEdda() -> MeshBuilder {
        var b = cell("E", wall: Pal.hex(0x6F7A70), trim: Pal.hex(0x46574C), seed: 23); bed(&b, -1.60, 0.80, y: 0.40, blanket: Pal.hex(0x4F6354), stripe: Pal.hex(0x8D9A82), rumple: 0.5, seed: 3); table(&b)
        let box = Vec3(-half - 0.72, 0.62, back - 0.52)                       // built out over the drop so that she could stretch
        b.box(Vec3(0.80, 0.09, 1.10), bevel: 0.02, oakDark, .translation(box + Vec3(0, -0.36, 0))); b.box(Vec3(0.80, 0.62, 1.02), bevel: 0.03, oak, .translation(box)); b.box(Vec3(0.90, 0.09, 1.16), bevel: 0.02, .init(Rime.patina, .matte), .translation(box + Vec3(-0.02, 0.36, 0)) * .rotZ(0.10)); for z in [Float(-0.40), 0.40] { b.brace(box + Vec3(-0.30, -0.38, z), box + Vec3(0.42, -0.62, z), 0.09, oakDark) }; b.puff(Vec3(0.44, 0.12, 0.56), 3, snow, .translation(box + Vec3(0, 0.42, 0))); for i in 0..<3 { b.box(Vec3(0.03, 0.60, 1.04), bevel: 0, oakDark, .translation(box + Vec3(-0.25 + 0.22 * Float(i), 0, 0))) }
        peg(&b, Vec3(half - 0.10, 2.10, -0.55), Vec3(-1, 0, 0)); hanging(&b, Vec3(half - 0.20, 2.08, -0.55), 0.30, 1.86, Pal.hex(0x4F6354), turn: .pi / 2, flat: 0.40)
        boots(&b, Vec3(-1.28, 0.01, -0.35), 1.35, tall: 0.62, Pal.hex(0x54443A), turn: 0.9)
        shelf(&b, 0.05, 1.25, 2.28); books(&b, Vec3(0.20, 2.28, back - 0.13), 6, seed: 3, [Pal.hex(0x6B4A45), Pal.hex(0x4F6354), Pal.hex(0x8D7A56)]); b.lathe([Vec2(0, 0), Vec2(0.14, 0), Vec2(0.15, 0.012), Vec2(0.10, 0.03), Vec2(0.09, 0.42), Vec2(0.10, 0.46), Vec2(0, 0.47)], segments: 18, .init(Pal.hex(0x3A3F3C), .fabric), .translation(Vec3(0.98, 2.28, back - 0.15)))
        return finish(b)
    }
    /// Needed the ladder: a bunk up by the window, a very small chair, and pencil marks on the wall.
    static func roomLittleEdda() -> MeshBuilder {
        var b = cell("e", wall: Pal.hex(0x84706A), trim: Pal.hex(0x6A4C48), seed: 24); bed(&b, -1.60, 0.30, width: 0.74, y: 1.36, blanket: Pal.hex(0x80524C), stripe: Pal.hex(0xB09C88), rumple: 0.6, seed: 4); table(&b)
        for x in [Float(-1.58), 0.30] { for z in [back - 0.10, back - 0.80] { b.box(Vec3(0.09, 1.34, 0.09), bevel: 0.015, oak, .translation(Vec3(x, 0.67, z))) } }; b.brace(Vec3(-1.55, 0.5, back - 0.80), Vec3(-1.0, 1.24, back - 0.80), 0.06, oak); b.brace(Vec3(0.27, 0.5, back - 0.80), Vec3(-0.28, 1.24, back - 0.80), 0.06, oak)
        for x in [Float(-0.36), 0.02] { b.brace(Vec3(x, 0, back - 1.42), Vec3(x, 1.66, back - 0.86), 0.055, oak) }; for i in 0..<5 { let u = 0.16 + 0.17 * Float(i); b.brace(Vec3(-0.36, 1.66 * u, back - 1.42 + 0.56 * u), Vec3(0.02, 1.66 * u, back - 1.42 + 0.56 * u), 0.042, oakDark) }
        let c = T.translation(Vec3(-1.05, 0, 0.42)) * .rotY(0.5); b.softBox(Vec3(0.30, 0.04, 0.28), round: 0.015, .init(Pal.hex(0x80524C), .wood), c * .translation(Vec3(0, 0.24, 0))); for x in [Float(-0.12), 0.12] { for z in [Float(-0.11), 0.11] { b.brace(Vec3(x, 0, z * 1.1), Vec3(x, 0.24, z), 0.03, oak, c) }; b.brace(Vec3(x, 0.24, 0.12), Vec3(x, 0.56, 0.15), 0.03, oak, c) }; b.softBox(Vec3(0.30, 0.10, 0.03), round: 0.012, .init(Pal.hex(0x80524C), .wood), c * .translation(Vec3(0, 0.50, 0.145)))
        for i in 0..<9 { b.box(Vec3(0.012, 0.012, i % 3 == 0 ? 0.22 : 0.13), bevel: 0, .init(Rime.linen, .matte), .translation(Vec3(half - 0.005, 1.04 + 0.022 * Float(i) * (1 + 0.1 * Float(i % 2)), -0.30))) }; b.box(Vec3(0.012, 0.30, 0.012), bevel: 0, .init(Rime.linen, .matte), .translation(Vec3(half - 0.005, 1.13, -0.42)))
        boots(&b, Vec3(-0.62, 0.01, 0.20), 0.72, tall: 0.16, Pal.hex(0x6A4C48), turn: -0.4); for i in 0..<3 { b.box(Vec3(0.34 - 0.04 * Float(i), 0.075, 0.25), bevel: 0.012, .init([Pal.hex(0x6A4C48), Pal.hex(0x5A6672), Pal.hex(0x8D7A56)][i], .fabric), .translation(Vec3(1.25, 0.04 + 0.077 * Float(i), -0.15)) * .rotY(0.25 * Float(i) - 0.2)) }
        b.puff(Vec3(0.10, 0.12, 0.09), 3, .init(Pal.hex(0x9A8468), .fabric), .translation(Vec3(-1.05, 0.36, 0.44))); b.puff(Vec3(repeating: 0.075), 3, .init(Pal.hex(0x9A8468), .fabric), .translation(Vec3(-1.05, 0.52, 0.43))); for s in [Float(-1), 1] { b.puff(Vec3(0.028, 0.028, 0.02), 2, .init(Pal.hex(0x7A644C), .fabric), .translation(Vec3(-1.05 + 0.055 * s, 0.585, 0.43))); b.puff(Vec3(repeating: 0.010), 1, .init(Rime.night, .matte), .translation(Vec3(-1.07 + 0.03 * s, 0.53, 0.36))) }
        return finish(b)
    }
    /// Afraid of the dark: candle ends on every ledge, tin stars on strings.
    static func roomTobit() -> MeshBuilder {
        var b = cell("T", wall: Pal.hex(0x424F66), trim: Pal.hex(0x4E4660), seed: 25); bed(&b, blanket: Pal.hex(0x4A5478), stripe: Pal.hex(0x8C8458), rumple: 0.9, pillow: 2, seed: 5); table(&b)
        for i in 0..<13 { let h = Noise.hash(Int32(i), 3, 55), g = Noise.hash(Int32(i), 4, 55), x = -1.35 + 0.225 * Float(i), top = spring + rise * sqrt(max(1 - x * x / half / half, 0)), y = top - 0.24 - 0.62 * h, z: Float = -0.95 + 1.9 * g; b.brace(Vec3(x, top + 0.02, z), Vec3(x, y, z), 0.006, linen); for s in [Float(0), .pi] { b.flatStar(0.075 + 0.045 * g, inner: 0.42, points: 5, y: 0.004, bronze, .translation(Vec3(x, y - 0.06, z)) * .rotY(h * 2 - 1) * .rotX(s - .pi / 2)) } }
        shelf(&b, 0.10, 1.40, 1.55); for i in 0..<7 { candle(&b, Vec3(0.20 + 0.18 * Float(i), 1.55, back - 0.12 - 0.05 * Float(i % 2)), 0.05 + 0.16 * Noise.hash(Int32(i), 8, 55)) }
        for (i, p) in [Vec3(-1.32, 0.01, 0.02), Vec3(-1.18, 0.01, 0.10), Vec3(-1.40, 0.01, 0.16), Vec3(1.38, 0.62, 0.74), Vec3(1.10, 0.62, 0.70), Vec3(1.45, 0.01, -0.25), Vec3(1.33, 0.01, -0.38), Vec3(-1.66, 0.985, -0.35), Vec3(-1.66, 0.985, -0.05), Vec3(1.66, 0.985, 0.0)].enumerated() { candle(&b, p, 0.05 + 0.15 * Noise.hash(Int32(i), 6, 56), 0.030) }
        let m = T.translation(Vec3(-0.62, 0.62, back - 0.55)) * .rotY(0.4)   // the knitted moth that guarded him
        b.puff(Vec3(0.075, 0.11, 0.07), 3, .init(Pal.hex(0x9C8C70), .fabric), m); b.puff(Vec3(repeating: 0.062), 3, .init(Pal.hex(0x9C8C70), .fabric), m * .translation(Vec3(0, 0.145, -0.01))); for s in [Float(-1), 1] { b.puff(Vec3(0.13, 0.085, 0.022), 3, .init(Pal.hex(0x6D6A8A), .fabric), m * .translation(Vec3(0.13 * s, 0.05, 0.03)) * .rotZ(0.4 * s)); b.limb([Vec3(0.02 * s, 0.19, 0), Vec3(0.05 * s, 0.26, -0.02)], [0.007], steps: 1, segments: 4, .init(Rime.night, .fabric), m); b.puff(Vec3(repeating: 0.011), 1, .init(Rime.night, .matte), m * .translation(Vec3(0.024 * s, 0.155, -0.066))) }
        return finish(b)
    }
    /// Left jam. There is still jam.
    static func roomPlum() -> MeshBuilder {
        var b = cell("P", wall: Pal.hex(0x78697A), trim: Pal.hex(0x533F56), seed: 26); bed(&b, blanket: Pal.hex(0x5E3C58), stripe: Pal.hex(0xA8949C), rumple: 0.15, seed: 6); table(&b)
        for j in 0..<3 { let y = 1.36 + 0.38 * Float(j), x1: Float = j == 2 ? 1.18 : 1.52; shelf(&b, 0.02, x1, y, deep: 0.22); for i in 0..<(j == 2 ? 6 : 8) { let h = Noise.hash(Int32(i), Int32(j), 66); if h > 0.93 { continue }; jar(&b, .translation(Vec3(0.12 + 0.18 * Float(i), y, back - 0.13)) * .scale(Vec3(1, 0.85 + 0.3 * h, 1)), [Pal.hex(0x4E2440), Pal.hex(0x6E2F33), Pal.hex(0x8A5A2C), Pal.hex(0x3A3060)][(i + j * 2) % 4], [Pal.hex(0xA8949C), Pal.hex(0x7E8B84), Pal.hex(0x9A7C50)][(i * 2 + j) % 3]) } }
        jar(&b, .translation(Vec3(1.42, 0.62, 0.78)), Pal.hex(0x4E2440), Pal.hex(0xA8949C)); jar(&b, .translation(Vec3(-0.95, 0.11, 0.16)) * .rotZ(1.45), Pal.hex(0x6E2F33), Pal.hex(0x7E8B84))
        b.lathe([Vec2(0, 0), Vec2(0.20, 0), Vec2(0.25, 0.05), Vec2(0.26, 0.24), Vec2(0.28, 0.25), Vec2(0.24, 0.25), Vec2(0.22, 0.08), Vec2(0, 0.06)], segments: 20, .init(Pal.hex(0x9A6E54), .metal), .translation(Vec3(-1.25, 0.32, -0.25))); for i in 0..<3 { let a = Float(i) * 2.1 + 0.4; b.brace(Vec3(-1.25 + 0.22 * cos(a), 0, -0.25 + 0.22 * sin(a)), Vec3(-1.25 + 0.17 * cos(a), 0.34, -0.25 + 0.17 * sin(a)), 0.035, steel) }; b.disc(radius: 0.225, segments: 18, .init(Pal.hex(0x3C1C34), .crystal), .translation(Vec3(-1.25, 0.47, -0.25))); b.limb([Vec3(-1.18, 0.45, -0.22), Vec3(-0.92, 0.86, -0.12)], [0.014], steps: 1, segments: 6, oak)
        peg(&b, Vec3(half - 0.10, 1.75, -0.35), Vec3(-1, 0, 0)); hanging(&b, Vec3(half - 0.17, 1.74, -0.35), 0.26, 0.92, Rime.linen, turn: .pi / 2, flat: 0.28); return finish(b)
    }
    private static func jar(_ b: inout MeshBuilder, _ t: T, _ jam: Vec3, _ cap: Vec3) {
        b.lathe([Vec2(0, 0.004), Vec2(0.062, 0.004), Vec2(0.070, 0.02), Vec2(0.070, 0.15), Vec2(0.052, 0.18)], segments: 8, .init(jam, .crystal), t); b.lathe([Vec2(0.082, 0.150), Vec2(0.070, 0.172), Vec2(0.060, 0.190), Vec2(0.054, 0.205), Vec2(0, 0.210)], segments: 8, .init(cap, .fabric), t); b.box(Vec3(0.07, 0.055, 0.01), bevel: 0, paper, t * .translation(Vec3(0, 0.08, -0.069)))
    }
    /// Hardly talked: a hammock, a coat, one feather, a tin whistle, and boots set down without a sound.
    static func roomRook() -> MeshBuilder {
        var b = cell("R", wall: Pal.hex(0x646A70), trim: Pal.hex(0x363D45), seed: 27); table(&b, oakDark)
        let a = Vec3(-1.62, 1.62, 0.98), c = Vec3(1.62, 1.66, 0.28)
        for q in [a, c] { b.ring(0.06, 0.016, segments: 12, sides: 5, steel, .translation(q) * .rotX(.pi / 2)) }
        let k = b.mark, n = 16, w = 8; var m = MeshData()
        func at(_ u: Float, _ v: Float) -> Vec3 { let s = 0.16 + 0.68 * u, open = sin(clamp((u + 0.10) / 1.2, 0, 1) * .pi), p = lerp(a, c, s), side = simd_cross(.up, (c - a).unit).unit, x = (v - 0.5) * 2; return p + side * (x * 0.40 * open) + Vec3(0, -0.86 * 4 * s * (1 - s) + 0.24 * x * x * open + 0.12, 0) }
        for f in [Float(1), -1] { let base = UInt32(m.vertices.count); for i in 0...n { for j in 0...w { m.vertices.append(MeshBuilder.vertex(at(Float(i) / Float(n), Float(j) / Float(w)) + Vec3(0, f * 0.008, 0), Vec3(0, f, 0), .init(Pal.hex(0x59606A), .fabric))) } }; for i in 0..<UInt32(n) { for j in 0..<UInt32(w) { let p = base + i * UInt32(w + 1) + j, q = p + UInt32(w + 1); let up = simd_cross(m.vertices[Int(q)].position.xyz - m.vertices[Int(p)].position.xyz, m.vertices[Int(p + 1)].position.xyz - m.vertices[Int(p)].position.xyz).y > 0; m.indices += (f > 0) == up ? [p, q, p + 1, p + 1, q, q + 1] : [p, p + 1, q, p + 1, q + 1, q] } } }
        b.add(m); b.recomputeNormals(from: k); b.blend(from: k, Pal.hex(0x8A8578)) { p, _ in sin(p.x * 17) > 0.7 ? 1 : 0 }
        for i in 0...4 { let v = Float(i) / 4; b.brace(a, at(0, v), 0.012, linen); b.brace(c, at(1, v), 0.012, linen) }
        b.puff(Vec3(0.17, 0.07, 0.22), 3, linen, .translation(at(0.10, 0.5) + Vec3(0, 0.07, 0)) * .rotZ(-0.45)); b.softBox(Vec3(0.44, 0.09, 0.34), round: 0.035, cuts: 2, .init(Pal.hex(0x363D45), .fabric), .translation(at(0.72, 0.5) + Vec3(0, 0.05, 0)) * .rotZ(0.32))
        let flute = T.translation(Observatory.bedside + Vec3(-0.02, 0.016, -0.16)) * .rotY(0.4) * .rotZ(.pi / 2); b.cylinder(bottom: 0.015, top: 0.013, height: 0.32, segments: 9, steel, flute * .translation(Vec3(0, -0.16, 0))); for i in 0..<5 { b.puff(Vec3(repeating: 0.006), 1, .init(Rime.night, .matte), flute * .translation(Vec3(0.013, -0.06 + 0.035 * Float(i), 0))) }
        peg(&b, Vec3(-half + 0.10, 1.80, -0.50), Vec3(1, 0, 0)); hanging(&b, Vec3(-half + 0.20, 1.78, -0.50), 0.30, 1.35, Pal.hex(0x2F353C), turn: .pi / 2, flat: 0.42); boots(&b, Vec3(-1.36, 0.01, 0.30), 1.05, tall: 0.30, Pal.hex(0x3E3A38), turn: -.pi / 2)
        for (p, r) in [(Vec3(0.35, 1.52, back - 0.025), Float(0.5)), (Vec3(0.52, 1.50, back - 0.028), 0.2), (Vec3(0.70, 1.54, back - 0.025), -0.15)] { b.blade(0.34, [0.012, 0.040, 0.044, 0.030, 0.001], curl: 0.1, fold: 0.15, .init(Pal.hex(0x343A44), .fabric), tip: Pal.hex(0x6E7884), .translation(p) * .rotY(.pi) * .rotZ(r)); b.brace(p + Vec3(0, 0.01, 0), p - Vec3(0.02 * r, 0.05, 0), 0.007, linen) }
        return finish(b)
    }
    /// Sorry, back soon. Eleven years ago: a made bed, a note, eleven marks, and the snow has come furthest in here.
    static func roomMarnie() -> MeshBuilder {
        var b = cell("M", wall: Pal.hex(0x7A7886), trim: Pal.hex(0x5A586A), frost: 1.7, seed: 28); bed(&b, blanket: Pal.hex(0x6A6680), stripe: Pal.hex(0x9896A4), rumple: 0.0, turned: true, seed: 7); table(&b)
        b.softBox(Vec3(0.17, 0.008, 0.22), round: 0.003, paper, .translation(Vec3(-1.20, 0.705, back - 0.62)) * .rotY(0.35) * .rotZ(-0.10)); for i in 0..<4 { b.box(Vec3(0.012, 0.004, 0.14 - 0.03 * Float(i % 2)), bevel: 0, .init(Rime.night, .matte), .translation(Vec3(-1.20, 0.712, back - 0.62)) * .rotY(0.35) * .rotZ(-0.10) * .translation(Vec3(-0.055 + 0.03 * Float(i), 0, 0))) }
        for i in 0..<11 { let g = i / 5, x = 0.30 + 0.30 * Float(g) + 0.055 * Float(i % 5), last = i % 5 == 4; b.brace(last ? Vec3(x - 0.24, 1.54, back - 0.006) : Vec3(x, 1.52, back - 0.006), last ? Vec3(x - 0.01, 1.70, back - 0.006) : Vec3(x + 0.008, 1.72, back - 0.006), 0.014, .init(Rime.linen, .matte)) }
        for i in 0..<4 { peg(&b, Vec3(half - 0.10, 1.80, -0.75 + 0.30 * Float(i)), Vec3(-1, 0, 0)) }; b.limb([Vec3(half - 0.18, 1.80, -0.45), Vec3(half - 0.18, 1.72, -0.45)], [0.008], steps: 1, segments: 4, steel); b.limb([Vec3(half - 0.18, 1.60, -0.66), Vec3(half - 0.18, 1.71, -0.45), Vec3(half - 0.18, 1.60, -0.24)], [0.014], steps: 6, segments: 6, oak)
        let c = T.translation(Vec3(-1.12, 0.01, -0.18)) * .rotY(0.35)        // the smaller trunk, which did not fit, left open
        b.box(Vec3(0.62, 0.26, 0.40), bevel: 0.025, .init(Pal.hex(0x5C4A40), .leather), c * .translation(Vec3(0, 0.13, 0))); b.box(Vec3(0.54, 0.02, 0.32), bevel: 0, .init(Pal.hex(0x3A3036), .fabric), c * .translation(Vec3(0, 0.262, 0))); b.box(Vec3(0.62, 0.10, 0.40), bevel: 0.025, .init(Pal.hex(0x5C4A40), .leather), c * .translation(Vec3(0, 0.44, 0.24)) * .rotX(-1.25)); for x in [Float(-0.2), 0.2] { b.box(Vec3(0.05, 0.27, 0.41), bevel: 0.008, bronzeDark, c * .translation(Vec3(x, 0.13, 0))) }; b.softBox(Vec3(0.22, 0.07, 0.24), round: 0.03, .init(Pal.hex(0x6A6680), .fabric), c * .translation(Vec3(-0.08, 0.29, 0)) * .rotY(0.3))
        let k = b.mark; b.puff(Vec3(1.15, 0.20, 0.75), 5, snow, .translation(Vec3(0.75, 0.0, -0.85))) { d in 1 + 0.2 * Noise.fbm(d * 2 + 1) }; b.puff(Vec3(0.60, 0.12, 0.5), 4, snow, .translation(Vec3(-0.5, 0.0, -0.95))); b.blend(from: k, Rime.ice) { _, n in smoothstep01(0.5 - n.y) * 0.5 }; return finish(b)
    }
    /// New paint, and everything ready. No snow has got in; somebody swept.
    static func roomDaka() -> MeshBuilder {
        var b = cell("D", wall: Pal.hex(0x7C8A82), trim: Pal.hex(0x3C6664), frost: 0, seed: 29); bed(&b, -1.60, 0.45, blanket: Pal.hex(0x3E7470), stripe: Pal.hex(0xB48A4E), rumple: 0.0, turned: true, seed: 8); table(&b)
        for i in 0..<3 { peg(&b, Vec3(half - 0.10, 1.40, -0.65 + 0.30 * Float(i)), Vec3(-1, 0, 0)) }; b.box(Vec3(0.05, 0.12, 0.95), bevel: 0.012, oak, .translation(Vec3(half - 0.02, 1.40, -0.35)))      // low pegs, for somebody small
        let p = Vec3(-1.20, 0.01, -0.35); b.lathe([Vec2(0, 0), Vec2(0.10, 0), Vec2(0.105, 0.19), Vec2(0.115, 0.20), Vec2(0.092, 0.20), Vec2(0.09, 0.15), Vec2(0, 0.15)], segments: 14, bronzeDark, .translation(p)); b.disc(radius: 0.092, segments: 14, .init(Pal.hex(0xC4B48E), .matte), .translation(p + Vec3(0, 0.155, 0))); b.limb([p + Vec3(-0.12, 0.0, 0) + Vec3(0, 0.19, 0), p + Vec3(0, 0.32, 0), p + Vec3(0.12, 0.19, 0)], [0.007], steps: 8, segments: 4, steel); b.brace(p + Vec3(0.10, 0.215, 0.02), p + Vec3(-0.22, 0.225, -0.08), 0.022, oak); b.box(Vec3(0.09, 0.02, 0.05), bevel: 0.005, linen, .translation(p + Vec3(0.13, 0.215, 0.03)) * .rotY(-0.3)); for i in 0..<4 { b.lathe([Vec2(0, 0), Vec2(0.022 + 0.008 * Float(i % 2), 0), Vec2(0.012, 0.004), Vec2(0, 0.005)], segments: 7, .init(Pal.hex(0xC4B48E), .matte), .translation(p + Vec3(0.18 + 0.09 * Float(i), 0.0, -0.10 + 0.07 * Float(i % 3)))) }
        let g = Vec3(-0.05, 0.585, back - 0.50); b.box(Vec3(0.30, 0.18, 0.24), bevel: 0.012, .init(Pal.hex(0x9C8C70), .matte), .translation(g + Vec3(0, 0.09, 0)) * .rotY(0.2)); for r in [Float(0.2), 0.2 + Float.pi / 2] { b.box(Vec3(r < 1 ? 0.312 : 0.252, 0.186, 0.03), bevel: 0, .init(Pal.hex(0x8A4038), .fabric), .translation(g + Vec3(0, 0.09, 0)) * .rotY(r)) }; for s in [Float(-1), 1] { b.limb([g + Vec3(0, 0.185, 0), g + Vec3(0.09 * s, 0.245, 0.02), g + Vec3(0.10 * s, 0.19, 0.0), g + Vec3(0, 0.187, 0)], [0.013], steps: 8, segments: 5, .init(Pal.hex(0x8A4038), .fabric)) }
        for s in [Float(-1), 1] { let k = b.mark; hanging(&b, Vec3(-0.6 + 0.40 * s, 2.46, back - 0.10), 0.15, 0.78, Pal.hex(0x8A6A48), flat: 0.35); b.rime(from: k, 0) }; b.limb([Vec3(-1.18, 2.46, back - 0.11), Vec3(-0.02, 2.46, back - 0.11)], [0.014], steps: 1, segments: 6, bronze)
        shelf(&b, 0.55, 1.45, 1.50); books(&b, Vec3(0.66, 1.50, back - 0.13), 3, seed: 9, [Pal.hex(0x3E7470), Pal.hex(0x8A6A48)]); b.lathe([Vec2(0, 0), Vec2(0.05, 0), Vec2(0.055, 0.12), Vec2(0.045, 0.12), Vec2(0, 0.03)], segments: 12, .init(Rime.linen, .matte), .translation(Vec3(1.15, 1.50, back - 0.14))); b.ring(0.034, 0.009, segments: 10, sides: 4, .init(Rime.linen, .matte), .translation(Vec3(1.215, 1.56, back - 0.14)) * .rotX(.pi / 2))
        b.softBox(Vec3(0.92, 0.022, 0.62), round: 0.010, cuts: 2, .init(Pal.hex(0x8A6A48), .fabric), .translation(Vec3(0.20, 0.022, -0.35))); return finish(b)
    }
    private static func finish(_ room: MeshBuilder) -> MeshBuilder { var b = room; b.occlude(0.35, strength: 0.6, shade: Rime.shade); return b }

    // MARK: Their lamps. All stand on y 0; `Observatory.flame` says where the flame goes. No glass, so the flame stays bright.

    /// Fat and comfortable, 0.62 m.
    static func lampBramwick() -> MeshBuilder {
        var b = MeshBuilder(); b.lathe([Vec2(0, 0), Vec2(0.16, 0), Vec2(0.17, 0.02), Vec2(0.13, 0.04), Vec2(0.17, 0.08), Vec2(0.185, 0.12), Vec2(0.17, 0.155), Vec2(0.17, 0.155), Vec2(0, 0.15)], segments: 16, bronze)
        for i in 0..<8 { let a = Float(i) / 8 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)); b.limb([d * 0.165 + Vec3(0, 0.15, 0), d * 0.225 + Vec3(0, 0.27, 0), d * 0.13 + Vec3(0, 0.41, 0)], [0.010], steps: 4, segments: 4, bronze) }; b.ring(0.222, 0.010, segments: 24, sides: 5, bronzeDark, .translation(Vec3(0, 0.275, 0)))
        b.lathe([Vec2(0.10, 0.40), Vec2(0.165, 0.40), Vec2(0.17, 0.415), Vec2(0.17, 0.415), Vec2(0.13, 0.48), Vec2(0.05, 0.51), Vec2(0.03, 0.54), Vec2(0, 0.545)], segments: 16, bronze); b.limb([Vec3(-0.17, 0.42, 0), Vec3(-0.13, 0.60, 0), Vec3(0.13, 0.60, 0), Vec3(0.17, 0.42, 0)], [0.012], steps: 8, segments: 6, steel); return b
    }
    /// Square and ruled, a small G on its foot, 0.60 m.
    static func lampGladwyn() -> MeshBuilder {
        var b = MeshBuilder(); b.box(Vec3(0.32, 0.05, 0.32), bevel: 0.012, bronzeDark, .translation(Vec3(0, 0.025, 0))); b.box(Vec3(0.26, 0.09, 0.26), bevel: 0.012, .init(Pal.hex(0x384C5E), .wood), .translation(Vec3(0, 0.095, 0))); write(&b, "G", 0.065, 0.006, .init(Pal.hex(0xC4B48E), .matte), .translation(Vec3(0, 0.095, -0.133)))
        for x in [Float(-0.115), 0.115] { for z in [Float(-0.115), 0.115] { b.box(Vec3(0.024, 0.32, 0.024), bevel: 0.004, bronze, .translation(Vec3(x, 0.30, z))) } }; for y in [Float(0.155), 0.445] { b.box(Vec3(0.27, 0.022, 0.27), bevel: 0.005, bronze, .translation(Vec3(0, y, 0))) }
        for a in 0..<4 { b.box(Vec3(0.21, 0.010, 0.010), bevel: 0, bronzeDark, .rotY(Float(a) * .pi / 2) * .translation(Vec3(0, 0.355, -0.118))) }
        b.lathe([Vec2(0.215, 0.455), Vec2(0.215, 0.47), Vec2(0.215, 0.47), Vec2(0.05, 0.56), Vec2(0.05, 0.56), Vec2(0, 0.565)], segments: 4, bronze, .rotY(.pi / 4)); b.ring(0.032, 0.008, segments: 12, sides: 5, steel, .translation(Vec3(0, 0.595, 0)) * .rotX(.pi / 2)); return b
    }
    /// As tall as she could carry it, 1.45 m.
    static func lampLongEdda() -> MeshBuilder {
        var b = MeshBuilder(); for i in 0..<3 { let a = Float(i) * 2.094 + 0.5, d = Vec3(cos(a), 0, sin(a)); b.limb([d * 0.17 + Vec3(0, 0.012, 0), d * 0.10 + Vec3(0, 0.10, 0), d * 0.012 + Vec3(0, 0.17, 0)], [0.016, 0.013], steps: 6, segments: 6, bronzeDark) }
        b.lathe([Vec2(0.02, 0.12), Vec2(0.028, 0.18), Vec2(0.014, 0.24), Vec2(0.012, 0.56), Vec2(0.024, 0.58), Vec2(0.012, 0.61), Vec2(0.012, 0.92), Vec2(0.05, 0.98), Vec2(0.075, 1.0), Vec2(0.075, 1.0), Vec2(0, 1.0)], segments: 12, bronze)
        for i in 0..<5 { let a = Float(i) / 5 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)); b.limb([d * 0.07 + Vec3(0, 1.0, 0), d * 0.085 + Vec3(0, 1.14, 0), d * 0.05 + Vec3(0, 1.30, 0)], [0.007], steps: 5, segments: 5, bronze) }; b.lathe([Vec2(0.03, 1.285), Vec2(0.085, 1.285), Vec2(0.085, 1.295), Vec2(0.085, 1.295), Vec2(0.03, 1.40), Vec2(0.008, 1.45), Vec2(0, 1.45)], segments: 14, bronze); return b
    }
    /// Very small, on three books, 0.50 m with them.
    static func lampLittleEdda() -> MeshBuilder {
        var b = MeshBuilder()
        for (i, tone) in [Pal.hex(0x6A4C48), Pal.hex(0x5A6672)].enumerated() {
            let u = Float(i), m = T.translation(Vec3(0, 0.0225 + 0.046 * u, 0)) * .rotY(0.3 * u - 0.15)
            b.box(Vec3(0.24 - 0.03 * u, 0.045, 0.17), bevel: 0.008, .init(tone, .fabric), m); b.box(Vec3(0.225 - 0.03 * u, 0.030, 0.16), bevel: 0, paper, m * .translation(Vec3(0.009, 0, -0.008)))
        }
        cage(&b, .translation(Vec3(0, 0.10, 0)), r: 0.066, height: 0.17, bars: 5, roof: 0.088, bronze); b.ring(0.035, 0.007, segments: 12, sides: 5, steel, .translation(Vec3(0, 0.365, 0)) * .rotX(.pi / 2)); return b
    }
    /// Three wicks, in case one goes out, and holes in the lid for stars on the ceiling. 0.66 m.
    static func lampTobit() -> MeshBuilder {
        var b = MeshBuilder(); b.lathe([Vec2(0, 0), Vec2(0.15, 0), Vec2(0.15, 0.03), Vec2(0.05, 0.06), Vec2(0.03, 0.14), Vec2(0.05, 0.20), Vec2(0.03, 0.24), Vec2(0.03, 0.24), Vec2(0.09, 0.27), Vec2(0.09, 0.29), Vec2(0, 0.285)], segments: 18, bronze)
        for i in 0..<2 { let s: Float = i == 0 ? -1 : 1; b.limb([Vec3(0, 0.20, 0), Vec3(0.13 * s, 0.17, 0), Vec3(0.19 * s, 0.24, 0)], [0.012], steps: 7, segments: 6, bronze); b.lathe([Vec2(0, 0), Vec2(0.03, 0), Vec2(0.055, 0.025), Vec2(0.045, 0.025), Vec2(0, 0.01)], segments: 12, bronze, .translation(Vec3(0.19 * s, 0.24, 0))); candle(&b, Vec3(0.19 * s, 0.25, 0), i == 0 ? 0.10 : 0.06) }
        for i in 0..<4 { let a = (Float(i) + 0.5) / 4 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)); b.brace(d * 0.085 + Vec3(0, 0.28, 0), d * 0.085 + Vec3(0, 0.46, 0), 0.010, bronzeDark) }; b.lathe([Vec2(0.07, 0.45), Vec2(0.115, 0.45), Vec2(0.115, 0.465), Vec2(0.115, 0.465), Vec2(0.09, 0.54), Vec2(0.035, 0.59), Vec2(0.02, 0.63), Vec2(0, 0.635)], segments: 16, bronze); for i in 0..<6 { let a = Float(i) / 6 * 2 * .pi; b.flatStar(0.022, inner: 0.4, points: 5, y: 0, .init(Rime.night, .matte), .rotY(a) * .translation(Vec3(0, 0.505, -0.106)) * .rotX(-1.25)) }; return b
    }
    /// A jam jar with a wire handle, 0.42 m.
    static func lampPlum() -> MeshBuilder {
        var b = MeshBuilder(); b.lathe([Vec2(0, 0), Vec2(0.095, 0), Vec2(0.105, 0.015), Vec2(0.105, 0.06), Vec2(0.10, 0.07), Vec2(0.10, 0.07), Vec2(0, 0.065)], segments: 16, .init(Pal.hex(0x4E2440), .crystal)); b.ring(0.102, 0.010, segments: 18, sides: 5, steel, .translation(Vec3(0, 0.075, 0)))
        for i in 0..<6 { let a = (Float(i) + 0.5) / 6 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)); b.limb([d * 0.102 + Vec3(0, 0.07, 0), d * 0.106 + Vec3(0, 0.18, 0), d * 0.082 + Vec3(0, 0.255, 0)], [0.006], steps: 5, segments: 4, steel) }; b.ring(0.084, 0.012, segments: 18, sides: 6, steel, .translation(Vec3(0, 0.26, 0))); b.limb([Vec3(-0.088, 0.26, 0), Vec3(-0.085, 0.37, 0), Vec3(0, 0.42, 0), Vec3(0.085, 0.37, 0), Vec3(0.088, 0.26, 0)], [0.006], steps: 12, segments: 5, steel); b.softBox(Vec3(0.055, 0.075, 0.006), round: 0.003, paper, .translation(Vec3(0.105, 0.19, -0.06)) * .rotY(-1.0) * .rotZ(0.15)); return b
    }
    /// Storm lantern with a shutter half down and a hook, 0.70 m. Good for not being seen.
    static func lampRook() -> MeshBuilder {
        var b = MeshBuilder(); let iron = Paint(Pal.hex(0x59636D), .metal); b.lathe([Vec2(0, 0), Vec2(0.115, 0), Vec2(0.115, 0.05), Vec2(0.10, 0.085), Vec2(0.10, 0.085), Vec2(0, 0.08)], segments: 14, iron)
        for i in 0..<4 { let a = (Float(i) + 0.5) / 4 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)); b.brace(d * 0.105 + Vec3(0, 0.07, 0), d * 0.105 + Vec3(0, 0.40, 0), 0.014, iron) }
        var m = MeshData(); let n = 8; for f in [Float(1), -1] { let base = UInt32(m.vertices.count); for i in 0...n { let a = lerp(0.25, .pi - 0.25, Float(i) / Float(n)), d = Vec3(cos(a), 0, sin(a)); for y in [Float(0.085), 0.395] { m.vertices.append(MeshBuilder.vertex(d * (0.100 + 0.004 * f) + Vec3(0, y, 0), d * f, iron)) } }; for i in 0..<UInt32(n) { let a = base + i * 2; m.indices += f > 0 ? [a, a + 1, a + 2, a + 1, a + 3, a + 2] : [a, a + 2, a + 1, a + 1, a + 2, a + 3] } }; b.add(m)      // shutter behind the flame
        b.lathe([Vec2(0.08, 0.39), Vec2(0.13, 0.39), Vec2(0.13, 0.405), Vec2(0.13, 0.405), Vec2(0.07, 0.47), Vec2(0.07, 0.47), Vec2(0.07, 0.51), Vec2(0.085, 0.515), Vec2(0.085, 0.53), Vec2(0, 0.55)], segments: 14, iron); b.limb([Vec3(0, 0.54, 0), Vec3(0, 0.60, 0), Vec3(0.05, 0.66, 0), Vec3(0, 0.70, 0), Vec3(-0.045, 0.66, 0)], [0.011, 0.011, 0.010, 0.009, 0.006], steps: 12, segments: 6, steel); return b
    }
    /// Folding travel lamp, 0.44 m; its case lies beside it, closed.
    static func lampMarnie() -> MeshBuilder {
        var b = MeshBuilder(); b.box(Vec3(0.22, 0.09, 0.17), bevel: 0.014, .init(Pal.hex(0x5C4A40), .leather), .translation(Vec3(0, 0.045, 0))); for x in [Float(-0.07), 0.07] { b.box(Vec3(0.022, 0.095, 0.176), bevel: 0.004, bronzeDark, .translation(Vec3(x, 0.045, 0))) }; b.lathe([Vec2(0, 0.09), Vec2(0.07, 0.09), Vec2(0.06, 0.115), Vec2(0, 0.115)], segments: 14, bronze)
        for x in [Float(-0.082), 0.082] { for z in [Float(-0.055), 0.055] { b.brace(Vec3(x, 0.09, z), Vec3(x * 0.95, 0.32, z), 0.010, bronze) }; b.brace(Vec3(x, 0.10, -0.055), Vec3(x, 0.31, 0.055), 0.008, bronzeDark) }
        b.box(Vec3(0.20, 0.018, 0.15), bevel: 0.005, bronze, .translation(Vec3(0, 0.325, 0))); b.box(Vec3(0.12, 0.03, 0.09), bevel: 0.01, bronzeDark, .translation(Vec3(0, 0.345, 0))); b.limb([Vec3(-0.08, 0.33, 0), Vec3(-0.06, 0.43, 0), Vec3(0.06, 0.43, 0), Vec3(0.08, 0.33, 0)], [0.009], steps: 9, segments: 6, .init(Pal.hex(0x5C4A40), .leather)); return b
    }
    /// The new one: an acorn, polished, with a ribbon round it. 0.60 m.
    static func lampDaka() -> MeshBuilder {
        var b = MeshBuilder(); b.lathe([Vec2(0, 0), Vec2(0.11, 0), Vec2(0.12, 0.015), Vec2(0.05, 0.04), Vec2(0.04, 0.07), Vec2(0.10, 0.10), Vec2(0.145, 0.15), Vec2(0.145, 0.16), Vec2(0.145, 0.16), Vec2(0, 0.155)], segments: 16, bronze)
        for i in 0..<7 { let a = Float(i) / 7 * 2 * .pi, d = Vec3(cos(a), 0, sin(a)); b.limb([d * 0.14 + Vec3(0, 0.155, 0), d * 0.175 + Vec3(0, 0.26, 0), d * 0.16 + Vec3(0, 0.36, 0)], [0.009], steps: 4, segments: 4, bronze) }
        let k = b.mark; b.lathe([Vec2(0.13, 0.355), Vec2(0.195, 0.35), Vec2(0.205, 0.37), Vec2(0.18, 0.44), Vec2(0.12, 0.49), Vec2(0.04, 0.515), Vec2(0, 0.52)], segments: 20, bronzeDark); b.warp(from: k) { p in let a = atan2(p.z, p.x); return p * (1 + 0.022 * sin(a * 13) * sin(p.y * 90)) }; b.limb([Vec3(0, 0.51, 0), Vec3(0.012, 0.56, 0), Vec3(0.045, 0.60, 0)], [0.020, 0.014, 0.012], steps: 5, segments: 7, oak)
        b.ring(0.052, 0.014, segments: 16, sides: 5, .init(Pal.hex(0x3E7470), .fabric), .translation(Vec3(0, 0.055, 0))); for s in [Float(-1), 1] { b.limb([Vec3(0, 0.055, -0.06), Vec3(0.055 * s, 0.09, -0.075), Vec3(0.06 * s, 0.04, -0.08), Vec3(0, 0.055, -0.06)], [0.010], steps: 8, segments: 5, .init(Pal.hex(0x3E7470), .fabric)); b.limb([Vec3(0, 0.055, -0.06), Vec3(0.03 * s, 0.005, -0.115)], [0.009], steps: 1, segments: 4, .init(Pal.hex(0x3E7470), .fabric)) }; return b
    }
}
