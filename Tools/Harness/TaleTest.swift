import Foundation
import simd

/// The tale without a player: layout listings and headless tests of quests, gates, shop, choices and scenes.
enum TaleTest {
    static func layout() {
        let l = LevelData.build()
        func f(_ p: Vec3) -> String { String(format: "%7.1f %6.1f %7.1f", p.x, p.y, p.z) }
        for o in l.objects { print("obj", o.id, f(o.position), String(format: "yaw %.2f s %.2f", o.yaw, o.scale), String("\(o.kind)".prefix(70))) }
        for p in l.pickups where p.kind == .bigGlimmer { print("big", p.id, f(p.position)) }
        for e in l.enemies { print("foe", e.id, f(e.position), e.kind) }
        for r in l.regions { print("region", r.name, f(r.min), f(r.max), r.killY) }
        print("glimmers", (0..<4).map { r in l.pickups.count { $0.kind == .glimmer && $0.id / 1000 == r } })
    }

    /// Floor heights in a grid around x z: `harness ground x z reach step`.
    static func ground(_ v: [Float]) {
        let l = LevelData.build(), c = CollisionWorld(staticMesh: l.collision), reach = v.count > 2 ? v[2] : 10, step = v.count > 3 ? v[3] : 2
        for z in stride(from: v[1] - reach, through: v[1] + reach, by: step) {
            print(String(format: "%7.1f |", z), stride(from: v[0] - reach, through: v[0] + reach, by: step).map { x in
                c.raycast(origin: Vec3(x, 80, z), direction: Vec3(0, -1, 0), maxDistance: 120).map { String(format: "%5.1f", $0.point.y) } ?? "    ." }.joined(separator: " "))
        }
    }
}

extension TaleTest {
    /// Loose glimmers near a point, to keep other things out of them.
    static func glimmers(near p: Vec3) { for g in LevelData.build().pickups where (g.position - p).length < 4 { print(g.id, g.position, terminator: "  ") }; print() }
}

extension TaleTest {
    /// Tale things that stand inside a prop, each with the nearest free spot.
    static func clashes() {
        let l = LevelData.build(), c = CollisionWorld(staticMesh: l.collision); var sizes: [MeshID: Float] = [:]
        func size(_ m: MeshID) -> Float { if let s = sizes[m] { return s }; let v = MeshLibrary.make(m).vertices.filter { $0.position.y < 1.5 }.map { $0.position.xyz.flat.length }.max() ?? 0; sizes[m] = v; return v }
        let props = l.props.compactMap { p -> (MeshID, Vec3, Float)? in let t = p.transform, s = simd_length(Vec3(t.columns.0.x, t.columns.0.y, t.columns.0.z)), r = size(p.mesh) * s; return r > 0.35 ? (p.mesh, Vec3(t.columns.3.x, t.columns.3.y, t.columns.3.z), r) : nil }
        let things = l.objects.filter { if case .villager(let n, _) = $0.kind { QuestPlaces.resident(n) == nil && !QuestPlaces.movedAway.contains(n) } else { true } }.map { (MeshID.villager, $0.position, Float(1.1)) }
        func hit(_ p: Vec3, _ r: Float) -> (MeshID, Vec3, Float)? { (props + things).first { abs($0.1.y - p.y) < 3 && ($0.1 - p).flat.length < $0.2 * 0.85 + r } }
        for (name, p0, r) in QuestPlaces.census {
            let p = QuestPlaces.ground(p0, c); guard let h = hit(p, r) else { continue }
            var free: Vec3?
            search: for ring in 1...10 { for a in 0..<16 { let q0 = p + yawForward(Float(a) * .pi / 8) * Float(ring) * 0.35
                guard let f = c.raycast(origin: q0 + Vec3(0, 1.4, 0), direction: Vec3(0, -1, 0), maxDistance: 2.4), abs(f.point.y - p.y) < 0.6, hit(f.point, r) == nil,
                      (0..<4).allSatisfy({ c.raycast(origin: f.point + yawForward(Float($0) * .pi / 2) * 0.9 + Vec3(0, 1.2, 0), direction: Vec3(0, -1, 0), maxDistance: 2) != nil }) else { continue }
                free = f.point; break search } }
            print(name, p0, "in", h.0, h.1, h.2, "->", free.map { "\($0)" } ?? "nowhere")
        }
    }
}

extension TaleTest {
    /// Every sound and loop in numbers: loudness, peak, offset, the step across a loop's seam, memory.
    static func ears() -> Bool {
        var bad = 0, bytes = 0
        func measure(_ name: String, _ x: [Float], _ right: [Float] = [], rate: Int, loop: Bool) {
            bytes += (x.count + right.count) * 4
            let n = Float(max(x.count, 1)), peak = (x + right).map(abs).max() ?? 0, rms = sqrt(x.reduce(0) { $0 + $1 * $1 } / n), dc = x.reduce(0, +) / n
            let seam = loop ? abs((x.last ?? 0) - (x.first ?? 0)) : abs(x.last ?? 0), step = zip(x, x.dropFirst()).map { abs($1 - $0) }.max() ?? 0
            let ok = x.allSatisfy(\.isFinite) && peak > 0.02 && peak <= 1 && abs(dc) < 0.01 && seam < max(step, 0.02)
            if !ok { bad += 1 }
            if loop || !ok { print(String(format: "%@ %-18@ %6.2f s  peak %.2f  rms %.1f dB  dc %.4f  seam %.4f (largest step %.4f)", ok ? "ok " : "BAD", name as NSString, Float(x.count) / Float(rate), peak, 20 * log10(max(rms, 1e-6)), dc, seam, step)) }
        }
        for r in 0..<4 { let t = MusicScore.perform(region: r); measure("calm \(r)", t.calm.left, t.calm.right, rate: Int(MusicScore.rate), loop: true); measure("tension \(r)", t.tension.left, rate: Int(MusicScore.rate), loop: true); measure("place \(r)", MusicScore.ambience(region: r).left, rate: Int(MusicScore.rate), loop: true) }
        let s = MusicScore.story(), b = MusicScore.boss(); measure("story", s.left, s.right, rate: Int(MusicScore.rate), loop: true); measure("boss", b.left, b.right, rate: Int(MusicScore.rate), loop: true)
        for c in SoundRecipe.allCases { for v in 0..<c.traits.variants { measure("\(c) \(v)", c.render(variant: v), rate: Int(SoundRecipe.rate), loop: false) } }
        print("\(SoundRecipe.allCases.count) effects, \(bytes / 1_048_576) MB of samples, \(bad) out of bounds"); return bad == 0
    }
}
