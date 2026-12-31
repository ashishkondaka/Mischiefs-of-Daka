import Foundation
import simd

/// `harness feel`: sounds of the special blows, presses at the end of a hurt, the shiver in a freeze-frame, and running on out of a blow.
enum FeelCheck {
    static let rates: [Float] = [1 / 30, 1 / 60, 1 / 120]
    struct Result { var ok: Bool, what: String }

    static func run() -> Bool {
        let all = sounds() + presses() + shivers() + giants() + runs()
        for r in all { print(r.ok ? "ok  " : "BAD ", r.what) }
        print("feel: \(all.count { $0.ok }) of \(all.count) hold"); return all.allSatisfy(\.ok)
    }

    /// A wide empty floor.
    final class Floor {
        let world: World, dt: Float
        private(set) var heard: [SoundCue] = []
        init(dt: Float = 1 / 60, calm: Bool = false) {
            var l = LevelData(), m = MeshData()
            for p in [Vec3(-80, 0, 80), Vec3(80, 0, 80), Vec3(80, 0, -80), Vec3(-80, 0, -80)] { m.vertices.append(MeshBuilder.vertex(p, .up, .init(Vec3(0.5, 0.5, 0.5), .stone))) }
            m.indices = [0, 1, 2, 0, 2, 3]; l.addSolid(m)
            l.regions = [RegionInfo(name: "", subtitle: "", min: Vec3(-90, -40, -90), max: Vec3(90, 90, 90), look: EnvironmentLook(), killY: -30, ambientParticle: .soft, ambientColor: .one)]
            l.checkpoints = [CheckpointInfo(index: 0, position: .zero, yaw: 0, region: 0)]
            var g = Progress(); g.maxHealth = 8; g.tools = Set(ToolKind.allCases)
            world = World(level: l, progress: g, guarding: []); world.cutscenes.enabled = false; self.dt = dt; world.camera.reduceMotion = calm
            for _ in 0..<Int(0.5 / dt) { step() }
        }
        var hero: Player { world.player }
        func foe(_ kind: GloamKind, away d: Float) -> Enemy { world.enemies.place(kind, at: hero.position + yawForward(hero.yaw) * d) }
        func step(push: Float = 0, _ tune: (inout InputState) -> Void = { _ in }) {
            var i = InputState(); i.move.y = push; tune(&i); world.step(dt: dt, input: i)
            for e in world.drainEvents() { if case .sound(let c, _) = e { heard.append(c) } }
        }
        func wait(_ s: Float, push: Float = 0) { for _ in 0..<Int((s / dt).rounded()) { step(push: push) } }
        func hush() { heard = [] }
        /// Where the parts of a foe are drawn.
        func looks(_ e: Enemy) -> [simd_float4x4] { var s = FrameScene(); e.emit(into: &s, nearby: true); return s.instances.map(\.transform) }
    }
    static func gap(_ a: [simd_float4x4], _ b: [simd_float4x4]) -> Float {
        guard a.count == b.count else { return .infinity }
        return zip(a, b).map { simd_distance($0.columns.3, $1.columns.3) }.max() ?? 0
    }

    // MARK: Sounds

    static func sounds() -> [Result] {
        var out: [Result] = []
        func tell(_ name: String, _ f: Floor, _ cue: SoundCue, _ times: Int, plain: Int? = 0) {
            let n = f.heard.count { $0 == cue }, hits = f.heard.count { $0 == .hitEnemy }
            out.append(Result(ok: n == times && (plain == nil || hits == plain), what: "\(name): \(cue) x\(n), plain hits x\(hits)"))
        }
        func swing(_ f: Floor, times: Int) { for _ in 0..<times { f.step { $0.attackPressed = true }; f.wait(0.21) } }
        do {
            let f = Floor(), e = f.foe(.stovegut, away: 1.6); e.enter(.stunned); f.hush()
            for n in 0..<4 { e.stunLength = 60; f.step { $0.attackPressed = true }; var t: Float = 0; while f.hero.action.move != .chain(n), t < 0.5 { f.step(); t += f.dt }; while !f.hero.action.struck, t < 1 { f.step(); t += f.dt }
                if n == 2 { tell("three blows", f, .finisher, 0, plain: nil); f.hush() } }
            f.wait(0.1); tell("last blow of the chain", f, .finisher, 1)
        }
        do { let f = Floor(); swing(f, times: 4); f.wait(0.4); tell("a chain through the air", f, .finisher, 0) }
        for foe in [true, false] {                                          // two blows in the air, then the dive
            let f = Floor(), e = f.foe(.stovegut, away: 1.2); e.enter(.stunned); e.stunLength = 60
            f.step { $0.jumpPressed = true; $0.jumpHeld = true }; for _ in 0..<16 { f.step { $0.jumpHeld = true } }; f.step { $0.jumpPressed = true; $0.jumpHeld = true }
            var t: Float = 0, dived = false
            while t < 2 { let press = !dived && Int(t * 60) % 12 == 0; f.step(push: dived ? 1 : 0) { $0.attackPressed = press; $0.jumpHeld = true }; t += f.dt; if f.hero.action.move == .slam, !dived { dived = true; f.hush(); if !foe { e.position.x += 20 } } }
            var s = FrameScene(); f.hero.emit(into: &s, world: f.world); out.append(Result(ok: s.particles.isEmpty, what: "no ribbon of light stays behind (\(s.particles.count) sprites)"))
            if foe { out.append(Result(ok: dived, what: "he dives")); tell("slam on a foe", f, .finisher, 1); out.append(Result(ok: !f.heard.contains(.stomp), what: "without the plain stomp under it")) }
            else { tell("slam on bare ground", f, .finisher, 0); out.append(Result(ok: f.heard.contains(.stomp), what: "bare ground keeps its stomp")) }
        }
        do { let f = Floor(), e = f.foe(.stovegut, away: 1.8); e.enter(.stunned); e.stunLength = 60; f.hush(); for _ in 0..<60 { f.step { $0.attackPressed = f.hero.action.move == .none && f.hero.isFree; $0.attackHeld = true } }; f.hush(); f.wait(0.4)
            tell("big spin", f, .finisher, 1) }
        do { let f = Floor(), e = f.foe(.stovegut, away: 1.8); e.enter(.stunned); e.stunLength = 60; f.hero.kindle(1); f.hush(); f.step { $0.attackPressed = true; $0.attackHeld = true; $0.toolHeld = true }; for _ in 0..<50 { f.step { $0.attackHeld = true; $0.toolHeld = true } }
            tell("flare", f, .finisher, 1); out.append(Result(ok: !f.heard.contains(.explosion), what: "without the explosion under it")) }
        do { let f = Floor(), e = f.foe(.gloamb, away: 1.7); e.enter(.windup); f.hush(); var t: Float = 0
            while t < 1.5, !f.heard.contains(.counter) { f.step { $0.attackPressed = e.state == .windup && t > 0.1 && f.hero.isFree }; t += f.dt }
            tell("answer to a wind-up", f, .counter, 1) }
        do { let f = Floor(); f.hush(); f.step(push: 1) { $0.dashPressed = true }; f.step(push: 1)
            f.hero.takeDamage(1, from: f.hero.position + Vec3(0, 0, -1), world: f.world); f.step()
            tell("a blow through a dash", f, .perfectDodge, 1); out.append(Result(ok: !f.heard.contains(.toolSwitch), what: "a dodge no longer clicks like the tool belt"))
            f.wait(0.45); let e = f.foe(.gloamb, away: 1.7); e.enter(.stunned); e.stunLength = 9; f.wait(0.05); f.hush(); f.step { $0.attackPressed = true }; f.wait(0.4)
            tell("riposte", f, .counter, 1) }
        return out
    }

    // MARK: Presses in a hurt

    enum Press: CaseIterable { case jump, attack, dash }
    /// Presses `early` seconds before the hurt lets go of him and tells whether it happened.
    static func answered(_ p: Press, early: Float, dt: Float, then: (Floor) -> Void = { _ in }) -> Bool {
        let f = Floor(dt: dt); f.hero.takeDamage(1, from: f.hero.position + Vec3(0, 0, -1), world: f.world)
        var locked: Float = 0, done = false
        let lock: Float = 0.36                                         // Player.Feel.hurtLock
        while locked < 0.7 {
            let frozen = f.world.hitStop > 0, now = !done && !frozen && locked >= lock - early - 1e-4, vy = f.hero.velocity.y
            if now { done = true }
            f.step { if now { switch p { case .jump: $0.jumpPressed = true; $0.jumpHeld = true; case .attack: $0.attackPressed = true; case .dash: $0.dashPressed = true } } }
            if now { then(f) }
            if !frozen { locked += dt }
            switch p {
            case .jump: if f.hero.velocity.y > max(vy + 2, 4), done { return true }
            case .attack: if f.hero.action.move != .none { return true }
            case .dash: if f.hero.isDashing { return true }
            }
        }
        return false
    }
    static func presses() -> [Result] {
        var out: [Result] = []
        for dt in rates { for p in Press.allCases {
            let late = answered(p, early: 0.05, dt: dt), brink = answered(p, early: 0.12, dt: dt), soon = answered(p, early: 0.3, dt: dt)
            out.append(Result(ok: late && brink && !soon, what: "\(p) at \(Int((1 / dt).rounded())) Hz: 0.05 s early \(late), 0.12 s early \(brink), 0.3 s early \(soon)"))
        } }
        let moved = answered(.attack, early: 0.05, dt: 1 / 60) { $0.hero.teleport(to: Vec3(3, 0.05, 3), yaw: 0) }
        let held = answered(.attack, early: 0.05, dt: 1 / 60) { $0.hero.controlLocked = true; $0.step(); $0.hero.controlLocked = false }
        out.append(Result(ok: !moved && !held, what: "a press is forgotten by a respawn (\(!moved)) and by a scene (\(!held))"))
        return out
    }

    // MARK: Freeze-frame

    /// The look of a struck foe against the instant before, sampled every 60th of a second from the blow on.
    static func shiver(_ kind: GloamKind, dt: Float, calm: Bool = false) -> (looks: [Float], drift: Float, squash: Float, frozen: Float)? {
        let f = Floor(dt: dt, calm: calm), e = f.foe(kind, away: 1.6); e.enter(.stunned); e.stunLength = 60; f.wait(0.2)
        let before = e.health; f.step { $0.attackPressed = true }
        var t: Float = 0; while e.health == before, t < 0.6 { f.step(); t += dt }
        guard e.health < before else { return nil }
        let at = e.position, base = f.looks(e), start = e.squash, state = e.state, clock = e.time
        var looks: [Float] = [], frozen: Float = 0, flat: Float = 0, n = 0
        while f.world.hitStop > 0 {
            f.step(); frozen += dt; n += 1
            let l = f.looks(e); if n % max(1, Int((1 / 60 / dt).rounded())) == 0 { looks.append(gap(l, base)) }
            if let a = l.first, let b = base.first { flat = max(flat, simd_length(b.columns.1) - simd_length(a.columns.1)) }
        }
        let same = e.state == state && e.time == clock && e.squash == start && e.health < before
        return (looks, same ? simd_distance(e.position, at) : .infinity, flat, frozen)
    }
    static func shivers() -> [Result] {
        var out: [Result] = [], tracks: [[Float]] = []
        for dt in rates.dropFirst() {
            guard let s = shiver(.stovegut, dt: dt) else { out.append(Result(ok: false, what: "the blow missed")); continue }
            tracks.append(s.looks)
            out.append(Result(ok: s.drift == 0 && (s.looks.max() ?? 0) > 0.02 && (s.looks.max() ?? 9) < 0.3, what: String(format: "frozen foe at %.0f Hz: drawn up to %.3f m off over %.3f s, its place moved %.3f m", 1 / dt, s.looks.max() ?? 0, s.frozen, s.drift)))
        }
        if tracks.count == 2 {
            let n = min(tracks[0].count, tracks[1].count), d: Float = zip(tracks[0], tracks[1]).map { abs($0 - $1) }.max() ?? 9
            out.append(Result(ok: n > 1 && d < 0.012, what: String(format: "60 and 120 Hz draw it within %.4f m of each other", d)))
        }
        for kind in [GloamKind.gloamb, .thornback, .lidling, .stovegut] { let s = shiver(kind, dt: 1 / 60); out.append(Result(ok: (s?.looks.max() ?? 0) > 0.015 && s?.drift == 0, what: String(format: "%@ shivers %.3f m", "\(kind)", s?.looks.max() ?? 0))) }
        return out
    }

    /// The same for the three keepers of the gates and the Snuffer: fought by the pilot until a blow lands on what lies bare.
    static func giants() -> [Result] {
        func freeze(_ name: String, _ w: World, _ place: () -> Vec3, _ health: () -> Int, _ emit: (inout FrameScene) -> Void) -> Result {
            func looks() -> [simd_float4x4] { var s = FrameScene(); s.camera.target = place(); emit(&s); return s.instances.map(\.transform) }
            let base = looks(), at = place(), left = health(); var top: Float = 0, n = 0
            while w.hitStop > 0 { w.step(dt: 1 / 60, input: InputState()); top = max(top, gap(looks(), base)); n += 1 }
            return Result(ok: n > 1 && !base.isEmpty && top > 0.02 && top < 0.6 && place() == at && health() == left, what: String(format: "%@ is drawn up to %.3f m off in a freeze of %d frames, its place and health stay", name, top, n))
        }
        var out: [Result] = [], g = Progress()
        g.tools = Set(ToolKind.allCases); g.activeTool = .emberToss; g.litLanterns = [0, 1, 2]; g.beatenGuardians = Set(Guardian.allCases); g.maxHealth = 6
        do {
            let w = World(level: LevelData.build(), progress: g), b = FightPilot(w, seed: 3, skill: .expert), boss = w.enemies.boss!
            w.player.teleport(to: Anchor.hearthCenter + Vec3(0, 0.05, 14), yaw: 0)
            b.beatBoss(limit: 200) { $0.act == .exposed && w.hitStop > 0.03 }
            out.append(freeze("the Snuffer", w, { boss.position }, { boss.health }) { boss.emit(into: &$0, world: w) })
        }
        for who in Guardian.allCases {
            var l = LevelData.build(); l.enemies.removeAll { $0.kind != .boss }
            var p = g; p.litLanterns = Set(0...who.rawValue); p.beatenGuardians = Set(Guardian.allCases.prefix(who.rawValue))
            let w = World(level: l, progress: p), b = FightPilot(w, seed: 3, skill: .expert), k = w.enemies.guardians[who.rawValue]
            w.player.teleport(to: k.arena.center == .zero ? k.seat : k.arena.center + Vec3(0, 0.1, 0), yaw: 0); b.prepare(for: who)
            var t = 0; while !(k.isOpen && k.flash > 0.9 && w.hitStop > 0.02), t < 12_000 { t += 1; w.player.health = w.progress.maxHealth; if k.engaged { b.step(b.battle(k)) } else { b.approach(k) } }
            out.append(freeze("the keeper of the \(who)", w, { k.position }, { k.health }) { k.emit(into: &$0, world: w) })
        }
        return out
    }

    // MARK: Running on

    /// Seconds from the press to 95% of running speed, and how long the blow lasted.
    static func recovery(dt: Float, blow n: Int = 0, push: Float) -> (speed: Float, lasted: Float) {
        let f = Floor(dt: dt)
        for k in 0..<n { f.step { $0.attackPressed = true }; var t: Float = 0; while f.hero.action.move != .chain(k), t < 0.5 { f.step(); t += dt }; f.wait(0.12) }
        if n > 0 { f.step { $0.attackPressed = true }; var t: Float = 0; while f.hero.action.move != .chain(n), t < 0.5 { f.step(); t += dt } } else { f.step { $0.attackPressed = true } }
        var t: Float = 0, lasted: Float = 0, fast: Float = .infinity
        while t < 1.2 { f.step(push: push); t += dt; if f.hero.action.move != .none { lasted = t }; if fast == .infinity, f.hero.velocity.flat.length > Tuning.runSpeed * 0.95 { fast = t } }
        return (fast, lasted)
    }
    static func runs() -> [Result] {
        var out: [Result] = [], times: [Float] = []
        for dt in rates {
            let run = recovery(dt: dt, push: 1), stand = recovery(dt: dt, push: 0), nudge = recovery(dt: dt, push: 0.3), last = recovery(dt: dt, blow: 3, push: 1)
            times.append(run.speed)
            out.append(Result(ok: run.speed < 0.36 && stand.lasted > 0.27 && nudge.lasted > 0.27 && last.lasted > 0.33,
                              what: String(format: "at %.0f Hz: full speed %.3f s after the press, the blow lasts %.3f s pushing, %.3f s standing, %.3f s nudging; the wide one %.3f s pushing, full speed %.3f s", 1 / dt, run.speed, run.lasted, stand.lasted, nudge.lasted, last.lasted, last.speed)))
        }
        out.append(Result(ok: (times.max() ?? 9) - (times.min() ?? 0) < 0.04, what: "full speed comes at the same time at every rate"))
        let f = Floor(); f.step { $0.attackPressed = true }; f.wait(0.1, push: 1); f.step(push: 1) { $0.attackPressed = true }
        var moves: [PlayerAction.Move] = []; for _ in 0..<20 { f.step(push: 1); if moves.last != f.hero.action.move { moves.append(f.hero.action.move) } }
        out.append(Result(ok: Array(moves.prefix(2)) == [.chain(0), .chain(1)], what: "a waiting attack goes before running: \(moves)"))
        return out
    }
}

/// `harness pace`: walking, running and sprinting, stopping, and what keeping Dash down leads to, at 30, 60 and 120 frames a second.
enum PaceCheck {
    typealias Result = FeelCheck.Result
    static let north = Vec3(0, 0, -1), brink: Float = -400                 // the plate of the track ends here

    static func run() -> Bool {
        let all = speeds() + ends() + stops() + leaps() + taps() + holds() + glides() + refusals() + releases()
        for r in all { print(r.ok ? "ok  " : "BAD ", r.what) }
        print("pace: \(all.count { $0.ok }) of \(all.count) hold"); return all.allSatisfy(\.ok)
    }

    /// Daka on a wide plate, on foot, facing north.
    final class Yard {
        let world: World, dt: Float
        private(set) var heard: [SoundCue] = [], mountings = 0, time: Float = 0
        init(_ dt: Float, rides: Bool = true, tools: Set<ToolKind> = [], quiet: [NoRide] = [], at p: Vec3 = Vec3(0, 0.02, 0)) {
            var l = LevelData(), m = MeshData()
            for q in [Vec3(-200, 0, 60), Vec3(200, 0, 60), Vec3(200, 0, brink), Vec3(-200, 0, brink)] { m.vertices.append(MeshBuilder.vertex(q, .up, .init(Vec3(0.5, 0.5, 0.5), .stone))) }
            m.indices = [0, 1, 2, 0, 2, 3]; l.addSolid(m); l.rides.quiet = quiet
            l.regions = [RegionInfo(name: "", subtitle: "", min: Vec3(-900, -80, -900), max: Vec3(900, 200, 900), look: EnvironmentLook(), killY: -60, ambientParticle: .soft, ambientColor: .one)]
            l.checkpoints = [CheckpointInfo(index: 0, position: .zero, yaw: 0, region: 0)]
            var g = Progress(); g.maxHealth = 8; g.tools = tools; g.rideLesson = 3; if rides { g.rides = [.bike] }
            world = World(level: l, progress: g, guarding: []); world.cutscenes.enabled = false; self.dt = dt
            hero.teleport(to: p, yaw: 0); world.camera.snap(behind: hero); wait(0.4); heard = []; time = 0
        }
        var hero: Player { world.player }
        var speed: Float { hero.velocity.flat.length }
        func step(_ wish: Vec3 = .zero, _ tune: (inout InputState) -> Void = { _ in }) {
            let on = hero.mount != nil
            var i = InputState(); let y = world.camera.yaw; i.move = Vec2(simd_dot(wish, yawRight(y)), simd_dot(wish, yawForward(y))); tune(&i)
            world.step(dt: dt, input: i); time += dt; if !on, hero.mount != nil { mountings += 1 }
            for e in world.drainEvents() { if case .sound(let c, _) = e { heard.append(c) } }
        }
        func wait(_ s: Float, _ wish: Vec3 = .zero, held: Bool = false) { for _ in 0..<Int((s / dt).rounded()) { step(wish) { $0.dashHeld = held } } }
        func press(_ wish: Vec3 = .zero) { step(wish) { $0.dashPressed = true; $0.dashHeld = true } }
        /// Runs until `done` or the time is up; returns the seconds it took.
        @discardableResult func until(_ limit: Float, _ wish: Vec3 = .zero, held: Bool = false, _ done: () -> Bool) -> Float {
            let from = time; while time - from < limit, !done() { step(wish) { $0.dashHeld = held } }; return done() ? time - from : .infinity
        }
    }
    private static func hz(_ dt: Float) -> String { "\(Int((1 / dt).rounded())) Hz" }
    private static func same(_ v: [Float], within e: Float) -> Bool { (v.max() ?? 0) - (v.min() ?? 0) <= e }

    // MARK: On foot

    static func speeds() -> [Result] {
        var out: [Result] = [], all: [[Float]] = []
        for dt in FeelCheck.rates {
            let y = Yard(dt, rides: false)
            let quick = y.until(2, north) { y.speed > 9.4 }; y.wait(0.3, north); let run = y.speed
            let long = quick + 0.3 + y.until(5, north) { y.speed > Tuning.sprintSpeed - 0.1 }; let from = y.hero.position; y.wait(1, north); let sprint = (y.hero.position - from).flat.length
            let turn = Yard(dt, rides: false); turn.wait(2.5, north); let back = turn.until(2, -north) { turn.hero.velocity.z > 9.3 }
            let stroll = Yard(dt, rides: false); stroll.wait(3, north * 0.42)
            all.append([quick, long, run, sprint, back, stroll.speed])
            out.append(Result(ok: quick < 0.2 && abs(run - 9.5) < 0.05 && long < 2.1 && abs(sprint - 12.5) < 0.1 && stroll.speed < 3.6 && back < 0.6,
                              what: String(format: "%@: running %.1f m/s after %.2f s, sprinting %.1f after %.2f s, about turn from the sprint %.2f s, a light touch walks at %.1f", hz(dt), run, quick, sprint, long, back, stroll.speed)))
        }
        out.append(Result(ok: (0..<6).allSatisfy { k in same(all.map { $0[k] }, within: 0.07) }, what: "the same at every rate"))
        return out
    }
    static func ends() -> [Result] {
        var out: [Result] = []
        for dt in FeelCheck.rates {
            let bend = Yard(dt, rides: false); bend.wait(2.5, north); bend.wait(0.5, Vec3(1, 0, -1).unit); let kept = bend.speed; bend.wait(0.25, Vec3(-1, 0, -1).unit); let sharp = bend.speed
            let hurt = Yard(dt, rides: false); hurt.wait(2.5, north); hurt.hero.takeDamage(1, from: hurt.hero.position + north, world: hurt.world); hurt.wait(1.2, north); let after = hurt.speed
            let foe = Yard(dt, rides: false); foe.wait(2.5, north); let e = foe.world.enemies.place(.gloamb, at: foe.hero.position + Vec3(5, 0, -14), leash: 40); e.enter(.chase)
            var drop: Float = 0, last = foe.speed; for _ in 0..<Int(0.6 / dt) { foe.step(north); drop = max(drop, (last - foe.speed) / dt); last = foe.speed }
            out.append(Result(ok: kept > 12.3 && sharp < 9.7 && after < 9.7 && foe.speed < 9.7 && drop < 12,
                              what: String(format: "%@: a bend of 45 degrees keeps %.1f m/s, a corner leaves %.1f, a hurt %.1f, a foe that sees him %.1f, easing off by at most %.0f m/s²", hz(dt), kept, sharp, after, foe.speed, drop)))
        }
        return out
    }
    static func stops() -> [Result] {
        var out: [Result] = []
        for dt in FeelCheck.rates {
            func way(_ seconds: Float) -> Float { let y = Yard(dt, rides: false); y.wait(seconds, north); let from = y.hero.position; y.wait(0.6); return (y.hero.position - from).flat.length }
            func saved(_ seconds: Float, _ gap: Float) -> Bool {         // lets go `gap` before the brink
                let y = Yard(dt, rides: false, at: Vec3(0, 0.02, brink + 22)); y.wait(seconds, north * 0.001); y.until(4, north) { y.hero.position.z < brink + gap + y.speed * dt * 0.5 }; y.wait(0.6); return y.hero.position.y > -0.1
            }
            let run = way(0.7), sprint = way(2.6), edge = saved(0, 0.62)
            out.append(Result(ok: run < 0.6 && sprint < 1 && edge, what: String(format: "%@: stops %.2f m on from a run and %.2f m from a sprint; letting go 0.62 m before a brink in a sprint he stays up: %@", hz(dt), run, sprint, "\(edge)")))
        }
        return out
    }
    /// How far a jump goes on the flat, by what came before it.
    static func leap(_ dt: Float, _ from: Float, dash: Bool = false, double: Bool = false) -> Float {
        let y = Yard(dt, rides: false); y.wait(from, north)
        if dash { y.step(north) { $0.dashPressed = true }; y.wait(0.1, north) }
        let at = y.hero.position; y.step(north) { $0.jumpPressed = true; $0.jumpHeld = true }
        var second = double
        while !y.hero.grounded { let now = second && y.hero.velocity.y < 0; if now { second = false }; y.step(north) { $0.jumpHeld = true; $0.jumpPressed = now } }
        return (y.hero.position - at).flat.length
    }
    static func leaps() -> [Result] {
        FeelCheck.rates.map { dt in
            let run = leap(dt, 0.7), sprint = leap(dt, 2.6), dash = leap(dt, 0.7, dash: true), two = leap(dt, 2.6, double: true), far = leap(dt, 0.7, dash: true, double: true)
            return Result(ok: sprint <= dash + 0.12 && two <= far + 0.12 && run > 6.2, what: String(format: "%@: jumps of %.2f m from a run, %.2f from a sprint, %.2f out of a dash; with the second jump %.2f from a sprint and %.2f out of a dash", hz(dt), run, sprint, dash, two, far))
        }
    }

    // MARK: Dash kept down

    static func taps() -> [Result] {
        FeelCheck.rates.map { dt in
            let y = Yard(dt), h = Yard(dt); y.wait(0.5, north); h.wait(0.5, north)
            y.step(north) { $0.dashPressed = true }; h.press(north); var gap: Float = 0, first = y.hero.isDashing && h.hero.isDashing
            first = first && y.heard.contains(.dash)
            while h.time < 0.4 + 0.33 { y.step(north); h.step(north) { $0.dashHeld = true }; gap = max(gap, (y.hero.position - h.hero.position).length) }
            y.wait(1, north)
            return Result(ok: first && gap < 1e-4 && y.mountings == 0 && y.hero.mount == nil, what: "\(hz(dt)): a tap dashes on the press, goes the same way as a hold (\(gap) m apart) and never calls the ride")
        }
    }
    static func holds() -> [Result] {
        var out: [Result] = [], times: [Float] = []
        for dt in FeelCheck.rates { for moving in [true, false] {
            let y = Yard(dt), wish = moving ? north : .zero; y.wait(0.6, wish); let from = y.time; y.press(wish); y.until(2, wish, held: true) { y.hero.mount != nil }; let at = y.time - from, pace = y.speed; times.append(at)
            y.wait(2, wish, held: true); let once = y.mountings == 1, on = y.hero.mount != nil
            y.wait(0.3, wish); let kept = y.hero.mount != nil                       // letting go does not throw him off
            y.press(wish); let boost = y.hero.mount.map { $0.boosting > 0 } ?? false; y.wait(1, wish, held: true)
            y.step { $0.ridePressed = true; $0.dashHeld = true }; y.until(1, held: true) { y.hero.mount == nil }; y.wait(1.5, held: true)
            out.append(Result(ok: at > 0.33 && at < 0.42 && once && on && kept && boost && y.hero.mount == nil && y.mountings == 1 && !y.heard.contains(.denied),
                              what: String(format: "%@, %@: on the ride %.2f s after the press at %.1f m/s, once; it stays when he lets go, the next press boosts, the Ride button leaves it for good", hz(dt), moving ? "running" : "standing", at, pace)))
        } }
        out.append(Result(ok: same(times, within: 0.04), what: "the same moment at every rate"))
        return out
    }
    static func glides() -> [Result] {
        var out: [Result] = []
        for dt in FeelCheck.rates {
            func fall(_ tools: Set<ToolKind>, held: Bool, button: Bool = false) -> (time: Float, slow: Float, rode: Bool, y: Yard) {
                let y = Yard(dt, tools: tools, at: Vec3(0, 0.02, 0)); y.hero.teleport(to: Vec3(0, 14, 0), yaw: 0); y.world.progress.activeTool = button ? .gustBellows : tools.contains(.emberToss) ? .emberToss : nil
                let from = y.time; var slow: Float = 0
                y.step(north) { $0.dashPressed = held; $0.dashHeld = held; $0.toolHeld = button }
                while !y.hero.grounded, y.hero.mount == nil, y.time - from < 9 { y.step(north) { $0.dashHeld = held; $0.toolHeld = button }; if y.hero.velocity.y > -2.4, y.hero.velocity.y < -1 { slow += dt } }
                let t = y.time - from; y.wait(0.2, north, held: held); return (t, slow, y.hero.mount != nil, y)
            }
            let with = fall([.gustBellows, .emberToss], held: true), without = fall([.emberToss], held: true), plain = fall([.gustBellows, .emberToss], held: false), tool = fall([.gustBellows, .emberToss], held: false, button: true)
            out.append(Result(ok: with.slow > 1.4 && with.slow < 1.9 && without.slow < 0.5 && with.rode && without.rode && !plain.rode && !with.y.heard.contains(.denied) && tool.time > plain.time + 0.8 && with.y.world.progress.activeTool == .emberToss,
                              what: String(format: "%@: 14 m down in %.2f s with the bellows and Dash kept down (%.2f s of glide), %.2f s without them, %.2f s let go, %.2f s with the tool button; still holding he lands on the ride: %@", hz(dt), with.time, with.slow, without.time, plain.time, tool.time, "\(with.rode)")))
        }
        return out
    }
    static func refusals() -> [Result] {
        var out: [Result] = []
        for dt in FeelCheck.rates {
            let none = Yard(dt, rides: false); none.wait(0.3, north); none.press(north); let fast = none.until(3, north, held: true) { !none.hero.isDashing && none.speed > 12.4 }
            out.append(Result(ok: fast < 1.1 && !none.heard.contains(.denied) && none.hero.mount == nil, what: String(format: "%@: without a ride the hold becomes a sprint %.2f s after the press, without a sound of refusal", hz(dt), fast)))

            let fight = Yard(dt), e = fight.world.enemies.place(.gloamb, at: fight.hero.position + north * 5, leash: 40); e.enter(.chase); fight.press(-north); let dodged = fight.hero.isDashing
            fight.wait(0.6, -north, held: true); e.markDefeated(); fight.wait(1.5, -north, held: true)
            out.append(Result(ok: dodged && fight.mountings == 0, what: "\(hz(dt)): with a foe about, the dash is a dash and the same hold never calls the ride, not even when the foe is gone"))
            let calm = Yard(dt); _ = calm.world.enemies.place(.gloamb, at: calm.hero.position + north * 5, leash: 3); calm.press(-north * 0.3); calm.wait(0.4, held: true)
            out.append(Result(ok: calm.mountings == 0 || !calm.world.enemies.isClose(to: calm.hero.position), what: "\(hz(dt)): nor beside one that has not seen him"))

            let zone = NoRide(center: Vec3(0, 0, -30), radius: 10), edge = Yard(dt, quiet: [zone]); edge.wait(0.2, north); edge.press(north); edge.wait(6, north, held: true)
            let out1 = edge.mountings, inside = Yard(dt, quiet: [NoRide(center: .zero, radius: 14)]); inside.press(north); inside.wait(1, north, held: true); let quietly = inside.hero.mount == nil && !inside.heard.contains(.denied); inside.wait(1.5, north, held: true)
            out.append(Result(ok: out1 == 1 && quietly && inside.mountings == 1, what: "\(hz(dt)): riding into a quiet place he gets off once and runs through (\(out1) mounting); starting inside he runs out and then rides (\(inside.mountings))"))

            let ledge = Yard(dt, at: Vec3(0, 0.02, brink + 7)); ledge.press(north); ledge.wait(0.5, held: true)
            out.append(Result(ok: ledge.mountings == 0 && ledge.hero.position.y > -0.1, what: "\(hz(dt)): nobody is put on a ride at a brink (\(String(format: "%.1f", ledge.hero.position.z - brink)) m from it)"))

            let scene = Yard(dt); scene.press(); scene.wait(0.1, held: true); scene.hero.controlLocked = true; scene.wait(0.5, held: true); scene.hero.controlLocked = false; scene.wait(1, held: true); let still = scene.mountings == 0
            scene.press(); scene.wait(0.6, held: true)
            out.append(Result(ok: still && scene.mountings == 1, what: "\(hz(dt)): a hold that a scene cut short counts for nothing, the next press does"))
        }
        return out
    }
    /// Lets go after every possible number of frames.
    static func releases() -> [Result] {
        FeelCheck.rates.map { dt in
            var bad: [Int] = []
            for n in 0...Int(0.7 / dt) {
                let y = Yard(dt); y.wait(0.3, north); y.press(north); for _ in 0..<n { y.step(north) { $0.dashHeld = true } }; y.wait(1, north)
                if abs(Float(n) * dt - DashHold.time) < 1 / 59 { continue }               // a coarse frame may land on either side
                let full = Float(n) * dt >= DashHold.time - 1e-3
                if y.mountings != (full ? 1 : 0) || (y.hero.mount != nil) != full || y.heard.contains(.denied) { bad.append(n) }
            }
            return Result(ok: bad.isEmpty, what: "\(hz(dt)): let go after each of \(Int(0.7 / dt) + 1) frames: on the ride or on foot, once and for good\(bad.isEmpty ? "" : ", but not after \(bad)")")
        }
    }
}
