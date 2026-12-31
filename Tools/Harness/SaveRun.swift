import Foundation
import simd

/// `harness saves` — an old or damaged journey still loads, and a good one comes back unchanged.
enum SaveRun {
    private static var passed = 0, failed = 0
    private static func check(_ ok: Bool, _ what: String) {
        if ok { passed += 1 } else { failed += 1; print("FAIL", what) }
    }

    static func run() -> Bool {
        passed = 0; failed = 0
        older(); unknown(); broken(); torn(); numbers()
        let level = LevelData.build()
        lanterns(level); journey(level); settings(level)
        print("saves: \(passed) passed, \(failed) failed")
        return failed == 0
    }

    private static func edited(_ p: Progress = Progress(), _ edit: (inout [String: Any]) -> Void) -> Data? {
        guard var obj = (try? JSONEncoder().encode(p)).flatMap({ try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }) else { return nil }
        edit(&obj)
        return try? JSONSerialization.data(withJSONObject: obj)
    }

    /// A save from before quests, guardians and rides.
    private static func older() {
        let bare = #"{"checkpoint":4,"maxHealth":6,"glimmers":40,"tools":[0],"litLanterns":[0],"collected":[12],"finished":false,"playTime":10}"#
        let data = Data(bare.utf8)
        check((try? JSONDecoder().decode(Progress.self, from: data)) == nil, "bare old JSON still needs a merge")
        guard let p = Progress.read(data) else { check(false, "old save loads"); return }
        check(p.checkpoint == 4 && p.maxHealth == 6 && p.glimmers == 40 && p.playTime == 10 && !p.finished, "old numbers stay: \(p.checkpoint) \(p.maxHealth) \(p.glimmers) \(p.playTime)")
        check(p.tools == [.emberToss] && p.activeTool == .emberToss && p.litLanterns == [0] && p.collected == [12], "old tools and finds stay")
        check(p.scenes.isEmpty && p.questsBegun.isEmpty && p.questsDone.isEmpty && p.rides.isEmpty && p.beatenGuardians.isEmpty && p.upgrades.isEmpty && p.rideLesson == 0 && p.spentGlimmers == 0 && p.keyItems.isEmpty, "newer fields start empty")
    }

    /// Names this version does not know are skipped. Everything else stays, including ids from a later version.
    private static func unknown() {
        var base = Progress(); base.checkpoint = 4; base.glimmers = 15; base.pages = [2, 9]; base.choices = [11, 77]; base.questsBegun = [42]
        guard let data = edited(base, {
            $0["hats"] = 3
            $0["tools"] = [0, 9, 1]
            $0["keyItems"] = ["sunLens", "magicBean", "stormVane"]
            $0["beatenGuardians"] = [0, 8]
            $0["rides"] = [0, 7]
            $0["upgrades"] = ["nonsense": 9, "staff": 1]
        }), let p = Progress.read(data) else { check(false, "unknown items load"); return }
        check(p.checkpoint == 4 && p.glimmers == 15 && p.pages == [2, 9] && p.choices == [11, 77] && p.questsBegun == [42], "known progress and future ids stay")
        check(p.tools == [.emberToss, .gustBellows] && p.activeTool == .emberToss, "unknown tool 9 is dropped, got \(p.tools)")
        check(p.keyItems == [.sunLens, .stormVane], "unknown key item is dropped, got \(p.keyItems)")
        check(p.beatenGuardians == [.meadow] && p.rides == [.bike], "unknown guardian and ride are dropped")
        check(p.upgrades == ["nonsense": 9, "staff": 1], "an upgrade this version does not sell is kept")
    }

    /// One bad value must not take the field, or the journey, with it.
    private static func broken() {
        var base = Progress(); base.keyItems = [.stormVane]; base.choices = [11, 77]; base.glimmers = 15
        guard let data = edited(base, {
            $0["checkpoint"] = "far"
            $0["glimmers"] = -4
            $0["maxHealth"] = 900
            $0["tools"] = 7
            $0["collected"] = [3, "x", 5]
            $0["finished"] = true
            $0["upgrades"] = ["staff": 2, "coat": "no"]
            $0["trials"] = ["1": 12.5, "2": "slow", "3": -2]
            $0["questsBegun"] = [0, "no", 3]
            $0["scenes"] = [1, "two", 4]
            $0["playTime"] = "soon"
            $0["spentGlimmers"] = -12
            $0["rideLesson"] = 40
            $0["litLanterns"] = [0, "lamp", 2]
            $0["pages"] = [2, 9]
        }), let p = Progress.read(data) else { check(false, "a torn field still loads"); return }
        check(p.checkpoint == 0 && p.playTime == 0 && p.tools.isEmpty && p.activeTool == nil, "a bad checkpoint, time or tool list falls back")
        check(p.glimmers == 0 && p.maxHealth == 30 && p.spentGlimmers == 0 && p.rideLesson == 3, "wild numbers come back in range")
        check(p.collected == [3, 5] && p.questsBegun == [0, 3] && p.scenes == [1, 4] && p.litLanterns == [0, 2], "one bad list entry is skipped")
        check(p.upgrades == ["staff": 2], "one bad upgrade is skipped, got \(p.upgrades)")
        check(p.trials == [1: 12.5, 3: 0], "one bad time is skipped and a negative time comes back, got \(p.trials)")
        check(p.finished && p.keyItems == [.stormVane] && p.choices == [11, 77] && p.pages == [2, 9], "the fields that were fine stay")
    }

    private static func torn() {
        for text in ["", "{", "[]", "{}", "null", "7", "{\"checkpoint\": 3", "   ", "true"] {
            check(Progress.read(Data(text.utf8)) == nil, "no save from \(text.isEmpty ? "empty" : text)")
        }
        check(Progress.read(Data([0xff, 0xfe, 0x00])) == nil, "no save from junk bytes")
    }

    private static func numbers() {
        var p = Progress()
        p.checkpoint = -8; p.maxHealth = 1; p.glimmers = -4; p.playTime = -3; p.spentGlimmers = -20; p.rideLesson = 40
        p.upgrades = ["staff": -2, "nonsense": 9]; p.trials = [4: -6, 5: 12.5]
        guard let data = try? JSONEncoder().encode(p), let q = Progress.read(data) else { check(false, "out of range numbers load"); return }
        check(q.checkpoint == 0 && q.maxHealth == Progress().maxHealth && q.glimmers == 0 && q.playTime == 0, "checkpoint, hearts, glimmers and time come back")
        check(q.spentGlimmers == 0 && q.rideLesson == 3, "a negative purse and a wild lesson come back, spent \(q.spentGlimmers) lesson \(q.rideLesson)")
        check(q.upgrades == ["staff": 0, "nonsense": 9], "a negative level comes back and an unknown upgrade stays, got \(q.upgrades)")
        check(q.trials == [4: 0, 5: 12.5], "a negative time comes back and a real one stays, got \(q.trials)")
        guard let huge = edited(p, { $0["maxHealth"] = 900; $0["playTime"] = 1e40; $0["glimmers"] = 10.9 }), let h = Progress.read(huge) else { check(false, "huge numbers load"); return }
        check(h.maxHealth == 30 && h.playTime == 0 && h.glimmers == 10, "a huge heart count, an endless time and a fractional glimmer come back")
    }

    /// An id this version never wrote must not count as every gate already open.
    private static func lanterns(_ level: LevelData) {
        var odd = Progress(); odd.litLanterns = [99]
        let w = World(level: level, progress: odd)
        check(w.progress.litLanterns.contains(99), "an unknown lantern is kept")
        check(w.progress.beatenGuardians.isEmpty && w.progress.keyItems.isEmpty && w.progress.rides.isEmpty, "an unknown lantern opens nothing, got \(w.progress.beatenGuardians) \(w.progress.keyItems) \(w.progress.rides)")
        check(!w.progress.scenes.contains(CutsceneID.arrival.rawValue), "an unknown lantern does not skip the opening")
        var mix = Progress(); mix.litLanterns = [0, 1, 99]
        let v = World(level: level, progress: mix)
        check(v.progress.beatenGuardians == [.meadow] && v.progress.litLanterns == [0, 1, 99], "lanterns 0 and 1 still mean only the meadow, with 99 kept")
    }

    /// Every lamp post, each guardian beaten and not, each tool and each quest state.
    private static func journey(_ level: LevelData) {
        let quests = QuestID.allCases, tools = ToolKind.allCases
        check(!level.checkpoints.isEmpty, "the world has lamp posts")
        for (i, cp) in level.checkpoints.enumerated() {
            for beat in [false, true] {
                var p = Progress()
                p.checkpoint = cp.index
                p.litLanterns = Set(0..<cp.region)
                p.maxHealth = 6; p.glimmers = 40; p.playTime = 12; p.spentGlimmers = 15
                switch i % 4 {
                case 0: p.tools = []
                case 1: p.tools = [tools[i % tools.count]]
                default: p.tools = Set(tools)
                }
                p.activeTool = p.tools.min { $0.rawValue < $1.rawValue }
                for (q, id) in quests.enumerated() {
                    switch (q + i + (beat ? 1 : 0)) % 3 {
                    case 1: p.questsBegun.insert(id.rawValue)
                    case 2: p.questsBegun.insert(id.rawValue); p.questsDone.insert(id.rawValue)
                    default: break
                    }
                }
                p.questsBegun.insert(42)
                p.questMarks = [QuestID.spectacles.rawValue * 100 + (i % 5), 9999]
                p.pages = [1, 99]; p.choices = [ChoiceID.ember.rawValue * 10 + 1, 77]; p.scenes = [1, 500]
                p.keyItems = [.sunLens]; p.collected = [12, 4000]
                p.upgrades = [Upgrade.staff.rawValue: 2, "nonsense": 9]
                p.trials = [0: 21.5, 980: 40]; p.rideLesson = beat ? 3 : 1
                p.rides = i % 2 == 0 ? Set(RideKind.allCases) : []
                if beat { p.beatenGuardians = Set(Guardian.allCases) }
                let name = "post \(cp.index) region \(cp.region) \(beat ? "beaten" : "ahead")"
                guard let data = try? JSONEncoder().encode(p), let back = Progress.read(data) else { check(false, "\(name) encodes"); continue }
                check(back == p, "\(name) round trips")
                let w = World(level: level, progress: back)
                guard let again = (try? JSONEncoder().encode(w.progress)).flatMap(Progress.read) else { check(false, "\(name) saves after load"); continue }
                check(again == w.progress, "\(name) is stable once loaded")
                check(simd_distance(w.player.position, cp.position) < 1.5, "\(name) starts at the post")
                check(w.progress.questsBegun == p.questsBegun && w.progress.questsDone == p.questsDone && w.progress.questMarks == p.questMarks, "\(name) keeps quests")
                check(w.progress.tools == p.tools && w.progress.activeTool == p.activeTool && w.progress.pages == p.pages && w.progress.choices == p.choices, "\(name) keeps tools and choices")
                check(w.progress.upgrades == p.upgrades && w.progress.trials == p.trials && w.progress.rideLesson == p.rideLesson, "\(name) keeps the shop and the times")
                let early = Set(Guardian.allCases.filter { $0.rawValue < cp.region })
                check(w.progress.beatenGuardians == (beat ? Set(Guardian.allCases) : early), "\(name) guardians \(w.progress.beatenGuardians)")
                let items = p.keyItems.union(w.progress.beatenGuardians.reduce(into: Set<KeyItem>()) { $0.formUnion($1.needs) })
                check(w.progress.keyItems == items, "\(name) key items")
                check(w.progress.rides.isSuperset(of: p.rides.union(RideKind.allCases.filter { $0.rawValue < cp.region })), "\(name) rides")
                check(w.progress.scenes.isSuperset(of: p.scenes) && !w.progress.scenes.contains(CutsceneID.ending.rawValue), "\(name) scenes")
                check(w.phase == .playing && w.player.position.x.isFinite, "\(name) is in play")
                var moved = false
                for dir in [Vec2(0, 1), Vec2(1, 0), Vec2(-1, 0), Vec2(0, -1)] {
                    let at = w.player.position
                    var input = InputState(); input.move = dir
                    for _ in 0..<30 { w.step(dt: 1 / 60, input: input) }
                    if simd_distance(w.player.position, at) > 0.35, w.player.position.x.isFinite { moved = true; break }
                }
                check(moved && w.phase == .playing, "\(name) can be walked, phase \(w.phase) at \(w.player.position)")
            }
        }
        var gone = Progress(); gone.checkpoint = 9999; gone.tools = [.emberToss]; gone.activeTool = .emberToss
        let w = World(level: level, progress: gone)
        check(w.phase == .playing && w.player.position.x.isFinite, "a missing lamp post still starts")
        var input = InputState(); input.move = Vec2(0, 1)
        let at = w.player.position
        for _ in 0..<30 { w.step(dt: 1 / 60, input: input) }
        check(simd_distance(w.player.position, at) > 0.35 && w.player.position.x.isFinite, "and can be walked")
    }

    /// Hour, ray tracing and the camera, which is as far as the settings live in the engine.
    private static func settings(_ level: LevelData) {
        for mode in RayTracing.allCases {
            guard let data = try? JSONEncoder().encode(mode), let back = try? JSONDecoder().decode(RayTracing.self, from: data) else { check(false, "ray tracing encodes"); continue }
            check(back == mode, "ray tracing \(mode.rawValue) round trips")
        }
        check((try? JSONDecoder().decode(RayTracing.self, from: Data(#""everywhere""#.utf8))) == nil, "an unknown ray tracing value is refused by the enum")
        for style in CameraStyle.allCases {
            guard let data = try? JSONEncoder().encode(style), let back = try? JSONDecoder().decode(CameraStyle.self, from: data) else { check(false, "camera encodes"); continue }
            check(back == style, "camera \(style.rawValue) round trips")
        }
        check(DayClock.wrapped(25) == 1 && DayClock.wrapped(-1) == 23 && DayClock.wrapped(24) == 0 && DayClock.wrapped(19.3) == 19.3, "hours wrap into the day")
        var clock = DayClock()
        clock.restore(25); check(abs(clock.hour - 1) < 0.001 && clock.time == .night, "25:00 restores as 1:00")
        clock.restore(nil); check(clock.time == .story, "no hour is the tale's light")
        clock.restore(.infinity); check(clock.time == .story, "an endless hour is the tale's light")
        clock.restore(19.3); check(clock.time == .dusk && abs(clock.hour - 19.3) < 0.001, "dusk restores")
        let w = World(level: level, progress: Progress())
        w.restore(hour: 25); check(abs(w.daytime.hour - 1) < 0.02 && w.daytime.time == .night, "a world remembers 25:00 as 1:00")
        w.restore(hour: nil); check(w.daytime.time == .story, "a world with no hour uses the tale's light")
        w.restore(hour: .nan); check(w.daytime.time == .story, "a world ignores a bad hour")
    }
}
