import Foundation
import simd

/// Recorded moves on Daka: `harness motion <sheet> ...`.
enum MotionLab {
    static func run(_ a: [String]) throws {
        switch a.first {
        case "raw": try raw(a[1], a.count > 2 ? a[2].split(separator: ",").map(String.init) : HeroMotion.Clip.allCases.map(\.rawValue), side: a.count > 3 ? Float(a[3])! : -0.9)
        case "strip": try strip(a[1], a[2].split(separator: ",").map(String.init), side: a.count > 3 ? Float(a[3])! : nil, width: a.count > 4 ? Int(a[4])! : 240, near: a.count > 5)
        case "measure": measure()
        default: print("motion raw out.png [clip,...] [side]\nmotion measure\nmotion strip out.png act,... [side] [width] [near]    (upper row the poses made by code, lower row the recorded ones)")
        }
    }
    /// The clips as they were recorded, both arms, without the staff.
    static func raw(_ out: String, _ names: [String], side: Float) throws {
        let lab = try HeroLab(220, 300, meshes: [.heroLeg: HeroLab.floor]); lab.r.replace(skinned: MeshLibrary.heroSkin(Outfit())); guard let motion = HeroMotion.shipped else { return print("no moves") }
        for n in names { guard let c = HeroMotion.Clip(rawValue: n), let t = motion[c] else { print("no", n); continue }
            for i in 0..<10 {
                var k = HeroSkeleton(); k.solve(t.pose(at: t.length * Float(i) / (t.loops ? 10 : 9)), root: .identity, eyes: .zero, breath: 0); var b = k.bones; for j in [HeroJoint.staff, .lantern] { b[j.rawValue] = .translation(Vec3(0, -50, 0)) }
                for j in HeroJoint.scarfStart..<HeroJoint.count { b[j] = k[.chest] }
                lab.shoot(frames: 5) { _ in var f = HeroLab.studio(side, 5.2, 1.2, 0.80, 0.42); for (id, key) in [(SkinnedMeshID.hero, UInt64(1)), (.heroFace, UInt64(2))] { f.skinned.append(SkinnedInstance(mesh: id, bones: b, key: key, expression: .calm)) }; return f }
            }
        }
        lab.write(out, columns: 10)
    }

    /// What the game would ask of him, for both ways of moving. Every act starts with `lead` seconds of what came before.
    static func acts(_ motion: HeroMotion?) -> [HeroAct] {
        func jump(_ ahead: Float) -> HeroAct { HeroAct(name: ahead > 0 ? "leap" : "jump", length: 1.5) { t in
            let air = t >= 0 && t < 0.813, step = HeroRig.stepLength(7.6, motion), v = Vec3(0, air ? 12.2 - 30 * t : 0, -ahead); return (HeroAct.still(air ? .air : .ground, v, stride: max(t + 10, 0) * ahead / step, y: air ? 12.2 * t - 15 * t * t : 0), HeroCues()) } }
        func stop(_ from: Float, _ to: Float, _ n: String) -> HeroAct { let step = HeroRig.stepLength(max(from, to), motion); return HeroAct(name: n, length: 0.8) { t in let v = t < 0 ? from : lerp(from, to, min(t / 0.15, 1)); return (HeroAct.still(.ground, Vec3(0, 0, -v), stride: (t + 10) * max(from, to) / step), HeroCues()) } }
        return [HeroAct.run("sprint", Tuning.sprintSpeed, motion), .run("pace", Tuning.runSpeed, motion), .run("run", 7.6, motion), .run("jog", 5, motion), .run("trot", 3.4, motion), .run("walk", 2.4, motion), .run("stroll", 1.2, motion), jump(0), jump(7.6), stop(7.6, 0, "stop"), stop(0, 7.6, "start"),
                HeroAct(name: "idle", length: 3, side: -0.55) { _ in var c = HeroCues(); c.mood = .calm; return (HeroAct.still(), c) }, .gesture(.talk),
                HeroAct(name: "reach", length: 1.6) { _ in (HeroAct.still(), HeroCues()) }, HeroAct(name: "hurt", length: 0.4) { t in (t < 0 ? HeroAct.still() : HeroAct.still(.hurt, Vec3(0, 3, 5)), HeroCues()) },
                HeroAct(name: "defeated", length: 1.5) { t in (t < 0 ? HeroAct.still() : HeroAct.still(.defeated), HeroCues()) }]
    }
    /// Plays an act step by step the way the player does, cues included.
    static func play(_ act: HeroAct, _ motion: HeroMotion?, rate: Float = 60, exact: Bool = false, _ each: (Float, HeroRig, HeroRig.Situation) -> Void) {
        let rig = HeroRig(); rig.motion = motion; var n = Int((-act.lead * rate).rounded()), at = Vec3.zero, air = false, stride: Float = 10
        while Float(n) / rate < act.length + 1e-4 {
            let t = Float(n) / rate; var (s, c) = act.at(t)
            if exact { let end = s; (s, c) = act.at((Float(n) - 0.99) / rate); s.feet = end.feet }   // what holds during a step is what held when it began, so that steps of any length see the same story
            let fast = s.velocity.flat.length; if s.mode == .ground, fast >= 0.3 { if t > -act.lead + 1e-3 { stride += fast / rate / HeroRig.stepLength(fast, motion) } } else { stride = stride.rounded(.down) }; s.stride = stride
            at += s.velocity.flat / rate; s.feet += at; rig.cues = c
            if air, s.mode == .ground { rig.landed(0.76) }; air = s.mode == .air; if act.name == "reach", n == 0 { rig.reach() }; if act.name == "hurt", n == 0 { rig.hurt() }
            rig.update(s, dt: 1 / rate); each(t, rig, s); n += 1
        }
    }
    /// Whatever the player might do next, before the last thing is over. A dash hands over at running speed, as it does in the game.
    static func medley(_ motion: HeroMotion?) -> HeroAct {
        let parts: [(HeroRig.Mode, Float, HeroGesture?)] = [(.ground, 0, nil), (.ground, 7.6, nil), (.ground, 0, .talk), (.ground, 3, nil), (.air, 6, nil), (.ground, 7.6, nil), (.air, 0, nil), (.ground, 0, nil), (.ground, 5, nil), (.ground, 0, .wave), (.dash, 25, nil), (.ground, 7.6, nil), (.hurt, 5, nil), (.ground, 0, nil), (.ground, 1.2, nil), (.ground, 0, .talk)]
        return HeroAct(name: "medley", length: 16) { t in
            let u = max(t, 0) / 0.4 + 1e-3, i = Int(u), now = parts[(i * 7 + i / 16) % 16], old = parts[(max(i - 1, 0) * 7 + max(i - 1, 0) / 16) % 16], v = lerp(now.0 == .dash ? old.1 : min(old.1, 7.6), now.1, min((u - Float(i)) * 0.4 / 0.12, 1))
            var c = HeroCues(); c.gesture = now.2; return (HeroAct.still(now.0, Vec3(0, now.0 == .air ? 6 - 40 * (u - Float(i)) * 0.4 : 0, -v), stride: (max(t, 0) + 10) * 2.4), c)
        }
    }
    /// The turn of a joint against the one above it, in degrees.
    private static func bend(_ k: HeroSkeleton, _ a: HeroJoint, _ b: HeroJoint) -> Float { bend(k.bones[a.rawValue], k.bones[b.rawValue]) }
    private static func bend(_ a: simd_float4x4, _ b: simd_float4x4) -> Float { let m = simd_float3x3(a.columns.0.xyz.unit, a.columns.1.xyz.unit, a.columns.2.xyz.unit).transpose * simd_float3x3(b.columns.0.xyz.unit, b.columns.1.xyz.unit, b.columns.2.xyz.unit); return acosf(clamp((m[0][0] + m[1][1] + m[2][2] - 1) / 2, -1, 1)) * 57.296 }
    private static let watched: [(Int, Vec3)] = [(HeroJoint.head.rawValue, HeroBind.skull), (HeroJoint.chest.rawValue, HeroBind.chest), (HeroJoint.hips.rawValue, HeroBind.hips), (HeroJoint.handL.rawValue, HeroBind.grip(-1)), (HeroJoint.handR.rawValue, HeroBind.grip(1)), (HeroJoint.leg(1, 4), HeroBind.ankle), (HeroJoint.leg(-1, 4), HeroBind.side(HeroBind.ankle, -1))]
    static func path(_ act: HeroAct, _ m: HeroMotion?, rate: Float) -> [[Vec3]] {
        var out: [[Vec3]] = []; play(act, m, rate: rate, exact: true) { t, rig, s in if t >= -1e-4 { out.append(watched.map { rig.skeleton.bones[$0.0].point($0.1) - s.feet }) } }; return out
    }
    static func measure() {
        let t0 = Date(); guard let data = Media.url(HeroMotion.name).flatMap({ try? Data(contentsOf: $0) }), let motion = HeroMotion(data) else { return print("no moves") }
        print(String(format: "%d bytes, read and laid onto his joints in %.1f ms, %d poses of %d bytes", data.count, Date().timeIntervalSince(t0) * 1000, motion.tracks.values.reduce(0) { $0 + $1.frames.count }, MemoryLayout<HeroPose>.stride))
        for (n, g) in motion.gaits { print(n, String(format: "made for %.2f m/s, %.2f m a step, on the floor %.2f of a round", g.speed, g.step, g.stance)) }
        if args.contains("-v"), let d = motion[.defeat] { for (i, p) in d.frames.enumerated() { print("FALL", i, p.footR, p.footL, p.turn) } }
        for (name, m) in [("code", nil), ("recorded", motion)] as [(String, HeroMotion?)] {
            for act in acts(m) + [medley(m)] {
                var slip: Float = 0, sunk: Float = 0, last: [[Vec3]] = [], jump: Float = 0, at: [Vec3] = [], speed: [Vec3] = [], joints: [Float] = Array(repeating: 0, count: 6); let h: Float = 1 / 60, steady = act.name != "medley" && act.name != "stop" && act.name != "start"
                play(act, m) { t, rig, s in
                    let k = rig.skeleton, soles = HeroMeasure.soles.map { $0.map { k.bones[$0.0].point($0.1) } }, now = watched.map { k.bones[$0.0].point($0.1) - s.feet }
                    if s.mode == .ground, steady, t > 0.35 - act.lead { for i in 0..<2 { for j in 0..<2 { sunk = max(sunk, s.feet.y - soles[i][j].y); if !last.isEmpty, soles[i][j].y - s.feet.y < 0.004, last[i][j].y - s.feet.y < 0.004 { if args.contains("-v") { print("SLIP", name, act.name, t, i, j, soles[i][j] - s.feet, last[i][j] - s.feet, (soles[i][j] - last[i][j]).flat.length / h, s.stride) }; slip = max(slip, (soles[i][j] - last[i][j]).flat.length / h) } } } }
                    if !at.isEmpty { let v = zip(now, at).map { ($0 - $1) / h }; if !speed.isEmpty { for (a, b) in zip(v, speed) { if (a - b).length > jump { jump = (a - b).length; if args.contains("-v") { let d = zip(v, speed).map { ($0 - $1).length }; print("JUMP", name, act.name, t, jump, "part", d.firstIndex(of: d.max()!)!, s.mode, s.velocity.length) } } } }; speed = v }
                    at = now; last = soles
                    for (i, d) in [bend(k.bones[HeroJoint.arm(-1, 2)], k.bones[HeroJoint.arm(-1, 4)]), bend(k.bones[HeroJoint.arm(-1, 5)], k.bones[HeroJoint.arm(-1, 6)]), bend(k.bones[HeroJoint.leg(1, 1)], k.bones[HeroJoint.leg(1, 3)]), bend(k.bones[HeroJoint.leg(1, 3)], k.bones[HeroJoint.leg(1, 4)]), bend(k, .chest, .neck), bend(k, .hips, .chest)].enumerated() { joints[i] = max(joints[i], d); if d > 100, i == 3, args.contains("-v") { print("BEND", act.name, t, d) } }
                }
                let a = path(act, m, rate: 120), b = path(act, m, rate: 60), c = path(act, m, rate: 30); var off = Vec2.zero
                for i in 0..<min(c.count, b.count / 2, a.count / 4) { for j in watched.indices { off = Vec2(max(off.x, (a[i * 4][j] - b[i * 2][j]).length), max(off.y, (a[i * 4][j] - c[i][j]).length)) } }
                print(name.padding(toLength: 9, withPad: " ", startingAt: 0), act.name.padding(toLength: 9, withPad: " ", startingAt: 0), String(format: "slip %.3f m/s, sink %.4f | jump %5.2f m/s | elbow %3.0f wrist %3.0f knee %3.0f ankle %3.0f neck %3.0f back %3.0f | against 120 Hz: 60 %.3f, 30 %.3f m", slip, sunk, jump, joints[0], joints[1], joints[2], joints[3], joints[4], joints[5], off.x, off.y))
            }
        }
        for _ in 0..<2 { for (name, m) in [("code", nil), ("recorded", motion)] as [(String, HeroMotion?)] {
            for n in ["run", "idle"] { let act = acts(m).first { $0.name == n }!, rig = HeroRig(); rig.motion = m; var i = 0; let t = ContinuousClock().measure { while i < 6000 { let (s, c) = act.at(Float(i % 600) / 60); rig.cues = c; rig.update(s, dt: 1 / 60); i += 1 } }; print(name, n, String(format: "%.1f microseconds a frame", Double(t.components.attoseconds) / 1e12 / 6000 + Double(t.components.seconds) * 1e6 / 6000)) }
        } }
    }
    static func strip(_ out: String, _ names: [String], side: Float?, width: Int, near: Bool) throws {
        let lab = try HeroLab(width, width * 5 / 4, meshes: [.heroLeg: HeroLab.floor]); lab.r.replace(skinned: MeshLibrary.heroSkin(Outfit())); let shots = 10
        for n in names { for motion in [nil, HeroMotion.shipped] {
            guard let act = acts(motion).first(where: { $0.name == n }) else { print("no", n); continue }
            let loops = ["run", "jog", "trot", "walk", "stroll"].contains(n); var next = 0, last: FrameScene?
            play(act, motion) { t, rig, s in
                var f = HeroLab.studio(side ?? act.side, near ? 3.4 : 5.4, 1.2, near ? 1.05 : 0.86, near ? 0.32 : 0.46); rig.emit(into: &f, opacity: 1, near: true)
                f.camera.position += s.feet; f.camera.target += s.feet; f.focus = s.feet.flat; for i in f.instances.indices { f.instances[i].transform = .translation(s.feet.flat) * f.instances[i].transform }
                if next < shots, t >= act.length * Float(next) / Float(loops ? shots : shots - 1) - 1e-3 { let prior = last ?? f; lab.shoot(frames: 6) { $0 < 5 ? prior : f }; next += 1 }
                last = f
            }
        } }
        lab.write(out, columns: shots)
    }
}
