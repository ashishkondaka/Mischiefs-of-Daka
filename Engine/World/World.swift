import Foundation
import Darwin
import simd

/// Owns the whole simulation. No rendering, UI or audio in here, so it runs headless in tests.
final class World {
    enum Phase { case playing, fallen, victory }
    let level: LevelData
    let collision: CollisionWorld
    let player: Player
    let camera = FollowCamera()
    let enemies: EnemySystem
    let objects: ObjectSystem
    let tools = ToolSystem()
    let particles = ParticleSystem()
    let quests: QuestSystem
    let companion: Companion
    let cutscenes = CutsceneDirector()
    let rides: RideSystem
    var daytime = DayClock()                                     // the hour the player chose to play in; only the light follows it
    /// Guardians that stand on their gate road in this world. Their gates wait for them as well as for the lantern.
    let guarding: Set<Guardian>
    /// The last line anybody said, with its mood.
    var speaking: Dialogue?
    var progress: Progress
    var outfit = Outfit()
    var events: [GameEvent] = []
    private(set) var time: Float = 0
    private(set) var phase: Phase = .playing
    private(set) var region = -1
    private(set) var look = EnvironmentLook()
    private var phaseTimer: Float = 0
    private var reveal: Float = 0                                // seconds of fade-in left after a respawn
    private(set) var hitStop: Float = 0
    /// Tool, swap and interact taps made during a freeze-frame (Player keeps its own jump/attack/dash presses).
    private var held = InputState()
    private var lastDt: Float = 1 / 60

    /// `guarding` is asked of the enemy system; tests may name the guardians themselves.
    init(level: LevelData, progress saved: Progress = Progress(), guarding: Set<Guardian>? = nil) {
        let cp = level.checkpoints.first { $0.index == saved.checkpoint } ?? level.checkpoints.first
        var progress = saved
        progress.honourOldJourneys(checkpoint: cp)
        if let cp { progress.honourOldRides(at: cp, level) }
        var named = level                                        // names live in one place, whatever the builders wrote
        if named.regions.count == 4 { for i in 0..<4 { named.regions[i].name = RegionNames.title[i]; named.regions[i].subtitle = RegionNames.subtitle[i] } }
        self.level = named; self.progress = progress
        collision = CollisionWorld(staticMesh: level.collision)
        player = Player(position: cp?.position ?? .zero, yaw: cp?.yaw ?? 0)
        player.health = progress.maxHealth
        enemies = EnemySystem(level: level, progress: progress)
        let guards = guarding ?? enemies.keepers
        self.guarding = guards
        objects = ObjectSystem(level: named, progress: progress, guarding: guards)
        quests = QuestSystem(level: level, progress: progress, collision: collision)
        companion = Companion(progress: progress, at: player.position)
        rides = RideSystem(level: level)
        objects.registerColliders(world: self)
        camera.snap(behind: player)
        look = targetLook(at: player.position)
        for g in enemies.guardians { g.prepare(world: self) }              // each feels its floor now: on the ride up to the gate it would hold up a picture
    }

    func play(_ s: SoundCue, at p: Vec3? = nil) { events.append(.sound(s, at: p)) }
    func shake(_ a: Float) { camera.addShake(a); events.append(.shake(a)) }
    /// Freeze-frame on heavy hits.
    func addHitStop(_ s: Float) { hitStop = max(hitStop, min(s, 0.12)) }
    func drainEvents() -> [GameEvent] { defer { events.removeAll(keepingCapacity: true) }; return events }

    /// Route an attack volume to everything that can be hit.
    @discardableResult func applyHit(_ hit: Hit) -> Int { enemies.receive(hit, world: self) + objects.receive(hit, world: self) + quests.receive(hit, world: self) }

    func finishGame() {
        guard phase != .victory else { return }
        phase = .victory; phaseTimer = 0; progress.finished = true; progress.endingPending = true
        play(.victory); events.append(.victory)
    }
    /// The ending has been on screen. Until then every load leads back to it. Happens by itself `endingTime` seconds after the finale.
    func endingShown() { progress.endingPending = false }
    static let endingTime: Float = 4

    func regionIndex(at p: Vec3) -> Int {
        var best = 0, bd = Float.infinity
        for (i, r) in level.regions.enumerated() { let d = simd_length((simd_clamp(p, r.min, r.max) - p).flat); if d < bd { bd = d; best = i } }
        return best
    }
    private func targetLook(at p: Vec3) -> EnvironmentLook {
        guard !level.regions.isEmpty else { return EnvironmentLook() }
        let r = regionIndex(at: p)
        if r == 3, progress.litLanterns.contains(3) { return daytime.light(Self.dawn, region: r, earned: true) }
        var look = level.regions[r].look
        if r == 3 { look = Observatory.warmed(look, lamps: quests.found(.rooms, progress)) }
        if r == 1, progress.has(.star) { look.starAmount = max(look.starAmount, 0.9) }       // Mica's sky stays
        return daytime.light(look, region: r)
    }
    /// Straight to a remembered hour, or nil for the tale's own light.
    func restore(hour: Float?) { daytime.restore(hour); look = targetLook(at: player.position) }
    /// The first morning, over the Skyhearth, once the last lantern is lit.
    private static let dawn = EnvironmentLook(sunDirection: Vec3(-0.72, 0.36, 0.42).unit, sunColor: Vec3(4.1, 2.5, 1.45), ambientSky: Vec3(0.52, 0.46, 0.62), ambientGround: Vec3(0.42, 0.29, 0.22),
                                              skyZenith: Vec3(0.30, 0.44, 0.92), skyHorizon: Vec3(1.30, 0.80, 0.62), fogColor: Vec3(1.06, 0.76, 0.66), fogDensity: 0.005, starAmount: 0.08, exposure: 1)


    /// Nanoseconds inside `step`, for the steps harness. Nil while playing, so the clock is not read.
    static var stepMeter: ((World, UInt64) -> Void)?
    /// Nanoseconds inside `buildScene`. Nil while playing.
    static var sceneMeter: ((World, UInt64) -> Void)?

    func step(dt frameDt: Float, input frameInput: InputState) {
        let watching = Self.stepMeter != nil
        let mark = watching ? clock_gettime_nsec_np(CLOCK_UPTIME_RAW) : 0
        defer { if watching, let meter = Self.stepMeter { meter(self, clock_gettime_nsec_np(CLOCK_UPTIME_RAW) &- mark) } }
        var input = frameInput
        let frame = min(max(frameDt, 0), 0.1)
        lastDt = max(frame, 1e-4)
        progress.playTime += frame
        var left = frame
        while left > 1e-5 {                                   // sub-steps of at most 1/60 s
            let dt = min(left, 1 / 60); left -= dt
            time += dt
            if hitStop > 0 {
                hitStop -= dt
                held.toolPressed = held.toolPressed || input.toolPressed; held.interactPressed = held.interactPressed || input.interactPressed; held.ridePressed = held.ridePressed || input.ridePressed
                if input.cycleTool != 0 { held.cycleTool = input.cycleTool }
                input.toolPressed = false; input.interactPressed = false; input.ridePressed = false; input.cycleTool = 0
                particles.update(world: self, dt: dt * 0.2); enemies.shiver(dt); camera.update(world: self, input: input, dt: dt); input.look = .zero
                continue
            }
            input.toolPressed = input.toolPressed || held.toolPressed; input.interactPressed = input.interactPressed || held.interactPressed; input.ridePressed = input.ridePressed || held.ridePressed
            if input.cycleTool == 0 { input.cycleTool = held.cycleTool }
            held = InputState()
            // A scene takes the controls and holds the Gloams still; slow motion holds back everybody, Daka least.
            let onStage = cutscenes.isPlaying || (objects.isAdmiring && cutscenes.enabled)
            var live = phase == .playing && !onStage ? input : InputState()
            if onStage { player.invulnerable = max(player.invulnerable, 0.6) }
            let slow = pace(dt), foeDt = dt * slow, heroDt = dt * (1 - (1 - slow) * 0.35)
            objects.updatePlatforms(world: self, dt: heroDt)
            rides.update(world: self, input: &live, onStage: onStage, dt: heroDt)
            player.update(world: self, input: live, dt: heroDt)
            if player.mount != nil { live.toolPressed = false; live.toolHeld = false; live.attackPressed = false }
            tools.update(world: self, input: live, dt: heroDt)
            quests.update(world: self, dt: dt)                      // before the fighting: a scene wins over a fight that is about to start
            if !cutscenes.isPlaying, !onStage { enemies.update(world: self, dt: foeDt) }
            objects.update(world: self, input: live, dt: dt)
            cutscenes.update(world: self, dt: dt)
            companion.update(world: self, dt: dt)
            particles.update(world: self, dt: foeDt)
            camera.update(world: self, input: onStage ? InputState() : input, dt: dt)
            updatePhase(dt)
            input.clearEdges()
        }
        if !level.regions.isEmpty {
            let r = regionIndex(at: player.position)
            if r != region { region = r; events.append(.banner(title: level.regions[r].name, subtitle: level.regions[r].subtitle)) }
        }
        daytime.update(dt: frame, held: frameInput.timeHeld, onStage: cutscenes.isPlaying || phase == .victory, cut: cutscenes.isPlaying, region: regionIndex(at: player.position))
        look = .mix(look, targetLook(at: player.position), 1 - exp(-daytime.quickness * lastDt))
    }

    private var wasAdmiring = false

    // MARK: Slow motion

    private var slowScale: Float = 1, slowLeft: Float = 0
    /// Slows the Gloams to `scale` and Daka to about a third of that loss, then eases back at the end.
    func slowMotion(scale: Float, seconds: Float) {
        guard slowLeft <= 0 || scale <= slowScale else { return }          // a weaker request never stretches a stronger one
        slowScale = clamp(scale, 0.05, 1); slowLeft = max(slowLeft, seconds)
    }
    private func pace(_ dt: Float) -> Float {
        guard slowLeft > 0 else { return 1 }
        slowLeft = max(slowLeft - dt, 0)
        return lerp(1, slowScale, smoothstep01((slowLeft + dt) / 0.15))
    }

    // MARK: The tale, for the screen

    /// The scene that is playing, if any. While it is not nil, controls are off: show the line and a Skip button, hide the rest.
    var cutscene: CutsceneState? { cutscenes.state }
    func skipCutscene() { cutscenes.skip(world: self) }
    /// A tap during a scene: on to the next line.
    func advanceCutscene() { cutscenes.advance(world: self) }
    /// The question waiting for an answer, if any.
    var choice: ChoicePrompt? { quests.choice }
    @discardableResult func answer(_ option: Int) -> Bool { quests.answer(option, world: self) }
    var questLog: QuestLog { quests.log(self) }

    /// Spends glimmers on an improvement. False, and nothing changes, when there are too few or there is nothing left to improve.
    @discardableResult func buy(_ u: Upgrade) -> Bool {
        let hearts = progress.maxHealth
        guard progress.buy(u) else { play(.denied); return false }
        play(.coins, at: player.position); play(.toolGet, at: player.position); particles.emit(.glimmerPop, at: player.chest, scale: 2)
        if u == .coat, progress.level(of: u) != 2, progress.maxHealth == hearts { progress.maxHealth += 1 }       // the hearts of the first and third lining
        if progress.maxHealth > hearts { player.health = progress.maxHealth }
        return true
    }

    // MARK: Guardians

    /// Awake once the region's lantern is lit, until beaten.
    func guardianAwake(_ g: Guardian) -> Bool { guarding.contains(g) && progress.litLanterns.contains(g.rawValue) && !progress.beatenGuardians.contains(g) }
    /// Call once when a guardian is freed. Its gate, its scene and the journal follow by themselves.
    func guardianBeaten(_ g: Guardian) { progress.beatenGuardians.insert(g) }
    /// Call when a guardian shrugs off a blow for want of an item: Nib says what is missing, now and then.
    func guardianShrugged(_ g: Guardian) { quests.shrug(g, world: self) }

    func say(_ d: Dialogue) {
        events.append(.message(speaker: d.speaker, text: d.text)); speaking = d
        play(d.speaker == "Nib" ? .companion : .talk, at: player.position)
        if d.speaker == "Nib" { companion.spoke() }
    }
    func say(_ lines: [Dialogue]) { lines.forEach { say($0) } }

    /// What the music should be doing now.
    var scoreMood: ScoreMood {
        if cutscenes.isPlaying { return .story }
        if enemies.bossStatus != nil { return .boss }
        let hunted = enemies.enemies.contains { $0.alive && $0.state != .patrol && $0.state != .goHome && simd_distance_squared($0.position, player.position) < 14 * 14 }
        return hunted ? .danger : .explore
    }

    private func updatePhase(_ dt: Float) {
        phaseTimer += dt; reveal = max(reveal - dt, 0)
        switch phase {
        case .playing:
            let kill = level.regions.isEmpty ? -20 : level.regions[regionIndex(at: player.position)].killY
            if let haven = player.mount?.haven {                      // off the road: no harm done, and no long wait either
                let p = player.position, lost = !player.grounded && p.y < haven.at.y - 9 && collision.raycast(origin: p, direction: Vec3(0, -1, 0), maxDistance: 25) == nil
                if p.y < kill || lost { phase = .fallen; phaseTimer = 0; play(.hurt) }
            } else if player.position.y < kill {
                particles.emit(.waterSplash, at: player.position)
                if !player.keepsLastHeart(1, self) { player.health -= 1 }
                events.append(.playerHurt)
                phase = .fallen; phaseTimer = 0; play(player.isDead ? .defeated : .hurt)
            } else if player.isDead { phase = .fallen; phaseTimer = 0; play(.defeated) }
        case .fallen:
            if player.mount?.haven != nil, !player.isDead { if phaseTimer > 0.45 { backOnTheRoad() } } else if phaseTimer > (player.isDead ? 1.6 : 0.7) { respawn() }
        case .victory:
            if progress.endingPending, phaseTimer > Self.endingTime { endingShown() }
            // Nobody falls out of the happy end: back to the last lamp post, unhurt.
            guard !level.regions.isEmpty, player.position.y < level.regions[regionIndex(at: player.position)].killY else { break }
            let cp = level.checkpoints.first { $0.index == progress.checkpoint } ?? level.checkpoints.first
            player.teleport(to: cp?.position ?? .zero, yaw: cp?.yaw ?? 0); player.health = progress.maxHealth
            camera.snap(behind: player); reveal = 0.5
        }
    }

    /// Still riding, at the last safe place. Costs nothing but the time.
    private func backOnTheRoad() {
        guard player.recoverRide(self) else { return respawn() }
        player.invulnerable = 1; camera.snap(behind: player)
        particles.emit(.respawn, at: player.position); play(.rideCall)
        phase = .playing; phaseTimer = 0; reveal = 0.4
    }

    func respawn() {
        let cp = level.checkpoints.first { $0.index == progress.checkpoint } ?? level.checkpoints.first
        let wasDead = player.isDead
        player.teleport(to: cp?.position ?? .zero, yaw: cp?.yaw ?? 0)
        if wasDead { player.health = progress.maxHealth; player.rested(); enemies.respawnReset(world: self) } else { player.setDown() }
        player.invulnerable = 1.5
        objects.respawnReset(world: self); tools.respawnReset()
        camera.snap(behind: player)
        particles.emit(.respawn, at: player.position); play(.respawn)
        phase = .playing; phaseTimer = 0; reveal = 0.5
    }

    /// Fade to black for falls and defeats, and back in after the respawn. Exactly 0 the rest of the time.
    var fade: Float { phase == .fallen ? smoothstep01(phaseTimer / (player.isDead ? 1.5 : 0.6)) : max(smoothstep01(reveal / 0.5), cutscenes.fade) }

    func buildScene() -> FrameScene {
        let watching = Self.sceneMeter != nil
        let mark = watching ? clock_gettime_nsec_np(CLOCK_UPTIME_RAW) : 0
        defer { if watching, let meter = Self.sceneMeter { meter(self, clock_gettime_nsec_np(CLOCK_UPTIME_RAW) &- mark) } }
        var s = FrameScene()
        s.time = time; s.dt = lastDt; let admiring = objects.trophyView(self)
        s.camera = admiring ?? cutscenes.view(camera.state); s.cameraCut = camera.cutThisFrame || cutscenes.cut || (admiring != nil) != wasAdmiring; wasAdmiring = admiring != nil; s.look = look
        if let scene = cutscene { s.lens.focusDistance = scene.focusDistance; s.lens.aperture = scene.aperture; s.lens.letterbox = scene.letterbox }
        else if let admiring { s.lens.focusDistance = (admiring.target - admiring.position).length; s.lens.aperture = 0.3 }
        s.focus = player.position
        s.lights = look.lit(level.lights)
        player.emit(into: &s, world: self); enemies.emit(into: &s, world: self); objects.emit(into: &s, world: self)
        rides.emit(into: &s, world: self); tools.emit(into: &s, world: self); quests.emit(into: &s, world: self); companion.emit(into: &s, world: self); cutscenes.emit(into: &s); particles.emit(into: &s)
        CityLife.emit(into: &s, world: self); Observatory.emit(into: &s, world: self)
        if !player.grounded, let h = collision.raycast(origin: player.position + Vec3(0, 0.3, 0), direction: Vec3(0, -1, 0), maxDistance: 30) {
            s.blobShadow = Vec4(h.point, 0.45)
        }
        return s
    }
}
