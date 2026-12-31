import Foundation
import simd
import Testing

/// The hero's recorded moves: reading them, laying them onto his body, and doing without them.
struct MotionTests {
    private static func shipped() throws -> Data { try Data(contentsOf: #require(Media.url(HeroMotion.name))) }
    private static let bones = HeroMotion.Bone.count, head = 16 + HeroMotion.Bone.count * 12

    /// The recorded body with every joint at rest, for one clip of two frames.
    private static func atRest(_ name: String = "idle", hips: Int16 = 0) throws -> Data {
        var d = try shipped().prefix(head); func add<T>(_ v: T) { withUnsafeBytes(of: v) { d.append(contentsOf: $0) } }
        d.replaceSubrange(12..<16, with: withUnsafeBytes(of: UInt32(1).littleEndian) { Data($0) })
        d.append(contentsOf: Array(name.utf8) + [UInt8](repeating: 0, count: 16 - name.utf8.count))
        add(UInt32(2)); add(UInt32(1)); add(Float(30)); add(Float(0)); add(Float(0)); add(Float(1))
        for _ in 0..<2 { add(Int16(0)); add(hips); add(Int16(0)); for _ in 0..<bones { add(UInt16(0x8000 | 0x4000)); add(UInt16(0x8000 | 0x4000)); add(UInt16(0x4000)) } }
        return d
    }

    @Test func theShippedMovesLoad() throws {
        let data = try Self.shipped(), m = try #require(HeroMotion(data))
        #expect(data.count < 1_500_000 && HeroMotion.shipped != nil)
        for c in HeroMotion.Clip.allCases {
            let t = try #require(m[c], "\(c) is missing"); #expect(t.frames.count > 5 && abs(t.rate - 30) < 1, "\(c)")               // near 30: every clip keeps its exact length
            for p in t.frames { #expect(p.hips.length < 1.2 && p.footR.at.length < 1.6 && p.footL.at.length < 1.6 && (p.handL - HeroBind.shoulder).length < 1.6, "\(c)") }
        }
        #expect(Set(m.gaits.keys) == [.walk, .jog, .sprint])
    }

    @Test func brokenFilesAreTurnedDown() throws {
        let whole = try Self.shipped()
        for bad in [Data(), whole.prefix(3), whole.prefix(40), whole.prefix(Self.head + 60), whole.prefix(whole.count - 1), Data(repeating: 1, count: whole.count), Data(repeating: 0xff, count: whole.count)] { #expect(HeroMotion(Data(bad)) == nil) }
        for (at, byte) in [(4, UInt8(9)), (8, 7), (12, 0), (12, 255), (Self.head + 16, 0), (Self.head + 18, 200)] { var d = whole; d[at] = byte; #expect(HeroMotion(d) == nil, "byte \(at)") }
        let strange = try #require(HeroMotion(Self.atRest("juggle"))); #expect(strange.tracks.isEmpty && strange.going(0, speed: 3, step: 1) == nil && strange.stepLength(3) == nil)
    }

    @Test func turnsSurviveThePacking() {
        #expect(abs(HeroMotion.turn(0xC000, 0xC000, 0x4000).real) > 0.9999)
        for i in 0..<200 {
            let f = Float(i), v = Vec3(sin(f * 1.7) * 1.2, sin(f * 0.9) * 2.8, sin(f * 2.3) * 1.4), q = HeroSkeleton.turning(v), r = HeroSkeleton.turning(HeroSkeleton.angles(q))
            #expect(abs(simd_dot(q.vector, r.vector)) > 0.9999, "\(v)")
        }
    }

    /// At rest the recorded body stands with straight legs and its arms out to the sides, so he must too, on his own lengths.
    @Test func restLandsOnRest() throws {
        let p = try #require(HeroMotion(Self.atRest())?[.idle]).frames[0]
        #expect(p.hips.length < 0.005 && p.turn.length < 0.005 && p.body.length < 0.005 && p.head.length < 0.005)
        for (f, s) in [(p.footR, Float(1)), (p.footL, -1)] { #expect(abs(f.at.y) < 0.05 && abs(f.toe) < 0.15 && f.at.x * s > 0, "\(f)") }
        for (hand, s) in [(p.handR, Float(1)), (p.handL, -1)] {
            let shoulder = HeroBind.side(HeroBind.shoulder, s), out = hand - shoulder
            #expect(out.x * s > 0.9 * (HeroBind.upper + HeroBind.fore) && abs(out.y) < 0.15 && out.length < HeroBind.upper + HeroBind.fore + 0.15, "\(out)")
        }
        // Hips rise by his own leg length, not by that of the body in the recording.
        #expect(abs(try #require(HeroMotion(Self.atRest(hips: 3277))?[.idle]).frames[0].hips.y - 0.1 * HeroBind.hip.y) < 0.002)
    }

    /// A foot on the floor goes back exactly as fast as he goes forward, at any speed, and both feet never leave each other's half of the round.
    @Test func stepsFitTheSpeed() throws {
        let m = try #require(HeroMotion.shipped); var before: Float = 0
        for speed in stride(from: Float(0.4), through: 8.5, by: 0.3) {
            let step = HeroRig.stepLength(speed, m); #expect(step >= before && step < 2.8); before = step
            let round = step * 2, d: Float = 0.002; var held = 0
            for i in 0..<250 {
                let u = Float(i) / 250, a = try #require(m.going(u, speed: speed, step: step)), b = try #require(m.going(u + d, speed: speed, step: step))
                for (x, y) in [(a.footR, b.footR), (a.footL, b.footL)] where x.at.y < 0.0005 && y.at.y < 0.0005 { held += 1; #expect(abs((y.at.z - x.at.z) - round * d) < 0.0008 && abs(y.at.x - x.at.x) < 0.0008, "\(speed) m/s at \(u)") }
            }
            #expect(held > 20, "\(speed) m/s")
        }
        #expect(HeroRig.stepLength(0, nil) == 0.66 && HeroRig.stepLength(7.6, nil) == 1.52)
    }

    private func play(_ act: HeroAct, _ motion: HeroMotion?, rate: Float, _ each: (HeroRig, HeroRig.Situation) -> Void) {
        let rig = HeroRig(); rig.motion = motion; var at = Vec3.zero
        for n in 0..<Int(act.length * rate) { var (s, c) = act.at(Float(n) / rate); at += s.velocity.flat / rate; s.feet += at; rig.cues = c; rig.update(s, dt: 1 / rate); each(rig, s) }
    }

    /// Without the file he still moves, holds his staff and keeps his feet still, by the poses made in code.
    @Test func withoutTheFileHeMovesAsBefore() {
        for act in [HeroAct.run("run", Tuning.runSpeed, nil), HeroAct.run("walk", 2.4, nil)] + HeroAct.sets["idle"]!.prefix(1) + HeroAct.sets["tools"]! {
            var grip: Float = 0, wild = false
            play(act, nil, rate: 60) { rig, _ in
                let k = rig.skeleton, up = k[.staff].direction(.up).unit, h = k[.handR].point(HeroBind.grip(1)) - k[.staff].point(HeroBind.staff); grip = max(grip, (h - up * simd_dot(h, up)).length)
                wild = wild || k.bones.contains { !$0.columns.3.x.isFinite || !$0.columns.3.y.isFinite }
            }
            #expect(grip < 0.004 && !wild, "\(act.name)")
        }
    }

    /// The same move looks the same at 30, 60 and 120 pictures a second.
    @Test func everyFrameRateShowsTheSame() {
        for act in [HeroAct.run("run", Tuning.runSpeed), HeroAct.run("walk", 2.4)] + HeroAct.sets["idle"]!.prefix(1) + HeroAct.sets["tools"]!.filter({ $0.name == "defeated" }) {
            func heads(_ rate: Float) -> [Vec3] { var all: [Vec3] = []; play(act, .shipped, rate: rate) { r, s in all.append(r.skeleton[.head].point(HeroBind.skull) - s.feet) }; return all }
            let fine = heads(120), mid = heads(60), low = heads(30); let n = low.count - 1
            // Compared where all three stand at the same moment, once he is under way.
            for i in (n / 2)..<n { #expect((mid[i * 2] - fine[i * 4]).length < 0.05 && (low[i] - fine[i * 4]).length < 0.08, "\(act.name) at \(i)") }
        }
    }

    /// Down on his back, whatever he wears on it: nothing deep in the ground, nothing hanging in the air.
    @Test func defeatEndsOnTheGround() throws {
        let act = try #require(HeroAct.sets["tools"]!.first { $0.name == "defeated" }), rig = HeroRig()
        var (s, c) = act.at(0); rig.cues = c; for i in 0..<240 { (s, c) = act.at(min(Float(i) / 60, act.length)); s.mode = .defeated; rig.cues = c; rig.update(s, dt: 1 / 60) }
        for (j, p) in [(HeroJoint.head, HeroBind.skull), (.chest, HeroBind.chest), (.hips, HeroBind.hips)] { let y = rig.skeleton[j].point(p).y - s.feet.y; #expect(y > 0.02 && y < 0.32, "\(j) at \(y)") }
    }
}
