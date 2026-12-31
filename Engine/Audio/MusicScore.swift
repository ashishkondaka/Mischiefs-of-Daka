import Foundation

/// The four worlds, each with its own band: a village waltz, a city that hums a song it cannot finish, harbour pipes, and glass. Original music, stored as chord charts and melodies and performed by `Synth`.
/// All keys share the G major pentatonic (G A B D E), so pitched sound effects are always in tune with the music.
nonisolated enum MusicScore {
    static let rate: Float = 24_000

    struct Song: Sendable {
        var bpm: Float, beatsPerBar: Int
        var chords: [String]                 // one per bar: bass note, then the voicing
        var melody: [String]                 // one per bar: "note:beats", "-" rests
        var beatFrames: Int { Int((MusicScore.rate * 60 / bpm).rounded()) }
        var beat: Float { Float(beatFrames) / MusicScore.rate }
        var frames: Int { beatFrames * beatsPerBar * chords.count }
        func start(bar: Int, beat b: Float) -> Int { Int(Float(beatFrames) * (Float(bar * beatsPerBar) + b)) }
    }
    struct Note { var midi: Float, start: Float, beats: Float }   // start in beats from the bar line

    /// Steady loop (stereo) and the percussion + bass layer that fades in with danger (mono). Same length, same bars.
    struct Theme: Sendable { var calm: LoopMix, tension: LoopMix }

    static func perform(region: Int) -> Theme {
        switch region { case 0: village(); case 1: city(); case 2: harbour(); default: observatory() }
    }

    // MARK: Notation

    static func midi(_ name: Substring) -> Float? {
        let steps: [Character: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
        guard let letter = name.first, let step = steps[letter], let octave = name.last?.wholeNumberValue else { return nil }
        return Float(12 * (octave + 1) + step + (name.contains("#") ? 1 : 0) - (name.contains("b") ? 1 : 0))
    }
    static func chord(_ s: String) -> [Float] { s.split(separator: " ").compactMap(midi) }
    static func line(_ s: String) -> [Note] {
        var at: Float = 0, out: [Note] = []
        for token in s.split(separator: " ") {
            let parts = token.split(separator: ":"), beats = parts.count > 1 ? Float(parts[1]) ?? 1 : 1
            if let m = midi(parts[0]) { out.append(Note(midi: m, start: at, beats: beats)) }
            at += beats
        }
        return out
    }

    // MARK: Leitmotifs

    /// Daka: a rising third that thinks better of it and tries again. It opens the village waltz and turns up, quieter, wherever things look bad.
    static let wickTune = "B4:1.5 C5:.5 D5:1 A4:2"
    /// Hush: five notes going down the stairs. The city only ever gets four of them out before it starts again.
    static let hushTune = "E5:1 D5:1 B4:1 A4:1 B4:2"

    /// Lays a tune over the bars of a song, starting anywhere, sung by whoever `voice` is.
    private static func weave(_ tune: String, into mix: inout LoopMix, _ song: Song, bar: Int, beat: Float = 0, shift: Float = 0, stretch: Float = 1, gain: Float, pan: Float, echo: Float = 0.3,
                              voice: (inout ToneCanvas, Float, Float) -> Void) {
        var note = ToneCanvas(rate: rate, seconds: 4)
        for n in line(tune) {
            voice(&note, n.midi + shift, n.beats * stretch * song.beat)
            mix.add(note.samples, at: song.start(bar: bar, beat: beat + n.start * stretch), gain: gain, pan: pan, echo: (song.beatFrames, echo, 2))
        }
    }
    /// Somebody humming in the next room.
    private static func hum(_ note: inout ToneCanvas, _ midi: Float, _ seconds: Float) {
        let f = hertz(midi: midi), length = seconds + 0.35
        note.reset(seconds: length)
        note.ensemble(0, length, f, .choir(f, open: 0.2), detune: [-7, 6], env: .hold(0.10, 0.32), vibrato: Vibrato(rate: 4.7, depth: 0.2, delay: 0.25), gain: 1)
    }

    // MARK: The Small Window - the tale's own music: Hush's lullaby, and Daka's tune finding its way into it

    static let storySong = Song(bpm: 72, beatsPerBar: 4, chords: [
        "E2 G3 B3 E4", "C3 G3 B3 E4", "G2 G3 B3 D4", "D3 F#3 A3 D4", "E2 G3 B3 F#4", "C3 G3 C4 E4",
        "G2 G3 B3 D4", "D3 A3 C4 F#4", "C3 G3 B3 E4", "D3 F#3 B3 D4", "A2 G3 C4 E4", "G2 G3 B3 D4"
    ], melody: ["E5:1 D5:1 B4:2", "A4:1 B4:3", "-:4", "-:2 F#4:1 A4:1", "E5:1 D5:1 B4:2", "A4:1 G4:3", "B4:1.5 C5:.5 D5:2", "A4:4", "E5:1.5 D5:.5 E5:2", "B4:1 A4:3", "E5:1 D5:1 B4:1 A4:1", "B4:4"])

    static func story() -> LoopMix {
        let song = storySong, beat = song.beat
        var mix = LoopMix(frames: song.frames, stereo: true), note = ToneCanvas(rate: rate, seconds: 5), hands = ToneNoise(61)
        for (bar, symbols) in song.chords.enumerated() {
            let c = chord(symbols), length = beat * 4 + 1.2
            for (i, m) in c.enumerated() {
                let f = hertz(midi: m)
                note.reset(seconds: length)
                note.ensemble(0, length, f, .pad(f), detune: [-8, 7], env: .hold(0.9, 1.1), vibrato: Vibrato(rate: 4.1, depth: 0.07), gain: 1)
                mix.add(note.samples, at: song.start(bar: bar, beat: 0), gain: i == 0 ? 0.10 : 0.045, pan: i == 0 ? 0 : Float(i) * 0.5 - 1)
            }
            for (i, k) in [0, 1, 2, 3, 2, 1].enumerated() {                            // felted harp, slow as breathing
                note.reset(seconds: 2.6)
                note.pluck(0, 2.6, hertz(midi: c[k] + (k == 0 ? 12 : 0)), tone: 0.25, sustain: 2.8, seed: bar * 13 + i, gain: 1)
                mix.add(note.samples, at: song.start(bar: bar, beat: Float(i) * 0.5) + Int(hands.range(0, 0.014) * rate), gain: 0.13 * hands.range(0.8, 1.05), pan: -0.35 + 0.18 * Float(i))
            }
            for n in line(song.melody[bar]) {
                let wick = bar == 3 || bar == 6 || bar == 7                            // Daka answers on the flute; the rest is Hush
                if wick { flute(&note, n.midi, seconds: n.beats * beat, seed: bar * 7 + Int(n.start * 4)) } else { celesta(&note, n.midi, 2.8) }
                mix.add(note.samples, at: song.start(bar: bar, beat: n.start), gain: (wick ? 0.15 : 0.20) * hands.range(0.92, 1.04), pan: wick ? 0.25 : -0.1, echo: (song.beatFrames * 3 / 4, 0.26, 3))
                if !wick, bar >= 8 { hum(&note, n.midi - 12, n.beats * beat); mix.add(note.samples, at: song.start(bar: bar, beat: n.start), gain: 0.07, pan: 0.1) }
            }
        }
        mix.master(rms: 0.095, ceiling: 0.8)
        return mix
    }

    // MARK: The Snuffer - Hush's lullaby with the kindness squeezed out of it

    static let bossSong = Song(bpm: 126, beatsPerBar: 4, chords: [
        "E2 E3 G3 B3", "E2 E3 G3 B3", "C2 E3 G3 C4", "B2 D#3 F#3 B3", "E2 E3 G3 B3", "G2 D3 G3 B3", "A2 E3 A3 C4", "B2 D#3 A3 B3",
        "C2 G3 C4 E4", "D2 A3 D4 F#4", "E2 G3 B3 E4", "E2 G3 A3 E4", "C2 G3 C4 E4", "A2 A3 C4 E4", "F#2 A3 C4 E4", "B2 A3 B3 D#4"
    ], melody: ["E4:4", "D4:2 B3:2", "A3:4", "B3:4", "E4:4", "D4:2 B3:2", "C4:2 A3:2", "B3:4", "E5:2 D5:2", "D5:1 B4:1 A4:2", "B4:4", "-:4", "E5:2 G5:2", "E5:1 D5:1 C5:2", "E5:2 C5:2", "B4:2 D#5:2"])

    static func boss() -> LoopMix {
        let song = bossSong, beat = song.beat
        var mix = LoopMix(frames: song.frames, stereo: true), note = ToneCanvas(rate: rate, seconds: 4), hands = ToneNoise(71)
        for (bar, symbols) in song.chords.enumerated() {
            let c = chord(symbols), root = low(c[0]), high = bar >= 8
            for i in 0..<16 {                                                          // galloping low strings, leaning on the off beats
                let accent = [0, 3, 6, 10, 13].contains(i), m = root + ([0, 0, 12, 0, 0, 7, 12, 0, 0, 0, 12, 0, 1, 0, 7, 12] as [Float])[i], f = hertz(midi: m)
                note.reset(seconds: 0.26)
                note.ensemble(0, 0.26, f, .strings(f), detune: [-7, 8], env: ToneEnvelope(attack: 0.008, decay: accent ? 0.12 : 0.06, release: 0.04), gain: 1)
                mix.add(note.samples, at: song.start(bar: bar, beat: Float(i) * 0.25), gain: accent ? 0.21 : 0.12, pan: i % 2 == 0 ? -0.25 : 0.25)
            }
            for (at, f, level, slap) in [(0, 58, 1, 0.3), (0.75, 58, 0.7, 0.2), (1.5, 74, 0.7, 0.3), (2, 58, 0.9, 0.3), (2.5, 150, 0.3, 0.9), (3, 74, 0.8, 0.5), (3.5, 96, 0.55, 0.6), (3.75, 112, 0.45, 0.7)] as [(Float, Float, Float, Float)] {
                note.reset(seconds: 0.9)
                note.drum(0, f, decay: 0.17, slap: slap, seed: bar * 19 + Int(at * 4), gain: 1)
                mix.add(note.samples, at: song.start(bar: bar, beat: at), gain: level * 0.34 * hands.range(0.9, 1.05), pan: 0.12)
            }
            for i in 0..<8 { note.reset(seconds: 0.08); note.noise(0, 0.08, .band, 6800, q: 0.8, env: .hit(0.014, attack: 0.004), seed: bar * 43 + i, gain: 1); mix.add(note.samples, at: song.start(bar: bar, beat: Float(i) * 0.5), gain: i % 2 == 1 ? 0.10 : 0.05, pan: -0.4) }
            for (i, m) in c.dropFirst().enumerated() {                                 // choir wall
                let f = hertz(midi: m), length = beat * 4 + 0.3
                note.reset(seconds: length)
                note.ensemble(0, length, f, .choir(f, open: high ? 0.8 : 0.3), detune: [-12, 0, 11], env: .hold(0.12, 0.35), vibrato: Vibrato(rate: 5, depth: 0.2), gain: 1)
                mix.add(note.samples, at: song.start(bar: bar, beat: 0), gain: high ? 0.075 : 0.05, pan: Float(i) * 0.7 - 0.7)
            }
            for n in line(song.melody[bar]) {
                let f = hertz(midi: n.midi), length = n.beats * beat + 0.12
                note.reset(seconds: length)
                note.ensemble(0, length, f, .strings(f), detune: [-9, 0, 8], env: .hold(0.05, 0.14), vibrato: Vibrato(rate: 5.6, depth: 0.25, delay: 0.2), gain: 1)
                mix.add(note.samples, at: song.start(bar: bar, beat: n.start), gain: 0.15, pan: -0.05, echo: (song.beatFrames / 2, 0.2, 2))
            }
            if bar % 4 == 0 {
                note.reset(seconds: 3)
                note.tone(0, 3, hertz(midi: 52), TonePartial.bell, env: .hit(0.8, attack: 0.002), gain: 1)
                mix.add(note.samples, at: song.start(bar: bar, beat: 0), gain: 0.24, pan: 0.2)
            }
        }
        mix.master(rms: 0.135, ceiling: 0.82)
        return mix
    }

    // MARK: Places - what a region sounds like when nobody is playing

    static func ambience(region: Int) -> LoopMix {
        let seconds: Float = [17, 19, 15, 21][region], frames = Int(seconds * rate)
        var mix = LoopMix(frames: frames, stereo: false), note = ToneCanvas(rate: rate, seconds: 6), r = ToneNoise(301 + region * 17)
        func put(_ at: Float, _ gain: Float) { mix.add(note.samples, at: Int(at * rate), gain: gain) }
        /// Slow overlapping breaths of filtered noise; no two alike.
        func air(_ count: Int, _ f: ClosedRange<Float>, q: Float, length: Float, gain: Float) {
            for i in 0..<count {
                let long = length * r.range(0.8, 1.3), a = r.range(f.lowerBound, f.upperBound)
                note.reset(seconds: long)
                note.noise(0, long, .band, a, to: a * r.range(0.6, 1.7), q: q, env: .hold(long * 0.45, long * 0.5), seed: 900 + region * 100 + i, gain: 1)
                put(Float(i) / Float(count) * seconds + r.range(0, 0.6), gain * r.range(0.6, 1))
            }
        }
        switch region {
        case 0:                                                                        // leaves, a brook, two birds who do not get on
            air(9, 500...1300, q: 0.7, length: 4.2, gain: 0.16)
            for i in 0..<46 { let f = r.range(500, 1300); note.reset(seconds: 0.12); note.tone(0, 0.12, f, to: f * r.range(1.2, 1.7), env: .hit(0.03, attack: 0.008), gain: 1); put(Float(i) / 46 * seconds + r.range(0, 0.3), r.range(0.015, 0.05)) }
            for (at, base) in [(1.2, 98), (3.9, 91), (4.6, 91), (8.1, 98), (11.8, 91), (12.4, 98), (15.0, 91)] as [(Float, Float)] {
                for k in 0..<Int(r.range(2, 6)) {
                    note.reset(seconds: 0.16)
                    let f = hertz(midi: base + r.range(-2, 3))
                    note.tone(0, 0.12, f, to: f * r.range(0.82, 1.3), env: .hold(0.015, 0.05), vibrato: Vibrato(rate: 28, depth: 0.5, delay: 0), gain: 1); put(at + Float(k) * 0.15, 0.055)
                }
            }
        case 1:                                                                        // rain on tin, current in the walls, and somewhere always that voice
            air(10, 2400...4200, q: 0.6, length: 4.5, gain: 0.30); air(4, 180...320, q: 1.4, length: 8, gain: 0.20)
            for i in 0..<120 { let f = r.range(1400, 4600); note.reset(seconds: 0.08); note.tone(0, 0.08, f, to: f * 0.8, TonePartial.marimba, env: .hit(r.range(0.005, 0.016), attack: 0.001), gain: 1); put(Float(i) / 120 * seconds + r.range(0, 0.2), r.range(0.01, 0.06)) }
            for i in 0..<5 { note.reset(seconds: 6); note.tone(0, 6, 98, [TonePartial(ratio: 2, gain: 1), TonePartial(ratio: 3, gain: 0.5), TonePartial(ratio: 4, gain: 0.6), TonePartial(ratio: 6, gain: 0.25)], env: .hold(1.5, 1.8), gain: 1); put(Float(i) * seconds / 5, 0.040) }
            for at in [Float(5.1), 5.24, 13.7] { note.reset(seconds: 0.12); note.noise(0, 0.12, .band, 3100, q: 3, env: .hit(0.03), seed: Int(at * 10), gain: 1); put(at, 0.10) }     // a tube that is thinking about it
            for (at, m, long) in [(8.0, 76, 0.8), (8.8, 74, 0.8), (9.6, 71, 0.8), (10.4, 69, 0.4), (10.9, 76, 0.8), (11.7, 74, 0.8), (12.5, 71, 0.8), (13.3, 69, 0.4)] as [(Float, Float, Float)] { tannoy(&note, m, long); note.echo(0.31, feedback: 0.4); put(at, 0.035) }
        case 2:                                                                        // wind, ropes working, halyards against masts, a gull with a complaint
            air(11, 260...900, q: 1.5, length: 3.8, gain: 0.32); air(5, 1400...2600, q: 2.4, length: 3, gain: 0.10)
            for i in 0..<6 { let f = r.range(120, 210); note.reset(seconds: 0.9); note.tone(0, 0.8, f, to: f * 1.2, TonePartial.growl, env: .hold(0.25, 0.35), vibrato: Vibrato(rate: 19, depth: 0.6, delay: 0), gain: 1); put(Float(i) * 2.5 + r.range(0, 1), 0.026) }
            for i in 0..<14 { let f = r.range(1250, 1900); note.reset(seconds: 0.7); note.tone(0, 0.7, f, TonePartial.glass, env: .hit(0.09, attack: 0.001), gain: 1); put(Float(i / 7) * 7.2 + 1.4 + Float(i % 7) * 0.33 + r.range(0, 0.08), r.range(0.012, 0.035)) }
            for (at, n) in [(3.1, 3), (10.2, 4)] as [(Float, Int)] { for k in 0..<n { let f: Float = 1180 - Float(k) * 45; note.reset(seconds: 0.4); note.tone(0, 0.34, f * 0.8, to: f, sweep: 0.06, TonePartial.hollow, env: .hold(0.03, 0.18), vibrato: Vibrato(rate: 9, depth: 0.5, delay: 0.1), gain: 1); put(at + Float(k) * 0.37, 0.030) } }
        default:                                                                       // almost nothing: thin air, ice settling, a wheel that tries one more tooth
            air(6, 700...1500, q: 3.4, length: 7, gain: 0.20); air(4, 110...200, q: 1.2, length: 9, gain: 0.22)
            for i in 0..<7 { let f = r.range(2200, 3900); note.reset(seconds: 1.4); note.tone(0, 1.4, f, to: f * r.range(0.9, 1.05), TonePartial.glass, env: .hit(0.10, attack: 0.001), gain: 1); note.echo(0.27, feedback: 0.4); put(Float(i) * 3 + r.range(0, 1.8), r.range(0.008, 0.022)) }
            for (at, f) in [(6.0, 392), (6.55, 330), (7.4, 392), (17.0, 392)] as [(Float, Float)] { note.reset(seconds: 0.6); note.tone(0, 0.6, f, TonePartial.marimba, env: .hit(0.05, attack: 0.001), gain: 1); note.echo(0.33, feedback: 0.35); put(at, 0.05) }
            note.reset(seconds: 5); note.tone(0, 5, hertz(midi: 64), TonePartial.bell, env: .hit(1.3, attack: 0.05), gain: 1); put(12, 0.045)
        }
        mix.master(rms: 0.035, ceiling: 0.5)
        return mix
    }

    // MARK: Tumblewick - a waltz for what hangs on the kitchen wall: guitar, wooden flute, an old fiddle, two spoons

    static let villageSong = Song(bpm: 132, beatsPerBar: 3, chords: [
        "G2 D4 G4 B4", "F#2 D4 F#4 A4", "E2 B3 E4 G4", "B2 B3 D4 F#4", "C3 C4 E4 G4", "B2 B3 D4 G4", "A2 C4 E4 G4", "D3 C4 F#4 A4",
        "G2 D4 G4 B4", "F#2 D4 F#4 A4", "E2 B3 E4 G4", "B2 B3 D4 F#4", "C3 C4 E4 G4", "D3 C4 F#4 A4", "G2 C4 D4 G4", "G2 B3 D4 G4",
        "E2 B3 E4 G4", "D#3 B3 F#4 A4", "D3 B3 E4 G4", "C#3 A3 E4 G4", "C3 B3 E4 G4", "B2 B3 D4 G4", "A2 C4 E4 G4", "D3 A3 C4 F#4",
        "G2 D4 G4 B4", "F#2 D4 F#4 A4", "E2 B3 E4 G4", "B2 B3 D4 F#4", "C3 C4 E4 G4", "C3 C4 Eb4 A4", "D3 B3 D4 G4", "G2 B3 D4 G4"
    ], melody: [
        "B4:1.5 C5:.5 D5:1", "A4:2 F#4:1", "G4:1 B4:1 E5:1", "D5:3", "E5:1.5 D5:.5 C5:1", "D5:1 B4:1 G4:1", "A4:1 C5:1 E5:1", "D5:2 -:1",
        "B4:1.5 C5:.5 D5:1", "A4:1 D5:1 F#5:1", "G5:2 E5:1", "F#5:1 D5:1 B4:1", "E5:1 G5:1.5 E5:.5", "D5:1 C5:1 A4:1", "G4:3", "-:2 D5:1",
        "E5:2 G5:1", "F#5:2 D#5:1", "E5:1 G5:1 B5:1", "A5:2 G5:1", "G5:1.5 E5:.5 C5:1", "D5:1 G5:1 D5:1", "C5:1 E5:1 A5:1", "F#5:2 D5:1",
        "B4:1.5 C5:.5 D5:1", "A4:2 D5:1", "E5:1 G5:1 B5:1", "A5:1 F#5:1 D5:1", "E5:1.5 G5:.5 E5:1", "Eb5:2 C5:1", "B4:1 D5:1 A4:1", "G4:3"
    ])

    private static func village() -> Theme {
        let song = villageSong, beat = song.beat
        var mix = LoopMix(frames: song.frames, stereo: true), note = ToneCanvas(rate: rate, seconds: 4), hands = ToneNoise(11)
        for (bar, symbols) in song.chords.enumerated() {
            let c = chord(symbols)
            func guitar(_ m: Float, _ at: Float, _ gain: Float, _ pan: Float) {
                note.reset(seconds: 2.4)
                note.pluck(0, 2.4, hertz(midi: m), tone: 0.60, sustain: 1.7, seed: bar * 31 + Int(m), gain: 1)
                mix.add(note.samples, at: song.start(bar: bar, beat: at) + Int(hands.range(0, 0.007) * rate), gain: gain * hands.range(0.85, 1.05), pan: pan)
            }
            guitar(c[0], 0, 0.34, -0.15); guitar(c[0] + 12, 0.02, 0.10, -0.1)
            if bar % 4 == 3 || bar / 8 == 2 && bar % 2 == 1 {                          // rolling eighths at phrase ends and through the bridge
                for (i, k) in [1, 2, 3, 2, 1].enumerated() { guitar(c[k], 0.5 + Float(i) * 0.5, 0.17, -0.45 + 0.2 * Float(k)) }
            } else {
                for k in 1...3 { guitar(c[k], 1 + Float(k - 1) * 0.045, 0.19, -0.45 + 0.2 * Float(k)) }
                for k in 2...3 { guitar(c[k], 2 + Float(k - 2) * 0.045, 0.13, -0.45 + 0.2 * Float(k)) }
            }
            // Spoons on the table and a foot on the floorboards.
            for (at, f, level) in [(0, 196, 0.5), (1, 523, 0.30), (1.5, 587, 0.16), (2, 523, 0.24)] as [(Float, Float, Float)] where bar >= 4 {
                note.reset(seconds: 0.25)
                note.tone(0, 0.25, f, to: f * 0.92, TonePartial.marimba, env: .hit(0.022, attack: 0.001), gain: 1); note.noise(0, 0.03, .band, f * 4, q: 1.2, env: .hit(0.006, attack: 0.001), seed: bar * 5 + Int(at * 2), gain: 0.4)
                mix.add(note.samples, at: song.start(bar: bar, beat: at) + Int(hands.range(0, 0.012) * rate), gain: level * 0.20 * hands.range(0.7, 1.1), pan: at == 0 ? 0 : 0.5)
            }
            // The fiddle holds two strings at once under the second verse and never quite agrees with itself.
            if bar >= 8 && bar < 16 || bar >= 24 {
                let length = beat * 3 + 0.12, f = hertz(midi: c[0] + (c[0] < 43 ? 19 : 12))
                note.reset(seconds: length)
                note.ensemble(0, length, f, .strings(f), detune: [-4, 5], env: .hold(0.10, 0.16), vibrato: Vibrato(rate: 5.4, depth: 0.16, delay: 0.3), gain: 1)
                note.ensemble(0, length, f * 1.5, .strings(f * 1.5), detune: [3], env: .hold(0.16, 0.16), gain: 0.5)
                mix.add(note.samples, at: song.start(bar: bar, beat: 0), gain: 0.032, pan: -0.55)
            }
            // Everybody hums along under the bridge and the last verse.
            if bar >= 16 {
                let length = beat * 3 + 0.7
                for (i, m) in c.dropFirst().enumerated() {
                    let f = hertz(midi: m)
                    note.reset(seconds: length)
                    note.ensemble(0, length, f, .pad(f), detune: [-7, 6], env: .hold(0.45, 0.65), vibrato: Vibrato(rate: 4.8, depth: 0.10), gain: 1)
                    mix.add(note.samples, at: song.start(bar: bar, beat: 0), gain: 0.042, pan: 0.35 - 0.35 * Float(i))
                }
            }
            for n in line(song.melody[bar]) {
                flute(&note, n.midi, seconds: n.beats * beat, seed: bar * 7 + Int(n.start * 4))
                mix.add(note.samples, at: song.start(bar: bar, beat: n.start), gain: 0.21 * hands.range(0.92, 1.04), pan: 0.12, echo: (song.beatFrames * 3 / 2, 0.20, 2))
                if bar >= 24 && n.beats >= 1 {                                         // a music box joins the last verse an octave up
                    celesta(&note, n.midi + 12, 1.4)
                    mix.add(note.samples, at: song.start(bar: bar, beat: n.start), gain: 0.055, pan: 0.45)
                }
            }
        }
        weave(hushTune, into: &mix, song, bar: 14, gain: 0.05, pan: -0.6, voice: hum)     // from over the hedge
        weave(hushTune, into: &mix, song, bar: 30, shift: -12, gain: 0.05, pan: 0.6, voice: hum)
        var drums = LoopMix(frames: song.frames, stereo: false)
        for (bar, symbols) in song.chords.enumerated() {
            let root = low(chord(symbols)[0])
            for (at, f, level, slap) in [(0, 92, 1, 0.3), (1, 150, 0.35, 0.8), (1.5, 150, 0.3, 0.7), (2, 118, 0.6, 0.4), (2.5, 160, 0.3, 0.9)] as [(Float, Float, Float, Float)] {
                hit(&drums, &note, song, bar, at, f, decay: 0.13, slap: slap, gain: level * 0.5)
            }
            for i in 0..<6 { bow(&drums, &note, song, bar, Float(i) * 0.5, root + (i == 5 ? 7 : 0), beats: 0.42, gain: i == 0 ? 0.30 : 0.18) }
            for i in 0..<6 { shaker(&drums, &note, song, bar, Float(i) * 0.5, gain: i % 2 == 0 ? 0.05 : 0.10) }
        }
        return finish(mix, drums, calm: 0.105)
    }

    // MARK: Neverdusk - slow synth bass, a soft drum machine, and one voice stuck in a thousand loudspeakers

    static let citySong = Song(bpm: 74, beatsPerBar: 4, chords: [
        "E2 G3 B3 D4 F#4", "E2 G3 B3 D4 F#4", "C2 G3 B3 D4 E4", "B1 F#3 A3 D4 E4", "A1 G3 B3 C4 E4", "C2 G3 B3 E4 F#4",
        "E2 G3 B3 D4 F#4", "G2 F#3 B3 D4 E4", "C2 G3 B3 D4 E4", "D2 F#3 A3 C4 E4", "A1 G3 C4 D4 E4", "B1 F#3 A3 B3 D#4"
    ], melody: [
        "-:4", "-:4", "-:1 B5:1.5 A5:.5 G5:1", "F#5:3 -:1", "-:1 E5:1 G5:1 B5:1", "A5:1.5 G5:.5 E5:2",
        "-:4", "-:2 D5:1 E5:1", "G5:2 F#5:1 D5:1", "E5:3 -:1", "C5:1 D5:1 G5:2", "F#5:3 -:1"
    ])

    private static func city() -> Theme {
        let song = citySong, beat = song.beat
        var mix = LoopMix(frames: song.frames, stereo: true), note = ToneCanvas(rate: rate, seconds: 5), hands = ToneNoise(23)
        for (bar, symbols) in song.chords.enumerated() {
            let c = chord(symbols), root = low(c[0]), length = beat * 4 + 0.5
            for (i, m) in c.dropFirst().enumerated() {                                 // warm air from the gratings
                let f = hertz(midi: m)
                note.reset(seconds: length)
                note.ensemble(0, length, f, .pad(f), detune: [-11, 0, 10], env: .hold(0.7, 0.5), vibrato: Vibrato(rate: 0.28, depth: 0.09, delay: 0), gain: 1)
                mix.add(note.samples, at: song.start(bar: bar, beat: 0), gain: 0.040, pan: Float(i) * 0.55 - 0.8)
            }
            for (at, step, beats) in [(0, 0, 1.4), (1.75, 0, 0.2), (2, 0, 0.9), (3, 7, 0.45), (3.5, 10, 0.4)] as [(Float, Float, Float)] where at < 3 || bar % 2 == 1 {
                let f = hertz(midi: root + (step == 10 && c[0] == 36 ? 11 : step)), long = beats * beat + 0.08
                note.reset(seconds: long)
                note.ensemble(0, long, f, .strings(f * 2.4), detune: [-6, 7], env: ToneEnvelope(attack: 0.014, decay: long * 0.9, release: 0.07), gain: 0.8); note.tone(0, long, f, TonePartial.round, env: .hold(0.012, 0.07), gain: 0.6)
                mix.add(note.samples, at: song.start(bar: bar, beat: at), gain: at == 0 ? 0.24 : 0.17)
            }
            // The machine: a pillow, a match, and hats that lean back a little.
            for (at, level) in [(0, 1), (1.5, bar % 2 == 0 ? 0 : 0.5), (2.5, 0.75)] as [(Float, Float)] where level > 0 { note.reset(seconds: 0.7); note.drum(0, 60, decay: 0.13, slap: 0.10, seed: bar * 3 + Int(at * 2), gain: 1); mix.add(note.samples, at: song.start(bar: bar, beat: at), gain: 0.30 * level) }
            for at in [Float(1), 3] { note.reset(seconds: 0.35); note.noise(0, 0.35, .band, 1700, q: 0.7, env: .hit(0.050, attack: 0.003), seed: bar * 11 + Int(at), gain: 1); mix.add(note.samples, at: song.start(bar: bar, beat: at), gain: 0.085, pan: 0.12, echo: (song.beatFrames * 3 / 4, 0.18, 2)) }
            for i in 0..<8 { note.reset(seconds: 0.06); note.noise(0, 0.06, .band, 7400, q: 0.9, env: .hit(i % 4 == 3 ? 0.024 : 0.010, attack: 0.002), seed: bar * 29 + i, gain: 1); mix.add(note.samples, at: song.start(bar: bar, beat: Float(i) * 0.5 + (i % 2 == 1 ? 0.07 : 0)), gain: (i % 2 == 1 ? 0.050 : 0.026) * hands.range(0.7, 1.1), pan: -0.3) }
            if bar % 2 == 0 {                                                          // rainy electric piano, always late
                for (i, m) in c.dropFirst().enumerated() {
                    note.reset(seconds: 2.4); note.fm(0, 2.4, hertz(midi: m), ratio: 1, index: 1.1, indexDecay: 0.35, env: .hit(0.75, attack: 0.004), gain: 1)
                    mix.add(note.samples, at: song.start(bar: bar, beat: 1.5) + Int(Float(i) * 0.013 * rate), gain: 0.052 * hands.range(0.85, 1.05), pan: 0.45, echo: (song.beatFrames * 3 / 4, 0.32, 3))
                }
            }
            for n in line(song.melody[bar]) {                                          // somebody practising three floors up
                let f = hertz(midi: n.midi), long = n.beats * beat + 0.14
                note.reset(seconds: long)
                note.tone(0, long, f * 0.972, to: f, sweep: 0.07, TonePartial.hollow, env: .hold(0.05, 0.14), vibrato: Vibrato(rate: 4.9, depth: 0.22, delay: 0.3), gain: 1)
                mix.add(note.samples, at: song.start(bar: bar, beat: n.start), gain: 0.075 * hands.range(0.9, 1.05), pan: -0.25, echo: (song.beatFrames * 3 / 4, 0.36, 3))
            }
        }
        // The voice: four notes of a lullaby, then the tape jumps back. Near loudspeaker, far loudspeaker, the one across the river.
        for (bar, shift) in [(0, 0), (1, 0), (3, 0), (6, 0), (7, 0), (9, 0)] as [(Int, Float)] {
            weave("E5:1 D5:1 B4:1 A4:.6", into: &mix, song, bar: bar, shift: shift, gain: 0.060, pan: -0.75, echo: 0.42) { tannoy(&$0, $1, $2) }
            weave("E5:1 D5:1 B4:1 A4:.6", into: &mix, song, bar: bar, beat: 0.42, shift: shift, gain: 0.030, pan: 0.80, echo: 0.42) { tannoy(&$0, $1, $2) }
        }
        weave(hushTune, into: &mix, song, bar: 10, shift: -12, gain: 0.065, pan: 0.15, voice: hum)      // and once, from a kitchen, all five
        weave(wickTune, into: &mix, song, bar: 4, stretch: 0.5, gain: 0.05, pan: 0.6) { celesta(&$0, $1 + 12, max($2, 1.2)) }
        var drums = LoopMix(frames: song.frames, stereo: false)
        for (bar, symbols) in song.chords.enumerated() {
            let root = low(chord(symbols)[0])
            for (at, f, level) in [(0, 60, 1), (0.75, 60, 0.6), (1.5, 60, 0.75), (2, 60, 0.95), (2.75, 60, 0.6), (3.5, 74, 0.7)] as [(Float, Float, Float)] { hit(&drums, &note, song, bar, at, f, decay: 0.13, slap: 0.4, gain: level * 0.5) }
            for at in [Float(1), 3, 3.75] { note.reset(seconds: 0.3); note.noise(0, 0.3, .band, 1500, q: 0.7, env: .hit(0.045, attack: 0.002), seed: bar * 7 + Int(at * 4), gain: 1); drums.add(note.samples, at: song.start(bar: bar, beat: at), gain: at == 3.75 ? 0.16 : 0.30) }
            for i in 0..<16 { shaker(&drums, &note, song, bar, Float(i) * 0.25, gain: i % 4 == 2 ? 0.11 : 0.05) }
            for i in 0..<16 {                                                          // the bass starts to run
                let m = root + ([0, 0, 12, 0, 0, 12, 0, 10, 0, 0, 12, 0, 7, 0, 10, 12] as [Float])[i], f = hertz(midi: m)
                note.reset(seconds: 0.2); note.ensemble(0, 0.2, f, .strings(f * 1.6), detune: [-8, 9], env: ToneEnvelope(attack: 0.004, decay: 0.07, release: 0.04), gain: 1)
                drums.add(note.samples, at: song.start(bar: bar, beat: Float(i) * 0.25), gain: i % 4 == 0 ? 0.30 : 0.19)
            }
        }
        return finish(mix, drums, calm: 0.100)
    }
    /// A voice after a loudspeaker has finished with it: no chest, no breath, a little too much of the middle.
    private static func tannoy(_ note: inout ToneCanvas, _ midi: Float, _ seconds: Float) {
        let f = hertz(midi: midi)
        note.reset(seconds: seconds + 0.05)
        note.tone(0, seconds + 0.03, f, [TonePartial(ratio: 1, gain: 0.30), TonePartial(ratio: 2, gain: 1), TonePartial(ratio: 3, gain: 0.62), TonePartial(ratio: 4, gain: 0.30)], env: .hold(0.045, 0.02), vibrato: Vibrato(rate: 5.2, depth: 0.30, delay: 0.1), gain: 0.8)
        note.noise(0, seconds, .band, 1900, q: 2.2, env: .hold(0.02, 0.02), seed: Int(midi), gain: 0.06)
    }

    // MARK: Galehitch - reed pipes over a drone, big skin drums, and the wind taking whatever part is free

    static let harbourSong = Song(bpm: 138, beatsPerBar: 4, chords: [
        "D3 A3 D4 F#4", "D3 A3 D4 F#4", "C3 G3 C4 E4", "G2 G3 B3 D4", "D3 A3 D4 F#4", "B2 F#3 B3 D4", "G2 G3 B3 D4", "A2 A3 C#4 E4",
        "D3 A3 D4 F#4", "F#2 A3 D4 F#4", "C3 G3 C4 E4", "G2 G3 B3 D4", "D3 A3 D4 F#4", "B2 F#3 B3 D4", "A2 G3 C#4 E4", "D3 A3 D4 F#4",
        "B2 F#3 B3 D4", "G2 G3 B3 D4", "D3 A3 D4 F#4", "A2 A3 C#4 E4", "B2 F#3 B3 D4", "G2 G3 B3 D4", "E2 G3 B3 E4", "A2 A3 C#4 E4"
    ], melody: [
        "D5:.5 E5:.5 F#5:1 A5:1 F#5:.5 E5:.5", "F#5:1.5 E5:.5 D5:2", "E5:.5 G5:.5 G5:1 E5:1 C5:.5 D5:.5", "D5:1.5 B4:.5 D5:2",
        "A5:1 F#5:.5 A5:.5 D6:1 A5:1", "B5:1.5 A5:.5 F#5:2", "G5:.5 A5:.5 B5:1 A5:.5 G5:.5 E5:1", "E5:.5 F#5:.5 E5:1 C#5:1 A4:1",
        "D5:.5 E5:.5 F#5:1 A5:1 F#5:.5 E5:.5", "F#5:.5 G5:.5 A5:1 D6:2", "C6:1 G5:1 E5:.5 G5:.5 C6:1", "B5:1.5 A5:.5 G5:1 D5:1",
        "F#5:1 A5:.5 F#5:.5 D5:1 F#5:1", "D5:.5 E5:.5 F#5:1 B5:2", "G5:1 F#5:.5 E5:.5 C#5:1 E5:1", "D5:3 -:1",
        "B5:1.5 C#6:.5 D6:1 B5:1", "G5:1 B5:1 D6:1 B5:1", "A5:1.5 B5:.5 A5:1 F#5:1", "E5:3 F#5:.5 G5:.5",
        "F#5:1 B5:1 D6:1 C#6:.5 B5:.5", "B5:1.5 A5:.5 G5:1 B5:1", "G5:.5 A5:.5 B5:1 G5:1 E5:1", "A5:2 -:.5 A4:.5 B4:.5 C#5:.5"
    ])

    private static func harbour() -> Theme {
        let song = harbourSong, beat = song.beat
        var mix = LoopMix(frames: song.frames, stereo: true), note = ToneCanvas(rate: rate, seconds: 4), hands = ToneNoise(37)
        for (bar, symbols) in song.chords.enumerated() {
            let c = chord(symbols), bridge = bar >= 16
            for (i, m) in [Float(50), 57].enumerated() {                               // the bag never stops: D and A, whatever anybody else is playing
                let f = hertz(midi: m), length = beat * 4 + 0.10
                note.reset(seconds: length)
                note.tone(0, length, f, reed, env: .hold(0.05, 0.05), vibrato: Vibrato(rate: 0.9, depth: 0.05, delay: 0), gain: 1)
                mix.add(note.samples, at: song.start(bar: bar, beat: 0), gain: i == 0 ? 0.050 : 0.036, pan: i == 0 ? -0.35 : 0.35)
            }
            if bar % 4 == 2 {                                                          // a gust, on the beat because the sails are
                note.reset(seconds: 3.6)
                note.noise(0, 3.6, .band, 420, to: 1300, q: 1.6, env: .hold(1.7, 1.8), seed: 500 + bar, gain: 1)
                mix.add(note.samples, at: song.start(bar: bar, beat: 0), gain: 0.10, pan: bar % 8 == 2 ? -0.6 : 0.6)
            }
            note.reset(seconds: 1.6)
            note.pluck(0, 1.6, hertz(midi: c[0]), tone: 0.3, sustain: 1.6, seed: bar, gain: 1)
            mix.add(note.samples, at: song.start(bar: bar, beat: 0), gain: 0.30)
            mix.add(note.samples, at: song.start(bar: bar, beat: 1.5), gain: 0.18)
            mix.add(note.samples, at: song.start(bar: bar, beat: 3), gain: 0.21)
            if bridge || bar % 8 >= 4 {                                                // long strings open the sky up
                let length = beat * 4 + 0.5
                for (i, m) in c.dropFirst().enumerated() {
                    let f = hertz(midi: m + (i == 0 ? 12 : 0))
                    note.reset(seconds: length)
                    note.ensemble(0, length, f, .strings(f), detune: [-8, 7], env: .hold(0.30, 0.45), vibrato: Vibrato(rate: 5.3, depth: 0.14), gain: 1)
                    mix.add(note.samples, at: song.start(bar: bar, beat: 0), gain: bridge ? 0.042 : 0.026, pan: 0.5 - 0.5 * Float(i))
                }
            }
            for (at, f, level, slap) in [(0, 66, 1, 0.25), (1.5, 66, 0.6, 0.2), (2, 142, 0.40, 0.8), (3, 66, 0.8, 0.25), (3.5, 142, 0.34, 0.8), (3.75, 156, 0.22, 0.9)] as [(Float, Float, Float, Float)] {
                note.reset(seconds: 0.9)
                note.drum(0, f, decay: f < 100 ? 0.20 : 0.09, slap: slap, seed: bar * 9 + Int(at * 4), gain: 1)
                mix.add(note.samples, at: song.start(bar: bar, beat: at), gain: level * 0.27 * hands.range(0.85, 1.05), pan: f < 100 ? 0 : 0.35)
            }
            for n in line(song.melody[bar]) {
                pipe(&note, n.midi - (bridge ? 0 : 12), seconds: n.beats * beat, grace: n.beats >= 1)
                mix.add(note.samples, at: song.start(bar: bar, beat: n.start), gain: (bridge ? 0.070 : 0.090) * hands.range(0.95, 1.04), pan: -0.08, echo: (song.beatFrames * 3 / 4, 0.16, 2))
                if bar >= 8, n.beats >= 1 {                                            // the whistle only turns up for the long notes
                    whistle(&note, n.midi, seconds: n.beats * beat, seed: bar * 5 + Int(n.start * 4))
                    mix.add(note.samples, at: song.start(bar: bar, beat: n.start), gain: 0.060 * hands.range(0.93, 1.04), pan: 0.3, echo: (song.beatFrames * 3 / 4, 0.18, 2))
                }
            }
        }
        weave(wickTune, into: &mix, song, bar: 5, stretch: 1.0, gain: 0.06, pan: 0.5) { celesta(&$0, $1 + 12, max($2, 1)) }
        weave(hushTune, into: &mix, song, bar: 15, gain: 0.07, pan: -0.5, voice: hum)      // carried on the wind
        var drums = LoopMix(frames: song.frames, stereo: false)
        for (bar, symbols) in song.chords.enumerated() {
            let root = low(chord(symbols)[0])
            for i in 0..<8 {
                let accent = i == 0 || i == 3 || i == 6
                hit(&drums, &note, song, bar, Float(i) * 0.5, accent ? 74 : 132, decay: accent ? 0.17 : 0.06, slap: accent ? 0.3 : 0.9, gain: accent ? 0.5 : 0.18)
                bow(&drums, &note, song, bar, Float(i) * 0.5, root + (accent ? 0 : 12), beats: 0.4, gain: accent ? 0.28 : 0.14)
            }
            if bar % 4 == 3 { for i in 0..<4 { hit(&drums, &note, song, bar, 3 + Float(i) * 0.25, 150 - 14 * Float(i), decay: 0.09, slap: 0.6, gain: 0.25 + 0.07 * Float(i)) } }
            for i in 0..<16 { shaker(&drums, &note, song, bar, Float(i) * 0.25, gain: i % 4 == 0 ? 0.09 : 0.05) }
        }
        return finish(mix, drums, calm: 0.108)
    }
    private static let reed = [TonePartial(ratio: 1, gain: 0.55), TonePartial(ratio: 2, gain: 0.8), TonePartial(ratio: 3, gain: 1), TonePartial(ratio: 4, gain: 0.55), TonePartial(ratio: 5, gain: 0.42), TonePartial(ratio: 6, gain: 0.20), TonePartial(ratio: 7, gain: 0.12)]
    /// Chanter: cannot be played softly, so it is played with a flick of the finger instead.
    private static func pipe(_ note: inout ToneCanvas, _ midi: Float, seconds: Float, grace: Bool) {
        let f = hertz(midi: midi), flick: Float = grace ? 0.045 : 0
        note.reset(seconds: seconds + 0.05)
        if grace { note.tone(0, 0.050, hertz(midi: midi + 5), reed, env: .hold(0.004, 0.010), gain: 0.8) }
        note.tone(flick, seconds - flick + 0.03, f, reed, env: .hold(0.010, 0.030), vibrato: Vibrato(rate: 5.0, depth: 0.12, delay: 0.3), gain: 1)
    }

    // MARK: The Skyhearth - glass, long silences, and a clock that gives up

    static let observatorySong = Song(bpm: 64, beatsPerBar: 4, chords: [
        "B2 F#3 C#4 D4", "G2 D3 B3 F#4", "E2 B3 F#4 G4", "F#2 C#4 F#4 B3", "B2 B3 D4 F#4", "A2 A3 D4 F#4",
        "G2 D3 B3 F#4", "C3 G3 B3 E4", "E2 G3 B3 E4", "F#2 B3 D4 F#4", "C3 G3 E4 F#4", "F#2 A#3 C#4 E4"
    ], melody: [
        "F#5:3 -:1", "D6:2 B5:2", "G5:3 F#5:1", "C#5:4", "B4:1 D5:1 F#5:2", "A5:3 F#5:1",
        "B5:2 F#5:2", "G5:1 E5:1 B5:2", "E6:3 D6:1", "B5:2 F#5:2", "E5:1 F#5:1 G5:2", "F#5:2 A#5:2"
    ])

    private static func observatory() -> Theme {
        let song = observatorySong, beat = song.beat
        var mix = LoopMix(frames: song.frames, stereo: true), note = ToneCanvas(rate: rate, seconds: 6), hands = ToneNoise(53)
        for (bar, symbols) in song.chords.enumerated() {
            let c = chord(symbols), quiet = bar == 3 || bar == 7 || bar == 11             // three bars with nobody in them
            if !quiet {
                for (i, m) in c.enumerated() {                                         // wet fingers on the rims of glasses
                    let f = hertz(midi: m + (12)), length = beat * 4 + 1.6
                    note.reset(seconds: length)
                    note.tone(0, length, f, [TonePartial(ratio: 1, gain: 1), TonePartial(ratio: 2, gain: 0.07), TonePartial(ratio: 2.76, gain: 0.04)], env: .hold(1.3, 1.6), vibrato: Vibrato(rate: 3.6 + Float(i) * 0.3, depth: 0.05, delay: 0), gain: 1)
                    mix.add(note.samples, at: song.start(bar: bar, beat: Float(i) * 0.25), gain: i == 0 ? 0.075 : 0.050, pan: Float(i) * 0.55 - 0.8)
                }
            }
            if bar >= 8 {                                                              // far below, the others breathe in
                for (i, m) in c.dropFirst().enumerated() where !quiet {
                    let f = hertz(midi: m), length = beat * 4 + 1.1
                    note.reset(seconds: length)
                    note.ensemble(0, length, f, .choir(f, open: 0.35), detune: [-13, 5, 12], env: .hold(1.0, 1.1), vibrato: Vibrato(rate: 4.6, depth: 0.16, delay: 0.5), gain: 1)
                    mix.add(note.samples, at: song.start(bar: bar, beat: 0), gain: 0.036, pan: Float(i) * 0.6 - 0.6)
                }
            }
            for i in 0..<4 where bar < 6 && !(bar == 5 && i > 1) {                     // tick, tick, and then not
                let f: Float = i % 2 == 0 ? 2350 : 1980, slip = bar >= 3 ? hands.range(0, 0.05) * Float(bar - 2) : 0
                note.reset(seconds: 0.4)
                note.tone(0, 0.4, f, TonePartial.glass, env: .hit(0.012, attack: 0.001), gain: 0.7); note.tone(0, 0.4, f * 0.25, TonePartial.marimba, env: .hit(0.035, attack: 0.001), gain: 0.6)
                mix.add(note.samples, at: song.start(bar: bar, beat: Float(i) + slip), gain: 0.050 * (1 - Float(bar) * 0.10), pan: i % 2 == 0 ? -0.3 : 0.3, echo: (song.beatFrames / 2, 0.30, 3))
            }
            for n in line(song.melody[bar]) where !(quiet && n.start > 0) {
                note.reset(seconds: 4.5)
                note.tone(0, 4.5, hertz(midi: n.midi), TonePartial.glass, env: .hit(1.25, attack: 0.004), gain: 0.8); note.tone(0, 4.5, hertz(midi: n.midi - 12), TonePartial.pure, env: .hit(0.8, attack: 0.01), gain: 0.35)
                mix.add(note.samples, at: song.start(bar: bar, beat: n.start), gain: 0.105 * hands.range(0.9, 1.05), pan: -0.15, echo: (song.beatFrames, 0.34, 3))
            }
        }
        weave("B4:1.5 C#5:.5 D5:2 A4:3", into: &mix, song, bar: 4, gain: 0.09, pan: 0.4) { flute(&$0, $1, seconds: $2, seed: 9) }     // Daka, a long way from home
        weave(hushTune, into: &mix, song, bar: 8, shift: -12, gain: 0.13, pan: -0.2, voice: hum)
        var drums = LoopMix(frames: song.frames, stereo: false)
        for (bar, symbols) in song.chords.enumerated() {
            let root = low(chord(symbols)[0])
            for (at, f, level) in [(0, 62, 1), (0.75, 62, 0.55), (1, 88, 0.6), (1.5, 62, 0.8), (2, 62, 0.95), (2.75, 88, 0.5), (3, 88, 0.7), (3.25, 104, 0.4), (3.5, 104, 0.55), (3.75, 120, 0.5)] as [(Float, Float, Float)] {
                hit(&drums, &note, song, bar, at, f, decay: 0.24, slap: 0.35, gain: level * 0.55)
            }
            for i in 0..<16 {
                let step = ([0, 0, 12, 0, 1, 0, 12, 0, 0, 0, 12, 0, 3, 1, 0, 0] as [Float])[i]    // the half-step lean gives the dread
                bow(&drums, &note, song, bar, Float(i) * 0.25, root + step, beats: 0.22, gain: i % 4 == 0 ? 0.26 : 0.15)
            }
            if bar % 2 == 0 {                                                          // brass-like stab
                note.reset(seconds: 1.6)
                for m in [root, root + 7, root + 13] { note.ensemble(0, 1.6, hertz(midi: m + 12), .strings(hertz(midi: m + 12)), detune: [-9, 8], env: ToneEnvelope(attack: 0.05, decay: 0.5, release: 0.3), gain: 0.5) }
                drums.add(note.samples, at: song.start(bar: bar, beat: 0), gain: 0.16)
            }
        }
        return finish(mix, drums, calm: 0.080)
    }

    // MARK: Players

    /// Bass notes moved into a register small speakers can reproduce.
    private static func low(_ midi: Float) -> Float { midi < 43 ? midi + 12 : midi }

    private static func flute(_ note: inout ToneCanvas, _ midi: Float, seconds: Float, seed: Int) {
        let f = hertz(midi: midi), length = seconds + 0.09
        note.reset(seconds: length)
        note.tone(0, length, f * 0.985, to: f, sweep: 0.05, [TonePartial(ratio: 1, gain: 1), TonePartial(ratio: 2, gain: 0.26), TonePartial(ratio: 3, gain: 0.10), TonePartial(ratio: 4, gain: 0.03)],
                  env: .hold(0.055, 0.10), gain: 0.9)
        note.tone(0, length, f, vibratoLine(length), env: .hold(0.35, 0.10), vibrato: Vibrato(rate: 5.1, depth: 0.32, delay: 0.25), gain: 0.35)
        note.noise(0, length, .band, f * 2, q: 1.2, env: .hold(0.03, 0.08), seed: seed, gain: 0.045)
        note.noise(0, 0.07, .band, 3200, q: 0.9, env: .hit(0.02, attack: 0.004), seed: seed + 1, gain: 0.10)
    }
    /// The vibrato voice only joins held notes; short notes stay plain.
    private static func vibratoLine(_ length: Float) -> [TonePartial] { length > 0.5 ? TonePartial.pure : [] }

    private static func whistle(_ note: inout ToneCanvas, _ midi: Float, seconds: Float, seed: Int) {
        let f = hertz(midi: midi), length = seconds + 0.05
        note.reset(seconds: length)
        note.tone(0, length, f * 1.06, to: f, sweep: 0.035, [TonePartial(ratio: 1, gain: 1), TonePartial(ratio: 2, gain: 0.16), TonePartial(ratio: 3, gain: 0.05)],
                  env: .hold(0.022, 0.06), vibrato: Vibrato(rate: 5.8, depth: 0.22, delay: 0.22), gain: 0.95)
        note.noise(0, length, .band, f, q: 3, env: .hold(0.02, 0.05), seed: seed, gain: 0.05)
        note.noise(0, 0.05, .band, 4200, q: 0.8, env: .hit(0.012), seed: seed + 3, gain: 0.12)
    }
    private static func celesta(_ note: inout ToneCanvas, _ midi: Float, _ seconds: Float) {
        let f = hertz(midi: midi)
        note.reset(seconds: seconds)
        note.fm(0, seconds, f, ratio: 4, index: 0.55, indexDecay: 0.10, env: .hit(seconds * 0.24, attack: 0.002), gain: 0.85)
        note.tone(0, seconds, f * 2, env: .hit(seconds * 0.10), gain: 0.16)
    }
    private static func hit(_ mix: inout LoopMix, _ note: inout ToneCanvas, _ song: Song, _ bar: Int, _ at: Float, _ f: Float, decay: Float, slap: Float, gain: Float) {
        note.reset(seconds: decay * 5)
        note.drum(0, f, decay: decay, slap: slap, seed: bar * 17 + Int(at * 8), gain: 1)
        mix.add(note.samples, at: song.start(bar: bar, beat: at), gain: gain)
    }
    private static func bow(_ mix: inout LoopMix, _ note: inout ToneCanvas, _ song: Song, _ bar: Int, _ at: Float, _ midi: Float, beats: Float, gain: Float) {
        let f = hertz(midi: midi), length = beats * song.beat
        note.reset(seconds: length)
        note.ensemble(0, length, f, .strings(f), detune: [-5, 6], env: ToneEnvelope(attack: 0.012, decay: length * 0.6, release: 0.05), gain: 1)
        mix.add(note.samples, at: song.start(bar: bar, beat: at), gain: gain)
    }
    private static func shaker(_ mix: inout LoopMix, _ note: inout ToneCanvas, _ song: Song, _ bar: Int, _ at: Float, gain: Float) {
        note.reset(seconds: 0.09)
        note.noise(0, 0.09, .band, 6200, q: 0.8, env: .hit(0.018, attack: 0.008), seed: bar * 41 + Int(at * 8), gain: 1)
        mix.add(note.samples, at: song.start(bar: bar, beat: at), gain: gain)
    }
    private static func finish(_ calm: LoopMix, _ tension: LoopMix, calm level: Float) -> Theme {
        var calm = calm, tension = tension
        calm.master(rms: level, ceiling: 0.8); tension.master(rms: 0.10, ceiling: 0.8)
        return Theme(calm: calm, tension: tension)
    }
}
