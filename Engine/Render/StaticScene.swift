import Foundation
import Metal
import simd

/// One level of detail of one mesh. Water triangles are split out because they draw in their own blended step.
nonisolated struct MeshSlice {
    var store = -1                        // which buffer holds it; < 0 = not in memory just now
    var baseVertex = 0
    var solid = 0..<0, water = 0..<0      // index ranges
    var bounds = BoundingSphere(center: .zero, radius: 0)
    var boxMin = Vec3.zero, boxMax = Vec3.zero
    var twoSided = false, hasGlow = false, leafy = false, glazed = false
    var chain = DetailChain()

    init() {}
    /// Shape and extent; where it lies comes later.
    init(_ m: MeshData, _ p: PackedMesh, _ f: MeshFacts = MeshFacts()) {
        let box = m.bounds, center = (box.min + box.max) * 0.5
        boxMin = box.min; boxMax = box.max; bounds = BoundingSphere(center: center, radius: m.vertices.reduce(Float(0)) { max($0, simd_distance_squared($1.position.xyz, center)) }.squareRoot())
        solid = 0..<p.solid; water = p.solid..<p.indices.count; twoSided = f.open; hasGlow = f.glows; leafy = f.leafy; glazed = f.glazed
    }
}

/// The slices that show one mesh from near to far, and how far each strays from the original in metres.
nonisolated struct DetailChain {
    var slices = SIMD4<Int32>(repeating: -1), errors = SIMD4<Float>(0, .infinity, .infinity, .infinity)
    var softness: Float = 1               // > 1: drawn coarser than its error asks for, because haze and round shapes forgive a lot
    var finest = 0                        // finer levels than this are not in memory just now
    /// Drawn so coarse that only the very same mesh shadows itself cleanly.
    var isCloud: Bool { softness > 2 }
    func slice(_ level: Int) -> Int { Int(slices[level]) }
    /// The coarsest level there is.
    var last: Int { (0..<4).last { slices[$0] >= 0 } ?? 0 }
    func contains(_ slice: Int) -> Bool { slices[0] == slice || slices[1] == slice || slices[2] == slice || slices[3] == slice }
    /// Coarsest level that strays less than `allowed`. The current level is kept while it is about as good, so nothing flips back and forth.
    func level(allowed: Float, current: Int) -> Int {
        var up = 0, down = 0; let limit = allowed * softness
        for k in 1..<4 { if errors[k] <= limit { down = k }; if errors[k] * 1.15 <= limit { up = k } }
        return max(min(max(current, up), down), finest)
    }
    /// Coarsest level within a fixed tolerance, for shadows.
    func level(within limit: Float) -> Int { var k = 3; while k > finest, errors[k] > limit { k -= 1 }; return k }
    /// Whatever happens to be in memory.
    func level(anywhere limit: Float) -> Int { var k = 3; while k > 0, errors[k] > limit * softness { k -= 1 }; return k }
    func wantsFiner(allowed: Float) -> Bool { finest > 0 && errors[finest] > allowed * softness }
    mutating func link(_ slot: Int, _ level: Int, error: Float) { slices[level] = Int32(slot); errors[level] = max(error, level > 0 ? errors[level - 1] : 0) }
}

/// A batch of instances of one mesh, drawn with one call per material group.
struct DrawRun { var slice: Int; var firstID: Int; var count: Int; var mirrored = false; var dithered = false }
/// Terrain, one instance. Indices in the shared store are absolute, so neighbours can merge.
struct GroundRun { var store: Int; var indices: Range<Int>; var firstID = 0; var dithered = false }

struct GrassCell { var bounds: BoundingSphere; var first: Int; var count: Int }

/// Meshes, terrain chunks, scenery and grass. The coarse levels of everything lie in one shared store; fine levels come and go with the player (see `Pieces`).
final class StaticScene {
    private(set) var stores: [GeometryStore?] = []                                      // 0 = shared, 1 = meshes replaced since loading, then one per piece
    let pieces: Pieces
    let props: MTLBuffer                  // GPUInstance; slot 0 is the identity used by terrain
    let grass: MTLBuffer?
    private(set) var meshSlots = [Int](repeating: -1, count: MeshID.allCases.count)     // MeshID -> slice
    private(set) var slices: [MeshSlice] = []
    private(set) var chunks: [Int] = []
    private(set) var cells: [GrassCell] = []
    struct Prop { var bounds: BoundingSphere; var scale: Float; var cullSize: Float; var fadesForCamera: Bool }
    struct PropGroup { var mesh: MeshID; var slice: Int; var mirrored: Bool; var range: Range<Int> }
    private(set) var propItems: [Prop] = [], propGroups: [PropGroup] = []
    private(set) var propInstances: [GPUInstance] = []
    let horizon: Horizon, merged: Int                                                   // the distant tiles, and the instance their scenery is drawn with
    private var patched: [MeshID: [MeshLOD.Level]] = [:], baseSlices = 0, baseSlots: [Int] = []

    convenience init(device: MTLDevice, meshes: [MeshID: MeshData], level: LevelData) throws { try self.init(device: device, prepared: PreparedGeometry(meshes: meshes, ground: level.chunks.map(\.mesh), props: level.props), blades: level.grass) }

    init(device: MTLDevice, prepared: PreparedGeometry, blades: [GrassBlade]) throws {
        horizon = prepared.horizon; let slices = prepared.slices; var slots = meshSlots; for (id, slot) in prepared.slots { slots[id.rawValue] = slot }
        pieces = Pieces(device: device); stores = [try prepared.shared.store(device, "shared geometry"), nil] + prepared.pieces.map { _ in nil }
        for p in prepared.pieces { pieces.add(p.mesh, owner: p.owner, level: p.level, slice: p.slice, head: p.head) }

        // Scenery, grouped by mesh so each group is one instanced draw.
        var instances = [GPUInstance(.identity, previous: .identity, tint: Vec4(1, 1, 1, 1), params: .zero)]
        var items = [Prop(bounds: BoundingSphere(center: .zero, radius: 0), scale: 1, cullSize: 0, fadesForCamera: false)]
        var groups: [PropGroup] = []
        for p in prepared.props {
            let slot = slots[p.mesh.rawValue], s = slices[slot], mirrored = simd_determinant(p.transform) < 0, bounds = s.bounds.transformed(by: p.transform)
            if let g = groups.last, g.slice == slot, g.mirrored == mirrored { groups[groups.count - 1].range = g.range.lowerBound..<(g.range.upperBound + 1) }
            else { groups.append(PropGroup(mesh: p.mesh, slice: slot, mirrored: mirrored, range: instances.count..<(instances.count + 1))) }
            let hangs = p.mesh == .lanternString || p.mesh == .cloudPuff || p.mesh == .floatingRock || p.mesh == .windmillSails || Observatory.hangs(p.mesh)
            let tree = p.mesh == .treeRound || p.mesh == .treeTall || p.mesh == .treeBlossom || p.mesh == .treeElder
            let flags = (s.hasGlow ? GPUInstance.hasGlow : 0) + (hangs ? 0 : GPUInstance.grounded) + (tree ? GPUInstance.tree : 0)
            let cullSize = bounds.radius < 4 ? bounds.radius : 0
            instances.append(GPUInstance(p.transform, previous: p.transform, tint: p.tint, params: Vec4(0, 0, flags, cullSize)))
            items.append(Prop(bounds: bounds, scale: max(bounds.radius / max(s.bounds.radius, 1e-4), 1e-4), cullSize: cullSize, fadesForCamera: s.leafy && bounds.radius > 0.9))
        }
        merged = instances.count; instances.append(GPUInstance(.identity, previous: .identity, tint: Vec4(1, 1, 1, 1), params: Vec4(0, 0, GPUInstance.merged + GPUInstance.hasGlow, 0)))
        guard let pb = device.makeBuffer(bytes: instances, length: instances.count * MemoryLayout<GPUInstance>.stride, options: .storageModeShared) else { throw RendererError.resource("scenery") }

        var field: [GrassCell] = [], gb: MTLBuffer?
        if !blades.isEmpty {
            guard let b = device.makeBuffer(length: blades.count * MemoryLayout<GPUBlade>.stride, options: .storageModeShared) else { throw RendererError.resource("grass") }
            gb = b; field = Self.sortGrass(blades, into: b.contents().bindMemory(to: GPUBlade.self, capacity: blades.count))
        }
        props = pb; grass = gb; props.label = "scenery"; grass?.label = "grass"
        self.slices = slices; meshSlots = slots; chunks = prepared.ground; cells = field; propItems = items; propGroups = groups; propInstances = instances
        baseSlices = slices.count; baseSlots = slots
    }

    /// Puts new meshes in place of loaded ones. All replaced meshes share one fresh buffer; the previous one lives on until the GPU is done with it.
    func patch(_ meshes: [MeshID: MeshData], device: MTLDevice) throws {
        var all = patched; let ids = meshes.keys.sorted { $0.rawValue < $1.rawValue }
        for (id, coarser) in zip(ids, MeshLOD.build(ids.map { meshes[$0] ?? MeshData() }, steps: MeshLOD.props, lockEdges: false)) { all[id] = [MeshLOD.Level(mesh: meshes[id] ?? MeshData(), error: 0)] + coarser }
        var next = Array(slices[..<baseSlices]), slots = baseSlots, writer = GeometryWriter()
        for id in all.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard let l = all[id], l[0].mesh.isEmpty == false else { slots[id.rawValue] = -1; continue }
            let head = next.count, f = MeshFacts(l[0].mesh); slots[id.rawValue] = head
            for (k, x) in l.enumerated() {
                let p = PackedMesh(x.mesh); var s = MeshSlice(x.mesh, p, f); s.store = 1; s.baseVertex = writer.add(vertices: p.vertices)
                s.solid = writer.add(indices: p.indices[..<p.solid]); s.water = writer.add(indices: p.indices[p.solid...]); next.append(s); next[head].chain.link(head + k, k, error: x.error)
            }
            if f.cloud { next[head].chain.softness = 4.5 }
        }
        stores[1] = try writer.store(device, "replaced geometry"); patched = all; slices = next; meshSlots = slots
        for g in propGroups.indices where meshes[propGroups[g].mesh] != nil {
            let slot = slots[propGroups[g].mesh.rawValue]; propGroups[g].slice = max(slot, 0); guard slot >= 0 else { continue }
            for i in propGroups[g].range { let q = propInstances[i]; propItems[i].bounds = next[slot].bounds.transformed(by: simd_float4x4(rows: [q.r0, q.r1, q.r2, Vec4(0, 0, 0, 1)])) }
        }
    }

    /// A piece arrived (`store`) or left (nil). Frames still on the GPU keep the old buffer alive.
    func place(_ index: Int, _ p: Piece, _ store: GeometryStore?) {
        stores[2 + index] = store; slices[p.slice].store = store == nil ? -1 : 2 + index
        let chain = slices[p.head].chain; var k = 3; while k > 0, chain.slices[k] < 0 { k -= 1 }
        while k > 0, slices[chain.slice(k - 1)].store >= 0 { k -= 1 }
        slices[p.head].chain.finest = k
    }

    /// Where a slice lies in memory: vertices are `GPUVertex` (position first, 28 bytes apart), indices 16 or 32 bit, solid ones first. nil while it is not loaded.
    struct Geometry { var buffer: MTLBuffer; var vertexOffset, indexOffset, solidIndices, waterOffset, waterIndices: Int; var indexType: MTLIndexType }
    func geometry(of slice: Int) -> Geometry? {
        let s = slices[slice]; guard s.store >= 0, let g = stores[s.store] else { return nil }
        return Geometry(buffer: g.buffer, vertexOffset: s.baseVertex * MemoryLayout<GPUVertex>.stride, indexOffset: g.offset(s.solid.lowerBound), solidIndices: s.solid.count, waterOffset: g.offset(s.water.lowerBound), waterIndices: s.water.count, indexType: g.indexType)
    }
    /// Buffers of the static world, in bytes.
    var bytes: Int { stores.reduce(0) { $0 + ($1?.buffer.length ?? 0) } + props.length + (grass?.length ?? 0) }

    /// Slice for a mesh the art library actually provided.
    func slice(of id: MeshID) -> Int? { let s = meshSlots[id.rawValue]; return s >= 0 ? s : nil }

    /// Buckets blades into 10 m cells. Within a cell the order is shuffled, so drawing a prefix thins the field evenly.
    private static func sortGrass(_ blades: [GrassBlade], into out: UnsafeMutablePointer<GPUBlade>) -> [GrassCell] {
        struct Key: Hashable { var x, y, z: Int32 }
        var buckets: [Key: [Int]] = [:]
        for (i, b) in blades.enumerated() { let c = floor(b.positionHeight.xyz / 10); buckets[Key(x: Int32(c.x), y: Int32(c.y), z: Int32(c.z)), default: []].append(i) }
        var random = SeededRandom(7), next = 0, cells: [GrassCell] = []
        for key in buckets.keys.sorted(by: { ($0.x, $0.y, $0.z) < ($1.x, $1.y, $1.z) }) {
            guard var ids = buckets[key], let first = ids.first else { continue }
            ids.shuffle(using: &random)
            var lo = blades[first].positionHeight.xyz, hi = lo
            for (rank, id) in ids.enumerated() {
                let b = blades[id], p = b.positionHeight.xyz, c = simd_clamp(b.colorYaw.xyz, .zero, Vec3(repeating: 1)).squareRoot() * 255
                lo = simd_min(lo, p); hi = simd_max(hi, p + Vec3(0, b.positionHeight.w, 0))
                let packed = UInt32(c.x.rounded()) | UInt32(c.y.rounded()) << 8 | UInt32(c.z.rounded()) << 16 | 0xFF00_0000
                out[next + rank] = GPUBlade(x: p.x, y: p.y, z: p.z, height: b.positionHeight.w, color: packed, yaw: b.colorYaw.w, rank: Float(rank) / Float(ids.count), spare: 0)
            }
            cells.append(GrassCell(bounds: BoundingSphere(center: (lo + hi) * 0.5, radius: simd_distance(lo, hi) * 0.5 + 0.6), first: next, count: ids.count))
            next += ids.count
        }
        return cells
    }
}
