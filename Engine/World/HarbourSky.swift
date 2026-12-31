import Foundation
import simd

/// What hangs, floats and grows around the harbour. Comes last, so that things on the ground never rest on a ship.
extension LevelCliffs {
    static func moorings(_ d: inout SkyRegionDraft) {
        d.kit.moored(Vec3(108.4, 14, -481.6), yaw: 0, posts: [Vec3(101, 14.5, -486.8), Vec3(101, 14.5, -476.4)])
        d.kit.moored(Vec3(118, 27, -520), yaw: -0.5, scale: 1.3, posts: [Vec3(103.4, 25, -499.6)], tint: Vec3(1.06, 0.95, 0.85))
        d.kit.moored(Vec3(28, 27, -486), yaw: 0.9, scale: 1.05, tint: Vec3(0.88, 0.96, 1.08))
        d.kit.moored(Vec3(50, 41, -650), yaw: .pi / 2 + 0.05, scale: 1.1, posts: [Vec3(46, 41.4, -642), Vec3(57, 41.2, -641.6)], tint: Vec3(1.0, 0.92, 0.80))
        d.kit.moored(Vec3(214, 40, -556), yaw: 0.4, posts: [Vec3(207, 42, -575)])
        d.kit.moored(Vec3(97.6, 47, -684), yaw: 0.1, scale: 1.1, tint: Vec3(0.82, 0.80, 0.86)); d.kit.moored(Vec3(-92, 47, -640), yaw: 1.1, scale: 1.15, tint: Vec3(0.95, 1.0, 1.05))
        // Skiffs that ride at their ropes.
        for (p, yaw) in [(Vec3(66, 12.6, -467), Float(1.5)), (Vec3(56.4, 13, -489.6), 0.1), (Vec3(92, 24.6, -575.6), 1.4), (Vec3(155, 25, -559), 0.4), (Vec3(201, 34, -552), 0), (Vec3(-30, 15, -484), 1.2)] {
            d.platform(.skiff, p, p + Vec3(0.12, 0.34, 0), period: 4.6, phase: p.x, yaw: yaw)
        }
    }

    static func backdrop(_ d: inout SkyRegionDraft) {
        d.cloudSea(min: Vec2(-215, -760), max: Vec2(300, -455), y: -14...(-6), count: 150, scale: 9...18, tint: Vec3(0.36, 0.35, 0.38))
        // Bare stacks out in the cloud, some with a hut and a lamp.
        let far: [(Vec3, Float, Bool)] = [(Vec3(10, 30, -535), 4.5, true), (Vec3(-20, 27, -556), 3, false), (Vec3(118, 13, -478), 3, false), (Vec3(150, 34, -515), 3.4, true), (Vec3(-120, 34, -505), 6, true), (Vec3(-145, 50, -560), 7, false), (Vec3(-60, 36, -640), 4, false),
                                          (Vec3(20, 48, -694), 5, true), (Vec3(-40, 58, -705), 6, false), (Vec3(-120, 60, -690), 7, false), (Vec3(170, 52, -650), 6, true), (Vec3(135, 58, -690), 6, false), (Vec3(240, 46, -600), 7, true), (Vec3(250, 30, -520), 6, false), (Vec3(225, 12, -478), 4, false), (Vec3(110, 36, -590), 3.4, false), (Vec3(150, 20, -585), 3, false), (Vec3(35, 12, -470), 2.6, false)]
        for (i, (c, r, hut)) in far.enumerated() {
            d.kit.stack(c, radius: Vec2(r, r * 0.85) * 0.6, column: r > 3.2 ? 1.5 : 1.0, skirt: r * 1.4, ragged: hut ? 0.8 : 6, hollow: false)
            if hut { d.kit.prop(.sailLoft, .trs(c + Vec3(0, -0.4, 0), yaw: yawOf(Vec3(60, 0, -560) - c), scale: Vec3(repeating: 1.1)), tint: Vec3(0.9, 0.95, 1)) }
            else if i % 2 == 0, r > 3 { d.kit.prop(.mooringMast, .trs(c - Vec3(0, 1, 0), yaw: 0.3)) }
        }
        // Ships under way: slow, huge, never in reach.
        for (a, b, period, mesh) in [(Vec3(-30, 60, -530), Vec3(-20, 66, -700), Float(170), MeshID.greatShip), (Vec3(236, 60, -690), Vec3(240, 48, -500), 180, .greatShip), (Vec3(20, 9, -474), Vec3(-60, 7, -468), 90, .skiff), (Vec3(30, 32, -580), Vec3(110, 34, -596), 80, .skiff), (Vec3(-150, 30, -540), Vec3(-130, 34, -480), 85, .skiff)] {
            d.platform(mesh, a, b, period: period, phase: 0.3, yaw: yawOf(b - a))
        }
    }

    static func plant(_ d: inout SkyRegionDraft) {
        let dry: (Vec3, inout SeededRandom) -> Vec3 = { _, r in Vec3(0.95, 0.85, 0.72) * r.range(0.8, 1.05) }
        d.kit.grass(on: ternTable, count: 15000, height: 0.10...0.24)
        for (i, n) in [(gullRock, 7000), (halfway, 4200), (ropeRock, 3600), (lampRock, 6500), (town, 1800)] { d.kit.grass(on: i, count: n, height: 0.16...0.44) }
        for (i, n) in [(gullRock, 60), (halfway, 26), (ropeRock, 22), (lampRock, 34), (ternTable, 30), (town, 8)] { d.kit.scatter([.tallGrassClump, .fern, .rockSmall], count: n, on: i, spacing: 0.9, edgeGap: 0.7, cluster: 0.5, scale: 0.7...1.2, tint: dry) }
    }
}
