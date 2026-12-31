import Testing

/// What a blow, a hurt and a dodge feel like in the hand and in the ear.
struct FeelTests {
    private func expect(_ all: [FeelCheck.Result]) { #expect(!all.isEmpty); for r in all { #expect(r.ok, "\(r.what)") } }

    @Test func specialBlowsHaveTheirSounds() { expect(FeelCheck.sounds()) }
    @Test func aPressJustBeforeAHurtEndsCounts() { expect(FeelCheck.presses()) }
    @Test func aStruckFoeShiversInTheFreeze() { expect(FeelCheck.shivers()); expect(FeelCheck.giants()) }
    @Test func runningGrowsIntoASprintAndEndsSoftly() { expect(PaceCheck.speeds()); expect(PaceCheck.ends()); expect(PaceCheck.stops()) }
    @Test func aSprintJumpsNoFurtherThanADash() { expect(PaceCheck.leaps()) }
    @Test func dashKeptDownBecomesTheRideOrAGlide() { expect(PaceCheck.taps()); expect(PaceCheck.holds()); expect(PaceCheck.glides()) }
    @Test func dashKeptDownIsRefusedQuietly() { expect(PaceCheck.refusals()) }
    @Test func dashLetGoAtAnyMomentIsClean() { expect(PaceCheck.releases()) }
    @Test func aBlowGivesWayToRunning() { expect(FeelCheck.runs()) }

    @Test func aJoltFollowsTheSameCurveAtEveryRateAndEnds() {
        func track(_ steps: Int, calm: Bool = false) -> [Vec3] {
            var j = Jolt(), out: [Vec3] = []; j.strike(along: Vec3(1, 0, 0), force: 1, calm: calm)
            for k in 0..<(12 * steps) { if k < 5 * steps { j.hold(1 / Float(60 * steps)) } else { j.run(1 / Float(60 * steps)) }; if (k + 1) % steps == 0 { out.append(Vec3(j.shift.x, j.squash(0), j.lean(.zero).x)) } }
            return out
        }
        let slow = track(1), fast = track(2), calm = track(1, calm: true)
        for (a, b) in zip(slow, fast) { #expect(abs(a.x - b.x) < 0.001 && abs(a.y - b.y) < 0.001 && abs(a.z - b.z) < 0.001) }
        #expect(slow.contains { $0.x > 0.03 } && slow.contains { $0.y < -0.15 } && slow.last == .zero)
        #expect(calm.allSatisfy { $0.x == 0 && $0.z == 0 } && calm.contains { $0.y < -0.15 })
    }

    @Test func hapticsWakeForAFightAndNotAllTheTime() {
        var p = HapticPlan()
        #expect(!p.used(at: 0) && !p.stale(at: 5))                 // no fight, nothing to wake
        #expect(p.fight(true, at: 10) && !p.fight(true, at: 10.02))
        #expect(!p.stale(at: 10.5) && p.stale(at: 11.5) && !p.stale(at: 11.6))
        #expect(p.used(at: 12) && !p.fight(false, at: 13) && !p.used(at: 14))
        p.flourish(at: 20)
        #expect(!p.lets(.thump, at: 20.05) && !p.lets(.heavy, at: 20.05) && p.lets(.warning, at: 20.05) && p.lets(.thump, at: 20.2))
        let own = [SoundCue.counter, .perfectDodge, .finisher].compactMap(HapticPlan.beats(for:))
        #expect(own.count == 3 && own[0] != own[1] && own[1] != own[2] && own[0] != own[2] && HapticPlan.beats(for: .hitEnemy) == nil)
    }
}
