import Foundation
import simd

/// State and looks of one interactive object. Rules live in ObjectSystem.
final class WorldObject {
    static let gateDelay: Float = 2.8, gateSlide: Float = 2.4
    private static let settled: Float = 1000                    // `time` of things that finished long ago

    let spawn: ObjectSpawn
    let kind: ObjectKind
    private(set) var position: Vec3
    let scale: Float
    private let resident: Resident?                              // villagers with a name and a life
    private var route: (from: Vec3, to: Vec3, pause: Float) = (.zero, .zero, 0), stride: Float = 0
    let colliderID: Int
    private(set) var on = false                                 // lit / opened / broken / spinning / activated
    private(set) var time: Float = WorldObject.settled          // seconds since it was switched on (or last bounced)
    var solid = true
    var yaw: Float
    var speed: Float = 0                                        // pinwheel rad/s
    var cooldown: Float = 0
    var line = 0, talk: Float = 0, hinted = false               // villagers, gates
    private var chatter: Float = 0                               // 0...1, eases in and out of `talk`
    private var angle: Float = 0, sinceKick: Float = 10, puffTimer: Float = 0
    private let seed: Float

    init(_ s: ObjectSpawn, progress: Progress, guarding: Set<Guardian> = [], passed: Set<Int> = []) {
        spawn = s; kind = s.kind; position = s.position; scale = s.scale; yaw = s.yaw; colliderID = 200_000 + s.id
        if case .villager(let name, _) = s.kind { resident = QuestPlaces.resident(name) } else { resident = nil }
        // The walk is given relative to home, so it moves along when a builder puts the house somewhere else.
        if let resident, let far = resident.stroll { route = (s.position, s.position + (far - resident.home).flat, 4) }
        seed = Noise.hash(Int32(truncatingIfNeeded: s.id), 7, 3) * 10
        switch s.kind {
        case .greatLantern(let i): on = progress.litLanterns.contains(i)
        case .gate(let i): on = progress.litLanterns.contains(i) && (Guardian(rawValue: i).map { !guarding.contains($0) || progress.beatenGuardians.contains($0) } ?? true)
        case .checkpoint(let i): on = passed.contains(i)
        case .chest, .crackedRock, .pinwheel, .brazier: on = progress.collected.contains(s.id)
        case .springcap, .sign, .villager, .windmill, .keyItem, .tinker: break
        }
        switch s.kind {
        case .gate, .crackedRock: solid = !on
        case .windmill, .keyItem: solid = false
        case .pinwheel: speed = targetSpeed
        default: break
        }
    }

    var isLandmark: Bool { switch kind { case .greatLantern, .windmill: true; default: false } }
    private var targetSpeed: Float { on ? 6 : 0.15 }
    var gateTravel: Float { 4.7 * scale }
    var gateOpen: Float { on ? smoothstep01(time / Self.gateSlide) : 0 }

    /// Point on the object's axis, in unscaled mesh metres.
    func point(_ forward: Float, _ height: Float) -> Vec3 { position + (yawForward(yaw) * forward + Vec3(0, height, 0)) * scale }

    var promptLabel: String? {
        switch kind {
        case .greatLantern: on ? nil : "Light"
        case .chest: on ? nil : "Open"
        case .sign: "Read"
        case .villager(_, let lines): lines.isEmpty && resident == nil ? nil : "Talk"
        case .tinker: "Trade"
        default: nil
        }
    }
    var promptRadius: Float {
        switch kind {
        case .greatLantern: 1.3 * scale + 1.9
        case .villager, .tinker: 2.6
        default: 2.2
        }
    }

    var promptHeight: Float { if case .greatLantern = kind { 2.5 } else { 1.6 } }

    func start(at t: Float = 0) { on = true; time = t }
    func kick() { sinceKick = 0 }

    func advance(_ dt: Float) {
        time = min(time + dt, Self.settled); cooldown = max(cooldown - dt, 0); talk = max(talk - dt, 0); sinceKick = min(sinceKick + dt, 10)
        switch kind {
        case .pinwheel: speed = damp(speed, targetSpeed, 1.1, dt); angle = wrapAngle(angle + speed * dt)
        case .windmill: angle = wrapAngle(angle + 0.45 * dt)
        case .villager, .tinker: chatter = damp(chatter, talk > 0 ? 1 : 0, 9, dt)
        default: break
        }
    }

    /// Small routines: to the other end of the walk and back, with a rest at each. Whoever waits for Daka goes home and stays. True while walking.
    func stroll(on floor: CollisionWorld, waiting: Bool, dt: Float) -> Bool {
        guard let resident, resident.stroll != nil, talk <= 0, !(waiting && (spawn.position - position).flat.length < 0.12) else { stride = damp(stride, 0, 8, dt); return false }
        route.pause = waiting ? 0 : route.pause - dt
        if waiting, (route.to - spawn.position).flat.length > 0.1 { route = (route.to, route.from, 0) }
        let to = (route.to - position).flat, d = to.length
        guard route.pause <= 0, d > 0.12 else {
            if d <= 0.12 { route = (route.to, route.from, 7 + 5 * Noise.hash(Int32(truncatingIfNeeded: spawn.id), Int32(time) & 1, 5)) }
            stride = damp(stride, 0, 8, dt); return false
        }
        let next = position + to.unit * min(0.95 * dt, d)
        guard let ground = floor.raycast(origin: next + Vec3(0, 0.9, 0), direction: Vec3(0, -1, 0), maxDistance: 1.6) else { route = (route.to, route.from, 6); return false }
        position = ground.point; yaw = dampAngle(yaw, yawOf(to), 6, dt); stride = damp(stride, 1, 6, dt)
        return true
    }

    /// True at a steady rate, for continuous particles.
    func puffs(every interval: Float, _ dt: Float) -> Bool {
        puffTimer += dt
        guard puffTimer >= interval else { return false }
        puffTimer = min(puffTimer - interval, interval); return true
    }

    /// Hit sphere against a vertical capsule around the object.
    func isTouched(by hit: Hit) -> Bool {
        let (r, h): (Float, Float)
        switch kind {
        case .greatLantern: (r, h) = (1.7, 4.4)
        case .chest: (r, h) = (0.6, 0.8)
        case .crackedRock: (r, h) = (1.3, 1.6)
        case .pinwheel: (r, h) = (0.7, 2.6)
        case .brazier: (r, h) = (0.6, 1.4)
        default: return false
        }
        let y = clamp(hit.center.y, position.y, position.y + h * scale)
        return simd_distance(hit.center, Vec3(position.x, y, position.z)) <= hit.radius + r * scale
    }

    // MARK: Drawing

    func emit(into scene: inout FrameScene) {
        let base = simd_float4x4.trs(position, yaw: yaw, scale: Vec3(repeating: scale)), clock = scene.time + seed
        func add(_ mesh: MeshID, _ part: Int, _ m: simd_float4x4, tint: Vec4 = Vec4(1, 1, 1, 1), glow: Float = 0) {
            scene.instances.append(RenderInstance(mesh: mesh, transform: m, key: UInt64(1_000_000 + spawn.id * 8 + part), tint: tint, glow: glow))
        }
        /// Flickering flame with its light; `size` 1 = the great lantern's.
        func flame(_ part: Int, at p: Vec3, size: Float, light: Float, radius: Float, color: Vec3 = Vec3(6, 3.3, 1.2)) {
            guard size > 0.01 else { return }
            let f = 1 + 0.06 * sin(clock * 9) + 0.04 * sin(clock * 17.3)
            add(.lanternFlame, part, base * .translation(p) * .rotY(clock * 0.7) * .scale(Vec3(size * (2 - f), size * f, size * (2 - f))))
            scene.lights.append(PointLight(position: base.point(p + Vec3(0, 0.5 * size, 0)), radius: radius * scale, color: color * light * f))
        }
        switch kind {
        case .springcap:
            let w = time < 2 ? exp(-4.5 * time) * cos(time * 21) * 0.42 : 0     // squash first, then wobble
            let breathe = 0.015 * sin(clock * 1.8)
            add(.springcap, 0, base * .scale(Vec3(1 + w * 0.45, 1 - w + breathe, 1 + w * 0.45)), glow: max(0.35 - time * 0.7, 0))
        case .greatLantern:
            add(.greatLantern, 0, base, glow: on ? 0.05 + 0.5 * exp(-time * 1.4) : 0)
            if on {
                let grow = easeOutBack(time / 1.4)
                flame(1, at: Vec3(0, 3.1, 0), size: max(grow, 0.05), light: grow * (1 + 2.5 * exp(-time * 1.2)), radius: 24)
            }
        case .checkpoint:
            let lit = on ? easeOutBack(time / 0.6) : 0
            add(.checkpointPost, 0, base, glow: lit * (0.12 + 0.6 * exp(-time * 2)))
            flame(1, at: Vec3(0, 1.62, 0), size: 0.2 * lit, light: 0.4 * lit, radius: 8)
        case .chest(let tool): emitChest(tool, base: base, add: add)
        case .crackedRock:
            guard !on else { return }
            let shake = exp(-sinceKick * 9) * sin(sinceKick * 60) * 0.05
            add(.crackedRock, 0, base * .translation(Vec3(shake, 0, 0)), glow: 0.04 + 0.04 * sin(clock * 2))
        case .gate:
            let open = gateOpen
            guard open < 1 else { return }
            let awake = on ? smoothstep01((time + Self.gateDelay) / 1.2) : 0
            let rattle = open > 0 ? sin(time * 48) * 0.012 : 0
            let door = simd_float4x4.translation(Vec3(rattle, -gateTravel * open, 0)) * base
            add(.gateDoor, 0, door)
            // The requirement, shown on both faces: a cold lamp that catches fire when its Great Lantern is lit.
            let tint = Vec4(lerp(Vec3(0.22, 0.28, 0.42), Vec3(1, 1, 1), awake), 1), s = 0.42 + 0.14 * awake + 0.02 * sin(clock * 3)
            for (part, z) in [(1, Float(-0.34)), (2, 0.34)] { add(.lanternFlame, part, door * .translation(Vec3(0, 2.7, z)) * .scale(s), tint: tint, glow: awake * 0.1) }
            if awake > 0 { scene.lights.append(PointLight(position: door.point(Vec3(0, 3, -0.8)), radius: 9, color: Vec3(4, 2.3, 0.9) * awake)) }
        case .pinwheel:
            add(.pinwheelStand, 0, base)
            add(.pinwheelBlades, 1, base * .translation(Vec3(0, 2.2, -0.15)) * .rotZ(angle), glow: on ? 0.04 + 0.22 * exp(-time * 1.5) : 0)
        case .brazier:
            add(.brazier, 0, base)
            if on { let grow = easeOutBack(time / 0.7); flame(1, at: Vec3(0, 1.05, 0), size: max(0.6 * grow, 0.03), light: 0.7 * grow, radius: 13) }
        case .sign: add(.signpost, 0, base)
        case .villager:
            let k = chatter, step = clock * 6.4
            let hop = abs(sin(clock * 5.5)) * 0.05 * k + abs(sin(step)) * 0.045 * stride, breath = sin(clock * 2.2) * 0.012
            add(resident?.mesh ?? .villager, 0, base * .translation(Vec3(0, hop, 0)) * .rotX(-0.05 * stride + sin(clock * 4.1) * 0.035 * k) * .rotZ(sin(clock * 1.1) * 0.02 + sin(clock * 5.5) * 0.035 * k + sin(step) * 0.05 * stride) * .scale(Vec3(1 - breath, 1 + breath, 1 - breath)))
        case .tinker:
            let k = chatter, breath = sin(clock * 2) * 0.015
            add(.tinker, 0, base * .translation(Vec3(0, abs(sin(clock * 5)) * 0.06 * k, 0)) * .rotZ(sin(clock * 0.9) * 0.025 + sin(clock * 5) * 0.04 * k) * .scale(Vec3(1.1 - breath, 1.1 + breath, 1.1 - breath)))
            scene.lights.append(PointLight(position: base.point(Vec3(0, 1.3, -0.6)), radius: 5, color: Vec3(1.8, 1.2, 0.6)))
        case .keyItem(let item):
            add(Self.mesh(of: item), 0, .translation(position + Vec3(0, 1.1 + 0.10 * sin(clock * 1.8), 0)) * .rotY(clock * 0.9) * .rotZ(0.22) * .scale(1.8 * scale), glow: 0.24 + 0.12 * sin(clock * 2.6))
            scene.lights.append(PointLight(position: position + Vec3(0, 1, 0), radius: 9, color: Vec3(4.2, 3, 1.4)))
        case .windmill: add(.windmillSails, 0, base * .rotZ(angle))
        }
    }

    static func mesh(of item: KeyItem) -> MeshID {
        switch item { case .gardenShears: .gardenShears; case .sunLens: .sunLens; case .emberCharm: .emberCharm; case .tuningFork: .tuningFork; case .stormVane: .stormVane }
    }

    private func emitChest(_ tool: ToolKind, base: simd_float4x4, add: (MeshID, Int, simd_float4x4, Vec4, Float) -> Void) {
        let white = Vec4(1, 1, 1, 1)
        // Hinge at the back; a positive X turn lifts the front (-Z) edge.
        let lid = on ? easeOutBack(time / 0.55) * 1.9 : 0
        add(.chestBase, 0, base, white, 0)
        add(.chestLid, 1, base * .translation(Vec3(0, 0.55, 0.35)) * .rotX(lid), white, 0)
        guard on, time > 0.15, time < 2.6 else { return }
        let rise = easeOutBack((time - 0.15) / 0.8), leave = smoothstep01((time - 2.1) / 0.5)
        let mesh: MeshID = switch tool { case .emberToss: .emberShot; case .gustBellows: .bellows; case .burstSeed: .burstSeed }
        let size = max((tool == .gustBellows ? 1.3 : 2) * rise * (1 - leave), 0.02)
        add(mesh, 2, base * .translation(Vec3(0, 0.45 + 1.35 * rise + leave * 0.5, 0)) * .rotY(time * 3) * .scale(size), white, 0.05)
    }
}
