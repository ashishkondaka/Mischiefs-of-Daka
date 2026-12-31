import Foundation
import simd

/// Pip's shadow: walks exactly where Daka walked, at the pace of somebody with short legs.
struct ShyShadow {
    enum State { case hiding, following, waiting, resting }
    private(set) var state = State.hiding, position: Vec3, yaw: Float = 0
    private var trail: [Vec3] = [], since: Float = 0
    static let pace: Float = 8.2, patience: Float = 15                 // metres of lead before it gives up

    init(home: Vec3) { position = home }
    mutating func take() { state = .following; trail = [] }
    mutating func rest(at p: Vec3) { position = p; state = .resting; trail = [] }

    /// True on the frame it sits down because it was left behind.
    mutating func update(follow hero: Vec3, dt: Float) -> Bool {
        since += dt
        guard state == .following else {
            if (hero - position).flat.length < 8 { yaw = dampAngle(yaw, yawOf(hero - position), 4, dt) }        // it peeks
            return false
        }
        let last = trail.last ?? position
        if (hero - last).length > 6 { position = hero; trail = [] }                       // Daka fell and came back: so did the hand
        else if (hero - last).length > 0.3 { trail.append(hero) }
        var left = trail.isEmpty ? 0 : (trail[0] - position).length
        for i in trail.indices.dropFirst() { left += (trail[i] - trail[i - 1]).length }
        if left > Self.patience { state = .waiting; trail = []; return true }
        var step = min(Self.pace * dt, max(left - 1.3, 0))
        while step > 0, let next = trail.first {
            let to = next - position, d = to.length
            if to.flat.length > 0.02 { yaw = dampAngle(yaw, yawOf(to), 9, dt) }
            if d <= step { position = next; step -= d; trail.removeFirst() } else { position += to / d * step; step = 0 }
        }
        return false
    }

    func emit(time t: Float, key: UInt64, into scene: inout FrameScene) {
        let walk = state == .following && !trail.isEmpty, hop = walk ? abs(sin(t * 9)) * 0.10 : 0, squash: Float = state == .waiting ? 0.78 : state == .hiding ? 0.86 + 0.03 * sin(t * 5) : 1
        let m = simd_float4x4.trs(position + Vec3(0, hop, 0), yaw: yaw, scale: Vec3(0.94, 0.94 * squash, 0.94)) * .rotZ(sin(t * (walk ? 9 : 1.4)) * 0.06)
        scene.instances.append(RenderInstance(mesh: .residentPip, transform: m, key: key, tint: Vec4(0.03, 0.015, 0.09, 1)))
        let blink: Float = sin(t * 1.3) > 0.985 || state == .waiting ? 0.25 : 1
        for (k, x) in [Float(-0.062), 0.062].enumerated() {
            scene.instances.append(RenderInstance(mesh: .lanternFlame, transform: m * .translation(Vec3(x, 0.800, -0.168)) * .scale(Vec3(0.05, 0.062 * blink, 0.03)), key: key + 1 + UInt64(k), tint: Vec4(0.8, 0.85, 1.3, 1), glow: 0.8))
        }
    }
}
