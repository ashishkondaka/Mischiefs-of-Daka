import simd

extension Guide {
    /// The first world, one small thing at a time: over to the village, onto the bike, out to the three corners of the wood, then down the long road.
    static func meadow(_ w: World, _ main: QuestEntry, _ looked: Float) -> GuideStep? {
        let p = w.progress, at = w.player.position, start = w.level.checkpoints.first?.position ?? .zero
        let tamsin = w.quests.villager("Old Tamsin", w), stand = w.level.rides.stands.first { $0.kind == .bike && $0.gift }?.position
        if p.checkpoint == 0, p.keyItems.isEmpty, simd_distance(at, start) < 6, looked < 0.5 {
            return GuideStep(id: "look", title: "Look around", how: "Slide a thumb over the right side of the screen.")
        }
        if !p.rides.contains(.bike) {
            if at.z > -14 { return GuideStep(id: "cross", title: "Cross to the village", how: "Push the pad to walk. Tap Jump at the ledge. At the gap, tap Jump, then Jump again in the air.", target: stand) }
            return GuideStep(id: "bike", title: "Fetch your bike", how: "Old Tamsin whittled it for you. Walk up to the stand by the gate of the village.", target: stand)
        }
        if !p.keyItems.contains(.gardenShears) {
            let near = simd_distance(at.xz, Vec2(82, -14)) < 26
            return GuideStep(id: "shears", title: "Find the Garden Shears", how: near ? "Walk down into the Low Hollow. The shears lie by the pool." : "Ride east, over the boards of the mere. They lie in the Low Hollow.", target: w.objects.place(of: .gardenShears))
        }
        if !p.has(.spectacles) {
            guard p.questsBegun.contains(QuestID.spectacles.rawValue) else { return GuideStep(id: "tamsin", title: "Talk to Old Tamsin", how: "Tamsin waits by the bridge in the village. Stand close and tap Talk.", target: tamsin) }
            let n = w.quests.found(.spectacles, p), total = QuestID.spectacles.info.steps
            if n < total { return GuideStep(id: "bush\(n)", title: "Search the bushes  \(n) of \(total)", how: "One stands in the village, two in the Old Wood. Stand by a bush and tap Rummage.", target: w.questLog.side.first { $0.id == "side\(QuestID.spectacles.rawValue)" }?.target) }
            return GuideStep(id: "return", title: "Bring Tamsin the spectacles", how: "Talk to Tamsin again. The Sun Lens is your thanks.", target: tamsin)
        }
        if !p.keyItems.contains(.emberCharm) {
            let near = simd_distance(at.xz, Vec2(96, -94)) < 22
            return GuideStep(id: "charm", title: "Fetch the Ember Charm", how: near ? "Bounce on the big mushroom and steer to the little island in the sky." : "Ride up to the spring on Orchard Ridge. It shines on the little sky isle above.", target: w.objects.place(of: .emberCharm))
        }
        if !p.tools.contains(.emberToss) {
            return GuideStep(id: "ember", title: "Open the chest on the terrace", how: "It stands over the bridge. Jump twice to reach high ledges. Tap Lantern Key to swat the Gloams.", target: object(w) { if case .chest(.emberToss) = $0 { true } else { false } })
        }
        if !p.litLanterns.contains(0) {
            if at.z > -76, at.x > -20, at.x < 48 {
                let burning = w.objects.platforms.contains { $0.spawn.group == 1 && $0.active }
                return burning ? GuideStep(id: "raft", title: "Ride the raft", how: "Step on when it comes in, and off at the orchard.", target: w.level.path.first { if case .ride = $0.move { true } else { false } }?.position)
                    : GuideStep(id: "brazier", title: "Light the brazier", how: "Face it and tap Tool to throw an ember. It wakes the raft.", target: object(w) { if case .brazier = $0 { true } else { false } })
            }
            return GuideStep(id: "lantern", title: "Light the Great Lantern", how: "Go up the winding road to the hilltop. Stand close and tap Light.", target: object(w) { if case .greatLantern(0) = $0 { true } else { false } })
        }
        if w.guarding.contains(.meadow), !p.beatenGuardians.contains(.meadow) {
            return GuideStep(id: "boss", title: "Free the Hedgeward", how: "Snip glowing roots with Lantern Key. Burn thorns with Tool. Hold Lantern Key, let go: the beam bares its heart. Strike!", target: main.steps.last?.target)
        }
        return nil
    }
}
