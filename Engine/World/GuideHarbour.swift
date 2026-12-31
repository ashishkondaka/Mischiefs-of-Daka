import simd

/// The third world, one small thing at a time.
extension Guide {
    static func harbour(_ w: World, _ main: QuestEntry) -> GuideStep? {
        let p = w.progress, at = w.player.position
        func object(_ match: (ObjectKind) -> Bool) -> Vec3? { w.level.objects.first { match($0.kind) }?.position }
        func turning(_ group: Int) -> Bool { w.objects.platforms.contains { $0.spawn.group == group && $0.active } }
        func landing(_ group: Int) -> Vec3? { w.level.platforms.first { $0.group == group }?.a }
        func wheel(_ group: Int) -> Vec3? { object { if case .pinwheel(group) = $0 { true } else { false } } }

        if !p.rides.contains(.skiff) {                                                  // help at the sail loft, sail away
            let hoist = LevelCliffs.hoistGroup, floor = LevelCliffs.sailFloor.c
            if simd_distance(at.xz, floor.xz) < 10, at.y > floor.y - 1 { return GuideStep(id: "skiff", title: "Take the wind skiff", how: "Hesper keeps it ready on the sail floor. Stand close and tap the button.", target: w.level.rides.stands.first { $0.kind == .skiff && $0.gift }?.position) }
            return turning(hoist) ? GuideStep(id: "hoist", title: "Ride the hoist up", how: "Step onto the cage when it is down. Hesper's sail floor is at the top.", target: landing(hoist))
                : GuideStep(id: "loft", title: "Help at the sail loft", how: "The hoist stands still. Face the pinwheel beside it and blow with the Gust Bellows.", target: wheel(hoist))
        }
        if !p.tools.contains(.burstSeed) {
            let near = simd_distance(at.xz, LevelCliffs.gullRock.center.xz) < 26
            return GuideStep(id: near ? "wreck" : "salt", title: near ? "Climb through the wreck" : "Sail to the wreck",
                             how: near ? "Go in where the hull is broken, up onto the deck, and open the chest on the cabin roof." : "Take the pier west and cross the salt. Jump off the road and the skiff glides.",
                             target: object { if case .chest(.burstSeed) = $0 { true } else { false } })
        }
        let high = at.y > LevelCliffs.ledge.c.y - 1.5
        if !p.keyItems.contains(.stormVane) {
            let lift = LevelCliffs.liftGroup, vane = w.objects.place(of: .stormVane)
            if high, simd_distance(at.xz, LevelCliffs.ledge.c.xz) < 14 { return GuideStep(id: "vane", title: "Fetch the Storm Vane", how: "It blew up onto the lookout. It keeps your boots down in a gale.", target: vane) }
            if turning(lift) { return GuideStep(id: "lift", title: "Ride the harbour lift", how: "Step into the cage when it is down. The high ledge is at the top.", target: landing(lift)) }
            let yard = simd_distance(at.xz, LevelCliffs.yard.c.xz) < 16
            return GuideStep(id: yard ? "wheel" : "yard", title: yard ? "Start the harbour lift" : "Sail to the breakers' yard",
                             how: yard ? "Throw a Burst Seed at the cracked rock. Behind it, blow on the pinwheel." : "Follow the high road east, past the crooked mast.", target: wheel(lift))
        }
        if !p.litLanterns.contains(2) {
            return GuideStep(id: "light", title: "Light the harbour light", how: high ? "Sail the high road west to the striped tower. Stand close and tap Light." : "Ride the lift to the high ledge, then sail west to the striped tower.",
                             target: object { if case .greatLantern(2) = $0 { true } else { false } })
        }
        guard !p.beatenGuardians.contains(.cliffs) else { return nil }
        if simd_distance(at.xz, LevelCliffs.arena.c.xz) < 14 {
            return GuideStep(id: "bluster", title: "Calm Old Bluster", how: "When he is winded, hold Lantern Key and let go to turn his wind. He drops low: throw a Burst Seed. Strike the heart!", target: main.steps.last?.target)
        }
        return GuideStep(id: "pier", title: "Sail the longest pier", how: "Follow the lamps into the storm. The golden strips make you fast.", target: main.steps.last?.target)
    }
}
