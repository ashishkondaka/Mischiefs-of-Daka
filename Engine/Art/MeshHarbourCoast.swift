import Foundation
import simd

/// Wind-cut rock of the storm coast, and simple collision shapes for every part of the harbour kit.
nonisolated extension MeshLibrary {
    private typealias T = simd_float4x4

    /// Layered rock: hard bands stand proud, soft ones are blown out; `d` is the plain shape.
    private static func windCut(_ p: Vec3, _ d: Float, depth: Float) -> Float {
        let y = p.y + 0.35 * Noise.fbm(p * 0.16, octaves: 2) + p.x * 0.06, band = y / 0.95, f = band - floor(band)
        let hard = Noise.hash(Int32(floor(band)), 5, 91), next = Noise.hash(Int32(floor(band)) + 1, 5, 91), step = lerp(hard, next, smoothstep01((f - 0.84) / 0.16))
        let gouge = Noise.fbm(Vec3(p.x * 0.42, p.y * 1.0, p.z * 0.42) + 7, octaves: 3)
        let q = Vec3(p.x * 0.55 + 0.2 * p.y, p.y * 0.10, p.z * 0.55), crack = max(0.16 - abs(Noise.fbm(q + 31, octaves: 2)), 0) / 0.16     // upright joints split the bands into blocks
        let block = Noise.hash(Int32(floor(p.x * 0.62 + 0.35 * band)), Int32(floor(band)), Int32(floor(p.z * 0.62 - 0.2 * band)))
        return d + depth * (1.05 * step - 0.50) + depth * 0.55 * gouge + depth * 0.34 * crack * crack + depth * 0.30 * (block - 0.5)
    }
    private static func paintRock(_ b: inout MeshBuilder, top: Float) {
        for i in b.mesh.vertices.indices {
            let v = b.mesh.vertices[i], p = v.position.xyz, y = p.y + 0.35 * Noise.fbm(p * 0.16, octaves: 2) + p.x * 0.06, h = Noise.hash(Int32(floor(y / 0.95)), 5, 91), n = Noise.fbm(p * 0.7, octaves: 2)
            var c = lerp(MeshBuilder.linear(Tar.rockPale), MeshBuilder.linear(Tar.rockDark), clamp(h * 0.8 + n * 0.5, 0, 1))
            c = lerp(c, MeshBuilder.linear(Tar.ochre * 0.75), 0.25 * smoothstep01((Noise.hash(Int32(floor(y / 0.95)), 8, 3) - 0.6) * 5))
            c = lerp(c, MeshBuilder.linear(Tar.lichen), smoothstep01((v.normal.y - 0.72) / 0.2) * clamp(0.55 + n * 1.6, 0, 0.85) * smoothstep01((p.y - top + 3) / 3))
            c = lerp(c, MeshBuilder.linear(Tar.lime), 0.35 * smoothstep01((Noise.fbm(Vec3(p.x * 1.6, p.y * 0.25, p.z * 1.6), octaves: 2) - 0.16) * 6) * smoothstep01((0.5 - abs(v.normal.y)) * 3))
            b.mesh.vertices[i].color = Vec4(c, 0)
        }
    }
    /// 10 m of cliff, flat on top, closed behind.
    static func galeCliff(cell: Float = 0.36) -> MeshBuilder {
        var b = MeshBuilder()
        b.blob(Vec3(-6.2, -1.8, -3.9), Vec3(6.2, 9.0, 3.6), cell: cell, .init(Tar.rock, .stone)) { p in
            let lean = p + Vec3(0, 0, 0.10 * (p.y - 4)), d = Sdf.box(lean, Vec3(0, 3.1, 0.1), Vec3(4.9 - 0.10 * abs(p.y - 5), 6.4, 2.5 - 0.6 * smoothstep01(abs(p.x) / 5)), round: 1.0)
            return max(windCut(p, d, depth: 0.95), max(p.y - 8 - 0.05 * Noise.fbm(p, octaves: 2), -1.4 - p.y))
        }
        paintRock(&b, top: 8); b.occlude(1.1, strength: 0.6, shade: Vec3(0.40, 0.38, 0.46)); return b
    }
    /// Stack standing off the coast: waist cut thin, flat top about 4 m across at y 12.
    static func galeStack(cell: Float = 0.36) -> MeshBuilder {
        var b = MeshBuilder()
        b.blob(Vec3(-4.4, -1.8, -4.2), Vec3(4.4, 12.6, 4.2), cell: cell, .init(Tar.rock, .stone)) { p in
            let u = clamp(p.y / 12, 0, 1), r = 3.0 - 2.9 * sin(u * .pi * 0.86) * 0.52 + 0.35 * smoothstep01((u - 0.62) / 0.2), q = Vec2(p.x - 0.5 * sin(u * 3), (p.z - 0.3 * u) * 1.12), a = atan2(q.y, q.x)
            return max(windCut(p, (simd_length(q) - r * (1 + 0.10 * cos(a * 3 + 0.6))) * 0.9, depth: 0.75), max(p.y - 12, -1.4 - p.y))
        }
        paintRock(&b, top: 12); b.occlude(1.1, strength: 0.6, shade: Vec3(0.40, 0.38, 0.46)); return b
    }
    /// Wedge of rock to stand on, 5 x 4 m, top at y 0; the back is meant to sit in a cliff.
    static func galeLedge(cell: Float = 0.26) -> MeshBuilder {
        var b = MeshBuilder()
        b.blob(Vec3(-3.3, -3.4, -2.8), Vec3(3.3, 0.6, 2.8), cell: cell, .init(Tar.rock, .stone)) { p in
            let k = clamp(-p.y / 3, 0, 1), d = Sdf.box(p, Vec3(0, -1.0, 0.9 * k), Vec3(2.55 - 1.2 * k, 1.9, 2.05 - 0.95 * k), round: 0.6)
            return max(windCut(p, d, depth: 0.42), p.y)
        }
        paintRock(&b, top: 0); b.occlude(0.8, strength: 0.55, shade: Vec3(0.40, 0.38, 0.46)); return b
    }
    /// Wind-cut arch, 8.5 m wide; the way through runs along Z, 3.6 m wide and 4 m high.
    static func galeArch(cell: Float = 0.33) -> MeshBuilder {
        var b = MeshBuilder()
        b.blob(Vec3(-5.4, -1.6, -2.4), Vec3(5.4, 7.9, 2.4), cell: cell, .init(Tar.rock, .stone)) { p in
            let d = Sdf.box(p, Vec3(0.25, 1.9, 0), Vec3(4.0 + 0.6 * smoothstep01((3 - p.y) / 4), 5.0 - 0.05 * p.x * p.x, 1.6), round: 1.1)
            let hole = Sdf.box(p, Vec3(-0.15, 1.2, 0), Vec3(2.25, 3.35, 4), round: 1.9)
            return max(Sdf.cut(windCut(p, d, depth: 0.62), hole + 0.12 * Noise.fbm(p * 0.8, octaves: 2), 0.5), -1.2 - p.y)
        }
        paintRock(&b, top: 6.8); b.occlude(1.0, strength: 0.6, shade: Vec3(0.40, 0.38, 0.46)); return b
    }
    static func galeRock(cell: Float = 0.17) -> MeshBuilder {
        var b = MeshBuilder(); let s = Sdf.Boulder(Vec3(1.25, 0.95, 1.05), faces: 13, seed: 44)
        b.blob(Vec3(-1.6, -0.6, -1.4), Vec3(1.6, 1.6, 1.4), cell: cell, .init(Tar.rock, .stone)) { p in max(windCut(p, s(p - Vec3(0, 0.45, 0)), depth: 0.20), -0.4 - p.y) }
        paintRock(&b, top: 1.3); b.occlude(0.5, strength: 0.5, shade: Vec3(0.40, 0.38, 0.46), ground: 0.3); return b
    }

    // MARK: Collision

    /// Simple collision shape of a harbour part in the part's own space; nil where the hero walks through (birds, ropes, streamers).
    /// Use with `addCollider`, moved by the same matrix as the prop.
    static func harbourSolid(_ id: MeshID) -> MeshData? {
        var b = MeshBuilder(); let p = Paint(.zero, .wood)
        func block(_ lo: Vec3, _ hi: Vec3) { b.box(hi - lo, bevel: 0, p, .translation((lo + hi) * 0.5)) }
        func floor(_ x: Float, _ z: Float, _ y: Float = 0, _ thick: Float = 0.4, at c: Vec2 = .zero) { block(Vec3(c.x - x / 2, y - thick, c.y - z / 2), Vec3(c.x + x / 2, y, c.y + z / 2)) }
        func post(_ x: Float, _ z: Float, _ y: Float, _ r: Float = 0.2) { block(Vec3(x - r, -0.5, z - r), Vec3(x + r, y, z + r)) }
        /// Hull sides, hold and deck of a wreck third; `open` leaves out wall pieces (side, z).
        func hold(_ lo: Float, _ hi: Float, _ shift: Float, open: (Float, Float) -> Bool, deck: (Float, Float) -> [(Float, Float)]) {
            let n = Int(((hi - lo) * 9 / 0.75).rounded()), s = (hi - lo) * 9 / Float(n)
            for i in 0..<n {
                let z = -hi * 9 + (Float(i) + 0.5) * s, u = -z / 9, f = wreckWidth(u, 0), w = wreckWidth(u, wreckDeckTop - 0.1), a = Vec3(wreckWidth(u, 0.2), 0, 0).x, c = wreckForm.skin(u, 1)
                if f > 0.2 { block(Vec3(-f, -0.6, z + shift - s / 2), Vec3(f, wreckHold, z + shift + s / 2)) }
                for (x0, x1) in deck(z + shift, w) where x1 > x0 { block(Vec3(x0, wreckDeckTop - 0.3, z + shift - s / 2), Vec3(x1, wreckDeckTop, z + shift + s / 2)) }
                for g in [Float(-1), 1] where !open(g, z + shift) {
                    let mid = Vec3((a + c.x) / 2 * g, 1.3, z + shift), tilt = atan2(c.x - a, c.y - 1.2)
                    b.box(Vec3(0.3, c.y + 0.4, s * 1.25), bevel: 0, p, .translation(mid) * .rotZ(-tilt * g))
                }
            }
        }
        switch id {
        case .greatShip: floor(3.2, 11, -7.19, 0.5, at: Vec2(0, 0.4)); block(Vec3(-1.4, -7.2, 2.1), Vec3(1.4, -4.2, 5.1)); for x in [Float(-1.75), 1.75] { block(Vec3(x - 0.15, -7.6, -4.4), Vec3(x + 0.15, -6.75, 5.2)) }
        case .bagFerry: floor(3.4, 9, 0, 0.8); for z in [Float(-3.1), 0, 3.1] { for x in [Float(-1.62), 1.62] { post(x, z, 3.4, 0.12) } }
        case .skiff: block(Vec3(-0.75, 0, -2.2), Vec3(0.75, 0.64, 2.2))
        case .sailLoft: block(Vec3(-2.6, -2, -2.3), Vec3(2.6, 6.2, 2.3)); block(Vec3(-1.9, 6.2, -2.4), Vec3(1.9, 8.2, 2.4))
        case .chandlery: block(Vec3(-2.75, -0.5, -1.9), Vec3(2.75, 2.7, 1.9)); block(Vec3(-2.9, 2.6, -1.5), Vec3(2.9, 4.1, 1.5)); block(Vec3(-2.5, 0, -2.95), Vec3(0.3, 0.97, -2.05))
        case .harbourHouse, .lodgingHouse:
            let w: Float = id == .harbourHouse ? 2.3 : 1.95, d: Float = id == .harbourHouse ? 2.5 : 2.05, h: Float = id == .harbourHouse ? 2.45 : 7.0, r: Float = id == .harbourHouse ? 2.5 : 1.75
            block(Vec3(-w, -0.5, -d), Vec3(w, h, d)); for s in [Float(-1), 1] { let half = w + 0.35, l = sqrt(half * half + r * r); b.box(Vec3(l, 0.3, d * 2 + 0.7), bevel: 0, p, .translation(Vec3(s * half / 2, h + r / 2 - 0.1, 0)) * .rotZ(-s * atan2(r, half))) }
            if id == .lodgingHouse { b.box(Vec3(0.9, 0.3, 3.85), bevel: 0, p, .translation(Vec3(2.42, 1.16, -1.05)) * .rotX(-atan2(2.5, 2.9))); floor(0.98, 1.4, 2.55, 0.3, at: Vec2(2.42, 1.0)) }
        case .canvasHouse: b.cylinder(bottom: 2.15, top: 2.15, height: 2.5, segments: 12, p, .translation(Vec3(0, -0.5, 0))); b.lathe([Vec2(2.6, 2.0), Vec2(2.35, 2.9), Vec2(1.4, 3.9), Vec2(0, 4.3)], segments: 12, p)
        case .harbourLight: b.cylinder(bottom: 3.0, top: 2.45, height: 4.65, segments: 14, p, .translation(Vec3(0, -0.5, 0))); b.cylinder(bottom: 2.2, top: 1.35, height: 8.6, segments: 12, p, .translation(Vec3(0, 4.1, 0))); b.cylinder(bottom: 2.2, top: 2.2, height: 0.25, segments: 14, p, .translation(Vec3(0, 12.61, 0))); b.cylinder(bottom: 1.2, top: 1.2, height: 3, segments: 12, p, .translation(Vec3(0, 12.8, 0))); block(Vec3(2.3, -0.5, -0.8), Vec3(4.5, 2.2, 2.0))
        case .harbourCrane: block(Vec3(-1.5, -0.4, -1.5), Vec3(1.5, 3, 1.5)); block(Vec3(-0.95, 3, -0.95), Vec3(0.95, 6.56, 0.95)); block(Vec3(1.3, 0.8, -1.6), Vec3(2.25, 4.1, 1.6))
        case .mooringMast: post(0, 0, 9.3, 0.42); b.cylinder(bottom: 1.0, top: 1.0, height: 0.7, segments: 10, p, .translation(Vec3(0, 9.5, 0)))
        case .pierDeck: floor(4, 6)
        case .pierNarrow: floor(2, 5)
        case .pierHead: floor(8, 6.6, at: Vec2(0, 0.7)); floor(5.4, 1.5, at: Vec2(0, -3.25)); for x in [Float(-3.72), 3.72] { post(x, -2.0, 0.95); post(x, 3.2, 0.95) }; for x in [Float(-2.2), 2.2] { post(x, -3.72, 0.95) }
        case .pierSteps: b.box(Vec3(2.3, 0.3, 4.05), bevel: 0, p, .translation(Vec3(0, 0.90, 1.88)) * .rotX(-atan2(2, 3.6)))
        case .pierRail: block(Vec3(-2.03, -0.3, -0.1), Vec3(2.03, 1.0, 0.1))
        case .gangplank: floor(1.2, 5, 0, 0.2)
        case .ropeBridge: floor(1.7, 8, 0, 0.3); for x in [Float(-1.0), 1.0] { block(Vec3(x - 0.06, 0, -4), Vec3(x + 0.06, 1.05, 4)) }
        case .harbourWinch: block(Vec3(-0.85, 0, -0.6), Vec3(0.85, 1.35, 0.6))
        case .harbourCrate: block(Vec3(-0.6, 0, -0.6), Vec3(0.6, 1.0, 0.6))
        case .harbourBarrel: b.cylinder(bottom: 0.38, top: 0.38, height: 0.95, segments: 8, p)
        case .ropeCoil: b.cylinder(bottom: 0.5, top: 0.5, height: 0.48, segments: 8, p)
        case .cargoPile: block(Vec3(-1.1, 0, -0.35), Vec3(1.05, 1.0, 0.95)); block(Vec3(-0.8, 1, -0.15), Vec3(0, 1.77, 0.65)); block(Vec3(-0.3, 0, -1.2), Vec3(1.1, 0.85, -0.3))
        case .sailRolls: block(Vec3(-0.72, 0, -1.4), Vec3(0.72, 1.0, 1.4))
        case .netRack: block(Vec3(-1.8, 0, -0.35), Vec3(1.8, 2.05, 0.35))
        case .wickerPots: block(Vec3(-0.9, 0, -0.4), Vec3(0.8, 0.75, 0.5))
        case .fogBell: for x in [Float(-0.68), 0.68] { post(x, 0, 2.4, 0.14) }; block(Vec3(-0.95, 2.35, -0.6), Vec3(0.95, 2.7, 0.6))
        case .dockLamp, .windsock, .laneStreamer: post(0, 0, 3, 0.13)
        case .ternPosts: post(0, 0, 1.5); post(0.42, 0.18, 1.05)
        case .wreckMiddle: hold(-0.36, 0.36, 0, open: { s, z in s > 0 && abs(z) < 1.2 }, deck: { z, w in z > -1.5 && z < 0.9 ? [(-w, Float(-0.7))] : [(-w, w)] }); block(Vec3(-0.05, 0, -0.4), Vec3(1.15, wreckHold + 1.0, 0.8))
        case .wreckStern: hold(-1, -0.32, -6, open: { _, _ in false }, deck: { _, w in [(-w, w)] }); block(Vec3(-1.55, wreckDeckTop, -1.6), Vec3(1.55, wreckDeckTop + 1.9, 1.2)); floor(3.5, 3.2, wreckDeckTop + 2.06, 0.3, at: Vec2(0, -0.2)); block(Vec3(0.15, 0, -2.25), Vec3(1.45, wreckHold + 1.0, -0.95))
        case .wreckBow: hold(0.32, 1, 6, open: { _, _ in false }, deck: { z, w in z > 0.2 && z < 1.6 ? [(-w, Float(-0.55)), (Float(0.75), w)] : [(-w, w)] })
        case .wreckRibs: floor(3.9, 7, 0.06); for i in 0..<8 { let u = -0.385 + 0.11 * Float(i), c = wreckForm.skin(u, 0.95), a = wreckWidth(u, 0.1); for g in [Float(-1), 1] { b.box(Vec3(0.28, 3.2, 0.28), bevel: 0, p, .translation(Vec3((a + c.x) / 2 * g, 1.4, -u * 9)) * .rotZ(-g * atan2(c.x - a, 3))) } }
        case .wreckCanopy: for g in [Float(-1), 1] { block(Vec3(g * 3.75 - 0.3, -0.3, -3.6), Vec3(g * 3.75 + 0.3, 1.6, 3.6)) }
        case .wreckRaft: floor(3.3, 3.4)
        case .wreckMast: b.box(Vec3(8.6, 0.62, 0.42), bevel: 0, p, .translation(Vec3(0, 0.33, 0)) * .rotZ(-0.04))
        case .wreckScrew: block(Vec3(-0.5, 0, -0.5), Vec3(0.5, 1.6, 0.9))
        case .galeCliff: return galeCliff(cell: 0.95).mesh
        case .galeStack: return galeStack(cell: 0.95).mesh
        case .galeLedge: return galeLedge(cell: 0.6).mesh
        case .galeArch: return galeArch(cell: 0.75).mesh
        case .galeRock: return galeRock(cell: 0.42).mesh
        default: return nil
        }
        return b.mesh
    }
}
