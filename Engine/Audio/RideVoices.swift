import AVFoundation
import simd

/// Loops that sound for as long as Daka rides: the wind in his ears, the ride itself, and what rolls underneath.
nonisolated struct RideLoops: Sendable {
    let wind: AudioClip, kinds: [AudioClip], ground: AudioClip

    @concurrent static func render() async -> RideLoops? {
        let kinds = (0..<4).compactMap { loop(voice($0)) }
        guard kinds.count == 4, let wind = loop(air()), let ground = loop(rolling()) else { return nil }
        return RideLoops(wind: wind, kinds: kinds, ground: ground)
    }

    private static let rate = SoundRecipe.rate, length: Float = 2, blend: Float = 0.25
    /// Folds the tail over the start, so the end runs into the beginning without a seam.
    private static func loop(_ c: ToneCanvas) -> AudioClip? {
        let n = Int(rate * length), f = Int(rate * blend); var s = Array(c.samples.prefix(n + f))
        guard s.count == n + f else { return nil }
        for i in 0..<f { let t = Float(i) / Float(f) * .pi / 2; s[i] = s[i] * sin(t) + s[n + i] * cos(t) }
        let top = s.prefix(n).reduce(1e-6) { max($0, abs($1)) }
        return AudioClip(left: s.prefix(n).map { $0 / top * 0.8 }, rate: Double(rate))
    }
    private static var blank: ToneCanvas { ToneCanvas(rate: rate, seconds: length + blend) }
    private static let on = ToneEnvelope.hold(0.001, 0.001)

    private static func air() -> ToneCanvas {
        var c = blank; let t = length + blend
        c.noise(0, t, .band, 420, q: 0.7, env: on, seed: 71, gain: 0.55); c.noise(0, t, .band, 1500, q: 0.9, env: on, seed: 72, gain: 0.18); c.noise(0, t, .low, 180, q: 0.7, env: on, seed: 73, gain: 0.5)
        return c
    }
    private static func rolling() -> ToneCanvas {
        var c = blank, r = ToneNoise(911); let t = length + blend
        c.noise(0, t, .low, 260, q: 0.8, env: on, seed: 81, gain: 0.8); c.noise(0, t, .band, 900, q: 0.8, env: on, seed: 82, gain: 0.16)
        for i in 0..<34 { c.noise(r.range(0, t - 0.06), 0.05, .band, r.range(500, 1900), q: 1.2, env: .hit(0.008, attack: 0.001), seed: 900 + i, gain: r.range(0.1, 0.35)) }      // grit
        return c
    }
    private static func voice(_ kind: Int) -> ToneCanvas {
        var c = blank; let t = length + blend
        switch kind {
        case 0:                                      // wooden cogs: a dry tick, every fourth a little darker, over a chain's whisper
            for i in 0..<Int(t * 16) { let at = Float(i) / 16; if at < t - 0.05 { c.tone(at, 0.04, i % 4 == 0 ? 880 : 1180, TonePartial.marimba, env: .hit(0.006, attack: 0.0006), gain: i % 4 == 0 ? 0.42 : 0.30) } }
            c.noise(0, t, .band, 3100, q: 1.4, env: on, seed: 61, gain: 0.05)
        case 1:                                      // three coils a fifth apart, each beating slowly against itself
            for (f, g) in [(Float(98), Float(0.42)), (98.5, 0.42), (147, 0.22), (147.5, 0.22), (294, 0.07), (588, 0.03)] { c.tone(0, t, f, TonePartial.hollow, env: on, gain: g) }
            c.noise(0, t, .band, 2400, q: 2.5, env: on, seed: 62, gain: 0.035)
        case 2:                                      // timber and canvas
            c.noise(0, t, .low, 210, q: 0.8, env: on, seed: 63, gain: 0.5)
            for i in 0..<Int(t * 7) { c.noise(Float(i) / 7, 0.13, .band, i % 3 == 0 ? 520 : 760, to: 380, q: 0.9, env: .hit(0.035, attack: 0.012), seed: 640 + i, gain: 0.34) }
            c.tone(0.6, 0.35, 210, to: 236, TonePartial.growl, env: ToneEnvelope(attack: 0.12, decay: .infinity, release: 0.15), gain: 0.05); c.tone(1.5, 0.28, 188, to: 176, TonePartial.growl, env: ToneEnvelope(attack: 0.10, decay: .infinity, release: 0.12), gain: 0.05)
        default:                                     // copper runners on ice, harness bells far off
            c.noise(0, t, .band, 2900, q: 0.9, env: on, seed: 65, gain: 0.24); c.noise(0, t, .band, 5600, q: 1.2, env: on, seed: 66, gain: 0.12); c.noise(0, t, .low, 190, q: 0.7, env: on, seed: 67, gain: 0.35)
            for i in 0..<9 { let at = Float(i) * 0.25; if at < t - 0.3 { c.tone(at, 0.28, i % 2 == 0 ? 2637 : 2349, TonePartial.glass, env: .hit(0.05), gain: 0.05) } }
        }
        return c
    }
}

/// Mixes the ride loops by speed, ground and boost. Silent and stopped when nobody rides.
final class RideVoices {
    var loops: RideLoops?
    private var kind: Int?, on = [false, false, false], level = [Float](repeating: 0, count: 3), pitch: [Float] = [1, 1, 1]

    func forget() { on = [false, false, false]; level = [0, 0, 0] }

    func update(_ s: RideSound?, graph: AudioGraph, dt: Float) {
        guard let loops else { return }
        let pace = s.map { clamp($0.speed / 15, 0, 1.7) } ?? 0, boost: Float = s?.boost == true ? 1 : 0
        var goal: [Float] = [0, 0, 0], tune: [Float] = [0.75 + 0.45 * pace, 1, 0.55 + 0.6 * pace]
        if let s {
            let touch: Float = s.grounded ? 1 : 0, still = 1 - smoothstep01(pace * 4)
            goal[0] = 0.02 + 0.30 * smoothstep01((pace - 0.35) / 1.1) + 0.10 * boost
            switch s.kind {
            case .bike: goal[1] = (1 - still) * 0.20 * (touch > 0 ? 1 : 0.6); tune[1] = 0.35 + 0.75 * pace; goal[2] = touch * 0.34 * min(pace, 1)
            case .hoverboard: goal[1] = 0.17 + 0.08 * pace + 0.10 * boost; tune[1] = 0.86 + 0.34 * pace + 0.12 * boost + (s.surface == .rail ? 0.25 : 0)
            case .skiff: goal[1] = 0.08 + 0.22 * min(pace, 1.2); tune[1] = 0.7 + 0.45 * pace; goal[2] = touch * 0.26 * min(pace, 1)
            case .sled: goal[1] = touch * 0.30 * min(pace, 1.3) + (s.sliding ? 0.16 : 0); tune[1] = 0.65 + 0.40 * pace
            }
            let rough: Float = switch s.surface { case .earth, .grass: 0.8; case .boards: 1.15; case .stone: 0.75; case .metal: 0.7; case .snow, .ice: 0.4; default: 0 }
            goal[2] *= rough
        }
        if let k = s?.kind.rawValue, k != kind { if level[1] < 0.02 || kind == nil { if on[1] { graph.ride[1].stop(); on[1] = false }; kind = k } else { goal[1] = 0 } }
        for i in 0..<3 {
            level[i] = damp(level[i], goal[i], goal[i] > level[i] ? 9 : 6, dt); pitch[i] = damp(pitch[i], tune[i], 8, dt)
            if goal[i] > 0, !on[i], let k = kind { graph.loop(graph.ride[i], i == 0 ? loops.wind : i == 1 ? loops.kinds[k] : loops.ground); on[i] = true }
            guard on[i] else { continue }
            graph.ride[i].volume = level[i]; graph.ridePitch[i].rate = clamp(pitch[i], 0.3, 2)
            if goal[i] == 0, level[i] < 0.003 { graph.ride[i].stop(); on[i] = false; level[i] = 0 }
        }
    }
}
