import Foundation
import Metal
import Testing
import simd

/// The world in one piece: ground cut without gaps, detail that comes and goes, distant tiles that hold everything.
struct StreamingTests {
    /// Bumpy ground, `n` by `n` quads of `step` metres.
    private func ground(_ n: Int, step: Float, at origin: Vec3 = .zero) -> MeshData {
        var m = MeshData()
        for z in 0...n { for x in 0...n {
            m.vertices.append(Vertex(position: Vec4(origin + Vec3(Float(x) * step, sinf(Float(x) * 0.7) * cosf(Float(z) * 0.5) * 0.4, Float(z) * step), Float(Surface.grass.rawValue)), normal: Vec4(0, 1, 0, 0), color: Vec4(0.2, 0.4, 0.1, 0)))
        } }
        for z in 0..<n { for x in 0..<n { let a = UInt32(z * (n + 1) + x), b = a + UInt32(n + 1); m.indices += [a, b, a + 1, a + 1, b, b + 1] } }
        return m
    }
    /// Eight stretches of ground in a row, 60 m apart, with a large rock on each.
    private func row() -> (meshes: [MeshID: MeshData], ground: [MeshData], props: [PropInstance]) {
        let places = (0..<8).map { Vec3(0, 0, Float($0) * -60) }
        return ([.rockLarge: ground(60, step: 0.05)], places.map { ground(80, step: 0.5, at: $0) }, places.map { PropInstance(mesh: .rockLarge, transform: .translation($0 + Vec3(20, 1, 20))) })
    }

    @Test func packedVerticesKeepWhatTheyCarry() {
        for (kind, color) in [(Float(Surface.grass.rawValue) + 0.231, Vec4(0.2, 0.5, 0.05, 1.5)), (Float(Surface.pane.rawValue) + 0.4, Vec4(0.31, 0.72, 5.25, 0)), (Float(Surface.metal.rawValue), Vec4(3, 0.01, 0, 0))] {
            let v = Vertex(position: Vec4(12.5, -3, 700, kind), normal: Vec4(0, 0.6, 0.8, 0), color: color), u = GPUVertex(v).unpacked
            #expect(simd_distance(u.position, v.position) < 1e-3); #expect(simd_distance(u.normal, v.normal) < 1e-2); #expect(simd_distance(u.color, v.color) < 0.02)
        }
        #expect(MemoryLayout<GPUVertex>.stride == 28)                        // PackedVertex in Shaders.msl
    }

    @Test func denseGroundIsCutWithoutGaps() throws {
        let whole = ground(120, step: 0.4), p = PreparedGeometry(meshes: [:], ground: [whole], props: [])
        #expect(p.ground.count > 1)
        let area = p.ground.reduce(Float(0)) { $0 + Float(p.slices[$1].solid.count) }
        #expect(Int(area) == whole.indices.count)                             // every triangle is in exactly one part
        // Edges on the cut are never moved: all coarser versions keep the outline of their part.
        for head in p.ground { let s = p.slices[head]; for k in 0..<4 { let c = s.chain.slice(k); if c >= 0 { #expect(simd_distance(p.slices[c].boxMin.flat, s.boxMin.flat) < 1e-3 && simd_distance(p.slices[c].boxMax.flat, s.boxMax.flat) < 1e-3) } } }
    }

    @Test func distantTilesHoldEverything() {
        let w = row(), p = PreparedGeometry(meshes: w.meshes, ground: w.ground, props: w.props), h = p.horizon
        #expect(h.ofChunk.allSatisfy { $0 >= 0 }); #expect(h.ofProp.dropFirst().allSatisfy { $0 >= 0 })
        #expect(Set(h.order).count == h.tiles.count)
        for (n, t) in h.ofChunk.enumerated() { let s = p.slices[p.ground[n]], tile = h.tiles[Int(t)]; #expect(all(tile.lo .<= s.boxMin + 1e-3) && all(tile.hi .>= s.boxMax - 1e-3)) }
        for v in Horizon.reach.indices { #expect(h.tiles.allSatisfy { !$0.ground[v].isEmpty }) }
        for v in Horizon.reach.indices.dropFirst() { #expect(h.tiles.allSatisfy { $0.ground[v].count <= $0.ground[v - 1].count && $0.scenery[v].count <= $0.scenery[v - 1].count }) }
    }

    /// Walks along the row and back: what is near arrives, what is far leaves, and there is always something to draw.
    @Test func piecesFollowThePlayer() throws {
        let device = try #require(MTLCreateSystemDefaultDevice()), w = row(), p = PreparedGeometry(meshes: w.meshes, ground: w.ground, props: w.props)
        let scene = try StaticScene(device: device, prepared: p, blades: []), pieces = scene.pieces
        #expect(!pieces.all.isEmpty && pieces.bytes == 0)
        for head in p.ground { #expect((0..<4).contains { let c = scene.slices[head].chain.slice($0); return c >= 0 && scene.slices[c].store == 0 }, "a silhouette that never leaves") }
        pieces.fetch(scene, around: Vec3(20, 2, 20)); #expect(pieces.bytes > 0); let near = pieces.changes.filter(\.arrived).count; #expect(near > 0)
        for c in pieces.changes { let x = pieces.all[c.piece]; #expect(scene.geometry(of: x.slice) != nil) }

        var told = 0; pieces.onChange = { _, _ in told += 1 }
        let before = (pieces.arrivals, pieces.departures)
        for z in [Float](stride(from: 20, to: -420, by: -3)) + [Float](stride(from: -420, to: 20, by: 3)) {
            for _ in 0..<8 { pieces.update(scene, eye: Vec3(20, 4, z + 5), hero: Vec3(20, 2, z), velocity: Vec3(0, 0, -17), everything: false) }
            #expect(pieces.bytes >= 0 && pieces.bytes == pieces.all.reduce(0) { $0 + ($1.state == .here ? $1.bytes : 0) })
            Thread.sleep(forTimeInterval: 0.0005)
        }
        #expect(pieces.arrivals > before.0 && pieces.departures > before.1); #expect(told == pieces.arrivals - before.0 + pieces.departures - before.1)
        let all = pieces.all.reduce(0) { $0 + $1.bytes }; #expect(pieces.peakBytes < all)
    }

    @Test func wideShadowTakesTurnsAndNeverShowsHalfAPicture() {
        var s = FarShadow(), aims = 0; let sun = Vec3(0, 1, 0); func aim() -> simd_float4x4 { aims += 1; return .translation(Vec3(Float(aims), 0, 0)) }
        s.step(frame: 0, interval: 2, reset: true, sun: sun, aim: aim); #expect(s.halves == 0..<2 && s.matrix.columns.3.x == 1)
        for f in 1..<40 {
            let (layer, matrix) = (s.layer, s.matrix); s.step(frame: f, interval: 2, reset: false, sun: sun, aim: aim)
            if s.halves == 0..<1 { #expect(s.layer == layer && s.matrix == matrix && s.target != s.layer) }      // half drawn: the old one stays in use
            if s.halves == 1..<2 { #expect(s.layer == s.target && s.matrix == s.light) }
            #expect(s.layer == 1 || s.layer == 2)
        }
        #expect(aims > 10)
    }

    /// While the hour is being changed the wide shadows keep up; a sun at rest waits its turn again.
    @Test func wideShadowHurriesAfterAMovingSun() {
        var s = FarShadow(), drawn = 0
        func step(_ f: Int, _ angle: Float) { s.step(frame: f, interval: 1000, reset: f == 0, sun: Vec3(sin(angle), cos(angle), 0)) { .identity }; if s.halves.contains(0) { drawn += 1 } }
        step(0, 0); drawn = 0
        for f in 1...40 { step(f, Float(f) * 0.02) }
        #expect(drawn == 20); drawn = 0
        for f in 41...80 { step(f, 0.8) }
        #expect(drawn <= 1)
    }

    @Test func twoFramesAtOnceAndNoMore() {
        let s = FrameSync(); #expect(FrameSync.depth == 2)
        #expect(s.slots.wait(timeout: .now()) == .success); #expect(s.slots.wait(timeout: .now()) == .success); #expect(s.slots.wait(timeout: .now()) == .timedOut)
        s.finished(start: 1, end: 1.01); #expect(s.slots.wait(timeout: .now()) == .success)
    }
}
