import Foundation
import Metal
import simd

struct RayRecord { var tint = Vec4(1, 1, 1, 0); var points: UInt64 = 0, corners: UInt64 = 0; var number: Float = 0; var flags: UInt32 = 0; var spare: UInt64 = 0 }

/// The world as rays see it. What stands still is built when the player comes near, a little every frame, packed tight, and let go when it is far behind; characters are bent
/// afresh every frame; one list of what is where is rebuilt every frame. The GPU does all of this in order, so no frame ever sees a half-finished or freed structure.
final class RayStructures {
    static let still: UInt32 = 1, moving: UInt32 = 2, body: UInt32 = 4
    static let reach: Float = 110                                                      // metres; beyond that rays see only the sky
    private static let batch = 45_000, heapSize = 2 << 20                              // triangles built in one go; bytes

    private let device: MTLDevice, queue: MTLCommandQueue, shapes: RayShapes
    private enum State { case away, coming, here(MTLAccelerationStructure) }
    private var state: [State], needed: [Int], shapeOf: [Int32] = [], heaps: [MTLHeap] = [], retired: [(frame: Int, structure: MTLAccelerationStructure)] = []
    private struct Work { var cb: MTLCommandBuffer, made: [(shape: Int, structure: MTLAccelerationStructure)], sizes: MTLBuffer }
    private var work: Work?
    /// Everything near is there. Until then rays would see a world with holes in it.
    private(set) var isReady = false

    private struct Swapped { var structure: MTLAccelerationStructure? }
    private var swapped: [MeshID: Swapped] = [:]                                     // meshes replaced since loading

    private struct Body { var model: MTLBuffer, points, primitives, scratch: MTLBuffer, structure: MTLAccelerationStructure, descriptor: MTLPrimitiveAccelerationStructureDescriptor; var used = 0, built = -1 }
    private var bodies: [UInt64: Body] = [:]
    private var about: [ObjectIdentifier: (model: MTLBuffer, primitives: MTLBuffer)] = [:]

    private(set) var world: MTLAccelerationStructure?
    private var scratch: MTLBuffer?, room = 0
    private(set) var records = (buffer: nil as MTLBuffer?, offset: 0), instances = 0
    private var loose: [MTLResource] = []                                              // what shaders reach through the world, apart from the heaps

    init(device: MTLDevice, queue: MTLCommandQueue, shapes: RayShapes) { self.device = device; self.queue = queue; self.shapes = shapes; state = Array(repeating: .away, count: shapes.shapes.count); needed = Array(repeating: -10_000, count: shapes.shapes.count) }

    // MARK: What stands still

    private static func geometry(_ buffer: MTLBuffer, vertices: Int, indices: Int, primitives: Int, triangles: Int, wide: Bool) -> MTLPrimitiveAccelerationStructureDescriptor {
        let g = MTLAccelerationStructureTriangleGeometryDescriptor(), d = MTLPrimitiveAccelerationStructureDescriptor()
        g.vertexBuffer = buffer; g.vertexBufferOffset = vertices; g.vertexStride = 12; g.vertexFormat = .float3; g.indexBuffer = buffer; g.indexBufferOffset = indices; g.indexType = wide ? .uint32 : .uint16; g.triangleCount = triangles; g.opaque = true
        g.primitiveDataBuffer = buffer; g.primitiveDataBufferOffset = primitives; g.primitiveDataStride = 16; g.primitiveDataElementSize = 16; d.geometryDescriptors = [g]; return d
    }

    private func shape(of slice: Int) -> Int? { slice < shapeOf.count && shapeOf[slice] >= 0 ? Int(shapeOf[slice]) : nil }
    private static func isNear(_ b: BoundingSphere, _ eye: Vec3) -> Bool { simd_distance(b.center, eye) - b.radius < min(reach, 20 + b.radius * 14) }
    private static func isNear(_ s: MeshSlice, _ eye: Vec3) -> Bool { simd_distance(simd_clamp(eye, s.boxMin, s.boxMax), eye) < reach }

    /// Sees to it that what lies near `eye` is there. One step of building per call; `wait` finishes everything at once.
    func stream(_ w: StaticScene, moving: [RenderInstance], eye: Vec3, frame: Int, wait: Bool) {
        if shapeOf.count != w.slices.count { shapeOf = Array(repeating: -1, count: w.slices.count); for (h, s) in shapes.ofHead where h < shapeOf.count { shapeOf[h] = Int32(s) } }
        var missing: [Int] = []
        func need(_ slice: Int) { guard let s = shape(of: slice) else { return }; if case .away = state[s], needed[s] != frame { missing.append(s) }; needed[s] = frame }
        for head in w.chunks where Self.isNear(w.slices[head], eye) { need(head) }
        for g in w.propGroups where swapped[g.mesh] == nil && g.range.contains(where: { Self.isNear(w.propItems[$0].bounds, eye) }) { need(g.slice) }
        for r in moving where swapped[r.mesh] == nil { if let s = w.slice(of: r.mesh) { need(s) } }
        repeat {
            if let k = work {
                if wait { k.cb.waitUntilCompleted() }
                if k.cb.status == .completed { pack(k); work = nil } else if k.cb.status == .error { for m in k.made { state[m.shape] = .away }; work = nil }
            }
            if work == nil, !missing.isEmpty { missing.removeFirst(build(missing)) }
            isReady = work == nil && missing.isEmpty
        } while wait && !isReady
        retired.removeAll { frame - $0.frame > 6 }
        let full = heaps.reduce(0) { $0 + $1.size } >> 20; if full > 24 || frame % 64 < 8 { let patience = full > 24 ? 8 : full > 18 ? 90 : 900; for s in state.indices where frame - needed[s] > patience { if case .here(let a) = state[s] { retired.append((frame, a)); state[s] = .away } }; heaps.removeAll { $0.usedSize == 0 } }
    }
    /// Starts building the first few of `list`; how many it took.
    private func build(_ list: [Int]) -> Int {
        var count = 0, triangles = 0, length = 0, places: [Int] = []
        while count < list.count, count == 0 || triangles + shapes.shapes[list[count]].triangles <= Self.batch { let s = shapes.shapes[list[count]]; places.append(length); length += s.primitives + s.triangles * 16 - s.vertices; triangles += s.triangles; count += 1 }
        guard let source = device.makeBuffer(length: length, options: .storageModeShared), let sizes = device.makeBuffer(length: count * 8, options: .storageModeShared), let cb = queue.makeCommandBuffer(), let e = cb.makeAccelerationStructureCommandEncoder() else { return list.count }
        var made: [(Int, MTLAccelerationStructure)] = [], plans: [(Int, MTLPrimitiveAccelerationStructureDescriptor, MTLAccelerationStructureSizes, Int)] = [], room = 0
        for (i, at) in zip(list, places) {
            let s = shapes.shapes[i], end = s.primitives + s.triangles * 16; shapes.data.withUnsafeBytes { if let p = $0.baseAddress { memcpy(source.contents() + at, p + s.vertices, end - s.vertices) } }
            let d = Self.geometry(source, vertices: at, indices: at + s.indices - s.vertices, primitives: at + s.primitives - s.vertices, triangles: s.triangles, wide: s.wide), size = device.accelerationStructureSizes(descriptor: d)
            plans.append((i, d, size, room)); room += (size.buildScratchBufferSize + 255) & ~255
        }
        cb.label = "ray structures"
        if let scratch = device.makeBuffer(length: max(room, 256), options: .storageModePrivate) {
            for (i, d, size, at) in plans {
                guard let a = device.makeAccelerationStructure(size: size.accelerationStructureSize) else { continue }
                e.build(accelerationStructure: a, descriptor: d, scratchBuffer: scratch, scratchBufferOffset: at); e.writeCompactedSize(accelerationStructure: a, buffer: sizes, offset: made.count * 8, sizeDataType: .ulong); made.append((i, a)); state[i] = .coming
            }
        }
        e.endEncoding(); cb.commit(); work = Work(cb: cb, made: made, sizes: sizes); return count
    }
    /// Copies a finished batch into places of just the right size; the roomy originals go as soon as the GPU has read them.
    private func pack(_ w: Work) {
        guard let cb = queue.makeCommandBuffer(), let e = cb.makeAccelerationStructureCommandEncoder() else { for m in w.made { state[m.shape] = .away }; return }
        let sizes = w.sizes.contents().bindMemory(to: UInt64.self, capacity: max(w.made.count, 1))
        for (k, m) in w.made.enumerated() {
            state[m.shape] = .away; guard let a = place(Int(sizes[k])) else { continue }
            e.copyAndCompact(sourceAccelerationStructure: m.structure, destinationAccelerationStructure: a); state[m.shape] = .here(a)
        }
        e.endEncoding(); cb.commit()
    }
    private func place(_ size: Int) -> MTLAccelerationStructure? {
        let need = device.heapAccelerationStructureSizeAndAlign(size: size)
        for h in heaps where h.maxAvailableSize(alignment: need.align) >= need.size { if let a = h.makeAccelerationStructure(size: size) { return a } }
        let d = MTLHeapDescriptor(); d.storageMode = .private; d.hazardTrackingMode = .tracked; d.size = max(Self.heapSize, need.size + need.align)
        guard let h = device.makeHeap(descriptor: d) else { return nil }
        h.label = "ray structures"; heaps.append(h); return h.makeAccelerationStructure(size: size)
    }

    /// Meshes that change while the game runs (an outfit, a part that hides).
    func replace(_ meshes: [MeshID: MeshData]) {
        guard let cb = queue.makeCommandBuffer(), let e = cb.makeAccelerationStructureCommandEncoder() else { return }
        for (id, m) in meshes {
            let one = RayShapes([(0, PackedMesh(m))]); swapped[id] = Swapped(structure: nil)
            guard let s = one.shapes.first, let source = one.data.withUnsafeBytes({ r in r.baseAddress.flatMap { device.makeBuffer(bytes: $0, length: r.count, options: .storageModeShared) } }) else { continue }
            let d = Self.geometry(source, vertices: s.vertices, indices: s.indices, primitives: s.primitives, triangles: s.triangles, wide: s.wide), size = device.accelerationStructureSizes(descriptor: d)
            guard let a = device.makeAccelerationStructure(size: size.accelerationStructureSize), let scratch = device.makeBuffer(length: max(size.buildScratchBufferSize, 256), options: .storageModePrivate) else { continue }
            e.build(accelerationStructure: a, descriptor: d, scratchBuffer: scratch, scratchBufferOffset: 0); swapped[id] = Swapped(structure: a)
        }
        e.endEncoding(); cb.commit()
    }

    // MARK: What moves

    private func primitives(_ m: SkinnedModel) -> MTLBuffer? {
        if let known = about[ObjectIdentifier(m.indices)] { return known.primitives }
        let v = UnsafeBufferPointer(start: m.vertices.contents().bindMemory(to: Vertex.self, capacity: 1), count: m.vertices.length / MemoryLayout<Vertex>.stride), i = UnsafeBufferPointer(start: m.indices.contents().bindMemory(to: UInt32.self, capacity: 1), count: m.indexCount)
        let small = v.map(GPUVertex.init), all = stride(from: 0, to: i.count - 2, by: 3).map { RayPrimitive((small[Int(i[$0])], small[Int(i[$0 + 1])], small[Int(i[$0 + 2])])) }
        guard let b = device.makeBuffer(bytes: all, length: all.count * 16, options: .storageModeShared) else { return nil }
        b.label = "character for rays"; about[ObjectIdentifier(m.indices)] = (m.indices, b); return b
    }
    private func body(_ key: UInt64, _ m: SkinnedModel) -> Body? {
        if let b = bodies[key], b.model === m.indices { return b }
        guard let about = primitives(m), let points = device.makeBuffer(length: m.vertices.length / MemoryLayout<Vertex>.stride * 12, options: .storageModePrivate) else { return nil }
        let g = MTLAccelerationStructureTriangleGeometryDescriptor(), d = MTLPrimitiveAccelerationStructureDescriptor()
        g.vertexBuffer = points; g.vertexStride = 12; g.vertexFormat = .float3; g.indexBuffer = m.indices; g.indexType = .uint32; g.triangleCount = m.indexCount / 3; g.opaque = true
        g.primitiveDataBuffer = about; g.primitiveDataStride = 16; g.primitiveDataElementSize = 16; d.geometryDescriptors = [g]; d.usage = .refit
        let size = device.accelerationStructureSizes(descriptor: d)
        guard let a = device.makeAccelerationStructure(size: size.accelerationStructureSize), let s = device.makeBuffer(length: max(size.buildScratchBufferSize, size.refitScratchBufferSize, 256), options: .storageModePrivate) else { return nil }
        points.label = "character bent for rays"; return Body(model: m.indices, points: points, primitives: about, scratch: s, structure: a, descriptor: d)
    }

    static func bytesNeeded(_ scene: FrameScene, _ world: StaticScene) -> Int {
        let most = world.propItems.count + world.chunks.count + scene.instances.count + scene.skinned.count
        return FrameArena.padded(most * MemoryLayout<MTLAccelerationStructureInstanceDescriptor>.stride) + FrameArena.padded(most * MemoryLayout<RayRecord>.stride) + scene.skinned.reduce(0) { $0 + FrameArena.padded($1.bones.count * 48) }
    }

    /// Lists what lies near the eye, bends the characters and rebuilds the top of the world.
    func update(_ cb: MTLCommandBuffer, scene: FrameScene, world w: StaticScene, models: [SkinnedMeshID: SkinnedModel], eye: Vec3, arena: FrameArena, frame: Int, pipelines: RayPipelines, timer: PassTimer) {
        let most = w.propItems.count + w.chunks.count + scene.instances.count + scene.skinned.count, list = arena.allocate(MTLAccelerationStructureInstanceDescriptor.self, count: most), notes = arena.allocate(RayRecord.self, count: most)
        var used: [MTLAccelerationStructure] = [], slot = [Int32](repeating: -1, count: state.count), n = 0; loose.removeAll(keepingCapacity: true)
        func add(_ index: Int, _ x: Vec4, _ y: Vec4, _ z: Vec4, mask: UInt32, _ record: RayRecord) {
            var d = MTLAccelerationStructureInstanceDescriptor()
            d.transformationMatrix = MTLPackedFloat4x3(columns: (MTLPackedFloat3Make(x.x, y.x, z.x), MTLPackedFloat3Make(x.y, y.y, z.y), MTLPackedFloat3Make(x.z, y.z, z.z), MTLPackedFloat3Make(x.w, y.w, z.w)))
            d.options = .opaque; d.mask = mask; d.accelerationStructureIndex = UInt32(index); list.pointer[n] = d; notes.pointer[n] = record; n += 1
        }
        func index(_ shape: Int) -> Int? {
            if slot[shape] >= 0 { return Int(slot[shape]) }
            guard case .here(let a) = state[shape] else { return nil }
            slot[shape] = Int32(used.count); used.append(a); return used.count - 1
        }
        let row = (Vec4(1, 0, 0, 0), Vec4(0, 1, 0, 0), Vec4(0, 0, 1, 0))
        for head in w.chunks {
            guard Self.isNear(w.slices[head], eye), let shape = shape(of: head), let i = index(shape) else { continue }
            add(i, row.0, row.1, row.2, mask: Self.still, RayRecord(flags: Self.still))
        }
        func number(_ q: GPUInstance) -> Float { q.r0.w * 0.371 + q.r1.w * 0.613 + q.r2.w * 0.733 }
        for g in w.propGroups {
            var i: Int? = nil, known = false
            for k in g.range {
                guard Self.isNear(w.propItems[k].bounds, eye) else { continue }
                if !known { known = true; if let s = swapped[g.mesh] { if let a = s.structure { i = used.count; used.append(a); loose.append(a) } } else if let shape = shape(of: g.slice) { i = index(shape) } }
                guard let i else { break }
                let q = w.propInstances[k]; add(i, q.r0, q.r1, q.r2, mask: Self.still, RayRecord(tint: Vec4(q.tint.xyz, q.params.y), number: number(q), flags: Self.still))
            }
        }
        var worn: [MeshID: Int] = [:]
        for r in scene.instances where r.tint.w > 0.5 {
            guard let head = w.slice(of: r.mesh) else { continue }
            let b = w.slices[head].bounds.transformed(by: r.transform); guard b.center.x.isFinite, Self.isNear(b, eye), b.radius > 1e-4 else { continue }
            var i = worn[r.mesh]
            if i == nil { if let s = swapped[r.mesh] { if let a = s.structure { i = used.count; used.append(a); loose.append(a) } } else if let shape = shape(of: head) { i = index(shape) }; worn[r.mesh] = i }
            guard let i else { continue }
            let q = GPUInstance(r.transform, previous: r.transform, tint: r.tint, params: .zero); add(i, q.r0, q.r1, q.r2, mask: Self.moving, RayRecord(tint: Vec4(r.tint.xyz, r.glow), number: number(q), flags: Self.moving))
        }

        // Characters, on screen or not: a mirror shows those behind the camera too.
        var bent: [(key: UInt64, bones: Int)] = []
        for (k, s) in scene.skinned.enumerated() where s.tint.w > 0.5 {
            let mesh: SkinnedMeshID = (s.mesh == .hero || s.mesh == .heroMid) && models[.heroFar] != nil ? .heroFar : s.mesh
            guard let m = models[mesh], s.bones.count >= m.joints, let first = s.bones.first, s.bones.allSatisfy({ $0.columns.3.x.isFinite && $0.columns.0.x.isFinite }), simd_distance(first.point(Vec3(0, 0.8, 0)), eye) < 60 else { continue }
            let key = (s.key == 0 ? UInt64(k) + 1 << 48 : s.key) &* 16 &+ UInt64(mesh.rawValue); guard !bent.contains(where: { $0.key == key }), var b = body(key, m) else { continue }
            let bones = arena.allocate((Vec4, Vec4, Vec4).self, count: s.bones.count); for (j, x) in s.bones.enumerated() { let t = x.transpose; bones.pointer[j] = (t.columns.0, t.columns.1, t.columns.2) }
            b.used = frame; bodies[key] = b; bent.append((key, bones.offset)); used.append(b.structure); loose += [b.structure, b.points, b.model]
            add(used.count - 1, row.0, row.1, row.2, mask: Self.body, RayRecord(tint: Vec4(s.tint.xyz, s.glow), points: b.points.gpuAddress, corners: b.model.gpuAddress, flags: Self.body))
        }
        bodies = bodies.filter { frame - $0.value.used < 120 }
        if !bent.isEmpty, let e = timer.compute(cb, .rays) {
            e.label = "bend characters for rays"; e.setComputePipelineState(pipelines.skin); e.setBuffer(arena.buffer, offset: 0, index: 2)
            for (key, bones) in bent {
                guard let b = bodies[key], let m = models.values.first(where: { $0.indices === b.model }) else { continue }
                e.setBuffer(m.vertices, offset: 0, index: 0); e.setBuffer(m.skin, offset: 0, index: 1); e.setBufferOffset(bones, index: 2); e.setBuffer(b.points, offset: 0, index: 3)
                e.dispatchThreads(MTLSize(width: b.points.length / 12, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
            }
            e.endEncoding()
        }
        let d = MTLInstanceAccelerationStructureDescriptor(); d.instancedAccelerationStructures = used; d.instanceDescriptorBuffer = arena.buffer; d.instanceDescriptorBufferOffset = list.offset; d.instanceCount = n; d.usage = .preferFastBuild
        if n > room || world == nil {
            room = max(n + n / 4, 1024); d.instanceCount = room; let size = device.accelerationStructureSizes(descriptor: d); d.instanceCount = n
            world = device.makeAccelerationStructure(size: size.accelerationStructureSize); scratch = device.makeBuffer(length: max(size.buildScratchBufferSize, 256), options: .storageModePrivate); world?.label = "world for rays"
        }
        guard n > 0, let top = world, let scratch, let e = timer.accelerate(cb, .rays) else { instances = 0; return }
        e.label = "world for rays"
        for (key, _) in bent {
            guard var b = bodies[key] else { continue }
            // Refitting is cheap but loosens the boxes, so each body is also built afresh now and then, one at a time.
            if b.built < 0 || frame - b.built > 40 { e.build(accelerationStructure: b.structure, descriptor: b.descriptor, scratchBuffer: b.scratch, scratchBufferOffset: 0); b.built = frame; bodies[key] = b }
            else { e.refit(sourceAccelerationStructure: b.structure, descriptor: b.descriptor, destinationAccelerationStructure: nil, scratchBuffer: b.scratch, scratchBufferOffset: 0) }
        }
        e.endEncoding()
        guard let t = timer.accelerate(cb, .rays) else { instances = 0; return }
        t.label = "world for rays"; for h in heaps { t.useHeap(h) }; t.build(accelerationStructure: top, descriptor: d, scratchBuffer: scratch, scratchBufferOffset: 0); t.endEncoding()
        records = (arena.buffer, notes.offset); instances = n
    }

    func bind(_ e: MTLRenderCommandEncoder, rays: Int, _ buffer: MTLBuffer) {
        e.setFragmentAccelerationStructure(world, bufferIndex: 9); e.setFragmentBuffer(buffer, offset: rays, index: 10); e.setFragmentBuffer(records.buffer, offset: records.offset, index: 11)
        e.useHeaps(heaps, stages: .fragment); if !loose.isEmpty { e.useResources(loose, usage: .read, stages: .fragment) }
    }
    func bind(_ e: MTLComputeCommandEncoder, rays: Int, _ buffer: MTLBuffer) {
        e.setAccelerationStructure(world, bufferIndex: 9); e.setBuffer(buffer, offset: rays, index: 10); e.setBuffer(records.buffer, offset: records.offset, index: 11)
        e.useHeaps(heaps); if !loose.isEmpty { e.useResources(loose, usage: .read) }
    }
    /// Memory of everything here, in bytes.
    var total: Int { heaps.reduce(0) { $0 + $1.size } + (world?.size ?? 0) + (scratch?.length ?? 0) + bodies.values.reduce(0) { $0 + $1.structure.size + $1.points.length + $1.scratch.length } + about.values.reduce(0) { $0 + $1.primitives.length } + swapped.values.reduce(0) { $0 + ($1.structure?.size ?? 0) } }
}
