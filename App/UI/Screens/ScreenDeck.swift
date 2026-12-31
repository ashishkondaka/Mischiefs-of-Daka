import Observation
import SwiftUI

/// What the screens read and what they may do. The session fills one in whenever it is asked.
struct DeckSupply {
    var progress = Progress(), log = QuestLog(main: [], side: [], pages: [])
    var wardrobe = Wardrobe(), seen: Set<String> = []
    var rides: [JournalRide] = JournalRide.all(owned: [])
    var buy: (Upgrade) -> Void = { _ in }
    var dress: (Outfit, String?) -> Void = { _, _ in }     // the outfit to wear, and the key of the entry that has now been seen
    var answer: (Int) -> Void = { _ in }
    var sound: (SoundCue) -> Void = { _ in }
    func tick(_ cue: SoundCue = .uiTap) { sound(cue) }      // the small sound of a menu
    var closed: () -> Void = {}                             // the last panel has gone
}

/// Which of the large screens is up, in order, and what each remembers. The world stands still while `isUp`.
@Observable final class ScreenDeck {
    enum Panel: Equatable { case story(StoryScene), found(FoundItem), world(WorldSummary), wardrobe, journal, shop }
    struct Remark: Equatable { var text: String, mood: SpeakerMood }

    private(set) var panels: [Panel] = []
    private(set) var choice: ChoicePrompt?
    private(set) var remarks: [Remark] = []                 // Nib, passing a comment; first is on screen
    private(set) var changes = 0                            // bumps when something was bought or put on, so that the views read their values again
    var story = StoryCursor()
    var wardrobe = WardrobeCursor()
    var journal = JournalCursor()
    var shop = ShopCursor()
    var choosing = ChoiceCursor()
    var hold = HoldToSkip()

    @ObservationIgnored private var known: (items: Set<KeyItem>, pages: Set<Int>, rides: Set<Int>, beaten: Set<Guardian>)?
    @ObservationIgnored private var freed: [Guardian] = []          // beaten just now; the card waits until the scene has been played
    @ObservationIgnored private var patience: Float = 0
    @ObservationIgnored private var age: Float = 0

    var top: Panel? { panels.first }
    var isUp: Bool { top != nil || choice != nil }
    /// The renderer draws the hero instead of the world.
    var showsHero: Bool { top == .wardrobe }

    /// Where the hero in the wardrobe looks. With a pad or a keyboard, which have no hand free to turn him, he slowly shows both sides.
    func heroYaw(_ time: Float, _ device: InputDevice) -> Float { wardrobe.yaw + (device == .touch ? 0 : sin(time * 0.7) * 0.9) }

    func reset() { panels = []; choice = nil; remarks = []; known = nil; freed = []; patience = 0; hold = HoldToSkip() }

    /// Puts a screen up, or behind those already waiting.
    func show(_ p: Panel) { panels.append(p); if panels.count == 1 { opened() } }
    func openJournal(_ log: QuestLog) { journal = .opening(log); show(.journal) }
    func close(_ s: DeckSupply) { if !panels.isEmpty { panels.removeFirst(); opened() }; s.tick(.uiBack); if !isUp { s.closed() } }
    private func opened() {
        switch top { case .story: story = StoryCursor(); case .shop: shop = ShopCursor(); case .wardrobe: wardrobe = WardrobeCursor(); default: break }
    }

    // MARK: The running game

    /// Call after World.step and before the events are drained. Shows a card for whatever was found since the last call, and asks open questions. `staged` = a scene has the picture.
    func watch(_ p: Progress, rides: Set<Int> = [], staged: Bool = false, choice open: ChoicePrompt?, dt: Float) {
        if let known {
            for i in p.keyItems.subtracting(known.items).sorted(by: { $0.title < $1.title }) { show(.found(.item(i))) }
            for i in rides.subtracting(known.rides).sorted() { show(.found(.ride(i))) }
            for i in p.pages.subtracting(known.pages).sorted() { show(.found(.page(i))) }
            freed += p.beatenGuardians.subtracting(known.beaten).sorted { $0.rawValue < $1.rawValue }
        }
        if let g = freed.first, !staged, p.scenes.contains(CutsceneID.release(g).rawValue) { freed.removeFirst(); show(.world(.of(g.rawValue, p))) }
        known = (p.keyItems, p.pages, rides, p.beatenGuardians)
        patience = open == nil ? 0 : max(patience - dt, 0)
        if patience == 0, choice != open { choice = open; choosing = ChoiceCursor() }
        if let r = remarks.first { age += dt; if age > Dialogue("", r.text).seconds + 1 { remarks.removeFirst(); age = 0 } }
    }
    /// True when the deck shows this line itself: a remark of Nib's goes into his bubble, and what a card already says is not said twice.
    func takes(_ speaker: String, _ text: String, boxIsOpen: Bool) -> Bool {
        if panels.contains(where: { if case .found(let f) = $0 { f.remark == text || f.text == text } else { false } }) { return true }
        guard speaker == "Nib", !boxIsOpen else { return false }
        if !remarks.contains(where: { $0.text == text }) { if remarks.isEmpty { age = 0 }; remarks.append(Remark(text: text, mood: .calm)) }
        return true
    }
    func tell(_ s: StoryScene) { show(.story(s)) }

    /// Every frame, before World.step: whether a tap or a long press of the jump button moves the staged scene on. Outside a scene it only forgets.
    func skim(_ scene: CutsceneState?, held: Bool, dt: Float) -> HoldToSkip.Outcome {
        var h = scene == nil ? HoldToSkip() : hold
        let said = scene.map { h.update(held: held && $0.canSkip, dt: dt) } ?? .none
        if h != hold { hold = h }
        return said
    }

    // MARK: Pads and keyboards

    func handle(_ c: MenuCommand, _ s: DeckSupply) {
        switch top {
        case .story(let scene): if story.handle(c, of: scene.pages(for: s.progress).count) { close(s) } else { s.tick() }
        case .found, .world: if c == .accept || c == .back || c == .pause { close(s) }
        case .journal: if journal.handle(c, s.log) { close(s) } else { s.tick() }
        case .shop:
            switch shop.handle(c, ShopWare.all(for: s.progress), purse: s.progress.purse) { case .buy(let id): buy(id, s); case .close: close(s); case .refuse: s.tick(.denied); case .none: s.tick() }
        case .wardrobe:
            switch wardrobe.handle(c, s.wardrobe, seen: s.seen) { case .wear(let e): wear(e, s); case .reset: undress(s); case .close: close(s); case .locked: s.tick(.denied); case .none: s.tick() }
        case nil:
            guard let open = choice else { return }
            switch choosing.handle(c, options: open.options.count) { case .pick(let i): pick(i, s); case .later: later(s); case .none: s.tick() }
        }
    }

    // MARK: What the buttons do

    func buy(_ id: String, _ s: DeckSupply) { if let u = Upgrade(rawValue: id) { s.buy(u); changes += 1 } }
    func wear(_ e: WardrobeEntry, _ s: DeckSupply) { s.dress(e.outfit, e.id); s.tick(.dress); changes += 1 }
    func undress(_ s: DeckSupply) { s.dress(Outfit(), nil); s.tick(.dress); changes += 1 }
    func pick(_ i: Int, _ s: DeckSupply) { choice = nil; s.answer(i); s.tick(.uiConfirm); if !isUp { s.closed() } }
    /// The question comes back after half a minute, unless whoever asked it has been left behind.
    func later(_ s: DeckSupply) { choice = nil; patience = 30; s.tick(.uiBack); if !isUp { s.closed() } }
}

/// The screen that is up, over everything else.
struct DeckView: View {
    @Bindable var deck: ScreenDeck
    var supply: () -> DeckSupply, layout: ControlLayout, device: InputDevice

    var body: some View {
        let _ = deck.changes, s = supply()
        ZStack {
            switch deck.top {
            case .story(let scene): StoryScreen(title: scene.title, pages: scene.pages(for: s.progress), outfit: s.wardrobe.outfit, layout: layout, device: device, cursor: $deck.story, turned: { s.tick() }) { deck.close(supply()) }
            case .found(let item): FoundCard(item: item, layout: layout, device: device) { deck.close(supply()) }.id(item.id)
            case .world(let w): WorldCompleteCard(summary: w, layout: layout, device: device) { deck.close(supply()) }
            case .journal: JournalScreen(log: s.log, rides: s.rides, layout: layout, device: device, cursor: $deck.journal) { deck.close(supply()) }
            case .shop: ShopScreen(wares: ShopWare.all(for: s.progress), purse: s.progress.purse, greeting: "Mend, sharpen, improve. I do not do haircuts any more.", layout: layout, device: device, cursor: $deck.shop, buy: { deck.buy($0, supply()) }) { deck.close(supply()) }
            case .wardrobe: WardrobeScreen(wardrobe: s.wardrobe, seen: s.seen, layout: layout, device: device, cursor: $deck.wardrobe, wear: { deck.wear($0, supply()) }, reset: { deck.undress(supply()) }) { deck.close(supply()) }
            case nil: if let c = deck.choice { ChoiceCard(question: c.question.text, options: c.options, layout: layout, device: device, cursor: $deck.choosing, pick: { deck.pick($0, supply()) }, later: { deck.later(supply()) }) }
            }
        }.frame(width: layout.size.width, height: layout.size.height)
    }
}

/// The quiet parts over the running game: Nib's bubble, and what a guardian's defence still asks for. Takes no touches.
struct DeckOverlay: View {
    var deck: ScreenDeck, boss: String?, needs: [BossNeed], maxHealth: Int, boxIsOpen: Bool, layout: ControlLayout, touch = true
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if let boss, touch, !layout.isTall {
                BossHint(name: boss, needs: needs, wide: true).readable(layout, limit: 1.05).frame(width: layout.hint.width, height: layout.hint.height, alignment: .top).offset(x: layout.hint.minX, y: layout.hint.minY)
            } else if let boss {
                let ui = layout.ui, width = min(layout.isTall ? layout.safe.width * 0.85 : layout.safe.width * 0.34, 280 * ui), under = layout.safe.minY + CGFloat(68 + 31 * ((max(maxHealth, 1) - 1) / 7)) * ui
                BossHint(name: boss, needs: needs).frame(width: width, alignment: layout.mirrored ? .trailing : .leading).readable(layout, limit: 1.16)
                    .offset(x: layout.mirrored ? layout.safe.maxX - width : layout.safe.minX, y: layout.bossBar.minY > layout.safe.minY + 40 * ui ? max(under, layout.bossBar.maxY + 8) : under)
            }
            if let r = deck.remarks.first, !boxIsOpen { CompanionBubble(text: r.text, mood: r.mood, layout: layout).id(r.text).transition(.opacity) }
        }.allowsHitTesting(false).animation(.easeOut(duration: 0.25), value: deck.remarks.first)
    }
}

/// Clothes belong to the player, not to a journey: they stay when a new game begins.
struct Closet: Codable, Equatable { var wardrobe = Wardrobe(), seen: Set<String> = [] }
extension SaveStore {
    private static let closetKey = "wardrobe.v1"
    var closet: Closet {
        get { defaults.data(forKey: Self.closetKey).flatMap { try? JSONDecoder().decode(Closet.self, from: $0) } ?? Closet() }
        nonmutating set { if let d = try? JSONEncoder().encode(newValue) { defaults.set(d, forKey: Self.closetKey) } }
    }
}
