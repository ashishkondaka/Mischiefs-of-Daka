import Foundation
import simd

/// The last world, one thing at a time: the sled, the ride round, the climb, the bell and the lantern.
extension Guide {
    static func hearth(_ w: World, _ main: QuestEntry) -> GuideStep? {
        let p = w.progress, l = w.level
        func post(_ i: Int) -> Vec3? { l.checkpoints.first { $0.index == i }?.position }
        func passed(_ i: Int) -> Bool { !l.isFurther(i, than: p.checkpoint) }
        // Still in the world before: on through the gate.
        guard passed(31) || w.region == 3 else { return GuideStep(id: "main3.0", title: main.steps[0].text, how: main.title, target: post(31)) }
        if !p.rides.contains(.sled) {
            return GuideStep(id: "sled", title: "Take the old sled", how: "A lamplighter left it in the snow. Walk up to it.", target: l.rides.stands.first { $0.kind == .sled && $0.gift }?.position)
        }
        if !passed(32) { return GuideStep(id: "hall", title: "Ride to the broken dome", how: "Follow the frozen runs. The half-pipe leads to the stopped ring, and the ring to the dome.", target: post(32)) }
        if !passed(33) { return GuideStep(id: "foot", title: "Ride round to the last stair", how: "Leave the dome on the far side. The run goes down past the last two rooms.", target: post(33)) }
        if !passed(30) { return GuideStep(id: "climb", title: "Climb on foot", how: "Go up the icy stair. Jump onto the stopped wheel, and from there to the ledge.", target: post(30)) }
        if !w.quests.hushIsHere(w) { return GuideStep(id: "snuffer", title: "Face the Snuffer", how: "Go up the last steps. Dodge the bell when it falls, and strike the light under it.", target: main.steps[0].target) }
        return GuideStep(id: "dawn", title: "Light the last lantern", how: "It stands at the far side of the floor. Stand close and tap Light.", target: main.steps[1].target)
    }
}
