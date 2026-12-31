import Foundation
import Metal
import os
import simd

// CPU mirrors of the structs in Shaders.msl and Screen.msl, plus small per-frame helpers.

struct GPUFrame {
    var viewProj = simd_float4x4.identity, viewProjClean = simd_float4x4.identity, prevViewProj = simd_float4x4.identity, invViewProj = simd_float4x4.identity
    var shadow0 = simd_float4x4.identity, shadow1 = simd_float4x4.identity
    var camera = Vec4.zero, cameraRight = Vec4.zero, cameraUp = Vec4.zero, focus = Vec4.zero, prevFocus = Vec4.zero
    var sunDir = Vec4.zero, sunColor = Vec4.zero, ambientSky = Vec4.zero, ambientGround = Vec4.zero
    var skyZenith = Vec4.zero, skyHorizon = Vec4.zero, fogColor = Vec4.zero, blob = Vec4.zero
    var volumeMin = Vec4.zero, volumeScale = Vec4.zero, quality = Vec4.zero, shadowScale = Vec4.zero, screen = Vec4.zero, air = Vec4.zero
}
struct GPULens { var focus = Vec4.zero, content = Vec4.zero, blur = Vec4.zero }
struct GPUPost { var a = Vec4.zero, sun = Vec4.zero, b = Vec4.zero, lens = Vec4.zero, shadows = Vec4(1, 1, 1, 1), highlights = Vec4(1, 1, 1, 1) }
struct GPULight { var positionRadius: Vec4; var color: Vec4 }

struct GPUInstance {
    var r0, r1, r2, p0, p1, p2: Vec4      // current and previous transforms as rows
    var tint: Vec4
    var params: Vec4                      // flash, glow, flags, cull size
    static let moving: Float = 1, hasGlow: Float = 2, grounded: Float = 4, tree: Float = 8, merged: Float = 16

    init(_ m: simd_float4x4, previous p: simd_float4x4, tint: Vec4, params: Vec4) {
        let a = m.transpose, b = p.transpose
        r0 = a.columns.0; r1 = a.columns.1; r2 = a.columns.2; p0 = b.columns.0; p1 = b.columns.1; p2 = b.columns.2
        self.tint = tint; self.params = params
    }
}
nonisolated struct GPUVertex {
    var x, y, z: Float; var kind: UInt16                    // Surface in thousandths, so the mix in its fraction survives
    var sway, nx, ny, nz, glow: Float16; var color: UInt32   // colour: nine bits each and a shared exponent
    init(_ v: Vertex) {
        x = v.position.x; y = v.position.y; z = v.position.z; kind = UInt16(clamp(v.position.w * 1000, 0, 65535).rounded())
        let pane = Int(v.position.w) == Surface.pane.rawValue      // a window: its colour says where on the pane we are, and needs every bit
        sway = Float16(pane ? v.color.y : v.normal.w); nx = Float16(v.normal.x); ny = Float16(v.normal.y); nz = Float16(v.normal.z); glow = Float16(pane ? v.color.x : v.color.w)
        if pane { color = v.color.z.bitPattern; return }
        let c = simd_clamp(v.color.xyz, .zero, Vec3(repeating: 60000)), e = max(c.max() > 0 ? c.max().exponent + 1 : -15, -15), k = exp2(Float(9 - e))
        let q = simd_min((c * k).rounded(.toNearestOrEven), Vec3(repeating: 511)); color = UInt32(q.x) | UInt32(q.y) << 9 | UInt32(q.z) << 18 | UInt32(e + 15) << 27
    }
}
struct GPUBlade {
    var x, y, z, height: Float
    var color: UInt32
    var yaw, rank, spare: Float
}

nonisolated struct BoundingSphere {
    var center: Vec3, radius: Float
    func transformed(by m: simd_float4x4) -> BoundingSphere {
        let s = max(simd_length_squared(m.columns.0.xyz), simd_length_squared(m.columns.1.xyz), simd_length_squared(m.columns.2.xyz))
        return BoundingSphere(center: m.point(center), radius: radius * s.squareRoot())
    }
}

/// Side, top, bottom and near planes; the far plane never culls anything useful here.
struct ViewFrustum {
    private var planes: (Vec4, Vec4, Vec4, Vec4, Vec4)
    init(_ m: simd_float4x4) {
        let r = m.transpose, x = r.columns.0, y = r.columns.1, z = r.columns.2, w = r.columns.3
        func plane(_ p: Vec4) -> Vec4 { p / max(p.xyz.length, 1e-6) }
        planes = (plane(w + x), plane(w - x), plane(w + y), plane(w - y), plane(w - z))
    }
    func contains(_ s: BoundingSphere) -> Bool {
        let c = Vec4(s.center, 1), r = -s.radius
        return simd_dot(planes.0, c) > r && simd_dot(planes.1, c) > r && simd_dot(planes.2, c) > r && simd_dot(planes.3, c) > r && simd_dot(planes.4, c) > r
    }
}

/// One of three buffers written by the CPU while the GPU reads the others.
final class FrameArena {
    private let device: MTLDevice
    private(set) var buffer: MTLBuffer
    private var used = 0
    init(device: MTLDevice, capacity: Int) throws {
        guard let b = device.makeBuffer(length: capacity, options: .storageModeShared) else { throw RendererError.resource("frame buffer") }
        self.device = device; buffer = b
    }
    /// Starts a frame that needs at most `bytes`. The old buffer stays alive for as long as a command buffer uses it.
    func begin(bytes: Int) -> Bool {
        used = 0
        if bytes > buffer.length {
            guard let b = device.makeBuffer(length: bytes + bytes / 2, options: .storageModeShared) else { return false }
            buffer = b
        }
        return true
    }
    static func padded(_ bytes: Int) -> Int { (bytes + 255) & ~255 }
    func allocate<T>(_ type: T.Type, count: Int) -> (offset: Int, pointer: UnsafeMutableBufferPointer<T>) {
        let offset = used; used += Self.padded(count * MemoryLayout<T>.stride)
        precondition(used <= buffer.length, "frame arena undersized")
        return (offset, UnsafeMutableBufferPointer(start: (buffer.contents() + offset).bindMemory(to: T.self, capacity: max(count, 1)), count: count))
    }
}

/// Touched by Metal's completion queue as well as the main actor.
nonisolated final class FrameSync: Sendable {
    /// Frames under way at once: the one being prepared and the one on the GPU. A third would only add delay.
    static let depth = 2
    let slots: DispatchSemaphore
    init(depth: Int = FrameSync.depth) { slots = DispatchSemaphore(value: 0); for _ in 0..<depth { slots.signal() } }      // counted up from zero, so it may be let go while a slot is taken
    private let latest = OSAllocatedUnfairLock(initialState: (ms: Float(0), frame: 0, end: 0.0))
    /// Frames overlap on the GPU, so only the time since the previous one finished counts.
    func finished(start: Double, end: Double) {
        latest.withLock {
            let seconds = end - max(start, $0.end)
            if end > 0 { $0.end = end }
            if seconds > 0 && seconds < 1 { $0.ms = Float(seconds * 1000); $0.frame += 1 }
        }
        slots.signal()
    }
    var last: (ms: Float, frame: Int) { latest.withLock { ($0.ms, $0.frame) } }
}

/// Chooses the internal resolution that holds the frame budget: quick to shrink, slow to grow, with a dead band between.
struct ResolutionGovernor {
    private(set) var scale: Float = 1            // fraction of the allocated internal size, per axis
    private(set) var smoothedMs: Float = 0
    private(set) var load: Float = 0             // smoothed GPU time as a share of the budget; 0 = not known yet
    private var hot = 0, cool = 0, seen = 0, skip = 0
    static let steps: Float = 32

    mutating func reset(to s: Float) { scale = s; settle() }
    /// The cost of a frame just changed for another reason: keep the size, measure afresh once the frames in flight are through.
    mutating func settle() { hot = 0; cool = 0; smoothedMs = 0; load = 0; skip = 6 }
    /// Returns whether there was a new measurement. `minimum` 1 keeps the size fixed.
    mutating func update(ms: Float, frame: Int, budget: Float, minimum: Float, mayGrow: Bool) -> Bool {
        guard frame != seen, ms > 0 else { return false }
        seen = frame
        if skip > 0 { skip -= 1; return false }
        smoothedMs = smoothedMs == 0 ? ms : lerp(smoothedMs, ms, 0.12)
        load = smoothedMs / max(budget, 0.1)
        hot = load > 0.90 ? hot + 1 : 0; cool = load < 0.68 ? cool + 1 : 0
        // Cost grows with area, so the square root of the overshoot is the right step per axis.
        if hot > 10 { move(to: scale * max((0.80 / load).squareRoot(), 0.85), minimum) } else if cool > 90, mayGrow { move(to: scale + 1 / Self.steps, minimum) }
        return true
    }
    private mutating func move(to s: Float, _ minimum: Float) {
        let next = clamp((s * Self.steps).rounded(.down) / Self.steps, minimum, 1)
        if next != scale { load *= (next * next) / (scale * scale); smoothedMs *= (next * next) / (scale * scale); scale = next }
        hot = 0; cool = 0
    }
}

/// Safety net below the smallest resolution: thins out effects, grass and distant shadows, and as the last resort swaps MetalFX temporal for spatial.
/// Gives way after a second over budget, comes back only with clear head-room, and waits longer after every relapse, so it cannot flicker.
struct LoadShedder {
    /// 0 = everything, 1 = fewer samples, 2 = no reflections, soft or contact shadows, 3 = plain light, thin grass, 4 = the same with spatial upscaling.
    private(set) var step = 0
    static let last = 4
    private var over = 0, under = 0, patience = 240, sinceRelief = 100_000
    private var temporalLoad: Float = 0, swap: (cost: Float, load: Float, area: Float)?       // what the swap to spatial saved, and the load and picture area then

    /// Call once per measured frame. Returns true when the step changed.
    mutating func update(load: Float, scale: Float, minimum: Float, temporal: Bool) -> Bool {
        sinceRelief += 1
        var expected = load, area = scale * scale
        if step == Self.last {
            guard let s = swap else { under += 1; if under > 40 { swap = (max(temporalLoad - load, 0.05), max(load, 0.01), area); under = 0 }; return false }
            // Going back means paying for temporal upscaling again, at the pace the GPU runs now (a cooler phone is a faster one).
            area = 0.4 + 0.6 * area / s.area; expected = load + s.cost * load / (s.load * area)
        }
        over = load > 0.95 && scale < minimum + 1.01 / ResolutionGovernor.steps ? over + 1 : 0
        under = expected < (step == Self.last ? 0.85 : 0.70) ? under + 1 : 0
        if over > 60, step < (temporal ? Self.last : Self.last - 1) {
            if sinceRelief < 1800 { patience = min(patience * 2, 7200) } else { patience = 240 }
            step += 1; over = 0; under = 0
            if step == Self.last { temporalLoad = load; swap = nil }
            return true
        }
        if step > 0, under > patience { step -= 1; over = 0; under = 0; sinceRelief = 0; return true }
        return false
    }
}

/// Subpixel sample positions in -0.5...0.5.
enum JitterSequence {
    static let length = 32
    static func offset(_ frame: Int) -> Vec2 { Vec2(halton(frame % length + 1, 2), halton(frame % length + 1, 3)) - 0.5 }
    private static func halton(_ index: Int, _ base: Int) -> Float {
        var f: Float = 1, r: Float = 0, i = index
        while i > 0 { f /= Float(base); r += f * Float(i % base); i /= base }
        return r
    }
}
