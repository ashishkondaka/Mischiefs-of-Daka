import Foundation
import simd

/// Side quests, memory pages, the three choices, who says what, and when each scene begins.
/// Whatever has been done lives in Progress; only what may be lost without harm (a race, a tune, a shadow's hand) lives here.
final class QuestSystem {
    /// Something to do that is not an object of the level.
    enum Spot: Equatable { case thing(QuestID, Int), shadow, cap(Int), chime, hush }

    /// Everything that is found, lit or thrown by pressing Interact on it: quest -> places.
    let things: [QuestID: [Vec3]], bags: [Vec3], flight: [Vec3]
    var bushes: [Vec3] { things[.spectacles] ?? [] }
    let caps: [Vec3], puffs: [Vec3], buns: [Vec3], tongues: [Vec3], pages: [Vec3], chime: Vec3, hushSpot: Vec3
    private let table: Vec3, headChair: Vec3, doorChair: Vec3, pipLamp: Vec3, bridgeLamp: Vec3, start: Vec3, bossID: Int?
    private let furnished: Bool                                  // false in test levels
    private(set) var choice: ChoicePrompt?
    private var asker: Vec3?
    private var lineIndex: [String: Int] = [:]
    private(set) var shadow: ShyShadow
    /// Somebody with short legs has him by the hand.
    var isLeading: Bool { shadow.state == .following }
    // The race
    private(set) var raceTime: Float?, caught: Set<Int> = []
    // The tune
    static let tune = [3, 2, 1, 0, 1]                              // Hush's lullaby on the four caps, low to high
    private(set) var tapped = 0
    private var recital: Float?, capGlow = [Float](repeating: 0, count: 4), silence: Float = 0
    private var bunHits: [Int: Float] = [:]
    var clock: Float = 0
    private var ring: Float = 10, sinceBoss: Float = 10, sinceLit: Float = 100, shrugged: Float = 0
    private var lastBeaten: Set<Guardian>

    // The errands
    static let tripTime: Float = 13, shipRise: Float = 3.4
    var tripped = [Float](repeating: 0, count: 3)     // seconds each street switch still holds
    var button: CourierDrone
    var filled: [Float] = [0, 0, 0], raised: Float = 0, wound: [Float] = [9, 9, 9]

    init(level: LevelData, progress: Progress, collision c: CollisionWorld) {
        func g(_ v: [Vec3]) -> [Vec3] { v.map { QuestPlaces.ground($0, c) } }
        typealias M = QuestPlaces.Meadow; typealias G = QuestPlaces.Grotto; typealias W = QuestPlaces.Cliffs; typealias H = QuestPlaces.Hearth
        things = [.spectacles: g(M.bushes), .round: g(M.porches), .trail: g(M.crumbs), .power: g(G.switches), .daylight: g(G.jars), .star: g(G.signs), .knots: g(W.knots), .rooms: g(H.rooms), .clock: g(H.weights)]
        bags = g(W.bags); flight = g(G.flight).map { $0 + Vec3(0, 1.7, 0) }; button = CourierDrone(at: flight[0])
        for i in 0..<3 where progress.has(.ship) || progress.questMarks.contains(QuestID.ship.rawValue * 100 + i) { filled[i] = 1 }
        raised = filled == [1, 1, 1] ? 1 : 0
        caps = g(G.caps); tongues = g(W.tongues).map { $0 + Vec3(0, 0.55, 0) }
        puffs = g(W.puffs).map { $0 + Vec3(0, 0.95, 0) }; pages = g(QuestPlaces.pages).map { $0 + Vec3(0, 0.85, 0) }
        buns = g(W.buns).enumerated().map { $1 + Vec3(0, 1.3 + Float($0 % 3) * 0.55, 0) }
        chime = QuestPlaces.ground(W.chime, c); hushSpot = QuestPlaces.ground(H.hush, c)
        table = QuestPlaces.ground(W.table, c); headChair = QuestPlaces.ground(W.headChair, c); doorChair = QuestPlaces.ground(W.doorChair, c)
        pipLamp = QuestPlaces.ground(M.pipLamp, c); bridgeLamp = QuestPlaces.ground(M.bridgeLamp, c)
        shadow = ShyShadow(home: QuestPlaces.ground(M.shadow, c))
        start = level.checkpoints.first?.position ?? .zero; bossID = level.enemies.first { $0.kind == .boss }?.id
        furnished = level.regions.count == 4; lastBeaten = progress.beatenGuardians
    }

    /// The guardian of the region ahead, if one is awake.
    private(set) var guardianAhead: Guardian?
    func hushIsHere(_ world: World) -> Bool { bossID.map(world.progress.collected.contains) == true && world.progress.scenes.contains(CutsceneID.afterSnuffer.rawValue) }
    func lanternLit() { sinceLit = 0 }

    // MARK: Per frame

    func update(world: World, dt: Float) {
        guard furnished else { return }
        clock += dt; ring += dt; sinceLit += dt; shrugged = max(shrugged - dt, 0)
        sinceBoss = world.enemies.bossStatus == nil ? sinceBoss + dt : 0
        for i in capGlow.indices { capGlow[i] = max(capGlow[i] - dt * 1.6, 0) }
        guardianAhead = Guardian.allCases.first { world.guardianAwake($0) }
        let hero = world.player
        if let asker, choice != nil, (hero.position - asker).length > 7 { choice = nil; self.asker = nil }
        guard world.phase == .playing, !hero.isDead else { return }
        if !world.cutscenes.isPlaying, !world.objects.isAdmiring { stage(world) }
        guard !world.cutscenes.isPlaying else { return }
        collect(world); runShadow(world, dt); runRace(world, dt); runTune(world, dt); runErrands(world, dt)
    }

    /// Which scene the world is ready for. Asking again is free: a scene only ever plays once.
    private func stage(_ world: World) {
        let p = world.progress, hero = world.player.position, scenes = world.cutscenes
        guard world.player.grounded else { return }
        func due(_ id: CutsceneID) -> Bool { !p.scenes.contains(id.rawValue) }
        let after: Float = scenes.enabled ? 0 : 3                    // a scene shows the flare itself
        if due(.arrival), p.checkpoint == 0, (hero - start).length < 3, world.time < 2 { scenes.play(.arrival, world: world); return }
        if due(.nib), (hero - start).length > 11 { scenes.play(.nib, world: world); return }
        for i in 0..<3 where p.litLanterns.contains(i) {
            if due(.lantern(i)) { if sinceLit > after { scenes.play(.lantern(i), world: world) }; return }
            if !p.scenes.contains(CutsceneID.told + i) { tell(i, world); return }            // quit before the picture came up
        }
        for g in Guardian.allCases where world.guarding.contains(g) && sinceBoss > 0.8 {      // never into a fight, nor into its own last act
            if p.beatenGuardians.contains(g) { if due(.release(g)) { scenes.play(.release(g), world: world); return } }
            else if world.guardianAwake(g), due(.wake(g)), let gate = QuestPlaces.gate(g, in: world.level)?.position, (hero - gate).flat.length < 24, abs(hero.y - gate.y) < 8 {
                scenes.play(.wake(g), world: world); return
            }
        }
        guard world.enemies.bossStatus == nil, p.litLanterns.contains(2) else { return }
        let top = (hero - Anchor.hearthCenter).flat.length
        if hero.z < Anchor.hearthCenter.z + 35, top < 42, abs(hero.y - Anchor.hearthCenter.y + 1) < 4 {
            if due(.confession) { scenes.play(.confession, world: world); return }
            if p.choice(.nib) == nil, choice == nil, !p.litLanterns.contains(3), p.scenes.contains(CutsceneID.confession.rawValue), top > 23 { ask(.nib, from: nil) }
        }
        if world.region == 3, choice == nil {
            // The guest rooms stand along the ride, so they are offered at the first of them; the clock waits until Nib has spoken.
            let told = p.scenes.contains(CutsceneID.confession.rawValue) && p.choice(.nib) != nil
            for q in [QuestID.rooms, .clock] where (q == .rooms || told) && !p.questsBegun.contains(q.rawValue) && !p.has(q) && things[q]!.contains(where: { ($0 - hero).length < 7 }) { world.say(q.info.offer); begin(q, world); return }
        }
        guard let bossID, top < 21.5 else { return }
        if !p.collected.contains(bossID) { if due(.beforeSnuffer) { scenes.play(.beforeSnuffer, world: world) } }
        else if sinceBoss > 0.8, due(.afterSnuffer) { scenes.play(.afterSnuffer, world: world) }
    }

    /// Everything a scene leads to, whether it was watched, skipped or never shown.
    func sceneEnded(_ id: CutsceneID, world: World) {
        switch id {
        case .nib: world.companion.meet(at: world.player.position + Vec3(0, 1.5, 0))
        case .lantern0, .lantern1, .lantern2: tell(id.rawValue - CutsceneID.lantern0.rawValue, world)
        case .confession: if world.progress.choice(.nib) == nil { ask(.nib, from: nil) }
        case .ending: finale(world)
        default: break
        }
    }
    private func tell(_ i: Int, _ world: World) { if world.progress.scenes.insert(CutsceneID.told + i).inserted { world.events.append(.story(.memory(i))) } }

    /// After the last lantern has flared: the closing scene, the closing pages, and then the end.
    func finale(_ world: World) {
        guard world.phase != .victory else { return }
        if world.cutscenes.play(.ending, world: world) { return }         // comes back here through `sceneEnded`
        world.events.append(.story(.ending)); world.finishGame()
    }

    // MARK: Talk

    /// Puts sound and mood to a line that a scene shows.
    func voice(_ d: Dialogue, world: World) { world.speaking = d; world.play(d.speaker == "Nib" ? .companion : .talk, at: world.player.position) }

    /// What a villager has to say now, and what comes of it.
    func talk(to name: String, at place: Vec3, written: [String], world: World) {
        let p = world.progress
        if let q = QuestID.allCases.first(where: { $0.info.giver == name && !p.has($0) }) {
            let i = q.info
            if !p.questsBegun.contains(q.rawValue) {
                guard i.after.allSatisfy(p.has) else { world.say(i.notYet); return }
                world.say(i.offer); begin(q, world); return
            }
            if q == .shadow, shadow.state == .following { return }                       // the meeting itself ends it
            if q != .letter, q != .shadow, q != .chime, q != .daylight, found(q, p) >= i.steps {
                if q == .star { world.camera.focus(on: world.player.position + yawForward(world.player.yaw) * 6 + Vec3(0, 14, 0), seconds: 4) }
                world.say(q.thanks(p)); finish(q, world); return
            }
            if q == .race, raceTime == nil { world.say(i.waiting); startRace(); return }
        }
        if name == "Gladwyn Fairweather", running(.daylight, world), found(.daylight, p) >= 3 { world.say(QuestID.daylight.info.thanks); finish(.daylight, world); return }
        // Then a question, then the news, in turn.
        let asks: ChoiceID? = name == "Granny Burr" && p.choice(.ember) == nil ? .ember : name == "Granny Oatley" && p.choice(.chair) == nil && p.litLanterns.contains(1) ? .chair : nil
        let n = lineIndex[name, default: 0]; lineIndex[name] = n + 1
        if let asks, n >= 1 { world.say(asks.question); ask(asks, from: place); return }
        var lines = StoryScene.villagerLines(name, p) ?? StoryScene.manner(name)
        if lines.isEmpty { lines = written.map { Dialogue(name, $0) } }
        if let q = QuestID.allCases.first(where: { $0.info.giver == name && !p.has($0) }) { lines = q.info.waiting + lines }
        for g in Guardian.allCases where world.guarding.contains(g) && !p.beatenGuardians.contains(g) { if let warn = g.tale.foreshadow[name] { lines.insert(warn, at: 0) } }
        if !lines.isEmpty { world.say(lines[n % lines.count]) }
    }

    private func ask(_ c: ChoiceID, from p: Vec3?) { choice = ChoicePrompt(id: c, question: c.question, options: c.options); asker = p }

    /// Settles the open question. The first answer stands.
    @discardableResult func answer(_ option: Int, world: World) -> Bool {
        guard let c = choice, c.options.indices.contains(option), world.progress.choice(c.id) == nil else { return false }
        choice = nil; asker = nil
        world.progress.choices.insert(c.id.rawValue * 10 + option)
        world.say(c.id.reply(option)); world.play(.questDone, at: world.player.position)
        let at: Vec3? = switch c.id { case .ember: option == 0 ? pipLamp : bridgeLamp; case .chair: option == 0 ? headChair : doorChair; case .nib: nil }
        if let at { world.particles.emit(c.id == .ember ? .checkpoint : .glimmerPop, at: at + Vec3(0, 1, 0)); world.camera.focus(on: at + Vec3(0, 0.9, 0), seconds: 1.8) }
        return true
    }

    /// Said by Nib when a guardian shrugs off a blow for want of something.
    func shrug(_ g: Guardian, world: World) {
        let missing = g.missing(world.progress)
        guard shrugged <= 0, let first = missing.first else { return }
        shrugged = 9
        let list = missing.count == 1 ? first : missing.dropLast().joined(separator: ", ") + " and " + missing.last!
        world.say(Dialogue("Nib", g.tale.shrug.replacingOccurrences(of: "%@", with: list), .worried)); world.play(.denied)
    }

    // MARK: Quests

    func begin(_ q: QuestID, _ world: World) {
        guard world.progress.questsBegun.insert(q.rawValue).inserted else { return }
        world.play(.questBegun, at: world.player.position); world.events.append(.banner(title: q.info.title, subtitle: q.info.hints[0]))
        if q == .race { startRace() }
        if q == .caps { silence = 0; recital = nil }
        if q == .letter { mark(q, 0, world) }
    }
    func marked(_ q: QuestID, _ i: Int, _ world: World) -> Bool { world.progress.questMarks.contains(q.rawValue * 100 + i) }
    @discardableResult func mark(_ q: QuestID, _ i: Int, _ world: World) -> Bool { world.progress.questMarks.insert(q.rawValue * 100 + i).inserted }
    func running(_ q: QuestID, _ world: World) -> Bool { world.progress.questsBegun.contains(q.rawValue) && !world.progress.has(q) }

    func finish(_ q: QuestID, _ world: World) {
        guard world.progress.questsDone.insert(q.rawValue).inserted else { return }
        let i = q.info, hero = world.player
        world.progress.glimmers += i.glimmers
        if i.hearts > 0 { world.progress.maxHealth += i.hearts; hero.health = world.progress.maxHealth; world.particles.emit(.petalPop, at: hero.chest, scale: 1.5) }
        world.play(.questDone, at: hero.position); world.particles.emit(.glimmerPop, at: hero.chest, scale: 2)
        world.events.append(.banner(title: i.title, subtitle: i.reward))
        if let item = i.item { world.objects.give(item, world: world) }
    }

    private func collect(_ world: World) {
        let hero = world.player.position, chest = world.player.chest
        func at(_ p: Vec3, _ r: Float) -> Bool { let d = p - chest; return d.flat.length < r && abs(d.y) < 1.5 }
        for (i, p) in pages.enumerated() where at(p, 1.1) && world.progress.pages.insert(i).inserted {
            let page = MemoryPage.all[i]
            world.say(Dialogue(page.title, "\(page.text)\n\(page.hand)", .calm)); world.play(.page, at: p); world.particles.emit(.glimmerPop, at: p)
            world.events.append(.banner(title: "A Lost Page", subtitle: "\(world.progress.pages.count) of \(MemoryPage.all.count)"))
            if world.progress.pages.count == MemoryPage.all.count { world.progress.maxHealth += 1; world.player.health = world.progress.maxHealth; world.play(.bigGlimmer, at: p) }
        }
        if running(.buns, world) { for i in buns.indices where at(bun(i), 0.95) { grab(bun: i, world) } }
        if running(.chime, world) {
            for (i, p) in tongues.enumerated() where at(p, 1.1) && mark(.chime, i, world) { world.play(.questBegun, at: p); world.particles.emit(.glimmerPop, at: p); tally(.chime, world) }
        }
        _ = hero
    }
    func tally(_ q: QuestID, _ world: World) {
        let n = found(q, world.progress), i = q.info
        world.events.append(.banner(title: "\(min(n, i.steps)) of \(i.steps)", subtitle: n >= i.steps ? i.hints[1] : i.title))
    }
    private func grab(bun i: Int, _ world: World) {
        guard mark(.buns, i, world) else { return }
        world.play(.spring, at: buns[i]); world.particles.emit(.glimmerPop, at: bun(i)); tally(.buns, world)
    }
    private func bun(_ i: Int) -> Vec3 { let t = clock * 0.5 + Float(i) * 1.9; return buns[i] + Vec3(sin(t) * 1.4, sin(t * 2.3) * 0.22, cos(t * 0.8) * 1.1) }

    /// A staff, an ember, a gust: whatever lands on a bun or a cap.
    func receive(_ hit: Hit, world: World) -> Int {
        guard furnished, hit.source != .stomp else { return 0 }
        var n = 0
        if running(.buns, world) { for i in buns.indices where !world.progress.questMarks.contains(QuestID.buns.rawValue * 100 + i) && simd_distance(bun(i), hit.center) < hit.radius + 0.35 { grab(bun: i, world); n += 1 } }
        if running(.ship, world), hit.source == .gust { for (i, b) in bags.enumerated() where filled[i] < 1 && simd_distance(b + Vec3(0, 1, 0), hit.center) < hit.radius + 1.3 { blow(i, world); n += 1 } }
        for q in [QuestID.round, .rooms] where running(q, world) && hit.source != .gust { for (i, l) in things[q]!.enumerated() where !marked(q, i, world) && simd_distance(l + Vec3(0, 1.2, 0), hit.center) < hit.radius + 0.7 { press(.thing(q, i), world: world); n += 1 } }
        if running(.caps, world), hit.source == .staff || hit.source == .spin, silence <= 0 {
            if let i = caps.indices.filter({ simd_distance(caps[$0] + Vec3(0, 0.6, 0), hit.center) < hit.radius + 0.5 }).min(by: { simd_distance(caps[$0], hit.center) < simd_distance(caps[$1], hit.center) }) { tap(i, world); n += 1 }
        }
        return n
    }

    // MARK: Things to press

    func spots(_ world: World) -> [(spot: Spot, position: Vec3, label: String)] {
        guard furnished, !world.cutscenes.isPlaying else { return [] }
        var out: [(spot: Spot, position: Vec3, label: String)] = []
        for (q, places) in things where running(q, world) && found(q, world.progress) < places.count {
            for (i, p) in places.enumerated() where !marked(q, i, world) && !(q == .power && tripped[i] > 0) { out.append((.thing(q, i), p, Self.verb(q))) }
        }
        if running(.shadow, world), shadow.state != .following { out.append((.shadow, shadow.position, "Take its hand")) }
        if running(.caps, world), recital == nil, found(.caps, world.progress) < 5 { for (i, p) in caps.enumerated() { out.append((.cap(i), p, "Tap")) } }
        if running(.chime, world), found(.chime, world.progress) >= 3 { out.append((.chime, chime, "Hang")) }
        if hushIsHere(world) { out.append((.hush, hushSpot, running(.letter, world) ? "Give letter" : "Talk")) }
        return out
    }

    func press(_ s: Spot, world: World) {
        switch s {
        case .thing(let q, let i): world.player.reach(); attend(q, i, world)
        case .shadow:
            shadow.take(); world.play(.companion, at: shadow.position); world.particles.emit(.sleepyFirefly, at: shadow.position + Vec3(0, 0.6, 0))
            if mark(.shadow, 0, world) { world.say(Dialogue("Nib", "It is holding on. Do not run. Do not look proud, either, it will notice.", .calm)) }
        case .cap(let i): tap(i, world)
        case .chime:
            ring = 0; world.play(.bell, at: chime); world.particles.emit(.glimmerPop, at: chime + Vec3(0, 1.8, 0), scale: 2)
            world.camera.focus(on: chime + Vec3(0, 1.6, 0), seconds: 2.4); world.say(QuestID.chime.info.thanks); finish(.chime, world)
        case .hush:
            if running(.letter, world) { world.say(QuestID.letter.info.thanks); finish(.letter, world); return }
            let lines = [Dialogue("Hush", world.progress.litLanterns.contains(3) ? "Four of them. I will have to get up very early." : "Go on. I will watch. I have always been a good watcher.", .calm),
                         Dialogue("Hush", world.progress.has(.letter) ? "She thanked me. I have it here, where a bell keeps things." : "Somebody used to read late, at the mill. I always did hers last.", .calm)]
            let n = lineIndex["Hush", default: 0]; lineIndex["Hush"] = n + 1; world.say(lines[n % lines.count])
        }
    }

    // MARK: The shy shadow

    private func runShadow(_ world: World, _ dt: Float) {
        guard running(.shadow, world) else { return }
        if shadow.update(follow: world.player.position, dt: dt) { world.say(Dialogue("Nib", "Too fast. It has sat down. Go back and hold its hand.", .worried)) }
        if shadow.state == .following, let pip = villager("Pip", world), (shadow.position - pip).length < 3.4 {
            shadow.rest(at: pip + Vec3(0.7, 0, 0.2)); world.say(QuestID.shadow.info.thanks); finish(.shadow, world)
        }
    }

    // MARK: Faster than thistledown

    private func startRace() { raceTime = -1.6; caught = [] }
    static func settles(_ i: Int) -> Float { 6.5 + Float(i) * 1.9 }
    private func runRace(_ world: World, _ dt: Float) {
        guard running(.race, world), let before = raceTime else { return }
        let t = before + dt; raceTime = t
        if before < 0, t >= 0 { world.play(.gust, at: puffs[0]) }
        guard t >= 0 else { return }
        for (i, p) in puffs.enumerated() where !caught.contains(i) {
            if (p - world.player.chest).length < 1.35 {
                caught.insert(i); world.play(.glimmer, at: p); world.particles.emit(.sleepyFirefly, at: p)
                if caught.count == puffs.count { for k in puffs.indices { mark(.race, k, world) }; raceTime = nil; tally(.race, world); return }
            } else if t > Self.settles(i) {
                raceTime = nil; caught = []; world.play(.denied, at: p)
                world.events.append(.banner(title: "They settled", subtitle: "Talk to Tansy to try again")); return
            }
        }
    }

    // MARK: The pirate radio

    private static let hums: [SoundCue] = [.humA, .humB, .humC, .humD]
    private func hum(_ i: Int, _ world: World) { capGlow[i] = 1; world.play(Self.hums[i], at: caps[i]); world.particles.emit(.sleepyFirefly, at: caps[i] + Vec3(0, 1.7, 0), scale: 0.6) }
    private func tap(_ i: Int, _ world: World) {
        guard recital == nil, silence <= 0, found(.caps, world.progress) < 5 else { return }
        hum(i, world); silence = 0.18
        guard Self.tune[tapped] == i else { tapped = 0; silence = 1.6; world.say(Dialogue("Loudspeakers", "Krrk. Krrrk. Krk.", .cheeky)); return }
        tapped += 1
        if tapped == Self.tune.count { for k in 0..<5 { mark(.caps, k, world) }; tapped = 0; world.play(.questDone, at: caps[1]); tally(.caps, world) }
    }
    private func runTune(_ world: World, _ dt: Float) {
        guard running(.caps, world), found(.caps, world.progress) < 5 else { return }
        silence = max(silence - dt, 0)
        let near = (world.player.position - caps[1]).length < 11
        if let t = recital {
            let n = Int(t / 0.62), m = Int((t + dt) / 0.62)
            recital = t + dt
            if t == 0 || m != n { if m < Self.tune.count { hum(Self.tune[m], world) } else { recital = nil; restless = 0 } }
        } else {
            restless = near ? restless + dt : 20
            if near, tapped == 0, silence <= 0, restless > 9 { recital = 0 }          // they start again when nobody joins in
        }
    }
    private var restless: Float = 20

    // MARK: Drawing

    func emit(into scene: inout FrameScene, world: World) {
        guard furnished else { return }
        let p = world.progress, eye = scene.camera.position, t = scene.time
        func seen(_ q: Vec3) -> Bool { simd_distance_squared(q, eye) < 75 * 75 }
        func add(_ mesh: MeshID, _ key: Int, _ m: simd_float4x4, tint: Vec4 = Vec4(1, 1, 1, 1), glow: Float = 0) {
            scene.instances.append(RenderInstance(mesh: mesh, transform: m, key: UInt64(4_000_100 + key), tint: tint, glow: glow))
        }
        func lamp(_ key: Int, _ at: Vec3, _ size: Float, _ light: Float) {
            let f = 1 + 0.07 * sin(t * 8 + Float(key))
            add(.lanternFlame, key, .translation(at) * .scale(Vec3(size, size * f, size)))
            scene.lights.append(PointLight(position: at + Vec3(0, size * 0.5, 0), radius: 7, color: Vec3(5, 2.8, 1.1) * light * f))
        }
        for (i, q) in pages.enumerated() where !p.pages.contains(i) && seen(q) {
            add(.memoryPage, i, .trs(q + Vec3(0, sin(t * 1.7 + Float(i)) * 0.09, 0), yaw: t * 0.7 + Float(i), scale: Vec3(repeating: 1.15)) * .rotZ(sin(t * 1.1 + Float(i)) * 0.14), glow: 0.22 + 0.08 * sin(t * 2.6))
        }
        if running(.shadow, world) || (p.has(.shadow) && shadow.state == .resting) { if seen(shadow.position) { shadow.emit(time: t, key: 4_000_130, into: &scene) } }
        if running(.race, world), let r = raceTime, r >= 0 { for (i, q) in puffs.enumerated() where !caught.contains(i) {
            let sink = smoothstep01((r - Self.settles(i) + 3) / 3), next = !puffs.indices.contains { $0 < i && !caught.contains($0) }
            add(.thistlePuff, 40 + i, .trs(q + Vec3(0, sin(t * 2 + Float(i)) * 0.12 - sink * 0.75, 0), yaw: t * 1.3 + Float(i), scale: Vec3(repeating: next ? 2 : 1.6)), glow: next ? 0.6 : 0.2)
            if next { scene.lights.append(PointLight(position: q, radius: 5, color: Vec3(2.6, 2.4, 1.6))) }
        } }
        if running(.buns, world) { for i in buns.indices where !p.questMarks.contains(QuestID.buns.rawValue * 100 + i) {
            let q = bun(i); add(.bun, 50 + i, .trs(q, yaw: t * 0.8 + Float(i), scale: Vec3(repeating: 1.35)) * .rotZ(sin(t * 1.6 + Float(i)) * 0.22), glow: 0.06)
        } }
        if seen(caps[1]) { for (i, q) in caps.enumerated() {
            let g = capGlow[i], size = 0.86 + Float(3 - i) * 0.10, awake: Float = running(.caps, world) || p.has(.caps) ? 1 : 0.3, face = yawOf(caps[1] + Vec3(0.6, 0, 2.6) - q)
            add(.loudspeaker, 60 + i, .trs(q, yaw: face, scale: Vec3(1 + g * 0.05, 1 + g * 0.09, 1 + g * 0.05) * size) * .rotX(-g * 0.10), tint: Vec4(lerp(Vec3(1, 1, 1), Self.capHue[i], 0.45), 1), glow: 0.10 * awake + g * 0.7)
            scene.lights.append(PointLight(position: q + Vec3(0, 1.5, 0), radius: 3.5, color: Self.capHue[i] * (1.6 * awake)))
            if g > 0.05 { scene.lights.append(PointLight(position: q + Vec3(0, 1.5, 0), radius: 5, color: Self.capHue[i] * 5 * g)) }
        } }
        emitErrands(into: &scene, world: world)
        if seen(chime) {
            add(.chimeFrame, 70, .trs(chime, yaw: 0.5))
            let hung = p.has(.chime)
            for i in 0..<3 where hung {
                let swing = sin(ring * 5.5 + Float(i) * 1.3) * 0.5 * exp(-ring * 0.8) + sin(t * 1.3 + Float(i)) * 0.05
                add(.chimeTongue, 71 + i, .trs(chime, yaw: 0.5) * .translation(Vec3(Float(i - 1) * 0.45, 1.95, 0)) * .rotX(swing), glow: 0.1 * exp(-ring))
            }
        }
        if running(.chime, world) { for (i, q) in tongues.enumerated() where !p.questMarks.contains(QuestID.chime.rawValue * 100 + i) && seen(q) {
            add(.chimeTongue, 74 + i, .trs(q + Vec3(0, 0.3 + sin(t * 2 + Float(i)) * 0.06, 0), yaw: t) * .rotZ(0.5), glow: 0.25)
        } }
        if seen(table) {
            add(.feastTable, 80, .trs(table))
            for i in 0..<6 { let s: Float = i < 3 ? 1 : -1; add(.feastChair, 81 + i, .trs(table + Vec3(Float(i % 3 - 1) * 1.25 + (i == 4 ? 0.1 : 0), 0, s * 1.12), yaw: (s > 0 ? 0 : .pi) + Float(i * 7 % 5 - 2) * 0.07)) }
            if let c = p.choice(.chair) {                                                // the seventh chair, for whoever it is
                let at = c == 0 ? headChair : doorChair
                add(.feastChair, 88, .trs(at, yaw: c == 0 ? -.pi / 2 : yawOf(table - doorChair), scale: Vec3(repeating: c == 0 ? 1.12 : 1)), tint: Vec4(1.08, 1.0, 0.86, 1), glow: 0.03)
            }
        }
        if p.choice(.ember) == 0, seen(pipLamp) { add(.brazier, 90, .trs(pipLamp, scale: Vec3(repeating: 0.38))); lamp(91, pipLamp + Vec3(0, 0.40, 0), 0.26, 0.55) }
        if p.choice(.ember) == 1, seen(bridgeLamp) { add(.checkpointPost, 92, .trs(bridgeLamp, scale: Vec3(repeating: 1.25)), glow: 0.12); lamp(93, bridgeLamp + Vec3(0, 2.02, 0), 0.26, 0.8) }
        if hushIsHere(world), !world.cutscenes.isPlaying, seen(hushSpot) {
            let to = world.player.position - hushSpot
            Self.drawHush(at: hushSpot, yaw: to.length < 9 && to.flat.length > 0.3 ? yawOf(to) : 0.6, motion: .identity, into: &scene)
        }
    }

    /// Low to high: ember, honey, leaf, sky. The colours are the way in for anybody who cannot hear the tune.
    static let capHue = [Vec3(1.2, 0.38, 0.22), Vec3(1.15, 0.85, 0.2), Vec3(0.35, 1.15, 0.4), Vec3(0.35, 0.7, 1.35)]

    static func drawHush(at p: Vec3, yaw: Float, motion: simd_float4x4, into scene: inout FrameScene) {
        let breath = sin(scene.time * 1.6) * 0.012
        scene.instances.append(RenderInstance(mesh: .hush, transform: .trs(p, yaw: yaw, scale: Vec3(1 - breath, 1 + breath, 1 - breath)) * .rotZ(sin(scene.time * 0.8) * 0.025) * motion, key: 4_000_010, glow: 0.04))
        scene.lights.append(PointLight(position: p + Vec3(0, 0.7, 0), radius: 4, color: Vec3(1.1, 0.8, 0.5)))
    }
}
