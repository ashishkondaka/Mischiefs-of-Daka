import simd

/// One entry of the journal, ready to draw.
struct QuestEntry: Equatable, Identifiable {
    var id: String
    var title: String, text: String, hint: String
    var steps: [Step] = []                    // main quests: what is still needed, ticked off
    var target: Vec3?                         // where the compass should point; nil when it is anybody's guess
    var found = 0, total = 1
    var reward = ""
    var isDone = false
    struct Step: Equatable { var text: String; var done: Bool; var target: Vec3? }
}
struct QuestLog: Equatable {
    var main: [QuestEntry] = [], side: [QuestEntry] = []        // in the order they come; finished ones stay as epilogues
    var pages: [Int] = []                                       // ids into MemoryPage.all, sorted into the order they were WRITTEN
    var tracked: QuestEntry? { main.first { !$0.isDone } }
}
/// A question that is waiting. Show the options and call `World.answer(_:)`; walking away puts it off.
struct ChoicePrompt: Equatable { var id: ChoiceID; var question: Dialogue; var options: [String] }

extension QuestSystem {
    /// Everything the journal shows. Built on demand: ask when the journal opens or something changed, not every frame.
    func log(_ world: World) -> QuestLog {
        let p = world.progress, level = world.level
        func lantern(_ i: Int) -> Vec3? { level.objects.first { if case .greatLantern(i) = $0.kind { true } else { false } }?.position }
        var out = QuestLog()
        for g in Guardian.allCases {
            let r = g.rawValue
            guard r == 0 || p.litLanterns.contains(r - 1) else { break }
            // The city's hunt is a chain of errands, so the journal shows its links.
            let chain = g == .grotto && !p.keyItems.contains(.tuningFork) ? QuestID.caps.info.after.map { q in QuestEntry.Step(text: "\(q.info.title): \(found(q, p) >= q.info.steps ? q.info.hints[1] : p.questsBegun.contains(q.rawValue) ? q.info.hints[0] : "see \(q.info.giver)")", done: p.has(q), target: target(of: q, all: found(q, p) >= q.info.steps, world)) } : []
            var steps = chain + g.needs.map { QuestEntry.Step(text: p.keyItems.contains($0) ? "\($0.title): \($0.purpose)" : $0.hint, done: p.keyItems.contains($0), target: place(of: $0, world)) }
            steps.append(.init(text: "Find the \(g.needsTool.title)", done: p.tools.contains(g.needsTool), target: level.objects.first { if case .chest(g.needsTool) = $0.kind { true } else { false } }?.position))
            steps.append(.init(text: "Light the Great Lantern", done: p.litLanterns.contains(r), target: lantern(r)))
            let guarded = world.guarding.contains(g), beaten = p.beatenGuardians.contains(g) || (!guarded && p.litLanterns.contains(r))
            if guarded { steps.append(.init(text: p.litLanterns.contains(r) ? "Calm \(g.tale.name) at the gate" : "Something sleeps on the gate road", done: beaten, target: QuestPlaces.gate(g, in: level)?.position)) }
            let next = steps.first { !$0.done }, open = beaten && p.litLanterns.contains(r)
            out.main.append(QuestEntry(id: "main\(r)", title: ["The Hedge at the End of the Road", "The Song That Would Not Stop", "The Kite off the Long Pier"][r],
                                       text: open ? g.tale.was : ["Three things will help with whatever is holding the first gate, and all three are somewhere in Tumblewick. The lantern will wake it, so it would be wise to have them first.",
                                                                  "Neverdusk is bright everywhere and warm nowhere. One voice sings out of every loudspeaker, and it cannot find the end of the song.",
                                                                  "Galehitch is tied down with every rope it has. A gale that sulks is no ordinary gale."][r],
                                       hint: next?.text ?? "", steps: steps, target: next?.target, found: steps.count { $0.done }, total: steps.count, reward: "The way to the next isles", isDone: open))
        }
        if p.litLanterns.contains(2) {
            let steps = [QuestEntry.Step(text: "Climb to the Skyhearth", done: hushIsHere(world), target: Anchor.hearthCenter), .init(text: "Light the last lantern", done: p.litLanterns.contains(3), target: lantern(3))]
            out.main.append(QuestEntry(id: "main3", title: "The Bell at the Top", text: "It put out every lamp on the isles, and then it stayed beside the last one. Nobody who only hated light would stay.",
                                       hint: steps.first { !$0.done }?.text ?? "", steps: steps, target: steps.first { !$0.done }?.target, found: steps.count { $0.done }, total: 2, reward: "Morning", isDone: p.litLanterns.contains(3)))
        }
        for q in QuestID.allCases where p.questsBegun.contains(q.rawValue) {
            let i = q.info, n = found(q, p), done = p.has(q), all = n >= i.steps
            out.side.append(QuestEntry(id: "side\(q.rawValue)", title: i.title, text: done ? q.epilogue(p) : i.journal, hint: done ? "" : i.hints[(all && !i.hints[1].isEmpty) || (q == .shadow && shadow.state == .following) ? 1 : 0],
                                       target: done ? nil : target(of: q, all: all, world), found: min(n, i.steps), total: i.steps, reward: i.reward, isDone: done))
        }
        out.pages = p.pages.filter(MemoryPage.all.indices.contains).sorted { MemoryPage.all[$0].order < MemoryPage.all[$1].order }
        return out
    }

    func found(_ q: QuestID, _ p: Progress) -> Int { p.questMarks.count { $0 / 100 == q.rawValue } }

    /// Where somebody is just now.
    func villager(_ name: String, _ world: World) -> Vec3? { world.objects.resident(name) }

    private func place(of item: KeyItem, _ world: World) -> Vec3? {
        switch item {
        case .sunLens: villager("Old Tamsin", world)
        case .tuningFork:
            // Whoever is next in the chain: soup, parcel, radio.
            QuestID.caps.info.after.first { !world.progress.has($0) }.flatMap { target(of: $0, all: found($0, world.progress) >= $0.info.steps, world) } ?? villager("Aunt Static", world)
        default: world.objects.place(of: item)
        }
    }
    private func target(of q: QuestID, all: Bool, _ world: World) -> Vec3? {
        let p = world.progress, giver = villager(q.info.giver, world)
        func next(_ places: [Vec3]) -> Vec3? { places.indices.first { !p.questMarks.contains(q.rawValue * 100 + $0) }.map { places[$0] } }
        switch q {
        case .spectacles: return all ? giver : next(bushes)
        case .shadow: return shadow.state == .following ? giver : shadow.position
        case .letter: return hushSpot
        case .caps: return all ? giver : caps[1]
        case .race: return raceTime == nil ? giver : puffs.indices.first { !caught.contains($0) }.map { puffs[$0] }
        case .buns: return all ? giver : next(buns)
        case .chime: return all ? chime : next(tongues)
        case .courier: return p.questsBegun.contains(q.rawValue) && !all ? button.position : giver
        case .daylight: return !p.questsBegun.contains(q.rawValue) ? giver : all ? villager("Gladwyn Fairweather", world) : next(things[q] ?? [])
        case .ship: return all ? giver : next(bags)
        case .power: return all || !p.questsBegun.contains(q.rawValue) ? giver : tripped.firstIndex { $0 <= 0 }.flatMap { things[q]?[$0] }
        case .round, .trail, .star, .knots, .rooms, .clock: return all || !(p.questsBegun.contains(q.rawValue)) ? giver : next(things[q] ?? [])
        }
    }
}
