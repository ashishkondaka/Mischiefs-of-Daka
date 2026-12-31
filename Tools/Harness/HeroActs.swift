import Foundation
import simd

/// Little scripted turns for the hero lab: what the player would report at a moment, and which moments to photograph.
struct HeroAct {
    var name: String, length: Float, lead: Float = 0.6, side: Float = -0.95
    var at: (Float) -> (HeroRig.Situation, HeroCues)

    static func still(_ mode: HeroRig.Mode = .ground, _ v: Vec3 = .zero, stride: Float = 0, y: Float = 0) -> HeroRig.Situation {
        HeroRig.Situation(mode: mode, feet: Vec3(0, y, 0), yaw: 0, velocity: v, stride: stride, skidding: false, charge: 0, blowing: false, hovering: false, grounded: mode != .air && mode != .wall && mode != .dash)
    }
    static func run(_ name: String, _ speed: Float, _ motion: HeroMotion? = .shipped) -> HeroAct {
        let step = HeroRig.stepLength(speed, motion); return HeroAct(name: name, length: 2 * step / speed) { t in (still(.ground, Vec3(0, 0, -speed), stride: (t + 10) * speed / step), HeroCues()) }
    }
    static func blow(_ name: String, _ move: PlayerAction.Move, _ seconds: Float, _ hit: Float, air: Bool = false) -> HeroAct {
        HeroAct(name: name, length: seconds) { t in
            var c = HeroCues(); if t >= 0 { c.action.move = move; c.action.phase = min(t / seconds, 1); c.action.duration = seconds; c.action.strikeAt = hit / seconds; c.action.struck = t >= hit }
            return (still(air ? .air : .ground, air ? Vec3(0, move == .slam ? -14 : -1, 0) : .zero), c)
        }
    }
    static func gesture(_ g: HeroGesture, _ m: SpeakerMood? = nil) -> HeroAct { HeroAct(name: "\(g)", length: 1.6, side: -0.55) { t in var c = HeroCues(); if t >= 0 { c.gesture = g; c.mood = m }; return (still(), c) } }

    static let sets: [String: [HeroAct]] = [
        "move": [run("run", 7.6), run("walk", 2.4),
                 HeroAct(name: "jump", length: 1.0) { t in let v = 12.2 - 30 * max(t, 0); return (t < 0 || v < -12.2 ? still() : still(.air, Vec3(0, v, -4), y: max(12.2 * t - 15 * t * t, 0) * 0.35), HeroCues()) },
                 HeroAct(name: "dash", length: 0.3) { t in (t < 0 ? still(.ground, Vec3(0, 0, -7), stride: t * 6 + 20) : still(.dash, Vec3(0, 0, -25)), HeroCues()) },
                 HeroAct(name: "wall", length: 0.8) { t in (t < 0 ? still(.air, Vec3(0, 4, -4)) : still(.wall, Vec3(0, -2, 0)), HeroCues()) }],
        "chain": [blow("one", .chain(0), 0.32, 0.07), blow("two", .chain(1), 0.32, 0.07), blow("three", .chain(2), 0.34, 0.08), blow("finish", .chain(3), 0.5, 0.13), blow("launch", .launcher, 0.46, 0.10)],
        "blows": [blow("counter", .counter, 0.42, 0.05), blow("riposte", .riposte, 0.46, 0.09), blow("spin", .bigSpin, 0.62, 0.12), blow("through", .throughStrike, 0.4, 0.2), blow("flare", .flare, 0.95, 0.42)],
        "air": [blow("aerial", .aerial(0), 0.38, 0.08, air: true), blow("over", .aerial(1), 0.38, 0.08, air: true), blow("slam", .slam, 0.5, 2, air: true), blow("down", .slam, 0.24, 0),
                HeroAct(name: "charge", length: 0.7) { t in var s = still(); s.charge = clamp(t / 0.5, 0, 1); return (s, HeroCues()) }],
        "tools": [HeroAct(name: "throw", length: 0.45) { t in var c = HeroCues(); c.tool = .emberToss; c.toolCharge = t < 0 ? 1 : 0.1 + t * 0.5; return (still(), c) },
                  HeroAct(name: "bellows", length: 0.6) { t in var s = still(), c = HeroCues(); c.tool = .gustBellows; s.blowing = t > -0.3; return (s, c) },
                  HeroAct(name: "hurt", length: 0.4) { t in (t < 0 ? still() : still(.hurt, Vec3(0, 3, 5)), HeroCues()) },
                  HeroAct(name: "defeated", length: 0.8) { t in (t < 0 ? still() : still(.defeated), HeroCues()) }, HeroAct(name: "victory", length: 2.7) { _ in (still(.victory), HeroCues()) }],
        "gestures": [gesture(.wave, .cheeky), gesture(.kneel, .sad), gesture(.offerLantern, .proud), gesture(.lookUp), gesture(.laugh, .happy)],
        "feelings": [gesture(.sad, .sad), gesture(.holdAloft, .happy), gesture(.shiver, .afraid), gesture(.talk),
                     HeroAct(name: "guard", length: 1) { _ in var c = HeroCues(); c.action.target = Vec3(0, 0.8, -3); return (still(), c) }],
        "idle": [HeroAct(name: "idle", length: 17, side: -0.55) { _ in (still(), HeroCues()) }, HeroAct(name: "later", length: 17, lead: 17, side: -0.55) { _ in (still(), HeroCues()) }]]
}

/// Runs through his moves without drawing and measures what a picture hides.
struct HeroMeasure {
    var slip: Float = 0, sunk: Float = 0, grip: Float = 0, finger: Float = 0, lowest: Float = 0
    var poses: [[simd_float4x4]] = []

    /// Sole of one foot, heel and ball, in the bind pose.
    static let soles: [[(Int, Vec3)]] = [Float(1), -1].map { s in [(HeroJoint.leg(s, 4), Vec3(0.0855 * s, 0, 0.030)), (HeroJoint.leg(s, 4), Vec3(0.0855 * s, 0, -0.080))] }

    init(_ act: HeroAct, cut: Cut = .jacket, keep: Int = 6) {
        let rig = HeroRig(), h: Float = 1 / 60; var t = -act.lead, at = Vec3.zero, last: [[Vec3]] = [], n = 0
        while t < act.length {
            var (s, c) = act.at(t); c.outfit.cut = cut; at += s.velocity.flat * h; s.feet += at; rig.cues = c; rig.update(s, dt: h); t += h; n += 1
            let k = rig.skeleton, floor = s.feet.y
            let up = k[.staff].direction(.up).unit, on = k[.staff].point(HeroBind.staff), hand = k[.handR].point(HeroBind.grip(1)) - on
            grip = max(grip, (hand - up * simd_dot(hand, up)).length)
            for f in 0..<4 {                                                                   // the last joint of every finger lies on the wood
                let p = k.bones[HeroJoint.finger(1, f, 2)].point(lerp(HeroBind.fingerJoint(1, f, 2), HeroBind.fingerJoint(1, f, 3), 0.5)) - on; finger = max(finger, (p - up * simd_dot(p, up)).length)
            }
            let now = Self.soles.map { $0.map { k.bones[$0.0].point($0.1) } }
            if s.mode == .ground { for i in 0..<2 {
                for j in 0..<2 { sunk = max(sunk, floor - now[i][j].y) }
                if !last.isEmpty, t > 0.1 - act.lead { for j in 0..<2 where now[i][j].y - floor < 0.004 && last[i][j].y - floor < 0.004 { slip = max(slip, (now[i][j] - last[i][j]).flat.length / h) } }
            } }
            last = now; if t > 0, n % max(1, Int(act.length / h) / keep) == 0 { poses.append(k.bones) }
        }
    }

    /// How far neighbouring points are pulled apart in these poses: the length of every edge against its length in the bind pose, at the 99.9th percentile and at worst, and the worst spot.
    static func stretch(_ m: SkinnedMesh, _ poses: [[simd_float4x4]], shortest: Float = 0.006) -> (most: Float, worst: Float, at: Vec3, parts: [Int: Float]) {
        let cloth = HeroJoint.skirt.rawValue, i = m.mesh.indices, p = m.mesh.vertices.map { $0.position.xyz }; var edges: [(Int, Int)] = []
        for t in stride(from: 0, to: i.count, by: 3) { for (a, b) in [(0, 1), (1, 2), (2, 0)] {
            let x = Int(i[t + a]), y = Int(i[t + b]); if x < y, simd_distance(p[x], p[y]) > shortest, m.skin[x].joints.max() < UInt8(cloth), m.skin[y].joints.max() < UInt8(cloth) { edges.append((x, y)) }
        } }
        var all: [Float] = [], worst: Float = 0, at = Vec3.zero, parts: [Int: Float] = [:]; all.reserveCapacity(edges.count * poses.count)
        for bones in poses {
            let q = zip(p, m.skin).map { p, s in (0..<4).reduce(Vec3.zero) { $0 + bones[Int(s.joints[$1])].point(p) * s.weights[$1] } }
            for (a, b) in edges { let r = simd_distance(q[a], q[b]) / simd_distance(p[a], p[b]); all.append(r); if r > 1.6 { parts[Int(m.skin[a].joints[0]), default: 0] = max(parts[Int(m.skin[a].joints[0])] ?? 0, r) }; if r > worst { worst = r; at = p[a] } }
        }
        all.sort(); return (all.isEmpty ? 1 : all[Int(Float(all.count - 1) * 0.999)], worst, at, parts)
    }
}
