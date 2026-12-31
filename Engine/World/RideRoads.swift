import Foundation
import simd

/// The four rides, one per world. Index = region.
enum RideKind: Int, CaseIterable, Codable {
    case bike, hoverboard, skiff, sled
    var title: String { ["Wooden Bike", "Hoverboard", "Wind Skiff", "Frost Sled"][rawValue] }
    /// As it is said in a sentence.
    var name: String { ["bike", "hoverboard", "skiff", "sled"][rawValue] }
}

/// What a road is made of. Decides sound, dust and grip; the picture comes from the builder.
enum RideSurface { case earth, grass, boards, stone, metal, water, ice, snow, rail, air }

/// A road made for riding. `line` is the centre, a point every 2 m or so; `bank` leans it (radians, positive = left side high).
struct RideRoad {
    var line: [Vec3]; var width: Float; var bank: [Float] = []; var surface: RideSurface = .earth
    var length: Float { zip(line, line.dropFirst()).reduce(0) { $0 + simd_distance($1.0, $1.1) } }
}
/// A gap in the road that the ride flies over, brink to brink. There must be another way for feet.
struct RideLeap { var from: Vec3; var to: Vec3; var kind: RideKind }
/// A tube around a line: wind lanes, water, ice, snow.
struct RideArea { var line: [Vec3]; var radius: Float; var level: Float? = nil; var speed: Float = 0 }
/// A line the hoverboard locks onto from above: tram rails, cables, handrails.
struct RideRail { var line: [Vec3]; var shown = true }
/// Lies flat on a road; whatever rolls over it is thrown forward.
struct BoostStrip { var position: Vec3; var yaw: Float; var width: Float = 3.4 }
/// Something to try, never something that is needed. The reward is paid once.
struct StuntGoal {
    enum Kind { case ring(yaw: Float, radius: Float), land(radius: Float) }      // fly through a hoop, or come down on a spot after a jump
    var id: Int; var kind: Kind; var position: Vec3; var reward = 10
}
/// Gates in order against the clock. The first gate starts it. Best times are kept in `Progress.trials`.
struct RideTrial {
    var id: Int; var name: String; var gates: [Vec3]; var par: Float; var reward = 25; var width: Float = 6
}
/// Where a ride stands. With `gift` this is the place where Daka gets it.
struct RideStand { var kind: RideKind; var position: Vec3; var yaw: Float; var gift = false }
/// No riding in here: indoors, arenas, squares full of people, ladders of platforms. With a guardian, only until it is freed.
struct NoRide { var center: Vec3; var radius: Float; var height: Float = 6; var until: Guardian? = nil }

/// Everything a world offers to somebody on wheels, light, sail or runners. Level authors append to it through `RideKit` or by hand.
struct RideMap {
    var roads: [RideRoad] = [], leaps: [RideLeap] = [], rails: [RideRail] = [], strips: [BoostStrip] = []
    var water: [RideArea] = [], ice: [RideArea] = [], snow: [RideArea] = [], wind: [RideArea] = []
    var goals: [StuntGoal] = [], trials: [RideTrial] = [], stands: [RideStand] = [], quiet: [NoRide] = []

    static func += (a: inout RideMap, b: RideMap) {
        a.roads += b.roads; a.leaps += b.leaps; a.rails += b.rails; a.strips += b.strips; a.water += b.water; a.ice += b.ice; a.snow += b.snow; a.wind += b.wind
        a.goals += b.goals; a.trials += b.trials; a.stands += b.stands; a.quiet += b.quiet
    }
    func moved(by d: Vec3) -> RideMap {
        var m = self
        for i in m.roads.indices { m.roads[i].line = m.roads[i].line.map { $0 + d } }
        for i in m.leaps.indices { m.leaps[i].from += d; m.leaps[i].to += d }
        for i in m.rails.indices { m.rails[i].line = m.rails[i].line.map { $0 + d } }
        func shift(_ a: [RideArea]) -> [RideArea] { a.map { RideArea(line: $0.line.map { $0 + d }, radius: $0.radius, level: $0.level.map { $0 + d.y }, speed: $0.speed) } }
        m.water = shift(m.water); m.ice = shift(m.ice); m.snow = shift(m.snow); m.wind = shift(m.wind)
        for i in m.strips.indices { m.strips[i].position += d }
        for i in m.goals.indices { m.goals[i].position += d }
        for i in m.trials.indices { m.trials[i].gates = m.trials[i].gates.map { $0 + d } }
        for i in m.stands.indices { m.stands[i].position += d }
        for i in m.quiet.indices { m.quiet[i].center += d }
        return m
    }
}

/// Fast answers about a `RideMap`: only what lies in the asked 16 m square is looked at.
final class RideIndex {
    struct Near { var point: Vec3; var direction: Vec3; var distance: Float; var along: Float }
    let map: RideMap
    private var bins: [SIMD2<Int32>: Cell] = [:]
    private struct Cell { var road: [SIMD2<Int32>] = [], rail: [SIMD2<Int32>] = [], water: [SIMD2<Int32>] = [], ice: [SIMD2<Int32>] = [], snow: [SIMD2<Int32>] = [], wind: [SIMD2<Int32>] = [], quiet: [Int32] = [], strip: [Int32] = [] }
    private static let cell: Float = 16
    private static func bin(_ p: Vec3) -> SIMD2<Int32> { SIMD2(Int32(floor(p.x / cell)), Int32(floor(p.z / cell))) }

    init(_ map: RideMap) {
        self.map = map
        func spread(_ a: Vec3, _ b: Vec3, _ r: Float, _ put: (inout Cell) -> Void) {
            let lo = Self.bin(simd_min(a, b) - r), hi = Self.bin(simd_max(a, b) + r)
            for z in lo.y...hi.y { for x in lo.x...hi.x { put(&bins[SIMD2(x, z), default: Cell()]) } }
        }
        func lay(_ lines: [([Vec3], Float)], _ key: WritableKeyPath<Cell, [SIMD2<Int32>]>) {
            for (i, l) in lines.enumerated() { for k in 0..<max(l.0.count - 1, 0) { spread(l.0[k], l.0[k + 1], l.1) { $0[keyPath: key].append(SIMD2(Int32(i), Int32(k))) } } }
        }
        lay(map.roads.map { ($0.line, $0.width * 0.5 + 2) }, \.road); lay(map.rails.map { ($0.line, 3) }, \.rail)
        lay(map.water.map { ($0.line, $0.radius) }, \.water); lay(map.ice.map { ($0.line, $0.radius) }, \.ice)
        lay(map.snow.map { ($0.line, $0.radius) }, \.snow); lay(map.wind.map { ($0.line, $0.radius) }, \.wind)
        for (i, q) in map.quiet.enumerated() { spread(q.center, q.center, q.radius) { $0.quiet.append(Int32(i)) } }
        for (i, s) in map.strips.enumerated() { spread(s.position, s.position, 4) { $0.strip.append(Int32(i)) } }
    }
    static func onSegment(_ p: Vec3, _ a: Vec3, _ b: Vec3) -> (q: Vec3, t: Float) {
        let d = b - a, t = clamp(simd_dot(p - a, d) / max(simd_length_squared(d), 1e-6), 0, 1); return (a + d * t, t)
    }
    private func inside(_ p: Vec3, _ key: KeyPath<Cell, [SIMD2<Int32>]>, _ areas: [RideArea], up: Float) -> (area: RideArea, direction: Vec3)? {
        guard let c = bins[Self.bin(p)] else { return nil }
        for e in c[keyPath: key] {
            let area = areas[Int(e.x)], a = area.line[Int(e.y)], b = area.line[Int(e.y) + 1], q = Self.onSegment(p, a, b).q
            if (p - q).flat.length < area.radius, abs(p.y - q.y) < up { return (area, (b - a).unit) }
        }
        return nil
    }
    /// The road under or beside `p`, no more than `reach` metres outside its edge.
    func road(at p: Vec3, reach: Float = 0.4) -> (road: Int, near: Near)? {
        guard let c = bins[Self.bin(p)] else { return nil }
        var best: (Int, Near)?
        for e in c.road {
            let r = map.roads[Int(e.x)], a = r.line[Int(e.y)], b = r.line[Int(e.y) + 1], (q, t) = Self.onSegment(p, a, b), d = (p - q).flat.length
            if d < r.width * 0.5 + reach, abs(p.y - q.y) < 3, d < best?.1.distance ?? .infinity { best = (Int(e.x), Near(point: q, direction: (b - a).unit, distance: d, along: Float(e.y) + t)) }
        }
        return best
    }
    func rail(near p: Vec3, within r: Float) -> (rail: Int, near: Near)? {
        guard let c = bins[Self.bin(p)] else { return nil }
        var best: (Int, Near)?
        for e in c.rail {
            let l = map.rails[Int(e.x)].line, a = l[Int(e.y)], b = l[Int(e.y) + 1], (q, t) = Self.onSegment(p, a, b), d = simd_distance(p, q)
            if d < r, d < best?.1.distance ?? .infinity { best = (Int(e.x), Near(point: q, direction: (b - a).unit, distance: d, along: Float(e.y) + t)) }
        }
        return best
    }
    /// Height of water that carries the hoverboard here.
    func water(at p: Vec3) -> Float? { inside(p, \.water, map.water, up: 4).map { $0.area.level ?? p.y } }
    func isIce(_ p: Vec3) -> Bool { inside(p, \.ice, map.ice, up: 2) != nil }
    func isSnow(_ p: Vec3) -> Bool { inside(p, \.snow, map.snow, up: 2) != nil }
    /// Push of a wind lane, metres per second along it.
    func wind(at p: Vec3) -> Vec3? { bins[Self.bin(p)].flatMap { c in c.wind.isEmpty ? nil : inside(p, \.wind, map.wind, up: 9).map { $0.direction * $0.area.speed } } }
    func strip(at p: Vec3) -> BoostStrip? {
        guard let c = bins[Self.bin(p)] else { return nil }
        for i in c.strip {
            let s = map.strips[Int(i)], d = p - s.position
            if abs(simd_dot(d, yawForward(s.yaw))) < 1.6, abs(simd_dot(d, yawRight(s.yaw))) < s.width * 0.5, abs(d.y) < 1.2 { return s }
        }
        return nil
    }
    /// The zone that forbids riding here, if any. `freed` are the guardians already beaten.
    func quiet(at p: Vec3, freed: Set<Guardian>) -> NoRide? {
        guard let c = bins[Self.bin(p)] else { return nil }
        for i in c.quiet {
            let q = map.quiet[Int(i)]
            if let g = q.until, freed.contains(g) { continue }
            if (p - q.center).flat.length < q.radius, p.y - q.center.y > -2.5, p.y - q.center.y < q.height { return q }
        }
        return nil
    }
}
