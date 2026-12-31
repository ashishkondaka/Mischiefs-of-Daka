import Foundation
import simd

/// What a ray learns about the triangle it meets: colour, glow, normal and material, or where on a window it is. Mirrored in Rays.msl.
nonisolated struct RayPrimitive {
    var a: UInt32 = 0, b: UInt32 = 0, c: UInt32 = 0, d: UInt32 = 0

    private static func fold(_ n: Vec3) -> UInt32 {
        let s = max(abs(n.x) + abs(n.y) + abs(n.z), 1e-6); var x = n.x / s, y = n.y / s
        if n.z < 0 { (x, y) = ((1 - abs(y)) * (x >= 0 ? 1 : -1), (1 - abs(x)) * (y >= 0 ? 1 : -1)) }
        func byte(_ v: Float) -> UInt32 { UInt32(clamp((v * 0.5 + 0.5) * 255, 0, 255).rounded()) }
        return byte(x) | byte(y) << 8
    }
    private static func half(_ x: Float, _ y: Float) -> UInt32 { UInt32(Float16(x).bitPattern) | UInt32(Float16(y).bitPattern) << 16 }

    init(_ v: (GPUVertex, GPUVertex, GPUVertex)) {
        func place(_ q: GPUVertex) -> Vec3 { Vec3(q.x, q.y, q.z) }
        func normal(_ q: GPUVertex) -> Vec3 { Vec3(Float(q.nx), Float(q.ny), Float(q.nz)) }
        let kind = UInt32(v.0.kind) / 1000; var n = simd_cross(place(v.1) - place(v.0), place(v.2) - place(v.0)).unit; if n == .zero { n = normal(v.0) }
        d = Self.fold(n) | kind << 16
        if kind == UInt32(Surface.pane.rawValue) {
            a = Self.half(Float(v.0.glow), Float(v.0.sway)); b = Self.half(Float(v.1.glow), Float(v.1.sway)); c = Self.half(Float(v.2.glow), Float(v.2.sway))
            let style = clamp(Float(bitPattern: v.0.color), 0, 3.99), whole = style.rounded(.down); d |= (UInt32(whole) << 6 | UInt32((style - whole) * 63)) << 24; return
        }
        let mix = (v.0.unpacked.color + v.1.unpacked.color + v.2.unpacked.color) / 3; var flat = Vertex(position: .zero, normal: .zero, color: mix); flat.position.w = Float(kind)
        a = GPUVertex(flat).color; b = Self.half(mix.w, 0)
    }
}

/// The plain shapes that rays meet, one per mesh and stretch of ground: a simple level of detail, opaque triangles only.
/// They wait in a file without a name that is mapped into memory, so they cost almost nothing until they are needed.
nonisolated struct RayShapes: Sendable {
    struct Shape: Sendable { var vertices, indices, primitives, points, triangles: Int; var wide: Bool }        // byte offsets, then counts
    private(set) var shapes: [Shape] = [], data = Data(), ofHead: [Int: Int] = [:]

    init() {}
    init(_ meshes: [(head: Int, mesh: PackedMesh)]) {
        let blocks = Cores.map(meshes.count, Block()) { Block(meshes[$0].mesh) }; var end = 0
        for (m, b) in zip(meshes, blocks) where b.triangles > 0 { ofHead[m.head] = shapes.count; shapes.append(b.shape(at: end)); end += b.bytes.count }
        guard end > 0 else { return }
        // Straight into the file, block by block. Without room on the disk they stay in memory.
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("shapes-\(UUID().uuidString)"), solid = blocks.filter { $0.triangles > 0 }
        if FileManager.default.createFile(atPath: path.path, contents: nil), let file = try? FileHandle(forWritingTo: path), (try? solid.forEach { try file.write(contentsOf: $0.bytes) }) != nil,
           (try? file.close()) != nil, let mapped = try? Data(contentsOf: path, options: .alwaysMapped), mapped.count == end { data = mapped } else { data = solid.reduce(into: Data(capacity: end)) { $0.append($1.bytes) } }
        try? FileManager.default.removeItem(at: path)
    }

    private struct Block: Sendable {
        var bytes = Data(), points = 0, triangles = 0, first = 0, second = 0, wide = false
        init() {}
        init(_ m: PackedMesh) {
            var ids = [UInt32](repeating: .max, count: m.vertices.count), place: [Float] = [], corners: [UInt32] = [], about: [RayPrimitive] = []
            for t in stride(from: 0, to: m.solid - 2, by: 3) {
                let i = (Int(m.indices[t]), Int(m.indices[t + 1]), Int(m.indices[t + 2]))
                for k in [i.0, i.1, i.2] { if ids[k] == .max { ids[k] = UInt32(place.count / 3); place += [m.vertices[k].x, m.vertices[k].y, m.vertices[k].z] }; corners.append(ids[k]) }
                about.append(RayPrimitive((m.vertices[i.0], m.vertices[i.1], m.vertices[i.2])))
            }
            points = place.count / 3; triangles = about.count; wide = points > 65_535
            func pad() { bytes.append(contentsOf: [UInt8](repeating: 0, count: (16 - bytes.count % 16) % 16)) }
            place.withUnsafeBytes { bytes.append(contentsOf: $0) }; pad(); first = bytes.count
            if wide { corners.withUnsafeBytes { bytes.append(contentsOf: $0) } } else { corners.map(UInt16.init).withUnsafeBytes { bytes.append(contentsOf: $0) } }; pad(); second = bytes.count
            about.withUnsafeBytes { bytes.append(contentsOf: $0) }
        }
        func shape(at base: Int) -> Shape { Shape(vertices: base, indices: base + first, primitives: base + second, points: points, triangles: triangles, wide: wide) }
    }
}
