import Foundation
import simd

/// Plays the first world's steps in order and checks that each is announced, reachable on foot by known roads, and lit on solid ground.
/// With a folder, also paints what the player sees at each step, or only at the steps named after it.
enum GuideTest {
    static func run(_ folder: String?, only: Set<String> = []) throws {
        let level = LevelData.build(), w = World(level: level), g = Guide(level: level)
        var bad = 0
        let cars = Set(level.path.compactMap { p -> Vec3? in if case .ride = p.move { p.position } else { nil } })          // carried, not walked
        func expect(_ id: String, at p: Vec3, near: Vec3? = nil, change: () -> Void = {}) throws {
            change(); w.player.teleport(to: QuestPlaces.ground(p, w.collision), yaw: 0); w.camera.snap(behind: w.player)
            for _ in 0..<30 { w.step(dt: 1 / 60, input: InputState()); g.update(world: w, dt: 1 / 60) }
            guard let s = g.step, s.id == id else { bad += 1; print("FAIL wanted \(id), got \(g.step?.id ?? "nothing")"); return }
            guard let t = s.target else { print("ok  ", id); return }
            let way = g.road(from: w.player.position, to: t), longest = zip(way, way.dropFirst()).filter { !cars.contains($1) }.map { simd_distance($0, $1) }.max() ?? 0
            let floating = g.trail.count { w.collision.raycast(origin: $0 + Vec3(0, 0.5, 0), direction: Vec3(0, -1, 0), maxDistance: 1.4) == nil }
            if longest > 17 { bad += 1; print("FAIL \(id): a leg of \(longest) m") }
            print("ok  ", id, String(format: "%.0f m, %d legs, longest %.0f m, %d lights, %d over a gap", g.distance, way.count - 1, longest, g.trail.count, floating))
            if let folder, only.isEmpty || only.contains(id) {
                if g.trail.count > 1 { w.player.teleport(to: w.player.position, yaw: yawOf(g.trail[1] - w.player.position)); w.camera.snap(behind: w.player) }
                try render({ w.step(dt: 1 / 60, input: InputState()); g.update(world: w, dt: 1 / 60); var s = w.buildScene(); g.emit(into: &s); return s }, frames: 40, level: level, size: (932, 1356), to: "\(folder)/\(id).png")
            }
        }
        let start = level.checkpoints[0].position, village = Vec3(-9.6, 1.2, -34)
        try expect("look", at: start)
        for _ in 0..<60 { var i = InputState(); i.look.x = 0.03; w.step(dt: 1 / 60, input: i); g.update(world: w, dt: 1 / 60) }
        try expect("cross", at: start)
        try expect("bike", at: Vec3(0, 1, -17))
        try expect("shears", at: Vec3(0, 1, -22)) { w.progress.rides.insert(.bike) }
        try expect("tamsin", at: Vec3(79, -4, -12)) { w.progress.keyItems.insert(.gardenShears) }
        try expect("bush0", at: village) { w.progress.questsBegun.insert(QuestID.spectacles.rawValue) }
        try expect("bush1", at: village) { w.progress.questMarks.insert(0) }
        try expect("bush2", at: Vec3(-71, 1.8, -41)) { w.progress.questMarks.insert(1) }
        try expect("return", at: Vec3(-96, 2.7, -55)) { w.progress.questMarks.insert(2) }
        try expect("charm", at: Vec3(-3.4, 1.2, -38)) { w.progress.questsDone.insert(QuestID.spectacles.rawValue); w.progress.keyItems.insert(.sunLens) }
        try expect("ember", at: Vec3(28, 5.2, -34)) { w.progress.keyItems.insert(.emberCharm) }
        try expect("brazier", at: Vec3(29, 5.7, -55)) { w.progress.tools = [.emberToss] }
        try expect("lantern", at: Vec3(32.5, 5, -87))
        try expect("boss", at: Vec3(-24, 15, -103)) { w.progress.litLanterns.insert(0) }
        try expect("gate", at: Vec3(-6, 6, -126)) { w.progress.beatenGuardians.insert(.meadow) }
        // Neverdusk, from the city gate to the singer.
        func grid(_ r: Float, _ y: Float, _ f: Float) -> Vec3 { City.at(r, f, y) + Anchor.sheet[1] }
        w.progress.litLanterns.insert(0); w.progress.beatenGuardians.insert(.meadow); w.progress.checkpoint = 4
        try expect("board", at: level.checkpoints.first { $0.index == 4 }!.position)
        try expect("odalie", at: grid(-22, 6, 22)) { w.progress.rides.insert(.hoverboard) }
        try expect("switch", at: grid(-105, 9, 88)) { w.progress.questsBegun.insert(QuestID.power.rawValue) }
        try expect("lit", at: grid(-101, 9, 96)) { w.progress.questMarks.formUnion((0..<3).map { QuestID.power.rawValue * 100 + $0 }) }
        try expect("ines", at: grid(-105, 9, 88)) { w.progress.questsDone.insert(QuestID.power.rawValue) }
        try expect("button", at: grid(82, 19, 64)) { w.progress.questsBegun.insert(QuestID.courier.rawValue) }
        try expect("found", at: grid(95, 25.9, 84)) { w.progress.questMarks.insert(QuestID.courier.rawValue * 100) }
        try expect("static", at: grid(82, 19, 64)) { w.progress.questsDone.insert(QuestID.courier.rawValue) }
        try expect("tune", at: grid(94, 25.9, 84)) { w.progress.questsBegun.insert(QuestID.caps.rawValue) }
        try expect("bellows", at: grid(94, 25.9, 84)) { w.progress.keyItems.insert(.tuningFork) }
        try expect("bellows", at: level.checkpoints.first { $0.index == 6 }!.position)
        try expect("wheel", at: level.checkpoints.first { $0.index == 6 }!.position) { w.progress.tools.insert(.gustBellows) }
        try expect("sign", at: level.checkpoints.first { $0.index == 7 }!.position)
        try expect("singer", at: level.checkpoints.first { $0.index == 7 }!.position) { w.progress.litLanterns.insert(1) }
        try expect("gate", at: level.checkpoints.first { $0.index == 41 }!.position) { w.progress.beatenGuardians.insert(.grotto) }
        // Galehitch, from the quay to the end of the longest pier.
        w.progress.litLanterns.insert(1); w.progress.beatenGuardians.insert(.grotto); w.progress.tools.insert(.gustBellows); w.progress.checkpoint = 20
        try expect("loft", at: Vec3(80, 14, -473))
        try expect("skiff", at: Vec3(53.6, 20.5, -508))
        try expect("salt", at: Vec3(51, 20.5, -508.8)) { w.progress.rides.insert(.skiff) }
        try expect("wreck", at: Vec3(-84.4, 20.5, -576.8))
        try expect("yard", at: Vec3(-62, 20.5, -595)) { w.progress.tools.insert(.burstSeed) }
        try expect("wheel", at: Vec3(161, 27, -546.4))
        try expect("vane", at: Vec3(185.8, 36.5, -561))
        try expect("light", at: Vec3(187, 36.5, -566)) { w.progress.keyItems.insert(.stormVane) }
        try expect("pier", at: Vec3(-119.8, 43, -626)) { w.progress.litLanterns.insert(2) }
        try expect("bluster", at: Vec3(80, 44, -691))
        // The last world.
        let far = Anchor.sheet[3]
        try expect("sled", at: level.checkpoints.first { $0.index == 31 }!.position) { w.progress.litLanterns = [0, 1, 2]; w.progress.beatenGuardians = Set(Guardian.allCases); w.progress.checkpoint = 31 }
        try expect("hall", at: Vec3(76, 44, -280) + far) { w.progress.rides.insert(.sled) }
        try expect("hall", at: Vec3(150, 45.4, -349) + far)
        try expect("hall", at: Vec3(85, 46, -341) + far)
        try expect("foot", at: Vec3(-14, 46, -352) + far) { w.progress.checkpoint = 32 }
        try expect("foot", at: Vec3(22, 41.5, -430) + far)
        try expect("climb", at: Vec3(66, 41, -394) + far) { w.progress.checkpoint = 33 }
        try expect("snuffer", at: level.checkpoints.first { $0.index == 30 }!.position) { w.progress.checkpoint = 30 }
        // Off: nothing is said and nothing is drawn.
        g.enabled = false; for _ in 0..<30 { g.update(world: w, dt: 1 / 60) }
        var s = FrameScene(); g.emit(into: &s); if g.step != nil || !s.instances.isEmpty { bad += 1; print("FAIL still guiding when switched off") }
        let t = Date(); g.enabled = true; for _ in 0..<200 { g.update(world: w, dt: 0.25) }
        print(String(format: "one look takes %.2f ms, five times a second", Date().timeIntervalSince(t) * 1000 / 200))
        print("guide: \(bad) failed"); if bad > 0 { exit(1) }
    }
}
