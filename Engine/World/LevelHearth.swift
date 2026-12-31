import Foundation
import simd

/// Region 3, "The Skyhearth": the frozen observatory. A lamplighter's yard, sled runs of snow and blue ice past nine guest rooms, the stopped ring road
/// of the great orrery, the broken hall of the telescope, and last a climb on foot to the floor where the Snuffer sits.
enum LevelHearth {
    private static let theme = TerrainTheme(grass: Vec3(0.70, 0.76, 0.81), grassWarm: Vec3(0.76, 0.80, 0.83), grassDeep: Vec3(0.52, 0.62, 0.70), lip: Vec3(0.74, 0.81, 0.86),
                                            path: Vec3(0.62, 0.70, 0.76), pathEdge: Vec3(0.52, 0.61, 0.69),
                                            rockLight: Vec3(0.45, 0.53, 0.58), rockMid: Vec3(0.31, 0.39, 0.45), rockDeep: Vec3(0.17, 0.23, 0.29),
                                            stone: Vec3(0.44, 0.52, 0.57), wood: Vec3(0.40, 0.34, 0.30), glow: 0.015)
    private static let teal = Vec3(0.34, 0.66, 0.70), ember = Vec3(1.0, 0.72, 0.40), paler = Vec3(1.75, 1.75, 1.8), bright = Vec3(1.7, 1.65, 1.6)      // slate and bronze that must be read by night
    private static let hub = Anchor.hearthCenter - Anchor.sheet[3], gateAt = Anchor.cliffsToHearth - Anchor.sheet[3], floorRadius: Float = 21.6

    // MARK: Map

    /// Middle of the stopped ring road.
    private static let orrery = Vec3(58, 46, -343)
    private static let yard = Isle(Vec3(70, 44, -286), radius: Vec2(22, 21), wobble: 0.10, depth: 17, bump: 0.22, cell: 1.5, pins: [Vec2(70, -264.6)],
                                   features: [.flat(Vec2(71, -272), radius: 7, y: 44), .flat(Vec2(81.5, -283), radius: 4.5, y: 44), .flat(Vec2(57, -281), radius: 5, y: 44), longRun.feature, homeward.feature])
    private static let bend = Isle(Vec3(127, 41, -289), radius: Vec2(11.5, 11), wobble: 0.10, depth: 12, bump: 0.15, cell: 1.4, features: [.flat(Vec2(130, -293), radius: 6, y: 41), longRun.feature, farRun.feature])
    private static let field = Isle(Vec3(150, 45.4, -353), radius: Vec2(29, 26), wobble: 0.12, depth: 22, bump: 0.5, cell: 1.6,
                                    features: [.hill(Vec2(168, -350), radius: 13, height: 3.6), .hill(Vec2(140, -336), radius: 9, height: 2.2), .bowl(Vec2(163, -366), radius: 9, depth: 1.6),
                                               .flat(Vec2(149, -370), radius: 10.5, y: 45.4), .road(fieldLine, width: 6, blend: 4), farRun.feature, pipeRun.feature, circuit.feature])
    private static let eastStop = Isle(Vec3(87, 46, -340), radius: Vec2(13, 15), wobble: 0.05, depth: 13, bump: 0, cell: 1.5)
    private static let westStop = Isle(Vec3(31, 46, -344), radius: Vec2(12, 14.5), wobble: 0.05, depth: 13, bump: 0, cell: 1.5)
    private static let hall = Isle(Vec3(-17, 46, -346), radius: Vec2(22, 21), wobble: 0.06, depth: 24, bump: 0, cell: 1.5)
    private static let rookery = Isle(Vec3(-15, 42, -412), radius: Vec2(11.5, 11), wobble: 0.10, depth: 13, bump: 0.12, cell: 1.4, features: [.flat(Vec2(-22, -413), radius: 5, y: 42), northRun.feature, lowPipe.feature])
    private static let lea = Isle(Vec3(25, 41.5, -433), radius: Vec2(11.5, 11.5), wobble: 0.10, depth: 12, bump: 0.12, cell: 1.4, features: [.flat(Vec2(27.5, -440), radius: 5, y: 41.5), lowPipe.feature, lastRun.feature])
    private static let foot = Isle(Vec3(66, 41, -390.5), radius: Vec2(18, 15), wobble: 0.08, depth: 16, bump: 0.12, cell: 1.4, features: [.flat(Vec2(63, -396), radius: 10, y: 41), .flat(Vec2(80, -391), radius: 5, y: 41), lastRun.feature])
    private static let porch = Isle(Vec3(70, 46.4, -411), radius: Vec2(5.2, 4.5), wobble: 0.05, depth: 9, bump: 0)
    private static let ring = Isle(hub - Vec3(0, 0.3, 0), radius: Vec2(23, 23), wobble: 0.03, depth: 24, bump: 0, cell: 1.6)

    private static let longRun = RideRoad.along([Vec3(86, 44, -289.5), Vec3(97, 43.8, -289), Vec3(108, 42.6, -286), Vec3(117, 41.4, -284), Vec3(126, 41, -284)], surface: .snow)
    private static let farRun = RideRoad.along([Vec3(127, 41, -285), Vec3(140, 41.2, -281.5), Vec3(154, 42, -282.5), Vec3(166, 43, -290.5), Vec3(171.5, 44, -305), Vec3(168.5, 45, -320), Vec3(160, 45.4, -333)], surface: .ice)
    private static let fieldLine = Curve.smooth([Vec3(160, 45.4, -333), Vec3(153, 45.4, -345), Vec3(140, 45.4, -354), Vec3(126, 45.4, -358)], steps: 5)
    private static let pipeRun = RideRoad.along([Vec3(131, 45.4, -355), Vec3(122, 45.4, -360.6), Vec3(113.5, 45.4, -364.7), Vec3(105.5, 45.4, -365.6), Vec3(98, 45.5, -362.6), Vec3(92.6, 45.8, -356.4), Vec3(89, 46, -349)], width: 5, surface: .ice, lean: 0.5)
    private static let span = RideRoad.along([Vec3(22, 46, -343.6), Vec3(11, 46.4, -344.2), Vec3(0, 46, -345)], width: 6.5, surface: .snow)
    private static let northRun = RideRoad.along([Vec3(-17, 46, -361), Vec3(-20.5, 45.4, -372), Vec3(-26, 44.2, -384), Vec3(-25, 43, -397), Vec3(-16.5, 42, -409)], surface: .snow)
    private static let lowPipe = RideRoad.along([Vec3(-15, 42, -411), Vec3(-9.5, 42.1, -419.5), Vec3(-1.5, 41.8, -426), Vec3(7.5, 41.5, -429.4), Vec3(17, 41.5, -429)], width: 5, surface: .ice, lean: 0.5)
    private static let lastRun = RideRoad.along([Vec3(23.5, 41.5, -427), Vec3(30.5, 41.3, -421.4), Vec3(36, 40.9, -412.5), Vec3(41.6, 40.7, -403.4), Vec3(49.5, 41, -395.5), Vec3(60, 41, -390.5)], surface: .ice)
    /// Downhill from the west stop, off a kicker, back into the yard.
    private static let homeward = RideRoad.along([Vec3(27, 46, -334), Vec3(28, 46.6, -321), Vec3(34, 47.2, -309), Vec3(42.5, 47.4, -301)], surface: .snow)
    /// From the foot of the climb back round to the snowfield. Its first metres are a drop, so it is a way home and not a way past the hall.
    private static let circuit = RideRoad.along([Vec3(88.5, 38.8, -391), Vec3(100, 38.8, -393), Vec3(113, 40, -396), Vec3(125, 42, -394), Vec3(134, 44, -385), Vec3(136, 45.4, -372)], surface: .snow)

    /// Drawn on its own sheet; `Anchor.sheet` says how far that is from the world. The last world to be built, so it settles the whole.
    static func build(_ l: inout LevelData) { l.set(down: Anchor.sheet[3], draw); l.settle() }
    private static func draw(_ l: inout LevelData) {
        Observatory.track = []
        var d = SkyRegionDraft(region: 3, theme: theme, min: Vec2(-60, -480), max: Vec2(200, -250), seed: 3033)
        d.kit.makeRoom(region: 3)
        for i in [yard, bend, field, eastStop, westStop, hall, rookery, lea, foot] { d.kit.snowfield(i) }
        d.kit.snowfield(porch, glide: false); d.kit.snowfield(ring, glide: false); d.kit.keepOut.append(Vec3(hub.x, hub.z, floorRadius + 0.4))      // nothing may sprout through the paving
        // The line of the ride over each isle stays clear of drifts and splinters.
        for p in [Vec3(80, -286, 5), Vec3(70, -272, 6), Vec3(126, -285, 5), Vec3(160, -333, 4), Vec3(130, -356, 5), Vec3(-7, -346, 5), Vec3(-17, -360, 5), Vec3(-16, -410, 6.5), Vec3(23.5, -428, 7), Vec3(63, -391, 6), Vec3(66, -396, 5), Vec3(75, -391, 4)] { d.kit.keepOut.append(p) }
        for r in [longRun, farRun, span, northRun, lastRun, homeward, circuit, pipeRun, lowPipe] { for q in r.line { d.kit.keepOut.append(Vec3(q.x, q.z, r.width == 5 && r.surface == .ice ? 6.8 : 4.4)) } }
        for q in fieldLine { d.kit.keepOut.append(Vec3(q.x, q.z, 3.4)) }
        l.detours += sideRoads(d.kit)
        runs(&d); lodges(&d); route(&d); yardPlace(&d); fieldPlace(&d); orreryPlace(&d); hallPlace(&d); northPlaces(&d); climb(&d); arena(&d); sky(&d)
        d.finish(into: &l)
        l.regions.append(RegionInfo(name: RegionNames.title[3], subtitle: RegionNames.subtitle[3], min: Vec3(-60, 0, -500), max: Vec3(200, 140, -266.5),
                                    look: look, killY: 28, ambientParticle: .soft, ambientColor: Vec3(0.62, 0.74, 0.82)))
    }

    private static var look: EnvironmentLook {
        var e = EnvironmentLook()
        e.sunDirection = Vec3(0.46, 0.62, 0.42).unit; e.sunColor = Vec3(0.66, 0.82, 1.06)
        e.ambientSky = Vec3(0.175, 0.232, 0.315); e.ambientGround = Vec3(0.135, 0.165, 0.205)
        e.skyZenith = Vec3(0.010, 0.022, 0.052); e.skyHorizon = Vec3(0.085, 0.155, 0.205)
        e.fogColor = Vec3(0.095, 0.145, 0.190); e.fogDensity = 0.0042
        e.starAmount = 1; e.exposure = 1.15
        return e
    }

    /// The ways that are not the main one: the far half of the ring, the drop home into the yard, and the way back from the last stair to the snowfield.
    private static func sideRoads(_ k: TerrainKit) -> [[Vec3]] {
        let north = (0...9).map { i in let a = lerp(Float(0.36), .pi - 0.36, Float(i) / 9); return orrery + Vec3(cos(a), 0, -sin(a)) * Observatory.ringRadius }
        let home = homeward.points(every: 9), back = circuit.points(every: 9)
        return [[Vec3(86, 46, -347)] + north + [Vec3(29, 46, -346)], [Vec3(29, 46, -346)] + north.reversed() + [Vec3(86, 46, -347)],
                [Vec3(27.1, 46, -342.8)] + home + [k.on(47.4, -296.2), k.on(58, -291), k.on(70, -286)], [k.on(65, -394.5), k.on(73, -391), k.on(81, -391)] + back + [k.on(136, -362)]]
    }

    // MARK: Runs

    private static func runs(_ d: inout SkyRegionDraft) {
        for r in [longRun, farRun, span, northRun, lastRun, homeward, circuit] { d.kit.snowRoad(r) }
        d.kit.pipe(pipeRun); d.kit.pipe(lowPipe)
        for r in [farRun, pipeRun, lowPipe, lastRun] { d.kit.ice(Array(r.line[4..<(r.line.count - 4)]), radius: r.width * 0.5 - 0.6) }
        for r in [longRun, farRun, span, northRun, lastRun, homeward, circuit, pipeRun, lowPipe] { d.kit.snow(r.line, radius: r.width * 0.5 + 1.8) }
        for (r, room) in [(longRun, 1), (farRun, 2), (span, 5), (northRun, 6), (lastRun, 8)] { d.kit.wayLamps(r, room: room) }
        d.kit.wayLamps(pipeRun, room: 4, off: 3.55); d.kit.wayLamps(lowPipe, room: 7, off: 3.55); d.kit.wayLamps(homeward, room: 4, every: 22); d.kit.wayLamps(circuit, room: 8, every: 24)

        // The ring road rests on its piers. Where the stops are, it is cut out of the ice of the isle.
        for k in [1, 2, 3, 5, 6, 7] {
            let a = Float(k) / 8 * 2 * .pi - .pi / 2; d.kit.fixture(.ringRoad, .trs(orrery, yaw: a))
        }
        for north in [true, false] {
            let s: Float = north ? -1 : 1
            let line = (0...30).map { i in let a = lerp(Float(0.40), .pi - 0.40, Float(i) / 30); return orrery + Vec3(cos(a), 0, s * sin(a)) * Observatory.ringRadius }
            let r = RideRoad(line: line, width: 4.5, surface: .metal); d.kit.open(r)
            for i in stride(from: 5, to: 26, by: 5) { let p = line[i], out = (p - orrery).unit; d.kit.wayLampOnRing(p + out * 2.35, yaw: yawOf(-out), room: 4) }
        }
        for k in 0..<8 where k % 4 != 1 { let a = (Float(k) + 0.5) / 8 * 2 * .pi + .pi / 8, p = orrery + Vec3(sin(a), 0, cos(a)) * Observatory.ringRadius
            guard abs(p.x - 84) > 7, abs(p.x - 32) > 7 else { continue }
            d.kit.crag(p - Vec3(0, 12, 0), size: Vec3(2.8, 6, 2.8)); d.kit.prop(.ringPier, .trs(p - Vec3(0, 9, 0), yaw: a + .pi / 2))
        }
        // A kicker and a drop into the yard; a drop out of the foot of the climb.
        let e = homeward.line[homeward.line.count - 1], way = (homeward.line[homeward.line.count - 1] - homeward.line[homeward.line.count - 4]).flat.unit
        d.kit.leap(from: e, to: d.kit.on((e + way * 7).xz, below: 45), by: .sled)
        d.kit.stuntLanding(3951, at: d.kit.on((e + way * 9.5).xz, below: 45), radius: 2.4)
        let s = circuit.line[0]; d.kit.leap(from: d.kit.on(82.5, -391), to: s, by: .sled)
        d.kit.trial(3980, "The Lamplighter's Round", gates: [field.center + Vec3(-10, 0, -1), pipeRun.line[pipeRun.line.count / 2], orrery + Vec3(0, 0, -24), span.line[span.line.count / 2], northRun.line[northRun.line.count / 2],
                                                            lowPipe.line[lowPipe.line.count / 2], lastRun.line[lastRun.line.count / 2], circuit.line[circuit.line.count / 2]], par: 62)
    }

    // MARK: Guest rooms

    private static func lodges(_ d: inout SkyRegionDraft) {
        for (i, l) in Observatory.lodges.enumerated() {
            let t = Observatory.lodge(i, floor: d.kit.on(l.at).y); d.kit.fixture(Observatory.rooms[i].room, t); d.kit.prop(Observatory.rooms[i].lamp, t * .translation(Observatory.bedside))
            d.kit.keepOut.append(Vec3(l.at.x, l.at.y, 3)); let front = t.point(Vec3(0, 0, -3.2)); d.kit.noProps.append(Vec3(front.x, front.z, 2))
            d.kit.light(t.point(Vec3(0, 2.3, -1.4)), radius: 6, color: Vec3(0.24, 0.40, 0.48))
            // Snow has settled against the walls.
            let back = t.point(Vec3(-0.3, 0, 2.2)); d.kit.prop(.snowDrift, at: back.xz, yaw: atan2(t.columns.0.z, t.columns.0.x) * -1, scale: 1.15, sink: 0.05)
            let side = t.point(Vec3(2.7, 0, 0.6)); d.kit.prop(.snowDrift, at: side.xz, yaw: .pi / 2 - atan2(t.columns.0.z, t.columns.0.x), scale: 0.8, sink: 0.05)
        }
    }

    // MARK: The way

    private static func route(_ d: inout SkyRegionDraft) {
        d.step(.walk, gateAt); d.step(.walk, gateAt - Vec3(0, 0, 4)); d.walk([Vec2(70, -269), Vec2(70.8, -273), Vec2(71.2, -276.5)])
        for p in [Vec2(76, -283), Vec2(83, -287)] { d.step(.drive, p) }
        d.drive(longRun); d.drive(farRun)
        for p in RideRoad(line: fieldLine, width: 5).points(every: 9).dropFirst().dropLast() { d.step(.drive, p.xz) }
        d.drive(pipeRun)
        d.step(.drive, Vec2(84.8, -341.8))
        for i in 0...11 { let a = lerp(Float(0.36), .pi - 0.36, Float(i) / 11); d.step(.drive, d.kit.on((orrery + Vec3(cos(a), 0, sin(a)) * Observatory.ringRadius).xz, below: 47)) }
        d.step(.drive, Vec2(32.2, -339.5)); d.step(.drive, Vec2(27.1, -342.8)); d.drive(span)
        for p in [Vec2(-9, -346.5), Vec2(-15, -352)] { d.step(.drive, p) }
        d.drive(northRun); d.drive(lowPipe); d.drive(lastRun)
    }

    /// A line of seeds down the middle of a run.
    private static func seeds(_ d: inout SkyRegionDraft, _ r: RideRoad, from a: Float, to b: Float, count: Int, swing: Float = 0) {
        for k in 0..<count {
            let t = lerp(a, b, Float(k) / Float(max(count - 1, 1))), i = Int(t * Float(r.line.count - 1)), side = sin(Float(k) * 0.9) * swing
            d.pickup(.glimmer, r.line[i] + r.right(at: i) * side + Vec3(0, 1 + abs(side) * 0.25, 0))
        }
    }

    // MARK: Yard

    private static func yardPlace(_ d: inout SkyRegionDraft) {
        d.kit.rideStand(.sled, at: Vec2(73.4, -276.4), yaw: -0.5, gift: true)
        d.checkpoint(31, post: Vec2(66.4, -272.6), stand: Vec2(68.6, -273.2), facing: Vec2(76, -283))
        d.kit.fixture(.sledShed, at: Vec2(56.5, -281), yaw: yawOf(Vec3(12, 0, 3)), clear: 3.4)
        d.kit.wayLamp(d.kit.on(77.4, -288.6), yaw: yawOf(Vec3(0, 0, 1)), room: 0); d.kit.wayLamp(d.kit.on(65, -266.8), yaw: yawOf(Vec3(1, 0, 0)), room: 0); d.kit.wayLamp(d.kit.on(63.6, -285), yaw: yawOf(Vec3(1, 0, 0.6)), room: 0)
        d.kit.fixture(.fallenShutter, at: Vec2(65.5, -297), yaw: 0.6, clear: 4)
        d.kit.fixture(.frostPillar, at: Vec2(88, -276.5), clear: 1.4); d.kit.fixture(.frostPillarBroken, at: Vec2(52, -291), yaw: 1, clear: 2)
        d.kit.stuntRing(3950, at: d.kit.on(64.4, -299.2, lift: 3.6), yaw: 0.6)
        d.glimmers(from: Vec2(71, -279), to: Vec2(80, -286.2), count: 4); d.pickup(.petal, at: Vec2(60, -290)); d.pickup(.bigGlimmer, at: Vec2(70, -303))
        // The earth of the world below runs out under blown snow.
        for (i, q) in [Vec3(66.2, 0.9, 1.15), Vec3(67.7, 0.35, 0.72), Vec3(72.5, 0.4, 0.75), Vec3(74.0, 0.8, 1.2), Vec3(76.4, 0.3, 1.0), Vec3(63.8, 0.3, 1.0)].enumerated() {
            d.kit.prop(.snowDrift, .trs(Vec3(q.x, 43.93, gateAt.z - 4.4 + q.y), yaw: Float(i) * 0.5 - 0.9, scale: Vec3(1, 0.7, 1) * q.z))
        }
        for (i, x) in [Float(68.9), 70.2, 71.4].enumerated() { d.kit.prop(.frostPatch, .trs(Vec3(x, 44.03, gateAt.z - 4.3 + 0.35 * Float(i % 2)), yaw: Float(i) * 1.9, scale: Vec3(1.7, 0.5, 1.7))) }
        dress(&d, yard, spires: 3, drifts: 6, flowers: 26); dress(&d, bend, spires: 2, drifts: 3, flowers: 12)
        seeds(&d, longRun, from: 0.25, to: 0.9, count: 6); seeds(&d, farRun, from: 0.15, to: 0.85, count: 10, swing: 1.3)
        d.kit.fixture(.starRail, at: Vec2(127, -298.4), yaw: 0.05); d.kit.fixture(.spyglass, at: Vec2(122.6, -296.5), yaw: 0.9)
        d.kit.boostStrip(at: farRun.line[farRun.line.count / 3] + Vec3(0, 0.07, 0), yaw: yawOf(farRun.line[farRun.line.count / 3 + 1] - farRun.line[farRun.line.count / 3]))
    }

    /// Splinters of ice, wind-cut drifts and rime flowers, away from everything that matters.
    private static func dress(_ d: inout SkyRegionDraft, _ isle: Isle, spires: Int, drifts: Int, flowers: Int) {
        d.kit.scatter([.iceSpires], count: spires, on: isle, spacing: 4, trailGap: 1, edgeGap: 1.6, cluster: 0, scale: 0.6...1.2)
        d.kit.scatter([.snowBank, .snowDrift], count: drifts, on: isle, spacing: 3.4, trailGap: 1, edgeGap: 2.2, cluster: 0, scale: 0.7...1.2)
        d.kit.scatter([.frostFlower, .frostPatch, .frostFlower], count: flowers, on: isle, spacing: 0.7, trailGap: 0.5, edgeGap: 0.5, cluster: 0.55, scale: 0.8...1.3)
    }

    // MARK: Snowfield

    private static func fieldPlace(_ d: inout SkyRegionDraft) {
        for (p, yaw) in [(Vec2(158, -352.5), Float(-1.5)), (Vec2(134, -346), Float(0.9))] {
            d.kit.fixture(.iceKicker, at: p, yaw: yaw, clear: 3.2); let f = yawForward(yaw), q = p + Vec2(f.x, f.z) * 7.5
            d.kit.stuntRing(yaw < 0 ? 3952 : 3953, at: d.kit.on(q, lift: 3.4), yaw: yaw)
        }
        d.kit.stuntLanding(3954, at: d.kit.on(168, -350), radius: 2.4)
        for (p, s) in [(Vec2(174, -342), Float(1.5)), (Vec2(176, -358), 1.2), (Vec2(129, -340), 1.2), (Vec2(152, -330.5), 0.9)] { d.kit.fixture(.iceSpires, at: p, yaw: p.x, scale: s, sink: 0.1, clear: 2) }
        d.kit.fixture(.fallenShutter, at: Vec2(163.5, -341.5), yaw: 2.2, clear: 3.4)
        d.enemy(.gloamb, at: Vec2(143, -345), leash: 7); d.enemy(.wispmoth, at: Vec2(158, -363), lift: 1.9, leash: 7)
        d.kit.wayLamp(d.kit.on(146.5, -362), yaw: yawOf(Vec3(0, 0, 1)), room: 2); d.kit.wayLamp(d.kit.on(152.5, -364.5), yaw: yawOf(Vec3(-1, 0, 0)), room: 3); d.kit.wayLamp(d.kit.on(148, -342), yaw: yawOf(Vec3(0.5, 0, -1)), room: 2)
        d.glimmers(around: Vec2(168, -350), radius: 3.6, count: 6); d.pickup(.bigGlimmer, at: Vec2(168, -350)); d.pickup(.petal, at: Vec2(138, -368))
        for k in 0..<5 { d.pickup(.glimmer, at: fieldLine[2 + k * 2].xz) }
        dress(&d, field, spires: 5, drifts: 15, flowers: 70)
        seeds(&d, pipeRun, from: 0.12, to: 0.88, count: 11, swing: 2.4); seeds(&d, circuit, from: 0.1, to: 0.9, count: 9, swing: 1.2)
    }

    // MARK: The stopped orrery

    private static func orreryPlace(_ d: inout SkyRegionDraft) {
        // The sky clock itself stands in the middle of its ring, out of reach. Its sun is out.
        let base = Vec3(orrery.x, 41, orrery.z)
        d.kit.snowfield(Isle(base, radius: Vec2(8.5, 8.5), wobble: 0.10, depth: 16, bump: 0, cell: 1.6), glide: false)
        d.kit.prop(.orreryColumn, .trs(base, scale: Vec3(repeating: 1.5))); d.kit.prop(.orrerySun, .trs(base + Vec3(0, 20.6, 0), scale: Vec3(repeating: 1.7)))
        for (y, yaw, world, size) in [(Float(5.7), Float(0.9), MeshID.worldBanded, Float(1.9)), (5.7, 3.5, .worldMoon, 1.5), (11.7, 2.2, .worldIce, 1.6), (11.7, 5.2, .worldMoon, 1.1)] {
            let arm = simd_float4x4.trs(base + Vec3(0, y, 0), yaw: yaw, scale: Vec3(repeating: 1.5)); d.kit.prop(.orreryArm, arm)
            let tip = arm.point(Vec3(0, 0, -9)); d.kit.prop(world, .trs(tip + Vec3(0, 1.75 * size + 0.4, 0), yaw: yaw, scale: Vec3(repeating: size)))
        }
        d.kit.prop(.orreryRing, .translation(base + Vec3(0, 20.6, 0)) * .rotX(0.42) * .rotZ(0.20) * .scale(0.95)); d.kit.prop(.orreryRing, .translation(base + Vec3(0, 20.6, 0)) * .rotX(-0.95) * .rotZ(0.5) * .scale(0.72))
        d.kit.scatter([.iceSpires], count: 4, on: Isle(base, radius: Vec2(8.5, 8.5), wobble: 0.1), spacing: 3, edgeGap: 1, cluster: 0, scale: 0.7...1.1)
        d.kit.light(base + Vec3(0, 7, 0), radius: 16, color: Vec3(0.34, 0.55, 0.66))

        // The two stops: star maps underfoot, and something of the works.
        for c in [Vec3(85, 46, -341), Vec3(31.5, 46, -343)] {
            d.kit.fixture(.starFloor, .trs(c + Vec3(0, 0.03, 0), yaw: 0.4), tint: paler); let s: Float = c.x > orrery.x ? 1 : -1
            d.kit.fixture(.frostPillar, at: Vec2(c.x + s * 8, c.z + 7), clear: 1.4); d.kit.keepOut.append(Vec3(c.x, c.z, 6.4))
            if s > 0 { d.kit.fixture(.gearLarge, .trs(Vec3(95.2, 46.12, -341.5), yaw: 0.3), tint: bright); d.kit.keepOut.append(Vec3(95.2, -341.5, 3.2)) }
        }
        for (x, out) in [(Float(75.4), Float(1)), (41.2, -1)] { d.kit.fixture(.starRail, at: Vec2(x, -343), yaw: .pi / 2 * out) }
        d.kit.fixture(.starRail, at: Vec2(89.6, -327.6)); d.kit.fixture(.starRail, at: Vec2(86.5, -327.2), yaw: -0.1)
        for i in 1...9 { let a = lerp(Float(0.45), .pi - 0.45, Float(i) / 10); d.pickup(.glimmer, orrery + Vec3(cos(a) * 24, 1, sin(a) * 24)); if i % 2 == 0 { d.pickup(.glimmer, orrery + Vec3(cos(a) * 24, 1, -sin(a) * 24)) } }
        d.pickup(.bigGlimmer, orrery + Vec3(4, 1.2, -23.7)); d.pickup(.petal, at: Vec2(82, -334.5)); d.kit.stuntRing(3955, at: orrery + Vec3(0, 2.6, 24), yaw: .pi / 2, radius: 1.9)
        d.kit.wayLamp(d.kit.on(26, -335.5), yaw: yawOf(Vec3(1, 0, -1)), room: 4); d.kit.wayLamp(d.kit.on(84.5, -331.8), yaw: yawOf(Vec3(0, 0, -1)), room: 4)
        dress(&d, eastStop, spires: 1, drifts: 2, flowers: 8); dress(&d, westStop, spires: 1, drifts: 2, flowers: 8)
        seeds(&d, homeward, from: 0.15, to: 0.95, count: 6); seeds(&d, span, from: 0.2, to: 0.8, count: 4)
    }

    // MARK: Hall of the telescope

    private static func hallPlace(_ d: inout SkyRegionDraft) {
        let c = Vec3(-17, 46, -346), t = simd_float4x4.trs(c)
        d.kit.fixture(.starFloor, .translation(Vec3(0, 0.03, 0)) * t, tint: paler); for k in 0..<12 { d.kit.fixture(.starFloorArc, .trs(c + Vec3(0, 0.03, 0), yaw: Float(k) / 12 * 2 * .pi), tint: paler) }
        d.kit.keepOut.append(Vec3(c.x, c.z, 13.6))
        // Twelve bays; the two where the sleds came through have fallen, and one more with the dome.
        for k in 0..<12 where ![0, 9, 10].contains(k) { d.kit.fixture(k == 4 ? .hallGate : .hallWall, .trs(c, yaw: Float(k) / 12 * 2 * .pi)) }
        d.kit.prop(.brokenDome, .trs(c + Vec3(0, 5, 0), yaw: -0.5))
        d.kit.fixture(.skyGlassMount, .trs(c + Vec3(-4.4, 0, 3.2), yaw: 0)); d.kit.prop(.skyGlass, .translation(c + Vec3(-4.4, 7, 3.2)) * .rotY(-0.5) * .rotX(0.62)); d.kit.keepOut.append(Vec3(c.x - 4.4, c.z + 3.2, 4))
        d.checkpoint(32, post: Vec2(-6.6, -339.4), stand: Vec2(-7.2, -342), facing: Vec2(-15, -352))
        d.kit.fixture(.spyglass, at: Vec2(-3.5, -358), yaw: -0.6)
        d.kit.fixture(.frostPillarBroken, at: Vec2(-1.5, -352.5), yaw: 2, clear: 2); d.kit.fixture(.fallenShutter, at: Vec2(-0.5, -334.5), yaw: 0.9, clear: 3)
        d.enemy(.gloamb, at: Vec2(-13, -339), leash: 6, as: .lidling); d.enemy(.gloamb, at: Vec2(-21, -354), leash: 6)
        d.kit.light(c + Vec3(0, 3.4, -4), radius: 13, color: Vec3(0.34, 0.52, 0.60)); d.kit.light(c + Vec3(6, 3, 4), radius: 11, color: Vec3(0.26, 0.42, 0.50))
        for a in [Float(-0.5), 0.1, 0.7, 1.3] { d.pickup(.glimmer, at: Vec2(-17, -346) + Vec2(cos(a), -sin(a)) * 8.4) }; d.pickup(.petal, at: Vec2(-26, -339))
        dress(&d, hall, spires: 3, drifts: 5, flowers: 24)
        for k in [1, 2, 5, 7, 11] { let a = Float(k) / 12 * 2 * .pi, p = c + yawForward(a) * 13.2; d.kit.prop(.icicleRow, .trs(p + Vec3(0, 4.9, 0), yaw: a)) }
    }

    // MARK: The northern runs

    private static func northPlaces(_ d: inout SkyRegionDraft) {
        seeds(&d, northRun, from: 0.15, to: 0.85, count: 7, swing: 1.2); seeds(&d, lowPipe, from: 0.15, to: 0.85, count: 9, swing: 2.4); seeds(&d, lastRun, from: 0.12, to: 0.88, count: 9)
        d.kit.boostStrip(at: northRun.line[northRun.line.count / 3] + Vec3(0, 0.07, 0), yaw: yawOf(northRun.line[northRun.line.count / 3 + 1] - northRun.line[northRun.line.count / 3]))
        d.kit.fixture(.frostPillar, at: Vec2(-10, -404.6), clear: 1.4); d.kit.fixture(.frostPillarBroken, at: Vec2(-8, -406.5), yaw: 0.4, clear: 2); d.kit.fixture(.starRail, at: Vec2(-17, -421.2), yaw: 0.1)
        d.kit.fixture(.gearLarge, .translation(d.kit.on(17.5, -438.5) + Vec3(0, 1.1, 0)) * .rotZ(0.5) * .rotX(0.2)); d.kit.keepOut.append(Vec3(17.5, -438.5, 3.2))
        d.kit.wayLamp(d.kit.on(-17.5, -419.5), yaw: yawOf(Vec3(0, 0, 1)), room: 6); d.kit.wayLamp(d.kit.on(33, -432.5), yaw: yawOf(Vec3(-1, 0, 0.3)), room: 7); d.kit.wayLamp(d.kit.on(63, -385.6), yaw: yawOf(Vec3(0, 0, -1)), room: 8)
        d.enemy(.wispmoth, at: Vec2(20, -426), lift: 1.9, leash: 6, as: .drizzle); d.pickup(.petal, at: Vec2(-20, -406)); d.pickup(.bigGlimmer, at: Vec2(31, -439))
        dress(&d, rookery, spires: 2, drifts: 3, flowers: 16); dress(&d, lea, spires: 2, drifts: 3, flowers: 16); dress(&d, foot, spires: 2, drifts: 4, flowers: 22)
    }

    // MARK: The last climb, on foot

    private static func climb(_ d: inout SkyRegionDraft) {
        d.checkpoint(33, post: Vec2(72.6, -396), stand: Vec2(70.4, -395), facing: Vec2(62, -402))
        d.kit.rideStand(.sled, at: Vec2(75.5, -388), yaw: 2.6); d.kit.fixture(.clockTrain, .trs(d.kit.on(75, -401.6), yaw: .pi - 0.3), tint: bright); d.kit.keepOut.append(Vec3(75, -401.6, 3))
        // Up the stair, over a stopped wheel of the clock, on to the porch, and up the last steps.
        let low = Vec3(62, 41, -401.4), landing = Vec3(62, 43.4, -406.1), wheel = Vec3(68.6, 44.9, -404.0)
        d.kit.crag(Vec3(62, 37.6, -406), size: Vec3(3.2, 5, 3.2)); d.kit.fixture(.frostStairs, .trs(low)); d.kit.fixture(.starTile, .trs(landing))
        d.kit.fixture(.gearLarge, .trs(wheel, yaw: 0.2), tint: bright); d.kit.prop(.gearSmall, .trs(wheel + Vec3(4.0, -0.35, -1.0), yaw: 0.4), tint: bright); d.kit.addVisual(shaft(from: wheel - Vec3(0, 0.3, 0), to: wheel - Vec3(0, 7, 0)))
        d.kit.light(landing + Vec3(0, 2, 0), radius: 8, color: Vec3(0.34, 0.54, 0.64)); d.kit.light(wheel + Vec3(0, 2, 0), radius: 8, color: Vec3(0.34, 0.54, 0.64))
        d.walk([Vec2(64.5, -396), Vec2(62, -398)]); d.step(.walk, d.kit.on(62, -402)); d.step(.walk, landing + Vec3(0, 0, 0.4)); d.step(.walk, landing + Vec3(1.2, 0, 0.6))
        d.step(.jump, wheel); d.step(.jump, d.kit.on(70, -408.6))
        d.kit.noRide(Vec3(66, 44, -407), radius: 10, height: 9)

        d.checkpoint(30, post: Vec2(66.9, -411.4), stand: Vec2(68.8, -410.8), facing: hub.xz); d.pickup(.petal, at: Vec2(73.2, -410.4))
        let foot = d.kit.on(70, -412.8), top = Vec3(70, hub.y, hub.z + floorRadius - 0.1)
        d.kit.stairs(from: foot, to: top, width: 3.6); for i in 0...4 { let p = lerp(foot, top, Float(i) / 4); d.kit.keepOut.append(Vec3(p.x, p.z, 2.5)) }
        d.step(.walk, foot + Vec3(0, 0, 0.6)); d.step(.walk, hub + Vec3(0, 0, 20)); for z in [Float(13), 6.5, 0, -7.8, -15.6] { d.step(.walk, hub + Vec3(0, 0, z)) }
        for p in [landing + Vec3(-1, 1, 0), wheel + Vec3(0, 1, 0), Vec3(70, hub.y + 1, -419.6)] { d.pickup(.glimmer, p) }; d.pickup(.glimmer, at: Vec2(70, -414.6))
        d.kit.prop(.frostPatch, at: Vec2(73.6, -412.8)); d.kit.prop(.iceSpires, at: Vec2(66.4, -413.9), scale: 0.45)
    }
    private static func shaft(from a: Vec3, to b: Vec3) -> MeshData { var m = MeshBuilder(); m.tube([a, b], radii: [0.42, 0.34], segments: 12, Rime.bronzeDark); return m.mesh }

    // MARK: Arena

    /// Direction on the ring; 0 = south (the way in), counter-clockwise from above.
    private static func spoke(_ a: Float, _ r: Float) -> Vec3 { hub + Vec3(sin(a), 0, cos(a)) * r }

    private static func arena(_ d: inout SkyRegionDraft) {
        paving(&d)
        d.enemy(.boss, at: hub.xz, leash: 18)                      // keeps the bell inside the pillars

        // What is left of the parapet. Open to the south for the stairs, and to the north behind the lantern.
        let blocks = 44
        for i in 0..<blocks {
            let a = (Float(i) + 0.5) / Float(blocks) * 2 * .pi, off = abs(wrapAngle(a))
            guard off > 0.17, off < .pi - 0.2, d.kit.rng.unit() > 0.14 else { continue }
            block(&d, spoke(a, floorRadius - 0.1), size: Vec3(2.72, 0.55 + 0.85 * (0.5 + 0.5 * Noise.value(Vec3(Float(i) * 0.45, 3, 1))), 0.8), yaw: a + d.kit.rng.range(-0.04, 0.04))
        }
        // Pillars between floor and parapet, some snapped short, each with rime glowing at its foot.
        for i in 0..<10 {
            let a = (Float(i) + 0.5) / 10 * 2 * .pi, p = spoke(a, 18.9)
            d.kit.fixture(i % 3 == 1 ? .frostPillarBroken : .frostPillar, .trs(p, yaw: a, scale: Vec3(1, i % 3 == 1 ? 1 : 1.2, 1)))
            d.kit.light(spoke(a, 17.4) + Vec3(0, 1.8, 0), radius: 9.5, color: i % 2 == 0 ? Vec3(0.75, 0.62, 0.42) : Vec3(0.42, 0.70, 0.80)); d.kit.prop(.frostPatch, at: spoke(a + 0.085, 18.5).xz, yaw: a, sink: 0)
        }
        // Waist-high cover to duck behind and lob seeds over.
        for a in [Float(0.8), 2.3, -2.3, -0.8] {
            block(&d, spoke(a, 15), size: Vec3(3.2, 1.05, 0.8), yaw: a); block(&d, spoke(a + 0.13, 15.3), size: Vec3(1.1, 0.6, 0.95), yaw: a + 0.3)
            d.pickup(.petal, at: spoke(a, 16.5).xz)
        }
        d.glimmers(around: hub.xz, radius: 11, count: 8, phase: .pi / 8)

        // The Skyhearth lantern in front of the last ring of the clock, stopped upright.
        d.object(.greatLantern(index: 3), at: spoke(.pi, 18.4).xz, yaw: .pi, scale: 1.15, clear: 3)
        d.kit.prop(.orreryRing, .translation(spoke(.pi, 23.4) + Vec3(0, 6.6, 0)) * .rotX(.pi / 2)); d.kit.prop(.orreryRing, .translation(spoke(.pi, 23.4) + Vec3(0, 6.6, 0)) * .rotX(.pi / 2 - 0.5) * .rotZ(0.35) * .scale(0.76))
        d.kit.light(spoke(.pi, 17) + Vec3(0, 3, 0), radius: 11, color: Vec3(0.55, 0.85, 0.95))
    }

    /// Solid worn stone under a cap of snow, a little sunk so no edge floats.
    private static func block(_ d: inout SkyRegionDraft, _ p: Vec3, size: Vec3, yaw: Float) {
        var b = MeshBuilder()
        b.box(size + Vec3(0, 0.1, 0), bevel: 0.1, .init(theme.stone * d.kit.rng.range(0.85, 1.12), .stone), .trs(p + Vec3(0, size.y / 2 - 0.05, 0), yaw: yaw) * .rotZ(d.kit.rng.range(-0.02, 0.02)))
        b.rime(from: 0, 0.9, above: 0.6); d.kit.addSolid(b.mesh)
    }

    /// The great star map: slate laid in rings, bronze between them, constellations let into the stone. Collision is one plain disc.
    private static func paving(_ d: inout SkyRegionDraft) {
        var m = MeshBuilder()
        m.lathe([Vec2(floorRadius, -0.5), Vec2(floorRadius, -0.02)], segments: 72, .init(theme.rockMid, .stone), .translation(hub))
        m.disc(radius: floorRadius, segments: 72, .init(theme.rockDeep, .stone), .translation(hub - Vec3(0, 0.02, 0)))
        let lines: [Float] = [13.4, 17]; var r: Float = 10.02, row = 0
        while r < floorRadius - 0.5 {
            let next = lines.first { $0 > r + 0.2 } ?? floorRadius, rows = max(Int(((next - r) / 1.7).rounded()), 1), step = (next - r) / Float(rows)
            for _ in 0..<rows {
                let count = max(Int(2 * .pi * (r + step / 2) / 2.3), 8), turn = Float(row % 2) * 0.5, gap = 0.035 / (r + step / 2)
                for k in 0..<count {
                    let a = (Float(k) + turn) / Float(count) * 2 * .pi, b = a + 2 * .pi / Float(count), tone = lerp(Rime.slate, Rime.slatePale, 0.10 + 0.50 * d.kit.rng.unit()) * (row % 3 == 1 ? 0.86 : 1)
                    m.band(r + 0.035, r + step - 0.035, from: a + gap, to: b - gap, segments: 2, y: 0, .init(tone, .stone), .translation(hub))
                }
                r += step; row += 1
            }
            if next < floorRadius { m.band(next, next + 0.16, segments: 90, y: 0.004, .init(lerp(teal, ember, next > 15 ? 0.75 : 0), .glow, emissive: 0.55), .translation(hub)); r = next + 0.16 }
        }
        // Constellations round the outer ring, drawn from star to star.
        for k in 0..<9 {
            let a = (Float(k) + 0.5) / 9 * 2 * .pi; var last: Vec3?
            for j in 0..<5 {
                let p = spoke(a + (Float(j) - 2) * 0.085 + d.kit.rng.range(-0.015, 0.015), 15.2 + d.kit.rng.range(-1.2, 1.3)), q = Vec3(p.x, hub.y, p.z)
                m.flatStar(j == k % 5 ? 0.34 : 0.20, y: 0.010, .init(Vec3(0.86, 0.90, 0.86), .glow, emissive: 0.8), .translation(q)); if let last { m.inlay(last, q, 0.05, y: 0.006, Rime.bronze) }; last = q
            }
        }
        d.kit.addVisual(m.mesh)
        let map = hub + Vec3(0, 0.004, 0); d.kit.prop(.starFloor, .translation(map), tint: paler); for k in 0..<12 { d.kit.prop(.starFloorArc, .trs(map, yaw: Float(k) / 12 * 2 * .pi), tint: paler) }
        var c = MeshBuilder(); c.cylinder(bottom: floorRadius, top: floorRadius, height: 0.6, segments: 64, .init(.zero), .translation(hub - Vec3(0, 0.6, 0)))
        d.kit.addCollider(c.mesh)
    }

    // MARK: Sky

    private static func sky(_ d: inout SkyRegionDraft) {
        d.cloudSea(min: Vec2(-70, -500), max: Vec2(210, -262), y: 3...11, count: 60, scale: 9...16, tint: Vec3(0.21, 0.30, 0.40))
        // Rings of the clock over the whole place, so wide that one only ever sees a part of them, with their worlds still on them.
        for (r, y, tilt, roll) in [(Float(12.5), Float(118), Float(0.20), Float(0.10)), (9.2, 104, -0.16, 0.24)] {
            let t = simd_float4x4.translation(Vec3(64, y, -365)) * .rotX(tilt) * .rotZ(roll); d.kit.prop(.orreryRing, t * .scale(r))
            for (k, w) in [MeshID.worldBanded, .worldIce, .worldMoon].enumerated() {
                let a = Float(k) * 2.2 + r, p = t.point(Vec3(sin(a), 0, cos(a)) * r * 10); d.kit.prop(w, .translation(p) * .rotZ(roll) * .scale(r * (k == 0 ? 0.95 : 0.62)))
            }
        }
        // Broken pieces adrift, too far out for even a dash.
        for (p, s) in [(Vec3(112, 38, -432), Float(1.5)), (Vec3(100, 52, -462), 1.1), (Vec3(38, 54, -470), 1.2), (Vec3(-32, 40, -448), 1.4), (Vec3(104, 36, -318), 1.3), (Vec3(8, 39, -310), 1.5), (Vec3(-40, 52, -305), 1.2), (Vec3(180, 40, -400), 1.4)] {
            let isle = d.kit.snowfield(Isle(p, radius: Vec2(4.2, 3.6) * s, depth: 8 * s, bump: 0.1, cell: 1.6), glide: false); d.kit.prop(p.y > 45 ? .iceSpires : .frostPillarBroken, at: p.xz, yaw: p.x, scale: s)
            d.kit.scatter([.frostPatch, .snowDrift], count: 3, on: isle, spacing: 1.2, edgeGap: 0.6, cluster: 0)
        }
    }
}

extension TerrainKit {
    /// A way lamp clamped to the rim of the ring road.
    mutating func wayLampOnRing(_ p: Vec3, yaw: Float, room: Int) {
        let t = simd_float4x4.trs(p - Vec3(0, 0.15, 0), yaw: yaw); prop(.frostLamp, t)
        let flame = t.point(Observatory.flame(.frostLamp)!.at); light(flame, radius: 7.5, color: Vec3(0.20, 0.36, 0.44)); Observatory.track.append(.init(flame: flame, room: room))
    }
}
