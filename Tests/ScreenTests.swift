import Foundation
import Testing
import simd

/// `#expect` cannot call something that changes a value; an argument can.
private func check(_ ok: Bool, at place: SourceLocation = #_sourceLocation) { #expect(ok, sourceLocation: place) }

/// The screens' values, without a window.
struct WardrobeTests {
    @Test func looksAreEarnedOnceAndNeverSpent() {
        var w = Wardrobe(), p = Progress()
        check(w.earn(from: p, stars: 0).isEmpty); #expect(!w.has(Cut.coat) && w.has(Cut.poncho))
        p.glimmers = 60; p.litLanterns = [0]
        check(Set(w.earn(from: p, stars: 0)) == ["Flower crown", "Long coat", "Tulip", "Jade"]); check(w.earn(from: p, stars: 0).isEmpty)
        check(w.earn(from: Progress(), stars: 0).isEmpty && w.has(Cut.coat))                      // a new game keeps them
        p.finished = true; p.glimmers = 200; p.litLanterns = [0, 1, 2, 3]; _ = w.earn(from: p, stars: 5)
        for part in WardrobePart.allCases { #expect(part.shelves(w, seen: []).allSatisfy { $0.entries.allSatisfy { $0.hint == nil } }, "\(part.title) still has something locked") }
    }
    @Test func lockedThingsSayHowTheyAreEarned() throws {
        var c = WardrobeCursor(); c.part = .clothes; for _ in 0..<2 { _ = c.handle(.right, Wardrobe(), seen: []) }
        guard case .locked(let coat) = c.handle(.accept, Wardrobe(), seen: []) else { Issue.record("the coat was free"); return }
        #expect(coat.outfit.cut == .coat && c.note == "Long coat: gather 60 glimmers")
        _ = c.handle(.right, Wardrobe(), seen: [])
        guard case .wear(let tunic) = c.handle(.accept, Wardrobe(), seen: []) else { Issue.record("the tunic was locked"); return }
        #expect(tunic.outfit.cut == .tunic && c.note == nil)
        #expect(Unlock.lantern(1).hint == "Light the lantern of \(RegionNames.title[1])")
    }
    @Test func newThingsCarryABadgeUntilTheyAreWorn() {
        var w = Wardrobe(); w.earned = [Headwear.flowerCrown.key]
        #expect(WardrobePart.hat.hasNews(w, seen: []) && !WardrobePart.hat.hasNews(w, seen: [Headwear.flowerCrown.key]) && !WardrobePart.hair.hasNews(w, seen: []))
    }
    @Test func theTallHatIsNeverWornWithTheGreenTunic() throws {
        var w = Wardrobe(); w.earned = [Headwear.stargazer.key]; w.outfit.cut = .tunic; w.outfit.dye = .moss
        let hat = try #require(WardrobePart.hat.shelves(w, seen: [])[0].entries.first { $0.id == Headwear.stargazer.key }).outfit
        #expect(hat.headwear == .stargazer && hat.cut == .jacket)
        w.outfit = hat; let tunic = try #require(WardrobePart.clothes.shelves(w, seen: [])[0].entries.first { $0.id == Cut.tunic.key }).outfit
        #expect(tunic.cut == .tunic && tunic.headwear == .acorn)
    }
    /// From every outfit, through every shelf and through a save: nobody ends up as somebody else's hero.
    @Test func noChoiceAndNoOldSaveBorrowsAnotherHero() throws {
        for h in Headwear.allCases { for c in Cut.allCases { for d in Dye.allCases {
            var o = Outfit(); o.headwear = h; o.cut = c; o.dye = d
            #expect(try !JSONDecoder().decode(Outfit.self, from: JSONEncoder().encode(o)).isBorrowed, "a save brings back \(h) \(c) \(d)")
            guard !o.isBorrowed else { continue }
            var w = Wardrobe(); w.outfit = o
            for part in WardrobePart.allCases { for shelf in part.shelves(w, seen: []) { for e in shelf.entries { #expect(!e.outfit.isBorrowed, "\(e.title) on top of \(h) \(c) \(d)") } } }
        } } }
    }
}

struct StoryScreenTests {
    @Test(arguments: [StoryScene.opening, .ending]) func everyBookCanBeReadBothWays(scene: StoryScene) {
        let n = scene.pages(for: Progress()).count; var c = StoryCursor()
        check(n > 1 && !c.handle(.left, of: n) && c.page == 0)
        for i in 1..<n { check(!c.handle(.accept, of: n)); #expect(c.page == i) }
        check(!c.handle(.left, of: n) && c.page == n - 2 && !c.forward); check(c.handle(.back, of: n))
        c.page = n - 1; check(c.handle(.accept, of: n))
    }
    @Test func aTapGoesOnAndAHoldLeaves() {
        func run(_ held: Int) -> [HoldToSkip.Outcome] { var h = HoldToSkip(); return (0..<120).map { h.update(held: $0 < held, dt: 1 / 60) }.filter { $0 != .none } }
        #expect(run(0) == [] && run(5) == [.next] && run(40) == [] && run(100) == [.skip])
    }
    @Test func aQuestionCanWait() {
        var c = ChoiceCursor()
        check(c.handle(.up, options: 2) == .none && c.focus == 1); check(c.handle(.accept, options: 2) == .pick(1)); check(c.handle(.back, options: 2) == .later)
    }
}

struct JournalAndShopTests {
    @Test func everyTabOpensAndTheListsGoRound() {
        let log = World(level: LevelData.build(), progress: Progress()).questLog; var c = JournalCursor.opening(log)
        #expect(!log.main.isEmpty && c.tab == .road)
        for t in [JournalCursor.Tab.errands, .pages, .rides, .road] { check(!c.handle(.tabRight, log)); #expect(c.tab == t && c.item == 0) }
        _ = c.handle(.tabLeft, log); check(c.count(log) == RideKind.allCases.count); _ = c.handle(.up, log); #expect(c.item == 3); check(c.handle(.back, log))
    }
    @Test func theRidesPageKnowsBestTimes() {
        let all = JournalRide.all(owned: [0], trials: [0: [.init(name: "Down to the mill", best: 41.3, par: 45)]])
        #expect(all.count == 4 && all[0].isOwned && !all[1].isOwned && all[0].trials.first?.best == 41.3)
        for r in all { #expect(!r.story.isEmpty && !r.how.isEmpty && !r.tricks.isEmpty) }
    }
    @Test func theTinkerTakesTheRightMoney() throws {
        var p = Progress(); p.glimmers = 1000
        var c = ShopCursor(); let first = ShopWare.all(for: p)[0], price = try #require(first.price)
        check(c.buy(first, purse: price - 1) == .refuse && c.buy(first, purse: price) == .buy(first.id))
        check(p.buy(try #require(Upgrade(rawValue: first.id)))); #expect(p.purse == 1000 - price && p.glimmers == 1000)       // looks are earned by what was found, not by what is left
        let seed = try #require(ShopWare.all(for: p).first { $0.id == Upgrade.seed.rawValue })
        check(seed.needs != nil && c.buy(seed, purse: 1000) == .refuse)
    }
}

struct DeckTests {
    private let nothing = DeckSupply()
    @Test func whatIsFoundGetsOneCard() {
        let d = ScreenDeck(); var p = Progress()
        d.watch(p, choice: nil, dt: 0.016); #expect(!d.isUp)                                        // a loaded save is not news
        p.keyItems = [.sunLens]; p.rides = [.bike]; d.watch(p, rides: [0], choice: nil, dt: 0.016); d.watch(p, rides: [0], choice: nil, dt: 0.016)
        #expect(d.panels == [.found(.item(.sunLens)), .found(.ride(0))])
        d.handle(.accept, nothing); d.handle(.back, nothing); #expect(!d.isUp)
    }
    @Test func theWorldCardWaitsForTheSceneToEnd() {
        let d = ScreenDeck(); var p = Progress(); let g = Guardian.allCases[0]
        d.watch(p, choice: nil, dt: 0.016); p.beatenGuardians = [g]; d.watch(p, choice: nil, dt: 0.016); #expect(!d.isUp)
        p.scenes.insert(CutsceneID.release(g).rawValue); d.watch(p, staged: true, choice: nil, dt: 0.016); #expect(!d.isUp)
        d.watch(p, choice: nil, dt: 0.016)
        guard case .world(let w) = d.top else { Issue.record("no card"); return }
        #expect(w.name == RegionNames.title[0] && w.next == 1); d.handle(.accept, nothing); d.watch(p, choice: nil, dt: 0.016); #expect(!d.isUp)
    }
    @Test func nibTalksInABubbleAndOthersInTheBox() {
        let d = ScreenDeck()
        #expect(d.takes("Nib", "Mind the edge.", boxIsOpen: false) && d.remarks.count == 1); #expect(!d.takes("Miller Tansy", "Morning.", boxIsOpen: false))
    }
    @Test func aQuestionPutOffComesBackLater() {
        let d = ScreenDeck(), q = ChoicePrompt(id: .ember, question: ChoiceID.ember.question, options: ["Pip", "The bridge"]); var answer: Int?
        var s = DeckSupply(); s.answer = { answer = $0 }
        d.watch(Progress(), choice: q, dt: 0.016); #expect(d.isUp); d.handle(.back, s); #expect(!d.isUp && answer == nil)
        d.watch(Progress(), choice: q, dt: 1); #expect(!d.isUp); d.watch(Progress(), choice: q, dt: 40); #expect(d.isUp)
        d.handle(.down, s); d.handle(.accept, s); #expect(answer == 1 && !d.isUp)
    }
}

/// The tale as the app sees it: scenes that can be left, and nothing told twice.
struct TaleTests {
    @Test func aSceneCanBeLeftAndIsNotPlayedAgain() throws {
        let level = LevelData.build(), w = World(level: level, progress: Progress()); w.cutscenes.enabled = true
        for _ in 0..<240 where w.cutscene == nil { w.step(dt: 1 / 60, input: InputState()) }
        #expect(try #require(w.cutscene).canSkip); w.skipCutscene(); w.step(dt: 1 / 60, input: InputState())
        #expect(w.cutscene == nil && w.progress.scenes.contains(CutsceneID.arrival.rawValue) && w.player.position.x.isFinite)
        let again = World(level: level, progress: try JSONDecoder().decode(Progress.self, from: JSONEncoder().encode(w.progress))); again.cutscenes.enabled = true
        for _ in 0..<240 { again.step(dt: 1 / 60, input: InputState()); #expect(again.cutscene == nil) }
    }

    @Test func adviceNamesTheButtonsInUse() {
        let lesson = "Push the pad to walk. Tap Jump at the ledge. At the gap, tap Jump, then Jump again in the air."
        #expect(InputDevice.touch.words(lesson) == lesson)
        #expect(InputDevice.keyboard.words(lesson) == "Walk with W, A, S and D. Press Jump (Space) at the ledge. At the gap, press Jump, then Jump again in the air.")
        #expect(InputDevice.pad.words("Hold Dash, or tap Ride. 90 metres from here.") == "Hold Dash (B), or press Ride (View). 90 metres from here.")
        #expect(InputDevice.keyboard.words("Hold Dash, or tap Ride. 90 metres from here.") == "Hold Dash (K), or press Ride (F). 90 metres from here.")
        #expect(InputDevice.pad.words("Listen to the four loudspeakers. Then tap them with Lantern Key in the same order.") == "Listen to the four loudspeakers. Then strike them with Lantern Key (X) in the same order.")
    }

    @Test func tricksAreNamedAndCounted() {
        var t = TrickRow()
        let seen: [(Int?, Double, Int)] = [(3, 0, 0), (4, 1, 1), (4, 2, 1), (4, 3, 0), (5, 4, 2), (5, 12, 0), (6, 13, 1), (nil, 13.1, 0), (0, 13.2, 0)]
        for (done, now, shown) in seen { let r = t.row(done: done, now: now); #expect(r == shown) }
    }
}
