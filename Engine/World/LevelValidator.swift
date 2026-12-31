import Foundation
import simd

/// Checks a finished level against the physics limits in `Tuning`. Used by tests and the headless harness; returns one line per problem.
enum LevelValidator {
    static func problems(in l: LevelData, regions: ClosedRange<Int> = 0...3) -> [String] {
        var out: [String] = []
        func bad(_ s: String) { out.append(s) }
        func f(_ v: Vec3) -> String { String(format: "(%.1f, %.1f, %.1f)", v.x, v.y, v.z) }
        let box = l.collision.bounds
        var ground = GroundIndex(min: box.min.xz - 1, max: box.max.xz + 1); ground.insert(l.collision)
        let world = CollisionWorld(staticMesh: l.collision)
        for o in l.objects {
            switch o.kind {
            case .springcap, .gate, .crackedRock: break
            default: world.setDynamic(id: o.id, mesh: ObjectCollider.object(o.kind, scale: o.scale), transform: .trs(o.position, yaw: o.yaw))
            }
        }
        /// Vertical distance from `p` down to the surface it should rest on.
        func lift(_ p: Vec3) -> Float? { ground.sample(p.xz, below: p.y + 0.3).map { p.y - $0.y } }

        if !l.settled { bad("nobody called settle()") }
        for w in SolidCheck.insideOut(l.collision).wrong { bad("collision inside out from \(f(w.lo)) to \(f(w.hi)): whoever walks in never gets out") }

        // Ids.
        var seen = Set<Int>()
        for id in l.pickups.map(\.id) + l.enemies.map(\.id) + l.platforms.map(\.id) + l.objects.map(\.id) {
            if !seen.insert(id).inserted { bad("id \(id) used twice") }
            if !(0...3).contains(id / 1000) { bad("id \(id) outside every region range") }
        }

        // Things on the ground.
        for o in l.objects where regions.contains(o.id / 1000) {
            var h = lift(o.position)
            if case .springcap = o.kind { h = lift(o.position + Vec3(0, 0.62, 0)).map { max($0 - 0.62, 0) } }
            if case .windmill = o.kind { h = 0 }
            if h.map({ abs($0) > 0.15 }) ?? true { bad("object \(o.id) \(o.kind) off the ground at \(f(o.position)): \(String(describing: h))") }
        }
        for e in l.enemies where regions.contains(e.id / 1000) && e.kind != .boss {
            if lift(e.position).map({ abs($0) > 3 }) ?? true { bad("enemy \(e.id) has no ground at \(f(e.position))") }
            if world.sphereOverlaps(center: e.position + Vec3(0, 0.95, 0), radius: 0.4) { bad("enemy \(e.id) starts inside something at \(f(e.position))") }
        }
        for c in l.checkpoints where regions.contains(c.region) {
            if lift(c.position).map({ abs($0) > 0.1 }) ?? true { bad("checkpoint \(c.index) off the ground at \(f(c.position))") }
            if world.sphereOverlaps(center: c.position + Vec3(0, 0.85, 0), radius: 0.36) { bad("checkpoint \(c.index) blocked") }
        }
        for p in l.pickups where regions.contains(p.id / 1000) {
            if world.sphereOverlaps(center: p.position, radius: 0.3) { bad("pickup \(p.id) stuck in something at \(f(p.position))") }
            if let h = lift(p.position), h < 0.75 { bad("pickup \(p.id) only \(h) above ground at \(f(p.position))") }
        }

        /// Somewhere to put a foot on a moving or crumbling platform (3 m across) at one end of its run.
        func deck(_ p: Vec2, near y: Float, reach: Float) -> Bool { l.platforms.contains { s in [s.a, s.b].contains { simd_distance($0.xz, p) < 1.5 && abs($0.y - y) < reach } } }

        // Ride stands.
        for s in l.rides.stands where regions.contains(s.kind.rawValue) {
            if lift(s.position).map({ abs($0) > 0.15 }) ?? true { bad("stand of the \(s.kind) off the ground at \(f(s.position))") }
            if s.gift, !l.path.contains(where: { simd_distance($0.position.xz, s.position.xz) < RideRules.giftReach - 0.3 && abs($0.position.y - s.position.y) < 1.7 }) { bad("nobody on the route passes the gift of the \(s.kind)") }
        }
        for k in RideKind.allCases where regions.contains(k.rawValue) && l.rides.stands.count(where: { $0.kind == k && $0.gift }) != 1 { bad("the \(k) needs exactly one gift stand") }

        // Ride roads. Limits are in `RideRules`.
        for (n, r) in l.rides.roads.enumerated() where !r.line.isEmpty {
            let z = r.line[r.line.count / 2].z; guard regions.contains(z > Anchor.meadowToGrotto.z ? 0 : z > Anchor.grottoToCliffs.z ? 1 : z > Anchor.cliffsToHearth.z ? 2 : 3) else { continue }
            func fail(_ i: Int, _ s: String) { bad("road \(n) at \(f(r.line[i])): \(s)") }
            if r.width < RideRules.minWidth { fail(0, "only \(r.width) m wide") }
            let mid = r.line.indices.dropFirst(2).dropLast(2)
            if let i = mid.max(by: { abs(r.bend(at: $0)) < abs(r.bend(at: $1)) }), abs(r.bend(at: i)) > 1 / RideRules.minRadius { fail(i, "bends with a radius of \(1 / abs(r.bend(at: i))) m") }
            if let i = mid.max(by: { abs(r.slope(at: $0)) < abs(r.slope(at: $1)) }), abs(r.slope(at: i)) > RideRules.maxSlope { fail(i, "slope of \(r.slope(at: i))") }
            var holes = 0, blocks = 0
            for i in r.line.indices {
                let c = r.line[i], right = r.right(at: i)
                if l.rides.leaps.contains(where: { (RideIndex.onSegment(c, $0.from, $0.to).q - c).flat.length < r.width * 0.5 }) { continue }
                for x in [Float(-0.42), 0, 0.42] {
                    let p = c + right * (x * r.width)
                    if ground.sample(p.xz, below: p.y + 0.5).map({ p.y - $0.y > 0.5 }) ?? true { holes += 1; if holes == 1 { fail(i, "no ground \(x * r.width) m from its middle") } }
                    else if world.sphereOverlaps(center: p + Vec3(0, 1.1, 0), radius: 0.55) { blocks += 1; if blocks == 1 { fail(i, "something stands \(x * r.width) m from its middle") } }
                }
            }
        }
        for g in l.rides.leaps {
            let d = g.to - g.from, most = RideRules.gap(g.kind, rise: d.y)
            if most.map({ d.flat.length > $0 }) ?? true { bad("leap at \(f(g.from)): the \(g.kind) cannot clear \(d.flat.length) m rising \(d.y) m, at most \(most.map { "\($0)" } ?? "0.9 m up")") }
        }

        // Route.
        let platforms = Dictionary(l.platforms.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for (i, n) in l.path.enumerated() {
            func fail(_ s: String) { bad("node \(i) \(n.move) \(f(n.position)): \(s)") }
            switch n.move {
            case .waitFor(let id): if platforms[id].map({ simd_distance($0.a, n.position) > 1.15 }) ?? true { fail("not at the platform's a end") }; continue
            case .ride(let id): if platforms[id].map({ simd_distance($0.b, n.position) > 0.1 }) ?? true { fail("not at the platform's b end") }; continue
            default: break
            }
            if lift(n.position).map({ abs($0) > 0.12 }) ?? true, !deck(n.position.xz, near: n.position.y, reach: 0.12) { fail("no ground at that height") }
            if world.sphereOverlaps(center: n.position + Vec3(0, 0.85, 0), radius: 0.36) { fail("inside something") }
            guard i > 0 else { continue }
            let from = l.path[i - 1].position, d = n.position - from, run = d.flat.length, steps = max(Int(run / 0.2), 1)
            var fromPlatform = false; if case .ride = l.path[i - 1].move { fromPlatform = true }
            switch n.move {
            case .walk:
                if run > 8.05 { fail("\(run) m walk") }
                var y = from.y
                for s in 1...steps {
                    let q = from + d * (Float(s) / Float(steps))
                    guard let g = ground.sample(q.xz, below: y + 0.45) else { fail("hole at \(f(q))"); break }
                    if abs(g.y - y) > 0.24 * max(run / Float(steps) / 0.2, 1) { fail("step of \(g.y - y) at \(f(q))"); break }
                    y = g.y
                    if world.sphereOverlaps(center: Vec3(q.x, y + 0.85, q.z), radius: 0.4) { fail("blocked at \(f(Vec3(q.x, y, q.z)))"); break }
                }
            case .jump, .doubleJump, .dashJump:
                let single: Bool; if case .jump = n.move { single = true } else { single = false }
                if d.y > (single ? Tuning.maxStepUp : Tuning.maxStepUpDouble) + 0.02 { fail("rises \(d.y)") }
                var gap: Float = 0, widest: Float = 0
                for s in 0...steps {
                    let t = Float(s) / Float(steps), q = from + d * t
                    let footing = (fromPlatform && run * t < 1.5) || deck(q.xz, near: q.y, reach: 1) || (ground.sample(q.xz, below: max(from.y, n.position.y) + 0.4).map { $0.y > min(from.y, n.position.y) - 1 } ?? false)
                    gap = footing ? 0 : gap + run / Float(steps); widest = max(widest, gap)
                }
                if widest > (single ? Tuning.maxGap : Tuning.maxGapDouble) { fail("gap of \(widest)") }
            case .spring:
                if !l.objects.contains(where: { if case .springcap = $0.kind { simd_distance($0.position, from) < 3.5 } else { false } }) { fail("no springcap nearby") }
                if d.y > Tuning.springcapHeight - 1 { fail("rises \(d.y)") }
            case .drive:
                if run > RideRules.maxDrive { fail("\(run) m ride, put a node every \(RideRules.maxDrive) m") }
                if l.rides.roads.isEmpty { fail("no ride road") }
            default: break
            }
        }

        // Puzzle order: every tool is found before it is needed, every goal is within reach of the route.
        func reached(_ p: Vec3, _ r: Float) -> Int? { l.path.firstIndex { simd_distance($0.position.xz, p.xz) < r && abs($0.position.y - p.y) < 2.5 } }
        var toolAt: [ToolKind: Int] = [:]
        for o in l.objects { if case .chest(let t) = o.kind { toolAt[t] = reached(o.position, 2.2) } }
        for o in l.objects where regions.contains(o.id / 1000) {
            switch o.kind {
            case .chest(let t): if toolAt[t] == nil { bad("chest \(t) is off the route") }
            case .greatLantern(let k): if reached(o.position, 3.1) == nil { bad("lantern \(k) is off the route") }
            case .pinwheel(let g), .brazier(let g):
                let tool: ToolKind = if case .pinwheel = o.kind { .gustBellows } else { .emberToss }
                guard l.path.contains(where: { if case .ride(let id) = $0.move { platforms[id]?.group == g } else { false } }) else { break }
                guard let at = reached(o.position, 3) else { bad("switch \(o.id) is off the route"); break }
                if at <= toolAt[tool] ?? .max { bad("switch \(o.id) comes before its tool") }
            default: break
            }
        }
        return out
    }
}
