import Foundation
import Testing
import simd

/// A journey on disk: old files, damaged files, and a full round trip. One case per behaviour.
struct SaveTests {
    private func edited(_ p: Progress = Progress(), _ edit: (inout [String: Any]) -> Void) throws -> Data {
        var obj = try #require((try? JSONEncoder().encode(p)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] })
        edit(&obj)
        return try #require(try? JSONSerialization.data(withJSONObject: obj))
    }
    private func load(_ data: Data) throws -> Progress {
        let p = try #require(Progress.read(data))
        #expect(SaveStore.readProgress(data) == p)
        return p
    }

    @Test func anOlderSaveKeepsSensibleDefaults() throws {
        let data = Data(#"{"checkpoint":4,"maxHealth":6,"glimmers":40,"tools":[0],"litLanterns":[0],"collected":[12],"finished":false,"playTime":10}"#.utf8)
        #expect((try? JSONDecoder().decode(Progress.self, from: data)) == nil)
        let p = try load(data)
        #expect(p.checkpoint == 4 && p.maxHealth == 6 && p.glimmers == 40 && p.playTime == 10 && !p.finished)
        #expect(p.tools == [.emberToss] && p.activeTool == .emberToss && p.litLanterns == [0] && p.collected == [12])
        #expect(p.scenes.isEmpty && p.questsBegun.isEmpty && p.questsDone.isEmpty && p.rides.isEmpty && p.beatenGuardians.isEmpty && p.upgrades.isEmpty && p.rideLesson == 0 && p.spentGlimmers == 0 && p.keyItems.isEmpty)
    }

    @Test func unknownFieldsAndItemsAreIgnored() throws {
        var base = Progress(); base.checkpoint = 4; base.glimmers = 15; base.pages = [2, 9]; base.choices = [11, 77]; base.questsBegun = [42]
        let p = try load(try edited(base) {
            $0["hats"] = 3
            $0["tools"] = [0, 9, 1]
            $0["keyItems"] = ["sunLens", "magicBean", "stormVane"]
            $0["beatenGuardians"] = [0, 8]
            $0["rides"] = [0, 7]
            $0["upgrades"] = ["nonsense": 9, "staff": 1]
        })
        #expect(p.checkpoint == 4 && p.glimmers == 15 && p.pages == [2, 9] && p.choices == [11, 77] && p.questsBegun == [42])
        #expect(p.tools == [.emberToss, .gustBellows] && p.activeTool == .emberToss)
        #expect(p.keyItems == [.sunLens, .stormVane] && p.beatenGuardians == [.meadow] && p.rides == [.bike])
        #expect(p.upgrades == ["nonsense": 9, "staff": 1])
    }

    @Test func oneBrokenEntryDoesNotCostTheOthers() throws {
        var base = Progress(); base.keyItems = [.stormVane]; base.choices = [11, 77]
        let p = try load(try edited(base) {
            $0["checkpoint"] = "far"; $0["glimmers"] = -4; $0["maxHealth"] = 900; $0["tools"] = 7
            $0["collected"] = [3, "x", 5]; $0["finished"] = true
            $0["upgrades"] = ["staff": 2, "coat": "no"]
            $0["trials"] = ["1": 12.5, "2": "slow", "3": -2]
            $0["questsBegun"] = [0, "no", 3]; $0["scenes"] = [1, "two", 4]
            $0["playTime"] = "soon"; $0["spentGlimmers"] = -12; $0["rideLesson"] = 40
            $0["litLanterns"] = [0, "lamp", 2]; $0["pages"] = [2, 9]
        })
        #expect(p.checkpoint == 0 && p.playTime == 0 && p.tools.isEmpty && p.activeTool == nil)
        #expect(p.glimmers == 0 && p.maxHealth == 30 && p.spentGlimmers == 0 && p.rideLesson == 3)
        #expect(p.collected == [3, 5] && p.questsBegun == [0, 3] && p.scenes == [1, 4] && p.litLanterns == [0, 2])
        #expect(p.upgrades == ["staff": 2] && p.trials == [1: 12.5, 3: 0])
        #expect(p.finished && p.keyItems == [.stormVane] && p.choices == [11, 77] && p.pages == [2, 9])
    }

    @Test(arguments: ["", "{", "[]", "{}", "null", "7", "{\"checkpoint\": 3", "   ", "true"])
    func aCutOffOrEmptyFileIsNoSave(text: String) {
        #expect(Progress.read(Data(text.utf8)) == nil)
        #expect(SaveStore.readProgress(Data(text.utf8)) == nil)
    }

    @Test func junkBytesAreNoSave() {
        let data = Data([0xff, 0xfe, 0x00])
        #expect(Progress.read(data) == nil && SaveStore.readProgress(data) == nil)
    }

    @Test func numbersOutOfRangeAreBroughtBack() throws {
        var p = Progress()
        p.checkpoint = -8; p.maxHealth = 1; p.glimmers = -4; p.playTime = -3; p.spentGlimmers = -20; p.rideLesson = 40
        p.upgrades = ["staff": -2, "nonsense": 9]; p.trials = [4: -6, 5: 12.5]
        let q = try load(try JSONEncoder().encode(p))
        #expect(q.checkpoint == 0 && q.maxHealth == Progress().maxHealth && q.glimmers == 0 && q.playTime == 0)
        #expect(q.spentGlimmers == 0 && q.rideLesson == 3)
        #expect(q.upgrades == ["staff": 0, "nonsense": 9] && q.trials == [4: 0, 5: 12.5])
        let h = try load(try edited(p) { $0["maxHealth"] = 900; $0["playTime"] = 1e40; $0["glimmers"] = 10.9 })
        #expect(h.maxHealth == 30 && h.playTime == 0 && h.glimmers == 10)
    }

    @Test func everyCheckpointRoundTripsAndCanBeWalked() throws {
        let level = LevelData.build(), quests = QuestID.allCases, tools = ToolKind.allCases
        #expect(!level.checkpoints.isEmpty)
        var odd = Progress(); odd.litLanterns = [99]
        let unknown = World(level: level, progress: odd)
        #expect(unknown.progress.litLanterns.contains(99))
        #expect(unknown.progress.beatenGuardians.isEmpty && unknown.progress.keyItems.isEmpty && unknown.progress.rides.isEmpty)
        #expect(!unknown.progress.scenes.contains(CutsceneID.arrival.rawValue))
        var mix = Progress(); mix.litLanterns = [0, 1, 99]
        #expect(World(level: level, progress: mix).progress.beatenGuardians == [.meadow])
        for (i, cp) in level.checkpoints.enumerated() {
            for beat in [false, true] {
                var p = Progress()
                p.checkpoint = cp.index; p.litLanterns = Set(0..<cp.region); p.maxHealth = 6; p.glimmers = 40; p.playTime = 12; p.spentGlimmers = 15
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
                let data = try JSONEncoder().encode(p), back = try load(data)
                #expect(back == p)
                let w = World(level: level, progress: back)
                #expect(try load(try JSONEncoder().encode(w.progress)) == w.progress)
                #expect(simd_distance(w.player.position, cp.position) < 1.5)
                #expect(w.progress.questsBegun == p.questsBegun && w.progress.questsDone == p.questsDone && w.progress.questMarks == p.questMarks)
                #expect(w.progress.tools == p.tools && w.progress.activeTool == p.activeTool && w.progress.pages == p.pages && w.progress.choices == p.choices)
                #expect(w.progress.upgrades == p.upgrades && w.progress.trials == p.trials && w.progress.rideLesson == p.rideLesson)
                let early = Set(Guardian.allCases.filter { $0.rawValue < cp.region })
                #expect(w.progress.beatenGuardians == (beat ? Set(Guardian.allCases) : early))
                let items = p.keyItems.union(w.progress.beatenGuardians.reduce(into: Set<KeyItem>()) { $0.formUnion($1.needs) })
                #expect(w.progress.keyItems == items)
                #expect(w.progress.rides.isSuperset(of: p.rides.union(RideKind.allCases.filter { $0.rawValue < cp.region })))
                #expect(w.progress.scenes.isSuperset(of: p.scenes) && !w.progress.scenes.contains(CutsceneID.ending.rawValue))
                #expect(w.phase == .playing && w.player.position.x.isFinite)
                var moved = false
                for dir in [Vec2(0, 1), Vec2(1, 0), Vec2(-1, 0), Vec2(0, -1)] {
                    let at = w.player.position
                    var input = InputState(); input.move = dir
                    for _ in 0..<30 { w.step(dt: 1 / 60, input: input) }
                    if simd_distance(w.player.position, at) > 0.35, w.player.position.x.isFinite { moved = true; break }
                }
                #expect(moved && w.phase == .playing)
            }
        }
        var gone = Progress(); gone.checkpoint = 9999; gone.tools = [.emberToss]; gone.activeTool = .emberToss
        let w = World(level: level, progress: gone)
        #expect(w.phase == .playing && w.player.position.x.isFinite)
        var input = InputState(); input.move = Vec2(0, 1)
        let at = w.player.position
        for _ in 0..<30 { w.step(dt: 1 / 60, input: input) }
        #expect(simd_distance(w.player.position, at) > 0.35 && w.player.position.x.isFinite)
    }

    @Test func settingsSurvive() throws {
        var s = GameSettings(); s.hour = 19.3; s.rayTracing = .full; s.sensitivity = 1.4; s.invertY = true; s.calmCamera = true
        s.cameraStyle = .classic; s.controlSize = 1.2; s.controlOpacity = 0.4; s.mirrored = true; s.haptics = false; s.guide = false
        #expect(try JSONDecoder().decode(GameSettings.self, from: JSONEncoder().encode(s)) == s)
        let old = try JSONDecoder().decode(GameSettings.self, from: Data(#"{"music":0.4,"mirrored":true,"invertY":true}"#.utf8))
        #expect(old.hour == nil && old.rayTracing == .scenes && old.cameraStyle == .automatic && old.mirrored && old.invertY && old.music != GameSettings().music)
        let wild = try JSONDecoder().decode(GameSettings.self, from: Data(#"{"hour":25,"rayTracing":"everywhere","sensitivity":9,"invertY":true,"calmCamera":true,"cameraStyle":"shoulder","controlSize":0.1,"controlOpacity":4,"mirrored":true}"#.utf8))
        #expect(wild.hour == 1 && wild.rayTracing == .scenes && wild.sensitivity == 2 && wild.cameraStyle == .automatic)
        #expect(wild.invertY && wild.calmCamera && wild.mirrored && wild.controlSize == 0.75 && wild.controlOpacity == 1)
        #expect(try JSONDecoder().decode(GameSettings.self, from: Data(#"{"hour":-1}"#.utf8)).hour == 23)
        #expect(DayClock.wrapped(25) == 1 && DayClock.wrapped(-1) == 23 && DayClock.wrapped(24) == 0)
        for mode in RayTracing.allCases { #expect(try JSONDecoder().decode(RayTracing.self, from: JSONEncoder().encode(mode)) == mode) }
        for style in CameraStyle.allCases { #expect(try JSONDecoder().decode(CameraStyle.self, from: JSONEncoder().encode(style)) == style) }
        var clock = DayClock(); clock.restore(25); #expect(abs(clock.hour - 1) < 0.001 && clock.time == .night)
        clock.restore(nil); #expect(clock.time == .story)
        clock.restore(.infinity); #expect(clock.time == .story)
        let name = "tumblewick.tests.\(UUID())", store = SaveStore(defaults: try #require(UserDefaults(suiteName: name)))
        defer { UserDefaults.standard.removePersistentDomain(forName: name) }
        store.settings = s
        #expect(store.settings == s)
    }
}
