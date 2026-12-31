import MetalKit
import Observation
import os
import simd

struct MenuItem: Identifiable {
    enum Role { case primary, normal }
    var id: String { title }
    var title: String; var role = Role.normal; var run: () -> Void
}

/// Owns the running game: loading, the frame loop, saving and which screen is up.
@Observable final class GameSession: NSObject, MTKViewDelegate {
    enum Screen: Equatable { case loading(step: Int), title, playing, paused, victory, failed(String) }
    enum Sheet { case settings, confirmNewGame }
    static let loadSteps = 5

    private(set) var screen = Screen.loading(step: 0) { didSet { if oldValue != screen { focus = 0; frames.isResting = screen == .paused } } }
    var sheet: Sheet? { didSet { focus = 0 } }
    var focus = 0                                           // highlighted menu entry, for pads and keyboards
    private(set) var device = InputHub.fallback
    private(set) var curtain = false                        // covers world swaps
    private(set) var hasSave = false
    var settings: GameSettings { didSet { if settings != oldValue { applySettings(); saveSettingsSoon(); followHour(from: oldValue.hour) } } }
    var settingsTab = SettingsTab.picture { didSet { focus = 0 } }

    let hud = HUDModel()
    let deck = ScreenDeck()
    private(set) var closet = Closet() { didSet { if closet != oldValue { store.closet = closet } } }
    @ObservationIgnored let input: InputHub
    @ObservationIgnored let haptics = Haptics()
    @ObservationIgnored private let audio = AudioDirector()
    @ObservationIgnored private let store: SaveStore
    @ObservationIgnored private var guide: Guide?
    @ObservationIgnored private let log = Logger(subsystem: "com.tumblewick.game", category: "session")
    @ObservationIgnored private(set) var renderer: Renderer?
    @ObservationIgnored private var level = LevelData()
    @ObservationIgnored private(set) var world: World?
    @ObservationIgnored weak var view: MTKView? { didSet { frames.view = view; applySettings() } }
    @ObservationIgnored let frames = FrameClock()
    /// The system's Reduce Motion switch. The player can also ask for a calm camera in the game's own settings.
    @ObservationIgnored var reduceMotion = false

    @ObservationIgnored private var strain = GameSettings.Strain() { didSet { if strain != oldValue { applySettings() } } }
    @ObservationIgnored private var inFront = true
    @ObservationIgnored private var inBackground = false
    @ObservationIgnored private var framesDrawn = 0
    @ObservationIgnored private var lastFrame = 0.0
    @ObservationIgnored private var clock: Float = 0
    @ObservationIgnored private var forceCut = true
    @ObservationIgnored private var savedMark = SaveMark()
    @ObservationIgnored private var dialogueOrigin = Vec3.zero
    @ObservationIgnored private var intensity: Float = 0
    @ObservationIgnored private var senseTimer: Float = 0
    @ObservationIgnored private var victoryWait: Float = 0
    @ObservationIgnored private var sample = Sample()
    @ObservationIgnored private let performance = PerformanceLog()
    @ObservationIgnored private var bannerTask: Task<Void, Never>?
    @ObservationIgnored private var toastTask: Task<Void, Never>?
    @ObservationIgnored private var settingsTask: Task<Void, Never>?
    @ObservationIgnored private var swapTask: Task<Void, Never>?
    @ObservationIgnored private var loading = false
    @ObservationIgnored private var isDemo = false          // demo runs never touch the saved journey

    private struct Sample { var frames = 0, time = 0.0, cpu = 0.0, slowest = 0.0, gpu = 0.0 }

    /// The moments worth writing to disk.
    private struct SaveMark: Equatable { var checkpoint = 0, tools = 0, lanterns = 0, finished = false, tale = [Int](), rides = 0, best = [Int: Float]()
        init() {}
        init(_ p: Progress) { checkpoint = p.checkpoint; tools = p.tools.count; lanterns = p.litLanterns.count; finished = p.finished; rides = p.rides.count; best = p.trials
            tale = [p.keyItems.count, p.beatenGuardians.count, p.questsBegun.count, p.questsDone.count, p.questMarks.count, p.scenes.count, p.choices.count, p.pages.count, p.upgrades.values.reduce(0, +), p.endingPending ? 1 : 0] }
    }

    init(store: SaveStore = SaveStore()) {
        self.store = store
        settings = store.settings
        input = InputHub(device: InputHub.fallback)
        super.init()
        hasSave = store.progress != nil; closet = store.closet
        device = input.device
        input.onDeviceChange = { [weak self] in guard let self else { return }; device = input.device }
        input.onPadLost = { [weak self] in self?.pause() }
        input.touch.onTick = { [weak self] in self?.haptics.play(.tick) }
        Platform.watchDevice { [weak self] in self?.checkDevice(memoryTight: $0) }
        applySettings()
    }

    // MARK: Loading

    /// Generates the world in steps on the main actor, pausing between them so touches, rotation and the loading art stay alive.
    func load(device gpu: MTLDevice?, startPlaying: Bool = false) async {
        guard !loading, renderer == nil else { return }
        loading = true; defer { loading = false }
        // The system forbids GPU work in the background, so loading waits there too.
        func breathe(_ ms: Int = 2) async { repeat { try? await Task.sleep(for: .milliseconds(inBackground ? 100 : ms)) } while inBackground }
        func step(_ n: Int) async { screen = .loading(step: n); await breathe(40) }
        let began = CACurrentMediaTime()
        do {
            await step(0)
            guard let gpu else { throw RendererError.noDevice }
            let source = try ShaderSource.load(from: .main), compiling = Task { await Loading.compileAhead(source, gpu) }; Task { await PhotoFile.warm() }
            // In a scope of its own, so that the loose meshes are gone before the renderer asks for its memory.
            func grow() async -> (LevelData, PreparedWorld) {
                await step(1); async let sculpted = MeshFactory.buildAhead(); var grown = await Loading.level { await breathe() }
                await step(2); let ready = await PreparedWorld.make(meshes: sculpted, ground: grown.chunks.map(\.mesh), props: grown.props)
                grown.chunks = []; grown.props = []; return (grown, ready)
            }
            var (grown, prepared): (LevelData, PreparedWorld?) = await grow()
            await step(3); await compiling.value; await breathe()
            let made = try Renderer(device: gpu, shaderSource: source); SettingsRow.offersExtraFrames = FrameInterpolation.isSupported(gpu); SettingsRow.offersRayTracing = RayTracer.isSupported(gpu); made.scalers.blocks = false
            await breathe(); if let p = prepared.take() { try made.load(p, level: grown, skinned: MeshLibrary.heroSkin(closet.wardrobe.outfit), start: Anchor.start) }
            grown.grass = []; level = grown                                 // on the GPU now
            await step(4); world = underChosenHour(World(level: level)); audio.start()
            renderer = made; forceCut = true; lastFrame = 0; applySettings()
            await step(5)
            // The first frame sets up MetalFX, which takes a moment: let it happen behind the loading art.
            let first = framesDrawn, patience = CACurrentMediaTime() + 3
            while framesDrawn < first + 3, CACurrentMediaTime() < patience { await breathe(16) }
            log.info("Loaded in \(CACurrentMediaTime() - began, format: .fixed(precision: 2)) s")
            screen = .title
            if startPlaying { isDemo = true; start(from: Progress()) }
        } catch {
            log.error("Load failed: \(String(describing: error), privacy: .public)")
            screen = .failed(Self.describe(error))
        }
    }
    private static func describe(_ error: Error) -> String {
        switch error as? RendererError {
        case .noDevice: "This device has no Metal graphics support, which Mischiefs of Daka needs."
        case .shader(let m): "The painting tools could not be prepared.\n\(m.prefix(300))"
        case .resource(let r): "A piece of the game is missing: \(r)."
        case nil: "Something unexpected happened: \(error.localizedDescription)"
        }
    }

    // MARK: Menus

    /// Six entries do not fit below one another on a phone held sideways.
    private var menuColumns: Int { screen == .paused && !input.touch.layout.isTall ? 2 : 1 }
    var menu: [MenuItem] {
        if sheet == .confirmNewGame {
            return [MenuItem(title: "Start afresh", role: .primary) { [self] in sheet = nil; start(from: Progress()) }, MenuItem(title: "Keep my journey") { [self] in sheet = nil }]
        }
        let openSettings = MenuItem(title: "Settings") { [self] in sheet = .settings }
        switch screen {
        case .title:
            let new = MenuItem(title: "New Game", role: hasSave ? .normal : .primary) { [self] in if hasSave { sheet = .confirmNewGame } else { start(from: Progress()) } }
            let go = MenuItem(title: "Continue", role: .primary) { [self] in start(from: store.progress ?? Progress()) }
            let clothes = MenuItem(title: "Wardrobe") { [self] in deck.show(.wardrobe) }
            return hasSave ? [go, new, clothes, openSettings] : [new, clothes, openSettings]
        case .paused:
            return [MenuItem(title: "Resume", role: .primary) { [self] in resume() }, MenuItem(title: "Journal") { [self] in deck.openJournal(supply.log) }, MenuItem(title: "Wardrobe") { [self] in deck.show(.wardrobe) }, openSettings,
                    MenuItem(title: "Restart from checkpoint") { [self] in world?.respawn(); hud.reset(); resume() },
                    MenuItem(title: "Quit to title") { [self] in quitToTitle() }]
        case .victory:
            return [MenuItem(title: "Keep exploring", role: .primary) { [self] in world?.respawn(); hud.reset(); setPlaying() }, MenuItem(title: "Return to title") { [self] in quitToTitle() }]
        default: return []
        }
    }

    func activate(_ item: MenuItem) { touch(item.role == .primary ? .uiConfirm : .uiTap); item.run() }
    private func touch(_ cue: SoundCue) { audio.play(cue, at: nil, listener: .zero, listenerYaw: 0); haptics.play(.tap) }
    func closeSheet() { touch(.uiBack); sheet = nil }

    private func handle(_ command: MenuCommand) {
        if sheet == .settings { return settingsCommand(command) }
        if sheet == nil, deck.isUp { return deck.handle(command, supply) }
        let items = menu
        switch command {
        case .up, .down: if !items.isEmpty { focus = (focus + (command == .up ? items.count - menuColumns : menuColumns)) % items.count }
        case .left, .right: if !items.isEmpty { focus = (focus + (command == .left ? items.count - 1 : 1)) % items.count }
        case .accept: if items.indices.contains(focus) { activate(items[focus]) }
        case .back, .pause: if sheet != nil { closeSheet() } else if screen == .paused { touch(.uiBack); resume() }
        case .tabLeft, .tabRight: break
        }
    }
    private func settingsCommand(_ command: MenuCommand) {
        let rows = SettingsRow.rows(for: settingsTab)
        switch command {
        case .up: focus = (focus + rows.count - 1) % rows.count
        case .down: focus = (focus + 1) % rows.count
        case .left: rows[min(focus, rows.count - 1)].nudge(&settings, -1)
        case .right, .accept: rows[min(focus, rows.count - 1)].nudge(&settings, 1)
        case .tabLeft: settingsTab = settingsTab.neighbour(-1)
        case .tabRight: settingsTab = settingsTab.neighbour(1)
        case .back, .pause: closeSheet()
        }
    }

    // MARK: Flow

    func start(from progress: Progress) {
        guard swapTask == nil, renderer != nil else { return }
        curtain = true
        swapTask = Task { [self] in
            try? await Task.sleep(for: .milliseconds(420))
            hud.reset(); deck.reset()
            let w = underChosenHour(World(level: level, progress: progress)); renderer?.prepare(at: w.player.position)
            w.outfit = closet.wardrobe.outfit; w.cutscenes.enabled = true
            if progress == Progress(), !isDemo { deck.show(.story(.opening)) }
            world = w; hud.dialShown = w.daytime.time; savedMark = SaveMark(progress); forceCut = true; guide = Guide(level: level)
            if !isDemo { store.progress = progress; hasSave = true }
            hud.update(from: w); setPlaying()
            curtain = false; swapTask = nil
            if !inFront { pause() }
        }
    }
    private func setPlaying() {
        input.releaseAll(); lastFrame = 0; screen = .playing; sheet = nil
        Platform.keepAwake(true)
    }
    func pause() {
        guard screen == .playing, !curtain else { return }
        input.releaseAll(); save(); screen = .paused
        Platform.keepAwake(false)
    }
    func resume() { if screen == .paused { setPlaying() } }

    private func quitToTitle() {
        guard swapTask == nil else { return }
        save(); curtain = true
        swapTask = Task { [self] in
            try? await Task.sleep(for: .milliseconds(420))
            hud.reset(); deck.reset(); world = underChosenHour(World(level: level)); world?.outfit = closet.wardrobe.outfit; guide = nil; forceCut = true; lastFrame = 0
            input.releaseAll()                                            // a press while the curtain was down must not open the journey again
            sheet = nil; screen = .title; curtain = false; swapTask = nil
            Platform.keepAwake(false)
        }
    }

    /// A call, Control Center or the app switcher: nothing may stay held, because the release will never arrive.
    func resignActive() { inFront = false; input.releaseAll(); pause() }
    func enterBackground() {
        resignActive(); inBackground = true
        if screen == .victory { save() }
        store.settings = settings; performance.close(); audio.pause(); frames.isRunning = false
    }
    func enterForeground() {
        inFront = true; inBackground = false
        checkDevice(); audio.resume(); lastFrame = 0; frames.isRunning = true
    }

    /// Heat, power, screen and memory decide how much the game may ask for. A memory warning holds until the next launch.
    func checkDevice(memoryTight: Bool = false) {
        var s = Platform.strain(view); s.memoryTight = memoryTight || strain.memoryTight
        strain = s; if memoryTight { renderer?.dropCaches() }
    }

    private var ownsSave: Bool { switch screen { case .playing, .paused, .victory: true; default: false } }
    private func save() {
        guard ownsSave, !isDemo, let world else { return }
        let new = closet.wardrobe.earn(from: world.progress, stars: tally.stars)
        if !new.isEmpty { show(banner: .init(title: "New in the wardrobe", subtitle: new.joined(separator: ", "))) }
        store.progress = world.progress; savedMark = SaveMark(world.progress)
    }

    private func applySettings() {
        renderer?.settings = settings.render(under: strain)
        audio.musicVolume = Float(settings.music); audio.effectsVolume = Float(settings.effects)
        input.sensitivity = Float(settings.sensitivity); input.invertY = settings.invertY
        haptics.enabled = settings.haptics
        frames.rate = settings.frameRate(under: strain)
        if !settings.showStats { hud.set(\.stats, "") }
        hud.set(\.names, settings.guide)
    }
    private func saveSettingsSoon() {
        settingsTask?.cancel()
        settingsTask = Task { [self] in try? await Task.sleep(for: .milliseconds(500)); if !Task.isCancelled { store.settings = settings } }
    }

    /// Dialogue is advanced by tapping the box or the interact control.
    func advanceDialogue() { if hud.advanceDialogue() { audio.play(.uiTap, at: nil, listener: .zero, listenerYaw: 0) } }

    // MARK: Frame

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { checkDevice() }        // also a move to another screen

    func draw(in view: MTKView) {
        guard let renderer, let world, renderer.waitForSlot() else { return }                        // before input is read, for the shortest way to the screen
        let began = CACurrentMediaTime(), now = frames.shownAt, dt = lastFrame == 0 ? 1 / 60 : Float(min(max(now - lastFrame, 0), 0.1))
        let gap = lastFrame == 0 ? 0 : now - lastFrame; lastFrame = now; clock += dt
        world.camera.reduceMotion = reduceMotion || settings.calmCamera; world.camera.style = settings.cameraStyle
        audio.night = world.daytime.darkness ?? 0
        frames.isResting = screen == .paused && !deck.showsHero
        advance(world, dt: dt); rememberHour(of: world)
        guard view.drawableSize.width >= 8, view.drawableSize.height >= 8, let drawable = view.currentDrawable, let buffer = renderer.queue.makeCommandBuffer() else { return }
        guard var scene = scene() else { return }
        if forceCut { scene.cameraCut = true; forceCut = false }
        renderer.encode(scene: scene, to: drawable.texture, commandBuffer: buffer)
        if renderer.settings.frameInterpolation, let extra = (view.layer as? CAMetalLayer)?.nextDrawable(), renderer.encodeBetween(to: extra.texture, commandBuffer: buffer) {
            buffer.present(extra, atTime: now); buffer.present(drawable, atTime: now + 0.5 / Double(max(frames.rate, 1)))
        } else { buffer.present(drawable) }
        buffer.commit(); framesDrawn += 1
        measure(gap: gap, cpu: CACurrentMediaTime() - began, renderer)
    }

    /// The world as it should be drawn now.
    func scene() -> FrameScene? {
        guard let world else { return nil }
        if deck.showsHero {
            let layout = input.touch.layout, window = WardrobeScreen.window(layout)
            return HeroPreview.scene(outfit: closet.wardrobe.outfit, yaw: deck.heroYaw(clock, device), time: clock, dt: 1 / 60, closeUp: deck.wardrobe.part.closeUp, aspect: Float(window.width / max(window.height, 1))).framed(in: window, of: layout.size)
        }
        var s = world.buildScene()
        if screen == .title { s.camera = titleCamera(world) } else if !world.cutscenes.isPlaying { guide?.emit(into: &s) }
        return s
    }

    private func advance(_ world: World, dt: Float) {
        guard screen == .playing, sheet == nil, !deck.isUp else {
            if !curtain { for c in input.menu(dt: dt) { handle(c) } }
            switch screen {
            case .title: world.step(dt: dt, input: InputState()); _ = world.drainEvents(); audio.update(region: 0, intensity: 0, dt: dt)
            case .victory: world.step(dt: dt, input: InputState()); drain(world); audio.update(region: hud.region, intensity: 0, dt: dt)
            default: audio.update(region: hud.region, intensity: 0, dt: dt)
            }
            return
        }
        if curtain { return }
        var (state, wantsPause) = input.gameplay(dt: dt)
        if wantsPause { return pause() }
        if state.interactPressed, !hud.dialogue.isEmpty { state.interactPressed = false; advanceDialogue() }
        switch deck.skim(world.cutscene, held: state.jumpHeld, dt: dt) { case .next: world.advanceCutscene(); case .skip: world.skipCutscene(); case .none: break }
        world.step(dt: dt, input: state)
        deck.watch(world.progress, rides: Set(world.progress.rides.map(\.rawValue)), staged: world.cutscene != nil, choice: world.choice, dt: dt)
        drain(world)
        if deck.isUp { input.releaseAll() }
        if !hud.dialogue.isEmpty, simd_length(world.player.position - dialogueOrigin) > 9 { hud.dialogue = [] }   // walked away
        hud.update(from: world)
        if let guide { guide.enabled = settings.guide; guide.update(world: world, dt: dt); hud.show(guide, world: world, device: device) }
        input.riding = hud.ride?.riding == true; input.touch.rideVisible = hud.ride != nil; input.touch.swapVisible = hud.toolCount > 1
        input.touch.pillVisible = hud.prompt != nil || !hud.dialogue.isEmpty
        sense(world, dt: dt)
        let mood = world.scoreMood; haptics.inFight = mood == .danger || mood == .boss
        let ride = world.rides.sound(world); haptics.feel(ride, dt: dt)
        audio.update(region: hud.region, intensity: intensity, dt: dt, mood: mood, ride: ride)
        if SaveMark(world.progress) != savedMark { save() }
        // Let the last lantern flare before the card appears.
        victoryWait = world.phase == .victory ? victoryWait + dt : 0
        if victoryWait > 2.5 { victoryWait = 0; input.releaseAll(); world.endingShown(); screen = .victory; save(); Platform.keepAwake(false) }
    }

    private func drain(_ world: World) {
        let ear = world.player.position, yaw = world.camera.yaw
        for event in world.drainEvents() {
            switch event {
            case .sound(let cue, let p):
                audio.play(cue, at: p, listener: ear, listenerYaw: yaw)
                if p.map({ simd_distance($0, ear) < 7 }) ?? true { haptics.play(for: cue) }
            case .banner(let title, let subtitle): show(banner: .init(title: title, subtitle: subtitle))
            case .message(let speaker, let text):
                if deck.takes(speaker, text, boxIsOpen: !hud.dialogue.isEmpty) { continue }
                if hud.dialogue.contains(where: { $0.text == text }) { continue }
                hud.dialogue.append(.init(speaker: speaker, text: text)); dialogueOrigin = ear
            case .shake(let a): if a > 0.55 { haptics.play(.heavy) }
            case .checkpoint: show(toast: .checkpoint)
            case .toolUnlocked(let t): show(toast: .tool(t))
            case .playerHurt: hud.hurtPulse += 1
            case .victory:
                save(); hud.dialogue = []
            case .story(let s): deck.tell(s)
            case .shop: deck.show(.shop)
            }
        }
    }

    private func show(banner: HUDModel.Banner) {
        hud.banner = banner; bannerTask?.cancel()
        bannerTask = Task { [self] in try? await Task.sleep(for: .seconds(3.6)); if !Task.isCancelled { hud.banner = nil } }
    }
    private func show(toast kind: HUDModel.Toast.Kind) {
        if kind == .checkpoint, case .tool? = hud.toast?.kind { return }             // never hide a tool card behind a save notice
        hud.toast = .init(kind: kind); toastTask?.cancel()
        toastTask = Task { [self] in try? await Task.sleep(for: .seconds(kind == .checkpoint ? 2.4 : 7)); if !Task.isCancelled { hud.toast = nil } }
    }

    /// How dangerous it feels nearby, for the music. Sampled a few times a second.
    private func sense(_ world: World, dt: Float) {
        senseTimer -= dt
        guard senseTimer <= 0 else { return }
        senseTimer = 0.25
        if world.enemies.bossStatus != nil { intensity = 1; return }
        let near = (0..<4).contains { world.enemies.nearestTarget(from: world.player.chest, direction: yawForward(Float($0) * .pi / 2), range: 11) != nil }
        intensity = near ? 0.6 : 0
    }

    /// Slow orbit around the starting glade behind the title.
    /// Daka, the front of the house, the village and the far towers in one picture: the camera sways where the roof never comes between.
    private func titleCamera(_ world: World) -> CameraState {
        var c = CameraState()
        let a = -0.70 + sinf(clock * 0.06) * 0.22, target = world.player.position + Vec3(0, 2.6, -4)
        let out = Vec3(sinf(a), 0.30, cosf(a)).unit
        let clear = world.collision.raycast(origin: target, direction: out, maxDistance: 15)?.distance ?? 15
        c.target = target; c.position = target + out * max(clear - 0.6, 3); c.fovY = 0.9
        return c
    }

    private func measure(gap: Double, cpu: Double, _ renderer: Renderer) {
        guard settings.showStats || settings.keepLog, gap > 0, gap < 1 else { sample = Sample(); return }
        let s = renderer.stats
        sample.frames += 1; sample.time += gap; sample.cpu += cpu; sample.slowest = max(sample.slowest, gap); sample.gpu += Double(s.gpuMilliseconds)
        guard sample.time >= 1 else { return }
        let n = Double(sample.frames), fps = n / sample.time, slowest = sample.slowest * 1000, work = sample.cpu / n * 1000, gpu = sample.gpu / n
        sample = Sample()
        if settings.keepLog { performance.add(.init(region: hud.region, fps: fps, slowest: slowest, cpu: work, gpu: gpu, stats: s)) }
        guard settings.showStats else { return }
        let name = switch s.activeUpscaler { case .metalFXTemporal: "MetalFX Temporal"; case .metalFXSpatial: "MetalFX Spatial"; case .off: "No upscaler" }
        hud.stats = String(format: "%.0f fps  slowest %.0f ms  cpu %.1f ms  gpu %.1f ms\n%@  %dx%d to %dx%d%@\n%d draws  %dk triangles  saving step %d\n%.0f MB, %.0f MB of it graphics  %@\n%@", fps, slowest, work, gpu, name, s.internalSize.x, s.internalSize.y, s.outputSize.x, s.outputSize.y,
                           renderer.settings.frameInterpolation ? "  extra frames" : "", s.drawCalls, s.triangles / 1000, s.savings, Platform.footprint(), s.allocatedMegabytes, Platform.heat, s.passReport)
    }

    // MARK: The large screens

    /// What the screens of App/UI/Screens read, and what they may do.
    var supply: DeckSupply {
        var s = DeckSupply(); s.wardrobe = closet.wardrobe; s.seen = closet.seen
        s.dress = { [self] outfit, key in
            closet.wardrobe.outfit = outfit; if let key { closet.seen.insert(key) }
            world?.outfit = outfit; renderer?.replace(skinned: MeshLibrary.heroSkin(outfit))
        }
        s.sound = { [self] in touch($0) }
        s.closed = { [self] in input.releaseAll(); lastFrame = 0; forceCut = true }
        guard let world else { return s }
        s.progress = world.progress; s.log = world.quests.log(world)
        let runs = Dictionary(grouping: world.level.rides.trials.filter { !$0.gates.isEmpty }) { world.regionIndex(at: $0.gates[0]) }
        s.rides = JournalRide.all(owned: Set(world.progress.rides.map(\.rawValue)), trials: runs.mapValues { $0.map { .init(name: $0.name, best: world.progress.trials[$0.id], par: $0.par) } })
        s.buy = { [self] in if world.buy($0) { save() } }
        s.answer = { [self] in if world.answer($0) { save() } }
        return s
    }

    // MARK: Victory numbers and previews

    struct Tally { var time = "0:00"; var glimmers = 0; var lanterns = 0; var tools = 0; var stars = 0; var allStars = 0 }
    var tally: Tally {
        guard let world else { return Tally(time: "42:07", glimmers: 318, lanterns: 4, tools: 3, stars: 5, allStars: 7) }
        let p = world.progress, big = level.pickups.filter { $0.kind == .bigGlimmer }, t = Int(p.playTime)
        let clock = t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60) : String(format: "%d:%02d", t / 60, t % 60)
        return Tally(time: clock, glimmers: p.glimmers, lanterns: p.litLanterns.count, tools: p.tools.count, stars: big.count { p.collected.contains($0.id) }, allStars: big.count)
    }
    /// Puts the session in a given state without a renderer, for rendering screens to images.
    func stage(_ screen: Screen, sheet: Sheet? = nil, hasSave: Bool = true, device: InputDevice = .touch) {
        self.screen = screen; self.sheet = sheet; self.hasSave = hasSave; self.device = device
    }
}
