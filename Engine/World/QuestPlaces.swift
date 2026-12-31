import Foundation
import simd

/// Somebody who lives somewhere. The words are in `StoryScene.villagerLines`; this is only who stands where.
struct Resident {
    var name: String, mesh: MeshID, home: Vec3, yaw: Float
    var stroll: Vec3?                                            // a second spot they walk to and back, in a straight clear line
    init(_ name: String, _ mesh: MeshID, at home: Vec3, yaw: Float = 0, stroll: Vec3? = nil) { self.name = name; self.mesh = mesh; self.home = home; self.yaw = yaw; self.stroll = stroll }
}

/// Where the tale puts its things: one file per region, gathered here. Anything of the same kind placed by hand in the level wins over the spawn made here.
enum QuestPlaces {
    static let items = Meadow.items + Grotto.items + Cliffs.items + Hearth.items
    static let tinkers = [Meadow.tinker, Grotto.tinker, Cliffs.tinker, Hearth.tinker]
    static let tinkerYaw = [Meadow.tinkerYaw, Grotto.tinkerYaw, Cliffs.tinkerYaw, Hearth.tinkerYaw]
    static let pages = Meadow.pages + Grotto.pages + Cliffs.pages + Hearth.pages          // 5, 4, 4 and 1, as in MemoryPage.all
    static let people = [Meadow.people, Grotto.people, Cliffs.people, Hearth.people]
    /// Names of earlier drafts that a level may still hold.
    static let movedAway: Set<String> = ["Hermit Morel", "Pell the Miller"]

    /// Everything that has to stand on a floor, with the room it needs: for the checks of whoever moves the ground.
    static let census: [(name: String, hint: Vec3, radius: Float)] = {
        typealias M = Meadow; typealias G = Grotto; typealias W = Cliffs; typealias H = Hearth
        var out = items.map { (name: "item \($0.0)", hint: $0.1, radius: Float(0.6)) }
        for (n, v, r) in [("tinker", tinkers, Float(0.8)), ("page", pages, 0.35), ("bush", M.bushes, 0.8), ("porch", M.porches, 0.4), ("crumb", M.crumbs, 0.4), ("shadow", [M.shadow], 0.4), ("lamp", [M.pipLamp, M.bridgeLamp], 0.4),
                          ("loudspeaker", G.caps, 0.5), ("switch", G.switches, 0.4), ("flight", G.flight, 0.4), ("jar", G.jars, 0.3), ("sign", G.signs, 1.0),
                          ("puff", W.puffs, 0.4), ("tongue", W.tongues, 0.4), ("chime", [W.chime], 1), ("table", [W.table], 2), ("chair", [W.headChair, W.doorChair], 0.5), ("bag", W.bags, 0.7), ("knot", W.knots, 0.4),
                          ("hush", [H.hush], 0.9), ("room", H.rooms, 0.4), ("weight", H.weights, 0.5)] { out += v.enumerated().map { (name: "\(n) \($0.offset)", hint: $0.element, radius: r) } }
        for who in people.joined() { out.append((name: who.name, hint: who.home, radius: 0.5)); if let s = who.stroll { out.append((name: "\(who.name)'s walk", hint: s, radius: 0.5)) } }
        return out
    }()

    static func resident(_ name: String) -> Resident? { people.joined().first { $0.name == name } }

    /// Finds the floor nearest to the hint, looking from just above it.
    static func ground(_ p: Vec3, _ c: CollisionWorld) -> Vec3 {
        c.raycast(origin: p + Vec3(0, 1.6, 0), direction: Vec3(0, -1, 0), maxDistance: 5)?.point ?? p
    }

    /// Everything to interact with: what the builders placed, without those who moved away, and whoever and whatever is still missing.
    static func objects(_ level: LevelData) -> [ObjectSpawn] {
        guard level.regions.count == 4 else { return level.objects }
        return level.objects.filter { if case .villager(let name, _) = $0.kind { !movedAway.contains(name) } else { true } } + spawns(level)
    }

    /// Things people interact with that no builder has placed yet. Ids r * 1000 + 900... belong to the tale.
    static func spawns(_ level: LevelData) -> [ObjectSpawn] {
        guard level.regions.count == 4 else { return [] }
        let c = CollisionWorld(staticMesh: level.collision)
        var out: [ObjectSpawn] = []
        for (item, p) in items where !level.objects.contains(where: { if case .keyItem(item) = $0.kind { true } else { false } }) {
            out.append(ObjectSpawn(id: item.region * 1000 + 900 + (KeyItem.allCases.firstIndex(of: item) ?? 0), kind: .keyItem(item), position: ground(p, c)))
        }
        for (r, p) in tinkers.enumerated() where !level.objects.contains(where: { if case .tinker = $0.kind { $0.id / 1000 == r } else { false } }) {
            out.append(ObjectSpawn(id: r * 1000 + 910, kind: .tinker, position: ground(p, c), yaw: tinkerYaw[r]))
        }
        for (r, folk) in people.enumerated() { for (i, who) in folk.enumerated() where !level.objects.contains(where: { if case .villager(who.name, _) = $0.kind { true } else { false } }) {
            out.append(ObjectSpawn(id: r * 1000 + 920 + i, kind: .villager(name: who.name, lines: []), position: ground(who.home, c), yaw: who.yaw))
        } }
        return out
    }
    /// Where each guardian's gate stands.
    static func gate(_ g: Guardian, in level: LevelData) -> ObjectSpawn? { level.objects.first { if case .gate(g.rawValue) = $0.kind { true } else { false } } }
}

extension EnemySystem {
    /// The gate guardians that stand in this world. A gate waits only for one that is really there.
    var keepers: Set<Guardian> { gatekeepers }
}

extension Progress {
    /// Saves from before the guardians: whoever is already past a gate has beaten what holds it, and owns what that took.
    mutating func honourOldJourneys(checkpoint: CheckpointInfo?) {
        let knownLanterns = litLanterns.filter { (0...3).contains($0) }                 // an id this version never lit is not a gate
        let furthest = max(finished ? 3 : 0, knownLanterns.max() ?? 0, checkpoint?.region ?? 0)
        for g in Guardian.allCases where g.rawValue < furthest { beatenGuardians.insert(g) }
        for g in beatenGuardians { keyItems.formUnion(g.needs) }
        honourOldRides(before: furthest)
        if !finished { scenes.remove(CutsceneID.ending.rawValue) }                      // cut short: show it again
        guard furthest > 0 || self.checkpoint > 0 || !knownLanterns.isEmpty else { return }
        // Scenes that would make no sense this far along.
        scenes.formUnion([CutsceneID.arrival.rawValue, CutsceneID.nib.rawValue])
        for i in litLanterns.intersection([0, 1, 2]) where !scenes.contains(CutsceneID.lantern(i).rawValue) { scenes.formUnion([CutsceneID.lantern(i).rawValue, CutsceneID.told + i]) }
        for g in beatenGuardians { scenes.formUnion([CutsceneID.wake(g).rawValue, CutsceneID.release(g).rawValue]) }
        if finished { scenes.formUnion([CutsceneID.confession.rawValue, CutsceneID.beforeSnuffer.rawValue, CutsceneID.afterSnuffer.rawValue, CutsceneID.ending.rawValue]) }
    }
}
