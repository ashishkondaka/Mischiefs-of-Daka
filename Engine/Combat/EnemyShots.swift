import Foundation
import simd

extension FrameScene {
    /// A glowing camera-facing mark that lasts one frame.
    mutating func sprite(_ shape: ParticleShape, at p: Vec3, size: Float, color: Vec3, alpha: Float = 1, angle: Float = 0, additive: Float = 1) {
        particles.append(ParticleInstance(positionSize: Vec4(p, size), color: Vec4(color, alpha), velocityStretch: .zero, shape: Vec4(Float(shape.rawValue), angle, additive, 0.5)))
    }
}

/// Slow glowing orbs spat by wispmoths and the boss. A staff swing or a gust sends them back.
final class EnemyShots {
    struct Shot {
        var position: Vec3, velocity: Vec3, life: Float = 5
        var owner: Int, serial: Int, reflected = false, trail: Float = 0
    }
    private(set) var shots: [Shot] = []
    private var serial = 0
    static let radius: Float = 0.24, limit = 40
    var isFull: Bool { shots.count >= Self.limit }

    init() { shots.reserveCapacity(Self.limit) }

    func fire(from p: Vec3, velocity: Vec3, owner: Int, world: World) {
        guard !isFull else { return }
        serial += 1
        shots.append(Shot(position: p, velocity: velocity, owner: owner, serial: serial))
        world.play(.enemyShoot, at: p)
        world.particles.emit(.hitSpark, at: p, direction: velocity.unit, scale: 0.5, tint: Self.tint)
    }
    static let tint = Vec3(0.8, 0.4, 1.3)

    func clear(world: World? = nil) {
        if let world { for s in shots { world.particles.emit(.enemyPoof, at: s.position, scale: 0.4) } }
        shots.removeAll(keepingCapacity: true)
    }

    func update(world: World, dt: Float) {
        var i = 0
        while i < shots.count {
            var s = shots[i]                  // a copy: the killing blow on the boss clears the list from inside `advance`
            let flying = advance(&s, world: world, dt: dt)
            guard i < shots.count else { return }
            shots[i] = s
            if flying { i += 1; continue }
            world.particles.emit(.enemyPoof, at: s.position, scale: 0.4)
            shots.swapAt(i, shots.count - 1); shots.removeLast()
        }
    }

    /// False once the orb is spent.
    private func advance(_ s: inout Shot, world: World, dt: Float) -> Bool {
        s.life -= dt; s.trail -= dt
        let d = s.velocity * dt, l = d.length
        if l > 1e-5, let h = world.collision.raycast(origin: s.position, direction: d / l, maxDistance: l + Self.radius * 0.6) {
            s.position = h.point + h.normal * 0.1
            return false
        }
        s.position += d
        if s.trail <= 0 { s.trail = 0.06; world.particles.emit(.emberTrail, at: s.position, direction: -s.velocity.unit, scale: 0.5, tint: s.reflected ? Vec3(1.4, 1.1, 0.5) : Self.tint) }
        if s.reflected {
            if world.enemies.strikeWithOrb(at: s.position, radius: Self.radius + 0.15, direction: s.velocity.unit, world: world) { return false }
        } else if world.phase == .playing, world.enemies.playerDistance(from: s.position, world: world) < Self.radius + Tuning.playerRadius,
                  world.player.takeDamage(1, from: s.position - s.velocity.unit, world: world) { return false }
        return s.life > 0
    }

    /// Bats back every orb inside the hit, toward whoever fired it.
    func reflect(_ hit: Hit, world: World) -> Int {
        guard hit.source.isStaff || hit.source == .gust || hit.source == .burst else { return 0 }
        let stray = hit.source == .gust && world.progress.level(of: .bellows) < 3          // an untrained gust only spoils their aim
        var n = 0
        for i in shots.indices where !shots[i].reflected && simd_distance(shots[i].position, hit.center) < hit.radius + Self.radius {
            if stray { shots[i].velocity = damp(shots[i].velocity, hit.knock.unit * 9 + Vec3(0, 4, 0), 9, 0.15); shots[i].life = min(shots[i].life, 0.8); continue }
            let p = shots[i].position, from = world.enemies.shotOwnerPoint(shots[i].owner).map { ($0 - p).unit } ?? .zero
            let back = from == .zero ? -shots[i].velocity.unit : from
            shots[i].velocity = back * 17; shots[i].reflected = true; shots[i].life = 2.5
            world.particles.emit(.hitSpark, at: p, direction: back, scale: 0.8, tint: Vec3(1.4, 1.1, 0.5))
            n += 1
        }
        if n > 0 { world.play(.hitEnemy, at: hit.center); world.addHitStop(0.04) }
        return n
    }

    func emit(into scene: inout FrameScene, time: Float) {
        for (i, s) in shots.enumerated() {
            let pulse = 1 + sin(time * 14 + Float(s.serial)) * 0.1
            scene.instances.append(RenderInstance(mesh: .gloamShot, transform: .translation(s.position) * .rotY(time * 5) * .scale(pulse * 1.6), key: UInt64(7_000 + s.serial % 512),
                                                  tint: s.reflected ? Vec4(1.6, 1.3, 0.7, 1) : Vec4(1.2, 0.8, 1.2, 1), glow: s.reflected ? 2 : 1))
            scene.sprite(.soft, at: s.position, size: 0.62 * pulse, color: s.reflected ? Vec3(3.4, 2.1, 0.6) : Vec3(2.6, 0.5, 2.2), alpha: 0.6)
            if i < 4 { scene.lights.append(PointLight(position: s.position, radius: 3.5, color: s.reflected ? Vec3(1.6, 1.1, 0.4) : Vec3(0.9, 0.4, 1.5))) }
        }
    }
}
