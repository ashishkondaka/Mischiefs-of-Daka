import Foundation
import simd

/// What Daka's lamp leaves behind at the Skyhearth: lit rooms, the way lamps of the run that led to them, a sky that warms with each, and breath in the cold air.
extension Observatory {
    /// When each guest room was first seen lit, in world time. The lamps along its run wake one after the other from there.
    private static var woken: [Int: Float] = [:], reader: ObjectIdentifier?

    static func isLit(_ room: Int, _ world: World) -> Bool { world.progress.has(.rooms) || world.quests.marked(.rooms, room, world) }

    static func emit(into s: inout FrameScene, world: World) {
        guard world.regionIndex(at: world.player.position) == 3 else { return }
        if reader != ObjectIdentifier(world) { reader = ObjectIdentifier(world); woken = [:]; for i in lodges.indices where isLit(i, world) { woken[i] = -1000 } }
        for i in lodges.indices where woken[i] == nil && isLit(i, world) { woken[i] = world.time }
        let t = s.time, eye = s.camera.position, move = Anchor.sheet[3]
        func burn(_ key: Int, _ p: Vec3, size: Float, strength: Float) {
            let far = simd_distance(p, eye); guard far < 150 else { return }
            let f = 1 + 0.07 * sin(t * 7 + Float(key) * 1.7)
            s.instances.append(RenderInstance(mesh: .lanternFlame, transform: .translation(p) * .scale(Vec3(size, size * f, size)), key: UInt64(4_970_000 + key), tint: Vec4(1, 0.62, 0.24, 1), glow: 1))
            if far < 45 { s.lights.append(PointLight(position: p + Vec3(0, 0.1, 0), radius: 8.5, color: Vec3(4.4, 2.5, 1.0) * strength * f)) }
        }
        for (k, lamp) in track.enumerated() {
            guard let since = woken[lamp.room] else { continue }
            let p = lamp.flame + move, home = lodges[lamp.room].at + move.xz, on = smoothstep01((world.time - since - 0.8 - simd_distance(p.xz, home) / 20) / 0.7)
            if on > 0.01 { burn(k, p, size: 0.17 * on, strength: 0.75 * on) }
        }
        for i in lodges.indices {
            guard let since = woken[i], let f = flame(rooms[i].lamp) else { continue }
            let y = QuestPlaces.Hearth.rooms[i].y; burn(900 + i, (.translation(move) * lodge(i, floor: y - move.y)).point(bedside + f.at), size: f.scale * 0.8, strength: 0.9 * smoothstep01((world.time - since) / 0.8))
        }
        if !world.progress.litLanterns.contains(3) { breathe(&s, world) }
    }

    /// Three soft puffs to a breath. Quicker when he has been running.
    private static func breathe(_ s: inout FrameScene, _ world: World) {
        let p = world.player; guard !p.isDead, world.cutscene == nil else { return }
        let ahead = yawForward(p.yaw), beat: Float = p.velocity.flat.length > 3 ? 1.7 : 2.8, mouth = p.position + Vec3(0, 1.375, 0) + ahead * 0.16
        for k in 0..<3 {
            let age = (s.time / beat).truncatingRemainder(dividingBy: 1) * beat - Float(k) * 0.12, life: Float = 1.1; guard age > 0, age < life else { continue }
            let u = age / life, at = mouth + ahead * (0.42 * sqrt(u) + 0.04 * Float(k)) + Vec3(sin(Float(k) * 2 + s.time) * 0.02, 0.20 * u * u + 0.03 * Float(k), 0) - p.velocity * (age * 0.35)
            s.particles.append(ParticleInstance(positionSize: Vec4(at, 0.05 + 0.15 * u), color: Vec4(0.42, 0.52, 0.60, 0.26 * smoothstep01(u * 6) * (1 - u)), velocityStretch: Vec4(p.velocity, 0),
                                                shape: Vec4(Float(ParticleShape.smoke.rawValue), Float(k) * 2.1 + u, 0, 0.31 * Float(k))))
        }
    }

    /// The look of the place with `lamps` of the nine guest rooms lit: a little less blue, a little less dark, with each one.
    static func warmed(_ look: EnvironmentLook, lamps: Int) -> EnvironmentLook {
        guard lamps > 0 else { return look }
        let w = Float(min(lamps, 9)) / 9; var e = look
        e.ambientSky = lerp(look.ambientSky, Vec3(0.260, 0.250, 0.300), w); e.ambientGround = lerp(look.ambientGround, Vec3(0.250, 0.195, 0.165), w)
        e.skyHorizon = lerp(look.skyHorizon, Vec3(0.230, 0.175, 0.185), w); e.fogColor = lerp(look.fogColor, Vec3(0.180, 0.155, 0.180), w); e.sunColor = lerp(look.sunColor, Vec3(0.92, 0.86, 0.96), w)
        return e
    }
}
