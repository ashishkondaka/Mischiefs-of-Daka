import Foundation
import Metal
import simd

nonisolated extension GPUVertex {
    /// Back to full precision, to move a vertex that is packed already.
    var unpacked: Vertex {
        let pane = Int(kind) / 1000 == Surface.pane.rawValue, k = exp2(Float(color >> 27) - 24)
        let c = pane ? Vec4(Float(glow), Float(sway), Float(bitPattern: color), 0) : Vec4(Float(color & 511) * k, Float(color >> 9 & 511) * k, Float(color >> 18 & 511) * k, Float(glow))
        return Vertex(position: Vec4(x, y, z, Float(kind) / 1000), normal: Vec4(Float(nx), Float(ny), Float(nz), pane ? 0 : Float(sway)), color: c)
    }
}

/// One mesh as the GPU wants it. The triangles of water, wet streets and holograms come after the solid ones, because they draw in their own blended step.
nonisolated struct PackedMesh: Sendable {
    var vertices: [GPUVertex] = [], indices: [UInt32] = [], solid = 0        // the first `solid` indices are opaque
    var bytes: Int { vertices.count * MemoryLayout<GPUVertex>.stride + indices.count * 2 }
    static let blended: Set<Int> = [Surface.water.rawValue, Surface.wet.rawValue, Surface.holo.rawValue]

    init(_ m: MeshData) {
        vertices = m.vertices.map(GPUVertex.init); indices.reserveCapacity(m.indices.count); var late: [UInt32] = []; let count = m.vertices.count; var t = 0
        while t + 2 < m.indices.count {
            let a = Int(m.indices[t]), b = Int(m.indices[t + 1]), c = Int(m.indices[t + 2]); t += 3
            guard a < count, b < count, c < count else { continue }                      // triangles with bad indices are dropped rather than drawn
            // Winding follows the shading normals, so a mesh modelled inside out still culls and lights correctly.
            let pa = m.vertices[a].position.xyz, face = simd_cross(m.vertices[b].position.xyz - pa, m.vertices[c].position.xyz - pa)
            let flipped = simd_dot(face, m.vertices[a].normal.xyz + m.vertices[b].normal.xyz + m.vertices[c].normal.xyz) < 0, corners = [UInt32(a), UInt32(flipped ? c : b), UInt32(flipped ? b : c)]
            if Self.blended.contains(Int(m.vertices[a].position.w)) { late += corners } else { indices += corners }
        }
        solid = indices.count; indices += late
    }
}

/// What the renderer wants to know about a whole mesh, whatever its level of detail.
nonisolated struct MeshFacts: Sendable {
    var open = false, glows = false, leafy = false, cloud = false, glazed = false
    init() {}
    init(_ m: MeshData) {
        open = Self.isOpen(m); glows = m.vertices.contains { $0.color.w > 0 || Int($0.position.w) == Surface.glow.rawValue }; cloud = m.vertices.allSatisfy { Int($0.position.w) == Surface.cloud.rawValue }; glazed = m.vertices.contains { Int($0.position.w) == Surface.pane.rawValue }
        leafy = m.vertices.reduce(0) { $0 + (Int($1.position.w) == Surface.foliage.rawValue ? 1 : 0) } * 4 > m.vertices.count
    }
    /// True when some edge belongs to only one triangle: leaves, cloth and uncapped tubes must be visible from behind.
    static func isOpen(_ m: MeshData) -> Bool {
        var points = NumberTable(room: m.vertices.count), edges = NumberTable(room: m.indices.count)
        let welded = m.vertices.map { v -> UInt64 in
            let q = simd_clamp(v.position.xyz * 1000, Vec3(repeating: -1e6), Vec3(repeating: 1e6)).rounded(.toNearestOrEven)      // millimetres, 21 bits each
            func bits(_ x: Float) -> UInt64 { UInt64(Int64(x) + (1 << 20)) }
            return UInt64(points.slot(bits(q.x) << 42 | bits(q.y) << 21 | bits(q.z)))
        }
        for t in stride(from: 0, to: m.indices.count - 2, by: 3) {
            let i = Int(m.indices[t]), j = Int(m.indices[t + 1]), k = Int(m.indices[t + 2]); guard max(i, j, k) < welded.count else { continue }
            let a = welded[i], b = welded[j], c = welded[k]; guard a != b, b != c, a != c else { continue }
            edges.count(min(a, b) << 32 | max(a, b)); edges.count(min(b, c) << 32 | max(b, c)); edges.count(min(a, c) << 32 | max(a, c))
        }
        return edges.counts.contains(1)
    }
}

/// Finds a number's place among many, without the cost of a dictionary: launch asks a few million times.
nonisolated private struct NumberTable {
    private var keys: [UInt64], mask: Int
    private(set) var counts: [UInt8]
    init(room: Int) { var n = 16; while n < room * 2 { n *= 2 }; keys = Array(repeating: .max, count: n); counts = Array(repeating: 0, count: n); mask = n - 1 }
    mutating func slot(_ key: UInt64) -> Int {
        var at = Int(truncatingIfNeeded: (key &* 0x9E37_79B9_7F4A_7C15) >> 24) & mask
        while keys[at] != key { if keys[at] == .max { keys[at] = key; break }; at = (at + 1) & mask }
        return at
    }
    mutating func count(_ key: UInt64) { let s = slot(key); if counts[s] < 2 { counts[s] += 1 } }
}

nonisolated enum Cores {
    /// Runs `body` for every index on all cores and returns the results in order.
    static func map<T: Sendable>(_ count: Int, _ empty: T, _ body: @Sendable (Int) -> T) -> [T] {
        var out = [T](repeating: empty, count: count)
        out.withUnsafeMutableBufferPointer { p in nonisolated(unsafe) let slots = p; DispatchQueue.concurrentPerform(iterations: count) { slots[$0] = body($0) } }
        return out
    }
}

/// Vertices, then indices, in one buffer.
struct GeometryStore {
    var buffer: MTLBuffer, indexStart: Int, wide: Bool                               // wide = 32 bit indices
    var indexType: MTLIndexType { wide ? .uint32 : .uint16 }
    func offset(_ index: Int) -> Int { indexStart + index * (wide ? 4 : 2) }
}

/// Collects small meshes for one shared buffer.
nonisolated struct GeometryWriter: Sendable {
    private(set) var vertices: [GPUVertex] = [], indices: [UInt32] = []
    mutating func add(vertices v: [GPUVertex]) -> Int { let base = vertices.count; vertices += v; return base }
    mutating func add(indices i: ArraySlice<UInt32>, base: Int = 0) -> Range<Int> { let start = indices.count; indices.append(contentsOf: i.lazy.map { $0 + UInt32(base) }); return start..<indices.count }
    /// The same triangles once more, for another draw.
    mutating func `repeat`(_ r: Range<Int>) -> Range<Int> { let start = indices.count; indices.append(contentsOf: Array(indices[r])); return start..<indices.count }
    @MainActor func store(_ device: MTLDevice, _ label: String) throws -> GeometryStore {
        let split = max(vertices.count, 1) * MemoryLayout<GPUVertex>.stride
        guard let b = device.makeBuffer(length: split + max(indices.count, 1) * 4, options: .storageModeShared) else { throw RendererError.resource(label) }
        vertices.withUnsafeBytes { if let p = $0.baseAddress { memcpy(b.contents(), p, $0.count) } }; indices.withUnsafeBytes { if let p = $0.baseAddress { memcpy(b.contents() + split, p, $0.count) } }
        b.label = label; return GeometryStore(buffer: b, indexStart: split, wide: true)
    }
}
