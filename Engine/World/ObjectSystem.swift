import Foundation
import simd

/// Moving platforms, pickups, springcaps, lanterns, gates, chests, signs, villagers, checkpoints.
final class ObjectSystem {
    /// Label for the context action near the player ("Read", "Talk", "Open", "Light"), nil if none.
    private(set) var prompt: String? = nil

    private let things: [WorldObject]
    let platforms: [PlatformBody]
    private let platformIndex: [Int: Int]
    private let pickups: PickupField
    private let regionNames: [String]
    private let bossID: Int?
    private var actionLock: Float = 0       // one press (or swing) starts at most one interaction
    private var messageLock: Float = 0      // repeated hits do not repeat a hint
    private var finishTimer: Float? = nil   // victory waits for the last lantern's ceremony
    private var trophyTurn: Float?
    private var trophy: (item: KeyItem, age: Float)?            // held up for all to see
    private var rockHintShown = false, wheelHintShown = false

    init(level: LevelData, progress: Progress, guarding: Set<Guardian> = []) {
        let done = progress.collected
        let passed = Set(level.checkpoints.map(\.index).filter { !level.isFurther($0, than: progress.checkpoint) })
        things = QuestPlaces.objects(level).map { WorldObject($0, progress: progress, guarding: guarding, passed: passed) }
        let awake = Set(level.objects.compactMap { o -> Int? in
            switch o.kind {
            case .pinwheel(let g), .brazier(let g): done.contains(o.id) ? g : nil
            default: nil
            }
        })
        platforms = level.platforms.map { PlatformBody($0, active: $0.group == 0 || awake.contains($0.group)) }
        platformIndex = Dictionary(level.platforms.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
        pickups = PickupField(level: level, progress: progress)
        regionNames = level.regions.map(\.name)
        bossID = level.enemies.first { $0.kind == .boss }?.id
        if progress.litLanterns.contains(3), !progress.finished || progress.endingPending { finishTimer = 1 }     // quit during the finale, or before it was seen
    }

    func registerColliders(world: World) {
        for p in platforms { p.register(in: world.collision) }
        for o in things where o.solid {
            // Never wrap a respawning player in a lamp post.
            if case .checkpoint(let i) = o.kind, world.level.checkpoints.contains(where: { $0.index == i && ($0.position - o.position).flat.length < 0.7 }) { continue }
            world.collision.setDynamic(id: o.colliderID, mesh: ObjectCollider.object(o.kind, scale: o.scale), transform: .trs(o.position, yaw: o.spawn.yaw))
        }
    }

    /// Runs BEFORE the player so riders are carried by this frame's platform motion.
    func updatePlatforms(world: World, dt: Float) { for p in platforms { p.step(world: world, dt: dt) } }

    func platformPosition(id: Int) -> Vec3? { platformIndex[id].map { platforms[$0].transform.position } }

    /// Spawn loose pickups that pop out and magnet to the player (enemy drops).
    func drop(_ kind: PickupKind, count: Int, at p: Vec3) { pickups.drop(kind, count: count, at: p) }

    func respawnReset(world: World) {
        pickups.respawnReset()
        for p in platforms { p.restore(world: world) }
        prompt = nil
    }

    // MARK: Per frame

    func update(world: World, input: InputState, dt: Float) {
        actionLock = max(actionLock - dt, 0); messageLock = max(messageLock - dt, 0)
        for p in platforms { p.noteRider(world.player, world: world) }
        pickups.update(world: world, dt: dt)
        for o in things { tick(o, world: world, dt: dt) }
        if let t = trophy { trophy = t.age + dt < Self.trophyTime ? (t.item, t.age + dt) : nil }
        let open = world.phase == .playing && !world.cutscenes.isPlaying && trophy == nil
        let target = open ? promptTarget(world: world) : nil
        prompt = target?.label
        if input.interactPressed, actionLock <= 0, let target {
            actionLock = 0.35
            if let o = target.object { interact(o, world: world); prompt = o.promptLabel } else if let s = target.spot { world.quests.press(s, world: world) }
        }
        if let t = finishTimer, world.phase == .playing, !world.cutscenes.isPlaying {
            finishTimer = t > dt ? t - dt : nil
            if finishTimer == nil { world.quests.finale(world) }
        }
    }

    private func promptTarget(world: World) -> (label: String, object: WorldObject?, spot: QuestSystem.Spot?)? {
        let player = world.player
        guard !player.isDead else { return nil }
        let facing = yawForward(player.yaw)
        var best: (label: String, object: WorldObject?, spot: QuestSystem.Spot?)?, bestScore = Float.infinity
        /// Prefers what Daka looks at.
        func consider(_ p: Vec3, _ radius: Float, _ height: Float) -> Bool {
            let d = p - player.position, distance = d.flat.length
            guard distance < radius, abs(d.y) < height else { return false }
            let score = distance - simd_dot(d.flat.unit, facing) * 0.6
            guard score < bestScore else { return false }
            bestScore = score; return true
        }
        for o in things { if let label = o.promptLabel, consider(o.position, o.promptRadius, o.promptHeight) { best = (label, o, nil) } }
        for s in world.quests.spots(world) where consider(s.position, 2, 1.8) { best = (s.label, nil, s.spot) }
        return best
    }

    private func interact(_ o: WorldObject, world: World) {
        actionLock = 0.35
        switch o.kind {
        case .greatLantern(let i): world.player.reach(); light(o, index: i, world: world)
        case .chest: world.player.reach(); open(o, world: world)
        case .sign(let text): say("Signpost", text, world); world.play(.talk, at: o.position)
        case .villager(let name, let lines):
            world.quests.talk(to: name, at: o.position, written: lines, world: world); o.talk = 1.6
        case .tinker:
            let lines = Tinker.lines(world.progress, region: o.spawn.id / 1000)
            world.say(lines[o.line % lines.count]); o.line += 1; o.talk = 1.6
            world.events.append(.shop)
        default: break
        }
    }

    private func say(_ speaker: String, _ text: String, _ world: World) { world.events.append(.message(speaker: speaker, text: text)) }
    private func hint(_ speaker: String, _ text: String, _ world: World) {
        guard messageLock <= 0 else { return }
        messageLock = 3; say(speaker, text, world); world.play(.denied)
    }

    // MARK: Hits

    /// An attack/tool hit volume; returns number of objects affected.
    @discardableResult func receive(_ hit: Hit, world: World) -> Int {
        var n = 0
        for o in things where o.isTouched(by: hit) && react(o, to: hit, world: world) { n += 1 }
        return n
    }

    private func react(_ o: WorldObject, to hit: Hit, world: World) -> Bool {
        let isStaff = hit.source == .staff || hit.source == .spin
        switch o.kind {
        case .greatLantern(let i):
            guard !o.on, isStaff || hit.source == .ember, o.cooldown <= 0 else { return false }
            o.cooldown = 0.5; actionLock = 0.35
            light(o, index: i, world: world); return true
        case .chest:
            guard !o.on, hit.source != .gust else { return false }
            actionLock = 0.35
            open(o, world: world); return true
        case .crackedRock:
            guard !o.on else { return false }
            if hit.source == .burst { shatter(o, world: world); return true }
            guard hit.source != .gust, o.cooldown <= 0 else { return false }
            o.cooldown = 0.4; o.kick()
            world.play(.denied, at: hit.center); world.particles.emit(.hitSpark, at: hit.center, scale: 0.6)
            if !rockHintShown {
                rockHintShown = true
                say("Cracked Rock", world.progress.tools.contains(.burstSeed) ? "Clink! Those cracks run deep. A Burst Seed would finish the job." : "Clink! Those cracks run deep, but it needs something with more pop.", world)
            }
            return true
        case .pinwheel(let g):
            if o.on { if hit.source == .gust { o.speed = max(o.speed, 14) }; return false }
            if hit.source == .gust { wake(o, group: g, cue: .pinwheel, world: world); return true }
            guard isStaff, o.cooldown <= 0 else { return false }
            o.cooldown = 0.4; o.speed = 3
            if !wheelHintShown { wheelHintShown = true; say("Pinwheel", "It barely turns. A proper gust of wind would get it going.", world) }
            return true
        case .brazier(let g):
            guard !o.on, isStaff || hit.source == .ember else { return false }
            wake(o, group: g, cue: .ember, world: world)
            world.particles.emit(.emberBurst, at: o.point(0, 1.15)); return true
        default: return false
        }
    }

    // MARK: Activations

    private func light(_ o: WorldObject, index: Int, world: World) {
        guard !o.on else { return }
        if index == 3, let bossID, !world.progress.collected.contains(bossID) {
            hint("Skyhearth Lantern", "The Snuffer's shadow still smothers the wick. Drive it out first!", world); return
        }
        if index == 3, world.cutscenes.enabled, bossID != nil, !world.quests.hushIsHere(world) {          // the last act has an order: first the two of them talk, then the lamp
            hint("Skyhearth Lantern", "Not yet. Somebody is waiting in the middle of the hearth.", world); return
        }
        o.start()
        world.progress.litLanterns.insert(index); world.quests.lanternLit()
        let flame = o.point(0, 3.6)
        world.camera.focus(on: flame, seconds: 3)
        world.player.invulnerable = max(world.player.invulnerable, 3.5)     // the camera is looking away
        world.particles.emit(.lanternIgnite, at: flame, scale: 1.5)
        world.play(.lantern, at: flame); world.shake(0.45)
        let place = regionNames.indices.contains(index) ? regionNames[index] : "The Lantern Isles"
        world.events.append(.banner(title: "Lantern Lit", subtitle: index == 3 ? "Dawn returns to every isle" : "\(place) glows again"))
        if index == 3 { finishTimer = world.cutscenes.enabled ? 1.2 : 3 }
    }

    /// A key item goes into the pack: held high for a moment, with everything else holding its breath.
    func give(_ item: KeyItem, world: World) {
        guard world.progress.keyItems.insert(item).inserted else { return }
        trophy = (item, 0); trophyTurn = nil
        let hero = world.player
        hero.invulnerable = max(hero.invulnerable, Self.trophyTime + 0.5)
        world.slowMotion(scale: 0.2, seconds: 0.9)
        world.camera.focus(on: hero.position + Vec3(0, 2, 0), seconds: 1.8)
        world.particles.emit(.glimmerPop, at: hero.position + Vec3(0, 2, 0), scale: 3); world.particles.emit(.checkpoint, at: hero.position)
        world.play(.toolGet, at: hero.position)
        world.events.append(.banner(title: item.title, subtitle: item.purpose))
        world.say(Dialogue("Nib", item.found, .cheeky))
    }
    static let trophyTime: Float = 2.4
    var isAdmiring: Bool { trophy != nil }
    /// Close, low and from the front while a find is held up. The lens looks for the side with the clearest view.
    func trophyView(_ world: World) -> CameraState? {
        guard let trophy, world.cutscenes.enabled, !world.cutscenes.isPlaying else { return nil }
        let hero = world.player, aim = hero.position + Vec3(0, 1.62, 0), push = smoothstep01(trophy.age / Self.trophyTime) * 0.35
        func room(_ a: Float) -> Float { world.collision.raycast(origin: aim, direction: (yawForward(hero.yaw + a) * 3.2 + Vec3(0, -0.25, 0)).unit, maxDistance: 3.4)?.distance ?? 3.4 }
        let turn = trophyTurn ?? [0.42, -0.42, 1.2, -1.2, 2.2, -2.2].max { room($0) < room($1) - 0.3 } ?? 0.42
        trophyTurn = turn
        var c = CameraState()
        c.position = aim + yawForward(hero.yaw + turn) * (max(min(room(turn) - 0.3, 3.1), 1.4) - push) + Vec3(0, -0.25, 0); c.target = aim + Vec3(0, 0.12, 0); c.fovY = 0.80
        return c
    }
    /// Where somebody stands just now.
    func resident(_ name: String) -> Vec3? { things.first { if case .villager(name, _) = $0.kind { true } else { false } }?.position }
    func place(of item: KeyItem) -> Vec3? { things.first { if case .keyItem(item) = $0.kind { true } else { false } }?.position }

    private func open(_ o: WorldObject, world: World) {
        guard !o.on, case .chest(let tool) = o.kind else { return }
        o.start()
        world.progress.collected.insert(o.spawn.id)
        world.progress.tools.insert(tool); world.progress.activeTool = tool
        world.particles.emit(.chestOpen, at: o.point(0, 0.6))
    }

    private func shatter(_ o: WorldObject, world: World) {
        o.start()
        world.progress.collected.insert(o.spawn.id)
        world.collision.setDynamic(id: o.colliderID, mesh: nil, transform: .identity)
        world.particles.emit(.rockBreak, at: o.point(0, 0.9), scale: 1.4 * o.scale); world.particles.emit(.dust, at: o.position, scale: 2)
        world.play(.breakRock, at: o.position); world.shake(0.3)
    }

    private func wake(_ o: WorldObject, group: Int, cue: SoundCue, world: World) {
        o.start(); o.speed = 24
        world.progress.collected.insert(o.spawn.id)
        world.play(cue, at: o.position)
        var nearest: Vec3?
        for p in platforms where p.spawn.group == group && group != 0 && !p.active {
            p.activate()
            let at = p.transform.position
            world.particles.emit(.checkpoint, at: at)
            if simd_distance(at, o.position) < simd_distance(nearest ?? Vec3(repeating: .infinity), o.position) { nearest = at }
        }
        if let nearest { world.camera.focus(on: nearest, seconds: 1.8) }
    }

    // MARK: Behaviour over time

    private func tick(_ o: WorldObject, world: World, dt: Float) {
        let before = o.time, player = world.player
        o.advance(dt)
        func reached(_ t: Float) -> Bool { o.on && before < t && o.time >= t }
        let toPlayer = player.position - o.position, distance = toPlayer.length
        switch o.kind {
        case .springcap:
            guard o.time > 0.15, player.velocity.y <= 0.01, toPlayer.flat.length < 1.1 * o.scale + 0.12 else { break }
            let top = 0.86 * o.scale
            // Either resting on the cap or having crossed it during this step.
            guard toPlayer.y < top + 0.12, toPlayer.y > top - 0.25 * min(o.scale, 1) - max(-player.velocity.y * dt, 0) else { break }
            o.start()
            player.launch(height: Tuning.springcapHeight * o.scale)
            world.particles.emit(.springPuff, at: o.point(0, 0.9)); world.play(.spring, at: o.position)
        case .greatLantern:
            if reached(0.5) { world.particles.emit(.lanternIgnite, at: o.point(0, 3.6), scale: 1) }
            if reached(1.1) { world.particles.emit(.lanternIgnite, at: o.point(0, 3.6), scale: 2); world.shake(0.2) }
            if o.on, distance < 60, o.puffs(every: 0.1, dt) { world.particles.emit(.lanternFire, at: o.point(0, 3.4), scale: o.scale) }
        case .brazier:
            if o.on, distance < 45, o.puffs(every: 0.13, dt) { world.particles.emit(.lanternFire, at: o.point(0, 1.25), scale: 0.45 * o.scale) }
        case .checkpoint(let i):
            guard !o.on, toPlayer.flat.length < 2, abs(toPlayer.y) < 2, !player.isDead, world.phase == .playing else { break }
            o.start()
            player.health = min(player.health + 1, max(world.progress.maxHealth, player.health))
            world.particles.emit(.checkpoint, at: o.point(0, 1.7)); world.play(.checkpoint, at: o.position)
            if world.level.isFurther(i, than: world.progress.checkpoint) { world.progress.checkpoint = i; world.events.append(.checkpoint) }
        case .chest(let tool):
            if reached(0.45) {
                world.play(.toolGet, at: o.position); world.particles.emit(.glimmerPop, at: o.point(0, 1.4), scale: 1.5)
                world.events.append(.toolUnlocked(tool))
                say(tool.title, Self.usage(tool) + (world.progress.tools.count > 1 ? " Press Swap to change tools." : ""), world)
            }
        case .gate(let lantern):
            tickGate(o, lantern: lantern, before: before, distance: distance, world: world, dt: dt)
        case .keyItem(let item):
            guard !world.progress.keyItems.contains(item), distance < 40 else { break }
            if o.puffs(every: 0.35, dt) { world.particles.emit(.sleepyFirefly, at: o.point(0, 0.9), scale: 0.7) }
            if toPlayer.flat.length < 1.25, abs(toPlayer.y) < 1.6, !player.isDead, world.phase == .playing, !world.cutscenes.isPlaying { give(item, world: world) }
        case .villager, .tinker:
            let near = distance < 6
            if !near, distance < 60, o.stroll(on: world.collision, waiting: world.quests.expects(o.spawn, world), dt: dt) { world.collision.moveDynamic(id: o.colliderID, transform: .trs(o.position, yaw: o.spawn.yaw)); break }
            o.yaw = dampAngle(o.yaw, near && toPlayer.flat.length > 0.2 ? yawOf(toPlayer) : o.spawn.yaw, near ? 6 : 2, dt)
        case .pinwheel:
            if reached(0.4), distance < 60 { world.particles.emit(.gust, at: o.point(0, 2.2), direction: yawForward(o.yaw)) }
        case .crackedRock, .sign, .windmill: break
        }
    }

    private func tickGate(_ o: WorldObject, lantern: Int, before: Float, distance: Float, world: World, dt: Float) {
        if !o.on {
            let guardian = Guardian(rawValue: lantern).flatMap { world.guarding.contains($0) && !world.progress.beatenGuardians.contains($0) ? $0 : nil }
            if world.progress.litLanterns.contains(lantern), guardian == nil { if !world.cutscenes.isPlaying { o.start(at: -WorldObject.gateDelay) } }
            else if distance < 5.5, !o.hinted {
                o.hinted = true
                if let guardian, world.progress.litLanterns.contains(lantern) { say("Sealed Gate", "Its lamp is warm, but it will not open while \(guardian.tale.name) holds the road.", world); return }
                let place = regionNames.indices.contains(lantern) ? " of \(regionNames[lantern])" : ""
                say("Sealed Gate", "Its little lamp is cold. Light the Great Lantern\(place) and the gate will wake.", world)
            } else if distance > 25 { o.hinted = false }
            return
        }
        guard before < WorldObject.gateSlide else { return }
        if before < 0, o.time >= 0 {
            world.play(.gate, at: o.position)
            if distance < 45, distance > 8 { world.camera.focus(on: o.point(0, 2.2), seconds: 2.2) }
        }
        let open = o.gateOpen
        if open >= 0.9 { if o.solid { o.solid = false; world.collision.setDynamic(id: o.colliderID, mesh: nil, transform: .identity) } }
        else if o.time > 0 {
            world.collision.moveDynamic(id: o.colliderID, transform: .trs(o.position - Vec3(0, open * o.gateTravel, 0), yaw: o.yaw))
        }
        if o.time > 0, distance < 50, o.puffs(every: 0.12, dt) { world.particles.emit(.dust, at: o.position + yawRight(o.yaw) * sin(o.time * 9) * 1.8 * o.scale) }
        if o.time >= WorldObject.gateSlide, distance < 25 { world.shake(0.15) }
    }

    private static func usage(_ tool: ToolKind) -> String {
        switch tool {
        case .emberToss: "Press Tool to lob a glowing ember. It stings Gloams and lights cold braziers from afar."
        case .gustBellows: "Hold Tool to blow. It spins pinwheels and slows a fall. Hold Dash in the air to glide."
        case .burstSeed: "Press Tool to toss a Burst Seed, then step back! Cracked rocks do not survive the pop."
        }
    }

    // MARK: Drawing

    func emit(into scene: inout FrameScene, world: World) {
        let focus = scene.focus, eye = scene.camera.position, far: Float = 90 * 90
        func visible(_ p: Vec3) -> Bool { simd_distance_squared(p, focus) < far || simd_distance_squared(p, eye) < far }
        for p in platforms where visible(p.transform.position) { p.emit(into: &scene) }
        pickups.emit(into: &scene, visible: visible)
        for o in things where o.isLandmark || visible(o.position) {
            if case .keyItem(let item) = o.kind, world.progress.keyItems.contains(item) { continue }
            o.emit(into: &scene)
        }
        if let trophy {
            let rise = easeOutBack(trophy.age / 0.5), leave = smoothstep01((trophy.age - Self.trophyTime + 0.35) / 0.35), p = world.player.position + Vec3(0, 1.45 + 0.82 * rise, 0)
            scene.instances.append(RenderInstance(mesh: WorldObject.mesh(of: trophy.item), transform: .trs(p, yaw: scene.time * 2.4, scale: Vec3(repeating: max(1.15 * rise * (1 - leave), 0.02))), key: 4_000_050, glow: 0.25))
            scene.lights.append(PointLight(position: p, radius: 8, color: Vec3(5, 3.8, 1.8) * (1 - leave)))
        }
    }
}
