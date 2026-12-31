import Foundation
import simd

/// Glimmers, big glimmers and petals: the ones placed in the level and the loose ones that defeated creatures drop.
final class PickupField {
    private struct Item {
        var key: UInt64
        var spawnID: Int?                   // nil = loose drop, never persisted
        var kind: PickupKind
        var home: Vec3
        var position: Vec3
        var velocity = Vec3.zero
        var age: Float = 0
        var pull: Float = -1                // seconds of magnet travel, < 0 = not caught
        var seed: Float
        var resting = false
    }
    static let magnetRadius: Float = 2.2
    private static let grabRadius: Float = 0.7, looseLife: Float = 14, maxLoose = 64
    private var placed: [Item], loose: [Item] = []
    private var rng = SeededRandom(77), dropCount = 0

    init(level: LevelData, progress: Progress) {
        var r = SeededRandom(5)
        placed = level.pickups.filter { !progress.collected.contains($0.id) }.map {
            Item(key: UInt64(3_000_000 + $0.id), spawnID: $0.id, kind: $0.kind, home: $0.position, position: $0.position, seed: r.unit())
        }
        loose.reserveCapacity(Self.maxLoose)
    }

    func drop(_ kind: PickupKind, count: Int, at p: Vec3) {
        for i in 0..<max(count, 0) {
            if loose.count >= Self.maxLoose { loose.removeFirst() }
            let a = (Float(i) + rng.range(-0.3, 0.3)) / Float(count) * 2 * .pi, out = rng.range(1.0, 2.0)
            loose.append(Item(key: UInt64(3_500_000 + dropCount), spawnID: nil, kind: kind, home: p, position: p + Vec3(0, 0.3, 0),
                              velocity: Vec3(cos(a) * out, rng.range(5.5, 7.5), sin(a) * out), seed: rng.unit()))
            dropCount = (dropCount + 1) % 400_000
        }
    }

    func respawnReset() {
        loose.removeAll(keepingCapacity: true)
        for i in placed.indices { placed[i].position = placed[i].home; placed[i].pull = -1 }
    }

    func update(world: World, dt: Float) {
        Self.sweep(&placed, world: world, dt: dt)
        for i in loose.indices where loose[i].pull < 0 { Self.tumble(&loose[i], world: world, dt: dt) }
        loose.removeAll { $0.age > Self.looseLife }
        Self.sweep(&loose, world: world, dt: dt)
    }

    /// Magnet and collection. Swap-removes what was taken.
    private static func sweep(_ items: inout [Item], world: World, dt: Float) {
        let player = world.player, feet = player.position
        guard !player.isDead else { return }
        var i = 0
        while i < items.count {
            let p = items[i].position
            let body = feet + Vec3(0, clamp(p.y - feet.y, 0.1, Tuning.playerHeight), 0), d = body - p
            let distance = d.length
            // Petals wait for someone who needs them.
            let wanted = items[i].kind != .petal || player.health < world.progress.maxHealth
            if !wanted {
                if items[i].pull >= 0 { items[i].pull = -1; if items[i].spawnID != nil { items[i].position = items[i].home } }
            } else if items[i].pull < 0 {
                if distance < magnetRadius, items[i].spawnID != nil || items[i].age > 0.45 { items[i].pull = 0 }
            } else {
                items[i].pull += dt
                items[i].position = p + d.unit * min(distance, (5 + 34 * items[i].pull) * dt)
            }
            if distance < grabRadius, wanted, items[i].spawnID != nil || items[i].age > 0.45 {
                collect(items[i], world: world)
                items.swapAt(i, items.count - 1); items.removeLast()
            } else { i += 1 }
        }
    }

    private static func collect(_ item: Item, world: World) {
        if let id = item.spawnID { world.progress.collected.insert(id) }
        let player = world.player, p = item.position
        switch item.kind {
        case .glimmer:
            world.progress.glimmers += 1
            world.play(.glimmer, at: p); world.particles.emit(.glimmerPop, at: p)
            if world.progress.glimmers % 50 == 0, player.health < world.progress.maxHealth {
                player.health += 1; world.play(.petal, at: p); world.particles.emit(.petalPop, at: player.chest)
            }
        case .bigGlimmer:
            world.progress.maxHealth += 1; player.health = world.progress.maxHealth
            world.play(.bigGlimmer, at: p); world.particles.emit(.glimmerPop, at: p, scale: 2.5)
            world.events.append(.banner(title: "Great Glimmer", subtitle: "Your light burns brighter. Health up!"))
        case .petal:
            player.health = min(player.health + 1, world.progress.maxHealth)
            world.play(.petal, at: p); world.particles.emit(.petalPop, at: p)
        }
    }

    /// Loose drops arc out, bounce and settle.
    private static func tumble(_ item: inout Item, world: World, dt: Float) {
        item.age += dt
        if item.resting { return }
        item.velocity.y -= 18 * dt
        var step = item.velocity * dt
        let side = step.flat, reach = side.length
        if reach > 1e-4, let wall = world.collision.raycast(origin: item.position, direction: side / reach, maxDistance: reach + 0.2) {
            let n = wall.normal.flat.unit
            item.velocity -= n * 1.5 * min(simd_dot(item.velocity, n), 0); step.x = 0; step.z = 0
        }
        item.position += step
        let hover: Float = 0.4
        guard item.velocity.y <= 0,
              let floor = world.collision.raycast(origin: item.position + Vec3(0, 0.4 - step.y, 0), direction: Vec3(0, -1, 0), maxDistance: 0.4 + hover - step.y) else { return }
        item.position.y = floor.point.y + hover
        item.velocity = Vec3(item.velocity.x * 0.55, -item.velocity.y * 0.42, item.velocity.z * 0.55)
        if item.velocity.y < 1 { item.velocity = .zero; item.resting = floor.dynamicID == nil }     // on a platform it keeps feeling for the floor
    }

    func emit(into scene: inout FrameScene, visible: (Vec3) -> Bool) {
        for item in placed where visible(item.position) { Self.emit(item, into: &scene) }
        for item in loose where visible(item.position) { Self.emit(item, into: &scene) }
    }
    private static func emit(_ item: Item, into scene: inout FrameScene) {
        let t = scene.time + item.seed * 20, big = item.kind == .bigGlimmer
        let caught = max(item.pull, 0), bob = sin(t * 2.4) * 0.09 * max(1 - caught * 8, 0)
        let mesh: MeshID = item.kind == .glimmer ? .glimmer : big ? .bigGlimmer : .petal
        var tint = Vec4(1, 1, 1, 1)
        if item.spawnID == nil, item.age > looseLife - 3 { tint.w = 0.55 + 0.45 * cos((item.age - looseLife) * 14) }
        let m = simd_float4x4.trs(item.position + Vec3(0, bob, 0), yaw: wrapAngle(t * (big ? 1.2 : 2)), scale: Vec3(repeating: max(1 - caught * 0.9, 0.45)))
        scene.instances.append(RenderInstance(mesh: mesh, transform: m * .rotZ(sin(t * 1.3) * 0.12), key: item.key, tint: tint, glow: 0.25 + 0.15 * sin(t * 3)))
        if big { scene.lights.append(PointLight(position: item.position, radius: 7, color: Vec3(3.2, 2.2, 0.9))) }
    }
}
