import Foundation
import simd

private typealias T = simd_float4x4

/// Trees, plants, fungi, rocks and sky dressing.
nonisolated extension MeshLibrary {
    // MARK: Canopies

    /// Leaf clouds on branch ends: a dark inner mass for depth, wrapped in small sprigs of single leaves. Leaf normals follow the cloud, so light rolls softly
    /// over the crown, and gaps between the clouds let sky and branches show. `leaves` is the total, `size` the length of one leaf.
    private static func canopy(_ b: inout MeshBuilder, _ blobs: [(c: Vec3, r: Vec3)], detail n: Int = 3, lo: Vec3, hi: Vec3, leaves: Int, size: Float, seed: UInt64, sway: Float = 0.45, broad: Float = 0.33, droop: Float = 0.25, round: Bool = true) {
        var rng = SeededRandom(seed), c = MeshBuilder()
        let off = Float(seed) * 3.7, core: Float = 0.66
        func buried(_ p: Vec3, _ own: Int, _ depth: Float) -> Bool { blobs.indices.contains { $0 != own && simd_length((p - blobs[$0].c) / blobs[$0].r) < depth } }
        func mass(_ i: Int, _ d: Vec3) -> Float { 1 + 0.20 * Noise.value(d * 2.1 + off + Float(i) * 7) + 0.10 * Noise.value(d * 4.7 + off) }
        for (i, o) in blobs.enumerated() {
            var m = MeshBuilder()
            m.puff(o.r * core, n, Paint(lo, .foliage), .translation(o.c)) { mass(i, $0) }
            let hidden = m.mesh.vertices.map { buried($0.position.xyz, i, core * 0.92) }
            m.mesh.indices = stride(from: 0, to: m.mesh.indices.count, by: 3).flatMap { t -> [UInt32] in
                let q = [m.mesh.indices[t], m.mesh.indices[t + 1], m.mesh.indices[t + 2]]; return q.allSatisfy { hidden[Int($0)] } ? [] : q
            }
            c.mesh.append(m.mesh)
        }
        let y0 = blobs.map { $0.c.y - $0.r.y }.min() ?? 0, y1 = blobs.map { $0.c.y + $0.r.y }.max() ?? 1
        c.ramp(from: 0, lo * 0.72, lerp(lo, hi, 0.45), y0, y1)
        c.mottle(from: 0, 0.16, frequency: 1.4, seed: off)
        c.occlude(size * 6, strength: 0.75, shade: lerp(lo, Pal.hex(0x3A3A7A), 0.35) * 0.55)
        let total = blobs.reduce(0) { $0 + $1.r.x * $1.r.y }, cl = MeshBuilder.linear(lo), ch = MeshBuilder.linear(hi), per = 6
        for (i, o) in blobs.enumerated() {
            let sprigs = max(Int(Float(leaves) * o.r.x * o.r.y / total) / per, 3), turn = rng.range(0, 6.28)
            for k in 0..<sprigs {                                             // even spiral over the cloud, thinner underneath
                let y = 1 - 1.72 * powf((Float(k) + 0.5) / Float(sprigs), 1.08) + rng.range(-0.07, 0.07), a = Float(k) * 2.39996 + turn + rng.range(-0.25, 0.25), s = sqrt(max(1 - y * y, 0)), d = Vec3(cos(a) * s, clamp(y, -1, 1), sin(a) * s)
                let p = o.c + d * o.r * (mass(i, d) * rng.range(0.72, 1.02))
                if buried(p, i, 0.80) { continue }
                let nrm = (d / o.r).unit, east = simd_cross(abs(nrm.y) < 0.95 ? .up : Vec3(1, 0, 0), nrm).unit, down = simd_cross(east, nrm)
                let roll = rng.range(-1.2, 1.2), dir = (down * cos(roll) + east * sin(roll) + nrm * rng.range(0.25, 0.75)).unit, side = simd_cross(dir, nrm).unit, up = simd_cross(side, dir)
                let h = smoothstep01((p.y - y0) / (y1 - y0)), tone = rng.range(0.80, 1.18), mix = clamp(h * 0.75 + 0.10 + 0.22 * nrm.y, 0, 1), tint = lerp(cl, ch, mix) * tone, long = size * rng.range(1.3, 1.9)
                for j in 0..<per {                                            // leaves alternate along a bowed twig; the last one ends it
                    let u = Float(j) / Float(per - 1), flip: Float = j % 2 == 0 ? 1 : -1, root = p - nrm * size * 0.30 + dir * long * u * 0.72 - Vec3(0, droop * long * u * u, 0)
                    let ax = (dir * (0.55 + u) + side * flip * (1.05 - 0.85 * u) + up * rng.range(0.05, 0.40) - Vec3(0, droop, 0)).unit, wing = simd_cross(ax, up).unit, face = simd_cross(wing, ax)
                    let l = size * rng.range(0.78, 1.18) * (1 - 0.18 * u), w = l * broad, base = UInt32(c.mark), light = (nrm + face * 0.45 + Vec3(rng.range(-0.18, 0.18), 0.08, rng.range(-0.18, 0.18))).unit, col = tint * rng.range(0.9, 1.12)
                    let spine = root + ax * l * 0.30, crest = root + ax * l * 0.66 - Vec3(0, l * 0.03, 0)
                    let rounded = [(root, Float(0.55)), (spine + wing * w * 0.92 + face * w * 0.35, 0.90), (crest + wing * w * 0.74 + face * w * 0.28, 1.08), (root + ax * l - Vec3(0, l * 0.12, 0), 1.28), (crest - wing * w * 0.74 + face * w * 0.28, 1.08), (spine - wing * w * 0.92 + face * w * 0.35, 0.90)]
                    for (q, k) in round ? rounded : [rounded[0], rounded[1], rounded[3], rounded[5]] {
                        c.mesh.vertices.append(Vertex(position: Vec4(q, Float(Surface.foliage.rawValue)), normal: Vec4(light, 0), color: Vec4(simd_min(col * k, Vec3(repeating: 1)), 0)))
                    }
                    c.mesh.indices += round ? [base, base + 1, base + 5, base + 1, base + 2, base + 4, base + 1, base + 4, base + 5, base + 2, base + 3, base + 4] : [base, base + 1, base + 2, base, base + 2, base + 3]
                }
            }
        }
        for i in 0..<c.mark { c.mesh.vertices[i].normal.w = sway * (0.55 + 0.45 * smoothstep01((c.mesh.vertices[i].position.y - y0) / (y1 - y0))) }
        b.add(c.mesh)
    }
    /// Boughs from the trunk to every leaf cloud: `forks` are where main limbs leave the trunk, `elbows` where they split towards the nearest clouds.
    private static func boughs(_ b: inout MeshBuilder, _ forks: [(at: Vec3, elbow: Vec3, r: Float)], _ clouds: [(c: Vec3, r: Vec3)], lo: Vec3, hi: Vec3) {
        let k = b.mark
        for f in forks { b.limb([f.at, lerp(f.at, f.elbow, 0.5) + (f.elbow - f.at).flat * 0.14 - Vec3(0, 0.08, 0), f.elbow], [f.r * 1.25, f.r, f.r * 0.78], steps: 5, segments: 7, Paint(lo, .wood)) }
        for c in clouds {
            guard let f = forks.min(by: { simd_distance($0.elbow, c.c) < simd_distance($1.elbow, c.c) }) else { continue }
            let d = c.c - f.elbow; if d.length < 0.25 { continue }
            b.limb([f.elbow - d.unit * f.r * 0.4, f.elbow + d * 0.5 + d.flat * 0.10 + Vec3(0, -0.05, 0), c.c + d.unit * c.r.x * 0.25], [f.r * 0.72, f.r * 0.5, f.r * 0.22], steps: 4, segments: 5, Paint(lo, .wood))
        }
        let ys = b.mesh.vertices[k...].map(\.position.y); b.ramp(from: k, lo, hi, (ys.min() ?? 0) - 0.5, ys.max() ?? 1)
    }
    /// Trunk with flared buttress roots.
    private static func trunk(_ b: inout MeshBuilder, _ path: [Vec3], _ radii: [Float], roots: Int, spread: Float, lo: Vec3, hi: Vec3, seed: Float = 0, twist: Float = 0) {
        let k = b.mark, r = radii[0], top = path[path.count - 1].y
        b.limb(path, radii, steps: 8, segments: 10, Paint(lo, .wood))
        b.warp(from: k) { p in
            let n = 0.10 * Noise.value(Vec3(p.x * 3, p.y * 0.9, p.z * 3) + seed) + 0.07 * cos(atan2(p.z, p.x) * 4 + p.y * twist)
            return Vec3(p.x + p.x * n, p.y, p.z + p.z * n)
        }
        for i in 0..<roots {
            let a = Float(i) / Float(roots) * 2 * .pi + seed, d = Vec3(cos(a), 0, sin(a)), l = spread * (0.8 + 0.4 * Noise.hash(Int32(i), Int32(seed * 9), 1))
            b.limb([d * r * 0.45 + Vec3(0, r * 1.7, 0), d * r * 0.95 + Vec3(0, r * 0.55, 0), d * l + Vec3(0, -0.02, 0)], [r * 0.42, r * 0.38, r * 0.10], steps: 5, segments: 7, Paint(lo, .wood))
        }
        b.ramp(from: k, lo, hi, 0, top * 0.8)
        b.blend(from: k, Pal.moss) { p, n in p.y < top * 0.35 ? smoothstep01(Noise.value(p * 2.5 + seed) * 2 + n.y) * 0.5 * (1 - p.y / (top * 0.35)) : 0 }
        b.occlude(r * 1.3, strength: 0.6, ground: r)
    }

    static func treeRound() -> MeshBuilder {
        var b = MeshBuilder()
        let lo = Pal.hex(0x5E3E2C), hi = Pal.hex(0x9C7350)
        trunk(&b, [Vec3(0, -0.1, 0), Vec3(0.10, 1.0, 0.03), Vec3(-0.12, 2.2, 0.05), Vec3(0.05, 3.5, 0), Vec3(-0.05, 4.7, 0.05)], [0.40, 0.28, 0.24, 0.16, 0.07], roots: 6, spread: 0.85, lo: lo, hi: hi, seed: 0.4)
        let clouds: [(c: Vec3, r: Vec3)] = [
            (Vec3(-0.10, 5.55, 0.05), Vec3(0.98, 0.72, 0.95)), (Vec3(0.95, 5.05, -0.35), Vec3(0.84, 0.62, 0.80)), (Vec3(-1.02, 4.95, 0.42), Vec3(0.86, 0.62, 0.84)), (Vec3(0.30, 4.80, 1.08), Vec3(0.86, 0.60, 0.80)), (Vec3(-0.35, 4.85, -1.05), Vec3(0.86, 0.62, 0.80)),
            (Vec3(1.95, 4.10, 0.28), Vec3(0.86, 0.56, 0.82)), (Vec3(-1.98, 3.92, -0.32), Vec3(0.90, 0.58, 0.84)), (Vec3(1.02, 3.86, 1.45), Vec3(0.84, 0.54, 0.76)), (Vec3(-0.92, 3.78, 1.58), Vec3(0.82, 0.54, 0.76)), (Vec3(1.00, 3.98, -1.45), Vec3(0.86, 0.56, 0.78)), (Vec3(-1.08, 3.80, -1.52), Vec3(0.82, 0.52, 0.76)),
            (Vec3(2.35, 3.35, -0.62), Vec3(0.56, 0.38, 0.54)), (Vec3(-2.40, 3.20, 0.60), Vec3(0.56, 0.38, 0.54))]
        boughs(&b, [(Vec3(-0.02, 2.55, 0.05), Vec3(1.05, 3.45, 0.10), 0.13), (Vec3(-0.12, 2.35, 0.05), Vec3(-1.12, 3.25, -0.10), 0.14), (Vec3(-0.05, 2.75, 0.06), Vec3(0.05, 3.55, 0.95), 0.11), (Vec3(-0.05, 2.65, 0.02), Vec3(-0.02, 3.60, -0.95), 0.11), (Vec3(0.02, 3.9, 0.02), Vec3(-0.05, 4.7, 0.05), 0.08)], clouds, lo: lo, hi: hi)
        canopy(&b, clouds, detail: 2, lo: Pal.hex(0x2B6540), hi: Pal.hex(0xA3C458), leaves: 2300, size: 0.235, seed: 11)
        return b
    }
    /// Sky-reaching conifer: whorls of drooping boughs, each carrying flat pads of needles.
    static func treeTall() -> MeshBuilder {
        var b = MeshBuilder()
        let lo = Pal.hex(0x4E3A4C), hi = Pal.hex(0x8C6A60)
        trunk(&b, [Vec3(0, -0.1, 0), Vec3(0.10, 2.2, 0), Vec3(-0.08, 5.0, 0.05), Vec3(0.10, 8.4, 0)], [0.38, 0.27, 0.18, 0.04], roots: 5, spread: 0.72, lo: lo, hi: hi, seed: 1.9)
        var pads: [(c: Vec3, r: Vec3)] = []; let k = b.mark
        for (t, y) in [Float(2.75), 3.85, 4.90, 5.85, 6.70, 7.45].enumerated() {
            let r: Float = [1.75, 1.55, 1.28, 1.02, 0.74, 0.48][t], arms = [6, 6, 5, 5, 4, 3][t], x = 0.09 * sin(y * 1.1)
            for i in 0..<arms {
                let a = (Float(i) + 0.35 * Noise.hash(Int32(i), Int32(t), 5)) / Float(arms) * 2 * .pi + Float(t) * 0.7, d = Vec3(cos(a), 0, sin(a)), l = r * (0.86 + 0.28 * Noise.hash(Int32(i), Int32(t), 3)), hub = Vec3(x, y + 0.42, 0), end = hub + d * l - Vec3(0, 0.30 + 0.16 * l, 0)
                b.limb([hub, lerp(hub, end, 0.5) + Vec3(0, 0.08, 0), end], [0.055, 0.04, 0.015], steps: 4, segments: 5, Paint(lo, .wood))
                pads.append((lerp(hub, end, 0.74), Vec3(l * 0.44, 0.17 + l * 0.12, l * 0.44)))
                if t < 3 { pads.append((lerp(hub, end, 0.34) + Vec3(0, 0.10, 0), Vec3(l * 0.32, 0.20, l * 0.32))) }
            }
        }
        b.ramp(from: k, lo, hi, 2, 8)
        pads += [(Vec3(0.09, 8.05, 0), Vec3(0.26, 0.40, 0.26)), (Vec3(0.10, 8.60, 0), Vec3(0.13, 0.42, 0.13))]
        canopy(&b, pads, detail: 2, lo: Pal.hex(0x1C5E5C), hi: Pal.hex(0x7DB068), leaves: 3200, size: 0.22, seed: 23, sway: 0.5, broad: 0.18, droop: 0.42, round: false)
        return b
    }
    static func treeBlossom() -> MeshBuilder {
        var b = MeshBuilder()
        let lo = Pal.hex(0x4E333C), hi = Pal.hex(0x8E625A)
        trunk(&b, [Vec3(0, -0.1, 0), Vec3(0.24, 0.9, 0.06), Vec3(-0.14, 1.9, -0.06), Vec3(0.14, 3.0, 0), Vec3(-0.05, 4.1, 0)], [0.40, 0.29, 0.25, 0.17, 0.07], roots: 6, spread: 0.85, lo: lo, hi: hi, seed: 3.1, twist: 2.4)
        let clouds: [(c: Vec3, r: Vec3)] = [
            (Vec3(0.05, 5.10, -0.05), Vec3(0.98, 0.58, 0.92)), (Vec3(-1.05, 4.72, 0.35), Vec3(0.88, 0.50, 0.82)), (Vec3(1.10, 4.68, -0.30), Vec3(0.86, 0.50, 0.82)), (Vec3(0.25, 4.45, 1.10), Vec3(0.86, 0.48, 0.80)), (Vec3(-0.20, 4.50, -1.15), Vec3(0.86, 0.50, 0.80)),
            (Vec3(2.25, 3.95, 0.40), Vec3(0.92, 0.46, 0.80)), (Vec3(-2.35, 3.72, 0.10), Vec3(0.94, 0.46, 0.82)), (Vec3(0.95, 3.68, 1.75), Vec3(0.82, 0.44, 0.74)), (Vec3(-1.00, 3.62, 1.70), Vec3(0.82, 0.44, 0.72)), (Vec3(1.05, 3.95, -1.62), Vec3(0.84, 0.46, 0.72)), (Vec3(-1.10, 3.85, -1.55), Vec3(0.80, 0.44, 0.72)),
            (Vec3(2.95, 3.35, -0.35), Vec3(0.50, 0.28, 0.46)), (Vec3(-3.00, 3.12, 0.55), Vec3(0.50, 0.28, 0.46))]
        boughs(&b, [(Vec3(-0.10, 1.95, -0.05), Vec3(1.35, 3.20, 0.15), 0.14), (Vec3(-0.12, 1.80, -0.05), Vec3(-1.45, 2.98, 0.10), 0.15), (Vec3(0.02, 2.35, -0.03), Vec3(0.05, 3.25, 1.10), 0.11), (Vec3(0.05, 2.45, -0.03), Vec3(0.02, 3.45, -1.10), 0.11), (Vec3(0.10, 3.2, 0), Vec3(-0.02, 4.1, 0), 0.08)], clouds, lo: lo, hi: hi)
        canopy(&b, clouds, detail: 2, lo: Pal.hex(0x95587A), hi: Pal.hex(0xEFD2D0), leaves: 2700, size: 0.165, seed: 37, sway: 0.4, broad: 0.46, droop: 0.12)
        return b
    }
    /// Giant of the old wood. Its trunk is ridged like twisted rope, the roots stand out like fins, and the crown is a roof of leaf clouds far overhead.
    static func treeElder() -> MeshBuilder {
        var b = MeshBuilder()
        let lo = Pal.hex(0x3F3230), hi = Pal.hex(0x7A6350)
        trunk(&b, [Vec3(0, -0.3, 0), Vec3(0.18, 2.4, 0.10), Vec3(-0.22, 5.0, -0.05), Vec3(0.15, 7.6, 0.12), Vec3(-0.1, 10.4, 0), Vec3(0.05, 13, 0)], [1.18, 0.86, 0.74, 0.62, 0.40, 0.14], roots: 9, spread: 3.3, lo: lo, hi: hi, seed: 5.2, twist: 0.9)
        var clouds: [(c: Vec3, r: Vec3)] = [(Vec3(0.2, 15.6, 0), Vec3(2.3, 1.15, 2.2))], forks: [(at: Vec3, elbow: Vec3, r: Float)] = [(Vec3(0.02, 11, 0), Vec3(0.1, 13.4, 0), 0.2)]
        for i in 0..<5 {                                                         // five great limbs, each with an outer, an inner and a hanging cloud
            let a = Float(i) / 5 * 2 * .pi + 0.35 * Noise.hash(Int32(i), 3, 8), d = Vec3(cos(a), 0, sin(a)), side = Vec3(-d.z, 0, d.x), y = 7.2 + 1.5 * Noise.hash(Int32(i), 5, 2)
            forks.append((d * 0.45 + Vec3(0, y, 0), d * 3.1 + Vec3(0, y + 2.7, 0) + side * 0.4, 0.34))
            clouds.append((d * 5.4 + Vec3(0, y + 3.6, 0) + side * 0.7, Vec3(2.0, 0.92, 1.9)))
            clouds.append((d * 2.7 + Vec3(0, y + 5.7, 0) - side * 0.8, Vec3(2.1, 1.0, 2.0)))
            clouds.append((d * 6.4 + Vec3(0, y + 2.1, 0) - side * 1.6, Vec3(1.25, 0.62, 1.2)))
        }
        boughs(&b, forks, clouds, lo: lo, hi: hi)
        canopy(&b, clouds, detail: 2, lo: Pal.hex(0x24523C), hi: Pal.hex(0x86A65A), leaves: 2500, size: 0.46, seed: 61, sway: 0.5, broad: 0.36, droop: 0.3)
        return b
    }
    static func bush() -> MeshBuilder {
        var b = MeshBuilder()
        canopy(&b, [(Vec3(0, 0.46, 0), Vec3(0.46, 0.40, 0.44)), (Vec3(0.44, 0.30, 0.14), Vec3(0.34, 0.28, 0.32)), (Vec3(-0.42, 0.32, -0.10), Vec3(0.36, 0.30, 0.34)), (Vec3(0.08, 0.26, -0.40), Vec3(0.32, 0.25, 0.28)), (Vec3(-0.10, 0.24, 0.42), Vec3(0.32, 0.24, 0.28))],
               detail: 2, lo: Pal.hex(0x276040), hi: Pal.hex(0x98BC58), leaves: 620, size: 0.135, seed: 5, sway: 0.25, broad: 0.36, round: false)
        for (x, y, z) in [(Float(0.22), Float(0.62), Float(-0.44)), (-0.42, 0.52, -0.40), (0.68, 0.42, -0.10), (-0.10, 0.86, 0.26), (0.30, 0.50, 0.46), (-0.62, 0.40, 0.14)] { b.bead(0.040, long: 1.05, Paint(Pal.coral, .matte, emissive: 0.08, sway: 0.2), .translation(Vec3(x, y, z))) }
        return b
    }

    // MARK: Ground plants

    static func fern() -> MeshBuilder {
        var b = MeshBuilder()
        let lo = MeshBuilder.linear(Pal.hex(0x235F3E)), hi = MeshBuilder.linear(Pal.hex(0x9CCB5E))
        for i in 0..<8 {                                                         // arching fronds; slim leaflets fold up from the rib and shorten to a tip
            let l: Float = [0.98, 0.72, 0.88][i % 3], t = T.rotY(Float(i) / 8 * 2 * .pi + 0.25 * Float(i % 3)), n = 13
            func rib(_ u: Float) -> Vec3 { Vec3(0.05 * sin(u * 3 + Float(i)), l * (1.35 * u - 0.98 * u * u) + 0.02, 0.03 + l * (0.42 * u + 0.52 * u * u)) }
            for j in 0..<n {
                let u = (Float(j) + 0.6) / Float(n), a = rib(u), along = (rib(u + 0.04) - rib(u - 0.04)).unit, up = simd_cross(along, Vec3(1, 0, 0)).unit, w = 0.27 * l * powf(sin((0.10 + 0.88 * u) * .pi), 0.8), thick = 0.034 * l * (1.25 - 0.6 * u)
                for s in [Float(-1), 1] {
                    let tip = a + Vec3(s * w, 0, 0) + along * w * 0.55 + up * w * 0.10, mid = lerp(a, tip, 0.42), base = UInt32(b.mark), nrm = t.direction((up + Vec3(-s * 0.35, 0.2, 0)).unit)
                    for (p, k) in [(a, u * 0.6 - 0.05), (mid + along * thick, u * 0.7 + 0.12), (tip, u * 0.7 + 0.32), (mid - along * thick, u * 0.7 + 0.05)] { b.mesh.vertices.append(Vertex(position: Vec4(t.point(p), Float(Surface.foliage.rawValue)), normal: Vec4(nrm, 0), color: Vec4(lerp(lo, hi, clamp(k, 0, 1)), 0))) }
                    b.mesh.indices += [base, base + 1, base + 2, base, base + 2, base + 3]
                }
            }
        }
        b.sway(from: 0, 0.05, 0.6, 0.6)
        return b
    }
    private static func stalk(_ b: inout MeshBuilder, _ foot: Vec3, _ head: Vec3, bow: Vec3 = .zero, r: Float = 0.014) { b.spike(foot, head + (head - foot) * 0.08, r, bend: bow, rings: 2, segments: 4, Paint(Pal.hex(0x3F8A48), .foliage), tip: Pal.hex(0x8FC75A)) }
    static func flowerA() -> MeshBuilder {                                      // sun-daisies
        var b = MeshBuilder()
        for (x, z, h, s) in [(Float(0), Float(0), Float(0.52), Float(1)), (0.17, 0.10, 0.34, 0.75)] {
            let head = Vec3(x + 0.03, h, z - 0.03); stalk(&b, Vec3(x * 0.4, 0, z * 0.4), head)
            let t = T.translation(head) * .rotX(-0.5) * .rotZ(-0.25) * .scale(s)
            for i in 0..<7 { b.blade(0.17, [0.02, 0.058, 0], curl: -0.45, fold: 0.15, Paint(Pal.hex(0xFFD9E6), .foliage), tip: Pal.hex(0xFFFFFF), t * .rotY(Float(i) / 7 * 2 * .pi) * .rotX(1.25)) }
            b.bead(0.065, long: 0.55, Paint(Pal.amber, .foliage, emissive: 0.1), t * .translation(Vec3(0, 0.018, 0)))
        }
        for a in [Float(0.6), 3.4] { b.blade(0.24, [0.015, 0.05, 0.03, 0], curl: 0.9, Paint(Pal.leafDark, .foliage), tip: Pal.leafLight, .rotY(a) * .rotX(0.6)) }
        b.sway(from: 0, 0, 0.5, 0.6)
        return b
    }
    static func flowerB() -> MeshBuilder {                                      // nodding bluebells
        var b = MeshBuilder()
        for (a, h) in [(Float(0.4), Float(0.50)), (2.5, 0.42), (4.6, 0.34)] {
            let d = Vec3(cos(a), 0, sin(a)), top = d * 0.10 + Vec3(0, h, 0), tip = d * 0.19 + Vec3(0, h - 0.03, 0)
            b.spike(d * 0.02, top, 0.013, bend: -d * 0.02, segments: 4, Paint(Pal.hex(0x3F8A48), .foliage), tip: Pal.hex(0x8FC75A))
            b.spike(top - Vec3(0, 0.03, 0), tip, 0.010, bend: Vec3(0, 0.02, 0), rings: 1, segments: 4, Paint(Pal.hex(0x8FC75A), .foliage))
            var bell = MeshBuilder()
            bell.lathe([Vec2(0, -0.035), Vec2(0.055, -0.115), Vec2(0.092, -0.12), Vec2(0.056, -0.07), Vec2(0.047, -0.015), Vec2(0, 0.01)], segments: 7, Paint(Pal.hex(0x6E7BF0), .foliage))
            bell.ramp(from: 0, Pal.hex(0xC9D2FF), Pal.hex(0x5A5FE0), -0.12, -0.01)
            b.add(bell.mesh, .translation(tip) * .rotation(0.35, simd_cross(.up, -d)))
        }
        for a in [Float(1.4), 3.6, 5.6] { b.blade(0.30, [0.02, 0.032, 0], curl: 0.8, Paint(Pal.leafDark, .foliage), tip: Pal.leafLight, .rotY(a) * .rotX(0.45)) }
        b.sway(from: 0, 0, 0.5, 0.6)
        return b
    }
    static func flowerC() -> MeshBuilder {                                      // ember-foxglove spire
        var b = MeshBuilder()
        stalk(&b, .zero, Vec3(0.02, 0.70, 0), bow: Vec3(0.02, 0, 0.01), r: 0.018)
        for i in 0..<17 {
            let u = Float(i) / 16, a = Float(i) * 2.39996, r = lerp(0.078, 0.018, u), s = lerp(0.052, 0.022, u)
            b.bead(s * 1.1, long: 1.25, Paint(lerp(Pal.hex(0xE8437A), Pal.hex(0xFFC26E), u), .foliage, emissive: 0.08), .translation(Vec3(cos(a) * r + 0.02, lerp(0.27, 0.72, u), sin(a) * r)) * .rotY(a))
        }
        for a in [Float(0.3), 2.4, 4.4] { b.blade(0.26, [0.02, 0.05, 0.03, 0], curl: 1.0, Paint(Pal.leafDark, .foliage), tip: Pal.leafLight, .rotY(a) * .rotX(0.55)) }
        b.sway(from: 0, 0, 0.7, 0.55)
        return b
    }
    static func tallGrassClump() -> MeshBuilder {
        var b = MeshBuilder(); var rng = SeededRandom(2)
        for i in 0..<14 {
            let a = Float(i) * 2.39996, r = 0.05 + 0.17 * sqrt(Float(i) / 14)
            b.blade(rng.range(0.55, 0.95), [0.032, 0.028, 0.018, 0], curl: rng.range(0.4, 1.1), Paint(Pal.hex(0x2F7D43), .foliage), tip: rng.unit() < 0.3 ? Pal.hex(0xEBDD84) : Pal.hex(0xAEDB5C), .translation(Vec3(cos(a) * r, 0, sin(a) * r)) * .rotY(.pi / 2 - a + rng.range(-0.5, 0.5)) * .rotX(0.12))
        }
        b.sway(from: 0, 0, 0.8, 0.8)
        return b
    }
    static func reed() -> MeshBuilder {
        var b = MeshBuilder()
        for (x, z, h) in [(Float(0), Float(0), Float(1.60)), (0.13, 0.08, 1.30), (-0.11, 0.10, 1.12)] {
            let lean = Vec3(x * 0.8, 0, z * 0.8)
            stalk(&b, Vec3(x, 0, z), Vec3(x, h, z) + lean, r: 0.018)
            b.limb([Vec3(x, h * 0.76, z) + lean * 0.76, Vec3(x, h * 0.90, z) + lean * 0.9], [0.042, 0.038], steps: 1, segments: 4, Paint(Pal.hex(0x8A5432), .fabric))
        }
        for i in 0..<5 { let a = Float(i) * 1.26 + 0.3; b.blade(1.0 + 0.2 * Float(i % 3), [0.03, 0.034, 0.02, 0], curl: 0.75, Paint(Pal.hex(0x3C8A5E), .foliage), tip: Pal.hex(0xB6DC74), .rotY(a) * .translation(Vec3(0, 0, 0.05)) * .rotX(0.08)) }
        b.sway(from: 0, 0, 1.5, 0.8)
        return b
    }

    // MARK: Rocks

    private static func rockCoat(_ b: inout MeshBuilder, from k: Int, _ y0: Float, _ y1: Float, moss: Float) {
        b.ramp(from: k, Pal.stoneDark, Pal.stoneLight, y0, y1)
        b.mottle(from: k, 0.16, frequency: 3 / max(y1 - y0, 0.5))
        b.blend(from: k, Pal.hex(0xB08E78)) { p, _ in 0.35 * smoothstep01(sin(p.y / (y1 - y0) * 17 + Noise.value(p * 1.3) * 2.5) * 1.5 - 0.4) }      // warm strata
        b.blend(from: k, Pal.moss) { p, n in moss * smoothstep01((n.y - 0.45) / 0.35) * smoothstep01(0.75 + Noise.value(p * 1.7)) }
    }
    static func rockSmall() -> MeshBuilder {
        var b = MeshBuilder()
        for (c, r, seed) in [(Vec3(0, 0.17, 0), Vec3(0.33, 0.27, 0.29), UInt64(4)), (Vec3(0.27, 0.07, -0.13), Vec3(0.15, 0.13, 0.14), 9)] {
            let f = Sdf.Boulder(r, faces: 12, seed: seed)
            b.blob(c - r * 1.15, c + r * 1.15, cell: r.x * 0.29, Paint(Pal.stone, .stone)) { max(f($0 - c), -0.03 - $0.y) }
        }
        rockCoat(&b, from: 0, -0.05, 0.46, moss: 0.5)
        b.occlude(0.14, strength: 0.6, ground: 0.12)
        return b
    }
    static func rockLarge() -> MeshBuilder {
        var b = MeshBuilder()
        for (c, r, seed) in [(Vec3(0, 0.90, 0), Vec3(1.18, 1.22, 1.08), UInt64(21)), (Vec3(0.86, 0.38, -0.52), Vec3(0.60, 0.58, 0.55), 33), (Vec3(-0.92, 0.20, -0.50), Vec3(0.40, 0.36, 0.38), 41)] {
            let f = Sdf.Boulder(r, faces: 14, seed: seed)
            b.blob(c - r * 1.3, c + r * 1.3, cell: r.x * 0.175, Paint(Pal.stone, .stone)) { p in let k = 0.82 + 0.24 * p.y / (c.y * 2); return max(f(Vec3((p.x - c.x) * k, p.y - c.y, (p.z - c.z) * k)), -0.10 - p.y) }      // broad foot
        }
        rockCoat(&b, from: 0, -0.1, 1.95, moss: 0.85)
        for i in 0..<7 { let a = Float(i) * 1.1; b.blade(0.26, [0.03, 0.026, 0], curl: 0.7, Paint(Pal.leafDark, .foliage, sway: 0.2), tip: Pal.leafLight, .translation(Vec3(0.75 + 0.1 * cos(a), 0.88, -0.42 + 0.1 * sin(a))) * .rotY(a) * .rotX(0.3)) }
        b.occlude(0.45, strength: 0.65, ground: 0.4)
        return b
    }
    /// 6 x 5 m natural arch; the 4 x 3.6 m opening along Z is kept clear.
    static func rockArch() -> MeshBuilder {
        var b = MeshBuilder()
        func stone(_ p: Vec3) -> Float {
            let slump = 0.16 * Noise.value(p * 0.9 + 3) + 0.10 * Noise.value(p * 2.1 + 8), ledge = 0.05 * sin(p.y * 5 + Noise.value(p) * 2)
            let hill = simd_length(Vec2(p.x / 3.05, max(p.y, 0) / 5.05)), z = abs(p.z) - (1.02 - 0.05 * p.y) - slump * 1.2 - ledge
            var d = -Sdf.join(-((hill - 1) * 3 - slump - ledge), -z, 0.5)
            let door = max(abs(p.x) - 2.0, p.y > 1.6 ? simd_length(Vec2(p.x, p.y - 1.6)) - 2.0 : -9)     // clear opening, only ever widened by the noise
            d = max(d, -(door - 0.12 - max(slump, 0) * 0.5))
            return max(d, -0.12 - p.y)
        }
        b.blob(Vec3(-3.4, -0.35, -1.35), Vec3(3.4, 5.4, 1.35), cell: 0.25, Paint(Pal.stone, .stone), sdf: stone)
        rockCoat(&b, from: 0, 0, 5, moss: 0.95)
        for (i, x) in [Float(-1.35), -0.6, 0.35, 1.2].enumerated() {              // hanging vines clear the opening's edge
            let side: Float = i % 2 == 0 ? -1 : 1, top = 4.9 - 0.42 * x * x * 0.55, len = 0.60 + 0.25 * Noise.hash(Int32(i), 1, 9)
            let path = (0...6).map { j -> Vec3 in let u = Float(j) / 6; return Vec3(x + 0.08 * sin(u * 6 + x), top - 0.25 - u * len, side) }.map { q in
                var z: Float = 1.4; while z > 0.6, stone(Vec3(q.x, q.y, side * z)) > 0.03 { z -= 0.03 }
                return Vec3(q.x, q.y, side * z)
            }
            vine(&b, path, out: { _ in Vec3(0, 0, side) }, leaf: 0.24, radius: 0.035, seed: UInt64(i + 3))
        }
        b.occlude(0.7, strength: 0.65, ground: 0.6)
        return b
    }

    // MARK: Fungi and crystals

    static func mushroomGlowSmall() -> MeshBuilder {
        var b = MeshBuilder()
        for (x, z, h, r) in [(Float(0), Float(0), Float(0.40), Float(0.19)), (0.19, -0.08, 0.24, 0.125), (-0.15, -0.13, 0.17, 0.095)] {
            let k = b.mark, foot = Vec3(x * 0.75, 0, z * 0.75), t = T.translation(Vec3(x, h, z)) * .rotZ(-x * 1.2) * .rotX(z * 1.2)
            b.spike(foot, Vec3(x, h + r * 0.7, z), r * 0.34, rings: 1, segments: 6, Paint(Pal.hex(0xD8F7EE), .mushroom, emissive: 0.15))
            b.ramp(from: k, Pal.hex(0x5E8FA0), Pal.hex(0xD8F7EE), 0, h)
            b.lathe([Vec2(0, r * 0.12), Vec2(r * 0.9, -r * 0.04), Vec2(r, r * 0.06)], segments: 9, Paint(Pal.hex(0x8FF5E0), .mushroom, emissive: 0.9), t)
            let c = b.mark
            b.lathe([Vec2(r, r * 0.06), Vec2(r * 0.86, r * 0.45), Vec2(r * 0.5, r * 0.78), Vec2(0, r * 0.9)], segments: 9, Paint(Pal.hex(0x2FB6C4), .mushroom, emissive: 0.35), t)
            b.ramp(from: c, Pal.hex(0x7DF5E0), Pal.hex(0x2A8FC8), h, h + r * 0.9)
        }
        b.sway(from: 0, 0, 0.5, 0.06)
        return b
    }
    static func mushroomGlowTall() -> MeshBuilder {
        var b = MeshBuilder()
        func one(_ foot: Vec3, _ head: Vec3, _ r: Float, _ hue: (Vec3, Vec3)) {
            let k = b.mark, h = head.y
            b.limb([foot, foot + Vec3((foot.x - head.x) * 0.35, h * 0.45, 0.02), head + Vec3(0, r * 0.35, 0)], [r * 0.26, r * 0.15, r * 0.16], steps: 8, segments: 9, Paint(Pal.cream, .mushroom, emissive: 0.2))
            b.ramp(from: k, Pal.hex(0x5B5C94), Pal.hex(0xE6E2FF), 0, h)
            let t = T.translation(head) * .rotZ((foot.x - head.x) * 0.45)
            mushroomCap(&b, rim: r, y0: 0, height: r * 0.85, segments: 20, gills: 10, base: hue.0, crown: hue.1, gill: Pal.hex(0xBFFFF2), emissive: 0.25, gillGlow: 1.2, t)
            b.ring(r * 0.21, r * 0.055, segments: 12, sides: 5, Paint(Pal.hex(0xE6E2FF), .mushroom, emissive: 0.3), .translation(lerp(foot, head, 0.80)))
            for i in 0..<8 { let a = Float(i) * 2.4, u: Float = i < 3 ? 0.42 : 0.80, n = Vec3(cos(a) * sin(u * 1.45), cos(u * 1.45), sin(a) * sin(u * 1.45)); b.puff(Vec3(r * 0.10, r * 0.03, r * 0.10), 2, Paint(Pal.hex(0xE8FFFB), .mushroom, emissive: 1.6), t * .translation(Vec3(n.x * r, n.y * r * 0.84, n.z * r)) * .alignUp(Vec3(n.x, n.y * 1.5, n.z))) }
            for i in 0..<7 {                                                      // luminous drops on the lip
                let a = Float(i) / 7 * 2 * .pi, p = t.point(Vec3(cos(a) * r * 0.95, 0, sin(a) * r * 0.95)), l = r * (0.22 + 0.16 * Noise.hash(Int32(i), 2, 6))
                b.spike(p + Vec3(0, 0.02, 0), p - Vec3(0, l, 0), 0.012, rings: 1, segments: 4, Paint(Pal.hex(0xBFFFF2), .glow, emissive: 1))
                b.bead(r * 0.055, long: 1.5, Paint(Pal.hex(0xDFFFF8), .glow, emissive: 2.4), .translation(p - Vec3(0, l, 0)))
            }
        }
        one(Vec3(0, -0.03, 0), Vec3(0.10, 1.48, 0), 0.62, (Pal.hex(0x8B5CF0), Pal.hex(0x4A3FB8)))
        one(Vec3(0.10, -0.03, 0.10), Vec3(0.50, 0.70, 0.20), 0.30, (Pal.hex(0x4FD0E8), Pal.hex(0x3A62C8)))
        b.occlude(0.3, strength: 0.4, ground: 0.12)
        b.sway(from: 0, 0.3, 2.0, 0.06)
        return b
    }
    static func mushroomGiant() -> MeshBuilder {
        var b = MeshBuilder()
        trunk(&b, [Vec3(0, -0.2, 0), Vec3(0.25, 2.2, 0.05), Vec3(-0.15, 5.0, 0), Vec3(0.05, 7.5, 0)], [0.90, 0.62, 0.55, 0.66], roots: 6, spread: 1.35, lo: Pal.hex(0x6A6088), hi: Pal.hex(0xEADFD8), seed: 0.7)
        for i in 0..<b.mark { b.mesh.vertices[i].position.w = Float(Surface.mushroom.rawValue) }
        var k = b.mark                                                            // ragged skirt
        b.lathe([Vec2(0.50, 6.35), Vec2(1.05, 5.75), Vec2(1.30, 5.38), Vec2(1.33, 5.42), Vec2(1.10, 5.86), Vec2(0.52, 6.55)], segments: 32, Paint(Pal.cream, .mushroom))
        b.warp(from: k) { p in let r = simd_length(p.xz), a = atan2(p.z, p.x), f = smoothstep01((r - 0.6) / 0.6); return Vec3(p.x * (1 + 0.06 * f * cos(a * 8)), p.y + f * 0.16 * cos(a * 8 + 1), p.z * (1 + 0.06 * f * cos(a * 8))) }
        b.ramp(from: k, Pal.hex(0xB59AC8), Pal.hex(0xF6ECE0), 5.3, 6.4)
        k = b.mark
        mushroomCap(&b, rim: 4.1, y0: 6.95, height: 2.05, segments: 36, gills: 20, base: Pal.hex(0xB04A9A), crown: Pal.hex(0x6A3FB0), gill: Pal.hex(0xFFD9B8), emissive: 0.05, gillGlow: 0.55)
        b.warp(from: k) { p in let r = simd_length(p.xz) / 4.1, a = atan2(p.z, p.x); return p + Vec3(0, r * r * (0.16 * cos(a * 3 + 1) + 0.10 * cos(a * 5)), 0) }
        for i in 0..<19 {
            let a = Float(i) * 2.39996, u = sqrt((Float(i) + 0.3) / 19) * 0.98, n = Vec3(cos(a) * sin(u * 1.42), cos(u * 1.42), sin(a) * sin(u * 1.42)), s: Float = 0.55 - 0.32 * u + 0.12 * Noise.hash(Int32(i), 4, 4)
            let r = n.flat.length, p = Vec3(n.x * 4.06, 6.95 + 2.03 * n.y + r * r * (0.16 * cos(3 * a + 1) + 0.10 * cos(5 * a)), n.z * 4.06)
            b.puff(Vec3(s, 0.10, s), s > 0.42 ? 3 : 2, Paint(Pal.hex(0xFFE3BC), .mushroom, emissive: 0.15), .translation(p) * .alignUp(Vec3(n.x * 0.5, n.y, n.z * 0.5).unit)) { d in 1 + 0.10 * Noise.value(d * 2 + a) }
        }
        for (a, y, s) in [(Float(0.4), Float(1.7), Float(0.55)), (0.9, 2.45, 0.42), (3.3, 2.9, 0.50), (3.9, 3.6, 0.38), (2.6, 1.2, 0.36)] {   // shelf fungi
            let d = Vec3(cos(a), 0, sin(a)); k = b.mark
            b.puff(Vec3(s, s * 0.22, s), 3, Paint(Pal.amber, .mushroom), .translation(d * 0.72 + Vec3(0.1, y, 0)))
            b.ramp(from: k, Pal.hex(0xFFD9A0), Pal.hex(0xE07A4A), y - s * 0.2, y + s * 0.2)
        }
        b.occlude(1.1, strength: 0.6, ground: 0.8)
        return b
    }
    static func crystalCluster() -> MeshBuilder {
        var c = MeshBuilder(); var rng = SeededRandom(14)
        for (a, tilt, h, r) in [(Float(0), Float(0.06), Float(1.75), Float(0.26)), (0.5, 0.42, 1.20, 0.19), (1.9, 0.50, 1.00, 0.17), (3.0, 0.40, 1.32, 0.20), (4.2, 0.62, 0.85, 0.15), (5.3, 0.45, 1.05, 0.18), (2.45, 0.85, 0.62, 0.12), (6.0, 0.95, 0.55, 0.11)] {
            let k = c.mark, pink = h < 1.02 && h > 0.6, t = T.translation(Vec3(cos(a), 0, sin(a)) * (tilt > 0.1 ? 0.20 : 0)) * .rotation(tilt, Vec3(sin(a), 0, -cos(a))) * .rotY(rng.range(0, 1))
            c.lathe([Vec2(r * 0.72, -0.15), Vec2(r, h * 0.55), Vec2(r * 0.92, h * 0.74), Vec2(0, h)], segments: 6, Paint(Pal.hex(0x6FD6FF), .crystal, emissive: 0.4), t)
            c.ramp(from: k, Pal.hex(0x5B2BC4), pink ? Pal.hex(0xF08AE0) : Pal.hex(0x5CD6F2), h * 0.12, h * 1.05)
            for i in k..<c.mark { c.mesh.vertices[i].color.w = 0.12 + 0.35 * clamp(c.mesh.vertices[i].position.y / h, 0, 1) }
        }
        var b = MeshBuilder(); b.mesh = MeshBuilder.faceted(c.mesh, jitter: 0.25)
        let k = b.mark
        for i in 0..<6 { let a = Float(i) * 1.05 + 0.4, s = rng.range(0.16, 0.26); b.puff(Vec3(s, s * 0.7, s), 2, Paint(Pal.stone, .stone), .translation(Vec3(cos(a) * 0.42, 0.03, sin(a) * 0.42))) { d in 1 + 0.2 * Noise.value(d * 2 + a) } }
        b.ramp(from: k, Pal.hex(0x3E3A5C), Pal.hex(0x8F88A8), -0.1, 0.2)
        return b
    }

    // MARK: Sky

    /// Pivot = centre. About 6 x 2.4 x 3.4 m.
    static func cloudPuff() -> MeshBuilder {
        var b = MeshBuilder()
        let puffs: [(Vec3, Float)] = [(Vec3(0.10, 0.35, 0), 1.12), (Vec3(1.30, 0.00, 0.10), 0.86), (Vec3(-1.25, 0.08, -0.10), 0.92), (Vec3(2.20, -0.35, 0), 0.62), (Vec3(-2.25, -0.32, 0.10), 0.68), (Vec3(0.75, -0.22, 0.95), 0.74), (Vec3(-0.60, -0.20, 0.98), 0.70),
                                      (Vec3(-0.70, -0.22, -0.95), 0.74), (Vec3(0.70, -0.20, -0.92), 0.72), (Vec3(0.85, 0.80, 0.10), 0.62), (Vec3(-0.70, 0.90, -0.05), 0.64), (Vec3(2.75, -0.62, 0.05), 0.40), (Vec3(-2.80, -0.60, 0), 0.42)]
        b.blob(Vec3(-3.45, -1.25, -2.0), Vec3(3.45, 1.95, 2.0), cell: 0.27, Paint(Vec3(1, 1, 1), .cloud)) { p in
            var d = Float(9)
            for (c, r) in puffs { d = Sdf.join(d, simd_distance(p, c) - r, 0.12) }
            return -Sdf.join(-(d + 0.05 * Noise.value(p * 1.6)), p.y + 0.85, 0.35)                   // flattened belly
        }
        b.ramp(from: 0, Pal.hex(0xB9B4E0), Pal.hex(0xFFFDF6), -0.95, 0.75)
        b.blend(from: 0, Pal.hex(0xFFE4D6)) { p, n in 0.45 * smoothstep01(1 - abs(n.y)) }
        b.occlude(0.7, strength: 0.6, shade: Pal.hex(0xAFA6E0))
        return b
    }
    /// Pivot = centre. About 3 m wide and 3 m tall with a grassy top.
    static func floatingRock() -> MeshBuilder {
        var b = MeshBuilder()
        b.blob(Vec3(-1.8, -2.75, -1.8), Vec3(1.8, 0.45, 1.8), cell: 0.24, Paint(Pal.stone, .stone)) { p in
            let u = clamp(-p.y / 2.5, 0, 1), r = 1.24 * powf(1 - u, 0.62) + 0.10 * sin(p.y * 6) + 0.30 * Noise.value(p * 1.5 + 2)
            return max(simd_length(p.xz) - r, p.y - 0.06, -2.6 - p.y) * 0.8
        }
        b.ramp(from: 0, Pal.hex(0x57506E), Pal.hex(0xC0A78C), -2.4, -0.1)
        b.blend(from: 0, Pal.hex(0x8A6A5A)) { p, _ in 0.5 * smoothstep01(sin(p.y * 9 + Noise.value(p * 1.3) * 2) * 1.5 - 0.3) }
        var k = b.mark                                                            // overhanging turf
        b.lathe([Vec2(0, -0.05), Vec2(1.25, -0.05), Vec2(1.52, -0.24), Vec2(1.58, -0.10), Vec2(1.46, 0.12), Vec2(1.0, 0.24), Vec2(0.5, 0.31), Vec2(0, 0.33)], segments: 32, Paint(Pal.leaf, .grass))
        b.warp(from: k) { p in let a = atan2(p.z, p.x), r = simd_length(p.xz) / 1.5, m = 1 + 0.12 * Noise.value(p * 1.5 + 2) + 0.05 * r * cos(a * 9); return Vec3(p.x * m, p.y - 0.12 * r * r * r * (0.5 + 0.5 * cos(a * 9 + 1)) + 0.05 * Noise.value(p * 2), p.z * m) }
        b.ramp(from: k, Pal.leafDark, Pal.hex(0x9ED052), -0.28, 0.28)
        for (i, a) in [Float(0.5), 2.2, 4.0, 5.3].enumerated() {                  // dangling roots
            let d = Vec3(cos(a), 0, sin(a)), y: Float = -1.0 - 0.3 * Float(i % 3), r = 1.0 - 0.18 * Float(i % 3); k = b.mark
            b.limb([d * (r - 0.25) + Vec3(0, y + 0.25, 0), d * (r + 0.1) + Vec3(0, y - 0.1, 0), d * (r - 0.05) + Vec3(0.08, y - 0.75, 0.05)], [0.055, 0.04, 0.008], steps: 6, segments: 5, Paint(Pal.hex(0x7A5A48), .wood))
        }
        b.puff(Vec3(0.30, 0.24, 0.27), 3, Paint(Pal.stone, .stone), .translation(Vec3(0.55, 0.30, 0.35))) { d in 1 + 0.2 * Noise.value(d * 2) }
        var rng = SeededRandom(6)
        for i in 0..<16 { let a = Float(i) * 2.4, r = 1.25 * sqrt(Float(i + 1) / 16); b.blade(rng.range(0.22, 0.42), [0.035, 0.03, 0], curl: 0.8, Paint(Pal.leafDark, .foliage, sway: 0.35), tip: Pal.leafLight, .translation(Vec3(cos(a) * r, 0.20 - r * 0.10, sin(a) * r)) * .rotY(a) * .rotX(0.2)) }
        b.occlude(0.45, strength: 0.6)
        for i in 0..<b.mark { b.mesh.vertices[i].position.y += 0.95 }
        return b
    }
}
