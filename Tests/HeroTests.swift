import Foundation
import simd
import Testing

/// The hero's body: joints, weights, hands and feet.
struct HeroBodyTests {
    private static func outfits() -> [Outfit] {
        var all: [Outfit] = []
        for cut in Cut.allCases { var o = Outfit(); o.cut = cut; all.append(o) }
        for hat in Headwear.allCases { var o = Outfit(); o.headwear = hat; all.append(o) }
        for hair in HairStyle.allCases { var o = Outfit(); o.hair = hair; all.append(o) }
        return all
    }

    @Test func jointsFitTheSkinFormat() {
        #expect(HeroJoint.count == 102 && HeroJoint.count <= 255)
        #expect(HeroJoint.finger(1, 4, 2) < HeroJoint.collarL.rawValue && HeroJoint.finger(-1, 4, 2) < HeroJoint.seatR.rawValue)
        #expect(HeroJoint.scarfStart + HeroJoint.scarfLinks == HeroJoint.count)
    }
    /// Every outfit at every level of detail: weights add up to one, joints exist, nothing is torn or missing.
    @Test func weightsAddUpToOne() {
        for o in Self.outfits() { for (id, m) in MeshLibrary.heroSkin(o) {
            #expect(m.skin.count == m.mesh.vertices.count && m.mesh.indices.count % 3 == 0 && m.mesh.indices.count > 3000, "\(id)")
            let bad = m.skin.filter { s in abs(s.weights.sum() - 1) > 0.002 || s.weights.min() < -1e-5 || Int(s.joints.max()) >= HeroJoint.count }.count
            #expect(bad == 0, "\(id) in \(o.cut), \(o.headwear), \(o.hair)")
            #expect(m.mesh.vertices.allSatisfy { $0.position.x.isFinite && $0.position.y.isFinite && $0.position.z.isFinite && abs($0.normal.xyz.length - 1) < 0.02 }, "\(id)")
            #expect(m.moves.isEmpty == (id != .heroFace && id != .heroFaceMid) && m.moves.allSatisfy { $0.count == m.mesh.vertices.count }, "\(id)")
        } }
    }
    @Test func theBodyStaysWithinItsBudget() {
        let m = MeshLibrary.heroSkin(Outfit()); func triangles(_ ids: SkinnedMeshID...) -> Int { ids.reduce(0) { $0 + (m[$1]?.mesh.indices.count ?? 0) / 3 } }
        #expect((45_000...64_000).contains(triangles(.hero, .heroFace)) && triangles(.heroMid, .heroFaceMid) < 27_000 && triangles(.heroFar) < 9_000)
    }
    /// A lean youth: between 5.3 and 6 heads tall, legs near half of it, wrists at the top of the thighs, shoulders wider than hips.
    @Test func proportions() {
        let tall: Float = 1.60, head = tall - (HeroBind.jaw.y - 0.103), rest = HeroBind.shoulder.y - HeroBind.upper - HeroBind.fore
        #expect((5.3...6.0).contains(tall / head)); #expect((0.48...0.54).contains(HeroBind.hip.y / tall)); #expect(rest < HeroBind.hip.y && rest > HeroBind.knee.y + 0.1); #expect(HeroBind.shoulder.x > HeroBind.hip.x * 1.6)
    }
    @Test func theHandClosesRoundTheStaffInEveryMove() {
        for act in HeroAct.sets.values.flatMap({ $0 }) { let m = HeroMeasure(act); #expect(m.grip < 0.004 && m.finger < 0.040, "\(act.name): grip \(m.grip), fingers \(m.finger)") }
    }
    @Test func feetThatCarryHimStayPut() {
        for act in HeroAct.sets["move"]!.filter({ $0.name == "run" || $0.name == "walk" }) + HeroAct.sets["idle"]! + HeroAct.sets["gestures"]! + HeroAct.sets["feelings"]! {
            let m = HeroMeasure(act); #expect(m.slip < 0.20 && m.sunk < 0.010, "\(act.name): slips \(m.slip) m/s, sinks \(m.sunk) m")
        }
    }
    /// He steps round when he turns on the spot, rides along with a deck, and finds each stair with its own foot.
    @Test func feetFollowDecksAndStairs() {
        let rig = HeroRig(); var s = HeroAct.still(); let h: Float = 1 / 60
        func sole(_ side: Int) -> Vec3 { let (j, p) = HeroMeasure.soles[side][0]; return rig.skeleton.bones[j].point(p) }
        for _ in 0..<60 { rig.update(s, dt: h) }
        let a = sole(0), step = Vec3(0.03, 0, 0)
        for _ in 0..<30 { rig.carry(step); s.feet += step; rig.update(s, dt: h) }
        #expect((sole(0) - a - step * 30).length < 0.01)
        var most: Float = 0
        for _ in 0..<60 { let before = [sole(0), sole(1)]; s.yaw += 0.03; rig.update(s, dt: h); for i in 0..<2 where before[i].y < 0.003 && sole(i).y < 0.003 { most = max(most, (sole(i) - before[i]).length / h) } }
        #expect(most < 0.35, "slides \(most) m/s while turning")
        s = HeroAct.still(); rig.reset(); for _ in 0..<60 { rig.update(s, dt: h) { p in p.x > 0 ? Float(0.18) : 0 } }
        #expect(abs(sole(0).y - 0.18) < 0.015 && abs(sole(1).y) < 0.015, "\(sole(0).y) and \(sole(1).y)")
    }
    /// Neighbouring points must not be pulled apart too far, whatever he does, at any distance.
    @Test func deepBendsDoNotTearTheSkin() {
        let poses = HeroAct.sets.values.flatMap { $0 }.flatMap { HeroMeasure($0, keep: 3).poses }
        for cut in Cut.allCases { var o = Outfit(); o.cut = cut; for (id, m) in MeshLibrary.heroSkin(o) { let s = HeroMeasure.stretch(m, poses); #expect(s.most < 2.5 && s.worst < 4.2, "\(cut) \(id): \(s.most), at worst \(s.worst) near \(s.at)") } }
    }
    /// No feeling hangs on one move alone.
    @Test func feelingsUseSeveralMoves() {
        for e in [FaceExpression.grin, .happy, .sad, .angry, .surprised, .afraid, .effort, .hurt] { #expect(FaceMove.allCases.filter { abs(e[$0]) > 0.05 }.count >= 3) }
    }
    @Test func noOutfitIsBorrowedFromAnotherHero() throws {
        for hat in [Headwear.leafHood, .stargazer] {
            var o = Outfit(); o.headwear = hat; o.cut = .tunic; o.dye = .moss; #expect(o.isBorrowed)
            #expect(!(try JSONDecoder().decode(Outfit.self, from: JSONEncoder().encode(o))).isBorrowed)
        }
        #expect(!Outfit().isBorrowed)
    }
}
