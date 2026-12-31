import Foundation
import simd

/// Walks LevelData.path with real physics and inputs to prove the critical route can be finished.
/// On `.drive` nodes it calls the ride as soon as it owns one, unless `onFoot`.
/// Regular enemies are removed so failures always mean geometry, objects or movement; the gate guardians stay and are fought for real.
struct RouteBot {
    struct Failure { var node: Int; var from: Vec3; var to: Vec3; var at: Vec3; var move: String; var reason: String }

    static func run(verbose: Bool = false, dt: Float = 1 / 60, startNode: Int = 0, onFoot: Bool = false, watch: (World) -> Void = { _ in }) -> (failures: [Failure], seconds: Float, world: World) {
        var level = LevelData.build()
        level.enemies.removeAll { $0.kind != .boss }          // the fight has its own test; here it counts as won
        var progress = Progress(); progress.collected = Set(level.enemies.map(\.id))
        if startNode > 0 { progress.honourOldRides(before: 4) }
        let world = World(level: level, progress: progress); world.rides.closed = onFoot
        var failures: [Failure] = []
        let pilot = FightPilot(world, seed: 1, skill: .expert)
        if startNode > 0 { world.player.teleport(to: level.path[startNode - 1].position, yaw: 0); world.camera.snap(behind: world.player); world.progress.tools = Set(ToolKind.allCases) }

        for i in max(startNode, 0)..<level.path.count {
            let node = level.path[i], from = world.player.position
            var t: Float = 0, jumps = 0, dashed = false, falls = 0, done = false, airTime: Float = 0
            let started = world.time
            while t < 25 {
                var input = InputState()
                let p = world.player.position, to = node.position - p, flat = to.flat.length
                let grounded = world.player.grounded
                airTime = grounded ? 0 : airTime + dt
                var steer = true, close: Float = 0.7
                switch node.move {
                case .waitFor(let id):
                    if let q = world.objects.platformPosition(id: id), (q - node.position).length < 1.2 { done = true }
                    // Wait on the dock: walk toward the boarding point only while there is floor ahead.
                    steer = grounded && flat > 0.3 && world.collision.raycast(origin: p + to.flat.unit * 0.8 + Vec3(0, 0.5, 0), direction: Vec3(0, -1, 0), maxDistance: 1.2) != nil
                case .ride(let id):
                    if let q = world.objects.platformPosition(id: id) {
                        let onIt = grounded && (p - q).flat.length < 1.9 && abs(p.y - q.y) < 0.5
                        if onIt && (q - node.position).flat.length < 0.8 && abs(q.y - node.position.y) < 0.6 { done = true }
                        steer = false
                        let d = (q - p).flat
                        if d.length > 0.35 { apply(d.unit * min(1, d.length), world, &input) }
                        if !onIt && grounded && (q.y - p.y > 0.3 || d.length > 2.2) { input.jumpPressed = true; input.jumpHeld = true }
                        if !grounded { input.jumpHeld = true }
                    }
                case .drive:
                    if world.player.mount != nil {
                        // A rider looks ahead: past this point to the next one while the road goes on.
                        close = 2.6; steer = false
                        let next = i + 1 < level.path.count && { if case .drive = level.path[i + 1].move { true } else { false } }() ? level.path[i + 1].position : node.position + to.flat.unit * 2
                        let aim = lerp(node.position, next, clamp(1 - flat / 9, 0, 0.6)) - p
                        apply(aim.flat.unit, world, &input)
                    } else if world.rides.canCall(world), t > 0.1 { input.ridePressed = true }
                default: if world.player.mount != nil { steer = false; if grounded { input.ridePressed = true } }
                }
                if steer {
                    if flat > 0.12 {
                        // In the air, brake against leftover speed so small landings are not overshot.
                        let want = to.flat - (grounded ? .zero : world.player.velocity.flat * 0.16)
                        apply(want.unit * min(1, max(want.length / 0.8, grounded ? 0.35 : 0)), world, &input)
                    }
                    let wants: Int = switch node.move { case .jump: 1; case .doubleJump, .dashJump: 2; default: 0 }
                    if wants > 0 && flat > 0.5 {
                        input.jumpHeld = true
                        if grounded && jumps == 0 && shouldTakeOff(world, to: to, flat: flat, t: t) { input.jumpPressed = true; jumps = 1 }
                        else if !grounded && jumps == 1 && wants == 2 && world.player.velocity.y < 1 { input.jumpPressed = true; jumps = 2 }
                        else if grounded && jumps > 0 && airTime == 0 && t > 0.3 && world.player.velocity.y <= 0 { jumps = 0; dashed = false }
                        if case .dashJump = node.move, jumps == 2, !dashed, world.player.velocity.y < 1 { input.dashPressed = true; dashed = true }
                    }
                }
                useThings(world, &input)
                if world.phase == .fallen { falls += 1; if falls == 1 { failures.append(.init(node: i, from: from, to: node.position, at: p, move: "\(node.move)", reason: "fell")) }; while world.phase == .fallen { world.step(dt: dt, input: InputState()) }; break }
                world.step(dt: dt, input: input); watch(world); _ = world.drainEvents(); t += dt
                if let g = world.enemies.guardian {                                 // a keeper wakes: free it, then carry on from here
                    let t0 = world.time, back = world.player.position; pilot.prepare(for: g.who)
                    while !g.isFreed, world.time - t0 < 600 {
                        if g.engaged { pilot.step(pilot.battle(g)) } else if world.phase == .playing { world.player.teleport(to: back, yaw: 0); pilot.step(InputState()) } else { pilot.step(InputState()) }
                    }
                    while g.engaged, world.time - t0 < 610 { pilot.step(InputState()) }
                    if verbose || !g.isFreed { print(String(format: "     guardian %@: %.0f s, %d hits taken, %d defeats, %@", "\(g.who)" as NSString, world.time - t0, pilot.hurts.count, pilot.deaths.count, g.isFreed ? "freed" : "NOT FREED")) }
                    t = 0
                }
                if world.phase == .victory { return (failures, world.time, world) }
                let q = world.player.position
                if simd_length((q - node.position).flat) < close && abs(q.y - node.position.y) < 0.9 && world.player.grounded && !pending(world, node.position) {
                    if case .ride = node.move {} else if case .waitFor = node.move {} else { done = true }
                }
                if done { break }
            }
            if !done {
                if falls == 0 { failures.append(.init(node: i, from: from, to: node.position, at: world.player.position, move: "\(node.move)", reason: pending(world, node.position) ? "object not solved" : "timeout")) }
                world.player.teleport(to: node.position + Vec3(0, 0.1, 0), yaw: world.player.yaw); world.camera.snap(behind: world.player)
                for _ in 0..<20 { world.step(dt: dt, input: InputState()) }
            }
            if verbose { print(String(format: "%4d %-28@ %.1fs %@", i, "\(node.move)" as NSString, world.time - started, done ? "ok" : "FAIL")) }
        }
        // After the arena: walk to the Skyhearth lantern and light it.
        if let l = level.objects.first(where: { if case .greatLantern(3) = $0.kind { true } else { false } }) {
            for _ in 0..<900 where world.phase != .victory && (l.position - world.player.position).flat.length > 2.2 {
                var inp = InputState(); apply((l.position - world.player.position).flat.unit, world, &inp); world.step(dt: dt, input: inp)
            }
        }
        for _ in 0..<600 where world.phase != .victory { var inp = InputState(); useThings(world, &inp); world.step(dt: dt, input: inp) }
        return (failures, world.time, world)
    }

    private static func apply(_ dir: Vec3, _ world: World, _ input: inout InputState) {
        let y = world.camera.yaw
        input.move = Vec2(simd_dot(dir, yawRight(y)), simd_dot(dir, yawForward(y)))
    }
    /// Jump at the lip of a gap, against a wall, or straight away when the hop is short.
    private static func shouldTakeOff(_ w: World, to: Vec3, flat: Float, t: Float) -> Bool {
        let p = w.player.position, d = to.flat.unit
        let ahead = w.collision.raycast(origin: p + d * 0.55 + Vec3(0, 0.5, 0), direction: Vec3(0, -1, 0), maxDistance: 1.4)
        let wall = w.collision.raycast(origin: p + Vec3(0, 0.4, 0), direction: d, maxDistance: 1.0)
        return ahead == nil || wall != nil || flat < 3 || t > 1.5
    }
    /// Is there something at this node the player must operate before moving on?
    private static func pending(_ w: World, _ p: Vec3) -> Bool { nearest(w, p) != nil }
    private static func nearest(_ w: World, _ p: Vec3) -> ObjectSpawn? {
        w.level.objects.first { o in
            guard (o.position - p).flat.length < (reach(o)), abs(o.position.y - p.y) < 4 else { return false }
            switch o.kind {
            case .greatLantern(let n): return !w.progress.litLanterns.contains(n)
            case .chest(let k): return !w.progress.tools.contains(k)
            case .crackedRock: return w.progress.tools.contains(.burstSeed) && !w.progress.collected.contains(o.id)
            case .pinwheel: return w.progress.tools.contains(.gustBellows) && !w.progress.collected.contains(o.id)
            case .brazier: return !w.progress.collected.contains(o.id)
            default: return false
            }
        }
    }
    private static func reach(_ o: ObjectSpawn) -> Float { switch o.kind { case .greatLantern: 3.2; case .chest: 2.2; case .crackedRock: 4; default: 3 } }
    private static func useThings(_ w: World, _ input: inout InputState) {
        guard w.player.grounded, let o = nearest(w, w.player.position) else { return }
        let tick = fmodf(w.time, 0.7) < 1 / 60 + 0.001
        func use(_ k: ToolKind, hold: Bool) {
            w.progress.activeTool = k; w.player.yaw = yawOf(o.position - w.player.position); input.move = .zero
            input.toolHeld = hold; input.toolPressed = tick
        }
        switch o.kind {
        case .greatLantern, .chest: input.interactPressed = tick
        case .crackedRock: use(.burstSeed, hold: false)
        case .pinwheel: use(.gustBellows, hold: true)
        case .brazier: if w.progress.tools.contains(.emberToss) { use(.emberToss, hold: false) }
        default: break
        }
    }
}
