import Foundation
import simd

/// The woodland round Tumblewick, wide enough to ride. One forest road runs all the way round the village:
/// home -> Bramblemere with the Low Hollow (east) -> Orchard Ridge with the high spring (north-east) -> Lantern Crossing (north) -> Millbeck valley and the Old Wood (west) -> home.
/// Every place has its own ground, its own trees and something to find; two short cuts and a path into the village join them across.
enum MeadowWood {
    // MARK: Roads

    /// Yard gate of the village -> over the mere on boards -> up the ridge -> down through the leaves to the crossing.
    static let mereRoad = RideRoad.along([Vec3(15, 0.9, -17.6), Vec3(27, 0.5, -16.6), Vec3(40, -0.1, -17.4), Vec3(51, -0.5, -20.5), Vec3(59.5, -0.4, -27), Vec3(67.5, -0.3, -34.5), Vec3(77, -0.2, -40), Vec3(86.5, 0.6, -46), Vec3(91, 2.6, -55), Vec3(90, 5.0, -65), Vec3(84, 7.0, -75.5),
                                          Vec3(77.5, 8.4, -86), Vec3(75, 9.5, -97.5), Vec3(75, 10.4, -108.5), Vec3(69.5, 9.9, -119), Vec3(59.5, 8.5, -126.5), Vec3(47, 7.3, -130.5), Vec3(32, 6.5, -132.5), Vec3(17, 6.1, -132.6), Vec3(3, 6, -130.4)])
    /// Daka's door -> the south shore round the Low Hollow -> back onto the mere road.
    static let homeRoad = RideRoad.along([Vec3(10.2, 0, 0.2), Vec3(20, 0, 1.2), Vec3(33, -0.3, 3), Vec3(46, -0.5, 4), Vec3(57, -0.5, 5.2), Vec3(67, -0.4, 8.8), Vec3(78, -0.3, 11.6), Vec3(90, -0.1, 10), Vec3(100, 0.2, 3.4), Vec3(106, 0.4, -7), Vec3(107, 0.6, -19), Vec3(102.5, 0.7, -30), Vec3(95, 0.8, -39), Vec3(89, 1.0, -47.5)])
    /// Crossing -> Millbeck -> the Old Wood -> Daka's door.
    static let woodRoad = RideRoad.along([Vec3(-3, 6, -130.6), Vec3(-16, 5.9, -135.4), Vec3(-30, 5.6, -138.6), Vec3(-45, 5.0, -137), Vec3(-59, 4.3, -130.5), Vec3(-70, 3.8, -120), Vec3(-76, 3.5, -107), Vec3(-80, 3.3, -94), Vec3(-86.5, 3.1, -81), Vec3(-93.5, 2.9, -68), Vec3(-94.5, 2.6, -55), Vec3(-87, 2.2, -43.5),
                                          Vec3(-75, 1.6, -35), Vec3(-62, 1.0, -27), Vec3(-48, 0.5, -17), Vec3(-34, 0.1, -7.2), Vec3(-21, 0, -1.4), Vec3(-9, 0, 0.6)])
    /// From the Old Wood to the west rim of the village, without banked bends.
    static let villagePath = RideRoad.along([Vec3(-85.5, 2.2, -43.6), Vec3(-77, 1.8, -42.5), Vec3(-66, 1.4, -44), Vec3(-55, 1.1, -44.4), Vec3(-46, 1.0, -41.6)], width: 5).lowered(0)
    /// Hidden between the blossom trees: the ridge and the orchard are neighbours after all.
    static let orchardCut = RideRoad.along([Vec3(74.5, 9.3, -94.5), Vec3(66.5, 8.9, -95.9), Vec3(56, 6.9, -96.6), Vec3(49.5, 5.4, -95.6), Vec3(45, 5, -93.4)], width: 5)
    private static let roads = [mereRoad, homeRoad, woodRoad, villagePath, orchardCut]

    private static let hollow = Vec2(82, -14), hollowY: Float = -4.2, springhead = Vec2(94, -96), springY: Float = 12.6
    private static let wayDown = Curve.smooth([Vec3(57.5, -0.5, -9), Vec3(64, -1.7, -9.4), Vec3(71, -3.6, -11.5), Vec3(75, -4.2, -13)])
    private static let springWalk = [Vec2(76, -104), Vec2(82, -102.5), Vec2(88, -99.6), Vec2(91, -97.6)]
    private static let mereY: Float = -1.15
    private static let mere = Curve.smooth([Vec3(57.5, mereY, -28.5), Vec3(64, mereY, -35.6), Vec3(71.6, mereY, -40.4), Vec3(78, mereY, -42.4)])
    private static let beck = Curve.smooth([Vec3(-108, 4.1, -106), Vec3(-99, 3.6, -101), Vec3(-90, 2.9, -96.6), Vec3(-80, 2.3, -95), Vec3(-70, 2.0, -98), Vec3(-61.5, 1.8, -101)])
    private static let flume = [Vec3(-109.5, 9.9, -101), Vec3(-98, 9.6, -92), Vec3(-86, 9.3, -88), Vec3(-74, 9.0, -86.6), Vec3(-63, 8.7, -86.4), Vec3(-53.4, 8.4, -85.4)]
    private static let deep = Vec2(-103, -56)                                    // where the Old Wood is darkest

    static let trails: [Trail] = roads.map(\.trail) + [
        Trail([Vec2(-1.6, -19.6), Vec2(5, -18.4), Vec2(16, -17.6)], width: 2.8), Trail([Vec2(53, -21), Vec2(55, -12), Vec2(57.5, -3), Vec2(60, 5)], width: 2.6), Trail(wayDown.map(\.xz), width: 3.4), Trail(springWalk, width: 2), Trail([Vec2(-6, -131.6), Vec2(0, -130.2), Vec2(6, -131.2)], width: 5),
        Trail([Vec2(-46, -41.6), Vec2(-41.5, -36.5), Vec2(-34, -34), Vec2(-28.6, -36.6)], width: 2), Trail([Vec2(-83, -86), Vec2(-74, -84.6), Vec2(-63, -84)], width: 2.2), Trail([Vec2(-93.4, -60), Vec2(-99, -58), deep], width: 1.8)]

    // MARK: Ground

    struct Land { var east, ridge, west: Isle }

    static func isles(_ a: inout RegionAuthor) -> Land {
        // Bramblemere: a shallow lake in the north, and in the middle of the wood the Low Hollow, sunk behind an old wall.
        var e = Isle(Vec3(hollow.x, 0, hollow.y), radius: Vec2(37, 41), wobble: 0.08, depth: 20, bump: 0.45, cell: 1.25, pins: [Vec2(45.6, -18.6), Vec2(45.4, 4), Vec2(92, -54), Vec2(83, -53)], features: [
            .hill(Vec2(110, 6), radius: 13, height: 3.4), .hill(Vec2(66, -4), radius: 6, height: 1.6), .hill(Vec2(98, -14), radius: 5, height: 1.4),
            .track(mereRoad.part(Vec2(52, -21), Vec2(83, -44)).lowered(0.5)), .river(mere, width: 13, depth: 0.8), .bowl(hollow, radius: 18, depth: 1.9), .track(mereRoad.part(Vec2(44, -18), Vec2(51.6, -21))), .track(mereRoad.part(Vec2(79, -41), Vec2(91, -55))), .track(homeRoad.part(Vec2(44, 4), Vec2(88, -48))),
            .road(wayDown, width: 4, blend: 1.4), .bowl(hollow + Vec2(3.4, -3.4), radius: 5, depth: 0.7)])
        e.steps = [.init(radius: 10.8, y: hollowY + 1.9, wobble: 0.16)]
        let east = a.kit.isle(e); a.kit.terraceWalls(e)
        a.kit.pool(Vec3(hollow.x + 3.4, hollowY - 0.12, hollow.y - 3.4), radius: 4)
        a.kit.lake(on: east, level: mereY, around: mere, reach: 10)
        // Orchard Ridge: a long back with the high spring on its shoulder.
        let ridge = a.kit.isle(Isle(Vec3(84, 7, -97), radius: Vec2(29, 34), wobble: 0.10, depth: 26, bump: 0.5, cell: 1.25, pins: [Vec2(91, -62.5), Vec2(57.5, -127), Vec2(58.5, -96.4)], features: [
            .hill(springhead, radius: 26, height: 5.6), .hill(Vec2(100, -118), radius: 12, height: 2.6), .flat(springhead, radius: 7, y: springY, blend: 6), .track(orchardCut.part(Vec2(76, -94), Vec2(57, -96))), .track(mereRoad.part(Vec2(91, -60), Vec2(66.5, -121.4))),
            .bowl(springhead + Vec2(4.4, 0), radius: 4.2, depth: 0.9), .channel([springhead + Vec2(5, 0), Vec2(113, -96)], width: 2.6, depth: 0.7)]))
        a.kit.pool(Vec3(springhead.x + 4.4, springY - 0.32, springhead.y), radius: 3)
        // The west: Millbeck in the north, the Old Wood in the south.
        let west = a.kit.isle(Isle(Vec3(-89, 2.6, -80), radius: Vec2(28, 52), wobble: 0.10, depth: 24, bump: 0.7, cell: 1.35, pins: [Vec2(-61, -84), Vec2(-61, -129.5), Vec2(-64.5, -28.5), Vec2(-63, -44)], features: [
            .hill(Vec2(-109, -104), radius: 13, height: 6), .hill(Vec2(-111, -76), radius: 14, height: 4), .hill(Vec2(-72, -62), radius: 13, height: 3), .hill(Vec2(-106, -44), radius: 11, height: 3.2), .bowl(deep, radius: 8, depth: 1.1), .flat(Vec2(-68, -37.5), radius: 7.5, y: 1.5, blend: 7),
            .track(woodRoad.part(Vec2(-75.6, -108), Vec2(-85.6, -82)).lowered(0.5)), .river(beck, width: 5, depth: 0.6), .track(woodRoad.part(Vec2(-71, -118.4), Vec2(-76, -107.6))), .track(woodRoad.part(Vec2(-85.4, -83), Vec2(-66, -29.6))), .track(villagePath.part(Vec2(-90, -46), Vec2(-58, -44.4)))]))
        a.kit.river(beck, width: 5)
        return Land(east: east, ridge: ridge, west: west)
    }

    static func ways(_ a: inout RegionAuthor) {
        let laid = a.kit.rides.roads
        for (r, from, to) in [(mereRoad, Vec2(44, -18), Vec2(56, -24)), (mereRoad, Vec2(79, -41), Vec2(90, -52)), (mereRoad, Vec2(91, -60), Vec2(66.5, -121.4)), (homeRoad, Vec2(44, 4), Vec2(88, -48)), (woodRoad, Vec2(-71, -118.4), Vec2(-76, -107.6)), (woodRoad, Vec2(-85.4, -83), Vec2(-74, -34.2)),
                              (villagePath, Vec2(-90, -46), Vec2(-61, -44.4)), (orchardCut, Vec2(76, -94), Vec2(57, -96))] { a.kit.open(r.part(from, to)) }
        for (r, from, to) in [(mereRoad, Vec2(14, -17.6), Vec2(49.5, -19.6)), (mereRoad, Vec2(87, -46.5), Vec2(90, -66)), (mereRoad, Vec2(70, -118.4), Vec2(3, -130.4)), (homeRoad, Vec2(8, 0.6), Vec2(49.6, 4.2)), (woodRoad, Vec2(-3, -130.6), Vec2(-70.6, -119)), (woodRoad, Vec2(-80.4, -38.2), Vec2(-8.6, 0.6)),
                              (villagePath, Vec2(-68, -43.8), Vec2(-49.6, -43)), (orchardCut, Vec2(62, -96.4), Vec2(40, -94.4))] {
            let c = r.part(from, to); a.kit.causeway(c); a.kit.roadside(c, c.width < 5.2 ? [.fern, .flowerB, .fern] : [.bush, .fern, .rockSmall, .fern], every: 3, tint: Vec3(0.80, 0.82, 0.76))
        }
        for (r, from, to) in [(mereRoad, Vec2(53.5, -22), Vec2(81.5, -42.6)), (woodRoad, Vec2(-75.8, -108.6), Vec2(-86, -81.8))] { a.kit.causeway(r.part(from, to), style: .boards) }
        a.kit.bridge(from: a.kit.on(-62.2, -84, lift: 0.04), to: a.kit.on(-56.6, -83.2, lift: 0.04), width: 2.2, sag: -0.4)
        a.kit.rides.roads = laid + roads                                        // built in stretches, ridden as whole roads
    }
}

extension RideRoad {
    /// The stretch between the points of the road nearest to `a` and `b`; its bends level out towards both ends, where it meets other ground.
    func part(_ a: Vec2, _ b: Vec2) -> RideRoad {
        func at(_ p: Vec2) -> Int { line.indices.min { simd_distance(line[$0].xz, p) < simd_distance(line[$1].xz, p) } ?? 0 }
        let i = min(at(a), at(b)), j = max(at(a), at(b)); var r = RideRoad(line: Array(line[i...j]), width: width, surface: surface)
        r.bank = (0...(j - i)).map { (i + $0 < bank.count ? bank[i + $0] : 0) * smoothstep01((Float(min($0, j - i - $0)) - 1) / 4) }; return r
    }
    /// The same way, deeper: the bed of the ground under a boardwalk.
    func lowered(_ y: Float) -> RideRoad { var r = self; r.line = line.map { $0 - Vec3(0, y, 0) }; r.bank = []; return r }
}

// MARK: - What stands and happens in the woods

extension MeadowWood {
    /// Moss, bark and lichen: takes the shine out of leaves without making them grey.
    static func calm(_ p: Vec3, _ r: inout SeededRandom) -> Vec3 { lerp(Vec3(0.74, 0.70, 0.68), Vec3(1.0, 0.82, 0.64), 0.5 + 0.5 * Noise.value(p * 0.09)) * r.range(0.92, 1.06) }

    static func things(_ a: inout RegionAuthor) {
        lamps(&a); canopyWalk(&a); crossing(&a); lowHollow(&a); oldWood(&a); millbeck(&a); riding(&a)
    }
    private static let lampLight = Vec3(1.5, 0.86, 0.36)
    /// Way lamps on alternating sides of every road, close enough that the next one always shows.
    private static func lamps(_ a: inout RegionAuthor) {
        for r in [mereRoad, homeRoad, woodRoad, villagePath] {
            let gap: Float = 27, n = max(Int((r.length / gap).rounded()), 1)
            for k in 0...n where k > 0 || r.width < 5.2 {
                let i = min(max(k * (r.line.count - 1) / n, 1), r.line.count - 2), side: Float = k % 2 == 0 ? 1 : -1, right = r.right(at: i).flat.unit
                for reach in [Float(1.25), 0.95] {
                    let q = r.line[i] + right * side * (r.width * 0.5 + reach)
                    guard let g = a.kit.ground.sample(q.xz, below: r.line[i].y + 1), abs(g.y - r.line[i].y) < 0.8, a.kit.trailDistance(q.xz) > 0.3, !a.kit.keepOut.covers(q.xz) else { continue }
                    a.kit.prop(.branchLamp, at: q.xz, yaw: yawOf(right * -side) , below: r.line[i].y + 1); a.kit.keepOut.append(Vec3(q.x, q.z, 0.8))
                    a.kit.light(Vec3(q.x, g.y + 2.1, q.z), radius: 7, color: lampLight); break
                }
            }
        }
    }
    /// Round decks on old trees over the south ring of the village, reached from the lookout by a plank bridge.
    private static let decks = [Vec3(-26.8, 5.5, -58.6), Vec3(-10.4, 5.1, -57.2)]
    private static func canopyWalk(_ a: inout RegionAuthor) {
        let wood = a.kit.theme.wood
        for (n, d) in decks.enumerated() {
            a.kit.prop(.treeElder, at: d.xz, yaw: Float(n) * 1.9 + 0.4, scale: 0.9, below: 2.5, tint: Vec3(0.86, 0.78, 0.68))
            var b = MeshBuilder(), c = MeshBuilder()
            for i in 0..<26 {                                                     // planks like the petals of a daisy
                let t = simd_float4x4.translation(d) * .rotY(Float(i) / 26 * 2 * .pi)
                b.box(Vec3(0.60, 0.10, 1.95), bevel: 0.02, .init(wood * (0.82 + 0.3 * Noise.hash(Int32(i), Int32(n), 7)), .wood), t * .translation(Vec3(0, -0.05, -1.75)))
                if i % 4 == 0 { b.limb([t.point(Vec3(0, -2.2, -0.7)), t.point(Vec3(0, -1.0, -1.5)), t.point(Vec3(0, -0.12, -2.35))], [0.10, 0.08, 0.07], steps: 4, segments: 6, .init(wood * 0.7, .bark)) }
            }
            b.ring(2.62, 0.06, segments: 40, sides: 6, .init(wood * 0.7, .bark), .translation(d - Vec3(0, 0.14, 0)))
            c.lathe([Vec2(0, -0.14), Vec2(2.72, -0.14), Vec2(2.72, 0), Vec2(0, 0)], segments: 26, .init(.zero), .translation(d))
            a.kit.addVisual(b.mesh); a.kit.addCollider(c.mesh)
            a.kit.prop(.branchLamp, at: d.xz + Vec2(0.6, 2.2), yaw: 0.4 + Float(n), scale: 0.72, below: d.y + 1); a.kit.light(d + Vec3(0.6, 1.8, 2.0), radius: 7, color: lampLight)
        }
        func rim(_ k: Int, _ to: Vec3) -> Vec3 { decks[k] + (to - decks[k]).flat.unit * 2.5 + Vec3(0, 0.02, 0) }
        let look = Vec3(-37, 5.4, -48.6), stairs = Vec3(-4.6, 0, -61.6)
        a.kit.bridge(from: look + (decks[0] - look).flat.unit * 1.6, to: rim(0, look), width: 1.5, sag: 0.35)
        a.kit.bridge(from: rim(0, decks[1]), to: rim(1, decks[0]), width: 1.5, sag: 0.55)
        a.glimmers([lerp(look, decks[0], 0.3).xz, lerp(look, decks[0], 0.7).xz], count: 3, below: 7)
        a.glimmers([lerp(decks[0], decks[1], 0.2).xz, lerp(decks[0], decks[1], 0.8).xz], count: 6, below: 7)
        a.pickup(.bigGlimmer, on: decks[1].xz + (stairs - decks[1]).flat.unit.xz * 1.9, below: 7)
    }
    static let crossingLamp = Vec2(3.8, -124.6)
    /// Four roads meet here: a stone round with a standing lamp, and somebody's parcels waiting for the post.
    private static func crossing(_ a: inout RegionAuthor) {
        let lamp = crossingLamp
        a.kit.prop(.fountainLamp, at: lamp, yaw: 0.6, scale: 0.62); a.kit.light(a.kit.on(lamp, lift: 2.6), radius: 11, color: lampLight * 1.2); a.kit.keepOut.append(Vec3(lamp.x, lamp.y, 2.2))
        a.kit.paving((0...20).map { let t = Float($0) / 20 * 2 * .pi; return lamp + Vec2(cos(t), sin(t)) * 2.5 }, spacing: 0.75, width: 1)
        a.kit.prop(.signpost, at: Vec2(-2.6, -126.6), yaw: 0.4); a.kit.prop(.cargo, at: Vec2(6.6, -126.2), yaw: 1.9, scale: 0.8)
    }
    /// The shears lie beside the pool, behind the old wall at the bottom of the hollow.
    private static func lowHollow(_ a: inout RegionAuthor) {
        a.enemy(.gloamb, at: Vec2(80, -19), leash: 5, below: -3); a.enemy(.gloamb, at: Vec2(88, -13), leash: 5, below: -3)
        for (x, z, s) in [(Float(74.6), Float(-19.6), Float(1.3)), (89.6, -20.4, 1.6), (84, -5.6, 1.2), (91.6, -14.2, 1.0)] {
            a.kit.prop(.mushroomGlowTall, at: Vec2(x, z), yaw: x, scale: s, below: -3); a.kit.light(a.kit.on(x, z, lift: 1.4, below: -3), radius: 6, color: Vec3(0.30, 0.75, 0.62))
        }
        a.glimmers([Vec2(63, -9.4), Vec2(74, -12.6)], count: 4)
        a.glimmers([Vec2(74, -25), Vec2(82, -27.6), Vec2(90, -25.2)], count: 4, below: -1); a.pickup(.bigGlimmer, on: Vec2(97.4, -14), below: 3)
        a.glimmers(ring: Vec2(110, 6), radius: 2.2, count: 5); a.pickup(.petal, on: Vec2(110, 6))
        a.enemy(.wispmoth, at: Vec2(98, -34), leash: 9); a.enemy(.gloamb, at: Vec2(70, 2), leash: 6)
    }
    /// Roots across the road, a hollow log to look into, and the darkest corner, where small things glow.
    private static func oldWood(_ a: inout RegionAuthor) {
        var b = MeshBuilder()
        let bark = a.kit.theme.wood * 0.62
        for (x, z) in [(Float(-91), Float(-73)), (-94.6, -61.5), (-92.4, -50.4), (-81, -38.6)] {
            guard let i = woodRoad.line.indices.min(by: { simd_distance(woodRoad.line[$0].xz, Vec2(x, z)) < simd_distance(woodRoad.line[$1].xz, Vec2(x, z)) }) else { continue }
            let c = woodRoad.line[i], r = woodRoad.right(at: i), f = Vec3(-r.z, 0, r.x).unit
            func low(_ k: Float, _ skew: Float, _ up: Float) -> Vec3 { let q = c + r * k + f * skew; return Vec3(q.x, a.kit.on(q.xz, below: c.y + 1.5).y + up, q.z) }
            b.limb([low(-5.4, 1.6, 0.25), low(-3, 0.5, 0.02), low(-1, 0.2, -0.02), low(1.2, -0.3, 0), low(3.2, -0.2, 0.05), low(5.6, -1.4, 0.3)], [0.34, 0.20, 0.17, 0.18, 0.21, 0.36], steps: 14, segments: 7, .init(bark, .bark))
            b.limb([low(0.4, -0.2, 0), low(2.0, 1.0, -0.02), low(4.6, 2.2, 0.1)], [0.15, 0.13, 0.22], steps: 8, segments: 6, .init(bark * 0.9, .bark))
        }
        a.kit.addSolid(b.mesh)
        // The hollow log.
        let from = Vec3(-110.6, 0, -61.5), to = Vec3(-104.2, 0, -66.4), yaw = yawOf(to - from), foot = a.kit.on(((from + to) * 0.5).xz), t = simd_float4x4.trs(foot + Vec3(0, 1.15, 0), yaw: yaw) * .rotX(.pi / 2)
        var log = MeshBuilder()
        let k = log.mark
        log.lathe([Vec2(1.34, -4), Vec2(1.42, 0), Vec2(1.30, 4), Vec2(1.12, 4), Vec2(1.20, 0), Vec2(1.14, -4), Vec2(1.34, -4)], segments: 26, .init(bark, .bark))
        log.warp(from: k) { p in let a = atan2(p.z, p.x), n = 1 + 0.05 * cos(a * 7 + p.y * 0.4) + 0.05 * Noise.value(p * 1.1); return Vec3(p.x * n, p.y + 0.35 * sin(a * 3) * (abs(p.y) > 3.9 ? 1 : 0), p.z * n) }
        var laid = MeshData(); laid.append(log.mesh, t); a.kit.addSolid(laid); a.kit.keepOut.append(Vec3(foot.x, foot.z, 4.4))
        a.kit.light(foot + Vec3(0, 1.3, 0), radius: 5, color: Vec3(0.9, 0.6, 0.25))
        a.pickup(.bigGlimmer, at: foot + Vec3(0, 1.3, 0)); a.pickup(.petal, on: deep)
        a.glimmers(ring: deep, radius: 4.4, count: 7)
        for (dx, dz, s) in [(Float(-4.6), Float(1.6), Float(1.5)), (3.8, -3.6, 1.1), (-1.4, 5.0, 1.2), (4.6, 2.6, 1.7), (-3.2, -4.4, 1.0)] {
            let p = deep + Vec2(dx, dz); a.kit.prop(.mushroomGlowTall, at: p, yaw: dx, scale: s); a.kit.light(a.kit.on(p, lift: 1.4 * s), radius: 6, color: Vec3(0.30, 0.75, 0.62))
        }
        a.enemy(.gloamb, at: Vec2(-104, -49), leash: 7); a.enemy(.gloamb, at: Vec2(-74, -50), leash: 7); a.enemy(.wispmoth, at: Vec2(-101, -72), leash: 9)
    }
    /// The flume that turned the first mill still strides across the valley.
    private static func millbeck(_ a: inout RegionAuthor) {
        a.kit.gutter(flume, trestle: 5.2, bare: [Vec3(-86, 9.3, -88), Vec3(-81, 9.1, -87), Vec3(-60, 8.7, -86.2)])
        if let lip = flume.last { a.kit.waterfall(lip + Vec3(0, 0.15, 0), direction: Vec3(1, 0, 0.1).unit, width: 0.8, drop: 3.2) }
        a.kit.waterfall(Vec3(-61.4, 1.8, -101), direction: Vec3(1, 0, -0.15).unit, width: 3.8, drop: 20)
        a.kit.waterfall(Vec3(springhead.x + 18, springY - 0.5, springhead.y), direction: Vec3(1, 0, 0), width: 2, drop: 24)
        a.enemy(.gloamb, at: Vec2(-94, -112), leash: 7); a.enemy(.gloamb, at: Vec2(66, -104), leash: 7); a.enemy(.wispmoth, at: Vec2(88, -116), leash: 9)
        a.glimmers([Vec2(-100, -104), Vec2(-90, -99.6)], count: 4); a.pickup(.bigGlimmer, on: Vec2(-108, -104)); a.pickup(.petal, on: Vec2(30, -29.6), below: 7); a.pickup(.bigGlimmer, on: Vec2(100, -118))
        a.glimmers(springWalk, count: 5)
    }
    /// Ramps, hoops, a boost and the round of the post.
    private static func riding(_ a: inout RegionAuthor) {
        func along(_ r: RideRoad, near p: Vec2) -> (at: Vec3, right: Vec3, yaw: Float) {
            let i = r.line.indices.min { simd_distance(r.line[$0].xz, p) < simd_distance(r.line[$1].xz, p) } ?? 0, j = min(i + 1, r.line.count - 1)
            return (r.line[i], r.right(at: i).flat.unit, yawOf((r.line[j] - r.line[max(i - 1, 0)]).flat))
        }
        for (n, (r, p, side)) in [(homeRoad, Vec2(104, -3), Float(1)), (mereRoad, Vec2(76, -92), 1), (woodRoad, Vec2(-89.6, -75), 1), (homeRoad, Vec2(72, 10), -1), (mereRoad, Vec2(66, -122), -1)].enumerated() {
            let s = along(r, near: p), foot = a.kit.on((s.at + s.right * side * (r.width * 0.5 + 2.4)).xz, below: s.at.y + 2), f = yawForward(s.yaw)
            a.kit.ramp(at: foot, yaw: s.yaw, length: 5, height: 1.3, width: 3.4)
            a.kit.stuntRing(950 + n, at: foot + f * 9.6 + Vec3(0, 3.1, 0), yaw: s.yaw, radius: 1.9)
            for k in 1...4 { let q = foot + f * (4.5 + Float(k) * 3); a.kit.noTrees.append(Vec3(q.x, q.z, 2.6)); a.kit.noProps.append(Vec3(q.x, q.z, 1.8)) }
        }
        for (r, p) in [(mereRoad, Vec2(34, -132.4)), (woodRoad, Vec2(-52, -20)), (homeRoad, Vec2(26, 2.4))] { let s = along(r, near: p); a.kit.boostStrip(at: a.kit.on(s.at.xz, below: s.at.y + 1), yaw: s.yaw) }
        let round = mereRoad.points(every: 36) + woodRoad.points(every: 36)
        a.kit.trial(980, "The Post Round", gates: round.enumerated().compactMap { $0.offset > 0 && simd_distance(round[$0.offset - 1], $0.element) < 14 ? nil : $0.element + Vec3(0, 0.02, 0) }, par: 47)
        for r in [mereRoad, homeRoad, woodRoad, villagePath, orchardCut] {                             // short lines of lights with breathing room between
            for (k, p) in r.points(every: 5.5).enumerated().dropFirst(2).dropLast(2) where k % 9 < 4 { a.pickup(.glimmer, on: p.xz, below: p.y + 2) }
        }
    }

    // MARK: Planting

    static func planting(_ a: inout RegionAuthor, _ g: Land) {
        for r in roads { for p in r.points(every: 5) { a.kit.noTrees.append(Vec3(p.x, p.z, r.width * 0.5 + 0.6)) } }
        let clear = [Vec3(98.6, -90.6, 4), Vec3(102, -93, 4)]; for c in clear { a.kit.noTrees.append(c) }
        a.kit.scatter([.treeElder], count: 15, on: g.west, spacing: 6, trailGap: 3.6, edgeGap: 4, cluster: 0, apart: 11, scale: 0.8...1.15, tint: calm, where: { $0.z > -90 })
        a.kit.scatter([.treeElder], count: 6, on: g.east, spacing: 6, trailGap: 3.6, edgeGap: 3, cluster: 0, apart: 15, scale: 0.75...0.95, tint: calm, where: { $0.y > -1 })
        a.kit.scatter([.treeRound, .treeTall, .treeTall], count: 68, on: g.west, spacing: 4, trailGap: 0.8, edgeGap: 1.4, maxSlope: 36, cluster: 0.25, apart: 3.4, scale: 0.8...1.35, tint: calm)
        a.kit.scatter([.treeRound, .treeRound, .treeTall], count: 50, on: g.east, spacing: 4, trailGap: 0.8, edgeGap: 1.4, cluster: 0.25, apart: 3.6, scale: 0.8...1.3, tint: calm, where: { $0.y > -0.9 })
        a.kit.scatter([.treeBlossom, .treeBlossom, .treeRound], count: 44, on: g.ridge, spacing: 4, trailGap: 0.9, edgeGap: 1.6, cluster: 0.1, apart: 4.2, scale: 0.9...1.35, tint: { p, r in calm(p, &r) * Vec3(0.96, 1.16, 0.98) })
        a.kit.scatter([.reed], count: 90, on: g.east, spacing: 0.5, trailGap: 0.2, cluster: 0.3, where: { let d = Curve.nearest($0.xz, mere).distance; return d > 5.4 && d < 8.6 && $0.y < -0.5 })
        a.kit.scatter([.reed], count: 40, on: g.west, spacing: 0.5, trailGap: 0.4, cluster: 0.2, where: { let d = Curve.nearest($0.xz, beck).distance; return d > 2.2 && d < 3.4 })
        for (isle, n) in [(g.east, 1.0), (g.ridge, 0.7), (g.west, 1.2)] as [(Isle, Float)] {
            a.kit.scatter([.fern, .fern, .bush, .tallGrassClump], count: Int(190 * n), on: isle, spacing: 1.1, trailGap: 0.3, edgeGap: 0.6, maxSlope: 40, cluster: 0.4, scale: 0.9...1.6, tint: calm)
            a.kit.scatter([.flowerB, .flowerA], count: Int(130 * n), on: isle, spacing: 0.5, trailGap: 0.2, edgeGap: 0.6, cluster: 0.8, tint: { _, r in Vec3(0.86, 0.84, 0.86) * r.range(0.9, 1.05) })
            a.kit.scatter([.rockSmall], count: Int(46 * n), on: isle, spacing: 0.9, trailGap: 0.1, edgeGap: 0.4, maxSlope: 60, cluster: 0.2, scale: 0.6...1.7, tint: calm)
            a.kit.scatter([.rockLarge], count: Int(7 * n), on: isle, spacing: 3, trailGap: 1.6, edgeGap: 1.6, cluster: 0.1, scale: 0.5...0.95, tint: calm)
            a.kit.grass(on: isle, count: Int(11500 * n))
        }
    }

    // MARK: For the guide

    /// The roads of the wood, both ways, and the foot paths to what lies beside them.
    static func detours(_ k: TerrainKit, _ l: inout LevelData) {
        func both(_ p: [Vec3]) { l.detours.append(p); l.detours.append(p.reversed()) }
        var nodes: [Vec3] = []
        for r in roads { let p = r.points(every: 8); both(p); nodes += p }
        func snap(_ p: Vec3) -> Vec3 { nodes.min { simd_distance($0, p) < simd_distance($1, p) }.flatMap { simd_distance($0, p) < 6 ? $0 : nil } ?? p }
        func foot(_ line: [Vec2], below y: Float = .infinity) { var p = line.map { k.on($0, below: y) }; p[0] = snap(p[0]); p[p.count - 1] = snap(p[p.count - 1]); both(p) }
        for r in [homeRoad, villagePath, orchardCut] { for e in [r.line[0], r.line[r.line.count - 1]] {                // where one road leaves another
            guard let q = nodes.filter({ simd_distance($0, e) > 0.5 && !r.line.contains($0) }).min(by: { simd_distance($0, e) < simd_distance($1, e) }), simd_distance(q, e) < 9 else { continue }
            both([e, q])
        } }
        foot([Vec2(-2, -21), Vec2(5, -18.4), Vec2(15, -17.6)]); foot([Vec2(51, -20.5), Vec2(55, -12), Vec2(57.5, -3), Vec2(60, 5.6)])
        foot([Vec2(55, -12), Vec2(64, -9.4), Vec2(71, -11.5), Vec2(77, -13)]); foot([Vec2(75, -104)] + springWalk + [Vec2(97.4, -92)])
        foot([Vec2(-46, -41.6), Vec2(-41.5, -36.5), Vec2(-34, -34), Vec2(-28.6, -36.6), Vec2(-24.6, -38)]); foot([Vec2(-24.6, -38), Vec2(-22.6, -32.6), Vec2(-17, -29.6), Vec2(-10.8, -30.6)]); foot([Vec2(-83, -86), Vec2(-74, -84.6), Vec2(-63, -84), Vec2(-56, -83.2), Vec2(-49, -78.6)])
        foot([Vec2(13, -49.5), Vec2(16, -43.6), Vec2(21.5, -42.6), Vec2(26.6, -44.4), Vec2(28.5, -37), Vec2(30, -32)])
        foot([Vec2(-93.6, -59), Vec2(-99, -58), deep])
    }
}
