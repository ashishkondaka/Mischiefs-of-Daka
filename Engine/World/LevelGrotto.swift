import Foundation
import simd

/// Region 1, "Neverdusk": districts on floating platforms at different heights, at night, in the rain, joined by elevated streets for the hoverboard.
/// Everything is in grid metres (see `City`): r to the right, f up Noodle Street, towards the Choir Mast.
/// Route: Noodle Street -> Mica's yard (the board) -> Westway -> the Dark Block -> High Line beside the tram -> Static Heights and its radio roof -> cable car
/// -> Dry Canal -> the Lower Quarter (Gust Bellows) -> lifts -> Lantern Hill, whose billboard is blown open -> Choir Road round the mast -> the keeper's square.
/// Homeward: the cable from the radio roof and Homeward Ramp from the canal both end in Noodle Street.
enum LevelGrotto {
    static let look = EnvironmentLook(sunDirection: Vec3(-0.30, 0.80, 0.52).unit, sunColor: Vec3(0.30, 0.38, 0.56), ambientSky: Vec3(0.20, 0.25, 0.36), ambientGround: Vec3(0.17, 0.13, 0.15),
                                      skyZenith: Vec3(0.020, 0.028, 0.060), skyHorizon: Vec3(0.105, 0.120, 0.175), fogColor: Vec3(0.085, 0.100, 0.150), fogDensity: 0.0095, starAmount: 0.10, exposure: 1.22, rain: 1)
    typealias Hue = City.Hue
    static let street: Float = 6, radio: Float = 12.9, garden: Float = 14.4, yard: Float = 12, plaza: Float = 13.9

    // MARK: Streets between the districts

    static let westway = City.road([Vec3(-26, 6, 19), Vec3(-43, 6, 17), Vec3(-60, 6.4, 8), Vec3(-78, 7.4, 8), Vec3(-92, 8.6, 17), Vec3(-108, 9.8, 20), Vec3(-124, 10.4, 14.5), Vec3(-140, 10.4, 19), Vec3(-148, 9.8, 34), Vec3(-141, 8.9, 49), Vec3(-125, 8.4, 56.5), Vec3(-114, 8.7, 68), Vec3(-111, 9, 84)])
    static let highLine = City.road([Vec3(-103, 9, 98), Vec3(-103.2, 9.2, 113.0), Vec3(-100.8, 9.4, 121.8), Vec3(-94.3, 9.7, 128.3), Vec3(-85.5, 9.9, 130.7), Vec3(-76.7, 10.1, 128.3), Vec3(-70.2, 10.4, 121.8), Vec3(-67.8, 10.6, 113.0), Vec3(-66.5, 11, 99), Vec3(-58, 11.5, 87.5), Vec3(-45, 12, 81.4), Vec3(-30, 12.6, 80), Vec3(0, 14, 80), Vec3(30, 16, 80), Vec3(46, 17.2, 82), Vec3(59, 18.2, 80), Vec3(70, 18.8, 76), Vec3(81, 19, 74)])
    static let link = City.road([Vec3(80, 19, 95), Vec3(80, 18.7, 107), Vec3(82, 18, 117.5), Vec3(87.5, 17.2, 126), Vec3(96, 17, 130.4)], width: 5)
    static let dryCanal = City.road([Vec3(98, 17, 128), Vec3(116.5, 16.2, 130.0), Vec3(125.0, 15.1, 132.3), Vec3(131.2, 13.9, 138.5), Vec3(133.5, 12.8, 147.0), Vec3(131.2, 11.7, 155.5), Vec3(125.0, 10.5, 161.7), Vec3(116.5, 9.4, 164.0), Vec3(104.5, 7.3, 161.5), Vec3(94, 5.3, 154.5), Vec3(84.5, 3.5, 145.5), Vec3(74.5, 1.6, 136), Vec3(63, 0.2, 130), Vec3(50, 0, 128), Vec3(20, 0, 128), Vec3(-25, 0, 128)])
    static let homeward = City.road([Vec3(-46, 0, 124), Vec3(-46, 0.4, 110), Vec3(-41, 1.2, 95), Vec3(-29, 2.4, 82), Vec3(-14, 3.9, 72), Vec3(-3, 5.4, 60), Vec3(-1, 6, 45)], width: 5.5)
    static let choir = City.road([Vec3(-28, 12, 155), Vec3(-12, 12.4, 153), Vec3(4, 14, 145.5), Vec3(22, 15.6, 143), Vec3(40, 17.4, 150), Vec3(50, 19.2, 166), Vec3(48, 20.6, 184), Vec3(36, 21, 198), Vec3(18, 20.2, 206), Vec3(0, 18, 208), Vec3(-16, 15.2, 214), Vec3(-28, 14, 221)])

    static func build(_ l: inout LevelData) { l.set(down: Anchor.sheet[1], draw) }
    static let gateAt = Anchor.grottoToCliffs - Anchor.sheet[1]
    private static func draw(_ l: inout LevelData) {
        l.regions.append(RegionInfo(name: RegionNames.title[1], subtitle: RegionNames.subtitle[1], min: Vec3(-125, -30, -366.5), max: Vec3(192, 90, -137), look: look, killY: -11, ambientParticle: .droplet, ambientColor: Vec3(0.62, 0.72, 0.86)))
        var c = City(RegionAuthor(region: 1, kit: TerrainKit(theme: .grotto, min: Vec2(-150, -400), max: Vec2(220, -120), seed: 29)))
        ground(&c); streets(&c); route(&c)
        noodleStreet(&c); darkBlock(&c); heights(&c); canal(&c); lowerQuarter(&c); lanternHill(&c); choirMast(&c)
        c.district(0, 0, 0)
        skyline(&c); rides(&c); extras(&c); sideRoads(c, &l)
        c.a.finish(into: &l); City.settle(c)
    }

    // MARK: Decks

    private static func hub(_ c: inout City) { c.district(0, 0, 0) }
    private static func court(_ c: inout City) { c.district(-108, 3, 92) }
    private static func high(_ c: inout City) { c.district(84, 13, 52) }
    private static func low(_ c: inout City) { c.district(-50, 0, 70) }

    private static func ground(_ c: inout City) {
        hub(&c)
        c.deck(-14 ... 5, -4 ... 6, y: street, thick: 4); c.deck(-14 ... 11, 6 ... 50, y: street, thick: 7)
        c.deck(-34 ... -14, 6 ... 32, y: street, thick: 5, .roof, color: 0x43454D)
        court(&c)
        c.deck(-14 ... 14, -13 ... 13, y: street, thick: 6, color: 0x43454D)
        high(&c)
        c.deck(-10 ... 18.5, 6 ... 50, y: street, thick: 7)
        c.deck(6 ... 9, 17 ... 20, y: 7.8, thick: 1.8, .grate, color: 0x565B66); c.deck(10.4 ... 13.8, 17 ... 20.4, y: 9.6, thick: 0.4, .grate, color: 0x565B66); c.deck(12 ... 15.6, 21.4 ... 24.4, y: 11.3, thick: 0.4, .grate, color: 0x565B66)
        for (r, f, y) in [(Float(10.7), Float(17.3), Float(9.3)), (13.5, 17.3, 9.3), (13.5, 20.1, 9.3), (10.7, 20.1, 9.3), (15.3, 21.7, 11), (12.3, 21.7, 11)] { c.a.kit.blocker(c.spot(r, f, street), bottom: 0.12, top: 0.12, height: y - street); pole(&c, r, f, street, y) }
        c.deck(4.6 ... 18, 24.5 ... 39.5, y: radio, thick: 0.35, .roof); c.deck(9.8 ... 18, 24.5 ... 39.5, y: radio - 0.35, thick: 6.6, .roof, wet: false, kerb: false)
        c.deck(4.6 ... 17, 41.5 ... 50, y: garden, thick: 1.6, .roof); c.deck(9.8 ... 17, 41.5 ... 50, y: garden - 1.6, thick: 7, .roof, wet: false, kerb: false)
        c.deck(5 ... 20, 70.5 ... 81.5, y: 4, thick: 4)                                                                        // foot of the cable car
        low(&c)
        c.deck(-32 ... 30, 50 ... 67.5, y: 0, thick: 5, .bed, color: 0x3E4348, kerb: false); c.deck(-2 ... 2.2, 63 ... 67.2, y: 6, thick: 0.6, .grate)
        c.deck(-10 ... 28, 67 ... 90, y: yard, thick: 13)
        c.district(4, 0, 168); c.deck(-12 ... 12, -12.4 ... 13, y: plaza, thick: 5); c.deck(-3.5 ... 4, -18.8 ... -12.4, y: plaza, thick: 1.5)
        c.district(0, 0, 0)
        let g = gateAt
        c.disc(Vec2(g.x, g.z + 1.7), radius: 11, y: g.y, thick: 6, clip: g.z - 8.7); gatehouse(&c, Vec3(g.x, g.y, g.z - 4))
        c.a.object(.gate(requiresLantern: 1), at: Vec2(g.x, g.z - 4), clear: 2.4, below: g.y + 0.5)
    }
    /// The way out: a house over the street with neighbours left and right, and an unseen wall so that nobody dashes round the end of them.
    private static func gatehouse(_ c: inout City, _ p: Vec3) {
        c.a.kit.prop(.cityGateHouse, .trs(p, yaw: .pi, scale: Vec3(0.80, 1.08, 0.72)))
        for s in [Float(-1), 1] {
            c.a.kit.blocker(box: Vec3(1.3, 7, 3.3), at: p + Vec3(s * 3.3, 0, 0), yaw: 0); let q = p + Vec3(s * 6.5, 0, -1.7)
            for (k, id) in [s < 0 ? MeshID.cityShopShut : .cityHomeD, .cityHomeC, s < 0 ? .cityRoof : .cityHomeB, .cityRoof].enumerated().prefix(s < 0 ? 3 : 4) { c.a.kit.prop(id, .trs(q + Vec3(0, k == 0 ? 0 : 3.2 * Float(k) + (s < 0 ? 0.4 : 0), 0), yaw: .pi)) }
            c.a.kit.blocker(box: Vec3(5.2, 9, 5.2), at: q, yaw: 0); c.a.kit.blocker(box: Vec3(7, 14, 1), at: p + Vec3(s * 11.4, -6, 0), yaw: 0)
        }
        c.a.kit.blocker(box: Vec3(7.8, 5, 3.3), at: p + Vec3(0, 4.9, 0), yaw: 0)
    }
    private static func pole(_ c: inout City, _ r: Float, _ f: Float, _ y0: Float, _ y1: Float) { var b = MeshBuilder(); b.cylinder(bottom: 0.10, top: 0.08, height: y1 - y0, segments: 8, CityKit.iron, .translation(c.spot(r, f, y0))); c.a.kit.addVisual(b.mesh) }

    private static func bed(_ r: Float) -> Float { -0.34 * smoothstep01((22 - r) / 5) * smoothstep01((r + 17) / 5) }
    private static func streets(_ c: inout City) {
        c.canal(from: -19, to: 62, f: 128, bed: bed); c.shallows(-14, 20, f: 128, level: 0)
        c.street(westway, hue: Hue.amber); c.street(highLine, hue: Hue.sea); c.street(link, lamps: 0, hue: Hue.sea); c.street(dryCanal, hue: Hue.violet); c.street(homeward, hue: Hue.coral); c.street(choir, hue: Hue.bone)
    }

    // MARK: Critical route

    private static func route(_ c: inout City) {
        hub(&c)
        c.a.begin(at: Vec3(0, 6, -137.4)); c.a.jump(to: Vec2(0, -143.2), double: false)
        c.walk(Vec2(0.4, 2), Vec2(0, 9)); c.a.checkpoint(4, at: c.spot(0.4, 2), yaw: City.yaw, side: 1.9)
        c.walk(Vec2(-1, 16.4), Vec2(-7, 16.6), Vec2(-14, 17), Vec2(-21, 19)); c.a.kit.rideStand(.hoverboard, at: c.spot(-22.4, 21.4), yaw: City.face(0), gift: true)
        c.a.drive(westway)
        court(&c)
        c.walk(Vec2(-3.4, -5), Vec2(-4.6, 0.6), Vec2(-2, 5.6), Vec2(4.4, 6.2))
        c.a.drive(highLine)
        high(&c)
        c.walk(Vec2(0, 18.5), Vec2(4.6, 18.5))
        c.hop(6.9, 18.5, 7.8); c.walk(Vec2(8.2, 18.6)); c.hop(11.3, 18.7, 9.6); c.walk(Vec2(12.8, 19.4)); c.hop(13.4, 22.2, 11.3); c.walk(Vec2(13.4, 23.4)); c.hop(13, 25.7, radio)
        c.walk(Vec2(11.5, 31), Vec2(10.6, 38.6)); c.a.checkpoint(5, at: c.spot(11.5, 31), yaw: City.face(0), side: -1.8, below: radio + 14)
        c.hop(10.6, 42.6, garden); c.walk(Vec2(10, 49))
        let car = c.a.platform(.cityGondola, from: c.spot(10, 52.7, garden), to: c.spot(11, 68.2, 4.2), period: 15, yaw: City.face(0)); c.a.ride(car)
        c.hop(11.4, 72.4, 4); c.walk(Vec2(13, 76))
        c.a.drive(dryCanal)
        low(&c)
        c.walk(Vec2(12, 58.4), Vec2(-2, 57.6), Vec2(-11.6, 57.6)); c.a.object(.chest(.gustBellows), at: c.spot(-13.4, 57.6), yaw: City.face(City.toRight), clear: 1.6, below: 3)
        c.walk(Vec2(-7.5, 59.4)); c.a.checkpoint(6, at: c.spot(-7.5, 59.4), yaw: City.face(City.toRight), side: -1.7, below: 3)
        c.a.object(.pinwheel(group: 1001), at: c.spot(-7.8, 62.4), yaw: City.face(City.back), below: 3); c.walk(Vec2(-6.6, 61.4), Vec2(-5.4, 62.4))
        let first = c.a.platform(.cityLift, from: c.spot(-3.6, 65, 0.3), to: c.spot(-3.6, 65, 6.2), period: 8, group: 1001, yaw: City.face(0)), second = c.a.platform(.cityLift, from: c.spot(3.8, 65, 6.2), to: c.spot(3.8, 65, 12.1), period: 8, phase: 0.45, group: 1001, yaw: City.face(0))
        c.a.ride(first); c.hop(-0.8, 65, 6); c.walk(Vec2(1.2, 65)); c.a.ride(second); c.hop(3.8, 68.4, yard)
        c.walk(Vec2(3.8, 70.6)); c.a.checkpoint(7, at: c.spot(3.8, 70.6), yaw: City.face(0), side: -1.8, below: yard + 1)
        c.a.object(.pinwheel(group: 1002), at: c.spot(9.4, 72.0), yaw: City.face(City.back), below: yard + 1); c.walk(Vec2(8.0, 70.8), Vec2(3.8, 74.6), Vec2(5.0, 79.6), Vec2(12.2, 81.4))
        c.a.object(.greatLantern(index: 1), at: c.spot(15, 82.4), yaw: City.face(City.back), clear: 2, below: yard + 1)
        c.walk(Vec2(14.6, 86), Vec2(20, 85.4))
        c.a.drive(choir)
        let g = gateAt; c.a.checkpoint(41, at: Vec2(g.x + 1, g.z + 3.4), yaw: 0, side: -2.2)
        c.a.walk(Vec2(g.x, g.z + 2.4), Vec2(g.x, g.z - 1), Vec2(g.x, g.z - 4), Vec2(g.x, g.z - 7.4))
    }

    // MARK: Noodle Street: persimmon, and steam

    private static func noodleStreet(_ c: inout City) {
        hub(&c)
        let L = City.left, R = City.toRight, B = City.back, w = Float(7.2), y = street
        c.house(-w, 1.6, y, face: R, [.cityShopShut, .cityHomeA, .cityHomeC, .cityHomeB], tint: Vec3(0.95, 0.95, 1.05)); c.house(-w, 6.7, y, face: R, [.cityShopOpen, .cityHomeC, .cityHomeA], roof: .cityGarden); c.house(-w, 11.8, y, face: R, [.cityShopOpen, .cityHomeB, .cityHomeD, .cityHomeC, .cityHomeA], tint: Vec3(1.1, 0.96, 0.9))
        c.house(-w, 21.2, y, face: R, [.cityShopShut, .cityHomeC, .cityHomeB, .cityHomeA]); c.house(-w, 26.3, y, face: R, [.cityShopOpen, .cityHomeA, .cityHomeC], roof: .cityGarden, tint: Vec3(1.05, 1, 0.95)); c.house(-w, 31.4, y, face: R, [.cityShopOpen, .cityHomeB, .cityHomeA, .cityHomeC, .cityHomeD]); c.house(-w, 36.5, y, face: R, [.cityShopShut, .cityHomeC, .cityHomeB], roof: .cityPitched); c.house(-w - 0.6, 41.6, y, face: R, [.cityShopOpen, .cityHomeA, .cityHomeB, .cityHomeC], tint: Vec3(0.9, 0.95, 1.08))
        c.house(w + 0.4, 8.6, y, face: L, [.cityShopOpen, .cityHomeA, .cityHomeC, .cityHomeD, .cityHomeB], tint: Vec3(1.05, 0.95, 0.92)); c.house(w + 0.4, 13.7, y, face: L, [.cityShopOpen, .cityHomeB, .cityHomeA, .cityHomeC], roof: .cityGarden)
        c.house(w + 0.4, 18.8, y, face: L, [.cityShopShut, .cityHomeD, .cityHomeA], roof: .cityPitched); c.house(w, 27.1, y, face: L, [.cityShopOpen, .cityHomeA, .cityHomeB, .cityHomeC]); c.house(w, 32.2, y, face: L, [.cityShopShut, .cityHomeC], roof: .cityGarden); c.house(w, 37.3, y, face: L, [.cityShopOpen, .cityHomeB, .cityHomeD, .cityHomeA], tint: Vec3(0.92, 0.98, 1.05)); c.house(w + 0.4, 42.4, y, face: L, [.cityShopShut, .cityHomeA], roof: .cityGarden)
        // Awnings, signs over the doors, tall signs further up. Persimmon rules; one aqua tube to a side.
        for (r, f, a) in [(-w, Float(6.7), R), (-w, 11.8, R), (-w, 26.3, R), (-w, 31.4, R), (w + 0.4, 8.6, L), (w + 0.4, 13.7, L), (w, 27.1, L), (w, 37.3, L)] { let o = City.dir(a) * 2.5; c.awning(r + o.x, f, y + 2.95, face: a, tint: Vec3(1, 1, 1) * (0.8 + 0.3 * Noise.hash(Int32(f), 3, 1))) }
        for (r, f, a, id, hue) in [(-w, Float(6.7), R, MeshID.citySignWideA, Hue.coral), (-w, 26.3, R, .citySignWideB, Hue.amber), (-w, 31.4, R, .citySignWideA, Hue.coral), (w + 0.4, 8.6, L, .citySignWideC, Hue.coral), (w, 27.1, L, .citySignWideB, Hue.sea), (w, 37.3, L, .citySignWideA, Hue.coral)] { let o = City.dir(a) * 2.62; c.sign(id, r + o.x, f, y + 3.95, face: a, hue) }
        c.sign(.citySignTallA, -4.7, 9.2, y + 7.8, face: R, Hue.coral, glow: 2.2); c.sign(.citySignTallC, -4.7, 28.8, y + 8.4, face: R, Hue.coral, glow: 2.0); c.sign(.citySignTallB, 5.0, 11.2, y + 9.2, face: L, Hue.coral, glow: 2.0); c.sign(.citySignRoundA, -4.7, 23.8, y + 4.6, face: R, Hue.sea); c.sign(.citySignRoundB, 4.7, 34.8, y + 4.8, face: L, Hue.amber); c.sign(.citySignTallA, -5.3, 44.2, y + 8.0, face: R, Hue.sea, scale: 0.9)
        for (r, f) in [(Float(-3.6), Float(6.7)), (-3.6, 31.4), (4.0, 13.7), (3.7, 27.1), (3.8, 42.4)] { c.light(r, f, y + 2.0, Hue.lamp * 0.85, radius: 7.5) }
        c.lamp(-3.9, -0.8, y, face: R); c.lamp(-4.0, 19.4, y, face: R); c.lamp(4.3, 45.6, y, face: L)
        c.put(.cityCrates, 3.6, 4.0, y, face: L, solid: Vec3(1.8, 0.7, 1)); c.light(2.6, 4.0, y + 1.9, Hue.lamp, radius: 7); c.put(.cityCart, 3.5, 22.8, y, face: L, solid: Vec3(2.1, 1, 1.1)); c.light(2.4, 22.8, y + 1.9, Hue.lamp * 0.8, radius: 6)
        c.put(.cityVending, 4.4, 30.2, y, face: L, solid: Vec3(1, 1.95, 0.72)); c.light(3.4, 30.2, y + 1.4, Vec3(0.8, 1.6, 1.4), radius: 5); c.put(.cityNotice, -4.3, 13.8, y, face: R, solid: Vec3(2, 2, 0.3)); c.put(.cityBench, 4.3, 25.0, y, face: L, solid: Vec3(1.7, 0.6, 0.6))
        c.put(.cityCrates, -3.9, 3.9, y, face: 0.4, solid: Vec3(1.8, 0.7, 1)); c.put(.cityBins, 4.1, 34.6, y, face: L, solid: Vec3(1.5, 0.7, 0.8)); c.put(.cityCrates, -3.9, 38.8, y, face: 1.1, solid: Vec3(1.8, 0.7, 1)); c.put(.cityPlanter, -3.9, 34, y, face: R, solid: Vec3(2.4, 0.5, 0.7)); c.put(.cityPlanter, 9.6, 47.6, y, face: L, solid: Vec3(2.4, 0.5, 0.7))
        c.put(.cityParasol, -9.6, 47.4, y, solid: Vec3(0.9, 0.8, 0.9)); c.put(.cityParasol, 7.0, 47.6, y, tint: Vec3(0.9, 1.05, 1.1), solid: Vec3(0.9, 0.8, 0.9)); c.put(.cityHorns, 4.2, 24.0, y, face: 1, solid: Vec3(0.3, 4, 0.3)); c.put(.cityHorns, -12.6, -2.6, y, solid: Vec3(0.3, 4, 0.3))
        c.vent(-3.9, 13.0, y - 0.02); c.vent(4.2, 16.4, y); c.vent(-4.0, 29.2, y); c.smoke(3.5, 8.6, y + 1.3); c.smoke(-3.5, 6.7, y + 1.2); c.smoke(3.2, 27.1, y + 1.3)
        // Overhead: cables, bulbs, washing between the houses.
        for (f, h) in [(Float(5), Float(6.6)), (9.4, 9.6), (15.0, 7.4), (24, 8.8), (30, 7.0), (35.2, 10.4), (40, 7.6)] { c.cables(Vec3(-4.8, y + h, f), Vec3(5.0, y + h + 0.8 * sin(f), f + 2.4)) }
        c.cables(Vec3(-4.8, y + 11.4, 12.4), Vec3(5.2, y + 10.8, 13.4), .cityLaundry, long: 7); c.cables(Vec3(-4.8, y + 9.2, 32.6), Vec3(4.8, y + 7.2, 33.4), .cityLaundry, long: 7); c.cables(Vec3(-9.6, y + 5.6, 14.4), Vec3(-9.6, y + 5.8, 18.6), .cityLaundry, long: 7)
        c.rails(Vec2(-14, -3.8), Vec2(-1.4, -3.8), y); c.rails(Vec2(-13.8, 49.8), Vec2(-4.6, 49.8), y); c.rails(Vec2(2.8, 49.8), Vec2(10.8, 49.8), y); c.lip(Vec2(0.4, -3.85), Vec2(4.6, -3.85), y)
        c.put(.cityHomeD, -11.6, 0.4, y, face: B); c.a.kit.blocker(box: Vec3(5, 3.6, 5), at: c.spot(-11.6, 0.4, y), yaw: City.yaw); c.put(.cityRoof, -11.6, 0.4, y + 3.2)
        c.fish(-0.4, 30, y + 11.4, length: 6.0, orbit: 4.4, phase: 0.6, Vec3(1.0, 0.44, 0.30)); c.fish(-0.4, 30, y + 14.6, length: 2.6, orbit: 5.6, phase: 3.4, Vec3(1.0, 0.62, 0.36))
        c.light(0, 30, y + 10, Hue.coral * 1.1, radius: 11)
        // Mica's yard: a flat roof over the works, with a shed full of other people's toasters and nothing above it but sky.
        c.house(-18.4, 28.9, y, face: B, [.cityHomeA], roof: .cityGarden, tint: Vec3(1.05, 1, 0.92)); c.awning(-18.4, 26.3, y + 2.9, face: B); c.light(-18.4, 24.6, y + 2.1, Hue.lamp * 0.9, radius: 8)
        c.put(.cityCrates, -23.6, 29.6, y, face: 0.2, solid: Vec3(1.8, 0.7, 1)); c.put(.cityBins, -26.2, 30.4, y, face: B, solid: Vec3(1.5, 0.7, 0.8)); c.put(.cityBench, -14.9, 23.4, y, face: L, solid: Vec3(1.7, 0.6, 0.6)); c.put(.cityPlanter, -32.8, 12, y, face: L, solid: Vec3(2.4, 0.5, 0.7)); c.put(.cityTank, -31.4, 29.6, y, solid: Vec3(2, 4, 2)); c.lamp(-15.4, 13.4, y, face: L)
        c.rails(Vec2(-33.8, 6.2), Vec2(-14.2, 6.2), y); c.rails(Vec2(-33.8, 31.8), Vec2(-14.2, 31.8), y); c.rails(Vec2(-33.8, 23.4), Vec2(-33.8, 31.6), y); c.rails(Vec2(-33.8, 6.4), Vec2(-33.8, 14.2), y); c.rails(Vec2(-14.2, 6.4), Vec2(-14.2, 13.6), y)
        c.put(.cityTramStop, -10.8, 46.2, y, face: R, solid: Vec3(0.2, 0.1, 0.2))
    }

    // MARK: The Dark Block: no neon at all, a few windows, one lamp by the way in

    private static func darkBlock(_ c: inout City) {
        court(&c)
        let L = City.left, R = City.toRight, B = City.back, y = street, dim = Vec3(0.78, 0.82, 0.95)
        for (f, floors) in [(Float(-10.2), [MeshID.cityHomeD, .cityHomeA, .cityHomeD, .cityHomeC]), (-5.0, [.cityHomeA, .cityHomeD, .cityHomeB]), (0.2, [.cityHomeD, .cityHomeC, .cityHomeD, .cityHomeA]), (5.4, [.cityHomeC, .cityHomeD]), (10.4, [.cityHomeD, .cityHomeB, .cityHomeD])] { c.house(-11.4, f, y, face: R, floors, tint: dim) }
        for (f, floors) in [(Float(-10.2), [MeshID.cityHomeD, .cityHomeC, .cityHomeA]), (-5.0, [.cityHomeA, .cityHomeD, .cityHomeC, .cityHomeD, .cityHomeB]), (0.2, [.cityHomeC, .cityHomeA]), (5.4, [.cityHomeD, .cityHomeB, .cityHomeD]), (10.4, [.cityHomeA, .cityHomeD, .cityHomeC])] { c.house(11.4, f, y, face: L, floors, roof: f == 0.2 ? .cityGarden : f == 5.4 ? .cityPitched : .cityRoof, tint: dim) }
        c.house(-6.0, 10.4, y, face: B, [.cityHomeD, .cityHomeB, .cityHomeA], tint: dim); c.house(3.6, -10.4, y, face: 0, [.cityHomeA, .cityHomeD], roof: .cityPitched, tint: dim)
        // Odalie's kitchen in the middle, the one warm thing in it.
        c.put(.cityStall, 0.6, 0.4, y, face: B, solid: Vec3(2.8, 1, 1.6)); c.put(.cityParasol, -0.6, -4.2, y, solid: Vec3(0.9, 0.8, 0.9)); c.put(.cityCrates, 3.1, 1.4, y, face: 0.4, solid: Vec3(1.8, 0.7, 1)); c.light(0.6, -1.2, y + 2, Hue.lamp * 1.1, radius: 8); c.smoke(0.6, 0.2, y + 1.4)
        c.lamp(-7.6, -8.6, y, face: R); c.put(.cityBins, -8.0, 2.8, y, face: R, solid: Vec3(1.5, 0.7, 0.8)); c.vent(-6.6, 7.0, y); c.put(.cityPlanter, 8.2, 2.0, y, face: L, solid: Vec3(2.4, 0.5, 0.7)); c.put(.cityHorns, 7.8, -7.0, y, solid: Vec3(0.3, 4, 0.3))
        c.cables(Vec3(-8.8, y + 6, -6), Vec3(8.8, y + 5.4, 1), .cityLaundry, long: 7); c.cables(Vec3(-8.8, y + 7.4, 5), Vec3(8.8, y + 6.8, 8)); c.cables(Vec3(-8.8, y + 8.6, 0), Vec3(8.8, y + 9, -7))
    }

    // MARK: Static Heights: aqua from the radio, green things in tubs

    private static func heights(_ c: inout City) {
        high(&c)
        let L = City.left, B = City.back, w: Float = 7.2, y = street
        c.house(w + 0.4, 8.6, y, face: L, [.cityShopShut, .cityHomeA, .cityHomeC, .cityHomeD], tint: Vec3(0.92, 0.98, 1.05)); c.house(w + 0.4, 13.7, y, face: L, [.cityShopOpen, .cityHomeB, .cityHomeA, .cityHomeC], roof: .cityPitched)
        for (f, id) in [(Float(27.1), MeshID.cityShopOpen), (32.2, .cityShopShut), (37.2, .cityShopOpen)] { c.house(w, f, y, face: L, [id, .cityHomeA], roof: nil, shift: 0) }
        c.house(w, 44.0, y, face: L, [.cityShopOpen, .cityHomeB], roof: nil, shift: 0); c.house(w, 47.5, y - 0.01, face: 0, [.cityShopShut, .cityHomeC], roof: nil, shift: 0)
        for f in [Float(27.1), 37.2, 44] { c.awning(w - 2.5, f, y + 2.95, face: L, tint: Vec3(0.85, 1.0, 1.0)); c.light(3.7, f, y + 2, Hue.lamp * 0.8, radius: 7) }
        c.sign(.citySignWideB, w - 2.62, 27.1, y + 3.95, face: L, Hue.sea); c.sign(.citySignTallC, 5.0, 11.2, y + 8.6, face: L, Hue.sea, glow: 2); c.sign(.citySignRoundA, 4.7, 34.8, y + 4.8, face: L, Hue.amber)
        // The courier's depot by the way in.
        c.put(.cityCarrier, 1.9, 9.6, y + 0.35, face: 0.3, solid: Vec3(2.6, 0.2, 1.8)); c.put(.cityCrates, 1.9, 9.6, y + 0.35, face: 0.3); c.put(.cityCrates, 3.6, 12.4, y, face: 1.3, solid: Vec3(1.8, 0.7, 1)); c.put(.cityNotice, 4.2, 24.0, y, face: L, solid: Vec3(2, 2, 0.3)); c.put(.cityVending, 4.4, 30.0, y, face: L, solid: Vec3(1, 1.95, 0.72)); c.put(.cityBench, -8.8, 32, y, face: L, solid: Vec3(1.7, 0.6, 0.6)); c.put(.cityPlanter, -9.2, 38, y, face: L, solid: Vec3(2.4, 0.5, 0.7))
        c.lamp(-8.6, 15.6, y, face: City.toRight); c.lamp(-8.6, 44, y, face: City.toRight); c.lamp(3.4, 41, y, face: L); c.vent(-7, 11, y); c.vent(3.8, 49, y)
        c.rails(Vec2(-9.8, 6.2), Vec2(18.2, 6.2), y); c.rails(Vec2(-9.8, 6.4), Vec2(-9.8, 17.8), y); c.rails(Vec2(-9.8, 26.2), Vec2(-9.8, 49.8), y); c.rails(Vec2(-0.6, 49.8), Vec2(4.4, 49.8), y)
        c.lip(Vec2(6.1, 17.05), Vec2(6.1, 19.9), 7.8); c.lip(Vec2(10.45, 17.2), Vec2(10.45, 20.2), 9.6); c.lip(Vec2(12.2, 21.45), Vec2(15.4, 21.45), 11.3); c.lip(Vec2(11.4, 24.6), Vec2(15.4, 24.6), radio)
        c.light(7.5, 18.5, 9.4, Hue.amber * 1.2, radius: 6); c.light(13, 21, 12.2, Hue.amber * 1.1, radius: 6)
        c.lip(Vec2(8.4, 39.4), Vec2(12.8, 39.4), radio, Hue.sea); c.lip(Vec2(8.4, 41.6), Vec2(12.8, 41.6), garden, Hue.sea); c.lip(Vec2(8.4, 49.9), Vec2(11.6, 49.9), garden, Hue.sea)
        // Aunt Static's roof: the hut, the aerial, the horns turned to face the street.
        c.house(15.3, 36.6, radio, face: L, [.cityHomeB], tint: Vec3(0.9, 1.05, 1.05)); c.put(.cityHorns, 5.6, 38.6, radio, face: 1.6, solid: Vec3(0.3, 4, 0.3)); c.put(.cityHorns, 17, 25.6, radio, face: 4, solid: Vec3(0.3, 4, 0.3)); c.sign(.citySignTallB, 12.8, 34.6, radio + 3.3, face: L, Hue.sea, scale: 0.62, glow: 2.4)
        c.sign(.citySignWideC, 4.55, 32.2, radio - 1.2, face: L, Hue.sea, scale: 1.25, glow: 1.8); c.put(.cityPlanter, 16.8, 29.4, radio, face: L, solid: Vec3(2.4, 0.5, 0.7)); c.put(.cityParasol, 15.4, 31.8, radio, tint: Vec3(0.8, 1.1, 1.1), solid: Vec3(0.9, 0.8, 0.9)); c.vent(6.2, 26.4, radio); c.light(14, 31, radio + 1.6, Hue.lamp * 0.8, radius: 7)
        c.rails(Vec2(4.8, 25), Vec2(4.8, 30.2), radio); c.rails(Vec2(4.8, 34), Vec2(4.8, 39.3), radio); c.rails(Vec2(17.8, 24.7), Vec2(17.8, 39.3), radio)
        // The roof garden and the cable car.
        c.put(.cityPlanter, 6.0, 43.4, garden, face: L, solid: Vec3(2.4, 0.5, 0.7)); c.put(.cityPlanter, 6.0, 46.4, garden, face: L, solid: Vec3(2.4, 0.5, 0.7)); c.put(.cityPlanter, 15.9, 48.4, garden, face: L, solid: Vec3(2.4, 0.5, 0.7)); c.put(.cityGarden, 14.4, 44.6, garden - 0.14, face: B, scale: 0.8, solid: Vec3(4.9, 0.72, 4.9))
        c.put(.cityPylon, 7.0, 49.0, garden + 5.6, scale: 0.9); c.a.kit.blocker(c.spot(7.0, 49, garden), bottom: 0.45, top: 0.4, height: 5); c.light(10, 48.6, garden + 2.2, Hue.lamp * 0.9, radius: 7); c.rails(Vec2(4.8, 41.7), Vec2(4.8, 49.8), garden)
        c.cables(Vec3(10, garden + 5.0, 50.4), Vec3(11.4, 9.6, 71.6), long: 10); c.put(.cityPylon, 13.8, 71.8, 10.0, scale: 0.7)
        c.lamp(19, 80, 4, face: City.left); c.rails(Vec2(5.2, 81.3), Vec2(19.8, 81.3), 4); c.put(.cityVending, 18.6, 71.4, 4, face: 0, solid: Vec3(1, 1.95, 0.72)); c.light(18.6, 72.8, 5.4, Vec3(0.9, 1.6, 1.4), radius: 5)
    }

    // MARK: The Dry Canal: water gone, people moved in; violet, and the wet floor

    private static func canal(_ c: inout City) {
        c.district(0, 0, 128); let B = City.back
        c.put(.citySluice, 24, 0, -0.1, face: City.toRight, scale: 1.75); c.put(.citySluiceGate, 24, 0, 5.6, face: City.toRight, scale: 1.75); for s in [Float(-1), 1] { c.a.kit.blocker(box: Vec3(1.2, 7, 2.2), at: c.spot(24, s * 4.75, -0.3), yaw: City.yaw) }
        for (k, r) in stride(from: Float(-12), through: 58, by: 14).enumerated() {
            let s: Float = k % 2 == 0 ? 1 : -1
            c.light(r, s * 4.6, 3.0, Hue.violet * 1.1, radius: 9)
            if r < 50 { c.light(r + 5, s * -4.4, 3.2, k % 2 == 0 ? Hue.lamp * 0.32 : Hue.violet * 0.8, radius: 9) }
            c.cables(Vec3(r + 3, 8.6, -6.6), Vec3(r + 1, 9.4, 6.6))
        }
        for r in stride(from: Float(-16), through: 60, by: 4) { c.put(.cityStrip, r, 5.80, 2.7, face: B, tint: Hue.violet * 0.6) }                       // one line of light all the way down
        for (r, s) in [(Float(-6), Float(-1)), (12, 1), (34, -1), (52, 1)] { c.a.kit.prop(.cityPlanter, .trs(c.spot(r, s * 6.3, 4.62), yaw: City.face(s > 0 ? 0 : B))); c.cables(Vec3(r, 6.4, -6.2), Vec3(r + 5, 6.2, 6.2), .cityLaundry, long: 7) }
        c.sign(.citySignWideC, 44, 5.86, 3.6, face: B, Hue.violet, scale: 1.3, glow: 2); c.sign(.citySignTallC, 8, -5.9, 5.4, face: 0, Hue.violet, glow: 2.2)
        // Homes over the quay walls on both sides, never the same height twice.
        for (i, r) in stride(from: Float(-14), through: 58, by: 5.3).enumerated() {
            let id: [MeshID] = [.cityHomeA, .cityHomeC, .cityHomeB, .cityHomeD]
            if i % 5 != 2 { c.house(r, 9.6, 4.6, face: 0, (0..<(1 + i * 7 % 3)).map { id[($0 * 3 + i) % 4] }, roof: i % 3 == 0 ? .cityGarden : i % 3 == 1 ? .cityPitched : .cityRoof, tint: Vec3(0.92, 0.94, 1.08)) }
            if i % 4 != 1, r > 8 || r < -4 { c.house(r, -9.6, 4.6, face: B, (0..<(1 + (i * 5 + 1) % 3)).map { id[($0 + i * 3) % 4] }, roof: i % 3 == 0 ? .cityRoof : .cityGarden, tint: Vec3(0.98, 0.92, 1.0)) }
        }
        c.fish(38, 0, 7.6, length: 3.6, orbit: 5.2, phase: 2.0, Vec3(0.62, 0.5, 1.0))
    }

    // MARK: The Lower Quarter: houseboats on dry land

    private static func lowerQuarter(_ c: inout City) {
        low(&c)
        let L = City.left, R = City.toRight, B = City.back
        c.put(.cityHouseboat, 21, 52.6, 0, face: R + 0.08, tint: Vec3(1.1, 0.9, 0.85), solid: Vec3(3, 2.8, 8)); c.put(.cityHouseboat, 14.6, 64.6, 0, face: L - 0.1, tint: Vec3(0.85, 1.0, 0.9), solid: Vec3(3, 2.8, 8)); c.put(.cityHouseboat, -27, 60.4, 0, face: 0.2, solid: Vec3(3, 2.8, 8))
        for p in [Vec2(17.6, 55.2), Vec2(12, 62), Vec2(-24, 57)] { c.light(p.x, p.y, 2.2, Hue.lamp * 0.8, radius: 8) }
        c.lamp(9.6, 51.4, 0, face: 0); c.lamp(-2.8, 52.4, 0, face: 0); c.lamp(-19, 65.4, 0, face: B)
        // Gladwyn's bottled daylight, beside the bellows.
        c.put(.cityStall, -10.4, 52.6, 0, face: 0, tint: Vec3(1.15, 1.0, 0.8), solid: Vec3(2.8, 1, 1.6)); c.put(.cityVending, -13.6, 51.6, 0, face: 0, solid: Vec3(1, 1.95, 0.72)); c.light(-13.6, 53, 1.6, Vec3(0.9, 1.6, 1.4), radius: 5); c.light(-13.0, 57.6, 2.6, Hue.lamp * 1.1, radius: 7)
        for r in [Float(-28.4), -23.2, -18] { c.house(r, 47.4, 0, face: 0, r == -18 ? [.cityHomeD, .cityHomeB, .cityHomeA] : r == -23.2 ? [.cityHomeC, .cityHomeA] : [.cityHomeD], roof: r == -18 ? .cityGarden : .cityRoof, tint: Vec3(0.95, 0.92, 1.05)) }
        for r in [Float(-12.4), 11.6, 16.8, 22] { c.house(r, 47.4, 0, face: 0, r > 12 ? [.cityHomeA, .cityHomeD] : [.cityHomeB], roof: r == 16.8 ? .cityPitched : .cityGarden, tint: Vec3(0.95, 0.92, 1.05)) }
        c.sign(.citySignRoundB, -10.6, 49.8, 3.4, face: 0, Hue.amber, scale: 1.2, glow: 2.4); c.sign(.citySignTallC, 14.2, 49.9, 5.2, face: 0, Hue.violet, scale: 0.9, glow: 2.4); c.sign(.citySignTallB, 24.6, 66.9, 7.6, face: B, Hue.violet, glow: 2.6); c.sign(.citySignWideB, -16, 67.6, 3.4, face: B, Hue.violet, scale: 1.5, glow: 2.2)
        for r in [Float(9), 15, 21, 27] { c.put(.cityStrip, r, 66.9, 10.6, face: B, tint: Hue.violet * 0.55) }
        for i in 0..<4 { c.a.kit.prop(.cityCanalWall, .trs(c.spot(-29 + Float(i) * 6, 67.5, 4.6), yaw: City.face(0))) }; c.a.kit.blocker(box: Vec3(24, 6, 0.8), at: c.spot(-20, 67.9, 0), yaw: City.yaw)
        for i in 0..<3 { c.a.kit.prop(.cityCanalWall, .trs(c.spot(-32, 53 + Float(i) * 6, 4.6), yaw: City.face(L))) }; c.a.kit.blocker(box: Vec3(0.8, 6, 18), at: c.spot(-32.4, 59, 0), yaw: City.yaw)
        for (r, l) in [(Float(-18), Float(28)), (19.4, 21.2)] { c.a.kit.blocker(box: Vec3(l, 4, 0.5), at: c.spot(r, 49.9, 0), yaw: City.yaw) }
        c.put(.cityCrates, 6, 61.6, 0, face: 0.4, solid: Vec3(1.8, 0.7, 1)); c.put(.cityBins, -20.4, 54.4, 0, face: 2, solid: Vec3(1.5, 0.7, 0.8)); c.vent(26, 62, 0); c.vent(-25.8, 65.2, 0); c.put(.cityPlanter, 7.8, 50.8, 0, face: 0, solid: Vec3(2.4, 0.5, 0.7)); c.put(.cityBench, -16.8, 66.2, 0, face: B, solid: Vec3(1.7, 0.6, 0.6))
        c.lip(Vec2(-1.8, 63.05), Vec2(2, 63.05), 6, Hue.violet); c.light(0.6, 64.6, 7.4, Hue.lamp, radius: 6); c.light(4, 65.4, 10.4, Hue.violet * 1.2, radius: 8)
        c.cables(Vec3(-20, 6.4, 50), Vec3(-16, 6.4, 67)); c.cables(Vec3(9, 7.8, 50), Vec3(7, 11.6, 67)); c.cables(Vec3(26, 8.6, 50), Vec3(23, 11.6, 67)); c.cables(Vec3(-28, 6.6, 50.4), Vec3(-26, 5.4, 66.6), .cityLaundry, long: 7)
    }

    // MARK: Lantern Hill: the lamp nobody has looked at for years, behind the loudest thing in town

    private static func lanternHill(_ c: inout City) {
        low(&c)
        let L = City.left, R = City.toRight, B = City.back, y = yard, mid: Float = 15.2, half = CityKit.slatWidth * 4
        c.put(.cityBillboard, mid, 75.1, y, face: B)
        for s in [Float(-1), 1] { c.a.kit.blocker(box: Vec3(0.5, 12, 0.9), at: c.spot(mid + s * (half + 0.7), 75.1, y), yaw: City.yaw) }
        let slats: [MeshID] = [.citySlat0, .citySlat1, .citySlat2, .citySlat3, .citySlat4, .citySlat5, .citySlat6, .citySlat7]
        for (i, id) in slats.enumerated() { let h = CityKit.slatHook(i), p = c.spot(mid - h.x, 75.1, y + h.y); _ = c.a.platform(id, from: p, to: p, period: 60, group: 1002, yaw: City.face(B), spin: (i % 2 == 0 ? 1 : -1) * (0.55 + 0.11 * Float((i * 3) % 5))) }
        for i in 0..<4 { c.light(mid - half + 1.9 + Float(i) * 3.8, 72.2, y + 6.4, Vec3(1.6, 0.66, 0.40), radius: 10) }
        // Behind it: quiet, an old iron rail, plants gone wild, one bench.
        for (r, f, a) in [(Float(21.4), Float(79.6), L), (9.0, 88.6, B), (12, 88.6, B)] { c.put(.cityPlanter, r, f, y, face: a, solid: Vec3(2.4, 0.5, 0.7)) }
        c.put(.cityBench, 17.8, 79.2, y, face: 0, solid: Vec3(1.7, 0.6, 0.6)); c.lamp(1.2, 85.4, y, face: R); c.lamp(-3.4, 70, y, face: R); c.light(15, 82, y + 2, Hue.lamp * 0.35, radius: 8); c.put(.cityHorns, -0.4, 72.6, y, face: 2, solid: Vec3(0.3, 4, 0.3)); c.put(.cityCrates, 24.6, 70.4, y, face: 0.3, solid: Vec3(1.8, 0.7, 1)); c.vent(18.6, 69.4, y)
        c.house(-7.2, 73, y, face: R, [.cityHomeD, .cityHomeC, .cityHomeA]); c.house(-7.2, 78.2, y, face: R, [.cityShopShut, .cityHomeB], roof: .cityGarden); c.house(-7.2, 83.4, y, face: R, [.cityHomeA, .cityHomeD, .cityHomeC]); c.house(25.4, 77.4, y, face: L, [.cityHomeD, .cityHomeC], roof: .cityPitched)
        c.rails(Vec2(6.2, 67.2), Vec2(27.8, 67.2), y); c.rails(Vec2(-9.8, 67.2), Vec2(1.4, 67.2), y); c.rails(Vec2(-9.8, 89.8), Vec2(27.8, 89.8), y); c.rails(Vec2(27.8, 67.4), Vec2(27.8, 74.6), y); c.lip(Vec2(2, 67.1), Vec2(5.6, 67.1), y)
    }

    // MARK: The Choir Mast, and the keeper's square

    private static func choirMast(_ c: inout City) {
        c.district(4, 0, 168); let L = City.left, R = City.toRight, y = plaza
        c.put(.cityMast, 0, 0, y)
        for i in 0..<5 { let a = Float(i) / 5 * 2 * .pi + 0.31; c.a.kit.blocker(c.spot(sin(a) * 7.2, -cos(a) * 7.2, y), bottom: 1.1, top: 0.55, height: 4.5) }
        for (r, f, h) in [(Float(-34), Float(-78), Float(24)), (30, -76, 28), (44, -4, 34), (-40, -14, 28), (20, 44, 34), (-32, 40, 30)] { c.cables(Vec3(0, y + 24, 0), Vec3(r, h, f), long: 10) }
        c.light(0, 0, y + 6, Hue.bone * 1.5, radius: 13); c.light(0, -10, y + 3, Hue.bone * 0.9, radius: 9); c.lamp(-10.6, -7, y, face: R); c.lamp(10.6, 8, y, face: L)
        c.put(.cityHorns, 10.4, -10.4, y, face: 2, solid: Vec3(0.3, 4, 0.3)); c.put(.cityHorns, -9.6, 10.6, y, face: 5, solid: Vec3(0.3, 4, 0.3)); c.vent(-9.4, 0, y); c.vent(9.4, -4, y)
        c.rails(Vec2(-11.8, -12.2), Vec2(-11.8, 12.8), y); c.rails(Vec2(11.8, -12.2), Vec2(11.8, 12.8), y); c.rails(Vec2(-11.8, -12.2), Vec2(-3.8, -12.2), y); c.rails(Vec2(4.2, -12.2), Vec2(11.8, -12.2), y); c.rails(Vec2(-11.8, 12.8), Vec2(11.8, 12.8), y)
        // The keeper's square: bare, ringed with horns that all look inward.
        let g = gateAt, mid = Vec2(g.x, g.z + 1.7), way = choir.line[choir.line.count - 4].xz - mid
        for i in 0..<11 { let a = Float(i) / 11 * 2 * .pi + 0.2, u = Vec2(cos(a), sin(a)), p = mid + u * 14.6; guard p.y > g.z - 2, u.y < 0.72, simd_dot(u, simd_normalize(way)) < 0.86 else { continue }
            c.a.kit.prop(.cityHorns, .trs(Vec3(p.x, g.y - 3.2, p.y), yaw: yawOf(Vec3(mid.x - p.x, 0, mid.y - p.y)), scale: Vec3(repeating: 1.6))) }
        c.a.kit.light(Vec3(g.x, 18, mid.y + 4), radius: 13, color: Hue.bone * 1.5); for s in [Float(-1), 1] { c.a.kit.light(Vec3(g.x + s * 4, 16.5, g.z - 2), radius: 9, color: Hue.rose * 1.2) }
        c.a.kit.prop(.cityEngine, .trs(Vec3(g.x, 8.4, mid.y), yaw: 0, scale: Vec3(1.6, 1, 1.6)))
    }

    // MARK: What stands around it, moves over it and holds it up

    private static func skyline(_ c: inout City) {
        for (r, f, y) in [(Float(-6), Float(6), Float(-0.6)), (-2, 24, -0.6), (-2, 42, -0.6), (-24, 19, 1), (-115, 85, 3.2), (-101, 99, 3.2), (82, 66, 12), (94, 82, 12), (84, 96, 12), (97, 128, 13), (-72, 128, -5), (-52, 128, -5), (-32, 128, -5), (-50, 148, -1), (-32, 148, -1), (4, 160, 9), (4, 174, 9)] { c.put(.cityEngine, r, f, y, scale: 1.25) }
        c.tramline(Vec3(-60, 11.0, 74.6), Vec3(64, 18.4, 74.6), pylons: [0.02, 0.34, 0.66, 0.98], period: 38)
        // Houses of the second row, set by hand-made rules: near a street but never in it, tops at different heights, the way to the mast left open.
        let roads = [westway, highLine, link, dryCanal, homeward, choir].map { $0.points(every: 6).map(City.grid) }.joined().map { $0 }
        let decks: [(Float, Float, Float, Float)] = [(-14, 11, -8, 50), (-36, -14, 0, 34), (-122, -94, 79, 105), (74, 102.5, 58, 102), (89, 104, 122, 134), (-82, -20, 114, 160), (-20, 62, 117, 139), (-8, 16, 149, 181), (-50, -18, 206, 244), (-62, 66, 70, 96)]
        var made = 0
        for i in -13...14 { for j in -2...20 {
            let h = Noise.hash(Int32(i), Int32(j), 5), h2 = Noise.hash(Int32(i), Int32(j), 6), r = Float(i) * 13.4 + (h - 0.5) * 3, f = Float(j) * 12.6 + (h2 - 0.5) * 3
            if City.at(r, f).y > -146 || City.at(r, f).y < -352 { continue }
            let wall = decks.map { d in max(max(d.0 - r, r - d.1), max(d.2 - f, f - d.3)) }.min() ?? 0; guard wall > 7.4 else { continue }
            guard let near = roads.min(by: { simd_distance(Vec2($0.x, $0.z), Vec2(r, f)) < simd_distance(Vec2($1.x, $1.z), Vec2(r, f)) }) else { continue }
            let d = simd_distance(Vec2(near.x, near.z), Vec2(r, f)); guard d > 11.5, min(d, wall + 6) < 23, h2 > 0.14 else { continue }
            var top = near.y + (h * 30 - 8); if abs(r) < 12, f > 48, f < 200 { top = min(top, near.y - 3) }                       // the axis to the mast stays open
            let to = Vec2(near.x - r, near.z - f), face = abs(to.x) > abs(to.y) ? (to.x > 0 ? City.toRight : City.left) : (to.y > 0 ? 0 : City.back)
            c.put(.cityBlock, r, f, top - 28, face: face, tint: Vec3(0.92, 0.96, 1.06) * (0.88 + 0.2 * h2)); c.a.kit.blocker(box: Vec3(abs(face) == .pi / 2 ? 9.2 : 10.2, 34, abs(face) == .pi / 2 ? 10.2 : 9.2), at: City.at(r, f, top - 34), yaw: City.yaw); made += 1
        } }
        for i in 0..<26 {
            let a = Float(i) / 26 * 2 * .pi, h = Noise.hash(Int32(i), 3, 8), k = 1 + 0.35 * h, p = Vec2(-8, 112) + Vec2(cos(a) * 190, sin(a) * 175) * k
            let z = City.at(p.x, p.y).y; if z > -120 || z < -345 { continue }                       // not in the next world
            c.put([.citySpireA, .citySpireB, .citySpireC][i % 3], p.x, p.y, -24 + 26 * Noise.hash(Int32(i), 4, 8), face: Float(i) * 0.7, scale: 0.9 + 0.8 * h, tint: Vec3(0.9, 0.95, 1.1))
        }
        c.a.kit.skyDressing(around: City.at(-5, 110), radius: Vec2(170, 150), low: -20, clouds: 46, rocks: 0, tint: Vec3(0.085, 0.10, 0.155))
    }

    // MARK: Things for riders

    private static func rides(_ c: inout City) {
        c.handrail(westway, 0.22, 0.42, side: 1); c.handrail(westway, 0.56, 0.78, side: -1); c.handrail(highLine, 0.05, 0.22, side: -1); c.handrail(dryCanal, 0.10, 0.34, side: 1); c.handrail(choir, 0.30, 0.62, side: 1); c.handrail(homeward, 0.20, 0.62, side: 1)
        // Roofs beside the High Line, one hop up from the street and a hop apart, with a ring over each gap.
        for (i, r) in [Float(-20), 4, 28].enumerated() {
            let y: Float = [14.2, 15.2, 16.8][i], B = City.back
            c.deck((r - 7.8) ... (r + 7.8), 85.4 ... 92.6, y: y, thick: 0.6, .roof)
            for k in -1...1 { let x = r + Float(k) * 5.2; c.house(x, 89, y - 0.6 - 9.6, face: B, [.cityHomeD, [.cityHomeA, .cityHomeC, .cityHomeB][(k + 1 + i) % 3], [.cityHomeB, .cityHomeA, .cityHomeC][(k + 1 + i) % 3]], roof: nil, tint: Vec3(0.92, 0.98, 1.02), shift: 0) }
            c.put(.cityPlanter, r + 2, 91.8, y, solid: Vec3(2.4, 0.5, 0.7)); c.vent(r - 5, 91.6, y); c.lip(Vec2(r - 7.7, 86), Vec2(r - 7.7, 92), y, Hue.sea); c.lip(Vec2(r + 7.7, 86), Vec2(r + 7.7, 92), y, Hue.sea)
            if i < 2 { c.a.kit.stuntRing(1950 + i, at: City.at(r + 12, 88.6, y + 3.0), yaw: City.face(City.toRight), radius: 1.9); c.a.glimmers(arc: City.at(r + 7, 88.6, y), City.at(r + 17, 88.6, y + 1), apex: 2, count: 3) }
        }
        c.a.kit.stuntLanding(1952, at: City.at(30, 88.6, 16.8))
        // Kit's cable: from the radio roof all the way home over the tram.
        c.cableway([Vec3(87.6, 26.9, 84.2), Vec3(70, 25.2, 76), Vec3(48, 22.4, 66), Vec3(26, 18.6, 56), Vec3(9, 15.0, 46.4), Vec3(2.6, 13.4, 42)]); c.put(.cityPylon, 47.4, 65.7, 22, face: 1.1, scale: 0.8)
        for t in [Float(0.2), 0.36, 0.52, 0.68, 0.84] { let l = Curve.smooth([Vec3(87.6, 26.9, 84.2), Vec3(70, 25.2, 76), Vec3(48, 22.4, 66), Vec3(26, 18.6, 56), Vec3(9, 15.0, 46.4), Vec3(2.6, 13.4, 42)]), q = l[Int(t * Float(l.count - 1))]; c.a.pickup(.glimmer, at: City.at(q.x, q.z, q.y + 1.1)) }
        for (r, t) in [(westway, Float(0.10)), (westway, 0.86), (highLine, 0.50), (dryCanal, 0.70), (choir, 0.26), (homeward, 0.45)] { let i = Int(t * Float(r.line.count - 1)); c.a.kit.boostStrip(at: r.line[i], yaw: yawOf(r.line[i + 1] - r.line[i])) }
        c.a.kit.stuntRing(1953, at: at(westway, 0.33) + Vec3(0, 3.4, 0), yaw: turn(westway, 0.33)); c.a.kit.stuntRing(1954, at: at(dryCanal, 0.90) + Vec3(0, 3.6, 0), yaw: turn(dryCanal, 0.90)); c.a.kit.stuntRing(1955, at: at(choir, 0.68) + Vec3(0, 3.4, 0), yaw: turn(choir, 0.68))
        c.a.kit.trial(1980, "The Late Parcel", gates: [0.06, 0.26, 0.46, 0.66, 0.90].map { at(homeward, $0) + Vec3(0, 1, 0) } + [City.at(0, 28, 7), City.at(0, 10, 7)], par: 15)
        c.a.kit.noRide(Vec3(gateAt.x, gateAt.y, gateAt.z + 1.7), radius: 10, until: .grotto)
        for r in [westway, highLine, dryCanal, choir] { for (k, p) in r.points(every: 7.5).enumerated().dropFirst(2).dropLast(2) where k % 6 < 4 { c.a.pickup(.glimmer, at: p + r.right(at: min(k * (r.line.count - 1) / max(Int((r.length / 7.5).rounded(.up)), 1), r.line.count - 1)) * (1.6 * sin(Float(k) * 0.55)) + Vec3(0, 1, 0)) } }
    }
    static func at(_ r: RideRoad, _ t: Float) -> Vec3 { r.line[Int(t * Float(r.line.count - 1))] }
    static func turn(_ r: RideRoad, _ t: Float) -> Float { let i = min(Int(t * Float(r.line.count - 1)), r.line.count - 2); return yawOf(r.line[i + 1] - r.line[i]) }

    // MARK: Things to find, and those who mind

    private static func extras(_ c: inout City) {
        hub(&c); let y = street
        c.foe(.gloamb, 0.5, 25, y, leash: 6); c.foe(.wispmoth, 0, 37, y, leash: 8, as: .drizzle)
        c.a.glimmers(arc: Vec3(0, 6, -138.8), Vec3(0, 6, -141.6), apex: 1.2, count: 3); c.seeds([Vec2(0.4, 3), Vec2(-0.6, 9), Vec2(-1, 15)], 5, y); c.seeds([Vec2(0.4, 22), Vec2(-0.8, 34), Vec2(0.6, 44)], 6, y); c.seeds([Vec2(-6.4, 16.6), Vec2(-12, 16.8), Vec2(-18, 18.6)], 4, y)
        court(&c)
        c.foe(.gloamb, 4.6, -4.6, y, leash: 6, as: .lidling); c.foe(.gloamb, -5.6, 5.0, y, leash: 6); c.foe(.gloamb, 6.4, 5.4, y, leash: 6)
        high(&c)
        c.foe(.gloamb, -3, 32, y, leash: 6); c.foe(.thornback, -1, 40, y, leash: 7, as: .stovegut); c.foe(.wispmoth, 8, 34.6, radio, leash: 8); c.foe(.gloamb, 11.6, 46.4, garden, leash: 5)
        c.a.glimmers(arc: c.spot(5.4, 18.5, y), c.spot(6.9, 18.5, 7.8), apex: 0.8, count: 2); c.a.glimmers(arc: c.spot(9, 18.6, 7.8), c.spot(11, 18.7, 9.6), apex: 0.8, count: 2); c.a.glimmers(arc: c.spot(13, 20.2, 9.6), c.spot(13.4, 21.8, 11.3), apex: 0.8, count: 2)
        c.seeds([Vec2(12.6, 27), Vec2(11.2, 32), Vec2(10.6, 38)], 5, radio); c.a.glimmers(arc: c.spot(10.6, 39.6, radio), c.spot(10.6, 41.8, garden), apex: 1, count: 2); c.seeds([Vec2(10.2, 44), Vec2(10, 48.6)], 3, garden)
        for i in 0..<4 { let t = 0.2 + 0.2 * Float(i); c.a.pickup(.glimmer, at: lerp(c.spot(10, 52.7, garden), c.spot(11, 68.2, 4.2), t) + Vec3(0, 1.1, 0)) }
        low(&c)
        c.foe(.thornback, 6, 56, 0, leash: 8); c.foe(.gloamb, -20, 60.4, 0, leash: 6); c.foe(.wispmoth, -4, 54.6, 0, leash: 8); c.foe(.thornback, -22, 56.6, 0, leash: 7, as: .stovegut)
        c.foe(.thornback, 1, 80, yard, leash: 7); c.foe(.gloamb, 21, 71, yard, leash: 6); c.foe(.wispmoth, 12, 86, yard, leash: 9, as: .drizzle)
        c.seeds([Vec2(24, 58), Vec2(12, 58.4), Vec2(-2, 57.6), Vec2(-10, 57.6)], 7, 0); for (r, y0) in [(Float(-3.6), Float(2.2)), (-3.6, 4.2), (3.8, 8.4), (3.8, 10.4)] { c.a.pickup(.glimmer, at: c.spot(r, 65, y0)) }
        c.seeds([Vec2(3.8, 69.4), Vec2(3.8, 74.6), Vec2(5.0, 79.6), Vec2(9.4, 81)], 6, yard); c.a.glimmers(ring: c.spot(15, 82.4), radius: 3, count: 6, below: yard + 1.5)
        c.a.springcap(at: c.spot(24, 70.8), below: yard + 1); c.a.pickup(.bigGlimmer, at: c.spot(24.8, 77.4, yard + 7.9))
        c.district(4, 0, 168); c.foe(.thornback, 3, 0, plaza, leash: 7); c.foe(.gloamb, -5, 6, plaza, leash: 6); c.a.glimmers(ring: c.spot(0, 0), radius: 4, count: 6, below: plaza + 1.5); c.a.pickup(.bigGlimmer, on: c.spot(0, 9.6), below: plaza + 1.5)
        hub(&c); c.a.pickup(.bigGlimmer, at: City.at(4, 88.6, 16.4))
        for (r, f, h) in [(Float(-22.6), Float(30.4), Float(6)), (-99.6, 102.6, 9), (100.6, 84, radio + 13), (-79.6, 134.6, 0), (-53.6, 157.6, yard), (12.6, 179, plaza)] { c.a.pickup(.petal, on: City.at(r, f), below: h + 1.5) }
    }

    /// What `Guide` needs to lead people off the main road and home again.
    private static func sideRoads(_ c: City, _ l: inout LevelData) {
        func road(_ p: [Vec3]) { let q = p.map { c.a.kit.on(City.at($0.x, $0.z), below: $0.y + 1.5) }; l.detours.append(q); l.detours.append(q.reversed()) }
        road([Vec3(-1, 6, 16.4), Vec3(0, 6, 24), Vec3(0, 6, 34), Vec3(-0.6, 6, 42)] + homeward.points(every: 9).reversed().map(City.grid) + [Vec3(-48, 0, 128)])
        road([Vec3(80, 19, 74), Vec3(80, 19, 84)] + link.points(every: 9).map(City.grid) + [Vec3(97, 17, 128)])
        road([Vec3(-105, 9, 98), Vec3(-108, 9, 97.6), Vec3(-111.4, 9, 92.6)])
        road([Vec3(4, 14, 145.5), Vec3(4, plaza, 152), Vec3(4, plaza, 160)])
    }
}
