import Foundation
import simd

/// Wind and storm over Galehitch, drawn each frame from the clock alone. `fury` falls once Old Bluster is free.
enum HarbourWeather {
    /// 1 inside the harbour, fading out over the last metres to its neighbours.
    static func presence(_ p: Vec3) -> Float { smoothstep01((-464 - p.z) / 14) * smoothstep01((p.z + 712) / 12) }

    static func emit(into s: inout FrameScene, rides: RideMap, clock t: Float, fury: Float) {
        let k = presence(s.camera.target); guard k > 0.01 else { return }
        gusts(&s, t, k * (0.55 + 0.45 * fury)); storm(&s, t, k * fury)
        for (i, w) in rides.wind.enumerated() where w.line.count > 1 { lane(&s, w, UInt64(i), t, k) }
    }

    private static func streak(_ s: inout FrameScene, _ p: Vec3, _ v: Vec3, _ size: Float, _ color: Vec3, _ alpha: Float, stretch: Float = 1) {
        s.particles.append(ParticleInstance(positionSize: Vec4(p, size), color: Vec4(color, alpha), velocityStretch: Vec4(v, stretch), shape: Vec4(Float(ParticleShape.soft.rawValue), 0, 0.6, 0.5)))
    }

    /// Long pale threads and flecks of spray that cross the decks, thicker while a gust passes.
    private static func gusts(_ s: inout FrameScene, _ t: Float, _ k: Float) {
        let gust = 0.35 + 0.65 * smoothstep01(sin(t * 0.55) * 0.7 + sin(t * 0.21 + 2) * 0.5 + 0.2), wind = Vec3(15, 0.6, -5), c = s.camera.target
        for i in 0..<34 {
            let h = Noise.hash(Int32(i), 7, 3), g = Noise.hash(Int32(i), 11, 5), life = 1.5 + h, u = (t / life + g).truncatingRemainder(dividingBy: 1), n = Int32((t / life + g).rounded(.down))
            let o = Vec3(-22, Noise.hash(Int32(i), n, 1) * 9 - 1.5, Noise.hash(Int32(i), n, 2) * 36 - 24)
            let p = c + o + wind * (u * life) + Vec3(0, sin(u * 7 + h * 6) * 0.5, 0)
            streak(&s, p, wind, 0.035 + 0.02 * h, Vec3(1.25, 1.12, 0.92), k * gust * 0.30 * sin(u * .pi), stretch: 2.4)
        }
        for i in 0..<26 {
            let h = Noise.hash(Int32(i), 17, 3), life = 1.1 + 0.8 * h, u = (t / life + h * 7).truncatingRemainder(dividingBy: 1), n = Int32((t / life + h * 7).rounded(.down))
            let p = c + Vec3(-11, Noise.hash(Int32(i), n, 4) * 5, Noise.hash(Int32(i), n, 6) * 20 - 13) + (wind + Vec3(0, -2.4, 0)) * (u * life)
            streak(&s, p, wind, 0.022, Vec3(1.5, 1.5, 1.55), k * gust * 0.55 * sin(u * .pi), stretch: 0.5)
        }
    }

    /// The air itself shows where it will carry a skiff: threads of spray winding round the lane, and storm birds that ride in it.
    private static func lane(_ s: inout FrameScene, _ w: RideArea, _ n: UInt64, _ t: Float, _ k: Float) {
        let eye = s.camera.target, last = w.line.count - 1
        guard w.line.contains(where: { simd_distance_squared($0, eye) < 75 * 75 }) else { return }
        func at(_ u: Float) -> (p: Vec3, f: Vec3) { let x = clamp(u, 0, 0.9999) * Float(last), i = Int(x); return (lerp(w.line[i], w.line[i + 1], x - Float(i)), (w.line[i + 1] - w.line[i]).unit) }
        let length = zip(w.line, w.line.dropFirst()).reduce(Float(0)) { $0 + simd_distance($1.0, $1.1) }, pace = 17 / length, count = min(Int(length * 1.1), 70)
        for i in 0..<count {
            let h = Noise.hash(Int32(i), 23, Int32(n)), u = (t * pace * (0.8 + 0.4 * h) + Float(i) / Float(count)).truncatingRemainder(dividingBy: 1), (p, f) = at(u)
            guard simd_distance_squared(p, eye) < 70 * 70 else { continue }
            let a = h * 6.28 + u * length * 0.16, r = simd_cross(f, .up).unit, wide = w.radius * (0.35 + 0.5 * Noise.hash(Int32(i), 29, 2))
            streak(&s, p + r * (cos(a) * wide) + Vec3(0, sin(a) * wide * 0.55 + 1.1, 0), f * 17, 0.055, Vec3(1.15, 1.45, 1.55), k * 0.5 * sin(u * .pi), stretch: 2.0)
        }
        for i in 0..<3 {
            let h = Noise.hash(Int32(i), 31, Int32(n)), u = (t * pace * 0.62 + h).truncatingRemainder(dividingBy: 1), (p, f) = at(u), side = simd_cross(f, .up).unit, a = t * 0.7 + h * 9
            let q = p + side * (cos(a) * (2.6 + 2 * h)) + Vec3(0, 2.4 + 1.3 * sin(a * 1.3) + 2 * h, 0)
            s.instances.append(RenderInstance(mesh: .ternGliding, transform: .translation(q) * .rotY(yawOf(f) + 0.25 * sin(a)) * .rotZ(0.35 * sin(a * 1.1)) * .scale(1.25 * smoothstep01(sin(u * .pi) * 6)), key: 8_600_000 + n * 8 + UInt64(i)))
        }
    }

    /// Lightning far out over the clouds: a glow, now and then a bolt, and the decks turn pale for a moment.
    private static func storm(_ s: inout FrameScene, _ t: Float, _ k: Float) {
        let span: Float = 6.5, n = Int32((t / span).rounded(.down)), age = t - Float(n) * span - 2.5 * Noise.hash(n, 1, 9)
        guard age > 0, age < 0.75, Noise.hash(n, 2, 9) > 0.22 else { return }
        let f = (exp(-age * 9) + 0.8 * exp(-abs(age - 0.22) * 22)) * k, a = (Noise.hash(n, 3, 9) - 0.5) * 2.4, far: Float = 170
        let foot = Vec3(s.camera.target.x + sin(a) * far, 6, s.camera.target.z - cos(a) * far), blue = Vec3(1.6, 2.0, 3.0)
        s.sprite(.soft, at: foot + Vec3(0, 66, 0), size: 62, color: blue * 1.2, alpha: 0.42 * f); s.sprite(.soft, at: foot + Vec3(0, 38, 0), size: 26, color: blue * 1.8, alpha: 0.35 * f)
        if age < 0.36, Noise.hash(n, 4, 9) > 0.35 {
            let side = Vec3(cos(a), 0, sin(a)); var p = foot + Vec3(0, 74, 0)
            for i in 0..<13 {
                let q = p + side * ((Noise.hash(n, Int32(i), 12) - 0.5) * 9) - Vec3(0, 5.6, 0)
                for j in 0..<5 { s.sprite(.soft, at: lerp(p, q, Float(j) / 5), size: 0.95 - 0.045 * Float(i), color: Vec3(9, 10, 14), alpha: f) }
                p = q
            }
        }
        s.look.ambientSky += Vec3(0.30, 0.36, 0.50) * f * 0.55; s.look.skyZenith += Vec3(0.10, 0.13, 0.20) * f
    }
}
