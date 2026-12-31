import simd

/// How a struck body looks from the instant of the blow until its own spring has taken over: pressed flat, bent and shivering along the blow.
/// Only drawing reads it, so place, state and timing stay what they are. It follows a fixed curve in seconds since the blow and therefore
/// looks the same at 60 and at 120 Hz; during a freeze-frame it is the only thing about the foe that goes on.
struct Jolt {
    private var way = Vec3.zero, force: Float = 0, age: Float = 0, loose: Float = 0, calm = false, fresh = false
    private static let release: Float = 0.09

    /// `force` 1 suits a light blow on a small Gloam. `calm` leaves only the squash.
    mutating func strike(along d: Vec3, force f: Float, calm c: Bool) { way = d.flat.unit; force = f; age = 0; loose = 0; calm = c; fresh = true }
    /// Time passing inside a freeze-frame.
    mutating func hold(_ dt: Float) { if force > 0 { age += dt; fresh = false } }
    /// Time passing outside it: the jolt gives way to the body's own motion.
    mutating func run(_ dt: Float) {
        guard force > 0 else { return }
        if fresh { fresh = false; return }          // the rest of the step of the blow itself, long or short
        loose += dt; age += dt
        if loose >= Self.release { force = 0 }
    }

    private var weight: Float { force * smoothstep01(age / 0.02) * (1 - smoothstep01(loose / Self.release)) }
    /// Fifteen shakes a second, dying down.
    private var shake: Float { calm ? 0 : exp(-5 * age) * sin(age * 30 * .pi) }
    /// Where the body is drawn, seen from where it is.
    var shift: Vec3 { calm || force == 0 ? .zero : way * (weight * (0.028 + 0.05 * shake)) }
    /// The body's own squash or this one, whichever presses harder.
    func squash(_ own: Float) -> Float { force == 0 ? own : min(own, -weight * (0.19 + 0.05 * shake)) }
    /// The body's own bend away from the blow, made up to at least this one's.
    func lean(_ own: Vec3) -> Vec3 { calm || force == 0 ? own : own + way * max(0, weight * (0.16 + 0.05 * shake) - simd_dot(own, way)) }
}

extension EnemySystem {
    /// A freeze-frame holds everybody still except for the shiver of whoever was struck.
    func shiver(_ dt: Float) {
        for e in enemies where e.visible { e.jolt.hold(dt) }
        for g in guardians { g.shiver(dt) }
        boss?.shiver(dt)
    }
}
