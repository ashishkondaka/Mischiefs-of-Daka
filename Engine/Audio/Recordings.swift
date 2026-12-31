import AVFoundation

/// Recorded sounds that stand in for a code-made one, or lie on top of it. The files come from Tools/sounds.py: mono, 44.1 kHz, trimmed, faded, and already as loud as
/// the sound they replace. When one cannot be read the game goes on with the sounds it makes itself.
nonisolated struct Recording: Sendable {
    let files: [String]
    /// Versions kept ready. More than there are files: the others are the same steps bent to another pitch.
    var takes: Int
    /// Widest change of pitch, in semitones.
    var bend: Float
    /// Level of the code-made sound underneath, and of the recording.
    var code: Float, level: Float

    init(_ name: String, _ count: Int, takes: Int? = nil, bend: Float = 0.9, code: Float = 0, level: Float = 1) {
        files = (1...count).map { "\(name)-\($0).caf" }
        self.takes = takes ?? count * 2; self.bend = bend; self.code = code; self.level = level
    }

    /// Reads a file of at most four seconds; nil when it is missing or not what we expect.
    static func samples(_ url: URL) -> [Float]? {
        guard let file = try? AVAudioFile(forReading: url), file.processingFormat.sampleRate == Double(SoundRecipe.rate), file.processingFormat.channelCount == 1,
              file.length > 64, file.length < AVAudioFramePosition(SoundRecipe.rate) * 4,
              let b = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)), (try? file.read(into: b)) != nil,
              let data = b.floatChannelData, b.frameLength > 64 else { return nil }
        return Array(UnsafeBufferPointer(start: data[0], count: Int(b.frameLength)))
    }

    /// The same sound, `semitones` higher and so much shorter.
    static func bent(_ x: [Float], by semitones: Float) -> [Float] {
        guard semitones != 0, x.count > 4 else { return x }
        let step = Double(exp2(semitones / 12)), last = x.count - 1
        return (0..<Int(Double(last) / step)).map { i in
            let at = Double(i) * step, k = Int(at), t = Float(at - Double(k)), a = x[max(k - 1, 0)], b = x[k], c = x[min(k + 1, last)], d = x[min(k + 2, last)]
            return b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)))
        }
    }

    /// Every version of the sound, or nil when a file fails. Neighbours in the list come from different files.
    func perform(over sound: SoundRecipe, find: (String) -> URL? = Media.url) -> [[Float]]? {
        let sources = files.compactMap { find($0).flatMap(Self.samples) }
        guard sources.count == files.count, !sources.isEmpty else { return nil }
        var random = ToneNoise(9_001 + sound.rawValue * 37)
        return (0..<takes).map { i in
            var x = Self.bent(sources[i % sources.count], by: i == 0 ? 0 : random.range(-bend, bend))
            if level != 1 { for k in x.indices { x[k] *= level } }
            if code > 0 {
                let made = sound.render(variant: i)
                if made.count > x.count { x += [Float](repeating: 0, count: made.count - x.count) }
                for k in made.indices { x[k] += made[k] * code }
            }
            let top = x.reduce(0) { max($0, abs($1)) }
            if top > 0.9 { let g = 0.9 / top; for k in x.indices { x[k] *= g } }
            return x
        }
    }
}

nonisolated extension SoundRecipe {
    /// What was recorded for this sound. Magic, bosses, Nib, the rides and the music are made by the game alone.
    var recording: Recording? {
        switch self {
        case .footstep: Recording("step-earth", 6)
        case .stepGrass: Recording("step-grass", 5)
        case .stepWood: Recording("step-wood", 5)
        case .stepStone: Recording("step-stone", 5)
        case .stepSnow: Recording("step-snow", 5)
        case .land: Recording("land-earth", 3)
        case .landWood: Recording("land-wood", 3)
        case .landStone: Recording("land-stone", 3)
        case .landSnow: Recording("land-snow", 3)
        case .hitEnemy: Recording("hit", 5, code: 0.4, level: 0.8)
        case .breakRock: Recording("break-rock", 4, takes: 6, code: 0.4, level: 0.8)
        case .breakWood: Recording("break-wood", 4, takes: 6)
        case .glimmer: Recording("glint", 4, takes: 8, bend: 0.4, code: 0.94, level: 0.5)
        case .coins: Recording("coins", 2, takes: 4)
        case .gate: Recording("gate", 1, takes: 1, code: 0.6, level: 0.7)
        case .toolSwitch: Recording("equip", 3, code: 0.4, level: 0.8)
        case .dress: Recording("dress", 3)
        case .uiTap: Recording("ui-tap", 2, takes: 4, bend: 0.25)
        case .uiConfirm: Recording("ui-confirm", 1, takes: 1)
        case .uiBack: Recording("ui-back", 2, takes: 2, bend: 0)
        case .denied: Recording("denied", 1, takes: 1)
        default: nil
        }
    }
    /// The code-made sound that steps in when the files of a newer one are missing.
    var elder: SoundRecipe {
        switch self {
        case .stepGrass, .stepWood, .stepStone, .stepSnow: .footstep
        case .landWood, .landStone, .landSnow: .land
        case .breakWood: .breakRock
        case .coins: .glimmer
        case .dress: .toolSwitch
        case .uiConfirm, .uiBack: .uiTap
        default: self
        }
    }
    /// All versions of the sound, ready to play.
    func takes(find: (String) -> URL? = Media.url) -> [AudioClip] {
        let made = recording?.perform(over: self, find: find) ?? (0..<traits.variants).map { render(variant: $0) }
        return made.compactMap { AudioClip(left: $0, rate: Double(Self.rate)) }
    }
}
