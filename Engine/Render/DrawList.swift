import Foundation
import simd

/// Decides what each view draws: culls terrain, scenery and moving parts, picks their level of detail and batches them by mesh. Reuses its storage every frame.
struct DrawListBuilder {
    struct View { var ground: [GroundRun] = [], water: [GroundRun] = [], scenery: [GroundRun] = [], props: [DrawRun] = [], dynamics: [DrawRun] = []      // scenery: whole distant tiles
        mutating func clear() { ground.removeAll(keepingCapacity: true); water.removeAll(keepingCapacity: true); scenery.removeAll(keepingCapacity: true); props.removeAll(keepingCapacity: true); dynamics.removeAll(keepingCapacity: true) }
        /// Neighbours in the index buffer become one draw. `gap`: how many indices of things out of view may be drawn along to bridge a hole.
        static func add(_ runs: inout [GroundRun], _ store: Int, _ r: Range<Int>, firstID: Int = 0, gap: Int = 0) {
            guard !r.isEmpty else { return }
            if let l = runs.last, !l.dithered, l.firstID == firstID, l.store == store, r.lowerBound >= l.indices.upperBound, r.lowerBound - l.indices.upperBound <= gap { runs[runs.count - 1].indices = l.indices.lowerBound..<r.upperBound } else { runs.append(GroundRun(store: store, indices: r, firstID: firstID)) }
        }
    }
    struct GrassRun { var segments: Int, blades: Int, firstID: Int, count: Int }
    private(set) var main = View(), near = View(), far = View(), grass: [GrassRun] = []
    private(set) var instanceOffset = 0, idOffset = 0, late = 0          // late: visible things whose finer levels have not arrived yet

    /// Ground lies in the shared store level by level, in the order of `chunks`. This counts the indices of chunks the view does not need since the last one it drew:
    /// a short stretch of them is drawn along, which nobody can see, to keep one run going.
    private struct Bridge {
        private var gap = 1 << 30, last = -1
        var size: Int { gap <= DrawListBuilder.bridge ? gap : 0 }
        mutating func skip(_ chain: DetailChain, _ slices: [MeshSlice], water: Bool = false) {
            guard last >= 0 else { return }
            let k = chain.slice(last); if k >= 0, slices[k].store == 0 { gap += (water ? slices[k].water : slices[k].solid).count }
        }
        mutating func drawn(_ level: Int, store: Int) { gap = store == 0 ? 0 : 1 << 30; last = level }
        mutating func breaks() { gap = 1 << 30 }
        func size(for level: Int, store: Int) -> Int { store == 0 && level == last ? size : 0 }
    }

    /// Level of detail of one object. A change dissolves from the old mesh to the new one over a moment instead of popping.
    private struct Detail {
        var level: UInt8 = 0, from: UInt8 = 0, seen: Int32 = -2, blend: Float = 1
        mutating func update(_ chain: DetailChain, allowed: Float, frame: Int32, dt: Float, company: SIMD4<UInt8> = SIMD4(0, 1, 2, 3)) {
            if blend < 1 { blend = min(blend + dt / 0.35, 1) }
            if seen != frame - 1 { blend = 1 }                              // was out of sight: no need to dissolve
            if min(level, from) < chain.finest { blend = 1; level = max(level, UInt8(chain.finest)); from = level }      // that level has just left memory
            if blend >= 1 {
                let next = max(company[chain.level(allowed: allowed, current: Int(level))], UInt8(chain.finest))
                if next != level { from = level; level = next; if seen == frame - 1 { blend = 0.02 } }
            }
            seen = frame
        }
    }
    /// How a distant tile is drawn: thing by thing (0), as its merged mesh (1), as the plainer ones (2, 3), or dissolving from one to another.
    private struct Far { var form = 0, from = 0, blend: Float = 1, seen: Int32 = -2
        var merged: Bool { form > 0 && (blend >= 1 || from > 0) }                   // nothing of it is drawn thing by thing
        var apart: Bool { form == 0 && blend >= 1 }
    }
    private static let spare = 1_500                                     // triangles worth drawing for nothing to save a draw
    private static let bridge = 4_500                                    // indices worth drawing for nothing to save a draw
    /// Per kind of scenery, the level that things of each level are drawn with. A few go along with a finer level when that costs next to nothing: the same shape, a little
    /// better, and one draw less. Decided from what stands all round, so that turning the camera changes nothing.
    private var company: [SIMD4<UInt8>] = []
    private static func keepCompany(_ counts: SIMD4<Int32>, _ chain: DetailChain, _ slices: [MeshSlice], now: SIMD4<UInt8>) -> SIMD4<UInt8> {
        var out = SIMD4<UInt8>(0, 1, 2, 3), fine = -1
        for k in 0..<4 where counts[k] > 0 {
            if fine >= 0 {
                let a = slices[chain.slice(fine)], b = slices[chain.slice(k)], extra = (a.solid.count + a.water.count - b.solid.count - b.water.count) / 3 * Int(counts[k])
                if extra <= (now[k] < k ? spare * 2 : spare) { out[k] = UInt8(fine); continue }
            }
            fine = k
        }
        return out
    }
    private struct Part { var transform: simd_float4x4; var detail = Detail() }
    private struct PartKey: Hashable { var key: UInt64; var mesh: Int }
    private struct Entry { var id: UInt32, bucket: UInt32, mask: UInt8 }
    private var previous: [PartKey: Part] = [:], current: [PartKey: Part] = [:]
    private var fading: [Int: (opacity: Float, goal: Float)] = [:]      // scenery between the camera and the hero
    private var entries: [Entry] = [], counts: [Int] = [], cursors: [Int] = []
    private var propDetail: [Detail] = [], groundDetail: [Detail] = [], tiles: [Far] = [], frame: Int32 = 0
    private var piles = [[UInt32]](repeating: [], count: 8)            // ids per level, then the dissolving ones per level
    private var field: [(cell: Int, count: Int, segments: Int)] = [], fieldBlades = 0

    /// Share of the viewing distance a coarser mesh may stray from the original. About a pixel and a half on a phone.
    /// How large, for its distance, scenery must be to be drawn at all.
    nonisolated static func worth(at distance: Float) -> Float { lerp(0.0052, 0.0175, clamp((distance - 150) / 250, 0, 1)) }
    nonisolated static let tolerance: Float = 0.0017
    static let grassReach: Float = 58

    mutating func reset(for world: StaticScene) {
        previous.removeAll(); current.removeAll(); fading.removeAll(); counts = Array(repeating: 0, count: world.slices.count * 4); cursors = counts
        propDetail = Array(repeating: Detail(), count: world.propItems.count); groundDetail = Array(repeating: Detail(), count: world.chunks.count); tiles = Array(repeating: Far(), count: world.horizon.tiles.count); company = Array(repeating: SIMD4(0, 1, 2, 3), count: world.propGroups.count)
    }

    /// Some meshes were replaced: their old levels of detail may be gone. Movement is kept.
    mutating func resize(for world: StaticScene) {
        counts = Array(repeating: 0, count: world.slices.count * 4); cursors = counts
        for k in current.keys { current[k]?.detail = Detail() }
        propDetail = Array(repeating: Detail(), count: world.propItems.count)
    }

    /// Finds the visible grass. Call before `bytesNeeded`.
    mutating func planGrass(world: StaticScene, eye: Vec3, frustum: ViewFrustum, density: Float, culler: OcclusionCuller) {
        field.removeAll(keepingCapacity: true); fieldBlades = 0
        guard density > 0 else { return }
        let reach = Self.grassReach
        for (k, c) in world.cells.enumerated() {
            let d = max(simd_distance(c.bounds.center, eye) - c.bounds.radius, 0)
            guard d < reach, frustum.contains(c.bounds), !culler.hides(c.bounds) else { continue }
            // Mirrors the per-blade farewell distance in the shader: blades past this rank are already gone.
            let share = min((1 - d / reach) / 0.72, density), count = min(Int((Float(c.count) * share).rounded(.up)), c.count)
            field.append((k, count, d < 10 ? 3 : (d < 24 ? 2 : 1))); fieldBlades += count
        }
    }

    func bytesNeeded(world: StaticScene, scene: FrameScene) -> Int {
        let dynamic = scene.instances.count + 64
        return FrameArena.padded(dynamic * MemoryLayout<GPUInstance>.stride) + FrameArena.padded(idCapacity(world, dynamic) * 4)
    }
    private func idCapacity(_ world: StaticScene, _ dynamic: Int) -> Int { 2 + world.chunks.count * 2 + world.horizon.tiles.count * 4 + (world.propItems.count + dynamic) * 4 + fieldBlades }

    /// An id is an instance index plus, while dissolving, how far along it is. The two meshes use complementary dots.
    private static func id(_ index: Int, _ d: Detail, incoming: Bool) -> UInt32 { id(index, d.blend, incoming: incoming) }
    private static func id(_ index: Int, _ blend: Float, incoming: Bool) -> UInt32 { UInt32(index) | (UInt32(clamp(blend, 0.01, 0.99) * 100) + (incoming ? 0 : 128)) << 20 }

    /// A shadow cascade sees a sphere when its light-space square does; anything towards the sun may cast into it.
    private struct ShadowVolume {
        var m: simd_float4x4, reach: Float, smallest: Float
        init?(_ m: simd_float4x4?, smallest: Float) { guard let m else { return nil }; self.m = m; reach = simd_length(m.transpose.columns.0.xyz); self.smallest = smallest }
        func contains(_ s: BoundingSphere) -> Bool {
            guard s.radius > smallest else { return false }
            let p = m * Vec4(s.center, 1), e = 1 + s.radius * reach
            return abs(p.x) < e && abs(p.y) < e
        }
        func contains(lo: Vec3, hi: Vec3) -> Bool {
            let p = m * Vec4((lo + hi) * 0.5, 1), h = (hi - lo) * 0.5
            func half(_ r: Vec4) -> Float { abs(r.x) * h.x + abs(r.y) * h.y + abs(r.z) * h.z }
            let t = m.transpose; return abs(p.x) < 1 + half(t.columns.0) && abs(p.y) < 1 + half(t.columns.1)
        }
    }

    mutating func build(world: StaticScene, scene: FrameScene, eye: Vec3, frustum: ViewFrustum, near nearLight: simd_float4x4?, far farLight: simd_float4x4?, halves: Range<Int>, reset: Bool, arena: FrameArena, culler: OcclusionCuller) {
        main.clear(); near.clear(); far.clear(); grass.removeAll(keepingCapacity: true)
        // Level of detail inside a cascade is fixed, so shadows never change shape. Tiny plants only cast close by.
        let a = ShadowVolume(nearLight, smallest: 0.10), b = ShadowVolume(farLight, smallest: 1.6), nearSlack: Float = 0.05, farSlack: Float = 0.30
        let capacity = scene.instances.count + 64
        let instances = arena.allocate(GPUInstance.self, count: capacity), ids = arena.allocate(UInt32.self, count: idCapacity(world, capacity))
        instanceOffset = instances.offset; idOffset = ids.offset
        late = 0; ids.pointer[0] = 0; ids.pointer[1] = UInt32(world.merged); var next = 2                   // id 0 = terrain's identity instance, 1 = the one of merged tiles
        frame = reset ? frame &+ 2 : frame &+ 1             // a skipped number makes everything snap to its level
        let now = frame, dt = scene.dt, slices = world.slices

        // Tiles far away are one mesh each.
        var gapG = 0, gapS = 0
        for t in world.horizon.order {
            // The wide cascade takes whole tiles too: their second version strays about as little as its texels allow.
            if let b, b.contains(lo: world.horizon.tiles[t].lo, hi: world.horizon.tiles[t].hi) {
                if halves.contains(0) { View.add(&far.ground, 0, world.horizon.tiles[t].ground[1]) }; if halves.contains(1) { View.add(&far.scenery, 0, world.horizon.tiles[t].scenery[1], firstID: 1) }
            }
            let tile = world.horizon.tiles[t], d = tile.distance(eye), known = tiles[t].seen == now - 1; var f = tiles[t]
            if f.blend < 1 { f.blend = known ? min(f.blend + dt / 0.35, 1) : 1 }
            if f.blend >= 1 {
                let goal = Horizon.reach.enumerated().reduce(0) { d > $1.element * (f.form > $1.offset ? 1 : 1.06) ? $1.offset + 1 : $0 }
                if goal != f.form { f.from = f.form; f.form = goal; f.blend = known ? 0.02 : 1 }
            }
            f.seen = now; tiles[t] = f
            guard frustum.contains(tile.bounds), !culler.hides(lo: tile.lo, hi: tile.hi) else { if f.form > 0 { gapG += tile.ground[f.form - 1].count; gapS += tile.scenery[f.form - 1].count }; continue }
            guard f.form > 0 || f.blend < 1 else { gapG = 1 << 30; gapS = 1 << 30; continue }
            if f.blend >= 1 {
                let g = tile.ground[f.form - 1], s = tile.scenery[f.form - 1]
                View.add(&main.ground, 0, g, gap: gapG <= Self.bridge ? gapG : 0); View.add(&main.scenery, 0, s, firstID: 1, gap: gapS <= Self.bridge ? gapS : 0)
                if !g.isEmpty { gapG = 0 }; if !s.isEmpty { gapS = 0 }
            } else {
                for (form, incoming) in [(f.form, true), (f.from, false)] where form > 0 {
                    ids.pointer[next] = Self.id(0, f.blend, incoming: incoming); ids.pointer[next + 1] = Self.id(world.merged, f.blend, incoming: incoming)
                    let g = tile.ground[form - 1], s = tile.scenery[form - 1]
                    if !g.isEmpty { main.ground.append(GroundRun(store: 0, indices: g, firstID: next, dithered: true)) }; if !s.isEmpty { main.scenery.append(GroundRun(store: 0, indices: s, firstID: next + 1, dithered: true)) }
                    next += 2
                }
                gapG = 1 << 30; gapS = 1 << 30
            }
        }
        var solid = Bridge(), water = Bridge(), nearRun = Bridge()
        func shade(_ out: inout [GroundRun], _ run: inout Bridge, _ s: MeshSlice, _ slack: Float) {
            let k = s.chain.level(within: slack), x = slices[s.chain.slice(k)]; View.add(&out, x.store, x.solid, gap: run.size(for: k, store: x.store)); run.drawn(k, store: x.store)
        }
        for (n, c) in world.chunks.enumerated() {
            let s = slices[c], tile = world.horizon.ofChunk[n] < 0 ? Far() : tiles[Int(world.horizon.ofChunk[n])]
            if frustum.contains(s.bounds), !culler.hides(lo: s.boxMin, hi: s.boxMax) {
                let allowed = Self.tolerance * simd_distance(simd_clamp(eye, s.boxMin, s.boxMax), eye); if tile.apart, s.chain.wantsFiner(allowed: allowed) { late += 1 }
                groundDetail[n].update(s.chain, allowed: allowed, frame: now, dt: dt)
                let d = groundDetail[n], shown = slices[s.chain.slice(Int(d.level))]
                View.add(&main.water, shown.store, shown.water, gap: water.size(for: Int(d.level), store: shown.store)); water.drawn(Int(d.level), store: shown.store)
                if tile.merged { solid.breaks() } else if tile.blend < 1 {
                    ids.pointer[next] = Self.id(0, tile.blend, incoming: tile.form == 0); if !shown.solid.isEmpty { main.ground.append(GroundRun(store: shown.store, indices: shown.solid, firstID: next, dithered: true)) }; next += 1; solid.breaks()
                } else if d.blend >= 1 { View.add(&main.ground, shown.store, shown.solid, gap: solid.size(for: Int(d.level), store: shown.store)); solid.drawn(Int(d.level), store: shown.store) } else {
                    solid.breaks()
                    for (level, incoming) in [(d.level, true), (d.from, false)] {
                        let r = slices[s.chain.slice(Int(level))]; if r.solid.isEmpty { continue }
                        ids.pointer[next] = Self.id(0, d, incoming: incoming); main.ground.append(GroundRun(store: r.store, indices: r.solid, firstID: next, dithered: true)); next += 1
                    }
                }
            } else { solid.skip(s.chain, slices); water.skip(s.chain, slices, water: true) }
            if let a { if a.contains(s.bounds) { shade(&near.ground, &nearRun, s, nearSlack) } else { nearRun.skip(s.chain, slices) } }
        }
        updateFading(world: world, scene: scene, eye: eye, reset: reset)

        func flush(_ out: inout [DrawRun], _ g: StaticScene.PropGroup, _ chain: DetailChain) {
            for k in 0..<8 where !piles[k].isEmpty {
                let first = next
                for id in piles[k] { ids.pointer[next] = id; next += 1 }
                out.append(DrawRun(slice: chain.slice(k & 3), firstID: first, count: next - first, mirrored: g.mirrored, dithered: k > 3)); piles[k].removeAll(keepingCapacity: true)
            }
        }
        /// The same question with the thing's own box, which fits long and flat things better.
        func hides(_ i: Int, _ s: MeshSlice) -> Bool {
            let q = world.propInstances[i], h = (s.boxMax - s.boxMin) * 0.5, m = Vec4((s.boxMin + s.boxMax) * 0.5, 1)
            return culler.hides(middle: Vec3(simd_dot(q.r0, m), simd_dot(q.r1, m), simd_dot(q.r2, m)), Vec3(q.r0.x, q.r1.x, q.r2.x) * h.x, Vec3(q.r0.y, q.r1.y, q.r2.y) * h.y, Vec3(q.r0.z, q.r1.z, q.r2.z) * h.z)
        }
        for (n, g) in world.propGroups.enumerated() where world.slice(of: g.mesh) != nil {
            let chain = slices[g.slice].chain; var around = SIMD4<Int32>.zero
            if reset {                              // the choice below comes a frame late, which would set everything dissolving after a cut
                for i in g.range { let p = world.propItems[i], d = simd_distance(p.bounds.center, eye), t = world.horizon.ofProp[i]
                    if (t < 0 || !tiles[Int(t)].merged), p.cullSize <= 0 || p.cullSize >= 0.0052 * d { around[chain.level(within: Self.tolerance * max(d - p.bounds.radius * 0.5, 0) / p.scale * chain.softness)] += 1 } }
                company[n] = Self.keepCompany(around, chain, slices, now: SIMD4(0, 1, 2, 3)); around = .zero
            }
            for i in g.range {
                let p = world.propItems[i], tile = world.horizon.ofProp[i] < 0 ? Far() : tiles[Int(world.horizon.ofProp[i])]
                if tile.merged { continue }
                let distance = simd_distance(p.bounds.center, eye)
                if p.cullSize > 0 && p.cullSize < 0.0052 * distance { continue }
                // Far away only the shape of a place matters: small things go, the further the bigger.
                if distance > 150, p.bounds.radius < distance * Self.worth(at: distance) { continue }
                let allowed = Self.tolerance * max(distance - p.bounds.radius * 0.5, 0) / p.scale; around[chain.level(within: allowed * chain.softness)] += 1
                guard frustum.contains(p.bounds), !culler.hides(p.bounds), p.bounds.radius < 1.5 || !hides(i, slices[g.slice]) else { continue }
                if chain.finest > 0, chain.wantsFiner(allowed: allowed) { late += 1 }
                propDetail[i].update(chain, allowed: allowed, frame: now, dt: dt, company: company[n])
                if p.fadesForCamera, !fading.isEmpty, fading[i] != nil { continue }
                let d = propDetail[i]
                if tile.blend < 1 { piles[4 + Int(d.level)].append(Self.id(i, tile.blend, incoming: tile.form == 0)) } else if d.blend >= 1 { piles[Int(d.level)].append(UInt32(i)) } else {
                    piles[4 + Int(d.level)].append(Self.id(i, d, incoming: true)); piles[4 + Int(d.from)].append(Self.id(i, d, incoming: false))
                }
            }
            flush(&main.props, g, chain); company[n] = Self.keepCompany(around, chain, slices, now: company[n])
        }
        func casters(_ out: inout [DrawRun], _ volume: ShadowVolume, _ slack: Float, loose: Bool) {
            for g in world.propGroups where world.slice(of: g.mesh) != nil {
                let chain = slices[g.slice].chain
                for i in g.range {
                    if loose, world.horizon.ofProp[i] >= 0 { continue }
                    let p = world.propItems[i]; guard volume.contains(p.bounds) else { continue }
                    // Clouds are drawn so coarse that only the very same mesh shadows itself cleanly.
                    let level = !chain.isCloud ? chain.level(within: slack / p.scale) : (propDetail[i].seen == now ? Int(propDetail[i].level) : 3)
                    piles[level].append(UInt32(i))
                }
                flush(&out, g, chain)
            }
        }
        if let a { casters(&near.props, a, nearSlack, loose: false) }
        if let b, halves.contains(0) { casters(&far.props, b, farSlack, loose: true) }

        // Moving parts: first pass writes instance data and visibility, second pass scatters ids into per-mesh batches.
        entries.removeAll(keepingCapacity: true); var used = 0
        swap(&previous, &current); current.removeAll(keepingCapacity: true)
        if reset { previous.removeAll(keepingCapacity: true) }
        func add(_ instance: GPUInstance) -> Int? {
            guard used < capacity else { return nil }
            instances.pointer[used] = instance; used += 1; return used - 1
        }
        func bucket(_ slice: Int, _ mirrored: Bool, dithered: Bool) -> UInt32 { UInt32(slice * 4 + (mirrored ? 1 : 0) + (dithered ? 2 : 0)) }
        for r in scene.instances {
            guard let slot = world.slice(of: r.mesh), r.tint.w > 0.01, r.transform.columns.3.x.isFinite else { continue }
            let s = slices[slot], sphere = s.bounds.transformed(by: r.transform), visible = sphere.radius > 0.0035 * simd_distance(sphere.center, eye) && frustum.contains(sphere) && !culler.hides(sphere); var part = Part(transform: r.transform), before = r.transform
            let allowed = 0.4 * Self.tolerance * max(simd_distance(sphere.center, eye) - sphere.radius * 0.5, 0) * s.bounds.radius / max(sphere.radius, 1e-4)
            world.pieces.touch(slot, distance: 0.4 * max(simd_distance(sphere.center, eye) - sphere.radius * 0.5, 0), scale: max(sphere.radius / max(s.bounds.radius, 1e-4), 1e-4)); if visible, s.chain.wantsFiner(allowed: allowed) { late += 1 }
            if r.key != 0 {
                let k = PartKey(key: r.key, mesh: r.mesh.rawValue)
                if let old = previous[k] { before = old.transform; part.detail = old.detail }
                if visible { part.detail.update(s.chain, allowed: allowed, frame: now, dt: dt) }
                current[k] = part
            } else if visible { part.detail.update(s.chain, allowed: allowed, frame: now, dt: dt) }
            let casts = r.tint.w > 0.5, inNear = casts && a?.contains(sphere) == true, inFar = casts && halves.contains(1) && b?.contains(sphere) == true
            guard visible || inNear || inFar else { continue }
            let flags = GPUInstance.moving + (s.hasGlow ? GPUInstance.hasGlow : 0), mirrored = simd_determinant(r.transform) < 0
            guard let index = add(GPUInstance(r.transform, previous: before, tint: r.tint, params: Vec4(clamp(r.flash, 0, 1), max(r.glow, 0), flags, 0))) else { continue }
            if visible {
                let d = part.detail, clear = r.tint.w < 0.995
                if d.blend >= 1 { entries.append(Entry(id: UInt32(index), bucket: bucket(s.chain.slice(Int(d.level)), mirrored, dithered: clear), mask: 1)) } else {
                    entries.append(Entry(id: Self.id(index, d, incoming: true), bucket: bucket(s.chain.slice(Int(d.level)), mirrored, dithered: true), mask: 1))
                    entries.append(Entry(id: Self.id(index, d, incoming: false), bucket: bucket(s.chain.slice(Int(d.from)), mirrored, dithered: true), mask: 1))
                }
            }
            if inNear { entries.append(Entry(id: UInt32(index), bucket: bucket(s.chain.slice(s.chain.level(within: 0.02)), mirrored, dithered: false), mask: 2)) }
            if inFar { entries.append(Entry(id: UInt32(index), bucket: bucket(s.chain.slice(s.chain.level(within: farSlack)), mirrored, dithered: false), mask: 4)) }
        }
        for (i, fade) in fading where fade.opacity > 0.04 && frustum.contains(world.propItems[i].bounds) {
            guard let g = world.propGroups.first(where: { $0.range.contains(i) }) else { continue }
            var copy = world.propInstances[i]; copy.tint.w = min(copy.tint.w * fade.opacity, 0.99); copy.params.w = 0
            if let index = add(copy) { entries.append(Entry(id: UInt32(index), bucket: bucket(slices[g.slice].chain.slice(Int(propDetail[i].level)), g.mirrored, dithered: true), mask: 1)) }
        }
        batch(1, \.main.dynamics, ids.pointer, &next); batch(2, \.near.dynamics, ids.pointer, &next); batch(4, \.far.dynamics, ids.pointer, &next)

        // Grass: one draw per blade shape.
        for segments in 1...3 {
            let first = next
            for f in field where f.segments == segments { let from = world.cells[f.cell].first; for k in 0..<f.count { ids.pointer[next + k] = UInt32(from + k) }; next += f.count }
            if next > first { grass.append(GrassRun(segments: segments, blades: segments == 1 ? 2 : 3, firstID: first, count: next - first)) }
        }
    }

    private mutating func batch(_ view: UInt8, _ out: WritableKeyPath<Self, [DrawRun]>, _ ids: UnsafeMutableBufferPointer<UInt32>, _ next: inout Int) {
        for i in counts.indices { counts[i] = 0 }
        for e in entries where e.mask == view { counts[Int(e.bucket)] += 1 }
        for i in counts.indices where counts[i] > 0 {
            cursors[i] = next; self[keyPath: out].append(DrawRun(slice: i / 4, firstID: next, count: counts[i], mirrored: i & 1 != 0, dithered: i & 2 != 0)); next += counts[i]
        }
        for e in entries where e.mask == view { let k = Int(e.bucket); ids[cursors[k]] = e.id; cursors[k] += 1 }
    }

    /// Tree crowns and bushes that block the view of the hero turn see-through, smoothly.
    private mutating func updateFading(world: StaticScene, scene: FrameScene, eye: Vec3, reset: Bool) {
        if reset { fading.removeAll() }
        let hero = scene.focus + Vec3(0, 0.8, 0), span = hero - eye, length = span.length
        let k = 1 - exp(-7 * scene.dt)
        for i in fading.keys { fading[i]?.goal = 1 }
        defer {
            for (i, f) in fading { let o = lerp(f.opacity, f.goal, k); fading[i] = o > 0.985 && f.goal == 1 ? nil : (o, f.goal) }
        }
        guard length > 1.5 else { return }
        let dir = span / length, reach = length - 1.2
        for g in world.propGroups where world.slices[g.slice].leafy {
            let s = world.slices[g.slice], mid = (s.boxMin + s.boxMax) * 0.5, half = (s.boxMax - s.boxMin) * 0.5 * Vec3(0.78, 0.94, 0.78)
            for i in g.range {
                let p = world.propItems[i]; guard p.fadesForCamera else { continue }
                let to = p.bounds.center - eye, along = clamp(simd_dot(to, dir), 0, reach)
                guard simd_distance_squared(to, dir * along) < p.bounds.radius * p.bounds.radius, fading.count < 48 else { continue }
                let q = world.propInstances[i], inverse = simd_float4x4(rows: [q.r0, q.r1, q.r2, Vec4(0, 0, 0, 1)]).inverse
                let o = inverse.point(eye) - mid, d = inverse.direction(dir)
                // Slab test in the prop's own box. A crown right in front of the lens vanishes, others keep a ghostly outline.
                let inv = Vec3(1, 1, 1) / Vec3(abs(d.x) < 1e-6 ? 1e-6 : d.x, abs(d.y) < 1e-6 ? 1e-6 : d.y, abs(d.z) < 1e-6 ? 1e-6 : d.z)
                let t0 = (-half - o) * inv, t1 = (half - o) * inv, lo = simd_min(t0, t1).max(), hi = simd_max(t0, t1).min()
                if lo <= hi, hi > 0, lo < reach { fading[i] = (fading[i]?.opacity ?? 1, lo < 2 ? 0 : 0.22) }
            }
        }
    }
}
