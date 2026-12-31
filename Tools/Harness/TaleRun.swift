import Foundation
import simd

/// The whole tale, headless: `harness tale [-v]`. Anything that has to be reached is walked to with real physics.
final class TaleRun {
    private var failed = 0, passed = 0
    private let verbose: Bool, level: LevelData
    private init(verbose: Bool) { self.verbose = verbose; level = LevelData.build() }

    static func run(verbose: Bool) -> Bool {
        let t = TaleRun(verbose: verbose)
        t.places(); t.hunt(); t.gates(); t.oldSaves(); t.shop(); t.sideQuests(); t.errands(); t.folk(); t.choices(); t.scenes(); t.ending(); t.journey(); t.slowMotion(); t.fuzz()
        print("tale: \(t.passed) checks passed, \(t.failed) failed"); return t.failed == 0
    }
    private func check(_ ok: Bool, _ what: @autoclosure () -> String) {
        if ok { passed += 1; if verbose { print("  ok  ", what()) } } else { failed += 1; print("  FAIL", what()) }
    }

    // MARK: Driving

    private var heard: [GameEvent] = []
    private func world(_ p: Progress = Progress(), guards: Set<Guardian> = [], scenes: Bool = false, foes: Bool = false) -> World {
        var l = level; if !foes { l.enemies.removeAll { $0.kind != .boss } }
        let w = World(level: l, progress: p, guarding: guards); w.cutscenes.enabled = scenes; heard = []; return w
    }
    private func step(_ w: World, _ i: InputState = InputState()) { w.step(dt: 1 / 60, input: i); heard += w.drainEvents() }
    private func wait(_ w: World, _ s: Float) { for _ in 0..<Int(s * 60) { step(w) } }
    private func put(_ w: World, _ p: Vec3, facing q: Vec3? = nil) { w.player.teleport(to: p + Vec3(0, 0.1, 0), yaw: q.map { yawOf($0 - p) } ?? 0); w.camera.snap(behind: w.player); wait(w, 0.4) }
    private func press(_ w: World) { var i = InputState(); i.interactPressed = true; step(w, i); wait(w, 0.45) }
    private func said(_ s: String) -> Bool { heard.contains { if case .message(_, let t) = $0 { t.contains(s) } else { false } } }
    private func pages(_ s: StoryScene) -> Int { heard.count { if case .story(s) = $0 { true } else { false } } }
    private func villager(_ n: String) -> Vec3 { QuestPlaces.objects(level).first { if case .villager(n, _) = $0.kind { true } else { false } }!.position }
    private func object(_ f: (ObjectKind) -> Bool) -> Vec3 { level.objects.first { f($0.kind) }!.position }
    private func beside(_ w: World, _ p: Vec3, _ r: Float = 1.7) {
        for k in 0..<12 { let q = p + yawForward(Float(k) * .pi / 6) * r
            if let f = w.collision.raycast(origin: q + Vec3(0, 1.2, 0), direction: Vec3(0, -1, 0), maxDistance: 2), abs(f.point.y - p.y) < 0.7 { put(w, f.point, facing: p); if w.player.grounded { return } } }
        put(w, p + Vec3(0, 0, r), facing: p)
    }
    private func talk(_ w: World, _ n: String) { beside(w, w.objects.resident(n) ?? villager(n)); press(w) }

    /// Walks, hops ledges and gaps, and double-jumps when it has to.
    @discardableResult private func walk(_ w: World, to goal: Vec3, limit: Float = 14, reach: Float = 0.9, pace: Float = 1, until done: () -> Bool = { false }) -> Bool {
        var t: Float = 0, airborne: Float = 0, stuck: Float = 0, last = w.player.position, jumps = 0
        while t < limit {
            let p = w.player.position, to = goal - p, d = to.flat
            if done() || (d.length < reach && abs(to.y) < 1) { return true }
            var i = InputState(); let dir = d.unit, y = w.camera.yaw
            i.move = Vec2(simd_dot(dir, yawRight(y)), simd_dot(dir, yawForward(y))) * min(pace, max(d.length / 0.8, 0.4)); i.jumpHeld = true
            if w.player.grounded {
                airborne = 0; jumps = 0
                let ahead = w.collision.raycast(origin: p + dir * 0.6 + Vec3(0, 0.5, 0), direction: Vec3(0, -1, 0), maxDistance: 2.2)
                let wall = w.collision.raycast(origin: p + Vec3(0, 0.45, 0), direction: dir, maxDistance: 0.8)
                if ahead == nil || wall.map({ $0.normal.y < 0.6 }) ?? false || stuck > 0.5 { i.jumpPressed = true; jumps = 1; stuck = 0 }
            } else { airborne += 1 / 60; if jumps <= 1, w.player.velocity.y < 0.5, airborne > 0.1 { i.jumpPressed = true; jumps = 2 } }
            stuck = (p - last).flat.length < 0.02 ? stuck + 1 / 60 : 0; last = p
            step(w, i); t += 1 / 60
        }
        return done()
    }
    /// The nearest place on the route from which `p` might be walked to.
    private func approach(_ p: Vec3) -> Vec3 {
        let known = level.path.map(\.position) + level.checkpoints.map(\.position) + level.objects.compactMap { if case .villager = $0.kind { $0.position + Vec3(0.8, 0, 0.8) } else { nil } }
        return known.min { a, b in let da = a - p, db = b - p; return da.flat.length + abs(da.y) * 2 < db.flat.length + abs(db.y) * 2 }!
    }

    // MARK: Places

    private func places() {
        let w = world(); let c = w.collision
        func floor(_ p: Vec3, _ name: String) {
            let f = c.raycast(origin: p + Vec3(0, 0.6, 0), direction: Vec3(0, -1, 0), maxDistance: 2.2)
            check(f != nil && f!.normal.y > 0.7, "\(name) stands on a floor at \(p)")
            let head = c.raycast(origin: p + Vec3(0, 0.3, 0), direction: .up, maxDistance: 1.4); check(head == nil, "\(name) has room above it")
        }
        for (i, p) in w.quests.pages.enumerated() {
            floor(p, "page \(i)")
            let a = approach(p); put(w, a); let got = walk(w, to: p - Vec3(0, 0.85, 0)) { w.progress.pages.contains(i) }
            check(got && w.progress.pages.contains(i), "page \(i) can be walked to from \(a), ended at \(w.player.position)")
        }
        check(w.progress.pages.count == 14 && w.progress.maxHealth == 6, "all pages give one heart")
        check(w.questLog.pages.map { MemoryPage.all[$0].order } == w.questLog.pages.map { MemoryPage.all[$0].order }.sorted(), "the journal sorts pages by when they were written")
        for (i, p) in w.quests.bushes.enumerated() { floor(p, "bush \(i)") }
        for (i, p) in w.quests.caps.enumerated() { floor(p, "cap \(i)") }
        for (i, p) in w.quests.puffs.enumerated() { floor(p, "puff \(i)") }
        for (i, p) in w.quests.tongues.enumerated() { floor(p, "tongue \(i)") }
        floor(w.quests.chime, "chime"); floor(w.quests.hushSpot, "Hush")
        for r in 0..<4 { let s = QuestPlaces.spawns(level).first { $0.id == r * 1000 + 910 }!; floor(s.position, "tinker \(r)")
            put(w, approach(s.position)); check(walk(w, to: s.position, reach: 2.2), "tinker \(r) can be walked to"); press(w); check(heard.contains { if case .shop = $0 { true } else { false } }, "tinker \(r) opens the shop"); heard = [] }
        check(Set(QuestPlaces.spawns(level).map(\.id)).isDisjoint(with: Set(level.objects.map(\.id) + level.enemies.map(\.id) + level.pickups.map(\.id) + level.platforms.map(\.id))), "ids are free")
    }

    // MARK: The hunt

    private func hunt() {
        let w = world(guards: [.meadow])
        wait(w, 0.3); check(w.questLog.tracked?.id == "main0" && w.questLog.tracked!.steps.count == 6 && w.questLog.tracked!.target != nil, "the journal opens with the meadow hunt and points somewhere")
        // Exploring: from Daka's door along the ways the guide knows, down into the Low Hollow.
        put(w, .zero); for p in Guide(level: level).road(from: .zero, to: w.objects.place(of: .gardenShears)!).dropFirst() { walk(w, to: p, limit: 20) { w.progress.keyItems.contains(.gardenShears) } }
        check(w.progress.keyItems.contains(.gardenShears), "shears found on foot from the start, ended at \(w.player.position)"); check(heard.contains { if case .banner("Garden Shears", _) = $0 { true } else { false } }, "with a proper moment")
        // Climbing: the springcap up to the sky islet.
        let charm = w.objects.place(of: .emberCharm)!, air = charm.y - 2.2, cap = level.objects.filter { if case .springcap = $0.kind { true } else { false } }.map(\.position).min { ($0 - charm).length < ($1 - charm).length }!
        for go in 0..<6 where !w.progress.keyItems.contains(.emberCharm) {
            put(w, cap + Vec3(0, 1.6, 0)); _ = go
            var i = InputState(); let goal = charm
            for _ in 0..<240 where !w.progress.keyItems.contains(.emberCharm) {
                let d = (goal - w.player.position).flat, dir = d.unit, y = w.camera.yaw
                i.move = w.player.position.y > air ? Vec2(simd_dot(dir, yawRight(y)), simd_dot(dir, yawForward(y))) * min(1, d.length) : .zero
                i.jumpPressed = w.player.velocity.y < 0.3 && !w.player.grounded && w.player.position.y > air; i.jumpHeld = true; step(w, i)
            }
        }
        check(w.progress.keyItems.contains(.emberCharm), "ember charm reached by springcap, ended at \(w.player.position)")
        // Helping: Tamsin's spectacles.
        wait(w, 3); talk(w, "Old Tamsin"); check(w.progress.questsBegun.contains(QuestID.spectacles.rawValue), "Tamsin asks for help")
        for b in w.quests.bushes { beside(w, b, 1.2); check(w.objects.prompt == "Rummage", "a bush can be rummaged in (\(w.objects.prompt ?? "nil"))"); press(w) }
        check(!w.progress.keyItems.contains(.sunLens), "the lens is not given early")
        talk(w, "Old Tamsin"); check(w.progress.keyItems.contains(.sunLens) && w.progress.has(.spectacles) && w.progress.glimmers >= 15, "Tamsin gives her lens")
        check(Guardian.meadow.missing(w.progress) == ["Ember Toss"], "only the tool is missing now")
        w.progress.tools = [.emberToss]; check(Guardian.meadow.missing(w.progress).isEmpty, "Daka is ready for the meadow guardian")
        // The vane on its ledge.
        put(w, level.checkpoints.first { $0.index == 22 }!.position); walk(w, to: w.objects.place(of: .stormVane)!, limit: 16) { w.progress.keyItems.contains(.stormVane) }
        check(w.progress.keyItems.contains(.stormVane), "storm vane reached from checkpoint 22, ended at \(w.player.position)")
        // Found again after a reload? No.
        let again = world(w.progress, guards: [.meadow]); put(again, again.objects.place(of: .stormVane)!); wait(again, 0.5)
        check(!heard.contains { if case .banner("Storm Vane", _) = $0 { true } else { false } }, "a found item stays found after loading")
        let x = world(); x.guardianShrugged(.meadow); check(x.events.contains { if case .message("Nib", let t) = $0 { t.contains("Garden Shears, Sun Lens, Ember Charm and Ember Toss") } else { false } }, "Nib names what is missing")
        x.guardianShrugged(.meadow); check(x.events.count { if case .message = $0 { true } else { false } } == 1, "but does not nag")
    }

    // MARK: Gates

    /// On the route, in sight of the gate but outside its keeper's reach.
    private func road(_ g: Guardian) -> Vec3 {
        let gate = QuestPlaces.gate(g, in: level)!.position
        let way = zip(level.path, level.path.dropFirst()).flatMap { a, b in (0..<8).map { lerp(a.position, b.position, Float($0) / 8) } }
        return way.filter { $0.z > gate.z && ($0 - gate).flat.length > 21.5 && ($0 - gate).flat.length < 23.8 && abs($0.y - gate.y) < 7 }.min { ($0 - gate).length < ($1 - gate).length }!
    }
    private func gateIsOpen(_ w: World, _ g: Guardian) -> Bool {
        let s = QuestPlaces.gate(g, in: level)!, f = yawForward(s.yaw)
        return w.collision.raycast(origin: s.position + Vec3(0, 1.2, 0) + f * 2, direction: -f, maxDistance: 4) == nil
    }
    /// Waits like somebody who skips every scene.
    private func idle(_ w: World, _ s: Float) { for _ in 0..<Int(s * 60) { w.skipCutscene(); step(w) } }
    private func gates() {
        for g in Guardian.allCases {
            let cp = level.checkpoints.last { $0.region == g.rawValue }!
            var p = Progress(); p.checkpoint = cp.index; p.litLanterns = Set(0..<g.rawValue)
            let near = road(g)
            let w = world(p, guards: Set(Guardian.allCases), scenes: true); put(w, near); idle(w, 6); check(!gateIsOpen(w, g), "\(g) gate shut at first"); check(!w.guardianAwake(g), "\(g) guardian asleep")
            w.progress.litLanterns.insert(g.rawValue); idle(w, 7); check(!gateIsOpen(w, g), "\(g) gate still shut with only the lantern"); check(w.guardianAwake(g), "\(g) guardian awake")
            check(w.progress.scenes.contains(CutsceneID.wake(g).rawValue), "\(g) waking scene had its turn")
            if w.enemies.bossStatus != nil { put(w, level.checkpoints.first { $0.region == g.rawValue }!.position); idle(w, 2) }
            w.guardianBeaten(g); put(w, near); idle(w, 7); check(gateIsOpen(w, g), "\(g) gate open with both"); check(w.progress.scenes.contains(CutsceneID.release(g).rawValue), "\(g) release scene had its turn")
            // Wrong order: beaten first (it cannot happen in play, but a save might say so).
            var q = p; q.beatenGuardians = [g]; let v = world(q, guards: Set(Guardian.allCases), scenes: true); put(v, near); idle(v, 6); check(!gateIsOpen(v, g), "\(g) gate needs the lantern too")
            v.progress.litLanterns.insert(g.rawValue); idle(v, 7); check(gateIsOpen(v, g), "\(g) gate opens when the lantern follows")
            // Loading with both done opens it at once; loading with one does not.
            var r = p; r.litLanterns.insert(g.rawValue); check(!gateIsOpen(world(r, guards: Set(Guardian.allCases), scenes: true), g), "\(g) stays shut after loading"); r.beatenGuardians = [g]; check(gateIsOpen(world(r, guards: Set(Guardian.allCases), scenes: true), g), "\(g) stays open after loading")
            let none = world(p, scenes: true); guard none.enemies.keepers.isEmpty else { continue }; put(none, near); none.progress.litLanterns.insert(g.rawValue); idle(none, 7); check(gateIsOpen(none, g), "\(g) gate needs no guardian that is not there")
        }
    }

    private func oldSaves() {
        for cp in level.checkpoints {
            var p = Progress(); p.checkpoint = cp.index; p.litLanterns = Set(0..<cp.region)
            let w = world(p, guards: Set(Guardian.allCases)); wait(w, 1)
            for g in Guardian.allCases where g.rawValue < cp.region { check(w.progress.beatenGuardians.contains(g) && Set(g.needs).isSubset(of: w.progress.keyItems) && gateIsOpen(w, g), "old save at checkpoint \(cp.index) is past \(g)") }
            for g in Guardian.allCases where g.rawValue >= cp.region { check(!w.progress.beatenGuardians.contains(g), "old save at checkpoint \(cp.index) still has \(g) ahead") }
            check((w.player.position - cp.position).length < 1.5, "old save starts at checkpoint \(cp.index)")
        }
        var lit = Progress(); lit.litLanterns = [0, 1]; check(world(lit, guards: [.meadow, .grotto]).progress.beatenGuardians == [.meadow], "a lit later lantern counts too")
        var done = Progress(); done.finished = true; done.litLanterns = [0, 1, 2, 3]; done.checkpoint = 30; let w = world(done, guards: Set(Guardian.allCases), scenes: true); wait(w, 3)
        check(w.progress.beatenGuardians.count == 3 && w.progress.keyItems.count == 5 && w.cutscene == nil && pages(.ending) == 0, "a finished journey loads quietly")
        let bare = #"{"checkpoint":4,"maxHealth":6,"glimmers":40,"tools":[0],"litLanterns":[0],"collected":[12],"finished":false,"playTime":10}"#
        check((try? JSONDecoder().decode(Progress.self, from: Data(bare.utf8))) == nil, "bare old JSON needs SaveStore's merge, as before")
        var full = Progress(); full.pages = [1, 99]; full.choices = [11, 77]; full.questMarks = [3, 9999]; full.scenes = [500]; full.questsBegun = [42]; full.upgrades = ["nonsense": 9]
        if let d = try? JSONEncoder().encode(full), let b = try? JSONDecoder().decode(Progress.self, from: d) { let v = world(b); wait(v, 1); _ = v.questLog; check(b == full, "unknown entries survive a round trip and harm nothing") } else { check(false, "progress encodes") }
    }

    private func shop() {
        let w = world(); check(!w.buy(.staff) && w.progress.level(of: .staff) == 0, "no glimmers, no sale")
        w.progress.glimmers = 400
        for (i, cost) in Upgrade.prices.enumerated() { let before = w.progress.purse; check(w.buy(.staff) && w.progress.purse == before - cost && w.progress.level(of: .staff) == i + 1, "staff level \(i + 1) costs \(cost)") }
        check(!w.buy(.staff), "nothing after the last level"); check(!w.buy(.seed), "no seed, no better seed"); w.progress.tools = [.burstSeed]; check(w.buy(.seed), "with the seed, a better one")
        let h = w.progress.maxHealth; w.buy(.coat); check(w.progress.maxHealth == h + 1 && w.player.health == h + 1, "the lining adds a heart"); w.buy(.coat); check(w.progress.maxHealth == h + 1, "the second level does not"); w.buy(.coat); check(w.progress.maxHealth == h + 2, "the third does")
        check(w.progress.glimmers == 400, "the wardrobe's count is never spent")
        for r in 0..<4 { check(!Tinker.lines(w.progress, region: r).isEmpty, "Tuppence has something to say in region \(r)") }
    }

    // MARK: Side quests

    private func sideQuests() {
        do { // the shy shadow, all the way home along the route
            let w = world(); beside(w, w.quests.shadow.position, 1.2); check(w.objects.prompt == nil, "nothing to hold before Pip has asked")
            talk(w, "Pip"); let hearts = w.progress.maxHealth; beside(w, w.quests.shadow.position, 1.2); check(w.objects.prompt == "Take its hand", "the shadow can be led"); press(w)
            check(w.quests.shadow.state == .following, "it follows")
            var home = Vec3(37, 5, -88), steps = 0; let goal = villager("Pip")
            func carry(_ speed: Float, _ target: Vec3) { while (home - target).length > 0.5, steps < 5000 { let to = target - home; home += to.unit * min(speed / 60, to.length); steps += 1; w.player.teleport(to: home, yaw: 0); w.player.invulnerable = 1; step(w) } }
            carry(5.5, home + Vec3(-14, 8, 10)); check(w.quests.shadow.state == .following, "at a walk it keeps up")
            carry(20, home + Vec3(-30, 0, 20)); check(w.quests.shadow.state == .waiting && said("sat down"), "too fast, and it sits down")
            home = w.quests.shadow.position + Vec3(0.8, 0, 0); w.player.teleport(to: home, yaw: 0); step(w); w.quests.press(.shadow, world: w)
            carry(5.5, goal + Vec3(1.2, 0.5, 0.6)); for _ in 0..<400 where !w.progress.has(.shadow) { w.player.teleport(to: goal + Vec3(1.2, 0.2, 0.6), yaw: 0); step(w) }
            check(w.progress.has(.shadow) && w.progress.maxHealth == hearts + 1, "Pip has a shadow again, and Daka a heart")
        }
        do { // the letter
            var p = Progress(); p.checkpoint = 30; p.litLanterns = [0, 1, 2]; p.collected = Set(level.enemies.filter { $0.kind == .boss }.map(\.id))
            let w = world(p); talk(w, "Miller Oat"); check(w.progress.questsBegun.contains(QuestID.letter.rawValue), "the letter is taken")
            put(w, Anchor.hearthCenter); wait(w, 1.5); beside(w, w.quests.hushSpot, 1.5); check(w.objects.prompt == "Give letter", "Hush can be given it (\(w.objects.prompt ?? "nil"))"); press(w)
            check(w.progress.has(.letter) && said("Fenna"), "nine winters late"); press(w); check(said("She thanked me") || said("Go on"), "and Hush talks afterwards")
        }
        do { // the pirate radio, once she has current and a valve
            var p = Progress(); p.questsDone = [QuestID.power.rawValue]; let w = world(p); talk(w, "Aunt Static"); check(said("off the air") && !w.progress.questsBegun.contains(QuestID.caps.rawValue), "no radio without a valve"); w.progress.questsDone.insert(QuestID.courier.rawValue); talk(w, "Aunt Static"); beside(w, w.quests.caps[1], 1.2); wait(w, 6); check(heard.contains { if case .sound(.humD, _) = $0 { true } else { false } }, "the caps sing by themselves")
            w.quests.press(.cap(0), world: w); wait(w, 2); check(w.quests.tapped == 0 && said("Krrk"), "a wrong loudspeaker crackles")
            check(!w.progress.keyItems.contains(.tuningFork), "no fork yet"); for i in QuestSystem.tune { for _ in 0..<600 where w.quests.spots(w).isEmpty { step(w) }; w.quests.press(.cap(i), world: w); wait(w, 0.4) }
            check(w.quests.found(.caps, w.progress) == 5, "the tune is right"); talk(w, "Aunt Static"); check(w.progress.has(.caps) && w.progress.keyItems.contains(.tuningFork), "Static gives her fork")
        }
        do { // the race
            let w = world(); talk(w, "Tansy Thistledown"); wait(w, 10); check(w.quests.raceTime == nil && !w.progress.has(.race), "standing about loses the race")
            put(w, QuestPlaces.Cliffs.puffs[0] + Vec3(1.5, 0.2, 1.5)); w.quests.talk(to: "Tansy Thistledown", at: villager("Tansy Thistledown"), written: [], world: w); wait(w, 1.7)
            let t = w.time; for (i, q) in w.quests.puffs.enumerated() { walk(w, to: q - Vec3(0, 0.95, 0), limit: 6) { w.quests.caught.contains(i) || w.quests.raceTime == nil } }
            check(w.quests.found(.race, w.progress) == 10, "a plain runner catches all ten in \(w.time - t) s (caught \(w.quests.caught.count), at \(w.player.position))"); talk(w, "Tansy Thistledown"); check(w.progress.has(.race), "Tansy takes it well")
        }
        do { // the buns
            let w = world(); talk(w, "Pell the Baker"); let before = w.progress.glimmers
            for (i, b) in w.quests.buns.enumerated() { put(w, QuestPlaces.ground(b - Vec3(0, 1.3, 0), w.collision))
                for k in 0..<1200 where !w.progress.questMarks.contains(QuestID.buns.rawValue * 100 + i) { let y = w.camera.yaw, d = (b - w.player.position).flat; var inp = InputState(); if d.length > 0.8 { inp.move = Vec2(simd_dot(d.unit, yawRight(y)), simd_dot(d.unit, yawForward(y))) * 0.6 }; inp.jumpPressed = k % 45 == 0; inp.jumpHeld = true; inp.attackPressed = k % 45 == 14; step(w, inp) }
                check(w.progress.questMarks.contains(QuestID.buns.rawValue * 100 + i), "bun \(i) can be bopped") }
            talk(w, "Pell the Baker"); check(w.progress.has(.buns) && w.progress.glimmers >= before + 20, "the buns are home")
        }
        do { // the chime
            let w = world(); put(w, w.quests.tongues[0]); check(w.progress.questMarks.isEmpty, "no tongues before Bramwick asks"); talk(w, "Old Bramwick")
            for (i, q) in w.quests.tongues.enumerated() { put(w, approach(q)); walk(w, to: q - Vec3(0, 0.55, 0)) { w.progress.questMarks.contains(QuestID.chime.rawValue * 100 + i) }; check(w.progress.questMarks.contains(QuestID.chime.rawValue * 100 + i), "tongue \(i) found on foot, ended at \(w.player.position)") }
            beside(w, w.quests.chime, 1.3); check(w.objects.prompt == "Hang", "the chime can be mended (\(w.objects.prompt ?? "nil"))"); press(w); check(w.progress.has(.chime), "it rings")
        }
        for q in QuestID.allCases { let w = world(); w.quests.finish(q, w); w.quests.finish(q, w); check(w.progress.glimmers == q.info.glimmers, "\(q) pays once"); if q.info.giver != "Nib" { talk(w, q.info.giver) }; check(!w.progress.questsBegun.contains(q.rawValue), "\(q) is not offered twice") }
    }

    /// The errands of the four worlds, each done on foot from thing to thing.
    private func errands() {
        func visit(_ w: World, _ q: QuestID, _ label: String) {
            for (i, at) in w.quests.things[q]!.enumerated() { beside(w, at, 1.2); check(w.objects.prompt == label, "\(q) \(i) says \(label) (\(w.objects.prompt ?? "nil"))"); press(w); check(w.quests.marked(q, i, w), "\(q) \(i) counts") }
            check(w.quests.found(q, w.progress) == q.info.steps, "\(q) has all its steps"); if q.info.giver != "Nib" { check(w.questLog.side.contains { $0.id == "side\(q.rawValue)" && $0.target != nil }, "\(q) points somewhere") }
        }
        for (q, label) in [(QuestID.round, "Light"), (.trail, "Look"), (.star, "Switch off"), (.knots, "Untie")] {
            let w = world(), hearts = w.progress.maxHealth; talk(w, q.info.giver); check(w.progress.questsBegun.contains(q.rawValue), "\(q.info.giver) asks"); visit(w, q, label); talk(w, q.info.giver)
            check(w.progress.has(q) && w.progress.glimmers >= q.info.glimmers && w.progress.maxHealth == hearts + q.info.hearts, "\(q) is done and paid")
        }
        do { // Hazel only thanks for shears that were found
            func thanked(_ p: Progress) -> (String, String) {
                let w = world(p); talk(w, "Hazel Thorne"); visit(w, .trail, "Look"); talk(w, "Hazel Thorne"); check(w.progress.has(.trail), "the trail ends")
                return (QuestID.trail.thanks(w.progress)[0].text, w.questLog.side.first { $0.id == "side\(QuestID.trail.rawValue)" }?.text ?? "")
            }
            var with = Progress(); with.keyItems.insert(.gardenShears); let a = thanked(Progress()), b = thanked(with)
            check(a.0.contains("No shears") && a.1.contains("pool in the Low Hollow"), "without the shears Hazel sends him on"); check(b.0.contains("shears you keep") && b.1.contains("one pair of shears"), "with the shears she lets him keep them")
        }
        do { // the third coat lining catches a fall as well as a blow, once per rest
            var p = Progress(); p.upgrades[Upgrade.coat.rawValue] = 3; let w = world(p); wait(w, 0.5); let home = w.player.position
            func fall() { w.player.teleport(to: Vec3(home.x, -60, home.z), yaw: 0); for _ in 0..<400 where w.phase == .playing { step(w) }; for _ in 0..<400 where w.phase != .playing { step(w) } }
            w.player.health = 2; fall(); check(w.player.health == 1, "a fall costs one heart"); fall(); check(w.player.health == 1, "the lining keeps the last heart in a fall")
            wait(w, 1); fall(); check(w.player.health == w.progress.maxHealth, "being set down is no rest: the next fall is a defeat")
            w.player.health = 1; fall(); check(w.player.health == 1, "a defeat is a rest")
        }
        do { // the staff lights a porch lamp as well
            let w = world(); talk(w, "Linnet Reed"); let at = w.quests.things[.round]![0]; w.applyHit(Hit(center: at + Vec3(0, 1.1, 0.5), radius: 0.9, damage: 1, knock: .zero, source: .staff)); check(w.quests.marked(.round, 0, w), "the staff lights a porch lamp")
        }
        do { // three switches: too slow trips them, a run keeps them
            let w = world(); talk(w, "Odalie Broth"); let s = w.quests.things[.power]!; beside(w, s[0], 1.2); press(w); check(w.quests.tripped[0] > 0, "a switch holds"); wait(w, QuestSystem.tripTime + 0.5); check(w.quests.tripped == [0, 0, 0] && w.quests.found(.power, w.progress) == 0, "and trips")
            beside(w, s[0], 1.2); press(w); let t = w.time; for i in 1..<3 { check(walk(w, to: s[i], limit: 12, reach: 1.5), "switch \(i) can be run to"); for _ in 0..<60 where w.objects.prompt != "Throw" { step(w) }; press(w) }
            check(w.quests.found(.power, w.progress) == 3, "a runner throws all three in \(w.time - t) s"); talk(w, "Odalie Broth"); check(w.progress.has(.power), "the block is lit")
        }
        do { // Button
            let w = world(); talk(w, "Ines Parcel"); let from = w.quests.button.position; wait(w, 12); check((w.quests.button.position - from).length < 30 && w.quests.found(.courier, w.progress) == 0, "Button waits for company")
            for _ in 0..<60 * 90 where w.quests.found(.courier, w.progress) == 0 { let b = w.quests.button; if (b.position - w.player.position).flat.length > 5 { walk(w, to: QuestPlaces.ground(b.position - Vec3(0, 1.4, 0), w.collision), limit: 0.5, reach: 2) } else { step(w) } }
            check(w.quests.found(.courier, w.progress) == 1, "a plain walker follows Button to the end, at \(w.quests.button.next), \(w.player.position)"); talk(w, "Ines Parcel"); check(w.progress.has(.courier), "Ines signs for it")
        }
        do { // daylight in jars
            let w = world(), hearts = w.progress.maxHealth; talk(w, "Vero Umber"); talk(w, "Gladwyn Fairweather"); check(!w.progress.has(.daylight), "nobody is accused without a jar"); visit(w, .daylight, "Look"); talk(w, "Gladwyn Fairweather"); check(w.progress.has(.daylight) && w.progress.maxHealth == hearts + 1 && said("Wednesdays"), "Gladwyn owns up")
        }
        do { // the Patience
            let w = world(); w.progress.tools = [.gustBellows]; w.progress.activeTool = .gustBellows; talk(w, "Captain Marrow")
            for (i, b) in w.quests.bags.enumerated() { beside(w, b, 2.2); for _ in 0..<60 * 12 where !w.quests.marked(.ship, i, w) { var k = InputState(); k.toolHeld = true; k.toolPressed = w.time.truncatingRemainder(dividingBy: 1) < 0.02; step(w, k) }; check(w.quests.marked(.ship, i, w), "bag \(i) fills up"); wait(w, 2) }
            wait(w, 6); check(w.quests.raised == 1, "the Patience is up"); talk(w, "Captain Marrow"); check(w.progress.has(.ship), "and her captain knows"); check(world(w.progress).quests.raised == 1, "and she stays up after loading")
        }
        do { // the quiet ones begin and end by themselves
            var p = Progress(); p.checkpoint = 30; p.litLanterns = [0, 1, 2]; p.choices = [20]; p.scenes = Set(CutsceneID.allCases.map(\.rawValue)); p.collected = Set(level.enemies.filter { $0.kind == .boss }.map(\.id))
            let w = world(p), hearts = w.progress.maxHealth
            for (q, label) in [(QuestID.rooms, "Light"), (.clock, "Wind")] { beside(w, w.quests.things[q]![0], 1.2); wait(w, 0.5); for _ in 0..<3 where !w.progress.questsBegun.contains(q.rawValue) { wait(w, 0.5) }; check(w.progress.questsBegun.contains(q.rawValue), "\(q) begins"); visit(w, q, label); check(w.progress.has(q), "\(q) ends") }
            check(w.progress.maxHealth == hearts + 1 && said("It says Daka"), "nine rooms are worth a heart")
        }
        do { // the city's chain in the journal
            var p = Progress(); p.litLanterns = [0]; p.beatenGuardians = [.meadow]; let w = world(p, guards: Set(Guardian.allCases)); let e = w.questLog.main.first { $0.id == "main1" }!
            check(e.steps.count == 6 && e.target != nil && e.hint.contains("Dark Block"), "the journal leads to the dark block first (\(e.hint))")
        }
    }

    /// Everybody has a home on a floor, a face, something to say, and comes back from a walk.
    private func folk() {
        let w = world(), all = QuestPlaces.people.flatMap { $0 }
        check(Set(all.map(\.name)).count == all.count && Set(all.map(\.mesh)).count == all.count && Folk.cast.count == all.count, "\(all.count) people, no two alike")
        for who in all {
            guard let at = w.objects.resident(who.name) else { check(false, "\(who.name) is there"); continue }
            check(!StoryScene.manner(who.name).isEmpty && StoryScene.villagerLines(who.name, lit: [0, 1, 2, 3])?.isEmpty == false, "\(who.name) has words for before and after")
            put(w, approach(at)); check(walk(w, to: at, reach: 2.2) || walk(w, to: w.objects.resident(who.name)!, reach: 2.2) || w.objects.prompt == "Talk", "\(who.name) can be walked to, ended at \(w.player.position)")
            for _ in 0..<30 where w.objects.prompt != "Talk" { step(w) }; heard = []; press(w); check(heard.contains { if case .message(who.name, _) = $0 { true } else { false } }, "\(who.name) answers")
        }
        let v = world(); var far: [String: Float] = [:]; put(v, Vec3(12, 1.4, -40))
        for _ in 0..<60 * 40 { step(v); for who in QuestPlaces.Meadow.people where who.stroll != nil { far[who.name] = max(far[who.name] ?? 0, (v.objects.resident(who.name)! - who.home).flat.length) } }
        for (n, d) in far { check(d > 1, "\(n) goes for a walk (\(d) m)") }
        check(v.level.regions.map(\.name) == RegionNames.title, "the regions carry their new names")
    }

    /// The end can neither be lost nor fallen out of.
    private func ending() {
        var p = Progress(); p.checkpoint = 30; p.litLanterns = [0, 1, 2]; p.collected = Set(level.enemies.filter { $0.kind == .boss }.map(\.id)); p.scenes = Set(CutsceneID.allCases.map(\.rawValue)); p.scenes.remove(CutsceneID.ending.rawValue)
        let w = world(p); beside(w, object { if case .greatLantern(3) = $0 { true } else { false } }, 2.9); press(w); for _ in 0..<60 * 20 where w.phase != .victory { step(w) }
        check(w.progress.finished && w.progress.endingPending, "finished, but not seen yet"); wait(w, 1)
        let saved = try? JSONDecoder().decode(Progress.self, from: JSONEncoder().encode(w.progress)), again = world(saved ?? Progress()); check(again.phase == .playing, "a reload starts in play"); wait(again, 3); check(again.phase == .victory && pages(.ending) == 1, "and leads back to the ending")
        wait(again, World.endingTime + 0.5); check(!again.progress.endingPending, "seen once, it is over"); let third = world(again.progress); wait(third, 5); check(third.phase == .playing && pages(.ending) == 0, "and stays over")
        w.player.teleport(to: Anchor.hearthCenter + Vec3(130, -38, 0), yaw: 0); let health = w.player.health; wait(w, 6); check(w.player.grounded && w.player.position.y > 40 && w.player.health >= health && w.phase == .victory, "nobody falls out of the happy end (\(w.player.position))")
        var fall = p; fall.litLanterns = [0, 1, 2, 3]; let f = world(fall); f.player.teleport(to: Anchor.hearthCenter + Vec3(130, -38, 0), yaw: 0); for _ in 0..<60 * 20 where f.phase != .victory { step(f) }; wait(f, 2); check(f.phase == .victory && f.player.grounded, "a fall before the ending only delays it")
    }

    private func choices() {
        for c in ChoiceID.allCases { for option in 0...1 {
            var p = Progress(); p.litLanterns = c == .ember ? [] : c == .chair ? [0, 1] : [0, 1, 2]; if c == .nib { p.checkpoint = 30; p.scenes = [CutsceneID.confession.rawValue] }
            let w = world(p)
            switch c {
            case .ember, .chair: for _ in 0..<2 { talk(w, c.question.speaker) }
            case .nib: put(w, level.checkpoints.first { $0.index == 30 }!.position); wait(w, 0.5)
            }
            check(w.choice?.id == c, "\(c) is asked"); check(!w.answer(7), "nonsense is not an answer"); check(w.answer(option) && w.progress.choice(c) == option && w.choice == nil, "\(c) answered \(option)"); check(!w.answer(1 - option), "and stays answered")
            var plain = Progress(); plain.litLanterns = [0, 1, 2, 3]; var chosen = plain; chosen.choices = w.progress.choices
            check(StoryScene.ending.pages(for: plain).map(\.text) != StoryScene.ending.pages(for: chosen).map(\.text), "\(c) \(option) changes the ending")
            if c != .nib { check(StoryScene.villagerLines(c.question.speaker, { var q = Progress(); q.litLanterns = [0]; q.choices = chosen.choices; return q }())?.isEmpty == false, "\(c) \(option) changes what is said") }
        } }
        let w = world(); for _ in 0..<2 { talk(w, "Granny Burr") }; check(w.choice != nil, "asked"); put(w, .zero); check(w.choice == nil && w.progress.choices.isEmpty, "walking away puts it off"); for _ in 0..<2 { talk(w, "Granny Burr") }; check(w.choice != nil, "and she asks again")
    }

    // MARK: Scenes

    private func ready(_ id: CutsceneID) -> (World, Vec3) {
        var p = Progress(); p.scenes = Set(CutsceneID.allCases.map(\.rawValue)); p.scenes.remove(id.rawValue); p.scenes.formUnion([CutsceneID.told, CutsceneID.told + 1, CutsceneID.told + 2])
        let boss = level.enemies.first { $0.kind == .boss }!.id
        func lantern(_ i: Int) -> Vec3 { object { if case .greatLantern(i) = $0 { true } else { false } } }
        switch id {
        case .arrival: return (world(scenes: true), .zero)
        case .nib: p.scenes.insert(CutsceneID.arrival.rawValue); return (world(p, scenes: true), Vec3(-4.8, 1.2, -24.5))
        case .lantern0, .lantern1, .lantern2:
            let i = id.rawValue - 2; p.litLanterns = Set(0..<i); p.scenes.remove(CutsceneID.told + i); return (world(p, scenes: true), lantern(i))
        case .confession: p.checkpoint = 30; p.litLanterns = [0, 1, 2]; p.choices = [20]; return (world(p, scenes: true), Anchor.hearthCenter + Vec3(0, -1.4, 28))
        case .beforeSnuffer: p.checkpoint = 30; p.litLanterns = [0, 1, 2]; p.choices = [20]; return (world(p, scenes: true), Anchor.hearthCenter + Vec3(0, 0, 20))
        case .afterSnuffer: p.checkpoint = 30; p.litLanterns = [0, 1, 2]; p.choices = [21]; p.collected = [boss]; return (world(p, scenes: true), Anchor.hearthCenter + Vec3(0, 0, 8))
        case .ending: p.checkpoint = 30; p.litLanterns = [0, 1, 2]; p.collected = [boss]; p.choices = [21]; let w = world(p, scenes: true); return (w, lantern(3))
        case .wake0, .wake1, .wake2, .release0, .release1, .release2:
            let g = Guardian(rawValue: (id.rawValue - CutsceneID.wake0.rawValue) % 3)!; p.litLanterns = Set(0...g.rawValue)
            if id.rawValue >= CutsceneID.release0.rawValue { p.beatenGuardians = [] }
            let w = world(p, guards: [g], scenes: true); if id.rawValue >= CutsceneID.release0.rawValue { w.progress.scenes.remove(id.rawValue); w.guardianBeaten(g) } else { w.progress.scenes.remove(id.rawValue) }
            return (w, road(g))
        }
    }
    private func begin(_ id: CutsceneID) -> World {
        let (w, at) = ready(id)
        switch id {
        case .lantern0, .lantern1, .lantern2, .ending: beside(w, at, 2.9); press(w)
        default: put(w, at)
        }
        for _ in 0..<300 where w.cutscene?.id != id { step(w) }
        return w
    }
    private func scenes() {
        for id in CutsceneID.allCases {
            var w = begin(id); guard w.cutscene?.id == id else { check(false, "\(id) begins"); continue }
            check(w.cutscene!.canSkip && w.progress.scenes.contains(id.rawValue), "\(id) begins")
            // Watched to the end while every button is mashed: Daka stays put and is safe, the lens is never inside anything.
            let from = w.player.position, health = w.player.health, t0 = w.time; var lines = 0, last: Dialogue?, buried = 0, bars: Float = 0
            while w.cutscene?.id == id, w.time - t0 < 80 {
                var i = InputState(); i.move = Vec2(1, 1); i.jumpPressed = true; i.attackPressed = true; i.dashPressed = true; i.interactPressed = true; step(w, i)
                guard let s = w.cutscene, s.id == id else { break }
                if let l = s.line, l != last { lines += 1; last = l }; bars = max(bars, s.letterbox)
                let c = w.buildScene().camera; if !(c.position.x.isFinite && c.fovY > 0.2 && (c.position - c.target).length > 0.3) { buried += 1 }
                if let f = w.collision.raycast(origin: c.position, direction: .up, maxDistance: 0.25), f.normal.y < -0.5 { buried += 1 }
            }
            check(w.cutscene?.id != id && w.time - t0 < 60, "\(id) ends by itself after \(String(format: "%.1f", w.time - t0)) s with \(lines) lines"); check((w.player.position - from).flat.length < 0.6 && w.player.health == health, "\(id) keeps Daka still and safe"); check(buried == 0 && bars > 0.95, "\(id) keeps a clean lens (\(buried))")
            let watched = after(id, w)
            // Skipped at once, skipped halfway, and quit halfway with the save loaded again: the same outcome each time.
            w = begin(id); w.skipCutscene(); heardTail(w); check(w.cutscene?.id != id && after(id, w) == watched, "\(id) skipped at once ends the same")
            w = begin(id); wait(w, 2); for _ in 0..<3 { w.advanceCutscene(); step(w) }; w.skipCutscene(); heardTail(w); check(after(id, w) == watched, "\(id) skipped halfway ends the same")
            w = begin(id); wait(w, 1.5); let saved = w.progress; heard = []; let v = World(level: { var l = level; l.enemies.removeAll { $0.kind != .boss }; return l }(), progress: saved, guarding: w.guarding); v.cutscenes.enabled = true
            for _ in 0..<(id == .ending ? 5400 : 240) where !(id == .ending && v.phase == .victory) { step(v) }; check(v.cutscene?.id != id && after(id, v) == watched, "\(id) quit halfway and loaded ends the same (\(after(id, v)) vs \(watched))")
        }
        // With no screen for scenes nothing ever takes the controls.
        let w = world(); for _ in 0..<300 { var i = InputState(); i.move = Vec2(0, 1); step(w, i); if w.cutscene != nil { check(false, "scenes stay off"); break } }; check(w.player.position.z < -5, "controls work from the first frame")
    }
    private func heardTail(_ w: World) { heard += w.drainEvents(); wait(w, 0.2) }
    /// What a scene must leave behind.
    private func after(_ id: CutsceneID, _ w: World) -> String {
        switch id {
        case .nib: "nib \(w.companion.isPresent)"
        case .lantern0, .lantern1, .lantern2: "pages \(pages(.memory(id.rawValue - 2)))"
        case .ending: "end \(pages(.ending)) \(w.phase == .victory) \(w.progress.finished)"
        case .afterSnuffer: "hush \(w.quests.hushIsHere(w))"
        default: "free \(w.cutscene?.id != id)"
        }
    }

    /// The Snuffer beaten for real, then the last lantern, with every scene on.
    private func journey() {
        var p = Progress(); p.checkpoint = 30; p.litLanterns = [0, 1, 2]; p.collected = Set(level.enemies.filter { $0.kind == .boss }.map(\.id))
        let w = world(p, scenes: true); wait(w, 1); var seen: [CutsceneID] = []
        func watch() { if let s = w.cutscene, seen.last != s.id { seen.append(s.id) } }
        put(w, Anchor.hearthCenter + Vec3(0, -1.4, 28)); for _ in 0..<60 * 60 where w.choice == nil { step(w); watch() }; check(w.answer(1), "Nib is answered")
        // Straight from the last blow to the lamp: it must wait until the two have talked.
        beside(w, object { if case .greatLantern(3) = $0 { true } else { false } }, 2.9); press(w); check(!w.progress.litLanterns.contains(3), "the last lamp waits for the talk")
        put(w, Anchor.hearthCenter + Vec3(0, 0, 10)); for _ in 0..<60 * 60 where !(w.quests.hushIsHere(w) && w.cutscene == nil) { step(w); watch() }
        beside(w, object { if case .greatLantern(3) = $0 { true } else { false } }, 2.9); press(w); for _ in 0..<60 * 60 where w.phase != .victory { step(w); watch() }
        check(seen == [.confession, .afterSnuffer, .ending] && w.phase == .victory && pages(.ending) == 1, "the last act plays in order: \(seen)")
        let bot = RouteBot.run(); check(bot.failures.isEmpty && bot.world.phase == .victory && bot.world.progress.scenes.isSuperset(of: [CutsceneID.told, CutsceneID.told + 1, CutsceneID.told + 2]), "the route bot still finishes, and every memory is told")
    }

    private func slowMotion() {
        func travel(_ slow: Bool) -> (Float, Float) {
            let w = World(level: level); let e = w.enemies.enemies.first { $0.kind == .gloamb && $0.position.z < -45 }!; put(w, e.position + Vec3(0, 0, 6)); for _ in 0..<240 where e.state != .chase { step(w) }
            if slow { w.slowMotion(scale: 0.2, seconds: 1) }; let a = e.position, b = w.player.position; var i = InputState(); i.move = Vec2(1, 0); var foe: Float = 0, me: Float = 0, la = a, lb = b
            for _ in 0..<48 { step(w, i); foe += (e.position - la).flat.length; me += (w.player.position - lb).flat.length; la = e.position; lb = w.player.position }; return (foe, me)
        }
        let n = travel(false), s = travel(true); check(s.0 < n.0 * 0.5 && s.1 > n.1 * 0.55 && s.1 < n.1, "slow motion: foe \(n.0) to \(s.0) m, Daka \(n.1) to \(s.1) m")
    }

    /// Hours of nonsense in the villages: nothing may crash, trap Daka or leave a scene hanging.
    private func fuzz() {
        for seed in 0..<12 {
            var r = SeededRandom(UInt64(seed * 77 + 5)), p = Progress(); p.tools = Set(ToolKind.allCases); p.activeTool = .emberToss; p.litLanterns = Set(0..<(seed % 4)); p.maxHealth = 9
            let w = world(p, guards: seed % 2 == 0 ? Set(Guardian.allCases) : [], scenes: seed % 3 != 0, foes: true); var stuck: Float = 0, worst: Float = 0
            for k in 0..<60 * 60 {
                if k % 420 == 0 { let v = level.objects.filter { switch $0.kind { case .villager, .greatLantern, .gate: true; default: false } }; w.player.teleport(to: v[Int(r.unit() * Float(v.count - 1))].position + Vec3(r.range(-2, 2), 0.5, r.range(1, 3)), yaw: r.range(-3, 3)) }
                var i = InputState(); i.move = Vec2(r.range(-1, 1), r.range(-1, 1)); i.jumpPressed = r.unit() < 0.03; i.attackPressed = r.unit() < 0.05; i.toolPressed = r.unit() < 0.02; i.interactPressed = r.unit() < 0.06; i.dashPressed = r.unit() < 0.02; step(w, i)
                if r.unit() < 0.01 { _ = w.answer(Int(r.unit() * 2)) }; if r.unit() < 0.001 { w.skipCutscene() }; if r.unit() < 0.002 { w.respawn() }; if r.unit() < 0.002 { _ = w.questLog }; if r.unit() < 0.002, let g = Guardian.allCases.first(where: { w.guardianAwake($0) }) { w.guardianBeaten(g) }
                stuck = w.cutscene != nil ? stuck + 1 / 60 : 0; worst = max(worst, stuck)
            }
            heard = []; check(worst < 60 && w.player.position.x.isFinite && !w.player.controlLocked || w.enemies.bossStatus != nil, "fuzz \(seed): longest scene \(worst) s")
        }
    }

    // MARK: Pictures

    /// `harness still out.png scene seconds`: a frame of a cutscene. Scenes go by their CutsceneID name.
    static func still(_ out: String, _ name: String, _ seconds: Float, size: (Int, Int) = (1600, 740)) throws {
        guard let id = CutsceneID.allCases.first(where: { "\($0)" == name }) else { return print("no scene \(name)") }
        let t = TaleRun(verbose: false), w = t.begin(id); t.wait(w, max(seconds - 0.4, 0))
        print(w.cutscene?.line.map { "\($0.speaker): \($0.text)" } ?? "-")
        try render({ w.step(dt: 1 / 60, input: InputState()); return w.buildScene() }, frames: 24, level: t.level, size: size, to: out)
    }
    /// A stretch of a story scene, frame by frame.
    static func film(_ id: CutsceneID, from seconds: Float, frames: Int) -> [FrameScene] {
        let t = TaleRun(verbose: false), w = t.begin(id); t.wait(w, max(seconds, 0)); return (0..<frames).map { i in w.step(dt: 1 / 60, input: InputState()); var s = w.buildScene(); if i == 0 { s.cameraCut = true }; return s }
    }
    /// `harness found out.png item seconds`: the moment a key item is picked up, through the player's own lens.
    static func found(_ out: String, _ item: Int, _ seconds: Float, size: (Int, Int) = (1600, 740)) throws {
        var p = Progress(); p.scenes = Set(CutsceneID.allCases.map(\.rawValue))
        let t = TaleRun(verbose: false), w = t.world(p, scenes: true); t.beside(w, w.objects.place(of: KeyItem.allCases[item]) ?? .zero, 2.4); w.objects.give(KeyItem.allCases[item], world: w); t.wait(w, max(seconds - 0.4, 0))
        try render({ w.step(dt: 1 / 60, input: InputState()); return w.buildScene() }, frames: 24, level: t.level, size: size, to: out)
    }
    /// `harness props out.png x y z eyeX eyeY eyeZ [option]`: the quests all running, or all done from option 2 on, seen from a fixed eye.
    static func props(_ out: String, _ v: [Float], size: (Int, Int) = (1600, 740)) throws {
        let t = TaleRun(verbose: false); var p = Progress()
        p.questsBegun = Set(QuestID.allCases.map(\.rawValue)); let option = v.count > 6 ? Int(v[6]) : 0; p.choices = [option % 2, 10 + option % 2]; p.scenes = [0, 1]; if option > 1 { p.questsDone = p.questsBegun }
        let w = t.world(p, foes: true), eye = Vec3(v[3], v[4], v[5]), at = Vec3(v[0], v[1], v[2]); w.player.teleport(to: v.count > 9 ? Vec3(v[7], v[8], v[9]) : Vec3(eye.x, at.y - 1, eye.z + 1), yaw: 0); w.camera.snap(behind: w.player)
        try render({ w.step(dt: 1 / 60, input: InputState()); var s = w.buildScene(); s.camera.position = eye; s.camera.target = at; s.camera.fovY = 0.7; return s }, frames: 30, level: t.level, size: size, to: out)
    }
    /// `harness cast out.png name count [w h] [spacing] [distance] [x y z]`: meshes in a row on the ground at home, from MeshID `name` on: the people and the things of the errands.
    static func cast(_ out: String, _ name: String, _ count: Int, size: (Int, Int), spacing: Float, distance: Float, at: Vec3?) throws {
        let t = TaleRun(verbose: false), w = t.world(Progress()), all = Array(MeshID.allCases), first = all.firstIndex { "\($0)" == name } ?? 0, row = Array(all[first..<min(first + count, all.count)]), c = QuestPlaces.ground(at ?? Vec3(-1, 1.2, -5), w.collision)
        w.player.teleport(to: c + Vec3(0, 0, 9), yaw: 0); let span = Float(row.count - 1) * spacing
        try render({
            w.step(dt: 1 / 60, input: InputState()); var s = w.buildScene(); s.instances.removeAll { (Vec3($0.transform.columns.3.x, $0.transform.columns.3.y, $0.transform.columns.3.z) - c).length < span / 2 + 3 && $0.key >= 1_000_000 }
            for (i, m) in row.enumerated() { let q = c + Vec3(Float(i) * spacing - span / 2, 0, 0); s.instances.append(RenderInstance(mesh: m, transform: .trs(QuestPlaces.ground(q, w.collision), yaw: .pi + 0.25), key: UInt64(9_000_000 + i))) }
            s.camera.target = c + Vec3(0, distance * 0.14, 0); s.camera.position = c + Vec3(0, distance * 0.22, distance); s.camera.fovY = 0.6; return s
        }, frames: 30, level: t.level, size: size, to: out)
    }
}
