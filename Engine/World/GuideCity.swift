import Foundation
import simd

/// Neverdusk, one small thing at a time: the board, the dark block, the runaway drone, the radio, the bellows, the lantern behind the billboard, the singer.
extension Guide {
    static func city(_ w: World, _ main: QuestEntry) -> GuideStep? {
        let p = w.progress, at = w.player.position
        func thing(_ match: (ObjectKind) -> Bool) -> Vec3? { w.level.objects.first { match($0.kind) }?.position }
        func running(_ group: Int) -> Bool { w.objects.platforms.contains { $0.spawn.group == group && $0.active } }
        /// Where the journal says that errand goes on.
        func errand(_ q: QuestID) -> Vec3? { w.questLog.side.first { $0.id == "side\(q.rawValue)" }?.target }
        if !p.rides.contains(.hoverboard), let stand = w.level.rides.stands.first(where: { $0.gift && $0.kind == .hoverboard })?.position {
            return GuideStep(id: "board", title: "Find Mica in the side street", how: "Walk up Noodle Street and turn left. Mica mends boards, and has one to spare.", target: stand)
        }
        if !p.keyItems.contains(.tuningFork) {
            if !p.has(.power) {
                let odalie = w.quests.villager("Odalie Broth", w), n = w.quests.found(.power, p), all = QuestID.power.info.steps
                guard p.questsBegun.contains(QuestID.power.rawValue) else { return GuideStep(id: "odalie", title: "Talk to Odalie Broth", how: "Follow the amber road down to the block with no lights. Stand close and tap Talk.", target: odalie) }
                return n < all ? GuideStep(id: "switch", title: "Throw all \(all) switches", how: "The first one trips after a while. Look where they are, then run round.", target: errand(.power))
                    : GuideStep(id: "lit", title: "Tell Odalie her block is lit", how: "She stands by her soup, in the middle of the court.", target: odalie)
            }
            if !p.has(.courier) {
                let ines = w.quests.villager("Ines Parcel", w), n = w.quests.found(.courier, p)
                guard p.questsBegun.contains(QuestID.courier.rawValue) else { return GuideStep(id: "ines", title: "Talk to Ines Parcel", how: "Take the high line up to the Heights. Ines has lost her drone.", target: ines) }
                return n < QuestID.courier.info.steps ? GuideStep(id: "button", title: "Follow the drone Button", how: "It flies ahead over the awnings and waits for you. Jump after it.", target: errand(.courier))
                    : GuideStep(id: "found", title: "Tell Ines where Button went", how: "Drop back down to the square.", target: ines)
            }
            let radio = w.quests.villager("Aunt Static", w), n = w.quests.found(.caps, p)
            guard p.questsBegun.contains(QuestID.caps.rawValue) else { return GuideStep(id: "static", title: "Talk to Aunt Static", how: "Her radio is on the roof. Go up by the awnings beside the square.", target: radio) }
            return n < QuestID.caps.info.steps ? GuideStep(id: "tune", title: "Play the tune back", how: "Listen to the four loudspeakers. Then tap them with Lantern Key in the same order.", target: errand(.caps))
                : GuideStep(id: "fork", title: "Tell Aunt Static she is on the air", how: "The Tuning Fork is your thanks.", target: radio)
        }
        if !p.tools.contains(.gustBellows) {
            return GuideStep(id: "bellows", title: "Find the Gust Bellows", how: at.y > 12 ? "Cross the roofs, take the cable car down, and ride the dry canal." : "Ride the dry canal down to the low quarter. The chest stands at the far end.", target: thing { if case .chest(.gustBellows) = $0 { true } else { false } })
        }
        if !p.litLanterns.contains(1) {
            let sign = thing { if case .pinwheel(1002) = $0 { true } else { false } }, onHill = sign.map { at.y > $0.y - 3 && ($0 - at).flat.length < 32 } ?? false
            if !onHill, !running(1002) { return running(1001) ? GuideStep(id: "lift", title: "Ride the two lifts up", how: "Step on when the lift is down. Halfway up, cross to the second one.", target: sign)
                : GuideStep(id: "wheel", title: "Wake the lifts", how: "Face the pinwheel and hold Tool. The bellows make it spin.", target: thing { if case .pinwheel(1001) = $0 { true } else { false } }) }
            return running(1002) ? GuideStep(id: "light", title: "Light the Great Lantern", how: "It stood behind the big sign all along. Stand close and tap Light.", target: thing { if case .greatLantern(1) = $0 { true } else { false } })
                : GuideStep(id: "sign", title: "Look behind the big sign", how: "Blow at the pinwheel beside it. Something warm is hidden there.", target: sign)
        }
        if w.guarding.contains(.grotto), !p.beatenGuardians.contains(.grotto) {
            return GuideStep(id: "singer", title: "Free the singer at the gate", how: "Hold Lantern Key and let go: the fork shows the true one. Blow her veil with Tool. Then strike!", target: main.steps.last?.target)
        }
        return nil
    }
}
