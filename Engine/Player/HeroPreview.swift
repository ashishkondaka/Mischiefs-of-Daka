import Foundation
import simd

/// Daka on a small stage above the clouds, for the wardrobe. Call it once per frame: he breathes, blinks and answers a change of clothes.
/// The stage only uses meshes the game has loaded anyway and floats far above the level, so the same renderer and world can stay.
enum HeroPreview {
    /// Where the stage floats.
    static let stage = Vec3(0, 640, 0)
    private static var rig = HeroRig(), worn: Outfit?, delight: Float = 0, near: Float = 0, last: Float = -10

    /// Forget the last visit: the next frame starts from a calm pose.
    static func reset() { rig = HeroRig(); worn = nil; delight = 0; near = 0; last = -10 }

    /// `yaw` turns the hero (0 faces the lens), `closeUp` brings the lens to his face. Fits any window from tall to wide.
    static func scene(outfit: Outfit, yaw: Float, time: Float, dt: Float, closeUp: Bool, aspect: Float) -> FrameScene {
        let dt = clamp(dt, 1e-3, 1 / 20), first = abs(time - last) > 0.5; last = time
        if first { reset(); last = time; near = closeUp ? 1 : 0 }
        if let worn, worn != outfit { delight = 1.5; rig.kick(0.16) }; worn = outfit
        delight = max(0, delight - dt); near = damp(near, closeUp ? 1 : 0, 6, dt)
        var cues = HeroCues(); cues.outfit = outfit
        if delight > 0 { cues.mood = .happy }
        let zoom = smoothstep01(near), turn = simd_float4x4.rotY(yaw)
        // Lens: a little above his eyes and slightly to the side; further off in tall windows, where width is what runs out.
        let narrow = clamp(1 / max(aspect, 0.3), 1, 2), distance = lerp(4.9, 1.75, zoom) * lerp(1, 0.84, narrow - 1), side = lerp(0.18, 0.10, zoom)
        let eye = stage + Vec3(sin(side) * distance, lerp(1.18, 1.46, zoom), -cos(side) * distance), at = stage + Vec3(lerp(0.05, 0.0, zoom), lerp(0.88, 1.38, zoom), 0)
        if zoom > 0.5 || delight > 0 { cues.gaze = eye }
        rig.cues = cues; rig.turntable = true
        rig.update(HeroRig.Situation(mode: .ground, feet: stage, yaw: yaw, velocity: .zero, stride: 0, skidding: false, charge: 0, blowing: false, hovering: false, grounded: true), dt: dt)

        var s = FrameScene(); s.time = time; s.dt = dt; s.cameraCut = first; s.focus = stage
        s.camera.position = eye; s.camera.target = at; s.camera.fovY = lerp(0.46, 0.40, zoom)
        s.lens.focusDistance = simd_distance(eye, at); s.lens.aperture = lerp(0.35, 0.6, zoom)
        s.look = light
        rig.emit(into: &s, opacity: 1, near: zoom > 0.3)
        dress(&s, time, turn)
        // Cool rim from behind on both sides, a soft warm fill by the lens. The key is the low sun.
        s.lights += [PointLight(position: stage + Vec3(-1.5, 1.9, 1.5), radius: 5, color: Vec3(1.6, 2.6, 4.6)), PointLight(position: stage + Vec3(1.7, 1.3, 1.3), radius: 4.5, color: Vec3(4.2, 1.9, 1.5)),
                     PointLight(position: stage + Vec3(1.2, 1.5, -2.4), radius: 5, color: Vec3(0.7, 0.6, 0.5))]
        return s
    }

    private static var light: EnvironmentLook {
        var l = EnvironmentLook(); l.sunDirection = Vec3(-0.62, 0.55, -0.60).unit; l.sunColor = Vec3(3.3, 2.45, 1.65); l.ambientSky = Vec3(0.46, 0.46, 0.72); l.ambientGround = Vec3(0.42, 0.30, 0.30)
        l.skyZenith = Vec3(0.10, 0.17, 0.42); l.skyHorizon = Vec3(0.98, 0.60, 0.42); l.fogColor = Vec3(0.86, 0.60, 0.55); l.fogDensity = 0.004; l.starAmount = 0.25; l.exposure = 0.72; return l
    }

    /// The stage: a carved stone with a small garden, lamps on strings of light, isles and cloud banks behind.
    private static func dress(_ s: inout FrameScene, _ time: Float, _ turn: simd_float4x4) {
        func put(_ m: MeshID, _ p: Vec3, yaw: Float = 0, _ size: Float = 1, key: UInt64 = 0, glow: Float = 0, tint: Vec4 = Vec4(1, 1, 1, 1)) {
            s.instances.append(RenderInstance(mesh: m, transform: .trs(stage + p, yaw: yaw, scale: Vec3(repeating: size)), key: key, tint: tint, glow: glow))
        }
        s.instances.append(RenderInstance(mesh: .platformStone, transform: .translation(stage) * turn, key: 7_100_001, tint: Vec4(0.62, 0.50, 0.46, 1)))
        put(.checkpointPost, Vec3(1.22, 0, 1.22), yaw: 0.5, 0.95, glow: 1); put(.mushroomGlowSmall, Vec3(-1.20, 0, 0.95), yaw: 1, 1.1, glow: 0.4); put(.mushroomGlowSmall, Vec3(-1.34, 0, 0.60), yaw: 2.4, 0.7, glow: 0.4)
        for i in 0..<16 { let a = Float(i) / 16 * 2 * .pi + 0.2, r = 1.42 + 0.10 * sin(Float(i) * 2.7); if cos(a) > -0.35 { put([.flowerA, .fern, .flowerB, .tallGrassClump, .flowerC][i % 5], Vec3(sin(a) * r, -0.02, cos(a) * r), yaw: a * 3, i % 5 == 1 ? 0.42 : 0.55) } }
        put(.floatingRock, Vec3(0, -1.0, 0.1), yaw: 0.4, 0.62)
        for (i, p) in [Vec3(-9, 1.2, 19), Vec3(11.5, -1.8, 24), Vec3(-19, 4.5, 40), Vec3(24, 5, 46)].enumerated() {
            let q = p + Vec3(0, 0.35 * sin(time * 0.35 + Float(i) * 2), 0), k = UInt64(i); put(.floatingRock, q, yaw: Float(i) * 1.9, 1.1 + 0.35 * Float(i), key: 7_100_010 + k); if i != 1 { put([.treeRound, .treeTall, .treeBlossom, .treeRound][i], q, yaw: Float(i), 0.55 + 0.14 * Float(i), key: 7_100_020 + k) }
        }
        for i in 0..<34 {                                                                       // a slow sea of cloud
            let ring = Float(i % 4), a = Float(i) * 2.399 + time * 0.004 * (1 + ring * 0.3), r = 8 + ring * 9 + 3 * sin(Float(i) * 1.3)
            put(.cloudPuff, Vec3(sin(a) * r, -4.6 - ring * 0.9 + 0.5 * sin(Float(i) * 4.1 + time * 0.2), cos(a) * r), yaw: a * 2, 1.7 + ring * 0.9, key: 7_100_100 + UInt64(i))
        }
        for i in 0..<14 {                                                                       // drifting sparks
            let f = Float(i), u = fmodf(time * 0.05 + f * 0.17, 1), a = f * 2.4 + time * 0.12, r = 1.3 + 0.9 * abs(sin(f * 1.7))
            s.sprite(.soft, at: stage + Vec3(sin(a) * r, u * 2.6 - 0.2, cos(a) * r), size: 0.022 + 0.012 * sin(f * 5), color: Vec3(3.2, 2.1, 0.9), alpha: sin(u * .pi) * 0.8)
        }
    }
}
