import Foundation
import simd

/// Everything one region places on top of its `TerrainKit` land: ids, the critical route, pickups and foes.
/// Id blocks inside a region: 0... objects, 200... platforms, 300... enemies, 400... pickups.
struct SkyRegionDraft {
    var kit: TerrainKit
    private var out = LevelData()
    private var nextObject: Int, nextPlatform: Int, nextEnemy: Int, nextPickup: Int
    private let region: Int

    init(region: Int, theme: TerrainTheme, min: Vec2, max: Vec2, seed: UInt64) {
        kit = TerrainKit(theme: theme, min: min, max: max, seed: seed); self.region = region
        nextObject = region * 1000; nextPlatform = nextObject + 200; nextEnemy = nextObject + 300; nextPickup = nextObject + 400
    }

    // MARK: Interactive things

    /// Stands an object on the ground. `clear` metres around it stay free of planting.
    @discardableResult mutating func object(_ kind: ObjectKind, at p: Vec2, yaw: Float = 0, scale: Float = 1, clear: Float = 1.5) -> Vec3 {
        let q = kit.on(p); object(kind, floating: q, yaw: yaw, scale: scale)
        kit.keepOut.append(Vec3(p.x, p.y, clear)); return q
    }
    mutating func object(_ kind: ObjectKind, floating p: Vec3, yaw: Float = 0, scale: Float = 1) {
        out.objects.append(ObjectSpawn(id: nextObject, kind: kind, position: p, yaw: yaw, scale: scale)); nextObject += 1
    }
    /// Lamp post at `post`; the hero returns to `stand`, looking along `facing`.
    mutating func checkpoint(_ index: Int, post: Vec2, stand: Vec2, facing: Vec2) {
        object(.checkpoint(index: index), at: post)
        let p = kit.on(stand)
        out.checkpoints.append(CheckpointInfo(index: index, position: p, yaw: yawOf(kit.on(facing) - p), region: region))
        kit.light(kit.on(post, lift: 1.9), radius: 6, color: Vec3(1.8, 1.1, 0.4))
    }
    /// Tower prop with its turning sails; `yaw` is the way the sails face.
    mutating func windmill(at p: Vec2, yaw: Float, scale: Float) {
        kit.prop(.windmillTower, at: p, yaw: yaw, scale: scale)
        let base = kit.on(p, lift: -0.04 * scale)
        object(.windmill, floating: base + (Vec3(0, Self.hubHeight, 0) + yawForward(yaw) * Self.hubReach) * scale, yaw: yaw, scale: scale)
    }
    private static let hubHeight: Float = 8.2, hubReach: Float = 2.55       // where the art library puts the axle of `windmillTower`

    mutating func enemy(_ kind: EnemyKind, at p: Vec2, lift: Float = 0, leash: Float = 9, as cast: GloamKind? = nil) {
        out.enemies.append(EnemySpawn(id: nextEnemy, kind: kind, position: kit.on(p, lift: lift), leash: leash, cast: cast)); nextEnemy += 1
    }
    @discardableResult mutating func platform(_ mesh: MeshID, _ a: Vec3, _ b: Vec3? = nil, period: Float = 6, phase: Float = 0, group: Int = 0,
                                              yaw: Float = 0, spin: Float = 0, crumbles: Bool = false) -> Int {
        out.platforms.append(PlatformSpawn(id: nextPlatform, mesh: mesh, a: a, b: b ?? a, period: period, phase: phase, group: group, yaw: yaw, spin: spin, crumbles: crumbles))
        nextPlatform += 1; return nextPlatform - 1
    }

    // MARK: Pickups

    mutating func pickup(_ kind: PickupKind, _ p: Vec3) { out.pickups.append(PickupSpawn(id: nextPickup, kind: kind, position: p)); nextPickup += 1 }
    mutating func pickup(_ kind: PickupKind, at p: Vec2) { pickup(kind, kit.on(p, lift: kind == .bigGlimmer ? 1.0 : 0.8)) }
    /// Evenly spaced along the ground between two points, ends included.
    mutating func glimmers(from a: Vec2, to b: Vec2, count: Int) {
        for i in 0..<count { pickup(.glimmer, at: a + (b - a) * (Float(i) / Float(max(count - 1, 1)))) }
    }
    mutating func glimmers(around c: Vec2, radius: Float, count: Int, phase: Float = 0) {
        for i in 0..<count { let a = phase + Float(i) / Float(count) * 2 * .pi; pickup(.glimmer, at: c + Vec2(cos(a), sin(a)) * radius) }
    }

    // MARK: Route

    mutating func step(_ move: PathNode.Move = .walk, _ p: Vec3) {
        if let last = out.path.last { kit.keepLensClear(from: last.position.xz, to: p.xz) }
        out.path.append(PathNode(position: p, move: move))
    }
    mutating func step(_ move: PathNode.Move = .walk, _ p: Vec2) { step(move, kit.on(p)) }
    mutating func walk(_ points: [Vec2]) { for p in points { step(.walk, p) } }
    mutating func drive(_ r: RideRoad, every gap: Float = 9) { for p in r.points(every: gap) { step(.drive, p) } }

    // MARK: Dressing

    /// Little cloth flags on a sagging line between two poles.
    mutating func pennants(from a: Vec3, to b: Vec3, sag: Float = 0.9, colors: [Vec3]) {
        guard !colors.isEmpty else { return }
        let n = max(Int(simd_distance(a, b) / 0.7), 3)
        func rope(_ t: Float) -> Vec3 { lerp(a, b, t) - Vec3(0, sag * 4 * t * (1 - t), 0) }
        var m = MeshBuilder()
        m.tube((0...10).map { rope(Float($0) / 10) }, radii: [0.025], segments: 4, .init(kit.theme.wood * 0.7, .fabric))
        for i in 0..<n {
            let p = rope((Float(i) + 0.2) / Float(n)), q = rope((Float(i) + 0.8) / Float(n)), tip = (p + q) * 0.5 - Vec3(0, 0.62, 0), normal = simd_cross(q - p, .up)
            for s in [Float(1), -1] {                                      // both faces
                let i0 = UInt32(m.mesh.vertices.count), c = colors[i % colors.count]
                for (v, sway) in [(p, Float(0)), (q, 0), (tip, 0.8)] { m.mesh.vertices.append(MeshBuilder.vertex(v, normal * s, .init(c, .fabric, emissive: 0.06, sway: sway))) }
                m.mesh.indices += s > 0 ? [i0, i0 + 2, i0 + 1] : [i0, i0 + 1, i0 + 2]
            }
        }
        kit.addVisual(m.mesh)
    }
    mutating func pole(_ p: Vec2, height: Float) -> Vec3 {
        let q = kit.on(p)
        var m = MeshBuilder(); m.cylinder(bottom: 0.13, top: 0.08, height: height + 0.3, segments: 7, .init(kit.theme.wood * 0.85, .wood), .translation(q - Vec3(0, 0.3, 0)))
        m.ellipsoid(Vec3(repeating: 0.15), rings: 5, segments: 8, .init(Vec3(0.95, 0.72, 0.30), .metal), .translation(q + Vec3(0, height, 0)))
        kit.addVisual(m.mesh); kit.blocker(q, bottom: 0.16, top: 0.16, height: height)
        return q + Vec3(0, height - 0.1, 0)
    }
    /// Billowing floor of cloud far below. `gap` keeps puffs out of circles (xz, radius).
    mutating func cloudSea(min lo: Vec2, max hi: Vec2, y: ClosedRange<Float>, count: Int, scale: ClosedRange<Float>, tint: Vec3) {
        for i in 0..<count {
            // Halton points: even cover without visible rows.
            func halton(_ base: Int) -> Float { var f: Float = 1, r: Float = 0, k = i + 1; while k > 0 { f /= Float(base); r += f * Float(k % base); k /= base }; return r }
            let p = lo + (hi - lo) * Vec2(halton(2), halton(3)), s = kit.rng.range(scale.lowerBound, scale.upperBound)
            kit.prop(.cloudPuff, .trs(Vec3(p.x, kit.rng.range(y.lowerBound, y.upperBound), p.y), yaw: kit.rng.range(0, 2 * .pi), scale: Vec3(s * 1.25, s * 0.7, s)), tint: tint * kit.rng.range(0.94, 1.04))
        }
    }

    func finish(into l: inout LevelData) {
        kit.finish(into: &l)
        l.objects += out.objects; l.platforms += out.platforms; l.enemies += out.enemies
        l.pickups += out.pickups; l.checkpoints += out.checkpoints; l.path += out.path
    }
}

/// Region 2, "Galehitch": the sky harbour. Storm cliffs a long sail apart, piers between them, wind lanes across the gaps.
/// Drawn straight in world coordinates. The places are built in HarbourPlaces.swift, the sky around them in HarbourSky.swift.
enum LevelCliffs {
    static let theme = TerrainTheme(grass: Vec3(0.33, 0.39, 0.27), grassWarm: Vec3(0.50, 0.44, 0.29), grassDeep: Vec3(0.22, 0.29, 0.24), lip: Vec3(0.34, 0.37, 0.26),
                                    path: Vec3(0.47, 0.43, 0.39), pathEdge: Vec3(0.38, 0.37, 0.32), soil: Vec3(0.24, 0.21, 0.21),
                                    rockLight: Vec3(0.42, 0.41, 0.42), rockMid: Vec3(0.30, 0.31, 0.35), rockDeep: Vec3(0.17, 0.18, 0.23),
                                    stone: Vec3(0.40, 0.41, 0.44), wood: Vec3(0.44, 0.36, 0.28))
    static let flags = [Vec3(0.55, 0.27, 0.20), Vec3(0.66, 0.52, 0.30), Vec3(0.26, 0.38, 0.39), Vec3(0.68, 0.64, 0.55)]
    static let checkpointBase = 20, liftGroup = 2, hoistGroup = 3

    // MARK: Ground. Heights are the walkable tops; the harbour climbs from the quay to the light.

    static let quay = Deck(Vec3(80, 14, -481), 44, 23)
    static let sailFloor = Deck(Vec3(48.7, 20.5, -510), 13.2, 15)
    static let yard = Deck(Vec3(168, 27, -547), 21, 19)
    static let crossing = Deck(Vec3(148.6, 27, -540.6), 11, 11)                 // where the pier from Tern Table meets the one to the yard
    static let ledge = Deck(Vec3(190.5, 36.5, -564.5), 17, 17)
    static let lookout = Deck(Vec3(195.6, 38.4, -561), 6, 6)
    static let crowsNest = Deck(Vec3(205, 41.5, -577), 6, 6, yaw: 0.4)
    static let arena = Deck(Vec3(80, 44, -696), 24, 21)

    static let town = Isle(Vec3(80, 16, -507.5), radius: Vec2(27, 13), wobble: 0.05, depth: 25, mesa: true, bump: 0, pins: [Vec2(80, -494.6), Vec2(80, -521), Vec2(107, -508)], features: [.flat(Vec2(80, -507.5), radius: 30, y: 16)])
    static let saltTable = Isle(Vec3(-50, 16.5, -507), radius: Vec2(35, 21), wobble: 0.09, depth: 26, mesa: true, bump: 0.04, cell: 1.8, features: [.flat(Vec2(-50, -507), radius: 40, y: 16.5)])
    static let gullRock = Isle(Vec3(-76, 20.5, -588), radius: Vec2(27, 19), wobble: 0.10, depth: 30, mesa: true, bump: 0.25, cell: 1.15, features: [.flat(Vec2(-78, -590), radius: 11, y: 20.5, blend: 5)])
    static let halfway = Isle(Vec3(72, 24.6, -563), radius: Vec2(18, 12), wobble: 0.10, depth: 34, mesa: true, bump: 0.12, features: [.flat(Vec2(72, -561), radius: 7, y: 24.6, blend: 6)])
    static let ternTable = Isle(Vec3(186, 20, -501), radius: Vec2(27, 18), wobble: 0.08, depth: 29, mesa: true, bump: 0.10, cell: 1.4)
    static let ropeRock = Isle(Vec3(50, 40.8, -633), radius: Vec2(17, 11), wobble: 0.10, depth: 46, mesa: true, bump: 0.08, features: [.flat(Vec2(50, -632), radius: 8, y: 40.8, blend: 5)])
    static let lampRock = Isle(Vec3(-125, 43, -619), radius: Vec2(23, 18), wobble: 0.08, depth: 52, mesa: true, bump: 0.10, cell: 1.2, features: [.flat(Vec2(-125, -618), radius: 13, y: 43, blend: 5)])

    // MARK: Roads

    /// Sail floor to the salt, over the salt, and up to the wreck.
    static let westPier = RideRoad.along([Vec3(45, 20.5, -506.2), Vec3(33, 20.4, -505.4), Vec3(16, 19.4, -498), Vec3(-1, 17.6, -492.4), Vec3(-13, 16.7, -495.4), Vec3(-23, 16.52, -500.6)], width: 5.6, surface: .boards)
    static let saltRun = RideRoad.along([Vec3(-23, 16.52, -500.6), Vec3(-36, 16.52, -506.4), Vec3(-52, 16.52, -508), Vec3(-68, 16.52, -506.4), Vec3(-81, 16.52, -509)], width: 7, surface: .earth, lean: 0)
    static let gullRoad = RideRoad.along([Vec3(-81, 16.52, -509), Vec3(-93, 17.0, -515), Vec3(-102, 18.2, -528), Vec3(-103, 19.4, -544), Vec3(-96, 20.3, -559), Vec3(-86, 20.5, -572.5)], width: 5.8)
    /// Wreck, Halfway Rock, breakers' yard.
    static let northRoad = RideRoad.along([Vec3(-57, 20.6, -592), Vec3(-44, 21.0, -596), Vec3(-28, 22.0, -597), Vec3(-11, 23.4, -588), Vec3(3, 24.8, -572), Vec3(20, 24.6, -560), Vec3(40, 24.6, -556), Vec3(50, 24.6, -558.4), Vec3(58.5, 24.6, -561)], width: 5.8)
    static let yardPier = RideRoad.along([Vec3(84.5, 24.64, -561.3), Vec3(92, 24.85, -559.4), Vec3(106, 25.3, -552), Vec3(122, 26.0, -542), Vec3(138, 26.8, -538.6), Vec3(152, 27, -543), Vec3(161, 27, -546)], width: 5.6, surface: .boards)
    /// From the town over Tern Table to the yard, and the short way down from Halfway Rock.
    static let ternRoad = RideRoad.along([Vec3(102, 16, -508), Vec3(114, 16.1, -506), Vec3(128, 17.0, -498), Vec3(144, 18.4, -492.6), Vec3(158, 19.7, -494.6), Vec3(168, 20.0, -498)], width: 5.8)
    static let ternPier = RideRoad.along([Vec3(200, 20.1, -505), Vec3(212, 20.4, -506.6), Vec3(222.4, 21.1, -511.4), Vec3(228.6, 22.0, -520.6), Vec3(228.4, 23.0, -531.4), Vec3(221.6, 23.8, -540), Vec3(210.6, 24.4, -543), Vec3(198, 24.8, -539), Vec3(186, 25.3, -532), Vec3(172, 26.0, -528), Vec3(160, 26.7, -531), Vec3(151, 27, -538.4)], width: 5.6, surface: .boards)
    static let shortcut = RideRoad.along([Vec3(72, 24.6, -554.4), Vec3(73.8, 24.5, -548), Vec3(79, 22.7, -540), Vec3(83.4, 20.2, -531.6), Vec3(83.6, 17.8, -523.4), Vec3(81.4, 16.2, -516.6), Vec3(80, 16, -510.4)], width: 5.4)
    /// High ledge to the harbour light.
    static let highRoad = RideRoad.along([Vec3(187, 36.5, -569.5), Vec3(186, 36.7, -582), Vec3(181, 37.1, -597), Vec3(167, 37.8, -610), Vec3(149, 38.6, -616), Vec3(130, 39.4, -615), Vec3(110, 40.0, -611), Vec3(90, 40.4, -614), Vec3(74, 40.7, -622), Vec3(58, 40.8, -630)], width: 5.8, surface: .boards)
    static let lampRoad = RideRoad.along([Vec3(42, 40.8, -634), Vec3(28, 41.0, -639), Vec3(12, 41.3, -641), Vec3(-6, 41.7, -637), Vec3(-24, 42.2, -628), Vec3(-44, 42.6, -622), Vec3(-66, 42.9, -621.4), Vec3(-88, 43, -622), Vec3(-107, 43, -620)], width: 5.8)
    /// The longest pier: straight at the storm.
    static let longPier = RideRoad.along([Vec3(-120, 43, -631), Vec3(-117, 43, -644), Vec3(-107, 43, -657), Vec3(-90, 43.1, -665), Vec3(-66, 43.3, -668), Vec3(-36, 43.6, -667), Vec3(-4, 43.9, -665), Vec3(28, 44, -664), Vec3(50, 44, -663.6), Vec3(60, 44, -664), Vec3(67.6, 44, -665.5), Vec3(74.1, 44, -669.9), Vec3(78.5, 44, -676.3), Vec3(80, 44, -684), Vec3(80, 44, -689)], width: 6.4, surface: .boards)
    static let quayRamp = RideRoad.along([Vec3(80, 14, -481.4), Vec3(80, 14.1, -484.6), Vec3(80, 15.0, -489.4), Vec3(80, 15.9, -494.2), Vec3(80, 16, -498)], width: 6.4, surface: .boards)

    static func build(_ l: inout LevelData) {
        var d = SkyRegionDraft(region: 2, theme: theme, min: Vec2(-190, -740), max: Vec2(290, -440), seed: 2024)
        for s in QuestPlaces.census where s.hint.z < -462 && s.hint.z > -708 { d.kit.keepOut.append(Vec3(s.hint.x, s.hint.z, s.radius + 0.9)) }
        land(&d)
        buildQuay(&d); buildSailFloor(&d); buildSalt(&d); buildWreck(&d); buildHalfway(&d); buildYard(&d); buildLedge(&d); buildRopeRock(&d); buildLampRock(&d); buildLongPier(&d); buildTernTable(&d)
        regatta(&d)
        moorings(&d); backdrop(&d); plant(&d)
        d.finish(into: &l)
        l.detours += detours
        l.regions.append(RegionInfo(name: "Galehitch", subtitle: "Where the sky is tied up for the night", min: Vec3(-185, -20, -706.5), max: Vec3(262, 110, -466),
                                    look: look, killY: 3, ambientParticle: .soft, ambientColor: Vec3(0.40, 0.42, 0.44)))
    }

    private static var look: EnvironmentLook {
        var e = EnvironmentLook()
        e.sunDirection = Vec3(-0.30, 0.31, -0.90).unit; e.sunColor = Vec3(2.5, 1.58, 0.92)
        e.ambientSky = Vec3(0.88, 0.93, 1.02); e.ambientGround = Vec3(0.64, 0.58, 0.53)
        e.skyZenith = Vec3(0.05, 0.09, 0.15); e.skyHorizon = Vec3(0.30, 0.25, 0.22)
        e.fogColor = Vec3(0.33, 0.30, 0.29); e.fogDensity = 0.0040; e.exposure = 1.16
        e.grade = ColorGrade(shadows: Vec3(0.94, 1, 1.08), highlights: Vec3(1.03, 1, 0.95), saturation: 0.97, contrast: 1)
        return e
    }

    private static func land(_ d: inout SkyRegionDraft) {
        let across = RideRoad.along([Vec3(168, 20, -498), Vec3(184, 20, -500), Vec3(200, 20.1, -505)], width: 6)
        d.kit.trails = [Trail([Vec2(80, -496), Vec2(80, -515)], width: 4), Trail([Vec2(80, -502), Vec2(70, -506), Vec2(60, -507.6)], width: 3), Trail([Vec2(80, -505), Vec2(92, -508.4), Vec2(103, -508)], width: 3.4), across.trail,
                        Trail([Vec2(-86, -572), Vec2(-82, -578), Vec2(-78.2, -585)], width: 3), Trail([Vec2(-83, -597), Vec2(-72, -600), Vec2(-58, -592)], width: 2.6), Trail([Vec2(58, -561), Vec2(72, -561.6), Vec2(86, -561)], width: 4), Trail([Vec2(72, -561.6), Vec2(72, -553)], width: 4),
                        Trail([Vec2(60, -629), Vec2(50, -632), Vec2(40, -634.6)], width: 4), Trail([Vec2(-104, -620), Vec2(-114, -620), Vec2(-120, -623), Vec2(-120, -633)], width: 4), Trail([Vec2(-114, -620), Vec2(-124, -615.6)], width: 3)]
        for (i, n) in [(town, 9), (saltTable, 13), (gullRock, 11), (halfway, 7), (ternTable, 10), (ropeRock, 7), (lampRock, 10)] { d.kit.headland(i, clusters: n) }
        d.kit.open(across)
        d.kit.deck(quay, across: true, legs: 7); d.kit.deck(sailFloor, tint: Tar.plankPale, legs: 4.2); d.kit.deck(yard, tint: Tar.plank * 0.92, legs: 4); d.kit.deck(ledge, legs: 5); d.kit.deck(crossing, legs: 3)
        d.kit.deck(lookout, tint: Tar.plankPale, legs: 1.7); d.kit.gangway(Vec3(187.6, 36.5, -561), Vec3(192.65, 38.4, -561)); d.kit.deck(crowsNest, tint: Tar.plankPale, legs: 2.4); d.kit.deck(arena, tint: Tar.plank * 0.85, across: true, legs: 6)
        for (c, r) in [(Vec3(80, 12.2, -481), Vec2(17, 7)), (Vec3(47, 14, -510), Vec2(4.6, 4.8)), (Vec3(168, 24.6, -547), Vec2(8, 7)), (Vec3(190.5, 33.6, -564.5), Vec2(6, 6)), (Vec3(205, 40.6, -577), Vec2(1.6, 1.6)), (Vec3(148.6, 24, -540.6), Vec2(2.6, 2.6)), (Vec3(80, 41, -696), Vec2(8.6, 7))] {
            d.kit.stack(c, radius: r, column: 1.25, skirt: 3, ragged: 1.2)
        }
        for r in [westPier, yardPier, ternPier, highRoad, longPier, quayRamp] { d.kit.boardwalk(r) }
        for r in [gullRoad, northRoad, ternRoad, shortcut, lampRoad] { d.kit.causeway(r, verge: 1.5, depth: 7) }
        for r in [westPier, yardPier, ternPier, highRoad, longPier] { d.kit.trestles(under: r, every: 17) }
        for r in [gullRoad, northRoad, ternRoad, lampRoad] { d.kit.pillars(under: r, every: 30) }
        d.kit.salt(Vec3(saltTable.center.x, 16.52, saltTable.center.z), radius: Vec2(34, 20))
        d.kit.open(saltRun)
    }

    /// Side roads for the guide, one there and one back.
    private static var detours: [[Vec3]] {
        func trip(_ way: [Vec3]) -> [[Vec3]] { [way, way.reversed()] }
        let square = [Vec3(80, 16, -499.5), Vec3(80, 16, -508)]
        let field = RideRoad.along([Vec3(168, 20, -498), Vec3(184, 20, -500), Vec3(200, 20.1, -505)], width: 6).points(every: 9).dropFirst().dropLast()
        return trip(square + [Vec3(80, 16, -514)] + shortcut.points(every: 9).reversed().dropFirst() + [Vec3(72, 24.6, -561.6)])
            + trip(square + [Vec3(92, 16, -508.4)] + ternRoad.points(every: 9) + field + ternPier.points(every: 9))
    }
}
