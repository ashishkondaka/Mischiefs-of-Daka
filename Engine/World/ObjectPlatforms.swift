import Foundation
import simd

/// One moving, spinning or crumbling platform. The collider and the visual share `transform`, so riders never slide.
final class PlatformBody {
    enum Phase { case solid, shaking, fallen }
    static let shakeTime: Float = 0.7, returnTime: Float = 4
    let spawn: PlatformSpawn
    let colliderID: Int
    private(set) var phase = Phase.solid
    private(set) var transform = simd_float4x4.identity
    private(set) var active: Bool
    private var timer: Float = 0            // seconds in `phase`
    private var appear: Float = 1           // 0...1 grow-in after a crumble
    private var clock: Float                // 0...1 along a -> b -> a
    private var rate: Float                 // eases 0 -> 1 when its group wakes
    private var angle: Float = 0
    private var dip: Float = 0              // sinks a little under the player's weight
    private var wake: Float = 0             // glow pulse after waking
    private var ridden = false

    init(_ s: PlatformSpawn, active: Bool) {
        spawn = s; colliderID = 100_000 + s.id; self.active = active
        rate = active ? 1 : 0; clock = s.phase - floor(s.phase)
        transform = pose()
    }

    private func pose() -> simd_float4x4 {
        let t = 1 - abs(1 - 2 * clock)                                  // triangle wave
        let p = lerp(spawn.a, spawn.b, smoothstep01((t - 0.05) / 0.9))  // short rest at both ends
        return .trs(p - Vec3(0, dip, 0), yaw: spawn.yaw + angle)
    }

    func activate() { if !active { active = true; wake = 1 } }

    func register(in c: CollisionWorld) { c.setDynamic(id: colliderID, mesh: ObjectCollider.platform(spawn.mesh), transform: transform) }

    func step(world: World, dt: Float) {
        let r0 = rate
        if active { rate = min(rate + dt / 0.8, 1) }
        clock += dt * (r0 + rate) / 2 / max(spawn.period, 0.1); clock -= floor(clock)
        angle = wrapAngle(angle + spawn.spin * dt * (r0 + rate) / 2)
        dip = damp(dip, ridden ? 0.07 : 0, 7, dt)
        wake = max(wake - dt / 1.6, 0)
        appear = min(appear + dt / 0.35, 1)
        let next = pose()
        if phase != .fallen, next != transform { world.collision.moveDynamic(id: colliderID, transform: next) }
        transform = next
        if phase == .solid { return }
        timer += dt
        if phase == .shaking, timer >= Self.shakeTime {
            phase = .fallen; timer = 0
            world.collision.setDynamic(id: colliderID, mesh: nil, transform: transform)
            world.particles.emit(.rockBreak, at: transform.position, scale: 0.7); world.play(spawn.mesh == .platformStone ? .breakRock : .breakWood, at: transform.position)
        } else if phase == .fallen, timer >= Self.returnTime, !covers(world.player.position, below: Tuning.playerHeight + 0.7, above: 0.1) {
            restore(world: world)
            world.particles.emit(.glimmerPop, at: transform.position)
        }
    }

    /// Called after the player moved.
    func noteRider(_ player: Player, world: World) {
        ridden = phase != .fallen && player.grounded && covers(player.position, below: 0.15, above: 0.2)
        if ridden, spawn.crumbles, phase == .solid { phase = .shaking; timer = 0; world.particles.emit(.dust, at: player.position) }
    }

    func restore(world: World) {
        guard phase != .solid else { return }
        if phase == .fallen { register(in: world.collision); appear = 0 }
        phase = .solid; timer = 0
    }

    private func covers(_ p: Vec3, below: Float, above: Float) -> Bool {
        let d = p - transform.position, reach = Tuning.playerRadius
        guard d.y > -below, d.y < above else { return false }
        if spawn.mesh == .platformLeaf { return d.flat.length < 1.6 + reach }
        return abs(simd_dot(d, transform.columns.0.xyz)) < 1.5 + reach && abs(simd_dot(d, transform.columns.2.xyz)) < 1.5 + reach
    }

    func emit(into scene: inout FrameScene) {
        var m = transform, tint = spawn.crumbles ? Vec4(1, 0.9, 0.8, 1) : Vec4(1, 1, 1, 1)
        switch phase {
        case .solid:
            if appear < 1 { m = m * .scale(max(easeOutBack(appear), 0.02)) }
        case .shaking:
            let k = 0.02 + 0.05 * timer / Self.shakeTime
            m = m * .translation(Vec3(sin(timer * 71) * k, sin(timer * 93) * k * 0.6, cos(timer * 83) * k)) * .rotZ(sin(timer * 61) * k * 0.4)
        case .fallen:
            guard timer < 1.3 else { return }
            m = .translation(Vec3(0, -8 * timer * timer, 0)) * m * .rotX(timer * 0.5) * .rotZ(timer * 0.35)
            tint.w = 1 - smoothstep01((timer - 0.5) / 0.8)
        }
        if spawn.group != 0 { let k = 0.5 + 0.5 * rate; tint *= Vec4(k, k, k, 1) }     // sleeping platforms look dull
        scene.instances.append(RenderInstance(mesh: spawn.mesh, transform: m, key: UInt64(2_000_000 + spawn.id), tint: tint, glow: wake * 0.8))
    }
}

/// 0 -> 1 with a small overshoot.
func easeOutBack(_ x: Float) -> Float { let t = clamp(x, 0, 1) - 1; return 1 + 2.7 * t * t * t + 1.7 * t * t }
