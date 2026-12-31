import Metal
import os
import simd

/// What stood in front of what a moment ago: the depth of the last finished frame, reduced to a coarse grid that keeps the farthest point of every cell.
/// Something is hidden only if it lies behind all cells it touches, after every silhouette has been pulled back by as much as the eye has moved since; whatever was
/// outside that picture counts as visible. So quick turns, cuts and late frames cost a few draws, never a hole.
final class OcclusionCuller {
    nonisolated struct Snapshot: Sendable { var frame = -1, eye = Vec3.zero, right = Vec3.zero, up = Vec3.zero, forward = Vec3.zero, tan = Vec2.zero }
    static let grid = SIMD2<Int>(96, 44)
    /// How far moving things that hide others may get within the frames this looks back.
    private static let restless: Float = 0.35, near: Float = 0.1, far: Float = 1500

    private let buffers: [MTLBuffer]
    private let latest = OSAllocatedUnfairLock(initialState: Snapshot())
    private var now = Snapshot(), depth = [Float](repeating: .infinity, count: grid.x * grid.y), solid = [Float](repeating: .infinity, count: grid.x * grid.y)
    private(set) var isUseful = false, hidden = 0

    init(device: MTLDevice) throws {
        buffers = try (0..<4).map { _ in
            guard let b = device.makeBuffer(length: Self.grid.x * Self.grid.y * 4, options: .storageModeShared) else { throw RendererError.resource("occlusion grid") }
            b.label = "occlusion grid"; return b
        }
    }

    /// After the solid world, before water: things under water stay visible.
    func encode(_ cb: MTLCommandBuffer, depth t: MTLTexture, content: SIMD2<Int>, view v: Renderer.ViewSetup, aspect: Float, frame: Int, pipeline: MTLComputePipelineState) {
        guard let e = cb.makeComputeCommandEncoder() else { return }
        var size = SIMD4<UInt32>(UInt32(content.x), UInt32(content.y), UInt32(Self.grid.x), UInt32(Self.grid.y))
        e.label = "occlusion grid"; e.setComputePipelineState(pipeline); e.setTexture(t, index: 0); e.setBuffer(buffers[frame % buffers.count], offset: 0, index: 0); e.setBytes(&size, length: 16, index: 1)
        e.dispatchThreads(MTLSize(width: Self.grid.x, height: Self.grid.y, depth: 1), threadsPerThreadgroup: MTLSize(width: 8, height: 4, depth: 1)); e.endEncoding()
        let made = Snapshot(frame: frame, eye: v.eye, right: v.right, up: v.up, forward: v.forward, tan: Vec2(v.tanY * aspect, v.tanY))
        cb.addCompletedHandler { @Sendable [latest] done in if done.status == .completed { latest.withLock { if made.frame > $0.frame { $0 = made } } } }
    }

    /// Takes the newest finished picture. Call once per frame before asking `hides`.
    func begin(eye: Vec3, frame: Int, reset: Bool) {
        now = latest.withLock { $0 }; hidden = 0
        isUseful = !reset && now.frame >= 0 && frame - now.frame < buffers.count && simd_distance(eye, now.eye) < 3
        guard isUseful else { return }
        let from = buffers[now.frame % buffers.count].contents().bindMemory(to: Float.self, capacity: depth.count), g = Self.grid, n = Self.near, f = Self.far
        for i in solid.indices { let d = from[i]; solid[i] = d <= 0 ? .infinity : n * f / (n + d * (f - n)) }
        let moved = simd_distance(eye, now.eye) + Self.restless, cell = 2 * now.tan / Vec2(Float(g.x), Float(g.y))
        solid.withUnsafeBufferPointer { solid in depth.withUnsafeMutableBufferPointer { depth in
            for y in 0..<g.y { for x in 0..<g.x {
                let i = y * g.x + x, z = solid[i], pull = moved / z
                let rx = Int((pull / cell.x).rounded(.up)), ry = Int((pull / cell.y).rounded(.up))
                if z == .infinity || rx > 6 || ry > 6 { depth[i] = .infinity; continue }
                var m = z
                for v in max(y - ry, 0)...min(y + ry, g.y - 1) { let row = v * g.x; for u in max(x - rx, 0)...min(x + rx, g.x - 1) { m = max(m, solid[row + u]) } }
                depth[i] = m
            } }
        } }
    }

    func hides(_ s: BoundingSphere) -> Bool {
        guard isUseful else { return false }
        let p = local(s.center), z = p.z - s.radius
        guard z > 1 else { return false }
        let far = p.z + s.radius, lo = Vec2(p.x, p.y) - s.radius, hi = Vec2(p.x, p.y) + s.radius
        return covered(simd_min(lo / z, lo / far), simd_max(hi / z, hi / far), z)
    }
    /// A box with any orientation: its middle and three half edges.
    func hides(middle: Vec3, _ a: Vec3, _ b: Vec3, _ c: Vec3) -> Bool {
        guard isUseful else { return false }
        let m = local(middle), x = turned(a), y = turned(b), z = turned(c), nearest = m.z - abs(x.z) - abs(y.z) - abs(z.z)
        guard nearest > 1 else { return false }
        var lo = Vec2(repeating: .infinity), hi = -lo
        for k in 0..<8 { let p = m + (k & 1 == 0 ? x : -x) + (k & 2 == 0 ? y : -y) + (k & 4 == 0 ? z : -z), q = Vec2(p.x, p.y) / p.z; lo = simd_min(lo, q); hi = simd_max(hi, q) }
        return covered(lo, hi, nearest)
    }
    func hides(lo: Vec3, hi: Vec3) -> Bool { let h = (hi - lo) * 0.5; return hides(middle: (lo + hi) * 0.5, Vec3(h.x, 0, 0), Vec3(0, h.y, 0), Vec3(0, 0, h.z)) }

    private func turned(_ d: Vec3) -> Vec3 { Vec3(simd_dot(d, now.right), simd_dot(d, now.up), simd_dot(d, now.forward)) }
    private func local(_ p: Vec3) -> Vec3 { turned(p - now.eye) }
    private func covered(_ lo: Vec2, _ hi: Vec2, _ z: Float) -> Bool {
        let t = now.tan; guard lo.x > -t.x, lo.y > -t.y, hi.x < t.x, hi.y < t.y else { return false }
        let g = Self.grid, s = Vec2(Float(g.x), Float(g.y)) * 0.5
        let x0 = Int((lo.x / t.x + 1) * s.x), x1 = min(Int((hi.x / t.x + 1) * s.x), g.x - 1), y0 = Int((1 - hi.y / t.y) * s.y), y1 = min(Int((1 - lo.y / t.y) * s.y), g.y - 1), limit = z * 0.99 - 0.3
        for y in y0...y1 { for x in x0...x1 where depth[y * g.x + x] >= limit { return false } }
        hidden += 1; return true
    }
}
