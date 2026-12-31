import Foundation
import simd

/// Ines's courier drone: flies ahead roof by roof, and looks back until somebody has caught up.
struct CourierDrone {
    private(set) var position: Vec3, yaw: Float = 0, next = 0, tilt: Float = 0
    static let speed: Float = 6.4, leash: Float = 6.5
    init(at p: Vec3) { position = p }
    mutating func rest(at p: Vec3, facing y: Float) { position = p; yaw = y; tilt = 0 }

    /// True on the frame it reaches the end of `path`.
    mutating func fly(_ path: [Vec3], ahead hero: Vec3, dt: Float) -> Bool {
        guard next < path.count else { return false }
        let to = path[next] - position, d = to.length
        if d < 0.15 {
            tilt = damp(tilt, 0, 6, dt); yaw = dampAngle(yaw, yawOf(hero - position), 5, dt)                  // well? Coming?
            if (hero - position).flat.length < Self.leash, abs(hero.y - position.y) < 5 { next += 1 }
            return next == path.count
        }
        position += to / d * min(Self.speed * dt * smoothstep01(d / 1.4 + 0.25), d)
        tilt = damp(tilt, 0.28, 5, dt); if to.flat.length > 0.05 { yaw = dampAngle(yaw, yawOf(to), 7, dt) }
        return false
    }
}

/// The errands: things that are lit, thrown, followed, filled, untied and wound. Where they are is in QuestPlaces.
extension QuestSystem {
    static func verb(_ q: QuestID) -> String {
        switch q {
        case .spectacles: "Rummage"
        case .round, .rooms: "Light"
        case .trail, .daylight: "Look"
        case .power: "Throw"
        case .star: "Switch off"
        case .knots: "Untie"
        case .clock: "Wind"
        default: "Look"
        }
    }

    /// Somebody whose errand Daka is on does not wander off.
    func expects(_ who: ObjectSpawn, _ world: World) -> Bool {
        guard case .villager(let name, _) = who.kind else { return false }
        return QuestID.allCases.contains { $0.info.giver == name && running($0, world) }
    }

    /// Interact was pressed at place `i` of an errand.
    func attend(_ q: QuestID, _ i: Int, _ world: World) {
        guard let at = things[q]?[i], running(q, world), !marked(q, i, world) else { return }
        func nib(_ s: String, _ m: SpeakerMood = .calm) { world.say(Dialogue("Nib", s, m)) }
        if q == .power {
            guard tripped[i] <= 0 else { return }
            tripped[i] = Self.tripTime; world.play(.pinwheel, at: at); world.particles.emit(.hitSpark, at: at + Vec3(0, 1.1, 0))
            if tripped.allSatisfy({ $0 > 0 }) {
                for k in 0..<3 { mark(.power, k, world) }
                world.play(.lantern, at: at); world.shake(0.2); world.camera.focus(on: at + Vec3(0, 2, 0), seconds: 1.4); tally(.power, world)
            } else { world.events.append(.banner(title: "\(tripped.count { $0 > 0 }) of 3", subtitle: "The first one will trip soon")) }
            return
        }
        mark(q, i, world)
        let n = found(q, world.progress), all = n >= q.info.steps
        switch q {
        case .spectacles:
            world.play(.footstep, at: at); world.particles.emit(.footGrass, at: at + Vec3(0, 0.5, 0), scale: 2)
            nib(["A sock. One. It has seen things.", "A very surprised snail. We are sorry. Carry on.", "A teaspoon, a button, and a list that says: find spectacles."][min(n, 3) - 1], .cheeky)
        case .round:
            world.play(.ember, at: at); world.particles.emit(.checkpoint, at: at + Vec3(0, 1.4, 0))
            nib(["One. Hello, lamp.", "Two. That is Tamsin's step you can see now. She painted it so that nobody would trip. In the dark.", "Three. Somebody behind that shutter just said: oh, good.", "Four. You have done this before. It shows. You did not look at your hands.", "Five. There. That is a street again."][min(n, 5) - 1])
        case .trail:
            world.play(.page, at: at); world.particles.emit(.footGrass, at: at)
            nib(["A glove. One. It bit the glove, look. It did not care for the glove.", "Twine. All the way unrolled. That must have been a wonderful minute.", "A thimble. So the shears cannot be far. It only drops things when it has seen something shinier."][i], .cheeky)
        case .daylight:
            world.play(.page, at: at); world.particles.emit(.glimmerPop, at: at + Vec3(0, 0.2, 0), scale: 0.5)
            nib(["Empty. Genuine Daylight, it says. It smells of lamp oil.", "Another. That is a very good G. Somebody used to be proud of that G.", "And this one is still warm. There is a stall down there, by the bellows chest."][min(n, 3) - 1], n == 3 ? .calm : .worried)
        case .star:
            world.play(.uiTap, at: at); world.play(.pinwheel, at: at); world.particles.emit(.hitSpark, at: at + Vec3(0, 2.4, 0), scale: 0.7)
            nib(["Click. Oh, that is better. I could hear that one in my teeth, and I have no teeth.", "Two. It is getting bigger up there.", "Three. Do not look yet. Wait for Mica.", "That is the last. Listen to that. That is what a street sounds like."][min(n, 4) - 1])
        case .knots:
            world.play(.gust, at: at); world.particles.emit(.gust, at: at + Vec3(0, 1, 0), direction: Vec3(0, 0.6, -0.8)); world.particles.emit(.dust, at: at)
            nib(["Whoosh. It said thank you. I think. It was very quick.", "That one is off to see a mill.", "And that is the small one. It is going round and round your legs. It likes you."][min(n, 3) - 1], .happy)
        case .rooms:
            world.play(.ember, at: at); world.particles.emit(.checkpoint, at: at + Vec3(0, 1, 0)); nib(StoryScene.guests[i].line, i == 8 ? .worried : .calm)
        case .clock:
            wound[i] = 0; world.play(.gate, at: at); world.shake(0.12)
        default: break
        }
        guard q == .rooms || q == .clock else { tally(q, world); return }
        // Nobody is waiting for these two: they are done when they are done.
        if !all { tally(q, world); return }
        if q == .clock { world.play(.bell, at: at); world.shake(0.25); world.camera.focus(on: at + Vec3(0, 6, 0), seconds: 2) }
        world.say(q.info.thanks); finish(q, world)
    }

    /// One puff of the bellows into a lift-bag.
    func blow(_ i: Int, _ world: World) {
        filled[i] = min(filled[i] + 0.125, 1)
        world.particles.emit(.jumpPuff, at: bags[i] + Vec3(0, 0.9, 0))
        guard filled[i] >= 1, mark(.ship, i, world) else { return }
        world.play(.spring, at: bags[i]); world.particles.emit(.glimmerPop, at: bags[i] + Vec3(0, 1.6, 0)); tally(.ship, world)
        if filled.allSatisfy({ $0 >= 1 }) { world.play(.gate, at: QuestPlaces.Cliffs.ship); world.shake(0.3); world.camera.focus(on: QuestPlaces.Cliffs.ship + Vec3(0, 4, 0), seconds: 4) }
    }

    func runErrands(_ world: World, _ dt: Float) {
        for i in 0..<3 { wound[i] = min(wound[i] + dt, 9) }
        if raised < 1, filled.allSatisfy({ $0 >= 1 }) { raised = min(raised + dt / 5, 1) }
        if running(.power, world), found(.power, world.progress) == 0 {
            for i in 0..<3 where tripped[i] > 0 {
                tripped[i] -= dt
                if tripped[i] <= 0 {
                    tripped = [0, 0, 0]; world.play(.denied, at: things[.power]![i]); world.events.append(.banner(title: "Click", subtitle: "It has tripped. All three have to be on together")); break
                }
            }
        }
        if running(.courier, world), found(.courier, world.progress) == 0 {
            if button.fly(flight, ahead: world.player.position, dt: dt) {
                mark(.courier, 0, world); world.play(.questBegun, at: button.position); world.particles.emit(.glimmerPop, at: button.position)
                world.say(Dialogue("Nib", "It has put the valve down on the radio lady's step. It was working the whole time. It only wanted company.", .happy)); tally(.courier, world)
            }
        } else if let end = flight.last, found(.courier, world.progress) > 0 || world.progress.has(.courier) { button.rest(at: end, facing: yawOf(world.player.position - end)) }
        else if let ines = world.objects.resident("Ines Parcel") { button.rest(at: ines + Vec3(0.75, 1.35, 0.3), facing: yawOf(world.player.position - ines)) }
    }

    // MARK: Drawing

    private static let bagHue = [Vec4(1, 1, 1, 1), Vec4(1.0, 0.92, 0.74, 1), Vec4(0.82, 0.96, 1, 1)]

    func emitErrands(into scene: inout FrameScene, world: World) {
        let p = world.progress, t = scene.time, eye = scene.camera.position
        func near(_ q: Vec3, _ r: Float = 75) -> Bool { simd_distance_squared(q, eye) < r * r }
        func add(_ mesh: MeshID, _ key: Int, _ m: simd_float4x4, tint: Vec4 = Vec4(1, 1, 1, 1), glow: Float = 0) {
            scene.instances.append(RenderInstance(mesh: mesh, transform: m, key: UInt64(4_000_300 + key), tint: tint, glow: glow))
        }
        func light(_ q: Vec3, _ r: Float, _ c: Vec3) { scene.lights.append(PointLight(position: q, radius: r, color: c)) }
        func flame(_ key: Int, _ q: Vec3, _ size: Float, _ strength: Float) {
            let f = 1 + 0.07 * sin(t * 8 + Float(key) * 1.7)
            add(.lanternFlame, key, .translation(q) * .scale(Vec3(size, size * f, size))); light(q + Vec3(0, size * 0.5, 0), 7, Vec3(5, 2.8, 1.1) * strength * f)
        }
        /// Turned towards the middle of its group, so that nothing shows its back to the street.
        func inward(_ q: Vec3, _ all: [Vec3]) -> Float { let c = all.reduce(Vec3.zero, +) / Float(all.count) - q; return c.flat.length > 0.3 ? yawOf(c) : 0 }
        func each(_ q: QuestID, _ body: (Int, Vec3, Bool) -> Void) { for (i, at) in (things[q] ?? []).enumerated() where near(at) { body(i, at, p.has(q) || p.questMarks.contains(q.rawValue * 100 + i)) } }

        if running(.spectacles, world) { each(.spectacles) { i, q, done in
            if done { return }
            let rustle = pow(max(sin(t * 1.3 + Float(i) * 2), 0), 6) * sin(t * 34) * 0.05
            add(.bush, i, .trs(q, yaw: Float(i) * 1.7, scale: Vec3(repeating: 0.85)) * .rotZ(rustle), glow: 0.03)
            if sin(t * 3 + Float(i)) > 0.96 { light(q + Vec3(0, 0.8, 0), 3, Vec3(2, 1.8, 1)) }
        } }
        let porches = things[.round] ?? []
        each(.round) { i, q, done in
            let yaw = inward(q, porches); add(.porchLamp, 10 + i, .trs(q, yaw: yaw), glow: done ? 0.05 : 0)
            if done { flame(16 + i, q + simd_float4x4.rotY(yaw).point(Vec3(0, 1.42, -0.34)), 0.20, 0.75) }
        }
        if running(.trail, world) { each(.trail) { i, q, done in
            if done { return }
            add([.lostGlove, .twineBall, .thimble][i], 22 + i, .trs(q, yaw: Float(i) * 1.3, scale: Vec3(repeating: 1.4)), glow: 0.10 + 0.08 * sin(t * 3 + Float(i))); light(q + Vec3(0, 0.6, 0), 3, Vec3(1.6, 1.3, 0.7))
        } }
        let boxes = things[.power] ?? []
        each(.power) { i, q, done in
            let on = done || tripped[i] > 0, tick = !done && on && tripped[i] < 4 ? step01(sin(t * 14)) : 1, m = simd_float4x4.trs(q, yaw: inward(q, boxes))
            add(.breakerBox, 26 + i, m, glow: on ? 0.05 : 0); add(.breakerLever, 30 + i, m * .translation(Vec3(0, 1.12, -0.17)) * .rotX(on ? 0.75 : -0.75))
            light(m.point(Vec3(0, 1.3, -0.5)), 4, on ? Vec3(0.5, 2.4, 0.9) * tick : Vec3(1.8, 0.35, 0.2) * (0.6 + 0.4 * sin(t * 4)))
        }
        if near(button.position) {
            let bob = Vec3(0, sin(t * 2.4) * 0.07, 0), m = simd_float4x4.trs(button.position + bob, yaw: button.yaw, scale: Vec3(repeating: 1.15)) * .rotX(-button.tilt) * .rotZ(sin(t * 1.7) * 0.05)
            add(.courierDrone, 34, m, glow: 0.03); light(m.point(Vec3(0, 0, -0.6)), running(.courier, world) ? 8 : 4, Vec3(0.7, 2.6, 2.3))
        }
        if !p.has(.daylight) { let on = running(.daylight, world); each(.daylight) { i, q, done in
            if done || !on { return }
            add(.daylightJar, 36 + i, .trs(q, yaw: Float(i) * 0.8, scale: Vec3(repeating: 1.35)), glow: 0.14 + 0.10 * sin(t * 2.4)); light(q + Vec3(0, 0.4, 0), 4, Vec3(2.6, 1.9, 0.7))
        } }
        let signs = things[.star] ?? []
        each(.star) { i, q, done in
            let hum = done ? 0 : 1 - 0.25 * step01(sin(t * 31 + Float(i) * 9) - 0.93), hue = [Vec3(1, 1, 1), Vec3(0.75, 1, 1.15), Vec3(1.1, 0.9, 0.7), Vec3(1, 0.8, 1.2)][i % 4]
            add(.neonSign, 40 + i, .trs(q, yaw: inward(q, signs)), tint: Vec4(done ? Vec3(repeating: 0.16) : hue * hum, 1))
            if !done { light(q + yawForward(inward(q, signs)) * 1.4 + Vec3(0, 2.3, 0), 9, Vec3(3.2, 1.5, 2.4) * hue * hum) }
        }
        let ship = QuestPlaces.Cliffs.ship, breath = filled.reduce(0, +) / 3
        if near(ship, 160) {
            let up = smoothstep01(raised) * Self.shipRise, m = simd_float4x4.trs(ship + Vec3(0, up + sin(t * 0.7) * 0.10 * raised, 0), yaw: QuestPlaces.Cliffs.shipYaw) * .rotZ(lerp(0.13, sin(t * 0.5) * 0.015, smoothstep01(raised)))
            add(.airship, 46, m)
            let full = 0.30 + 0.70 * breath, wide = 5.4 * (0.62 + 0.38 * breath)
            add(.liftBag, 47, m * .translation(Vec3(0, 3.1, -0.2)) * .scale(Vec3(wide * 0.72, 5.2 * full, wide * 1.45)))
            if near(ship, 60) { light(m.point(Vec3(0.42, 2.4, 1.6)), 6, Vec3(3.2, 2.2, 1)) }
        }
        for (i, q) in bags.enumerated() where near(q) {
            let yaw = yawOf(q - ship), f = filled[i], swell = 0.34 + 0.66 * f, wobble = f < 1 ? sin(t * 5 + Float(i)) * 0.02 : sin(t * 1.3 + Float(i)) * 0.04
            add(.liftValve, 50 + i, .trs(q, yaw: yaw), glow: running(.ship, world) && f < 1 ? 0.10 + 0.08 * sin(t * 3) : 0)
            add(.liftBag, 54 + i, .trs(q + Vec3(0, 0.88, 0), yaw: Float(i)) * .rotZ(wobble + (1 - f) * 0.5) * .scale(Vec3(0.55 + 0.75 * f, 1.35 * swell, 0.55 + 0.75 * f)), tint: Self.bagHue[i % 3])
        }
        if !p.has(.knots) { each(.knots) { i, q, done in
            let live = running(.knots, world) && !done
            if done { return }
            add(.windKnot, 58 + i, .trs(q, yaw: Float(i) * 2 + sin(t * 2) * 0.04, scale: Vec3(1, 1 + (live ? abs(sin(t * 7 + Float(i))) * 0.05 : 0), 1)), glow: live ? 0.08 : 0)
        } }
        each(.rooms) { i, q, done in
            let yaw = yawOf(Anchor.hearthCenter - q); add(.roomLamp, 62 + i, .trs(q, yaw: yaw), glow: done ? 0.06 : 0)
            if done { flame(72 + i, q + Vec3(0, 0.86, 0), 0.17, 0.8) } else if running(.rooms, world) { light(q + Vec3(0, 1.1, 0), 3, Vec3(0.35, 0.5, 1.0)) }
        }
        each(.clock) { i, q, done in
            let lift = done ? 0.5 + 2.1 * easeOutBack(min(wound[i] / 1.6, 1)) : 0.5, sway = sin(t * 1.1 + Float(i) * 2) * (done ? 0.05 : 0.012), hook = q + Vec3(0, lift + 1.1, 0), top = q + Vec3(0, 7.5, 0)
            add(.clockWeight, 82 + i, .trs(hook, yaw: Float(i)) * .rotZ(sway) * .scale(1.15), glow: done ? 0.10 : 0.02)
            add(.chimeTongue, 86 + i, .translation(top) * .scale(Vec3(0.35, (top.y - hook.y) / 0.7, 0.35)), tint: Vec4(0.45, 0.48, 0.60, 1))       // the chain, up into the works
            light(q + Vec3(0, lift + 0.6, 0), done ? 7 : 3, done ? Vec3(1.2, 2.6, 2.4) : Vec3(0.3, 0.6, 0.8))
        }
    }
    private func step01(_ x: Float) -> Float { x > 0 ? 1 : 0 }
}
