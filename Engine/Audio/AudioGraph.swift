import AVFoundation

/// Immutable once rendered, so it may cross from the render tasks to the main actor.
nonisolated struct AudioClip: @unchecked Sendable {
    let buffer: AVAudioPCMBuffer
    var seconds: Double { Double(buffer.frameLength) / buffer.format.sampleRate }

    /// `right` empty = mono.
    init?(left: [Float], right: [Float] = [], rate: Double) {
        guard !left.isEmpty, let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: right.isEmpty ? 1 : 2),
              let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(left.count)), let data = b.floatChannelData else { return nil }
        data[0].update(from: left, count: left.count)
        if !right.isEmpty { data[1].update(from: right, count: min(left.count, right.count)) }
        b.frameLength = AVAudioFrameCount(left.count)
        buffer = b
    }
}

/// Background rendering of the whole sound bank.
nonisolated enum SoundRenderer {
    struct ThemeClips: Sendable { var region: Int, calm: AudioClip, tension: AudioClip }
    /// Music that belongs to moments rather than places, and the sound of each place.
    struct Score: Sendable { var story: AudioClip, boss: AudioClip, places: [AudioClip] }

    @concurrent static func effects() async -> [[AudioClip]] {
        await withTaskGroup(of: (Int, [AudioClip]).self) { group in
            for sound in SoundRecipe.allCases {
                group.addTask { (sound.rawValue, sound.takes()) }
            }
            var bank = [[AudioClip]](repeating: [], count: SoundRecipe.allCases.count)
            for await (index, clips) in group { bank[index] = clips }
            return bank
        }
    }
    @concurrent static func theme(_ region: Int) async -> ThemeClips? {
        let theme = MusicScore.perform(region: region), rate = Double(MusicScore.rate)
        guard let calm = AudioClip(left: theme.calm.left, right: theme.calm.right, rate: rate), let tension = AudioClip(left: theme.tension.left, rate: rate) else { return nil }
        return ThemeClips(region: region, calm: calm, tension: tension)
    }
    @concurrent static func score() async -> Score? {
        let rate = Double(MusicScore.rate), story = MusicScore.story(), boss = MusicScore.boss()
        let places = (0..<AudioGraph.themeCount).compactMap { AudioClip(left: MusicScore.ambience(region: $0).left, rate: rate) }
        guard places.count == AudioGraph.themeCount, let s = AudioClip(left: story.left, right: story.right, rate: rate), let b = AudioClip(left: boss.left, right: boss.right, rate: rate) else { return nil }
        return Score(story: s, boss: b, places: places)
    }
}

/// Node wiring:
///       voices, places -> effects bus --+--> master -> limiter -> output
///  themes, story, boss -> music bus ----+--> reverb --^
/// No render callbacks or completion handlers: with main-actor default isolation those closures would trap on the audio thread.
final class AudioGraph {
    static let voiceCount = 16
    nonisolated static let themeCount = 4
    let engine = AVAudioEngine()
    let effectsBus = AVAudioMixerNode(), musicBus = AVAudioMixerNode(), reverbSend = AVAudioMixerNode()
    let voices: [AVAudioPlayerNode], calm: [AVAudioPlayerNode], tension: [AVAudioPlayerNode], places: [AVAudioPlayerNode]
    let story = AVAudioPlayerNode(), boss = AVAudioPlayerNode()
    /// Wind, the ride's own voice and the ground under it, each with its speed control.
    let ride = (0..<3).map { _ in AVAudioPlayerNode() }, ridePitch = (0..<3).map { _ in AVAudioUnitVarispeed() }
    private let master = AVAudioMixerNode(), reverb = AVAudioUnitReverb()
    private let limiter = AVAudioUnitEffect(audioComponentDescription: AudioComponentDescription(
        componentType: kAudioUnitType_Effect, componentSubType: kAudioUnitSubType_PeakLimiter, componentManufacturer: kAudioUnitManufacturer_Apple, componentFlags: 0, componentFlagsMask: 0))

    /// Returns nil when there is no usable output. `offline` renders on demand instead of to hardware (used by tests).
    init?(offline: AVAudioFormat? = nil) {
        voices = (0..<Self.voiceCount).map { _ in AVAudioPlayerNode() }
        calm = (0..<Self.themeCount).map { _ in AVAudioPlayerNode() }
        tension = (0..<Self.themeCount).map { _ in AVAudioPlayerNode() }
        places = (0..<Self.themeCount).map { _ in AVAudioPlayerNode() }
        if let offline {
            do { try engine.enableManualRenderingMode(.offline, format: offline, maximumFrameCount: 1024) } catch { return nil }
        }
        let hardware = engine.outputNode.outputFormat(forBus: 0)
        guard hardware.sampleRate > 0, hardware.channelCount > 0,
              let mix = AVAudioFormat(standardFormatWithSampleRate: hardware.sampleRate, channels: 2),
              let effect = AVAudioFormat(standardFormatWithSampleRate: Double(SoundRecipe.rate), channels: 1),
              let stereo = AVAudioFormat(standardFormatWithSampleRate: Double(MusicScore.rate), channels: 2),
              let mono = AVAudioFormat(standardFormatWithSampleRate: Double(MusicScore.rate), channels: 1) else { return nil }

        for node in [effectsBus, musicBus, reverbSend, master, reverb, limiter] as [AVAudioNode] + voices + players + ridePitch { engine.attach(node) }
        for (r, p) in zip(ride, ridePitch) { engine.connect(r, to: p, format: effect); engine.connect(p, to: effectsBus, format: effect); r.volume = 0 }
        for v in voices { engine.connect(v, to: effectsBus, format: effect) }
        for t in calm { engine.connect(t, to: musicBus, format: stereo) }
        for t in tension { engine.connect(t, to: musicBus, format: mono) }
        for t in [story, boss] { engine.connect(t, to: musicBus, format: stereo) }
        for t in places { engine.connect(t, to: effectsBus, format: mono); t.volume = 0 }      // places belong to the effects volume
        for (i, bus) in [effectsBus, musicBus].enumerated() {
            engine.connect(bus, to: [AVAudioConnectionPoint(node: master, bus: i), AVAudioConnectionPoint(node: reverbSend, bus: i)], fromBus: 0, format: mix)
        }
        reverb.loadFactoryPreset(.mediumHall); reverb.wetDryMix = 100
        engine.connect(reverbSend, to: reverb, format: mix)
        engine.connect(reverb, to: master, fromBus: 0, toBus: 2, format: mix)
        engine.connect(master, to: limiter, format: mix)
        engine.connect(limiter, to: engine.mainMixerNode, format: mix)
        engine.mainMixerNode.outputVolume = 0.84                          // headroom above the limiter
        effectsBus.outputVolume = 0; musicBus.outputVolume = 0; reverbSend.outputVolume = 0.2
    }

    func start() -> Bool {
        if engine.isRunning { return true }
        engine.prepare()
        do { try engine.start(); return engine.isRunning } catch { return false }
    }

    /// After a hardware change the engine has stopped; the mixer re-adopts the new output format.
    func rewireOutput() {
        let format = engine.outputNode.outputFormat(forBus: 0)
        guard !engine.isInManualRenderingMode, format.sampleRate > 0, format.channelCount > 0 else { return }
        engine.disconnectNodeOutput(engine.mainMixerNode)
        engine.connect(engine.mainMixerNode, to: engine.outputNode, format: format)
    }

    func stopPlayers() { for node in voices + players { node.stop() } }

    private var players: [AVAudioPlayerNode] { calm + tension + places + ride + [story, boss] }

    func loop(_ player: AVAudioPlayerNode, _ clip: AudioClip) {
        guard engine.isRunning else { return }
        player.scheduleBuffer(clip.buffer, at: nil, options: .loops); player.play()
    }

    /// Starts both layers of a theme on the same sample.
    func startTheme(_ i: Int, _ clips: SoundRenderer.ThemeClips) {
        guard engine.isRunning else { return }
        calm[i].scheduleBuffer(clips.calm.buffer, at: nil, options: .loops)
        tension[i].scheduleBuffer(clips.tension.buffer, at: nil, options: .loops)
        var when: AVAudioTime?
        if let now = calm[i].lastRenderTime, now.isSampleTimeValid {
            when = AVAudioTime(sampleTime: now.sampleTime + AVAudioFramePosition(now.sampleRate * 0.08), atRate: now.sampleRate)
        }
        calm[i].play(at: when); tension[i].play(at: when)
    }
    func stopTheme(_ i: Int) { calm[i].stop(); tension[i].stop() }
}
