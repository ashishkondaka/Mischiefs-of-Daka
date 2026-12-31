import Foundation
import simd

/// Nib. Hangs about at Daka's shoulder, says little, and says each thing once.
final class Companion {
    private(set) var position = Vec3.zero, yaw: Float = 0
    private(set) var isPresent = false
    private var chirp: Float = 10, clock: Float = 0, quiet: Float = 25, still: Float = 0, lean: Float = 0
    static let gap: Float = 45                                    // seconds of peace between two remarks

    init(progress: Progress, at p: Vec3) { isPresent = progress.scenes.contains(CutsceneID.nib.rawValue); position = p + Vec3(0, 1.4, 0) }

    func appear(at p: Vec3, shown: Bool) { if shown { position = p; isPresent = true } }
    func meet(at p: Vec3) { guard !isPresent else { return }; position = p; isPresent = true }
    func spoke() { chirp = 0; quiet = Self.gap }

    func update(world: World, dt: Float) {
        clock += dt; chirp += dt; quiet = max(quiet - dt, 0)
        let hero = world.player
        if world.cutscenes.isPlaying { let f = world.cutscenes.nib; position = f.position; yaw = f.yaw; return }
        // The shoulder away from the lens, so that he never hides anything.
        let view = yawRight(world.camera.yaw), goal = hero.position + view * 0.62 - yawForward(hero.yaw) * 0.12 + Vec3(0, 1.42 + sin(clock * 2.1) * 0.07, 0)
        if simd_distance(position, goal) > 14 { position = goal }
        let before = position
        position = damp(position, goal, hero.mount == nil ? max(5.5, hero.velocity.flat.length / 1.4) : 5.5, dt)          // never more than a metre and a half behind a runner
        let v = (position - before) / max(dt, 1e-4)
        lean = damp(lean, clamp(v.flat.length * 0.05, 0, 0.5), 6, dt)
        yaw = dampAngle(yaw, v.flat.length > 1.2 ? yawOf(v) : hero.yaw, 6, dt)
        still = hero.velocity.flat.length < 0.3 ? still + dt : 0
        if isPresent, quiet <= 0, world.phase == .playing, world.enemies.bossStatus == nil, let a = remark(world) {
            world.progress.scenes.insert(CutsceneID.aside + a.rawValue); world.say(a.line)
        }
    }

    private func remark(_ world: World) -> Aside? {
        let p = world.progress, hero = world.player
        func fresh(_ a: Aside) -> Bool { !p.scenes.contains(CutsceneID.aside + a.rawValue) }
        func sees(_ like: (Enemy) -> Bool) -> Bool { world.enemies.enemies.contains { like($0) && $0.alive && simd_distance($0.position, hero.position) < 13 } }
        let list: [(Aside, () -> Bool)] = [
            (.hurt, { hero.health <= 1 }), (.allPages, { p.pages.count >= MemoryPage.all.count }), (.firstPage, { !p.pages.isEmpty }),
            (.item, { !p.keyItems.isEmpty }), (.gloam, { sees { if case .gloamb = $0.kind { true } else { false } } }), (.thornback, { sees { if case .thornback = $0.kind { true } else { false } } }), (.wispmoth, { sees { if case .wispmoth = $0.kind { true } else { false } } }),
            (.grotto, { world.region == 1 }), (.cliffs, { world.region == 2 }), (.hearth, { world.region == 3 }),
            (.short, { [weak world] in world?.quests.guardianAhead.map { !$0.missing(p).isEmpty } ?? false }),
            (.tinker, { !p.upgrades.isEmpty }), (.rich, { p.purse >= 60 }), (.idle, { [still] in still > 40 })]
        return list.first { fresh($0.0) && $0.1() }?.0
    }

    func emit(into scene: inout FrameScene, world: World) {
        guard isPresent || world.cutscenes.nib.shown && world.cutscenes.isPlaying else { return }
        let playing = world.cutscenes.isPlaying
        let near = simd_distance(scene.camera.position, position), opacity = playing ? 1 : smoothstep01((near - 0.6) / 0.8)
        guard opacity > 0.02 else { return }
        let talk = max(1 - chirp / 0.9, 0), hop = abs(sin(chirp * 9)) * 0.07 * talk
        let base = simd_float4x4.trs(position + Vec3(0, hop, 0), yaw: yaw) * .rotX(-lean) * (playing ? world.cutscenes.nib.motion : .identity)
        let beat = sin(clock * 24) * 0.75 + 0.15, warm = 0.12 + 0.3 * talk + 0.05 * sin(clock * 7)
        scene.instances.append(RenderInstance(mesh: .emberMoth, transform: base, key: 4_000_001, tint: Vec4(1, 1, 1, opacity), glow: warm))
        for (i, s) in [Float(1), -1].enumerated() {
            scene.instances.append(RenderInstance(mesh: .emberMothWing, transform: base * .translation(Vec3(0.05 * s, 0.07, 0.04)) * .scale(Vec3(s, 1, 1)) * .rotZ(beat) * .rotY(-0.25), key: UInt64(4_000_002 + i), tint: Vec4(1, 1, 1, opacity)))
        }
        scene.lights.append(PointLight(position: position, radius: 4.2, color: Vec3(2.2, 1.1, 0.4) * (0.8 + warm)))
    }
}
