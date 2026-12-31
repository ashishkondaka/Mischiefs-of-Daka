import Foundation
import simd

// Conventions: right-handed, +Y up, metres, radians. Yaw 0 faces -Z; positive yaw turns left (CCW from above).
typealias Vec2 = SIMD2<Float>
typealias Vec3 = SIMD3<Float>
typealias Vec4 = SIMD4<Float>

nonisolated extension SIMD3 where Scalar == Float {
    static let up = Vec3(0, 1, 0)
    var xz: Vec2 { Vec2(x, z) }
    var flat: Vec3 { Vec3(x, 0, z) }
    var length: Float { simd_length(self) }
    /// Zero-safe normalise.
    var unit: Vec3 { let l = simd_length(self); return l > 1e-6 ? self / l : .zero }
}
nonisolated extension SIMD4 where Scalar == Float {
    var xyz: Vec3 { Vec3(x, y, z) }
    init(_ v: Vec3, _ w: Float) { self.init(v.x, v.y, v.z, w) }
}

nonisolated func clamp(_ x: Float, _ a: Float, _ b: Float) -> Float { min(max(x, a), b) }
nonisolated func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
nonisolated func lerp(_ a: Vec3, _ b: Vec3, _ t: Float) -> Vec3 { a + (b - a) * t }
nonisolated func lerp(_ a: Vec2, _ b: Vec2, _ t: Float) -> Vec2 { a + (b - a) * t }
nonisolated func smoothstep01(_ x: Float) -> Float { let t = clamp(x, 0, 1); return t * t * (3 - 2 * t) }
/// Frame-rate independent exponential approach. `rate` is per second.
nonisolated func damp(_ a: Float, _ b: Float, _ rate: Float, _ dt: Float) -> Float { lerp(a, b, 1 - exp(-rate * dt)) }
nonisolated func damp(_ a: Vec3, _ b: Vec3, _ rate: Float, _ dt: Float) -> Vec3 { lerp(a, b, 1 - exp(-rate * dt)) }
nonisolated func wrapAngle(_ a: Float) -> Float { var r = fmodf(a + .pi, 2 * .pi); if r < 0 { r += 2 * .pi }; return r - .pi }
nonisolated func dampAngle(_ a: Float, _ b: Float, _ rate: Float, _ dt: Float) -> Float { a + wrapAngle(b - a) * (1 - exp(-rate * dt)) }
nonisolated func yawForward(_ yaw: Float) -> Vec3 { Vec3(-sin(yaw), 0, -cos(yaw)) }
nonisolated func yawRight(_ yaw: Float) -> Vec3 { Vec3(cos(yaw), 0, -sin(yaw)) }
/// Yaw such that yawForward(yaw) == dir (flattened).
nonisolated func yawOf(_ dir: Vec3) -> Float { atan2(-dir.x, -dir.z) }

nonisolated extension simd_float4x4 {
    static let identity = matrix_identity_float4x4
    static func translation(_ t: Vec3) -> simd_float4x4 { var m = identity; m.columns.3 = Vec4(t, 1); return m }
    static func scale(_ s: Vec3) -> simd_float4x4 { simd_float4x4(diagonal: Vec4(s, 1)) }
    static func scale(_ s: Float) -> simd_float4x4 { scale(Vec3(repeating: s)) }
    static func rotation(_ angle: Float, _ axis: Vec3) -> simd_float4x4 { simd_float4x4(simd_quatf(angle: angle, axis: simd_normalize(axis))) }
    static func rotX(_ a: Float) -> simd_float4x4 { rotation(a, Vec3(1, 0, 0)) }
    static func rotY(_ a: Float) -> simd_float4x4 { rotation(a, Vec3(0, 1, 0)) }
    static func rotZ(_ a: Float) -> simd_float4x4 { rotation(a, Vec3(0, 0, 1)) }
    static func trs(_ t: Vec3, yaw: Float = 0, scale s: Vec3 = Vec3(repeating: 1)) -> simd_float4x4 { translation(t) * rotY(yaw) * scale(s) }
    /// Rotates +Y onto `n` (for placing things on slopes).
    static func alignUp(_ n: Vec3) -> simd_float4x4 { simd_float4x4(simd_quatf(from: .up, to: simd_normalize(n))) }
    var position: Vec3 { columns.3.xyz }
    func point(_ p: Vec3) -> Vec3 { (self * Vec4(p, 1)).xyz }
    func direction(_ d: Vec3) -> Vec3 { (self * Vec4(d, 0)).xyz }

    static func lookAt(eye: Vec3, target: Vec3, up: Vec3 = .up) -> simd_float4x4 {
        let z = (eye - target).unit, x = simd_cross(up, z).unit, y = simd_cross(z, x)
        return simd_float4x4(columns: (Vec4(x.x, y.x, z.x, 0), Vec4(x.y, y.y, z.y, 0), Vec4(x.z, y.z, z.z, 0),
                                       Vec4(-simd_dot(x, eye), -simd_dot(y, eye), -simd_dot(z, eye), 1)))
    }
    /// Reverse-Z perspective: near plane -> depth 1, far plane -> depth 0. Clear depth to 0, compare .greater.
    static func perspectiveReverseZ(fovY: Float, aspect: Float, near: Float, far: Float) -> simd_float4x4 {
        let y = 1 / tan(fovY * 0.5), x = y / aspect
        return simd_float4x4(columns: (Vec4(x, 0, 0, 0), Vec4(0, y, 0, 0), Vec4(0, 0, near / (far - near), -1), Vec4(0, 0, far * near / (far - near), 0)))
    }
    /// Standard-Z orthographic (0 at near, 1 at far), for shadows.
    static func ortho(halfWidth w: Float, halfHeight h: Float, near: Float, far: Float) -> simd_float4x4 {
        simd_float4x4(columns: (Vec4(1 / w, 0, 0, 0), Vec4(0, 1 / h, 0, 0), Vec4(0, 0, 1 / (near - far), 0), Vec4(0, 0, near / (near - far), 1)))
    }
}

/// Deterministic RNG so levels and effects are reproducible.
nonisolated struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Float { Float(next() >> 40) / Float(1 << 24) }
    mutating func range(_ a: Float, _ b: Float) -> Float { a + (b - a) * unit() }
    mutating func inSphere() -> Vec3 {
        while true { let v = Vec3(range(-1, 1), range(-1, 1), range(-1, 1)); if simd_length_squared(v) <= 1 { return v } }
    }
}

nonisolated enum Noise {
    static func hash(_ x: Int32, _ y: Int32, _ z: Int32) -> Float {
        var h = UInt32(bitPattern: x) &* 374761393 &+ UInt32(bitPattern: y) &* 668265263 &+ UInt32(bitPattern: z) &* 2147483647
        h = (h ^ (h >> 13)) &* 1274126177
        return Float((h ^ (h >> 16)) & 0xFFFFFF) / Float(0xFFFFFF)
    }
    /// Smooth value noise in -1...1.
    static func value(_ p: Vec3) -> Float {
        let f = floor(p), u = p - f, s = u * u * (3 - 2 * u)
        let i = SIMD3<Int32>(Int32(f.x), Int32(f.y), Int32(f.z))
        func c(_ a: Int32, _ b: Int32, _ d: Int32) -> Float { hash(i.x &+ a, i.y &+ b, i.z &+ d) }
        let x00 = lerp(c(0, 0, 0), c(1, 0, 0), s.x), x10 = lerp(c(0, 1, 0), c(1, 1, 0), s.x)
        let x01 = lerp(c(0, 0, 1), c(1, 0, 1), s.x), x11 = lerp(c(0, 1, 1), c(1, 1, 1), s.x)
        return lerp(lerp(x00, x10, s.y), lerp(x01, x11, s.y), s.z) * 2 - 1
    }
    static func fbm(_ p: Vec3, octaves: Int = 4) -> Float {
        var a: Float = 0.5, q = p, r: Float = 0
        for _ in 0..<octaves { r += a * value(q); q = q * 2.03 + 17.1; a *= 0.5 }
        return r
    }
}
