import Foundation
import simd

/// The places of Galehitch in the order one comes through them. Things are set down before the houses, so nothing lands on a roof.
extension LevelCliffs {
    private static func arc(_ a: Vec3, _ b: Vec3, peak: Float) -> [Vec3] { [Float(0.35), 0.5, 0.65].map { t in lerp(a, b, t) + Vec3(0, peak * 4 * t * (1 - t), 0) } }
    /// Glimmers in a line through the air: the way a glide wants to take.
    private static func thread(_ d: inout SkyRegionDraft, _ a: Vec3, _ b: Vec3, _ n: Int) { for i in 0..<n { d.pickup(.glimmer, lerp(a, b, (Float(i) + 0.5) / Float(n))) } }
    private static func along(_ d: inout SkyRegionDraft, _ r: RideRoad, every gap: Float) { for p in r.points(every: gap).dropFirst().dropLast() { d.pickup(.glimmer, p + Vec3(0, 0.95, 0)) } }
    /// Poles with streamers beside a wind lane, on whatever ground is there.
    private static func streamers(_ d: inout SkyRegionDraft, _ spots: [Vec3], toward f: Vec3) { for p in spots { d.kit.fit(.laneStreamer, p, yaw: yawOf(f) + .pi / 2) } }

    // MARK: The quay: arrive between moored ships

    static func buildQuay(_ d: inout SkyRegionDraft) {
        d.kit.ropeBridge(from: Vec3(80, 14, -465.4), to: Vec3(80, 14, -469.9), width: 3, sag: 0.1)
        d.step(.walk, Anchor.grottoToCliffs); d.step(.walk, Vec3(80, 14, -465)); d.walk([Vec2(80, -471.4)])
        d.checkpoint(checkpointBase, post: Vec2(77, -473.6), stand: Vec2(79.2, -473.4), facing: Vec2(80, -490))
        d.walk([Vec2(80, -477.6), Vec2(80, -483), Vec2(80, -489.4), Vec2(80, -496), Vec2(79, -501.6)])
        d.enemy(.gloamb, at: Vec2(92, -487), leash: 6)
        d.glimmers(from: Vec2(84, -486.4), to: Vec2(96, -486.4), count: 5); d.glimmers(from: Vec2(66, -489.6), to: Vec2(70, -487.6), count: 3)

        let k: Float = 15
        d.kit.fit(.harbourCrane, Vec3(97, 14, -489), yaw: 2.5); d.kit.fit(.mooringMast, Vec3(99.6, 14, -472), yaw: 0.4)
        d.kit.fit(.cargoPile, Vec3(88.6, 14, -471.8), yaw: 0.6); d.kit.fit(.cargoPile, Vec3(72.4, 14, -490.2), yaw: 2.4, tint: Vec3(0.9, 0.95, 1.1)); d.kit.fit(.netRack, Vec3(65.4, 14, -491.4), yaw: .pi)
        d.kit.fit(.wickerPots, Vec3(91.4, 14, -490.8), yaw: 0.3); d.kit.fit(.harbourWinch, Vec3(60, 14, -487.6), yaw: .pi / 2); d.kit.fit(.ropeCoil, Vec3(62, 14, -489.6)); d.kit.fit(.fogBell, Vec3(70.4, 14, -471.4), yaw: 2.8)
        for (p, q) in [(Vec2(75.4, -479.6), Vec2(80, -479)), (Vec2(84.6, -479.6), Vec2(80, -479)), (Vec2(75.4, -490.6), Vec2(79, -490)), (Vec2(84.6, -490.6), Vec2(81, -490)), (Vec2(97, -479), Vec2(103, -481))] { d.kit.dockLamp(p, toward: q, below: k) }
        for p in [Vec2(59, -472), Vec2(59, -477), Vec2(59, -484.4), Vec2(101, -486.8), Vec2(101, -476.4)] { d.kit.bollard(p) }
        d.kit.railing(Vec3(82.4, 14, -469.8), Vec3(101.6, 14, -469.8)); d.kit.railing(Vec3(77.6, 14, -469.8), Vec3(58.6, 14, -469.8)); d.kit.railing(Vec3(85, 14, -492.2), Vec3(101.6, 14, -492.2)); d.kit.railing(Vec3(58.6, 14, -492.2), Vec3(75, 14, -492.2))
        d.kit.fit(.gangplank, Vec3(104.2, 14.02, -482.4), yaw: .pi / 2); d.pickup(.petal, Vec3(107.8, 15, -484))
        let a = d.pole(Vec2(75.6, -486), height: 6.2), b = d.pole(Vec2(84.4, -486), height: 6.2)
        d.pennants(from: a, to: b, sag: 0.8, colors: flags)
    }

    // MARK: The town and Hesper's sail floor: wake the hoist, earn the skiff

    static func buildSailFloor(_ d: inout SkyRegionDraft) {
        d.walk([Vec2(73.4, -504.8), Vec2(67.2, -506.6), Vec2(62, -507.4)])
        d.object(.pinwheel(group: hoistGroup), at: Vec2(61.4, -504.8), yaw: yawOf(Vec3(0.6, 0, -2.6)))
        let a = Vec3(57.4, 16.1, -508), b = Vec3(57.4, 20.5, -508), hoist = d.platform(.liftCage, a, b, period: 9, group: hoistGroup)
        d.step(.waitFor(platformID: hoist), a); d.step(.ride(platformID: hoist), b); d.step(.jump, Vec3(53.6, 20.5, -508)); d.walk([Vec2(51, -508.8)])
        d.pickup(.glimmer, lerp(a, b, 0.5) + Vec3(0, 1, 0))
        d.kit.rideStand(.skiff, at: Vec2(50.6, -511.5), yaw: .pi, gift: true)
        d.glimmers(from: Vec2(92, -501), to: Vec2(98, -503), count: 3); d.glimmers(from: Vec2(84, -518), to: Vec2(87, -517), count: 2)
        d.pickup(.petal, at: Vec2(55.6, -516))

        // Gallows of the hoist.
        var m = MeshBuilder(); let beam = MeshBuilder.Paint(Tar.beam, .wood)
        for z in [Float(-1.9), 1.9] { m.strut(Vec3(59.4, 15.6, -508 + z), Vec3(59.4, 26, -508 + z), 0.28, beam); m.strut(Vec3(59.4, 23, -508 + z), Vec3(56.4, 26, -508 + z), 0.16, beam); m.strut(Vec3(59.6, 26, -508 + z), Vec3(55, 26, -508 + z), 0.26, beam); d.kit.blocker(Vec3(59.4, 16, -508 + z), bottom: 0.2, top: 0.2, height: 9) }
        m.strut(Vec3(57.4, 26, -510.2), Vec3(57.4, 26, -505.8), 0.24, beam); m.ring(0.7, 0.12, segments: 18, sides: 6, Tar.brassy, .translation(Vec3(57.4, 25.3, -508))); m.hangingLamp(Vec3(57.4, 25.8, -506.2), 1.4)
        d.kit.addVisual(m.mesh); d.kit.light(Vec3(57.4, 24.8, -506.4), radius: 8, color: Vec3(2.4, 1.3, 0.5))

        // Up there: cloth on the floor's edge, and a wedge that points down the wind.
        d.kit.awning(Vec3(54.6, 24.6, -516.8), Vec3(47.4, 25.2, -516.8), Vec3(47.4, 24.0, -512.9), Vec3(54.6, 23.6, -512.9), seed: 31, foot: 20.5)
        d.kit.fit(.sailRolls, Vec3(53.8, 20.5, -515.4), yaw: 0.1); d.kit.fit(.ropeCoil, Vec3(48.6, 20.5, -516)); d.kit.dockLamp(Vec2(54.4, -504), toward: Vec2(51, -506), below: 21)
        d.kit.railing(Vec3(55, 20.5, -503), Vec3(50, 20.5, -503))
        d.kit.ramp(at: Vec3(46.6, 20.5, -512.9), yaw: .pi / 2, length: 4, height: 1.0, width: 4)
        d.kit.windLane([Vec3(43, 21.8, -513), Vec3(18, 21.4, -514), Vec3(-6, 20.4, -512), Vec3(-26, 18.8, -510)], speed: 9)
        streamers(&d, [Vec3(42.8, 20.5, -515.8), Vec3(42.8, 20.5, -510.6)], toward: Vec3(-1, 0, 0))
        for (i, x) in [Float(26), 8, -8].enumerated() { d.kit.prop(.laneKite, .trs(Vec3(x, 24 - Float(i) * 0.6, -508.6 - Float(i % 2) * 9.6), yaw: .pi)) }
        thread(&d, Vec3(34, 21.6, -513.4), Vec3(-6, 20.4, -512), 7); d.kit.stuntRing(2950, at: Vec3(6, 21.6, -513.4), yaw: .pi / 2, radius: 2.6)

        // Town.
        let t: Float = 17
        d.kit.house(.sailLoft, Vec2(61.4, -514.8), facing: Vec2(62.4, -506), below: t); d.kit.house(.chandlery, Vec2(71, -517), facing: Vec2(72, -508), below: t, tint: Vec3(1.05, 0.96, 0.86))
        d.kit.house(.lodgingHouse, Vec2(91, -516.6), facing: Vec2(89, -508), below: t); d.kit.house(.harbourHouse, Vec2(98.4, -515), facing: Vec2(96, -507), below: t, tint: Vec3(0.92, 0.98, 1.05))
        d.kit.house(.canvasHouse, Vec2(68.6, -498.6), facing: Vec2(74, -503.6), below: t); d.kit.house(.harbourHouse, Vec2(92.6, -497.6), facing: Vec2(90, -505), below: t, scale: 0.9, tint: Vec3(1.08, 0.95, 0.88))
        d.kit.fit(.mooringMast, Vec3(103.4, 16, -499.6), yaw: 1.1); d.kit.fit(.cargoPile, Vec3(65.6, 16, -511.4), yaw: 1.2); d.kit.fit(.netRack, Vec3(87, 16, -496.6), yaw: 0.1)
        for (p, q) in [(Vec2(76.6, -500.6), Vec2(79, -502)), (Vec2(83.6, -512.4), Vec2(81, -511)), (Vec2(64.6, -503.4), Vec2(64, -506)), (Vec2(100.6, -504.6), Vec2(100, -508)), (Vec2(76.4, -512.6), Vec2(79, -511))] { d.kit.dockLamp(p, toward: q, below: t) }
        let a1 = Vec3(61.4, 24.2, -511), b1 = d.pole(Vec2(76.4, -516.2), height: 6), c1 = Vec3(92.6, 23.4, -515), e1 = Vec3(103.4, 25, -499.6)
        d.pennants(from: a1, to: b1, sag: 1.0, colors: flags); d.pennants(from: b1, to: c1, sag: 1.4, colors: flags); d.pennants(from: c1, to: e1, sag: 2, colors: flags)
    }

    // MARK: Salt Table: a white floor to race over

    static func buildSalt(_ d: inout SkyRegionDraft) {
        d.drive(westPier); d.drive(saltRun)
        along(&d, westPier, every: 9)
        d.kit.boostStrip(at: d.kit.on(saltRun.line[7].xz), yaw: yawOf(saltRun.line[9] - saltRun.line[6]))
        d.enemy(.gloamb, at: Vec2(-46, -497), leash: 7); d.enemy(.gloamb, at: Vec2(-61, -519), leash: 7, as: .lidling)
        // A line of buoys to weave through, a jump, and a mark to land on.
        for i in 0..<6 { let p = Vec2(-34 - Float(i) * 7, i % 2 == 0 ? -519.4 : -515.6); d.kit.prop(.regattaBuoy, .trs(Vec3(p.x, 19.7, p.y), yaw: .pi)); d.pickup(.glimmer, at: p + Vec2(0, i % 2 == 0 ? 3.4 : -3.4)) }
        d.kit.ramp(at: d.kit.on(-40, -494.4), yaw: .pi / 2, length: 5, height: 1.5, width: 4.4); d.kit.stuntLanding(2960, at: d.kit.on(-60, -494.4), radius: 2.8)
        thread(&d, Vec3(-46, 19.6, -494.4), Vec3(-57, 18.4, -494.4), 4)
        for (p, y, s) in [(Vec2(-24, -489.6), Float(0.3), Float(1.5)), (Vec2(-69, -492), 1.7, 1.9), (Vec2(-78, -518.6), 2.6, 1.6), (Vec2(-36, -526), 0.8, 1.2)] { d.kit.fit(.galeRock, d.kit.on(p, lift: -0.2), yaw: y, scale: s) }
        d.kit.fit(.wreckRibs, d.kit.on(-52, -524.2, lift: -0.5), yaw: 1.3); d.pickup(.petal, d.kit.on(-52, -524.2) + Vec3(0, 1.2, 0))
        d.kit.fit(.ternPosts, d.kit.on(-28, -494)); d.kit.fit(.ternPosts, d.kit.on(-74, -501)); d.kit.fit(.wickerPots, d.kit.on(-26, -497), yaw: 1); d.kit.fit(.windsock, d.kit.on(-20.4, -505.4))
        for (x, z) in [(Float(-44), Float(-512.6)), (-45.6, -513.4), (-43, -514.6), (-66, -498.6), (-67.4, -499.6)] { d.kit.prop(.ternStanding, .trs(d.kit.on(x, z), yaw: x * z)) }
        d.drive(gullRoad); along(&d, gullRoad, every: 9)
    }

    // MARK: Gull Rock: the ship that did not make it. In through the breach, up through the deck, a chest on the cabin roof

    static func buildWreck(_ d: inout SkyRegionDraft) {
        let ship = simd_float4x4.trs(Vec3(-78, 20.5, -590), yaw: -.pi / 2); func at(_ x: Float, _ y: Float, _ z: Float) -> Vec3 { ship.point(Vec3(x, y, z)) }       // bow to the east, breach to the south
        d.walk([Vec2(-83, -577)]); d.checkpoint(checkpointBase + 1, post: Vec2(-86.6, -576.4), stand: Vec2(-84.4, -576.8), facing: Vec2(-78, -588))
        d.walk([Vec2(-79.4, -582.4)])
        d.enemy(.gloamb, at: Vec2(-70, -581), leash: 6); d.enemy(.gloamb, at: Vec2(-92, -583), leash: 6); d.enemy(.thornback, at: Vec2(-66, -598), leash: 5); d.enemy(.wispmoth, at: Vec2(-90, -596), lift: 2, as: .drizzle)
        d.glimmers(from: Vec2(-66, -580), to: Vec2(-58, -585), count: 4); d.glimmers(from: Vec2(-94, -588), to: Vec2(-94, -594), count: 3)
        for (id, z) in [(MeshID.wreckBow, Float(-6)), (.wreckMiddle, 0), (.wreckStern, 6)] { d.kit.fit(id, ship * .translation(Vec3(0, 0, z))) }
        d.step(.walk, at(3.7, 0, 0)); d.step(.jump, at(2.0, 0.06, 0.1)); d.step(.jump, at(0.55, 1.06, 0.2)); d.step(.jump, at(-1.5, 2.7, 0)); d.step(.walk, at(-1.3, 2.7, 2.9)); d.step(.doubleJump, at(-0.3, 4.76, 4.8))
        d.object(.chest(.burstSeed), floating: at(0, 4.76, 6.6), yaw: yawOf(at(0, 0, 4) - at(0, 0, 6.6))); d.kit.keepOut.append(Vec3(-78, -590, 9))
        d.pickup(.glimmer, at(-1.5, 3.7, 1.4)); for z in [Float(-3.2), -5, -7] { d.pickup(.glimmer, at(-0.9, 3.6, z)) }; for z in [Float(-2.4), 2.6] { d.pickup(.glimmer, at(-0.4, 1.0, z)) }
        d.step(.jump, d.kit.on(at(-5.4, 0, 5.2).xz)); d.walk([Vec2(-76, -598.6), Vec2(-69, -599.6), Vec2(-63.4, -596)])

        // What the storm left around her.
        d.kit.fit(.wreckCanopy, d.kit.on(-70, -599.6, lift: -0.1), yaw: 1.45); d.kit.fit(.wreckScrew, d.kit.on(-97, -590, lift: -0.2), yaw: 1.2, scale: 1.2); d.kit.fit(.wreckMast, d.kit.on(-64, -575.4), yaw: 0.5)
        for (p, s) in [(Vec2(-60, -579), Float(1.3)), (Vec2(-98, -581), 1.6), (Vec2(-88, -603), 1.4)] { d.kit.fit(.galeRock, d.kit.on(p, lift: -0.15), yaw: p.x, scale: s) }
        d.kit.dockLamp(Vec2(-81.6, -583.8), toward: Vec2(-79, -586), below: 22, glow: 1.2); d.kit.light(at(0, 1.8, -1.5), radius: 7, color: Vec3(2.2, 1.2, 0.45)); d.kit.light(at(0, 6.6, 6), radius: 7, color: Vec3(2.4, 1.3, 0.5))
        for p in [Vec3(-86, 25.5, -579), Vec3(-72, 25.5, -580), Vec3(-70, 25, -601), Vec3(-90, 25, -600)] { d.kit.light(p, radius: 17, color: Vec3(2.3, 2.2, 2.2)) }          // the light rock above keeps the sun off
        d.kit.fit(.canvasHouse, d.kit.on(-60, -601), yaw: 2.4, scale: 0.8)
        // Off the beach, down the wind to the salt.
        d.kit.windLane([Vec3(-70, 22, -571), Vec3(-68, 21.6, -556), Vec3(-64, 20.6, -541), Vec3(-60, 19.4, -528)], speed: 9)
        thread(&d, Vec3(-69, 22, -566), Vec3(-62, 20.4, -534), 5); d.kit.prop(.laneKite, .trs(Vec3(-61.6, 25, -550), yaw: -.pi / 2)); d.kit.prop(.laneKite, .trs(Vec3(-71, 26, -561), yaw: -.pi / 2))
        streamers(&d, [d.kit.on(-73.6, -572.4), d.kit.on(-66.6, -572.4)], toward: Vec3(0.1, 0, 1))
    }

    // MARK: Halfway Rock: roads meet under a crooked mast

    static func buildHalfway(_ d: inout SkyRegionDraft) {
        d.drive(northRoad); along(&d, northRoad, every: 13)
        d.drive(RideRoad(line: [Vec3(58.5, 24.6, -561), Vec3(72, 24.6, -561.8), Vec3(84.5, 24.64, -561.3)], width: 6), every: 8)
        d.enemy(.gloamb, at: Vec2(80, -556.4), leash: 5); d.enemy(.wispmoth, at: Vec2(82, -567), lift: 2)
        d.kit.fit(.canvasHouse, d.kit.on(63, -570), yaw: 2.7); d.kit.fit(.mooringMast, d.kit.on(77.6, -569), yaw: 0.6); d.kit.fit(.cargoPile, d.kit.on(68.6, -570.4), yaw: 0.4)
        d.kit.dockLamp(Vec2(67.4, -557), toward: Vec2(70, -559), below: 28); d.kit.dockLamp(Vec2(76.6, -557), toward: Vec2(74, -559), below: 28)
        along(&d, shortcut, every: 9)
        for i in [18, 44, 70] where i < northRoad.line.count { let p = northRoad.line[i], r = northRoad.right(at: i); d.kit.prop(.ternGliding, .trs(p + r * 5 + Vec3(0, 4, 0), yaw: Float(i))) }
        d.kit.boostStrip(at: d.kit.on(northRoad.line[northRoad.line.count / 2 + 12].xz), yaw: yawOf(northRoad.line[northRoad.line.count / 2 + 14] - northRoad.line[northRoad.line.count / 2 + 11]))
        d.kit.roadside(northRoad, [.rockSmall, .tallGrassClump, .fern], every: 4)
        for (i, u) in [Float(0.22), 0.5, 0.8].enumerated() {                      // pass under stone, now on one side of the drop, now on the other
            let k = Int(u * Float(northRoad.line.count)), p = northRoad.line[k], s: Float = i % 2 == 0 ? 1 : -1
            d.kit.stack(p + northRoad.right(at: k) * (s * 9) + Vec3(0, 3 + Float(i) * 2, 0), radius: Vec2(2, 2), column: 1.2, skirt: 2, ragged: 3, hollow: false)
        }
    }

    // MARK: Breakers' yard: blast the rockfall, wake the pinwheel, ride the harbour lift

    static func buildYard(_ d: inout SkyRegionDraft) {
        d.drive(yardPier); along(&d, yardPier, every: 11)
        let gap = Vec2(166.2, -547.6)
        for (z, size) in [(Float(3.2), Vec2(1.5, 1.2)), (6.6, Vec2(1.6, 2.4)), (-3.2, Vec2(1.5, 1.2)), (-6.6, Vec2(1.6, 2.4))] {
            d.kit.stack(Vec3(gap.x + (abs(z) > 5 ? 0.4 : 0), 31.1 + abs(z) * 0.35, gap.y + z), radius: size, foot: 26, column: 0.62, skirt: 0.01, ragged: 2.6, hollow: false, tint: Vec3(1.1, 1.06, 1.0))
            d.kit.keepOut.append(Vec3(gap.x, gap.y + z, 2.4))
        }
        d.object(.crackedRock, at: gap, clear: 2.2)
        d.walk([Vec2(163, -547.4), Vec2(170, -547.8)])
        d.enemy(.thornback, at: Vec2(162.4, -551), leash: 4, as: .stovegut); d.enemy(.gloamb, at: Vec2(171, -543.6), leash: 5)
        d.glimmers(from: Vec2(170, -553.6), to: Vec2(174, -555), count: 3)
        let stop = Vec2(173.4, -547.8), wheel = Vec2(175.2, -545.8), bay = Vec3(180.4, 27, -552.6), top = Vec3(180.4, 36.5, -552.6)
        d.object(.pinwheel(group: liftGroup), at: wheel, yaw: yawOf(Vec3(stop.x - wheel.x, 0, stop.y - wheel.y))); d.walk([stop])
        let lift = d.platform(.liftCage, bay, top, period: 11, group: liftGroup)
        d.walk([Vec2(176, -551.4), Vec2(177.4, -552.6)]); d.step(.waitFor(platformID: lift), bay); d.step(.ride(platformID: lift), top); d.step(.jump, d.kit.on(184, -557.6))
        for h in [Float(2.5), 5, 7.5] { d.pickup(.glimmer, bay + Vec3(0, h, 0)) }
        liftTower(&d, bay)

        d.kit.fit(.wreckRibs, Vec3(174, 26.9, -539.6), yaw: .pi / 2, scale: 0.55); d.kit.fit(.cargoPile, Vec3(160, 27, -541), yaw: 2); d.kit.fit(.harbourCrane, Vec3(161.2, 27, -554.6), yaw: 0.4, scale: 0.9)
        d.kit.dockLamp(Vec2(159, -544), toward: Vec2(161, -546), below: 28); d.kit.dockLamp(Vec2(177.4, -549.4), toward: Vec2(176, -551), below: 28); d.kit.dockLamp(Vec2(170, -555.4), toward: Vec2(171, -552), below: 28)
        d.kit.railing(Vec3(170, 27, -556.3), Vec3(178.3, 27, -556.3)); d.kit.railing(Vec3(178.3, 27, -549), Vec3(178.3, 27, -538)); d.kit.railing(Vec3(158, 27, -537.8), Vec3(178, 27, -537.8))

        // Optional: the greengrocer's ferry, one hop off the north edge.
        d.kit.fit(.bagFerry, Vec3(168, 27, -563.4)); d.kit.keepOut.append(Vec3(168, -563.4, 5))
        d.pickup(.bigGlimmer, Vec3(168, 28.1, -566.4)); for z in [Float(-560.6), -562.2, -563.8] { d.pickup(.glimmer, Vec3(168, 27.95, z)) }
        d.kit.dockLamp(Vec2(144.4, -537), toward: Vec2(147, -539), below: 28)
    }
    private static func liftTower(_ d: inout SkyRegionDraft, _ p: Vec3) {
        var m = MeshBuilder(); let beam = MeshBuilder.Paint(Tar.beam, .wood), thin = MeshBuilder.Paint(Tar.pitch * 1.2, .wood), y0 = p.y - 7, y1 = p.y + 16
        for x in [Float(-1.95), 1.95] { for z in [Float(-1.95), 1.95] { m.strut(Vec3(p.x + x, y0 - 6, p.z + z), Vec3(p.x + x, y1, p.z + z), 0.30, beam) } }
        for z in [Float(-1.95), 1.95] {                                       // braced where nobody steps on or off
            for k in 0..<7 { let a = y0 + Float(k) * 3.2, open = z < 0 && a > p.y + 7.5 && a < p.y + 13.5; if !open { m.strut(Vec3(p.x - 1.95, a, p.z + z), Vec3(p.x + 1.95, a + 3.2, p.z + z), 0.12, thin); m.strut(Vec3(p.x - 1.95, a + 3.2, p.z + z), Vec3(p.x + 1.95, a + 3.2, p.z + z), 0.16, thin) } }
        }
        for k in 0..<7 { let a = y0 + Float(k) * 3.2; m.strut(Vec3(p.x + 1.95, a, p.z - 1.95), Vec3(p.x + 1.95, a + 3.2, p.z + 1.95), 0.12, thin) }
        m.box(Vec3(5, 0.3, 5), bevel: 0.05, .init(Tar.plank, .wood), .translation(Vec3(p.x, y1, p.z)))
        m.hull(half: 3.0, beam: 2.5, height: 1.7, strakes: 6, steps: 12, colors: [Tar.rust * 0.8, Tar.rust, Tar.rust * 1.1], .translation(Vec3(p.x, y1 + 4.0, p.z)) * .rotZ(.pi))
        for x in [Float(-1.8), 1.8] { for z in [Float(-1.8), 1.8] { m.strut(Vec3(p.x + x, y1, p.z + z), Vec3(p.x + x, y1 + 2.4, p.z + z), 0.16, beam) } }
        m.ring(1.15, 0.12, segments: 26, sides: 6, Tar.brassy, .translation(Vec3(p.x, y1 + 1.4, p.z)) * .rotX(.pi / 2))
        m.hangingLamp(Vec3(p.x, y1 - 0.2, p.z + 1.6), 1.6)
        d.kit.addVisual(m.mesh); d.kit.light(Vec3(p.x, y1 - 1.6, p.z), radius: 9, color: Vec3(2.4, 1.3, 0.5))
    }

    // MARK: High ledge: where the harbour keeps its eye on the wind

    static func buildLedge(_ d: inout SkyRegionDraft) {
        d.walk([Vec2(187, -561)]); d.checkpoint(checkpointBase + 2, post: Vec2(184, -561.6), stand: Vec2(185.8, -561), facing: Vec2(187, -575))
        d.walk([Vec2(190.4, -561), Vec2(194, -561)]); d.step(.jump, Vec3(190.4, 36.5, -563.4)); d.walk([Vec2(187.6, -566.6)])
        d.enemy(.wispmoth, at: Vec2(192, -569), lift: 2); d.enemy(.gloamb, at: Vec2(195, -570.6), leash: 6); d.enemy(.wispmoth, at: Vec2(185, -571), lift: 2.3)
        d.glimmers(from: Vec2(190, -571.6), to: Vec2(195, -571.6), count: 4)
        d.object(.springcap, at: Vec2(197, -567.4), clear: 1.6)
        for p in arc(d.kit.on(197, -567.4), crowsNest.c, peak: 4.4) { d.pickup(.glimmer, p) }
        d.pickup(.bigGlimmer, at: crowsNest.c.xz)
        d.kit.fit(.windsock, Vec3(198, 38.4, -558.6), yaw: .pi, scale: 1.1); d.kit.dockLamp(Vec2(191, -557), toward: Vec2(189, -559), below: 38); d.kit.dockLamp(Vec2(183, -571.6), toward: Vec2(185, -570), below: 38)
        d.kit.railing(Vec3(190, 36.5, -572.8), Vec3(198.8, 36.5, -572.8)); d.kit.railing(Vec3(187, 36.5, -556.2), Vec3(198.8, 36.5, -556.2)); d.kit.railing(Vec3(198.8, 36.5, -556.4), Vec3(198.8, 36.5, -565))
        // The bold way home: off the ledge, along the wind, down to Halfway Rock.
        d.kit.ramp(at: Vec3(186, 36.5, -565), yaw: .pi / 2, length: 3.6, height: 0.9, width: 3.6)
        d.kit.windLane([Vec3(181, 38, -565), Vec3(160, 38, -566), Vec3(140, 37.4, -565), Vec3(124, 36.4, -563)], speed: 9)
        thread(&d, Vec3(174, 38, -565.4), Vec3(128, 36.8, -563.6), 7); for x in [Float(168), 146, 128] { d.kit.prop(.laneKite, .trs(Vec3(x, 41, x == 146 ? -570 : -560.4), yaw: .pi)) }
        streamers(&d, [Vec3(182.6, 36.5, -567.6), Vec3(182.6, 36.5, -562.8)], toward: Vec3(-1, 0, 0)); d.kit.stuntRing(2951, at: Vec3(150, 37.8, -565.6), yaw: .pi / 2, radius: 2.6)
        d.kit.stuntLanding(2961, at: d.kit.on(82, -563.6), radius: 3, reward: 20)
    }

    // MARK: Rope Rock: the last moorings before the light

    static func buildRopeRock(_ d: inout SkyRegionDraft) {
        d.drive(highRoad); along(&d, highRoad, every: 13)
        d.kit.boostStrip(at: d.kit.on(highRoad.line[highRoad.line.count * 2 / 3].xz), yaw: yawOf(highRoad.line[highRoad.line.count * 2 / 3 + 2] - highRoad.line[highRoad.line.count * 2 / 3 - 1]))
        d.drive(RideRoad(line: [Vec3(56, 40.8, -630.8), Vec3(50, 40.8, -632)], width: 6), every: 8)
        d.checkpoint(checkpointBase + 3, post: Vec2(49.4, -627.6), stand: Vec2(50, -629.8), facing: Vec2(34, -638))
        d.enemy(.gloamb, at: Vec2(60, -635), leash: 4); d.enemy(.gloamb, at: Vec2(41, -627), leash: 5, as: .lidling); d.enemy(.wispmoth, at: Vec2(50, -639), lift: 2)
        d.glimmers(from: Vec2(42, -639.4), to: Vec2(50, -640), count: 4); d.pickup(.petal, at: Vec2(38, -626.4))
        d.kit.house(.lodgingHouse, Vec2(56, -640.4), facing: Vec2(52, -633), below: 42); d.kit.fit(.cargoPile, d.kit.on(44.6, -626.6), yaw: 0.8); d.kit.fit(.harbourWinch, d.kit.on(52, -640.6), yaw: 0.1)
        d.kit.dockLamp(Vec2(45, -636.6), toward: Vec2(44, -634), below: 43); d.kit.dockLamp(Vec2(56.6, -634.6), toward: Vec2(56, -632), below: 43)
        d.kit.bollard(Vec2(46, -642)); d.kit.bollard(Vec2(57, -641.6))
    }

    // MARK: Lamp Rock: the harbour light

    static func buildLampRock(_ d: inout SkyRegionDraft) {
        d.drive(lampRoad); along(&d, lampRoad, every: 13)
        let lantern = Vec2(-126.4, -614.4)
        d.walk([Vec2(-113, -619.6), Vec2(-119, -617.6), Vec2(-124, -615.6)])
        d.object(.greatLantern(index: 2), at: lantern, yaw: .pi, clear: 2.4); d.kit.light(d.kit.on(lantern, lift: 3.4), radius: 9, color: Vec3(1.2, 0.8, 0.4))
        d.walk([Vec2(-119.6, -619.6), Vec2(-119.8, -626)])
        d.enemy(.thornback, at: Vec2(-130, -609), leash: 7); d.enemy(.gloamb, at: Vec2(-116, -611.6), leash: 7); d.enemy(.gloamb, at: Vec2(-128, -627), leash: 6, as: .lidling); d.enemy(.wispmoth, at: Vec2(-120, -608), lift: 2, as: .drizzle)
        d.glimmers(around: lantern, radius: 3.0, count: 6, phase: 0.55); d.glimmers(from: Vec2(-128, -631), to: Vec2(-133, -629), count: 3)
        d.kit.fit(.harbourLight, d.kit.on(-134.4, -618.6), yaw: 2.2, scale: 1.25); d.kit.light(d.kit.on(-134.4, -618.6, lift: 0, below: 45) + Vec3(0, 18, 0), radius: 26, color: Vec3(3.4, 2.0, 0.8))
        d.kit.fit(.fogBell, d.kit.on(-112.6, -628.4), yaw: 0.4); d.kit.fit(.cargoPile, d.kit.on(-110, -611), yaw: 1.9); d.kit.dockLamp(Vec2(-116.4, -627), toward: Vec2(-119, -627), below: 45); d.kit.dockLamp(Vec2(-110.6, -616.4), toward: Vec2(-112, -619), below: 45)
        for (p, s) in [(Vec2(-141, -609), Float(1.6)), (Vec2(-138, -630), 1.3)] { d.kit.fit(.galeRock, d.kit.on(p, lift: -0.2), yaw: p.y, scale: s) }
        // Home on the wind: over the wreck and out across the salt.
        d.kit.windLane([Vec3(-115, 44.6, -603), Vec3(-104, 43.8, -585), Vec3(-92, 42.4, -565), Vec3(-80, 40.4, -546), Vec3(-68, 37.6, -526)], radius: 7, speed: 9)
        thread(&d, Vec3(-116, 45, -596), Vec3(-94, 42.4, -551), 6); streamers(&d, [d.kit.on(-122.6, -604.8), d.kit.on(-113.6, -604.8)], toward: Vec3(0.2, 0, 1))
        for p in [Vec3(-107, 48, -588), Vec3(-104, 47, -560)] { d.kit.prop(.laneKite, .trs(p, yaw: -.pi / 2 + 0.4)) }
    }

    // MARK: The longest pier, and what waits at its end

    static func buildLongPier(_ d: inout SkyRegionDraft) {
        d.drive(longPier); along(&d, longPier, every: 11)
        let r = longPier, n = r.line.count
        for u in [Float(0.28), 0.5, 0.7] { let i = Int(u * Float(n)); d.kit.boostStrip(at: r.line[i], yaw: yawOf(r.line[i + 2] - r.line[i - 1])) }
        d.kit.windLane(stride(from: n / 4, to: n * 4 / 5, by: 8).map { r.line[$0] + Vec3(0, 1.6, 0) }, radius: 5, speed: 9)
        for (k, i) in stride(from: 14, to: n - 14, by: 17).enumerated() {                                   // lamps and streamers fly past on both sides
            let s: Float = k % 2 == 0 ? 1 : -1, p = r.line[i] + r.right(at: i) * (s * 3.7), f = r.line[i + 1] - r.line[i]
            var m = MeshBuilder(); m.strut(r.line[i] + r.right(at: i) * (s * 2.9) - Vec3(0, 0.35, 0), p + r.right(at: i) * (s * 0.3) - Vec3(0, 0.35, 0), 0.22, .init(Tar.beam, .wood)); d.kit.addVisual(m.mesh)
            if k % 3 == 2 { d.kit.fit(.laneStreamer, p - Vec3(0, 0.3, 0), yaw: yawOf(f) + .pi / 2) } else { d.kit.fit(.dockLamp, p - Vec3(0, 0.3, 0), yaw: yawOf(r.line[i] - p)); d.kit.light(p + Vec3(0, 2.2, 0), radius: 8, color: Vec3(2.6, 1.45, 0.52)) }
        }
        d.kit.noRide(arena.c, radius: 12.5, until: .cliffs)
        let g = Anchor.gate(2)
        d.checkpoint(42, post: Vec2(84.4, -696.6), stand: Vec2(82.4, -696.4), facing: Vec2(82.4, -706)); d.walk([Vec2(80, -693.4), Vec2(80, -698.4)])
        d.object(.gate(requiresLantern: 2), at: g.xz, clear: 2.4)
        var m = MeshBuilder()
        for s in [Float(-1), 1] {
            // Two old prows stand on end beside the gate, keels outwards.
            m.hull(half: 11.5, beam: 2.7, height: 3.6, strakes: 9, steps: 16, cut: -0.05...1, torn: true, colors: [Tar.pitch, Tar.pitch, Tar.plank * 0.62, Tar.plank * 0.7, Tar.plank * 0.62, s < 0 ? Tar.rust * 0.8 : Tar.teal * 0.9, Tar.plank * 0.75],
                   .translation(Vec3(g.x + s * 9.0, 42.6, g.z - 3.6)) * .rotZ(-s * 0.10) * .rotY(s * .pi / 2) * .rotX(.pi / 2))
            m.strut(Vec3(g.x + s * 3.0, 43.8, g.z - 0.2), Vec3(g.x + s * 3.5, 51.5, g.z - 0.4), 0.42, .init(Tar.beam, .wood)); m.hangingLamp(Vec3(g.x + s * 3.0, 49.6, g.z + 0.4), 2.0)
            m.strut(Vec3(g.x + s * 3.4, 50.1, g.z - 0.3), Vec3(g.x + s * 2.9, 49.9, g.z + 0.6), 0.12, .init(Tar.beam, .wood))
            d.kit.blocker(box: Vec3(7.4, 12, 2.4), at: Vec3(g.x + s * 6.8, 43.8, g.z - 0.8), yaw: 0); d.kit.blocker(box: Vec3(8, 20, 1), at: Vec3(g.x + s * 13.6, 34, g.z - 0.8), yaw: 0)
            d.kit.light(Vec3(g.x + s * 3.0, 48.6, g.z + 1.2), radius: 9, color: Vec3(2.6, 1.4, 0.5))
            d.kit.stack(Vec3(g.x + s * 17.4, 50, g.z - 5.5), radius: Vec2(2.4, 1.6), foot: 6, column: 1.0, skirt: 1.6, ragged: 5, hollow: false)
            d.kit.railing(Vec3(g.x + s * 11.8, 44, -686), Vec3(g.x + s * 11.8, 44, -702)); d.kit.railing(Vec3(g.x + s * 11.8, 44, -685.8), Vec3(g.x + s * 4, 44, -685.8))
        }
        m.rope(Vec3(g.x - 3.5, 51.4, g.z - 0.4), Vec3(g.x + 3.5, 51.4, g.z - 0.4), sag: 0.9, 0.06)
        for i in 0..<5 { let t = (Float(i) + 0.5) / 5, p = Vec3(lerp(g.x - 3.4, g.x + 3.4, t), 51.3 - 0.9 * 4 * t * (1 - t), g.z - 0.4); m.cloth(p - Vec3(0.42, 0, 0), p + Vec3(0.42, 0, 0), p + Vec3(0.3, -1.2, 0), p - Vec3(0.3, 1.2, 0), belly: 0.05, sway: 0.5, cells: 4, color: { _ in flags[i % 4] }) }
        d.kit.addVisual(m.mesh)
    }

    // MARK: Tern Table: short grass, birds, room to play

    static func buildTernTable(_ d: inout SkyRegionDraft) {
        along(&d, ternRoad, every: 11); along(&d, ternPier, every: 11)
        d.enemy(.gloamb, at: Vec2(178, -510), leash: 7); d.enemy(.gloamb, at: Vec2(196, -494), leash: 7)
        d.kit.ramp(at: d.kit.on(174, -491), yaw: -.pi / 2, length: 5, height: 1.5, width: 4.4); d.kit.stuntLanding(2962, at: d.kit.on(194, -491), radius: 2.8); thread(&d, Vec3(181, 23.2, -491), Vec3(191, 21.8, -491), 4)
        d.pickup(.bigGlimmer, at: Vec2(208, -497)); d.glimmers(around: Vec2(186, -511), radius: 3.4, count: 6)
        for (x, z) in [(Float(180), Float(-506)), (181.6, -507), (179, -508.4), (202, -499), (203.4, -500.4), (190, -487.6), (170, -505), (171.2, -506)] { d.kit.prop(.ternStanding, .trs(d.kit.on(x, z), yaw: x + z)) }
        d.kit.fit(.ternPosts, d.kit.on(187, -511)); d.kit.fit(.mooringMast, d.kit.on(192, -515), yaw: 0.8); d.kit.fit(.galeRock, d.kit.on(165, -507, lift: -0.2), yaw: 1, scale: 1.8); d.kit.fit(.galeRock, d.kit.on(205, -490, lift: -0.2), yaw: 2, scale: 1.5)
        d.kit.fit(.windsock, d.kit.on(196, -507.4)); d.kit.fit(.canvasHouse, d.kit.on(178, -515), yaw: .pi)
        d.kit.roadside(ternRoad, [.rockSmall, .tallGrassClump], every: 4)
    }

    /// Twice round the harbour's reasons to go fast: the open regatta in the east, the salt run in the west.
    static func regatta(_ d: inout SkyRegionDraft) {
        func mid(_ r: RideRoad, _ u: Float) -> Vec3 { r.line[min(Int(u * Float(r.line.count - 1)), r.line.count - 1)] }
        let east = [mid(ternRoad, 0.12), mid(ternRoad, 0.55), Vec3(184, 20, -500), mid(ternPier, 0.30), mid(ternPier, 0.72), mid(yardPier, 0.72), mid(yardPier, 0.30), mid(shortcut, 0.25), mid(shortcut, 0.75)].map { d.kit.on($0.xz) }
        let west = [mid(westPier, 0.15), mid(westPier, 0.7), Vec3(-34, 16.5, -505.8), Vec3(-66, 16.5, -506.4), mid(gullRoad, 0.25), mid(gullRoad, 0.6), mid(gullRoad, 0.92)].map { d.kit.on($0.xz) }
        d.kit.trial(2980, "The Galehitch Regatta", gates: east, par: 34, reward: 40); d.kit.trial(2981, "The Salvage Run", gates: west, par: 20, reward: 30)
        for (r, u) in [(ternRoad, Float(0.05)), (westPier, 0.2)] {                                        // the start stands between two float bags
            let i = Int(u * Float(r.line.count)), p = r.line[i]; d.kit.prop(.regattaGate, .trs(p + Vec3(0, 0.9, 0), yaw: yawOf(r.line[i + 1] - p)))
        }
    }
}
