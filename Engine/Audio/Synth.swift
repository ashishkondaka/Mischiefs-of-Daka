import Foundation

// Offline synthesis toolkit. Everything here is nonisolated and pure so sounds can be rendered on background threads.

/// sin(2 * pi * turns), branch-free and vectorisable; error below 0.1 %.
@inline(__always) nonisolated func sineTurns(_ turns: Float) -> Float {
    let t = turns - turns.rounded(.down) - 0.5, y = t * (8 - 16 * abs(t))
    return -(0.775 * y + 0.225 * y * abs(y))
}

nonisolated func hertz(midi: Float) -> Float { 440 * exp2((midi - 69) / 12) }

nonisolated struct ToneNoise {
    private var state: UInt32
    init(_ seed: Int) { state = UInt32(truncatingIfNeeded: seed &* 2_654_435_761) | 1 }
    /// White noise in -1...1.
    @inline(__always) mutating func next() -> Float {
        state ^= state << 13; state ^= state >> 17; state ^= state << 5
        return Float(Int32(bitPattern: state)) * (1 / 2_147_483_648)
    }
    mutating func range(_ a: Float, _ b: Float) -> Float { a + (b - a) * (next() * 0.5 + 0.5) }
}

/// Attack, exponential decay (time constant) and a release that always lands on zero at the end of the note.
nonisolated struct ToneEnvelope {
    var attack: Float = 0.004, decay: Float = .infinity, release: Float = 0.02
    static func hit(_ decay: Float, attack: Float = 0.002) -> Self { Self(attack: attack, decay: decay, release: 0.02) }
    static func hold(_ attack: Float, _ release: Float) -> Self { Self(attack: attack, decay: .infinity, release: release) }
}

nonisolated struct Vibrato { var rate: Float = 5.2, depth: Float = 0, delay: Float = 0.15 }   // depth in semitones

nonisolated struct TonePartial {
    var ratio: Float, gain: Float, decay: Float = 1   // decay multiplies the envelope's time constant
    static let pure = [TonePartial(ratio: 1, gain: 1)]
    static let round = [TonePartial(ratio: 1, gain: 1), TonePartial(ratio: 2, gain: 0.22), TonePartial(ratio: 3, gain: 0.08)]
    static let hollow = [TonePartial(ratio: 1, gain: 1), TonePartial(ratio: 3, gain: 0.28), TonePartial(ratio: 5, gain: 0.10)]
    static let marimba = [TonePartial(ratio: 1, gain: 1), TonePartial(ratio: 3.93, gain: 0.30, decay: 0.28), TonePartial(ratio: 9.4, gain: 0.10, decay: 0.10)]
    static let bell = [TonePartial(ratio: 0.5, gain: 0.30, decay: 1.3), TonePartial(ratio: 1, gain: 0.9), TonePartial(ratio: 1.19, gain: 0.22, decay: 0.8),
                       TonePartial(ratio: 2, gain: 0.5, decay: 0.6), TonePartial(ratio: 2.74, gain: 0.26, decay: 0.42), TonePartial(ratio: 4.07, gain: 0.16, decay: 0.25)]
    static let glass = [TonePartial(ratio: 1, gain: 1), TonePartial(ratio: 2.76, gain: 0.34, decay: 0.45), TonePartial(ratio: 5.4, gain: 0.16, decay: 0.22)]
    static let growl = [TonePartial(ratio: 1, gain: 1), TonePartial(ratio: 2, gain: 0.7), TonePartial(ratio: 3, gain: 0.55), TonePartial(ratio: 4.02, gain: 0.35), TonePartial(ratio: 5.05, gain: 0.22), TonePartial(ratio: 7.1, gain: 0.12)]
}

/// One band-limited cycle built from harmonic amplitudes, for pads, strings and voices.
nonisolated struct Wavetable {
    static let size = 1024
    private(set) var cycle: [Float]
    init(_ amplitude: (Int) -> Float, harmonics: Int) {
        cycle = [Float](repeating: 0, count: Self.size + 1)
        for h in 1...max(harmonics, 1) {
            let a = amplitude(h); if abs(a) < 1e-4 { continue }
            let offset = Float((h * h * 37) % 100) / 100              // scattered phases keep the crest factor low
            for i in 0..<Self.size { cycle[i] += a * sineTurns(Float(h * i % Self.size) / Float(Self.size) + offset) }
        }
        let peak = cycle.reduce(0) { max($0, abs($1)) }
        if peak > 0 { for i in cycle.indices { cycle[i] /= peak } }
        cycle[Self.size] = cycle[0]
    }
    /// Harmonics that stay below `ceiling` Hz.
    private static func count(_ f: Float, _ ceiling: Float) -> Int { max(1, min(40, Int(ceiling / f))) }
    static func strings(_ f: Float) -> Wavetable { Wavetable({ 1 / (Float($0) * (1 + Float($0) * f / 2600)) }, harmonics: count(f, 7000)) }
    static func pad(_ f: Float) -> Wavetable { Wavetable({ 1 / (Float($0) * (1 + pow(Float($0) * f / 900, 2))) }, harmonics: count(f, 4000)) }
    /// Harmonics shaped by the resonances of an open "ah" to closed "oo" vowel.
    static func choir(_ f: Float, open: Float) -> Wavetable {
        let formants: [(Float, Float, Float)] = [(340 + 360 * open, 110, 1), (780 + 380 * open, 130, 0.55), (2500, 260, 0.10 + 0.08 * open)]
        return Wavetable({ h in
            let hz = Float(h) * f
            return formants.reduce(0.10 / Float(h)) { $0 + $1.2 * exp(-pow((hz - $1.0) / ($1.1 * 1.7), 2)) }
        }, harmonics: count(f, 3600))
    }
}

/// Mono scratch buffer that instruments draw into. Times are seconds, `gain` is roughly peak level.
nonisolated struct ToneCanvas {
    enum Filter { case low, band, high }
    let rate: Float
    private(set) var samples: [Float]

    init(rate: Float, seconds: Float) { self.rate = rate; samples = [Float](repeating: 0, count: Int(rate * seconds)) }
    /// Clears and resizes while keeping storage.
    mutating func reset(seconds: Float) {
        samples.removeAll(keepingCapacity: true)
        samples.append(contentsOf: repeatElement(0, count: Int(rate * seconds)))
    }

    /// Calls `body(sampleOffset, seconds, envelope)` over a note and adds what it returns.
    @inline(__always) private mutating func render(_ at: Float, _ length: Float, _ env: ToneEnvelope, _ gain: Float, _ body: (Float, Float) -> Float) {
        let start = Int(at * rate), end = min(start + Int(length * rate), samples.count)
        guard start >= 0, end > start else { return }
        let inv = 1 / rate, fall = env.decay.isFinite ? exp(-inv / env.decay) : 1
        let attack = 1 / max(env.attack, inv), release = 1 / max(env.release, inv), last = Float(end - start) * inv
        samples.withUnsafeMutableBufferPointer { out in
            var level = gain
            for i in start..<end {
                let t = Float(i - start) * inv
                out[i] += body(t, inv) * level * min(1, t * attack) * min(1, (last - t) * release)
                level *= fall
            }
        }
    }

    /// Additive tone, optionally gliding from `f` to `to` over `sweep` seconds.
    mutating func tone(_ at: Float, _ length: Float, _ f: Float, to: Float? = nil, sweep: Float? = nil, _ partials: [TonePartial] = TonePartial.pure,
                       env: ToneEnvelope = ToneEnvelope(), vibrato: Vibrato = Vibrato(), gain: Float) {
        let sweepTime = sweep ?? length, octaves = to.map { log2($0 / f) } ?? 0
        for p in partials where max(f, to ?? f) * p.ratio < rate * 0.45 {
            var e = env; e.decay *= p.decay
            var phase: Float = 0
            let wobble = vibrato.depth / 12, moving = octaves != 0 || wobble != 0
            var step = f * p.ratio / rate
            let base = step
            var tick = 0
            render(at, length, e, gain * p.gain) { t, _ in
                if moving && tick & 15 == 0 {                       // pitch at control rate
                    let bend = octaves * min(t / sweepTime, 1) + wobble * min(max(t - vibrato.delay, 0) * 4, 1) * sineTurns(t * vibrato.rate)
                    step = base * exp2(bend)
                }
                tick += 1
                phase += step; if phase >= 1 { phase -= 1 }
                return sineTurns(phase)
            }
        }
    }

    /// Two-operator FM; `index` fades with its own time constant, which gives struck and breathy timbres.
    mutating func fm(_ at: Float, _ length: Float, _ f: Float, to: Float? = nil, ratio: Float, index: Float, indexDecay: Float, env: ToneEnvelope, gain: Float) {
        var phase: Float = 0, mod: Float = 0, depth = index / (2 * .pi)
        let fall = exp(-1 / (rate * indexDecay)), bend = to.map { pow($0 / f, 1 / (length * rate)) } ?? 1
        var step = f / rate
        render(at, length, env, gain) { _, _ in
            step *= bend; depth *= fall
            phase += step; if phase >= 1 { phase -= 1 }
            mod += step * ratio; if mod >= 1 { mod -= mod.rounded(.down) }
            return sineTurns(phase + depth * sineTurns(mod))
        }
    }

    /// White noise through a state-variable filter whose cutoff glides from `f` to `to`.
    mutating func noise(_ at: Float, _ length: Float, _ filter: Filter, _ f: Float, to: Float? = nil, q: Float = 0.8, env: ToneEnvelope, seed: Int, gain: Float) {
        var source = ToneNoise(seed), s1: Float = 0, s2: Float = 0, tick = 0
        var g: Float = 0, a1: Float = 0
        let k = 1 / q, octaves = to.map { log2($0 / f) } ?? 0, limit = rate * 0.45, makeup = filter == .band ? k : 1
        render(at, length, env, gain) { t, inv in
            if tick & 31 == 0 {
                g = tan(.pi * min(f * exp2(octaves * t / length), limit) * inv)
                a1 = 1 / (1 + g * (g + k))
            }
            tick += 1
            let x = source.next(), v3 = x - s2, v1 = a1 * (s1 + g * v3), v2 = s2 + g * v1
            s1 = 2 * v1 - s1; s2 = 2 * v2 - s2
            return switch filter { case .low: v2; case .band: v1 * makeup; case .high: x - k * v1 - v2 }
        }
    }

    /// Karplus-Strong string. `tone` 0 (dark, felt) ... 1 (bright, steel).
    mutating func pluck(_ at: Float, _ length: Float, _ f: Float, tone: Float, sustain: Float, seed: Int, gain: Float) {
        let period = rate / f, blend = 0.5 - 0.42 * tone            // averaging filter delays by `blend` samples
        let whole = max(2, Int(period - blend - 0.1)), fraction = period - blend - Float(whole)
        let tune = (1 - fraction) / (1 + fraction), loss = pow(0.001, 1 / (f * sustain))
        var source = ToneNoise(seed), smooth: Float = 0, line = [Float](repeating: 0, count: whole)
        let soft = 0.15 + 0.6 * tone
        for i in line.indices { smooth += (source.next() - smooth) * soft; line[i] = smooth }
        let mean = line.reduce(0, +) / Float(whole)
        let peak = line.reduce(1e-3) { max($0, abs($1 - mean)) }
        for i in line.indices { line[i] = (line[i] - mean) / peak }
        var index = 0, last: Float = 0, apIn: Float = 0, apOut: Float = 0
        line.withUnsafeMutableBufferPointer { line in
            render(at, length, ToneEnvelope(attack: 0.0015, decay: .infinity, release: min(0.12, length * 0.3)), gain) { _, _ in
                let out = line[index]
                let filtered = (out * (1 - blend) + last * blend) * loss
                last = out
                apOut = tune * (filtered - apOut) + apIn; apIn = filtered
                line[index] = apOut
                index += 1; if index == whole { index = 0 }
                return out
            }
        }
    }

    /// Ensemble of slightly detuned wavetable voices (cents).
    mutating func ensemble(_ at: Float, _ length: Float, _ f: Float, _ table: Wavetable, detune: [Float], env: ToneEnvelope, vibrato: Vibrato = Vibrato(), gain: Float) {
        for (v, cents) in detune.enumerated() {
            let base = f * exp2(cents / 1200) / rate, own = vibrato.rate * (1 + 0.07 * Float(v)), lag = Float(v) * 0.31
            var phase = Float(v) * 0.37, step = base, tick = 0
            phase -= phase.rounded(.down)
            table.cycle.withUnsafeBufferPointer { cycle in
                render(at, length, env, gain / Float(detune.count).squareRoot()) { t, _ in
                    if vibrato.depth != 0 && tick & 31 == 0 {
                        step = base * exp2(vibrato.depth / 12 * min(max(t - vibrato.delay, 0) * 3, 1) * sineTurns(t * own + lag))
                    }
                    tick += 1
                    phase += step; if phase >= 1 { phase -= 1 }
                    let x = phase * Float(Wavetable.size), i = Int(x), r = x - Float(i)
                    return cycle[i] + (cycle[i + 1] - cycle[i]) * r
                }
            }
        }
    }

    /// Hand drum: pitched skin with a downward bend plus a slap of noise.
    mutating func drum(_ at: Float, _ f: Float, decay: Float, slap: Float, seed: Int, gain: Float) {
        tone(at, decay * 5, f * 1.7, to: f, sweep: 0.05, [TonePartial(ratio: 1, gain: 1), TonePartial(ratio: 1.59, gain: 0.35, decay: 0.5), TonePartial(ratio: 2.3, gain: 0.14, decay: 0.3)],
             env: .hit(decay, attack: 0.001), gain: gain)
        if slap > 0 { noise(at, 0.09, .band, 1900, to: 900, q: 0.7, env: .hit(0.014, attack: 0.0005), seed: seed, gain: gain * slap) }
    }

    /// Adds quieter, delayed copies of everything drawn so far.
    mutating func echo(_ delay: Float, feedback: Float) {
        let d = Int(delay * rate); guard d > 0, d < samples.count else { return }
        for i in d..<samples.count { samples[i] += samples[i - d] * feedback }
    }

    /// Soft-saturates, removes DC, fades the edges and normalises to `peak`.
    mutating func finish(peak: Float, drive: Float = 1) {
        guard !samples.isEmpty else { return }
        let top = samples.reduce(1e-6) { max($0, abs($1)) }
        for i in samples.indices { samples[i] = tanh(samples[i] / top * drive) }
        let mean = samples.reduce(0, +) / Float(samples.count), edge = min(Int(rate * 0.004), samples.count / 2)
        for i in samples.indices { samples[i] -= mean }
        for i in 0..<edge { let g = Float(i) / Float(edge); samples[i] *= g; samples[samples.count - 1 - i] *= g }
        let level = peak / samples.reduce(1e-6) { max($0, abs($1)) }
        for i in samples.indices { samples[i] *= level }
    }
}

/// Stereo (or mono) loop. Notes that ring past the end wrap to the start, so the seam is inaudible by construction.
nonisolated struct LoopMix {
    private(set) var left: [Float], right: [Float]      // `right` is empty for mono loops
    var count: Int { left.count }
    init(frames: Int, stereo: Bool) { left = [Float](repeating: 0, count: frames); right = stereo ? left : [] }

    /// `echo` repeats the note after `delay` samples, alternating sides.
    mutating func add(_ note: [Float], at start: Int, gain: Float = 1, pan: Float = 0, echo: (delay: Int, feedback: Float, taps: Int) = (0, 0, 0)) {
        var level = gain, side = pan
        for tap in 0...echo.taps {
            let angle = (side + 1) * .pi / 4, offset = start + tap * echo.delay
            Self.accumulate(note, into: &left, at: offset, gain: right.isEmpty ? level : level * cos(angle) * 1.414)
            if !right.isEmpty { Self.accumulate(note, into: &right, at: offset, gain: level * sin(angle) * 1.414) }
            level *= echo.feedback; side = -(side + (side >= 0 ? 0.35 : -0.35)).limited(to: -0.8...0.8)
        }
    }
    private static func accumulate(_ note: [Float], into out: inout [Float], at start: Int, gain: Float) {
        let n = out.count; var position = ((start % n) + n) % n, read = 0
        note.withUnsafeBufferPointer { src in out.withUnsafeMutableBufferPointer { dst in
            while read < src.count {
                let run = min(src.count - read, n - position)
                for i in 0..<run { dst[position + i] += src[read + i] * gain }
                read += run; position = 0
            }
        } }
    }
    /// Removes DC, then scales to the wanted loudness with a soft knee under `ceiling`.
    mutating func master(rms target: Float, ceiling: Float) {
        func removeDC(_ x: inout [Float]) {
            guard !x.isEmpty else { return }
            let mean = x.reduce(0, +) / Float(x.count)
            for i in x.indices { x[i] -= mean }
        }
        func energy(_ x: [Float]) -> Float { x.reduce(0) { $0 + $1 * $1 } }
        removeDC(&left); removeDC(&right)
        let rms = ((energy(left) + energy(right)) / Float(left.count + right.count)).squareRoot()
        let gain = target / max(rms, 1e-6)
        for i in left.indices { left[i] = ceiling * tanh(left[i] * gain / ceiling) }
        for i in right.indices { right[i] = ceiling * tanh(right[i] * gain / ceiling) }
    }
}

nonisolated extension Float {
    func limited(to r: ClosedRange<Float>) -> Float { Swift.min(Swift.max(self, r.lowerBound), r.upperBound) }
}
