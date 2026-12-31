import AVFoundation
import simd

/// Music and sound effects: made by the game itself, with recordings (`Recording`) for steps, blows, things that break and the menus.
final class AudioDirector {
    var musicVolume: Float = 0.7
    var effectsVolume: Float = 0.9 { didSet { graph?.effectsBus.outputVolume = clamp(effectsVolume, 0, 1) } }

    private struct Voice { var sound = SoundRecipe.uiTap; var level: Float = 0, pan: Float = 0; var startedAt = 0.0, endsAt = 0.0 }
    private struct History { var last = -100.0, take = 0, streak = 0 }

    private(set) var graph: AudioGraph?
    private var bank: [[AudioClip]] = []
    private var themes = [SoundRenderer.ThemeClips?](repeating: nil, count: AudioGraph.themeCount)
    private var playingThemes = [Bool](repeating: false, count: AudioGraph.themeCount)
    private var fades = [Float](repeating: 0, count: AudioGraph.themeCount)
    private var score: SoundRenderer.Score?
    private var storyFade: Float = 0, bossFade: Float = 0, storyOn = false, bossOn = false
    private var placeFades = [Float](repeating: 0, count: AudioGraph.themeCount), placeOn = [Bool](repeating: false, count: AudioGraph.themeCount)
    private var voices = [Voice](repeating: Voice(), count: AudioGraph.voiceCount)
    private var history = [History](repeating: History(), count: SoundRecipe.allCases.count)
    private var tension: Float = 0, duck: Float = 1, duckLeft: Float = 0, space: Float = 0.2
    private let riding = RideVoices()
    private var started = false, paused = false, interrupted = false
    private var retryAt = 0.0
    private let recorded = SoundRecipe.allCases.map(\.recording)
    private var random = SeededRandom(0x7175)
    private var observers = ObserverBag()
    private let offline: AVAudioFormat?

    /// `offline` drives the same graph without hardware so tests can capture the exact mix.
    init(offline: AVAudioFormat? = nil) { self.offline = offline }

    var isLoaded: Bool { !bank.isEmpty && score != nil && themes.allSatisfy { $0 != nil } }

    // MARK: Lifecycle

    /// Starts the engine; must never throw or crash when audio is unavailable.
    func start() {
        guard !started else { return }
        started = true
        activateSession(); observe(); rebuild()
        Task { [weak self] in
            let bank = await SoundRenderer.effects()
            self?.bank = bank
        }
        Task { [weak self] in
            let score = await SoundRenderer.score()
            self?.score = score
        }
        Task { [weak self] in
            let loops = await RideLoops.render()
            self?.riding.loops = loops
        }
        for region in 0..<AudioGraph.themeCount {
            Task { [weak self] in
                let clips = await SoundRenderer.theme(region)
                self?.themes[region] = clips
            }
        }
    }
    func pause() { paused = true; graph?.engine.pause() }
    func resume() { paused = false; interrupted = false; activateSession(); recover() }

    private var now: Double {
        if let engine = graph?.engine, engine.isInManualRenderingMode { return Double(engine.manualRenderingSampleTime) / engine.manualRenderingFormat.sampleRate }
        return ProcessInfo.processInfo.systemUptime
    }

    private func rebuild() {
        graph = AudioGraph(offline: offline)
        forgetPlayback()
        graph?.effectsBus.outputVolume = clamp(effectsVolume, 0, 1)
        recover()
    }
    private func forgetPlayback() {
        for i in playingThemes.indices { playingThemes[i] = false; fades[i] = 0; placeOn[i] = false; placeFades[i] = 0 }
        storyOn = false; bossOn = false; storyFade = 0; bossFade = 0; riding.forget()
        for i in voices.indices {                                    // idle voices rest at a spread of levels, see `voice(for:)`
            voices[i] = Voice(level: 0.9 * pow(0.78, Float(i)))
            graph?.voices[i].volume = voices[i].level; graph?.voices[i].pan = 0
        }
    }
    /// Brings a stopped engine back. Safe to call at any time.
    private func recover() {
        guard started, !paused, !interrupted, let graph, !graph.engine.isRunning else { return }
        if !graph.start() { retryAt = now + 2 }
    }

    private func activateSession() {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default)
        try? session.setActive(true)
        #endif
    }

    private func observe() {
        observers.add(.AVAudioEngineConfigurationChange) { [weak self] note in
            let source = note.object.map { ObjectIdentifier($0 as AnyObject) }
            MainActor.assumeIsolated {
                guard let self, let graph = self.graph, source == nil || source == ObjectIdentifier(graph.engine) else { return }
                graph.stopPlayers(); self.forgetPlayback(); graph.rewireOutput(); self.recover()
            }
        }
        #if os(iOS)
        observers.add(AVAudioSession.interruptionNotification) { [weak self] note in
            let began = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.began.rawValue
            MainActor.assumeIsolated {
                guard let self else { return }
                self.interrupted = began
                if began { self.graph?.engine.pause() } else {
                    self.graph?.stopPlayers(); self.forgetPlayback(); self.activateSession(); self.recover()
                }
            }
        }
        observers.add(AVAudioSession.routeChangeNotification) { [weak self] _ in MainActor.assumeIsolated { self?.recover() } }
        observers.add(AVAudioSession.mediaServicesWereResetNotification) { [weak self] _ in
            MainActor.assumeIsolated { self?.activateSession(); self?.rebuild() }
        }
        #endif
    }

    // MARK: SoundRecipe effects

    func play(_ cue: SoundCue, at position: Vec3?, listener: Vec3, listenerYaw: Float) {
        guard let graph, graph.engine.isRunning, !paused, !bank.isEmpty, effectsVolume > 0.001 else { return }
        let sound = SoundRecipe(cue), traits = sound.traits, slot = sound.rawValue, time = now, takes = bank[slot]
        guard !takes.isEmpty, time - history[slot].last >= Double(traits.spacing) else { return }

        var level = traits.gain * random.range(0.9, 1.05), pan: Float = 0
        if let position {
            let offset = position - listener, distance = offset.length
            let beyond = max(distance - traits.reach, 0) / (traits.reach * 1.4)
            level /= 1 + beyond * beyond * 2 + beyond
            pan = clamp(simd_dot(offset, yawRight(listenerYaw)) / max(distance, 5) * 0.75, -1, 1)   // centred when close
        }
        guard level > 0.008, let v = voice(for: sound, traits, level: level, pan: pan, time: time) else { return }

        let take = nextTake(slot, count: takes.count, melodic: traits.melodic, time: time), node = graph.voices[v]
        node.volume = level; node.pan = pan
        node.scheduleBuffer(takes[take].buffer, at: nil, options: .interrupts)
        if !node.isPlaying { node.play() }
        voices[v] = Voice(sound: sound, level: level, pan: pan, startedAt: time, endsAt: time + takes[take].seconds)
        duckLeft = max(duckLeft, traits.duck * min(level / traits.gain * 1.2, 1))
    }

    /// Never the same take twice running; melodic sounds climb their scale while repeats keep coming.
    private func nextTake(_ slot: Int, count: Int, melodic: Bool, time: Double) -> Int {
        var h = history[slot]
        if melodic {
            h.streak = time - h.last < 0.9 && h.last >= 0 ? h.streak + 1 : 0
            h.take = h.streak < count ? h.streak : count - 1 - [2, 1, 0, 1][h.streak % 4]
        } else if count > 1 {
            let before = h.take, files = recorded[slot]?.takes == count ? recorded[slot]?.files.count ?? 1 : 1
            h.take = (h.take + 1 + Int(random.unit() * Float(count - 1))) % count
            if files > 1, h.take % files == before % files { h.take = (h.take + 1) % count }       // nor the same recording at another pitch
        }
        h.last = time; history[slot] = h
        return h.take
    }

    /// A free voice, or the least important one that this sound may cut off. The mixer ramps volume and pan over its first
    /// slice, so the free voice already closest to the wanted settings gives the cleanest attack.
    private func voice(for sound: SoundRecipe, _ traits: SoundRecipe.Traits, level: Float, pan: Float, time: Double) -> Int? {
        var same = 0, oldestSame = -1, free = -1, closest = Float.infinity, weakest = -1, weakestScore = Float.infinity
        for (i, v) in voices.enumerated() {
            if v.endsAt <= time {
                let mismatch = abs(log2(max(v.level, 0.004) / level)) + 2 * abs(v.pan - pan)
                if mismatch < closest { closest = mismatch; free = i }
                continue
            }
            if v.sound == sound { same += 1; if oldestSame < 0 || v.startedAt < voices[oldestSame].startedAt { oldestSame = i } }
            let remaining = Float((v.endsAt - time) / max(v.endsAt - v.startedAt, 0.01))
            let score = Float(v.sound.traits.priority) * 10 + v.level * remaining
            if score < weakestScore { weakestScore = score; weakest = i }
        }
        if same >= traits.limit {
            guard free >= 0 else { return oldestSame }
            graph?.voices[oldestSame].volume = 0                        // the mixer ramps the old copy out: no click from a cut tail
            voices[oldestSame].level = 0; voices[oldestSame].endsAt = time
        }
        if free >= 0 { return free }
        return weakest >= 0 && voices[weakest].sound.traits.priority <= traits.priority ? weakest : nil
    }

    // MARK: Music

    /// 0 by day, 1 at night: the birds of the wood fall quiet.
    var night: Float = 0
    private var hush: Float = 0

    /// Per frame: cross-fades region music; intensity 0...1 = nearby enemies / boss. `mood` is `world.scoreMood`:
    /// the tale and the Snuffer have music of their own, which the region steps aside for.
    func update(region: Int, intensity: Float, dt: Float, mood: ScoreMood = .explore, ride: RideSound? = nil) {
        guard started, let graph else { return }
        guard graph.engine.isRunning else {
            if !paused, !interrupted, now >= retryAt { recover() }
            return
        }
        let dt = clamp(dt, 0, 0.1), current = clampIndex(region)
        let goal = clamp(intensity, 0, 1)
        riding.update(ride, graph: graph, dt: dt)
        tension = damp(tension, goal, goal > tension ? 1.8 : 0.45, dt)
        duckLeft = max(duckLeft - dt, 0); hush = damp(hush, clamp(night, 0, 1), 0.8, dt)
        storyFade = glide(storyFade, mood == .story, rise: 1.6, fall: 2.6, dt); bossFade = glide(bossFade, mood == .boss, rise: 0.9, fall: 3, dt)
        let regional = cos(max(storyFade, bossFade) * .pi / 2)
        if let score {
            run(graph.story, score.story, on: &storyOn, level: sin(storyFade * .pi / 2) * cos(bossFade * .pi / 2))
            run(graph.boss, score.boss, on: &bossOn, level: sin(bossFade * .pi / 2))
            for i in placeFades.indices {
                placeFades[i] = glide(placeFades[i], i == current, rise: 2.5, fall: 2.5, dt)
                run(graph.places[i], score.places[i], on: &placeOn[i], level: placeFades[i] * (i == 0 ? 1 - 0.6 * hush : 1) * lerp(1, 0.45, max(bossFade, smoothstep01(tension))))
            }
        }
        duck = damp(duck, duckLeft > 0 ? 0.32 : 1, duckLeft > 0 ? 9 : 1.1, dt)

        for i in fades.indices {
            let goal: Float = i == current ? 1 : 0
            guard let clips = themes[i] else { continue }
            if goal > 0, !playingThemes[i] { graph.startTheme(i, clips); playingThemes[i] = true }
            guard playingThemes[i] else { continue }
            fades[i] = goal > fades[i] ? min(fades[i] + dt / 2.4, 1) : max(fades[i] - dt / 3.0, goal)
            let level = sin(fades[i] * .pi / 2)                                            // equal power
            graph.calm[i].volume = level * regional
            graph.tension[i].volume = level * regional * smoothstep01(tension) * 0.85
            if fades[i] == 0, goal == 0 { graph.stopTheme(i); playingThemes[i] = false }
        }
        graph.musicBus.outputVolume = clamp(musicVolume, 0, 1) * duck * 0.85
        space = damp(space, [0.14, 0.32, 0.18, 0.44][current], 0.8, dt)
        graph.reverbSend.outputVolume = space
    }
    private func glide(_ x: Float, _ up: Bool, rise: Float, fall: Float, _ dt: Float) -> Float { up ? min(x + dt / rise, 1) : max(x - dt / fall, 0) }
    /// Starts a loop when it is first wanted and stops it once it has faded out.
    private func run(_ player: AVAudioPlayerNode, _ clip: AudioClip, on: inout Bool, level: Float) {
        if level > 0, !on { graph?.loop(player, clip); on = true }
        guard on else { return }
        player.volume = level
        if level <= 0 { player.stop(); on = false }
    }
    private func clampIndex(_ region: Int) -> Int { min(max(region, 0), AudioGraph.themeCount - 1) }
}

private extension SoundRecipe {
    init(_ cue: SoundCue) {
        self = switch cue {
        case .jump: .jump; case .doubleJump: .doubleJump; case .land: .land; case .footstep: .footstep; case .dash: .dash
        case .swing: .swing; case .spin: .spin; case .stomp: .stomp; case .hitEnemy: .hitEnemy; case .enemyDefeated: .enemyDefeated
        case .hurt: .hurt; case .defeated: .defeated; case .respawn: .respawn; case .glimmer: .glimmer; case .bigGlimmer: .bigGlimmer
        case .petal: .petal; case .toolGet: .toolGet; case .toolSwitch: .toolSwitch; case .ember: .ember; case .gust: .gust
        case .seedThrow: .seedThrow; case .explosion: .explosion; case .spring: .spring; case .checkpoint: .checkpoint; case .lantern: .lantern
        case .gate: .gate; case .breakRock: .breakRock; case .pinwheel: .pinwheel; case .enemyAlert: .enemyAlert; case .enemyShoot: .enemyShoot
        case .bossRoar: .bossRoar; case .bossSlam: .bossSlam; case .bossHurt: .bossHurt; case .victory: .victory; case .uiTap: .uiTap
        case .talk: .talk; case .denied: .denied
        case .counter: .counter; case .perfectDodge: .perfectDodge; case .finisher: .finisher
        case .questBegun: .questBegun; case .questDone: .questDone; case .page: .page; case .companion: .companion; case .bell: .bell
        case .humA: .humA; case .humB: .humB; case .humC: .humC; case .humD: .humD
        case .rideCall: .rideCall; case .rideHop: .rideHop; case .rideLand: .rideLand; case .rideBoost: .rideBoost; case .rideBump: .rideBump
        case .rideTrick: .rideTrick; case .rideBell: .rideBell; case .rideSkid: .rideSkid; case .rideRail: .rideRail
        case .stepGrass: .stepGrass; case .stepWood: .stepWood; case .stepStone: .stepStone; case .stepSnow: .stepSnow; case .landWood: .landWood
        case .landStone: .landStone; case .landSnow: .landSnow; case .breakWood: .breakWood; case .coins: .coins; case .dress: .dress
        case .uiConfirm: .uiConfirm; case .uiBack: .uiBack
        }
    }
}

/// Removes its notification observers when released. Callbacks arrive on the main queue.
private final class ObserverBag {
    private nonisolated(unsafe) var tokens: [any NSObjectProtocol] = []   // written on the main actor only; read once more in deinit
    func add(_ name: Notification.Name, _ body: @escaping @Sendable (Notification) -> Void) {
        tokens.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main, using: body))
    }
    deinit { for t in tokens { NotificationCenter.default.removeObserver(t) } }
}
