import Foundation
import simd

/// What the screen needs to know about riding.
struct RideStatus: Equatable {
    var kind: RideKind, riding: Bool, usable: Bool      // usable = the Ride button does something here
    var boost: Float, charge: Float                     // 0...1
}
/// Drives the continuous ride voices.
struct RideSound { var kind: RideKind; var speed: Float; var boost: Bool; var grounded: Bool; var sliding: Bool; var surface: RideSurface }

/// Ownership, stands, calling and leaving a ride, the way back after a fall, stunt goals and time trials.
final class RideSystem {
    let index: RideIndex
    private(set) var trial: (index: Int, gate: Int, clock: Float)?
    private var last = Vec3.zero, lost: Float = 0, clock: Float = 0, pulse: [Int: Float] = [:]
    private var region = -1, leaveAsked = false
    /// Quiet for a moment after a ride was put away by itself, so nobody hops on and off at a border.
    private var pause: Float = 0
    /// Set by tests and by the tale to keep everybody on foot.
    var closed = false

    init(level: LevelData) { index = RideIndex(level.rides) }

    /// The ride that belongs to where Daka stands, if he owns it.
    func kind(_ world: World) -> RideKind? {
        guard let k = RideKind(rawValue: world.region >= 0 ? world.region : world.regionIndex(at: world.player.position)), world.progress.rides.contains(k) else { return nil }
        return k
    }
    /// No riding here: a zone of the level, the arena of a guardian that is awake, or a boss fight.
    func isQuiet(_ p: Vec3, _ world: World) -> Bool {
        if closed || world.enemies.bossStatus != nil || index.quiet(at: p, freed: world.progress.beatenGuardians) != nil { return true }
        for g in Guardian.allCases where world.guardianAwake(g) { if (p - Anchor.gate(g.rawValue)).flat.length < 17 { return true } }
        return false
    }
    func canCall(_ world: World) -> Bool {
        let p = world.player
        guard p.mount == nil, kind(world) != nil, pause == 0, world.phase == .playing, !p.controlLocked, !world.cutscenes.isPlaying, p.grounded, p.isFree, p.stoodOn == nil, p.footing.y > 0.8,
              !isQuiet(p.position, world) else { return false }
        // Room for a head, and for the ride in front of him.
        let c = world.collision, from = p.position + Vec3(0, 0.9, 0)
        return c.raycast(origin: from, direction: .up, maxDistance: 1.4) == nil
    }
    /// What keeping Dash down leads to right now.
    func offer(_ world: World) -> DashOffer? {
        let p = world.player
        guard p.mount == nil, world.phase == .playing else { return nil }
        if !p.grounded, !p.isDashing { return world.progress.tools.contains(.gustBellows) ? .glide : nil }
        if !p.hold.spent, let k = kind(world), !world.isBeset, p.isDashing || canCall(world), !isQuiet(p.position, world) { return .ride(k) }
        return .sprint
    }
    /// Floor and air in front of him, for getting on in the middle of a run: nobody is put on a ride at a brink or against a wall.
    private func hasRoom(_ p: Player, _ world: World) -> Bool {
        let d = p.velocity.flat.length > 2 ? p.velocity.flat.unit : yawForward(p.yaw), c = world.collision, from = p.position + Vec3(0, 0.8, 0)
        return c.raycast(origin: from, direction: d, maxDistance: 1.6) == nil && [1.5, 3, 4.5].allSatisfy { c.raycast(origin: p.position + d * $0 + Vec3(0, 1.4, 0), direction: Vec3(0, -1, 0), maxDistance: 3.4) != nil }
    }
    func status(_ world: World) -> RideStatus? {
        if let m = world.player.mount { return RideStatus(kind: m.kind, riding: true, usable: true, boost: (m.ready * 20).rounded() / 20, charge: (m.chargeLevel * 20).rounded() / 20) }
        return kind(world).map { RideStatus(kind: $0, riding: false, usable: canCall(world), boost: 1, charge: 0) }
    }
    func sound(_ world: World) -> RideSound? {
        world.player.mount.map { RideSound(kind: $0.kind, speed: world.player.velocity.length, boost: $0.boosting > 0, grounded: world.player.grounded, sliding: $0.drift > 0.05, surface: $0.surface) }
    }

    // MARK: Step

    /// Before the hero moves. `onStage` = a scene has the picture.
    func update(world: World, input: inout InputState, onStage: Bool, dt: Float) {
        clock += dt; pause = max(0, pause - dt)
        for (k, v) in pulse { pulse[k] = v > dt ? v - dt : nil }
        let p = world.player
        p.keepDash(input, on: !onStage && world.phase == .playing, dt)
        receive(world)
        if let m = p.mount {
            p.spendHold()                                                           // Dash is the boost now; a hold that got him here is used up
            let here = RideKind(rawValue: world.regionIndex(at: p.position))
            if onStage || p.controlLocked || p.isDead || world.phase == .victory { p.dismount(world) }
            else if let here, here != m.kind {                                      // another world: its own ride, or feet
                if world.progress.rides.contains(here) { p.swap(to: here, world) } else { p.dismount(world) }
            } else if p.grounded, m.rail == nil, m.age > 0.3, isQuiet(p.position, world) { p.dismount(world); pause = 0.5 }
            else if p.grounded, p.stoodOn != nil { p.dismount(world); pause = 0.3 }
            else if input.ridePressed || input.interactPressed { leaveAsked = true }
            if p.mount != nil, leaveAsked, p.grounded, m.rail == nil { p.dismount(world) }
            if p.mount == nil { leaveAsked = false }
            // Tools rest while the hands are full.
            if p.mount != nil { input.interactPressed = false; input.cycleTool = 0 }
        } else {
            leaveAsked = false
            if input.ridePressed { if canCall(world), let k = kind(world) { p.mountUp(k, world) } else if kind(world) != nil { world.play(.denied) } }
            else if p.hold.isFull, !p.hold.spent {                                     // refused without a word: then he runs
                if world.isBeset { p.spendHold() } else if canCall(world), hasRoom(p, world), let k = kind(world) { p.mountUp(k, world); p.spendHold() }
            }
        }
        input.ridePressed = false
        goals(world, dt); race(world, dt)
        last = p.position
        if p.mount != nil, world.progress.rideLesson == 0, p.velocity.flat.length > 9 { world.progress.rideLesson = 1 }
    }

    /// The way of getting a ride: walk up to the stand marked as gift.
    private func receive(_ world: World) {
        let p = world.player.position
        for s in index.map.stands where s.gift && !world.progress.rides.contains(s.kind) && (s.position - p).flat.length < RideRules.giftReach && abs(s.position.y - p.y) < 2 {
            world.progress.rides.insert(s.kind)
            world.events.append(.banner(title: "You got the \(s.kind.title)", subtitle: "It comes when you call it"))
            world.play(.toolGet, at: p); world.play(.rideBell, at: s.position)
            world.particles.emit(.chestOpen, at: s.position + Vec3(0, 0.6, 0)); world.particles.emit(.checkpoint, at: s.position, scale: 0.8)
            world.camera.focus(on: s.position + Vec3(0, 0.6, 0), seconds: 1.4)
        }
    }

    // MARK: Goals and trials

    private func pay(_ n: Int, _ world: World, at p: Vec3) {
        world.progress.glimmers += n; world.play(.bigGlimmer, at: p); world.particles.emit(.glimmerPop, at: p, scale: 2.5)
    }
    private func done(_ g: StuntGoal, _ world: World) {
        pulse[g.id] = 0.8; world.play(.rideTrick, at: g.position); world.particles.emit(.spinRing, at: g.position, scale: 1.4, tint: Vec3(1.8, 1.4, 0.6))
        if world.progress.collected.insert(g.id).inserted { pay(g.reward, world, at: g.position) }
    }
    private func goals(_ world: World, _ dt: Float) {
        guard world.player.mount != nil else { return }
        let a = last + Vec3(0, 0.8, 0), b = world.player.position + Vec3(0, 0.8, 0)
        for g in index.map.goals where pulse[g.id] == nil {
            guard case .ring(let yaw, let radius) = g.kind, simd_distance_squared(b, g.position) < 100 else { continue }
            let n = yawForward(yaw), u = simd_dot(a - g.position, n), v = simd_dot(b - g.position, n)
            guard u * v <= 0, u != v else { continue }
            if (lerp(a, b, u / (u - v)) - g.position).length < radius { done(g, world) }
        }
    }
    /// Told by the ride when it touches down.
    func landed(_ p: Player, _ world: World, after air: Float) {
        guard air > 0.45 else { return }
        for g in index.map.goals where pulse[g.id] == nil { if case .land(let r) = g.kind, (p.position - g.position).flat.length < r, abs(p.position.y - g.position.y) < 1.5 { done(g, world) } }
    }

    private func race(_ world: World, _ dt: Float) {
        let p = world.player.position
        func through(_ t: RideTrial, _ i: Int) -> Bool {
            let g = t.gates[i], to = i + 1 < t.gates.count ? t.gates[i + 1] - g : g - t.gates[i - 1], d = to.flat.unit, a = simd_dot(last - g, d), b = simd_dot(p - g, d)
            return a < 0 && b >= 0 && b - a < 3 && abs(simd_dot(p - g, simd_cross(d, .up))) < t.width * 0.5 + 0.6 && abs(p.y - g.y) < 4
        }
        if var run = trial {
            let t = index.map.trials[run.index]
            run.clock += dt; lost = world.player.mount == nil ? lost + dt : 0
            if through(t, run.gate) {
                run.gate += 1; world.play(.checkpoint, at: p)
                if run.gate == t.gates.count {
                    trial = nil
                    let best = world.progress.trials[t.id], record = best == nil || run.clock < best!
                    if record { world.progress.trials[t.id] = run.clock }
                    if run.clock <= t.par, world.progress.collected.insert(t.id).inserted { pay(t.reward, world, at: p) }
                    world.play(run.clock <= t.par ? .victory : .questDone, at: p)
                    world.events.append(.banner(title: "\(t.name): \(Self.time(run.clock))", subtitle: run.clock > t.par ? "Beat \(Self.time(t.par)) for \(t.reward) glimmers" : record ? "Your best time" : "Best \(Self.time(best ?? run.clock))"))
                    return
                }
            }
            trial = lost > 4 || run.clock > t.par * 3 + 10 || (p - t.gates[run.gate]).flat.length > 140 || through(t, 0) && run.gate > 1 ? nil : run
        } else if world.player.mount != nil {
            for (i, t) in index.map.trials.enumerated() where t.gates.count > 1 && (p - t.gates[0]).flat.length < 12 && through(t, 0) {
                trial = (i, 1, 0); lost = 0; world.play(.rideBell, at: p); world.particles.emit(.checkpoint, at: t.gates[0], scale: 0.6)
            }
        }
    }
    static func time(_ s: Float) -> String { String(format: "%d:%04.1f", Int(s) / 60, s.truncatingRemainder(dividingBy: 60)) }
    /// One line for the guide card while a trial runs.
    func trialLine(_ world: World) -> (title: String, detail: String)? {
        guard let t = trial else { return nil }
        let r = index.map.trials[t.index]
        return (r.name, "\(Self.time(t.clock))   gate \(t.gate) of \(r.gates.count - 1)   goal \(Self.time(r.par))")
    }

    // MARK: Picture

    func emit(into scene: inout FrameScene, world: World) {
        let eye = scene.camera.position, m = index.map
        for (i, s) in m.stands.enumerated() where simd_distance_squared(s.position, eye) < 70 * 70 {
            if s.gift && world.progress.rides.contains(s.kind) || !s.gift && world.player.mount?.kind == s.kind { continue }
            RideLook.emit(s.kind, .trs(s.position + Vec3(0, s.kind == .hoverboard ? 0.05 * sin(clock * 1.7) : 0, 0), yaw: s.yaw), key: 8_100_000 + UInt64(i) * 100, into: &scene, glow: s.gift ? 0.25 + 0.15 * sin(clock * 3) : 0)
        }
        for g in m.goals where simd_distance_squared(g.position, eye) < 90 * 90 {
            let old = world.progress.collected.contains(g.id), beat = pulse[g.id].map { smoothstep01($0 / 0.8) } ?? 0
            switch g.kind {
            case .ring(let yaw, let r):
                scene.instances.append(RenderInstance(mesh: .stuntRing, transform: .trs(g.position, yaw: yaw, scale: Vec3(repeating: r * (1 + 0.25 * beat))), key: 8_200_000 + UInt64(g.id), tint: old ? Vec4(0.6, 0.62, 0.66, 1) : Vec4(1, 1, 1, 1), glow: (old ? 0.05 : 0.3) + beat * 2))
            case .land(let r):
                let c: Vec3 = old ? Vec3(0.5, 0.6, 0.7) : Vec3(2.2, 1.5, 0.5), n = 14
                for k in 0..<n { let a = Float(k) / Float(n) * 2 * .pi + clock * 0.3; scene.sprite(.soft, at: g.position + Vec3(sin(a) * r, 0.12, cos(a) * r), size: 0.13 + beat * 0.2, color: c, alpha: 0.75) }
            }
        }
        for (i, t) in m.trials.enumerated() {
            let gate = trial?.index == i ? trial!.gate : 0
            for (k, g) in t.gates.enumerated() where k >= gate && k < gate + 3 && (trial?.index == i || k == 0 && trial == nil) && simd_distance_squared(g, eye) < 110 * 110 {
                let to = k + 1 < t.gates.count ? t.gates[k + 1] - g : g - t.gates[k - 1], r = simd_cross(to.flat.unit, .up), next = k == gate
                for s in [Float(-1), 1] {
                    scene.instances.append(RenderInstance(mesh: .trialPost, transform: .trs(g + r * s * t.width * 0.5, yaw: yawOf(to)), key: 8_300_000 + UInt64(t.id * 40 + k * 2) + (s > 0 ? 1 : 0), glow: next ? 0.5 + 0.3 * sin(clock * 6) : 0))
                }
                if next { scene.sprite(.star, at: g + Vec3(0, 2.6 + 0.1 * sin(clock * 3), 0), size: 0.42, color: Vec3(3, 2, 0.7), angle: clock) }
            }
        }
    }
}

extension Progress {
    /// Whoever is past a world has its ride, also in saves from before there were any.
    mutating func honourOldRides(before region: Int) { for k in RideKind.allCases where k.rawValue < region { rides.insert(k) } }
    /// And whoever starts from a lamp post beyond the place where a ride is given need not walk back for it.
    mutating func honourOldRides(at cp: CheckpointInfo, _ l: LevelData) {
        func step(_ p: Vec3, _ r: Float) -> Int? { l.path.indices.filter { simd_distance(l.path[$0].position, p) < r }.min { simd_distance(l.path[$0].position, p) < simd_distance(l.path[$1].position, p) } }
        guard let here = step(cp.position, 12) else { return }
        for s in l.rides.stands where s.gift { if let there = step(s.position, 8), there < here { rides.insert(s.kind) } }
    }
}
