import Foundation
import simd

/// Region 0, Tumblewick: a village of lamp-makers in a sunken hollow, terraced around a fountain that ran with light once.
/// Homes are old boats set down keel up, a giant seed-head, plaited roots. A mill race strides over the lane and along the roofs.
/// Route: Daka's door -> the hollow -> spring terraces (Ember Toss) -> orchard -> Lantern Hill -> wood gate.
enum LevelMeadow {
    /// A still, misty morning: low sun through leaves, bark and moss, lamps still burning.
    private static let look = EnvironmentLook(sunDirection: Vec3(-0.62, 0.52, 0.42).unit, sunColor: Vec3(3.2, 2.55, 1.80), ambientSky: Vec3(0.40, 0.47, 0.56), ambientGround: Vec3(0.27, 0.26, 0.19),
                                              skyZenith: Vec3(0.24, 0.37, 0.52), skyHorizon: Vec3(0.80, 0.78, 0.68), fogColor: Vec3(0.62, 0.66, 0.62), fogDensity: 0.0062)
    private static let land = TerrainTheme(grass: Vec3(0.29, 0.40, 0.23), grassWarm: Vec3(0.41, 0.45, 0.26), grassDeep: Vec3(0.18, 0.30, 0.21), lip: Vec3(0.26, 0.36, 0.21), path: Vec3(0.60, 0.49, 0.37), pathEdge: Vec3(0.35, 0.36, 0.24), soil: Vec3(0.36, 0.28, 0.21),
                                           rockLight: Vec3(0.64, 0.58, 0.50), rockMid: Vec3(0.48, 0.43, 0.38), rockDeep: Vec3(0.29, 0.27, 0.30), stone: Vec3(0.64, 0.62, 0.57), water: Vec3(0.20, 0.40, 0.40), foam: Vec3(0.80, 0.88, 0.86), wood: Vec3(0.50, 0.37, 0.25))

    static func build(_ l: inout LevelData) {
        l.regions.append(RegionInfo(name: RegionNames.title[0], subtitle: RegionNames.subtitle[0], min: Vec3(-125, -30, -237), max: Vec3(125, 45, 40), look: look,
                                    killY: -13, ambientParticle: .petal, ambientColor: Vec3(0.95, 0.84, 0.58)))
        var a = RegionAuthor(region: 0, kit: TerrainKit(theme: land, min: Vec2(-130, -250), max: Vec2(130, 45), seed: 11))
        a.kit.makeRoom(region: 0)
        a.kit.trails = trails + MeadowWood.trails
        let land = isles(&a), wood = MeadowWood.isles(&a)
        MeadowWood.ways(&a)
        water(&a)
        village(&a)
        adventure(&a)
        let small = secrets(&a, land)
        MeadowWood.things(&a)
        planting(&a, land, small); MeadowWood.planting(&a, wood)
        MeadowWood.detours(a.kit, &l)
        a.finish(into: &l)
    }

    // MARK: Layout

    private static let hill = Vec2(-24, -106), hillTop: Float = 15
    /// Points on Lantern Hill: degrees around the summit, distance, height.
    private static let mill = Vec2(-50, -83), millYaw: Float = -2.5          // facing the hamlet
    private static func around(_ deg: Float, _ r: Float, _ y: Float) -> Vec3 { let a = deg * .pi / 180; return Vec3(hill.x + cos(a) * r, y, hill.y + sin(a) * r) }
    private static let climb = Curve.smooth([around(24, 17.6, 5), around(58, 16.6, 6), around(95, 14.6, 7.8), around(135, 13, 9.4), around(180, 11.2, 11), around(225, 9.2, 12.6), around(265, 7.2, 14.1), around(296, 5, 15)])
    private static let descent = Curve.smooth([around(322, 4.4, 15), around(345, 7, 13.5), around(1, 10.6, 11.2), around(352, 14.6, 8.8), around(332, 17.4, 7), around(316, 20.4, 6)])
    private static let brook = Curve.smooth([Vec3(19, 0.95, -31), Vec3(12, 0.8, -36), Vec3(6.4, 0.65, -42), Vec3(3.2, 0.5, -50), Vec3(-4, 0.35, -57.6), Vec3(-14, 0.25, -61.4), Vec3(-24, 0.15, -62), Vec3(-34, 0.05, -59.5), Vec3(-43.9, -0.05, -54)])
    // The hollow. Everything in the village is laid out around the fountain: degrees (0 = +x, 90 = +z), distance.
    private static let fountain = Vec2(-16, -40), floorY: Float = -3.4, lowY: Float = -1.95, highY: Float = -0.6
    private static func round(_ deg: Float, _ r: Float) -> Vec2 { let a = deg * .pi / 180; return fountain + Vec2(cos(a), sin(a)) * r }
    private static func rise(_ p: Vec2, _ y: Float) -> Vec3 { Vec3(p.x, y, p.y) }
    private static let slipway: Float = 222, bridgeStart = Vec2(1.3, -44.4), bridgeEnd = Vec2(8.0, -47.6), terraceFoot = Vec2(13, -49.5)
    private static let lane = Curve.smooth([Vec3(-2, 1, -20.6), Vec3(-4.7, 0.75, -24.6), Vec3(-7.5, -0.65, -28.8), Vec3(-9.5, -1.9, -32.8), Vec3(-10, -1.95, -35)])
    private static let laneUp = Curve.smooth([Vec3(-9.8, -1.95, -34.6), Vec3(-8.2, -1.6, -37.4), Vec3(-5.4, -0.7, -39.6), Vec3(-2.2, -0.05, -42), Vec3(0.4, 0.8, -43.9), Vec3(2, 0.9, -44.7)])
    private static let steps = [Vec3(-10.6, -1.95, -35.2), Vec3(-13.3, -3.4, -37.7)]
    private static let southRamp = [rise(round(277, 11.4), highY), rise(round(277, 17.6), 0.95)]
    private static let lookout = Vec2(-37, -48.6), lookoutClimb = Curve.smooth([Vec3(-27.4, -0.6, -37.8), Vec3(-31.4, 0.9, -37.2), Vec3(-35.4, 2.1, -38.8), Vec3(-38, 3.5, -42.2), Vec3(-38.2, 4.9, -46), Vec3(-37, 5.4, -48.6)])
    private static let garden = Vec2(-13, -70)
    private static let race = [Vec3(22.0, 5.08, -28.9), Vec3(17, 5.0, -27.6), Vec3(9, 4.92, -26.9), Vec3(1, 4.85, -26.6), Vec3(-5.6, 4.78, -26.0), Vec3(-10.6, 4.35, -25.8), Vec3(-16.2, 3.55, -27.2), Vec3(-20.3, 3.15, -29.9), Vec3(-22.3, 2.9, -33.1)]
    private static let orchardWalk = [Vec2(31, -81.8), Vec2(32.5, -87), Vec2(34, -92), Vec2(31.5, -97.5), Vec2(25.5, -100), Vec2(19.5, -99), Vec2(15, -97.2)]

    private static func arc(_ a: Float, _ b: Float, _ r: Float) -> [Vec2] { stride(from: a, through: b, by: (b - a) / 10).map { round($0, r) } }
    private static let trails = [Trail([Vec2(0, 7), Vec2(0, 0), Vec2(-0.4, -5), Vec2(0, -12)]), Trail([Vec2(0, -15.4)] + lane.map(\.xz), width: 2.8), Trail(laneUp.map(\.xz), width: 2.5), Trail([bridgeEnd, Vec2(9.9, -48.8), terraceFoot]),
                                 Trail(steps.map(\.xz), width: 2.4), Trail(arc(0, 360, 3.6), width: 2.0), Trail(arc(60, 344, 7.4), width: 1.7), Trail(arc(64, 200, 10.6), width: 1.6), Trail(arc(242, 356, 10.7), width: 1.6), Trail(southRamp.map(\.xz) + [Vec2(-14, -65), Vec2(-13.4, -66.4)], width: 1.9),
                                 Trail(lookoutClimb.map(\.xz), width: 1.7), Trail([Vec2(-19.4, -66), Vec2(-23.5, -68.4), Vec2(-27, -70)], width: 1.7), Trail([Vec2(-13.8, -65), Vec2(-17, -65.2), Vec2(-20, -66.2)], width: 1.7), Trail([Vec2(-2.6, -21.5), Vec2(2, -23), Vec2(7, -24.4)], width: 1.7),
                                 Trail([terraceFoot, Vec2(16, -43.6), Vec2(21.5, -42.6), Vec2(26.6, -44.4)], width: 1.8),
                                 Trail(orchardWalk, width: 2.4), Trail([Vec2(-1.7, -100)] + climb.map(\.xz), width: 2.6, smooth: false), Trail(descent.map(\.xz), width: 2.4, smooth: false),
                                 Trail([Vec2(-7.4, -125.6), Vec2(-3.4, -128), Vec2(0, -130), Vec2(0, -138)]),
                                 Trail([Vec2(0, -222), Vec2(0, -238.6)], width: 3.4)]

    private struct Land { var landing, stoop, home, spring, step, terrace, orchard, hill, mill, gate: Isle }

    private static func isles(_ a: inout RegionAuthor) -> Land {
        let landing = a.kit.isle(Isle(Vec3(0, 0, 1), radius: Vec2(14, 12.5), wobble: 0.1, depth: 13, pins: [Vec2(0, -10.4), Vec2(14, 1), Vec2(-13.6, 0)], features: [.flat(.zero, radius: 6, y: 0, blend: 4)]))
        // A knee-high ledge right across the way: running alone cannot carry anyone past it, so the first jump is learnt before the first gap.
        let stoop = a.kit.isle(Isle(Vec3(0, 1.1, -9.4), radius: Vec2(10.8, 2.8), wobble: 0.04, depth: 8, bump: 0, cell: 0.8))
        var village = Isle(Vec3(fountain.x, 1, fountain.y), radius: Vec2(43, 31), wobble: 0.13, depth: 30, bump: 0.55, pins: [Vec2(0, -14.7), Vec2(20.5, -15.2), Vec2(-28, -71), Vec2(-44, -54), Vec2(-54, -43)], features: [
            .hill(lookout, radius: 10, height: 3), .hill(Vec2(30, -31), radius: 15, height: 1.6), .hill(Vec2(4, -68), radius: 9, height: 2.4), .flat(Vec2(12, -49.6), radius: 4, y: 1, blend: 4), .flat(Vec2(7.5, -24.6), radius: 5, y: 1, blend: 3), .flat(garden, radius: 6.5, y: 1.1, blend: 4),
            .river(brook, width: 4.6, depth: 0.5), .flat(Vec2(19, -31), radius: 3.6, y: 1.15, blend: 3), .bowl(Vec2(19, -31), radius: 4.4, depth: 0.95),
            .road(lookoutClimb, width: 2, blend: 1.6), .flat(lookout, radius: 2.6, y: 5.4, blend: 2.2), .road(lane, width: 3, blend: 0.9), .road(laneUp, width: 2.8, blend: 0.9), .road(steps, width: 2.6, blend: 0.4), .road(southRamp, width: 2.2, blend: 0.5),
            .road([rise(round(slipway, 3.2), floorY), rise(round(slipway, 19.6), floorY)], width: 3.7, blend: 0.16)])
        village.offset = Vec2(16, -6); village.steps = [.init(radius: 5, y: floorY), .init(radius: 9.6, y: lowY, wobble: 0.08), .init(radius: 16.8, y: highY, wobble: 0.07)]
        let home = a.kit.isle(village)
        a.kit.terraceWalls(village)
        for s in [Float(-1), 1] { let d = round(slipway, 1) - fountain, n = Vec2(-d.y, d.x) * s * 1.93; a.kit.dryWall([fountain + d * 5 + n, fountain + d * 19.5 + n]) }
        do { let d = round(slipway, 1) - fountain, n = Vec2(-d.y, d.x) * 1.9; a.kit.dryWall([fountain + d * 19.7 - n, fountain + d * 19.7 + n]) }
        // Springhead: a cliff pool whose water tumbles into the brook.
        let spring = a.kit.isle(Isle(Vec3(27.5, 5.2, -31), radius: Vec2(7.2, 6), wobble: 0.1, depth: 5.4, mesa: true, bump: 0.15, cell: 0.8, pins: [Vec2(20.6, -31), Vec2(28.5, -37)], features: [.bowl(Vec2(25.6, -31), radius: 4, depth: 0.95), .channel([Vec2(25, -31), Vec2(19, -31)], width: 2.8, depth: 0.6)]))
        a.kit.stairs(from: a.kit.on(26.6, -44.4), to: Vec3(28.5, 5.2, -36.6), width: 2.4)
        // Acorn Terraces: one jump up, then a double jump.
        let step = a.kit.isle(Isle(Vec3(20, 2.9, -50), radius: Vec2(6.4, 5.4), wobble: 0.08, depth: 3.4, mesa: true, bump: 0, cell: 0.8, pins: [Vec2(14.6, -49.6)]))
        let terrace = a.kit.isle(Isle(Vec3(28.5, 5.7, -56), radius: Vec2(7.4, 6.2), wobble: 0.08, depth: 6, mesa: true, bump: 0, cell: 0.9, pins: [Vec2(23.8, -51.6), Vec2(29.5, -62)]))
        let orchard = a.kit.isle(Isle(Vec3(30, 5, -94), radius: Vec2(17.5, 15), wobble: 0.12, depth: 17, pins: [Vec2(31, -80), Vec2(13.6, -97)], features: [
            .flat(Vec2(31, -82), radius: 2.5, y: 5, blend: 3), .hill(Vec2(38.5, -101), radius: 8, height: 2), .hill(Vec2(21, -89), radius: 7, height: 1.4), .flat(Vec2(14.5, -97), radius: 2.5, y: 5, blend: 3)]))
        let hillIsle = a.kit.isle(Isle(Vec3(-22, 5, -104), radius: Vec2(23.5, 21.5), wobble: 0.1, depth: 24, bump: 0.3, cell: 1, pins: [Vec2(0, -100), Vec2(-9.4, -122), Vec2(-45, -98)], features: [
            .hill(hill, radius: 19, height: 9.6), .flat(hill, radius: 5, y: hillTop, blend: 3), .road(climb, width: 3, blend: 2.6), .road(descent, width: 2.6, blend: 2.4), .flat(Vec2(-1.5, -100), radius: 2.5, y: 5, blend: 4)]))
        let mill = a.kit.isle(Isle(Vec3(-48, 4, -82), radius: Vec2(10.5, 9), wobble: 0.13, depth: 12, pins: [Vec2(-39.6, -78), Vec2(-46, -91), Vec2(-57.8, -83.4)], features: [.flat(Vec2(-50, -83), radius: 4, y: 4.6, blend: 4)]))
        return Land(landing: landing, stoop: stoop, home: home, spring: spring, step: step, terrace: terrace, orchard: orchard, hill: hillIsle, mill: mill, gate: gateDisc(&a))
    }

    /// Where the hill road ends and the ride road begins.
    private static let landingPin = Vec2(-7.6, -125)
    /// From the foot of the hill to the gate, once round the drifting rocks.
    static let gateRoad = RideRoad.along([Vec3(0, 6, -135.6), Vec3(3.1, 6, -145.1), Vec3(15, 7, -158.8), Vec3(22.8, 8.6, -174.3), Vec3(18.7, 9, -188.3), Vec3(2.5, 7.8, -200.5), Vec3(-2.1, 6.6, -211.8), Vec3(0, 6, -223)], width: 5.6)

    private static func gateDisc(_ a: inout RegionAuthor) -> Isle {
        let old = Vec3(0, 6, -130), c = Anchor.meadowToGrotto
        let meet = a.kit.isle(Isle(old, radius: Vec2(9, 9), wobble: 0.05, depth: 12, bump: 0, cell: 0.9, pins: [landingPin, Vec2(0, -138.6), Vec2(8.2, -134.2), Vec2(-8.2, -134.2)]))
        a.kit.scatter([.bush, .fern, .bush], count: 14, on: meet, spacing: 1.2, trailGap: 0.7, edgeGap: 0.7, cluster: 0, scale: 0.7...1.1, tint: MeadowWood.calm, where: { simd_distance($0.xz, MeadowWood.crossingLamp) > 3.6 })
        let disc = a.kit.isle(Isle(c, radius: Vec2(9, 9), wobble: 0.05, depth: 12, bump: 0, cell: 0.9, pins: [Vec2(0, c.z - 8.6), Vec2(8.2, c.z - 4.2), Vec2(-8.2, c.z - 4.2)]))
        a.kit.gateArch(at: Vec3(c.x, c.y, c.z - 4), yaw: 0, reach: 8.4)
        a.object(.gate(requiresLantern: 0), at: Anchor.gate(0).xz, clear: 2.4, below: c.y + 0.5)
        a.kit.causeway(gateRoad)
        a.kit.rideStand(.bike, at: Vec2(0.4, -22.4), yaw: 0.5, gift: true)
        a.kit.roadside(gateRoad, [.rockSmall, .bush, .flowerA, .flowerB, .fern], every: 2.6)
        a.kit.boostStrip(at: a.kit.on(gateRoad.line[12].xz), yaw: yawOf(gateRoad.line[14] - gateRoad.line[11]))
        return disc
    }

    // MARK: Water

    private static func water(_ a: inout RegionAuthor) {
        a.kit.pool(Vec3(25.4, 4.86, -31), radius: 2.8)
        a.kit.waterfall(Vec3(21.2, 4.8, -31), direction: Vec3(-1, 0, 0), width: 1.7, drop: 3.9)
        a.kit.pool(Vec3(19, 0.96, -31), radius: 3.3)
        a.kit.river(brook, width: 4.6)
        a.kit.waterfall(Vec3(-43.9, -0.05, -54), direction: Vec3(-1, 0, 0.05), width: 3.6, drop: 22)
        a.kit.bridge(from: a.kit.on(bridgeStart, lift: 0.04), to: a.kit.on(bridgeEnd, lift: 0.04), width: 2.6, sag: -0.55)
        a.kit.bridge(from: a.kit.on(-14, -58.2, lift: 0.04), to: a.kit.on(-14, -64.6, lift: 0.04), width: 2, sag: -0.45)
    }

    // MARK: Village

    private static func village(_ a: inout RegionAuthor) {
        a.reserve(10)                                                           // signs and acorn-folk of an earlier village
        a.kit.bridgeStub(at: a.kit.on(0, -12.15), toward: Vec3(0, 0, -1)); a.kit.bridgeStub(at: a.kit.on(0, -14.75), toward: Vec3(0, 0, 1))
        a.kit.home(.lampHouse, at: Vec2(6.9, 4.4), facing: Vec2(0.6, -2))
        a.kit.noTrees.append(Vec3(4.5, 3, 6.5)); a.kit.light(Vec3(5.2, 5.4, 2.4), radius: 9, color: Vec3(1.7, 1.0, 0.42))
        homes(&a); millRace(&a); market(&a); boathouse(&a); yard(&a); kitchenGarden(&a); lanterns(&a)
        a.kit.prop(.windmillTower, at: Self.mill, yaw: Self.millYaw)
        a.kit.keepOut.append(Vec3(Self.mill.x, Self.mill.y, 3)); a.kit.noProps.append(Vec3(Self.mill.x, Self.mill.y, 6.5))
    }
    private static func homes(_ a: inout RegionAuthor) {
        a.kit.prop(.fountainLamp, at: fountain, yaw: 0.6, sink: 0.10); a.kit.blocker(Vec3(fountain.x, floorY + 0.4, fountain.y), bottom: 0.9, top: 1.3, height: 3.6); a.kit.light(Vec3(fountain.x, floorY + 3, fountain.y), radius: 8, color: Vec3(1.1, 0.75, 0.4))
        // Who lives where: the knitter, the potter, the hedge-layer, the new father, the piper.
        for (id, deg, r, s) in [(MeshID.hullHouse, Float(93), Float(13.4), Float(0.94)), (.podHouse, 122, 13.5, 0.96), (.rootHouse, 151, 13.3, 1), (.hullHouseTeal, 256, 13.5, 0.92), (.podHouse, 299, 13.6, 0.80)] {
            let p = round(deg, r); a.kit.home(id, at: p, facing: fountain, scale: s, below: 0)
            a.kit.light(a.kit.on(round(deg, r - 3.7), lift: 2, below: 0), radius: 6, color: Vec3(1.5, 0.88, 0.38))
        }
        func thing(_ id: MeshID, _ deg: Float, _ r: Float, turn: Float = 0, scale: Float = 1, sink: Float = 0.02) { let p = round(deg, r), d = fountain - p; a.kit.prop(id, at: p, yaw: yawOf(Vec3(d.x, 0, d.y)) + turn, scale: scale, sink: sink, below: 0.4); a.kit.keepOut.append(Vec3(p.x, p.y, 1.1)) }
        thing(.yarnLine, 77, 13.2, turn: 0.9); thing(.potRack, 107.5, 12.8, turn: 0.1, scale: 0.92); thing(.cargo, 136.5, 13.6, turn: 2); thing(.cradle, 271.5, 13.8, turn: -0.5, scale: 0.95); thing(.reedOrgan, 312, 12.4, turn: 0.3)
        thing(.vegetableRow, 167, 11.9, turn: 1.2); thing(.beanTrellis, 164, 14.4, turn: 0.2); thing(.cargo, 287, 14.6, turn: 1)
        for deg in [Float(20), 120, 205, 300] { a.kit.prop(.lanternString, at: round(deg, 7.3), yaw: -deg * .pi / 180, scale: 0.86, below: -1) }
    }
    /// Water from the spring, carried over the lane and down along the roofs until it falls on the potter's wheel.
    private static func millRace(_ a: inout RegionAuthor) {
        a.kit.gutter(race, bare: [Vec3(-3.8, 3.2, -26.2)])
        guard let end = race.last else { return }
        let dir = (end - race[race.count - 2]).flat.unit, low = a.kit.on(end.xz + dir.xz * 0.9, below: -1)
        a.kit.waterfall(end + Vec3(0, 0.16, 0), direction: dir, width: 0.8, drop: end.y - low.y - 0.1)
        a.kit.pool(low + dir * 0.4 + Vec3(0, 0.07, 0), radius: 1.35)
        let hub = Vec3(end.x, low.y + 1.45, end.z) + dir * 1.75, side = Vec3(-dir.z, 0, dir.x)
        var hoop = MeshBuilder(); let face = simd_float4x4.translation(hub) * .rotY(yawOf(side))
        for z in [Float(-0.24), 0.24] { hoop.ring(1.24, 0.055, segments: 30, sides: 6, .init(a.kit.theme.wood * 0.75, .wood), face * .translation(Vec3(0, 0, z)) * .rotX(.pi / 2)) }
        hoop.limb([hub - side * 0.95, hub + side * 0.95], [0.08], steps: 1, segments: 8, .init(a.kit.theme.wood * 0.6, .wood))
        for s in [Float(-1), 1] { let top = hub + side * s * 0.82; for k in [Float(-0.55), 0.55] { hoop.limb([Vec3(top.x, low.y - 0.2, top.z) + dir * k, top], [0.09, 0.075], steps: 1, segments: 6, .init(a.kit.theme.wood * 0.7, .bark)) } }
        a.kit.addVisual(hoop.mesh); a.kit.blocker(box: Vec3(1.7, 2.6, 2.1), at: Vec3(hub.x, low.y, hub.z), yaw: yawOf(dir))
    }
    private static let wheel: (hub: Vec3, yaw: Float) = {
        let end = race[race.count - 1], dir = (end - race[race.count - 2]).flat.unit
        return (Vec3(end.x, lowY + 1.45, end.z) + dir * 1.75, yawOf(Vec3(-dir.z, 0, dir.x)))
    }()
    /// Covered lane on the high ring, on the way to the bridge.
    private static func market(_ a: inout RegionAuthor) {
        for (deg, r) in [(Float(326), Float(14.3)), (341, 14.6)] { let p = round(deg, r), q = a.kit.on(p, below: 0.6), yaw = yawOf(Vec3(fountain.x - p.x, 0, fountain.y - p.y)); a.kit.prop(.marketStall, at: p, yaw: yaw, below: 0.6); a.kit.blocker(box: Vec3(2.7, 0.95, 0.9), at: q + yawForward(yaw) * 0.6, yaw: yaw) }
        a.kit.prop(.cargo, at: round(333.5, 15), yaw: 0.6, below: 0.8); a.kit.prop(.cargo, at: round(318.5, 14.6), yaw: 2.6, scale: 0.9, below: 0.8)
        for (deg, r, y) in [(Float(322), Float(9.95), Float(1.2)), (343, 9.95, 0.95)] { a.kit.prop(.lanternString, at: round(deg, r + 0.5), yaw: y, scale: 0.95, below: 0.4) }
    }
    /// Old Tamsin's boathouse over the dry slip: the slip is the village cellar.
    private static func boathouse(_ a: inout RegionAuthor) {
        let p = round(slipway, 15.4), d = fountain - p, yaw = yawOf(Vec3(d.x, 0, d.y)), t = simd_float4x4.trs(Vec3(p.x, highY - 0.02, p.y), yaw: yaw)
        a.kit.prop(.longBoat, t); if let m = MeshLibrary.shell(.longBoat) { var o = MeshData(); o.append(m, t); a.kit.addCollider(o) }
        a.kit.keepOut.append(Vec3(p.x, p.y, 4.4))
        for (r, off, id, turn) in [(Float(12), Float(1.25), MeshID.cargo, Float(0.4)), (16.4, -1.2, .cargo, 2.4), (18.7, 0.9, .cargo, 1.2)] {
            let q = round(slipway, r), n = Vec2(d.y, -d.x) / simd_length(d) * off; a.kit.prop(id, at: q + n, yaw: turn, scale: 0.9, below: floorY + 1)
        }
        for r in [Float(9.5), 16] { let q = round(slipway, r); a.kit.light(Vec3(q.x, 0.2, q.y), radius: 8, color: Vec3(2.2, 1.25, 0.5)) }
        let n = Vec2(d.y, -d.x) / simd_length(d) * 2.7                          // a plank keeps the high ring whole across the slip
        a.kit.bridge(from: a.kit.on(round(slipway, 10.4) + n, lift: 0.03, below: 0), to: a.kit.on(round(slipway, 10.4) - n, lift: 0.03, below: 0), width: 1.3, sag: -0.08)
    }
    /// Posts and beams where the village children, and Daka, learnt to land on their feet.
    private static func yard(_ a: inout RegionAuthor) {
        let wood = a.kit.theme.wood
        for (i, (x, z, h)) in [(Float(6.2), Float(-22.6), Float(0.7)), (8.6, -21.3, 1.4), (11.2, -22.2, 2.2), (12.0, -24.9, 2.9)].enumerated() {
            let q = a.kit.on(x, z); var b = MeshBuilder()
            b.lathe([Vec2(0, -0.4), Vec2(0.62, -0.4), Vec2(0.55, 0.1), Vec2(0.52, h - 0.05), Vec2(0.49, h), Vec2(0, h)], segments: 18, .init(wood * (0.72 + 0.06 * Float(i % 2)), .bark), .translation(q))
            b.lathe([Vec2(0, h + 0.015), Vec2(0.47, h + 0.01), Vec2(0.49, h - 0.02)], segments: 18, .init(wood * 1.25, .wood), .translation(q))
            for y in stride(from: Float(0.35), to: h, by: 0.8) { b.ring(0.56, 0.035, segments: 16, sides: 5, .init(a.kit.theme.path, .fabric), .translation(q + Vec3(0, y, 0))) }
            a.kit.addSolid(b.mesh); a.kit.keepOut.append(Vec3(x, z, 1.1))
        }
        let from = a.kit.on(11.4, -26.4, lift: 2.0, below: 2), to = a.kit.on(5.4, -27.6, lift: 1.5, below: 2)
        var beam = MeshBuilder(); beam.box(Vec3(0.55, 0.22, simd_distance(from, to)), bevel: 0.05, .init(wood * 0.95, .wood), .translation((from + to) * 0.5 - Vec3(0, 0.11, 0)) * .rotY(yawOf(to - from)) * .rotX(atan2(to.y - from.y, simd_distance(from.xz, to.xz))))
        a.kit.addSolid(beam.mesh)
        var legs = MeshBuilder(); for u in [Float(0.08), 0.92] { let p = lerp(from, to, u), g = a.kit.on(p.xz, below: 1.3); for s in [Float(-1), 1] { legs.limb([g + Vec3(0.12 * s, -0.2, 0.55 * s), p - Vec3(0, 0.15, 0)], [0.09, 0.08], steps: 1, segments: 6, .init(wood * 0.7, .bark)) } }
        a.kit.addVisual(legs.mesh)
        a.kit.prop(.fenceSection, at: Vec2(14.6, -22.6), yaw: 1.3); a.kit.prop(.cargo, at: Vec2(4.2, -21), yaw: 0.8)
    }
    /// Knee-high hedges in a knot: easy to hop, more fun to walk. "|" and "-" are hedges, two metres each; "b" beans, "v" beds.
    private static func kitchenGarden(_ a: inout RegionAuthor) {
        let plan = ["+-+-+ +-+-+",
                    "|v|     |v|",
                    "+ + +-+ + +",
                    "|   |b    |",
                    "+-+ +-+-+ +",
                    "| |   |v  |",
                    "+ +-+ + +-+",
                    "|     |  b|",
                    "+-+-+-+-+-+"]
        for (row, line) in plan.enumerated() { for (col, c) in line.enumerated() where "|-bv".contains(c) {
            let p = garden + Vec2(Float(col) - 5, 4 - Float(row)) * 1.02, across: Float = c == "|" ? .pi / 2 : 0
            if c == "b" || c == "v" { a.kit.prop(c == "b" ? .beanTrellis : .vegetableRow, at: p, yaw: c == "b" ? .pi / 2 : 0, scale: 0.8); a.kit.keepOut.append(Vec3(p.x, p.y, 0.9)); continue }
            let q = a.kit.on(p, lift: -0.05)
            a.kit.prop(.hedgePanel, .trs(q, yaw: across, scale: Vec3(1.04, 0.62, 0.92))); a.kit.blocker(box: Vec3(2.1, 1.12, 0.56), at: q, yaw: across)
        } }
        a.kit.keepOut.append(Vec3(garden.x, garden.y, 6)); a.kit.noTrees.append(Vec3(garden.x, garden.y, 8.5))
    }
    /// One line of lamps leads from Daka's door through the hollow and on towards the gate.
    private static func lanterns(_ a: inout RegionAuthor) {
        for (x, z, yaw) in [(Float(2.6), Float(-6.6), Float(2.6)), (-3.5, -17.7, 0.2), (-7.4, -24.6, -0.6), (-11.8, -31.6, -0.5), (-3.2, -43.8, 0.7), (9.0, -50.6, 0.9), (29.0, -83.8, 0.2), (35.6, -95.4, 3.0), (21.6, -101.9, 1.4), (-3.4, -97.6, -1.2), (-8.6, -119.4, 0.4), (-2.6, -126.6, -1.2)] {
            a.kit.prop(.branchLamp, at: Vec2(x, z), yaw: yaw, scale: 0.96); a.kit.light(a.kit.on(x, z, lift: 2.1), radius: 6.5, color: Vec3(1.5, 0.88, 0.36))
        }
    }

    // MARK: Critical route

    private static func adventure(_ a: inout RegionAuthor) {
        a.checkpoint(0, at: .zero, yaw: 0, side: -2.2)
        a.walk(.zero, Vec2(-0.3, -5.2))
        a.glimmers([Vec2(0, -2.6), Vec2(-0.3, -4.6)], count: 2); a.glimmers(arc: Vec3(-0.2, 0, -5.2), Vec3(0, 1.1, -8), apex: 0.9, count: 3)
        a.jump(to: Vec2(0, -8.1)); a.walk(Vec2(0, -11.2))
        a.glimmers(arc: Vec3(0, 1.1, -11.8), Vec3(0, 1.1, -15.2), apex: 1.3, count: 4)
        a.jump(to: Vec2(0, -16.4))
        a.walk([Vec2(-2, -21), Vec2(-4.7, -24.6), Vec2(-7.5, -28.8), Vec2(-9.6, -34)])
        a.checkpoint(1, at: Vec2(-9.6, -34), yaw: -1.2, side: -1.8)
        a.glimmers([Vec2(-1, -18.5), Vec2(-4, -23.6), Vec2(-7.5, -28.8)], count: 6)
        a.walk([Vec2(-8.2, -37.4), Vec2(-5.4, -39.6), Vec2(-2.2, -42), bridgeStart, bridgeEnd + Vec2(0.5, -0.3), Vec2(11.8, -49.6)])
        a.glimmers([Vec2(2, -44.7), Vec2(7.2, -47.2)], count: 4)
        a.enemy(.gloamb, at: Vec2(10.4, -52.8), leash: 7); a.enemy(.gloamb, at: Vec2(13.6, -44.6), leash: 6)

        // Terraces, chest, brazier.
        a.jump(to: Vec2(16.8, -49.8)); a.walk(Vec2(20.6, -50.6))
        a.glimmers(arc: Vec3(14, 1, -49.6), Vec3(16.6, 2.9, -49.8), apex: 1.1, count: 3)
        a.enemy(.gloamb, at: Vec2(20.5, -53), leash: 4)
        a.jump(to: Vec2(25.8, -53.4), double: true)
        a.glimmers(arc: Vec3(22.4, 2.9, -51.2), Vec3(25.4, 5.7, -53.2), apex: 1.3, count: 3)
        a.object(.chest(.emberToss), at: Vec2(31.6, -53.6), yaw: yawOf(Vec3(-1, 0, -0.6)))
        a.walk(Vec2(29.8, -54.6))
        a.object(.brazier(group: 1), at: Vec2(32, -59.8))
        a.walk(Vec2(29.6, -59), Vec2(29.5, -61.5))
        let start = Vec3(29.55, 5.7, -63.85), end = Vec3(30.9, 5, -78.1)
        let raft = a.platform(.platformWood, from: start, to: end, period: 9, group: 1, yaw: yawOf(end - start))
        a.glimmers(arc: start + Vec3(0, 0.3, -3), end + Vec3(0, 0.3, 3), apex: 0.4, count: 5)
        a.ride(raft)
        for i in 0...4 { let p = lerp(start, end, Float(i) / 4); a.kit.noTrees.append(Vec3(p.x, p.z, 4)) }          // the raft must be seen coming

        // Orchard: a tunnel of leaning blossom trees.
        a.jump(to: Vec2(31, -82), double: false)
        a.walk(Vec2(32.5, -87)); a.checkpoint(2, at: Vec2(32.5, -87), yaw: 0.2)
        a.walk([Vec2(34, -92), Vec2(31.5, -97.5), Vec2(25.5, -100), Vec2(19.5, -99), Vec2(15.2, -97.2)])
        for c in [Vec3(22.6, -104.3, 1.5), Vec3(25.5, -88, 3.4)] { a.kit.noTrees.append(c) }                // the camera cuts these corners
        a.kit.treeTunnel(along: [Vec2(33.4, -89.5), Vec2(34, -92), Vec2(31.5, -97.5), Vec2(25.5, -100), Vec2(20.5, -99.4)], tree: .treeBlossom, gap: 4.5, spacing: 4.6, lean: 0.2, scale: 1.42)
        a.glimmers([Vec2(33.8, -90), Vec2(33.4, -94), Vec2(30.5, -98.2), Vec2(25.5, -100), Vec2(20, -99.2)], count: 11)
        a.enemy(.gloamb, at: Vec2(26, -93.5), leash: 7); a.enemy(.gloamb, at: Vec2(18.6, -102.6), leash: 6, as: .lidling); a.enemy(.wispmoth, at: Vec2(37.5, -97), leash: 9)
        let west = Vec3(-13.6, 0, -3).unit, leaf0 = Vec3(13.6, 5, -97) + west * 1.95, leaf1 = Vec3(0, 5, -100) - west * 1.95
        let leaf = a.platform(.platformLeaf, from: leaf0, to: leaf1, period: 7)
        a.glimmers(arc: leaf0 + west * 2, leaf1 - west * 2, apex: 0.3, count: 4)
        a.ride(leaf)

        // Lantern Hill: around and up.
        a.jump(to: Vec2(-2.2, -100.2), double: false)
        a.walk(Vec2(-6.4, -99.4)); a.checkpoint(3, at: Vec2(-6.4, -99.4), yaw: 1.3, side: 1.7)
        let up = Curve.resample(climb.map(\.xz), spacing: 3.6)
        a.walk(up + [hill + Vec2(2.45, -1.2)])
        for i in stride(from: 1, to: up.count - 1, by: 1) { a.pickup(.glimmer, on: up[i]) }
        a.enemy(.gloamb, at: around(80, 18.5, 0).xz, leash: 6); a.enemy(.gloamb, at: around(150, 16.5, 0).xz, leash: 7); a.enemy(.wispmoth, at: around(200, 15, 0).xz, leash: 9); a.enemy(.gloamb, at: around(250, 9.4, 0).xz, leash: 4)
        a.object(.greatLantern(index: 0), at: hill, yaw: -.pi / 2, clear: 2)
        a.reserve(1)

        // Down the far side to the gate.
        a.walk(Curve.resample(descent.map(\.xz), spacing: 3) + [Vec2(-9.9, -121.3)])
        a.jump(to: Vec2(-6, -126))
        a.glimmers(arc: Vec3(-9.4, 6, -122), Vec3(-7.6, 6, -125), apex: 1.2, count: 3)
        a.walk(Vec2(-2.4, -129), Vec2(0, -130.6), Vec2(0, -134.6))
        let ahead = gateRoad.points(every: 9)
        a.drive(gateRoad)
        for p in ahead.dropFirst(2).dropLast(2) { a.pickup(.glimmer, on: p.xz) }
        let c = Anchor.meadowToGrotto
        a.checkpoint(40, at: Vec2(2.6, c.z + 5.4), yaw: 0, side: 2)
        a.walk(Vec2(c.x, c.z - 0.6), Vec2(c.x, c.z - 4), Vec2(c.x, c.z - 7.4))
    }

    // MARK: Optional isles

    /// Returns the small isles that still want planting.
    private static func secrets(_ a: inout RegionAuthor, _ land: Land) -> [Isle] {
        // On the way to the woods, and round the pool of the Low Hollow. A springcap throws you back up.
        a.glimmers([Vec2(6, 0.4), Vec2(11.4, 1)], count: 3)
        a.glimmers(ring: Vec2(85.4, -17.4), radius: 5.2, count: 6); a.pickup(.petal, on: Vec2(76.5, -19.5)); a.springcap(at: Vec2(88.4, -9.6), below: -3)
        // Sky islet above the high spring.
        a.springcap(at: Vec2(98.6, -90.6))
        let islet = a.kit.isle(Isle(Vec3(105.6, 18.6, -96), radius: Vec2(3.6, 3.4), wobble: 0.1, depth: 5, cell: 0.8))
        a.pickup(.bigGlimmer, on: Vec2(106, -96.5)); a.glimmers(arc: Vec3(100.4, 15.4, -91.2), Vec3(104.1, 18.6, -94.6), apex: 1.6, count: 4)
        // Windmill Isle by lily leaves, then on to the hill.
        let a0 = Vec2(-28, -71), leaves = [Vec3(-30.4, 1.9, -72.6), Vec3(-34.4, 2.9, -74.4), Vec3(-38, 3.6, -76.4)]
        for (i, p) in leaves.enumerated() { _ = a.platform(.platformLeaf, from: p, to: p + Vec3(0, i == 1 ? 0.8 : 0, 0), period: 5, phase: Float(i) * 0.3) ; a.pickup(.glimmer, at: p + Vec3(0, i == 1 ? 1.8 : 1, 0)) }
        a.glimmers([Vec2(-19, -65.4), a0], count: 4)
        // The sails turn about the tower's hub: 8.2 m up and 2.55 m out in front in the tower mesh's own space.
        a.object(.windmill, at: a.kit.on(Self.mill, lift: 8.16) + yawForward(Self.millYaw) * 2.55, yaw: Self.millYaw)
        a.pickup(.bigGlimmer, on: Vec2(-54.5, -86)); a.enemy(.gloamb, at: Vec2(-53, -78.6), leash: 5); a.pickup(.petal, on: Vec2(-49, -76.4))
        _ = a.platform(.platformLeaf, from: Vec3(-46, 4, -93), to: Vec3(-46.4, 5, -96.4), period: 6)
        // Brook banks, back garden and the knoll.
        a.glimmers(Array(lookoutClimb.map(\.xz).dropFirst(6)), count: 4); a.glimmers([Vec2(1, -65), Vec2(4, -68), Vec2(8, -67)], count: 4)
        a.enemy(.gloamb, at: Vec2(-27, -66.5), leash: 6); a.enemy(.gloamb, at: Vec2(0.5, -64), leash: 7); a.enemy(.wispmoth, at: Vec2(5, -70), leash: 8)
        a.pickup(.petal, on: Vec2(17.5, -33.4)); a.pickup(.petal, on: around(20, 7.2, 0).xz)
        corners(&a)
        return [islet]
    }

    /// What poking about in the village turns up. New things only ever join at the end: saves count by number.
    private static func corners(_ a: inout RegionAuthor) {
        a.object(.windmill, at: wheel.hub, yaw: wheel.yaw, scale: 0.235)
        a.glimmers(ring: fountain, radius: 3.5, count: 6, below: floorY + 1)
        a.glimmers([round(slipway, 8), round(slipway, 18)], count: 5, below: floorY + 1); a.pickup(.bigGlimmer, on: round(slipway, 18.4), below: floorY + 1)
        a.glimmers(Array(race.map(\.xz)[1..<8]), count: 12, below: 6); a.pickup(.bigGlimmer, on: round(122, 13.5), below: 6)
        a.pickup(.bigGlimmer, on: lookout); a.glimmers(ring: lookout, radius: 1.9, count: 4)
        for (x, z) in [(Float(6.2), Float(-22.6)), (8.6, -21.3), (11.2, -22.2), (12.0, -24.9), (8.4, -27)] { a.pickup(.glimmer, on: Vec2(x, z), below: 4.2) }
        func bed(_ c: Float, _ r: Float) -> Vec2 { garden + Vec2(c - 5, 4 - r) * 1.02 }
        for (c, r) in [(Float(5), Float(0.4)), (3, 1.2), (3, 3), (1.4, 2.6), (3, 4.8), (3.4, 6.8), (9, 2.4), (7.6, 3), (9, 5), (7, 5.8)] { a.pickup(.glimmer, on: bed(c, r)) }
        a.pickup(.bigGlimmer, on: bed(1, 6)); a.pickup(.petal, on: bed(7, 7))
        a.glimmers(arc(150, 196, 7.5), count: 4, below: lowY + 1); a.glimmers(arc(244, 292, 7.5), count: 4, below: lowY + 1)
        a.pickup(.petal, on: round(24, 12.6), below: 0.4)
    }

    // MARK: Planting

    private static func planting(_ a: inout RegionAuthor, _ g: Land, _ small: [Isle]) {
        typealias Quest = QuestPlaces.Meadow                                    // nothing grows where the tale needs room
        let things: [[Vec3]] = [Quest.items.map(\.1), [Quest.tinker, Quest.pipLamp, Quest.bridgeLamp, Quest.shadow], Quest.pages, Quest.people.map(\.home), Quest.bushes, Quest.porches, Quest.crumbs]
        for p in things.joined() { a.kit.noProps.append(Vec3(p.x, p.z, 1.1)) }
        let bloom: [MeshID] = [.flowerA, .flowerB, .flowerC], under: [MeshID] = [.fern, .bush, .tallGrassClump]
        func warm(_ p: Vec3, _ r: inout SeededRandom) -> Vec3 { MeadowWood.calm(p, &r) }
        a.kit.scatter([.treeRound, .treeRound, .treeTall, .treeBlossom], count: 36, on: g.home, spacing: 4.2, trailGap: 2.6, edgeGap: 2.2, cluster: 0.65, scale: 0.8...1.25, tint: warm)
        a.kit.scatter([.treeRound, .treeTall], count: 7, on: g.landing, spacing: 3.6, trailGap: 3.4, edgeGap: 1.5, cluster: 0.1, tint: warm, where: { $0.z > -5 && Curve.nearest($0.xz, [Vec2(-15, 14), Vec2(0, 0)]).distance > 5 })
        a.kit.scatter([.treeBlossom], count: 13, on: g.orchard, spacing: 3.8, trailGap: 3.6, edgeGap: 1.6, cluster: 0.1, tint: warm)
        a.kit.scatter([.treeRound, .treeBlossom, .treeTall], count: 20, on: g.hill, spacing: 3.8, trailGap: 1.9, edgeGap: 1.6, maxSlope: 36, cluster: 0.3, tint: warm, where: { $0.y < 11.5 })
        a.kit.scatter([.rockSmall, .rockSmall, .rockSmall, .fern, .fern, .bush], count: 70, on: g.hill, spacing: 1, trailGap: 0.8, edgeGap: 1, maxSlope: 64, cluster: 0.2, scale: 0.9...1.9, tint: warm, where: { $0.y > 7 && $0.y < 14.6 })   // breaks up the steep banks
        a.kit.scatter([.treeTall, .treeRound], count: 4, on: g.mill, spacing: 3.5, trailGap: 1, edgeGap: 1.3, cluster: 0, tint: warm)
        a.kit.scatter([.reed], count: 80, on: g.home, spacing: 0.4, trailGap: 0.8, cluster: 0.2, where: { let d = Curve.nearest($0.xz, brook).distance; return d > 2 && d < 3.1 })
        for (isle, n) in [(g.home, 1.0), (g.landing, 0.16), (g.orchard, 0.24), (g.hill, 0.5), (g.mill, 0.12), (g.step, 0.04), (g.terrace, 0.05), (g.spring, 0.06), (g.gate, 0.09), (g.stoop, 0.035), (small[0], 0.022)] as [(Isle, Float)] {
            a.kit.scatter(bloom, count: Int(420 * n), on: isle, spacing: 0.5, trailGap: 0.3, edgeGap: 0.5, cluster: 0.72, scale: 0.8...1.3)
            a.kit.scatter(under, count: Int(190 * n), on: isle, spacing: 1.1, trailGap: 0.7, edgeGap: 0.6, cluster: 0.45, tint: warm)
            a.kit.scatter([.rockSmall], count: Int(60 * n), on: isle, spacing: 0.9, trailGap: 0.15, edgeGap: 0.4, cluster: 0.2, scale: 0.5...1.2)
            a.kit.grass(on: isle, count: Int(22300 * n))
        }
        a.kit.scatter([.rockLarge], count: 9, on: g.home, spacing: 3, trailGap: 2.2, edgeGap: 1.6, cluster: 0.2, scale: 0.5...0.9)
        a.kit.paving(lane.suffix(16).map(\.xz), width: 1); a.kit.paving(laneUp.map(\.xz), width: 1); a.kit.paving(steps.map(\.xz), spacing: 0.7, width: 1); a.kit.paving(arc(0, 354, 3.7), spacing: 0.75, width: 0.95)
        backdrop(&a)
    }
    /// Clouds and drifting rocks that give the sky depth.
    private static func backdrop(_ a: inout RegionAuthor) {
        // Freight ships of the harbour, on their way over the cloud sea.
        for (p, yaw) in [(Vec3(-148, 34, -176), Float(0.9)), (Vec3(-186, 26, -236), 0.7), (Vec3(152, 30, -150), -0.8), (Vec3(176, 12, -40), -1.2)] { a.kit.prop(.greatShip, .trs(p, yaw: yaw)) }
        a.kit.skyDressing(around: Vec2(0, -88), radius: Vec2(150, 138), low: -24, clouds: 34, rocks: 26)
    }
}
