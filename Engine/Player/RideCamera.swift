import Foundation
import simd

/// What riding adds to whatever camera is in use: further back, lower, wider with speed, and an eye for the next bend.
/// It only ever adds to the running style, so a close camera gets its own view back when the rider hops off.
struct RideCamera {
    private(set) var weight: Float = 0            // 0 on foot, 1 settled on the ride
    private(set) var extra: Float = 0             // metres on top of the style's own arm
    private(set) var fov: Float = 0, pitch: Float = 0, roll: Float = 0
    private(set) var ahead = Vec3.zero            // where the view leans to
    private(set) var turn: Float = 0              // rad/s that bring the view behind the rider
    private var bend: Vec3?                       // the way the road goes a moment from now

    static let arm: Float = 7.8                   // shortest arm that shows a rider and the road
    static let restPitch: Float = 0.25

    /// `arm` is the distance of the camera style in use; `free` is false while the player, a scene or a foe holds the view.
    mutating func update(_ player: Player, _ world: World, yaw: Float, arm: Float, free: Float, calm: Bool, dt: Float) {
        let mount = player.mount, flat = player.velocity.flat, speed = flat.length, riding: Float = mount == nil ? 0 : 1
        weight = clamp(weight + (riding * 2 - 1) * dt / 0.45, 0, 1)
        guard weight > 0 else { self = RideCamera(); return }
        let fast = smoothstep01((speed - 6) / 16) * riding, w = smoothstep01(weight), boost: Float = (mount?.boosting ?? 0) > 0 ? 1 : 0
        extra = damp(extra, (max(0, Self.arm - arm) + 1.0 * fast + (mount?.kind == .skiff ? 1.2 : 0)) * w, 3, dt)
        fov = damp(fov, calm ? 0 : (0.03 + 0.10 * fast + 0.05 * boost) * w, boost > 0 ? 7 : 3, dt)
        roll = damp(roll, calm ? 0 : (mount?.lean ?? 0) * 0.13 * fast, 5, dt)

        var way = flat.unit; bend = nil
        if speed > 5, let near = world.rides.index.road(at: player.position + way * min(speed * 0.75, 13), reach: 2)?.near {
            let d = near.direction.flat.unit * (simd_dot(near.direction, way) < 0 ? -1 : 1)
            if simd_dot(d, way) > 0.3 { bend = d; way = (way + d * 1.4).unit }
        }
        // Slopes: see what lies below when it goes down, and over the crest when it goes up.
        let fall = player.grounded && speed > 4 ? clamp(-player.velocity.y / speed, -0.35, 0.35) : 0
        pitch = damp(pitch, fall * 0.55 * w, 2.5, dt)
        ahead = damp(ahead, (flat * 0.05 + (bend.map { ($0 - flat.unit) * speed * 0.2 } ?? .zero)) * w, 2.4, dt)

        let off = wrapAngle(yawOf(way) - yaw), pace = smoothstep01((speed - 2) / 7)
        let want = speed > 2 ? sin(off) * 2.0 * pace * smoothstep01((.pi - abs(off)) / 0.8) * free * riding : 0
        turn = damp(turn, want, 7, dt)
    }
}
