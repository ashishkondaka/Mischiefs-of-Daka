import Foundation
import Metal
import simd

/// One character mesh on the GPU. Buffers are never written again, so frames in flight may keep using them after a change of outfit.
struct SkinnedModel {
    let vertices, indices, skin: MTLBuffer
    let morphs: MTLBuffer?
    let indexCount: Int, joints: Int
    let hasGlow, twoSided: Bool
    let spheres: [BoundingSphere]             // what each joint carries, in the bind pose

    init?(device: MTLDevice, _ m: SkinnedMesh) {
        let v = m.mesh.vertices, n = v.count; guard n > 0, m.skin.count == n else { return nil }
        var index: [UInt32] = []; index.reserveCapacity(m.mesh.indices.count); var t = 0
        while t + 2 < m.mesh.indices.count {
            let a = m.mesh.indices[t], b = m.mesh.indices[t + 1], c = m.mesh.indices[t + 2]; t += 3; guard max(a, b, c) < n else { continue }
            let va = v[Int(a)], vb = v[Int(b)], vc = v[Int(c)], face = simd_cross(vb.position.xyz - va.position.xyz, vc.position.xyz - va.position.xyz)
            index += simd_dot(face, va.normal.xyz + vb.normal.xyz + vc.normal.xyz) < 0 ? [a, c, b] : [a, b, c]
        }
        guard !index.isEmpty else { return nil }
        // 16 bytes per vertex: four joints, then four weights in 1 / 65535.
        var packed = [SIMD8<UInt16>](repeating: .zero, count: n), lo: [Vec3] = [], hi: [Vec3] = [], reach = v.map { ($0.position.xyz, $0.position.xyz) }
        let faced = m.moves.count == FaceMove.count && m.moves.allSatisfy { $0.count == n }
        if faced { for move in m.moves { for (i, d) in move.enumerated() where d != .zero { let p = v[i].position.xyz + d; reach[i] = (simd_min(reach[i].0, p), simd_max(reach[i].1, p)) } } }
        for (i, s) in m.skin.enumerated() {
            let w = simd_max(s.weights, .zero), total = w.sum(), share = total > 0 ? w / total : Vec4(1, 0, 0, 0); var out = SIMD8<UInt16>.zero
            out[0] = UInt16(s.joints.x) | UInt16(s.joints.y) << 8; out[1] = UInt16(s.joints.z) | UInt16(s.joints.w) << 8
            for k in 0..<4 {
                out[4 + k] = UInt16((share[k] * 65535).rounded()); let j = Int(s.joints[k]); guard out[4 + k] > 0 else { continue }
                while lo.count <= j { lo.append(Vec3(repeating: .infinity)); hi.append(Vec3(repeating: -.infinity)) }
                lo[j] = simd_min(lo[j], reach[i].0); hi[j] = simd_max(hi[j], reach[i].1)
            }
            packed[i] = out
        }
        func buffer<T>(_ a: [T], _ label: String) -> MTLBuffer? { let b = a.withUnsafeBytes { r in r.baseAddress.flatMap { device.makeBuffer(bytes: $0, length: r.count, options: .storageModeShared) } }; b?.label = label; return b }
        guard let vb = buffer(v, "character vertices"), let ib = buffer(index, "character indices"), let sb = buffer(packed, "character skin") else { return nil }
        vertices = vb; indices = ib; skin = sb; indexCount = index.count; joints = lo.count
        morphs = faced ? buffer(Self.packMoves(v, index, m.moves), "character faces") : nil
        spheres = zip(lo, hi).map { $0.x > $1.x ? BoundingSphere(center: .zero, radius: -1) : BoundingSphere(center: ($0 + $1) * 0.5, radius: simd_distance($0, $1) * 0.5) }
        hasGlow = v.contains { $0.color.w > 0 || Int($0.position.w) == Surface.glow.rawValue }
        var data = MeshData(); data.vertices = v; data.indices = index; twoSided = MeshFacts.isOpen(data)
    }

    /// Offsets and how the normal turns with them. Corners at the same place with the same normal are averaged together, so seams stay invisible.
    private static func packMoves(_ v: [Vertex], _ index: [UInt32], _ moves: [[Vec3]]) -> [Float16] {
        struct Corner: Hashable { var p, n: SIMD3<Int32> }
        func key(_ x: Vec3, _ s: Float) -> SIMD3<Int32> { let q = simd_clamp(x * s, Vec3(repeating: -1e9), Vec3(repeating: 1e9)).rounded(.toNearestOrEven); return SIMD3(Int32(q.x), Int32(q.y), Int32(q.z)) }
        var ids: [Corner: Int] = [:]; let corner = v.map { x -> Int in let k = Corner(p: key(x.position.xyz, 5000), n: key(x.normal.xyz, 8)); if let i = ids[k] { return i }; ids[k] = ids.count; return ids.count - 1 }, place = v.map(\.position.xyz)
        func normals(_ p: [Vec3]) -> [Vec3] {
            var sum = [Vec3](repeating: .zero, count: ids.count), t = 0
            while t < index.count {
                let i = (Int(index[t]), Int(index[t + 1]), Int(index[t + 2])), n = simd_cross(p[i.1] - p[i.0], p[i.2] - p[i.0]); sum[corner[i.0]] += n; sum[corner[i.1]] += n; sum[corner[i.2]] += n; t += 3
            }
            return sum.map(\.unit)
        }
        let rest = normals(place), count = moves.count; var out = [Float16](repeating: 0, count: v.count * count * 6)
        for (k, move) in moves.enumerated() {
            let bent = normals(zip(place, move).map { $0 + $1 })
            for i in v.indices {
                let d = move[i], n = bent[corner[i]] - rest[corner[i]]; guard d != .zero || simd_length_squared(n) > 1e-5 else { continue }
                let at = (i * count * 2 + k) * 3, to = at + count * 3; for x in 0..<3 { out[at + x] = Float16(d[x]); out[to + x] = Float16(n[x]) }
            }
        }
        return out
    }
}

struct GPUBone { var r0, r1, r2, p0, p1, p2: Vec4 }
struct GPUCharacter { var tint, params: Vec4, expression, previous: FaceExpression, bones: SIMD4<UInt32> }

/// The characters of one frame: remembers last frame's bones, culls, and batches by mesh for the picture and both shadow cascades.
struct SkinnedScene {
    struct Run { var mesh: SkinnedMeshID, first: Int, count: Int, dithered: Bool }
    var models: [SkinnedMeshID: SkinnedModel] = [:]
    private(set) var main: [Run] = [], near: [Run] = [], far: [Run] = []
    private(set) var characterOffset = 0, boneOffset = 0
    private struct Key: Hashable { var key: UInt64, mesh: SkinnedMeshID }
    private struct Memory { var bones: [simd_float4x4], expression: FaceExpression }
    private var previous: [Key: Memory] = [:], current: [Key: Memory] = [:]
    private var entries: [(order: Int, view: Int, character: GPUCharacter)] = []

    mutating func forget() { previous.removeAll(); current.removeAll() }

    static func bytesNeeded(_ scene: FrameScene) -> Int {
        let bones = scene.skinned.reduce(0) { $0 + $1.bones.count }
        return FrameArena.padded(bones * MemoryLayout<GPUBone>.stride) + FrameArena.padded(scene.skinned.count * 3 * MemoryLayout<GPUCharacter>.stride)
    }

    mutating func build(_ scene: FrameScene, frustum: ViewFrustum, near nearLight: simd_float4x4?, far farLight: simd_float4x4?, reset: Bool, arena: FrameArena) {
        main.removeAll(keepingCapacity: true); near.removeAll(keepingCapacity: true); far.removeAll(keepingCapacity: true); entries.removeAll(keepingCapacity: true)
        swap(&previous, &current); current.removeAll(keepingCapacity: true); if reset { previous.removeAll() }
        guard !scene.skinned.isEmpty else { return }
        let bones = arena.allocate(GPUBone.self, count: scene.skinned.reduce(0) { $0 + $1.bones.count }), out = arena.allocate(GPUCharacter.self, count: scene.skinned.count * 3)
        boneOffset = bones.offset; characterOffset = out.offset; var used = 0
        for s in scene.skinned {
            guard let m = models[s.mesh], s.bones.count >= m.joints, s.tint.w > 0.01, s.bones.allSatisfy({ $0.columns.3.x.isFinite && $0.columns.0.x.isFinite }) else { continue }
            let key = Key(key: s.key, mesh: s.mesh), old = s.key == 0 ? nil : previous[key], before = old.flatMap { $0.bones.count == s.bones.count ? $0.bones : nil } ?? s.bones
            let face = s.expression.clamped
            if s.key != 0 { current[key] = Memory(bones: s.bones, expression: face) }
            var lo = Vec3(repeating: .infinity), hi = -lo
            for (j, b) in m.spheres.enumerated() where b.radius >= 0 { let w = b.transformed(by: s.bones[j]); lo = simd_min(lo, w.center - w.radius); hi = simd_max(hi, w.center + w.radius) }
            let body = BoundingSphere(center: (lo + hi) * 0.5, radius: simd_distance(lo, hi) * 0.5)
            func casts(_ light: simd_float4x4?) -> Bool { guard let light, s.tint.w > 0.5 else { return false }; let p = light.point(body.center), e = 1 + body.radius * simd_length(light.transpose.columns.0.xyz); return abs(p.x) < e && abs(p.y) < e }
            let views = [frustum.contains(body), casts(nearLight), casts(farLight)]; guard views.contains(true) else { continue }
            for (j, b) in s.bones.enumerated() { let r = b.transpose, p = before[j].transpose; bones.pointer[used + j] = GPUBone(r0: r.columns.0, r1: r.columns.1, r2: r.columns.2, p0: p.columns.0, p1: p.columns.1, p2: p.columns.2) }
            let c = GPUCharacter(tint: s.tint, params: Vec4(clamp(s.flash, 0, 1), max(s.glow, 0), GPUInstance.moving + (m.hasGlow ? GPUInstance.hasGlow : 0), 0), expression: face, previous: old?.expression ?? face,
                                 bones: SIMD4(UInt32(used), m.morphs == nil ? 0 : 1, 0, 0))
            used += s.bones.count
            for (v, seen) in views.enumerated() where seen {
                // The wide cascade's texels are far too coarse for his buttons and lashes: there he always casts the shadow of his plainest body.
                let plain = v == 2 && models[.heroFar] != nil, body = plain && (s.mesh == .hero || s.mesh == .heroMid) ? .heroFar : s.mesh
                if plain, s.mesh == .heroFace || s.mesh == .heroFaceMid { continue }
                entries.append((body.rawValue * 2 + (v == 0 && s.tint.w < 0.995 ? 1 : 0), v, c))
            }
        }
        entries.sort { ($0.view, $0.order) < ($1.view, $1.order) }
        for (i, e) in entries.enumerated() {
            out.pointer[i] = e.character; let path: WritableKeyPath<Self, [Run]> = e.view == 0 ? \.main : (e.view == 1 ? \.near : \.far)
            let mesh = SkinnedMeshID.allCases[e.order / 2], dithered = e.order & 1 == 1
            if let l = self[keyPath: path].last, l.mesh == mesh, l.dithered == dithered { self[keyPath: path][self[keyPath: path].count - 1].count += 1 } else { self[keyPath: path].append(Run(mesh: mesh, first: i, count: 1, dithered: dithered)) }
        }
    }
}
