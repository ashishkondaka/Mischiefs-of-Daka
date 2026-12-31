import Foundation
import simd

/// What happens in a view: the journey so far, which buttons are pressed, and when the moment has come.
enum Direction {
    typealias Drive = (World, Float) -> InputState
    typealias Moment = (World, Float) -> Bool

    static func of(_ v: View3D, level: LevelData) -> (World, Drive, Moment) {
        let seconds = v.number("secs", 2.5), late: Moment = { _, t in t >= seconds }, still: Drive = { _, _ in InputState() }
        switch v["do"] {
        case "ride": return ride(v, level, late)
        case "fight": return fight(v, level)
        case "guardian": return guardian(v, level)
        case "boss": return snuffer(v, level)
        case "scene":
            let w = World(level: level, progress: { var p = journey(Int(v.number("region", 0))); p.scenes = []; return p }()); place(w, v); w.cutscenes.enabled = true
            return (w, still, late)
        default:                                                              // stand, or walk and run: move=x,y as the thumb pushes, relative to the view
            let w = World(level: level, progress: journey(w0: v)); place(w, v); let m = v.numbers("move"), act = v["press"], from = v.number("from", 0.8), at = v.number("pressat", seconds - 0.2)
            return (w, { _, t in
                var i = InputState(); if m.count > 1, t > from { i.move = Vec2(m[0], m[1]) }
                let now = t >= at && t < at + 0.017
                switch act { case "jump": i.jumpPressed = now; i.jumpHeld = t >= at; case "attack": i.attackPressed = now; case "charge": i.attackPressed = now; i.attackHeld = t >= at; case "dash": i.dashPressed = now; default: break }
                return i
            }, late)
        }
    }

    /// Somebody who has come as far as this world, on a good day.
    static func journey(_ region: Int) -> Progress {
        var p = Progress(); p.tools = Set(ToolKind.allCases.prefix(max(region, 1))); p.activeTool = .emberToss; p.litLanterns = Set(0..<region); p.beatenGuardians = Set(Guardian.allCases.prefix(region)); p.maxHealth = 5 + min(region, 2)
        p.rides = Set(RideKind.allCases.prefix(region + 1)); p.rideLesson = 3; p.scenes = Set(CutsceneID.allCases.map(\.rawValue)); p.glimmers = [64, 171, 292, 408][min(region, 3)]
        return p
    }
    private static func journey(w0 v: View3D) -> Progress { var p = journey(Int(v.number("region", 0))); if v["afoot"] != nil { p.rides = [] }; return p }

    private static func place(_ w: World, _ v: View3D) {
        let at = v.numbers("at"); var spot = w.player.position, yaw = w.player.yaw
        if let n = v.numbers("cp").first, let c = w.level.checkpoints.first(where: { $0.index == Int(n) }) { spot = c.position; yaw = c.yaw }
        if at.count > 2 { spot = Vec3(at[0], at[1], at[2]) }
        w.player.teleport(to: spot, yaw: v.numbers("yaw").first ?? yaw); w.camera.snap(behind: w.player)
    }
    static func steer(_ w: World, _ d: Vec3, _ i: inout InputState) { let y = w.camera.yaw; i.move = Vec2(simd_dot(d, yawRight(y)), simd_dot(d, yawForward(y))) }

    /// Along one of the level's own roads: road=<n> start=<share of the way>, boosting now and then.
    private static func ride(_ v: View3D, _ level: LevelData, _ late: @escaping Moment) -> (World, Drive, Moment) {
        let line = level.rides.roads[Int(v.number("road", 0))].line, first = max(1, min(Int(v.number("start", 0) * Float(line.count)), line.count - 6)), back = v["back"] != nil
        let way = back ? Array(line[..<(line.count - first)].reversed()) : Array(line[first...])
        let region = Int(v.number("region", 0)), w = World(level: level, progress: journey(region)); w.cutscenes.enabled = false
        w.player.teleport(to: way[0], yaw: yawOf(way[2] - way[0])); w.camera.snap(behind: w.player)
        var k = 2; let hop = v.numbers("hop").first, boost = v.numbers("boost").first
        return (w, { w, t in
            var i = InputState(); let at = w.player.position; while k < way.count - 1, (way[k] - at).flat.length < 8 { k += 1 }
            if t > 0.35 { steer(w, (way[k] - at).flat.unit, &i) }; i.ridePressed = t >= 0.166 && t < 0.18
            if let hop { i.jumpPressed = t >= hop && t < hop + 0.017; i.jumpHeld = t >= hop && t < hop + 0.4 }; if let boost { i.dashPressed = t >= boost && t < boost + 0.017 }
            return i
        }, late)
    }

    /// One of the level's own foes, fought by the pilot of the harness: foe=<id> move=<name of the blow> phase=<0...1> nth=<which one>.
    private static func fight(_ v: View3D, _ level: LevelData) -> (World, Drive, Moment) {
        let region = Int(v.number("region", 0)), w = World(level: level, progress: journey(region)), b = FightPilot(w, seed: UInt64(v.number("seed", 1)), skill: .expert); w.cutscenes.enabled = false
        let foe = w.enemies.enemies.first { $0.id == Int(v.number("foe", 0)) }, home = foe?.position ?? w.player.position, off = v.number("side", 0)
        w.player.teleport(to: home + yawForward(off) * v.number("away", 5) + Vec3(0, 0.6, 0), yaw: wrapAngle(off + .pi)); w.camera.snap(behind: w.player)
        b.style = .staff
        var seen = 0, serial = -1; let nth = Int(v.number("nth", 1)), kind = v["blow"], phase = v.number("phase", 0.4)
        return (w, { w, t in t < 0.5 ? InputState() : b.threat().map(b.fight) ?? InputState() }, { w, _ in
            let a = w.player.action
            guard a.serial != serial, a.phase >= phase, a.move != .none, kind == nil || "\(a.move)" == kind, a.struck || phase < a.strikeAt else { return false }
            serial = a.serial; seen += 1; return seen >= nth
        })
    }

    /// A gate guardian, met with everything it asks for: who=<0...2> act=<name> time=<seconds into it> phase=<n>.
    private static func guardian(_ v: View3D, _ level: LevelData) -> (World, Drive, Moment) {
        let who = Guardian(rawValue: Int(v.number("who", 0))) ?? .meadow, r = who.rawValue
        var p = journey(r); p.litLanterns.insert(r); p.tools = Set(ToolKind.allCases.prefix(r + 1)); p.checkpoint = level.checkpoints.filter { $0.region == r }.map(\.index).max() ?? 0
        let w = World(level: level, progress: p), g = w.enemies.guardians[r], b = FightPilot(w, seed: UInt64(v.number("seed", 3)), skill: .expert); w.cutscenes.enabled = false
        let n = level.path.indices.min { simd_distance(level.path[$0].position, g.gate) < simd_distance(level.path[$1].position, g.gate) } ?? 0, start = level.path[...n].lastIndex { simd_distance($0.position, g.gate) > 13 } ?? n
        w.player.teleport(to: level.path[start].position + Vec3(0, 0.05, 0), yaw: yawOf(g.gate - level.path[start].position)); w.camera.snap(behind: w.player); b.prepare(for: who)
        let act = v["act"], time = v.number("time", 0.5), phase = Int(v.number("phase", 1)), blow = v["blow"], open = v["open"] != nil
        return (w, { w, _ in g.engaged ? b.battle(g) : approach(w, g.gate) }, { w, _ in
            g.engaged && g.phase >= phase && (act == nil || "\(g.act)" == act) && g.time >= time && (!open || g.isOpen) && (blow == nil || w.player.action.move != .none && w.player.action.phase > 0.35 && w.player.action.struck)
        })
    }
    private static func approach(_ w: World, _ goal: Vec3) -> InputState { var i = InputState(); let d = (goal - w.player.position).flat; if d.length > 2 { steer(w, d.unit, &i) }; return i }

    /// The Snuffer in the Skyhearth.
    private static func snuffer(_ v: View3D, _ level: LevelData) -> (World, Drive, Moment) {
        let w = World(level: level, progress: { var p = journey(3); p.checkpoint = level.checkpoints.filter { $0.region == 3 }.map(\.index).max() ?? 0; return p }()), b = FightPilot(w, seed: UInt64(v.number("seed", 3)), skill: .expert); w.cutscenes.enabled = false
        w.player.teleport(to: Anchor.hearthCenter + Vec3(0, 0.05, 14), yaw: 0); w.camera.snap(behind: w.player)
        let act = v["act"], time = v.number("time", 0.5), phase = Int(v.number("phase", 1))
        return (w, { w, _ in w.enemies.boss.map { $0.act == .dormant || $0.act == .gone || w.player.controlLocked ? InputState() : b.duel($0) } ?? InputState() }, { w, _ in
            w.enemies.boss.map { $0.phase >= phase && (act == nil || "\($0.act)" == act) && $0.time >= time } ?? false
        })
    }
}
