import Foundation

// What the screens remember and how they answer a pad or a keyboard. Plain values: the session keeps one of each and passes MenuCommands on.

// MARK: Wardrobe

struct WardrobeEntry: Identifiable, Equatable {
    var id: String, title: String, emblem: Emblem
    var hint: String?                       // how to earn it; nil once it is Daka's
    var isWorn: Bool, isNew: Bool
    var outfit: Outfit                      // the outfit with this put on
}
struct WardrobeShelf: Identifiable, Equatable { var title: String, entries: [WardrobeEntry]; var id: String { title } }

enum WardrobePart: Int, CaseIterable {
    case hat, hair, face, clothes, scarf, lantern
    var title: String { ["Hat", "Hair", "Face", "Clothes", "Scarf", "Lantern"][rawValue] }
    /// The lens moves in for everything above the collar.
    var closeUp: Bool { rawValue < 3 }

    func shelves(_ w: Wardrobe, seen: Set<String>) -> [WardrobeShelf] {
        let o = w.outfit
        func shelf<O: WardrobeOption>(_ title: String, _ key: WritableKeyPath<Outfit, O>, _ emblem: (O) -> Emblem) -> WardrobeShelf {
            WardrobeShelf(title: title, entries: O.allCases.map { c in
                var worn = o; worn[keyPath: key] = c; worn.settle(keepingHat: O.self == Headwear.self); let has = w.has(c)
                return WardrobeEntry(id: c.key, title: c.title, emblem: emblem(c), hint: has ? nil : c.unlock.hint, isWorn: o[keyPath: key] == c, isNew: has && c.unlock != .free && !seen.contains(c.key), outfit: worn)
            })
        }
        switch self {
        case .hat: return [shelf("Headwear", \.headwear) { .headwear($0, o.hairColour) }]
        case .hair: return [shelf("Style", \.hair) { .hair($0, o.hairColour) }, shelf("Colour", \.hairColour) { .hairColour($0) }]
        case .face: return [shelf("Skin", \.skin) { .skin($0) }, shelf("Eyes", \.eyes) { .eyes($0) }]
        case .clothes: return [shelf("Cut", \.cut) { .cut($0, o.dye) }, shelf("Dye", \.dye) { .dye($0) }]
        case .scarf:
            let glow = [true, false].map { on in var worn = o; worn.scarfGlows = on; return WardrobeEntry(id: "scarfGlow.\(on)", title: on ? "Glowing" : "At rest", emblem: .scarfGlow(on), hint: nil, isWorn: o.scarfGlows == on, isNew: false, outfit: worn) }
            return [shelf("Pattern", \.scarfPattern) { .scarf($0, o.scarfColour) }, shelf("Colour", \.scarfColour) { .scarfColour($0) }, WardrobeShelf(title: "Glow", entries: glow)]
        case .lantern: return [shelf("Shape", \.lantern) { .lantern($0, o.flame) }, shelf("Flame", \.flame) { .flame($0) }]
        }
    }
    func hasNews(_ w: Wardrobe, seen: Set<String>) -> Bool { shelves(w, seen: seen).contains { $0.entries.contains(where: \.isNew) } }
}

extension Outfit {
    /// Some clothes do not go together (`isBorrowed`): the newest choice stays, and the hat or the tunic gives way.
    fileprivate mutating func settle(keepingHat: Bool) {
        guard isBorrowed else { return }
        if keepingHat { cut = .jacket } else { headwear = .acorn }
    }
}

struct WardrobeCursor: Equatable {
    enum Request: Equatable { case none, wear(WardrobeEntry), locked(WardrobeEntry), reset, close }
    var part = WardrobePart.hat { didSet { if part != oldValue { shelf = 0; item = 0; note = nil } } }
    var shelf = 0, item = 0                 // shelf == shelves.count is the reset ribbon
    var yaw: Float = 0                      // how far the hero has been turned, for HeroPreview
    var note: String?                       // what the last touched locked entry asks for

    /// Entry in hand, for pads and keyboards.
    func entry(in shelves: [WardrobeShelf]) -> WardrobeEntry? { shelves.indices.contains(shelf) && shelves[shelf].entries.indices.contains(item) ? shelves[shelf].entries[item] : nil }

    /// A tap or the accept button. Wear it, or say how it is earned.
    mutating func choose(_ e: WardrobeEntry) -> Request {
        if let hint = e.hint { note = "\(e.title): \(hint.prefix(1).lowercased() + hint.dropFirst())"; return .locked(e) }
        note = nil; return .wear(e)
    }
    mutating func handle(_ c: MenuCommand, _ wardrobe: Wardrobe, seen: Set<String>) -> Request {
        let shelves = part.shelves(wardrobe, seen: seen), parts = WardrobePart.allCases
        switch c {
        case .up, .down: shelf = min(max(shelf + (c == .up ? -1 : 1), 0), shelves.count); item = min(item, max((shelves.indices.contains(shelf) ? shelves[shelf].entries.count : 1) - 1, 0))
        case .left, .right: if shelves.indices.contains(shelf) { let n = shelves[shelf].entries.count; item = (item + (c == .left ? n - 1 : 1)) % n }
        case .tabLeft: part = parts[(part.rawValue + parts.count - 1) % parts.count]
        case .tabRight: part = parts[(part.rawValue + 1) % parts.count]
        case .accept: if shelf == shelves.count { note = nil; return .reset }; if let e = entry(in: shelves) { return choose(e) }
        case .back, .pause: return .close
        }
        return .none
    }
}

// MARK: Story

struct StoryCursor: Equatable {
    var page = 0, forward = true
    /// Turns the page. Returns true when the book is closed: after the last page, or on Skip.
    mutating func turn(_ step: Int, of count: Int) -> Bool {
        if page + step >= count { return true }
        forward = step > 0; page = max(page + step, 0); return false
    }
    mutating func handle(_ c: MenuCommand, of count: Int) -> Bool {
        switch c {
        case .right, .accept, .tabRight, .down: turn(1, of: count)
        case .left, .tabLeft, .up: turn(-1, of: count)
        case .back, .pause: true
        }
    }
}

// MARK: Cutscene

/// One button for both: a tap goes on to the next line, a long press leaves the scene. Feed it every frame.
struct HoldToSkip: Equatable {
    enum Outcome { case none, next, skip }
    static let seconds: Float = 0.9
    var touched = false                     // set by the button on screen
    private(set) var time: Float = 0
    private var spent = false               // already skipped: wait for the release
    var progress: Double { spent ? 0 : Double(min(max(time - 0.18, 0) / (Self.seconds - 0.18), 1)) }
    init() {}
    mutating func update(held: Bool, dt: Float) -> Outcome {
        guard held || touched else {
            defer { time = 0; spent = false }
            return !spent && time > 0 && time < 0.35 ? .next : .none
        }
        if spent { return .none }
        time += dt
        if time >= Self.seconds { spent = true; touched = false; return .skip }
        return .none
    }
}

struct ChoiceCursor: Equatable {
    enum Request: Equatable { case none, pick(Int), later }
    var focus = 0
    mutating func handle(_ c: MenuCommand, options: Int) -> Request {
        switch c {
        case .up, .left: focus = (focus + options - 1) % max(options, 1)
        case .down, .right: focus = (focus + 1) % max(options, 1)
        case .accept: return .pick(focus)
        case .back, .pause: return .later
        case .tabLeft, .tabRight: break
        }
        return .none
    }
}

// MARK: Journal

/// What the page about one ride shows.
struct JournalRide: Identifiable, Equatable {
    struct Trial: Equatable { var name: String; var best: Float?; var par: Float }
    var id: Int, title: String, world: String
    var story: String, how: String, tricks: [String]
    var isOwned = false, trials: [Trial] = []

    static func all(owned: Set<Int>, trials: [Int: [Trial]] = [:]) -> [JournalRide] {
        let words: [(String, String, String, [String])] = [
            ("Wooden Bike", "Ash wood, two good wheels and a basket. It has carried bread, post, and once a goose who would not say where she was going.", "It rolls best on the lanes, and gathers speed downhill. A bell comes with it. Use the bell.", ["Hop over roots and low walls", "Lean into a bend to keep your speed", "Coast down, then hop at the bottom to fly"]),
            ("Hoverboard", "It has no wheels, because it does not believe in the ground. It hums the same five notes as the loudspeakers, only kindly.", "It floats over water, wires and other people's opinions. Rails catch it, if you come down on them from above.", ["Glide along tram rails and cables", "Cross water without getting your boots wet", "Light strips on the road throw you forward"]),
            ("Wind Skiff", "Three wheels, one patched sail, and a deck that smells of rope. In Galehitch nobody asks how fast it goes. They ask who sewed it.", "The wind lanes do the work. Point it along the streamers and let the sail fill.", ["Follow the streamers to find the wind", "Turn across a gust to slow down", "A long ramp and a full sail go a long way"]),
            ("Frost Sled", "It hung in the ninth guest room with a name tag that somebody had left empty. The runners are still sharp.", "Snow is quick and ice is quicker, and neither cares to turn. Look where you want to be, well before you are there.", ["Dig in a heel for a tight bend", "Smooth ice keeps all the speed you bring", "Jump from the drifts, land on a slope"])]
        return words.enumerated().map { i, w in JournalRide(id: i, title: w.0, world: RegionNames.title[i], story: w.1, how: w.2, tricks: w.3, isOwned: owned.contains(i), trials: trials[i] ?? []) }
    }
}

struct JournalCursor: Equatable {
    enum Tab: Int, CaseIterable { case road, errands, pages, rides; var title: String { ["The road", "Errands", "Pages", "Rides"][rawValue] } }
    var tab = Tab.road { didSet { if tab != oldValue { item = 0 } } }
    var item = 0
    func count(_ log: QuestLog) -> Int { switch tab { case .road: log.main.count; case .errands: log.side.count; case .pages: MemoryPage.all.count; case .rides: 4 } }
    /// Opens on what matters now.
    static func opening(_ log: QuestLog) -> JournalCursor { var c = JournalCursor(); c.item = log.main.firstIndex { !$0.isDone } ?? max(log.main.count - 1, 0); return c }
    /// Returns true to close the book.
    mutating func handle(_ c: MenuCommand, _ log: QuestLog) -> Bool {
        let n = count(log), tabs = Tab.allCases
        switch c {
        case .up, .left: if n > 0 { item = (item + n - 1) % n }
        case .down, .right, .accept: if n > 0 { item = (item + 1) % n }
        case .tabLeft: tab = tabs[(tab.rawValue + tabs.count - 1) % tabs.count]
        case .tabRight: tab = tabs[(tab.rawValue + 1) % tabs.count]
        case .back, .pause: return true
        }
        return false
    }
}

// MARK: Shop

struct ShopWare: Identifiable, Equatable {
    var id: String, title: String, emblem: Emblem, about: String
    var level: Int, perks: [String]
    var price: Int?                         // nil: finished, or not to be had yet
    var needs: String?                      // what has to be found first
    var isFinished: Bool { level >= perks.count }

    static func all(for p: Progress) -> [ShopWare] {
        Upgrade.allCases.map { u in
            let about = switch u {
            case .staff: "A rattle is an improvement waiting to happen."
            case .ember: "Embers with better manners and worse intentions."
            case .bellows: "New leather, tighter seams, more breath."
            case .seed: "Do not ask what is in it. Stand further back."
            case .kindle: "For the flare that builds up while you fight."
            case .coat: "Goose down. The goose was consulted."
            }
            return ShopWare(id: u.rawValue, title: u.title, emblem: .upgrade(u), about: about, level: p.level(of: u), perks: u.perks, price: p.price(of: u), needs: u.tool.flatMap { p.tools.contains($0) ? nil : "Find the \($0.title) first" })
        }
    }
}
struct ShopCursor: Equatable {
    enum Request: Equatable { case none, buy(String), refuse, close }
    var item = 0
    var note: String?                       // what the tinker says after a purchase or a refusal

    mutating func buy(_ w: ShopWare, purse: Int) -> Request {
        if let price = w.price, purse >= price { note = ["There. It only looks the same.", "Better. Do not tell anybody how much better.", "Finished. I may have wept a little. It was the glue."][min(w.level, 2)]; return .buy(w.id) }
        note = w.needs.map { "\($0). I cannot mend what you have not got." } ?? w.price.map { "\($0 - purse) glimmers short. I shall look the other way while you count again." } ?? "There is nothing left to improve. I did look."
        return .refuse
    }
    mutating func handle(_ c: MenuCommand, _ wares: [ShopWare], purse: Int) -> Request {
        switch c {
        case .up, .left, .tabLeft: item = (item + wares.count - 1) % max(wares.count, 1); note = nil
        case .down, .right, .tabRight: item = (item + 1) % max(wares.count, 1); note = nil
        case .accept: if wares.indices.contains(item) { return buy(wares[item], purse: purse) }
        case .back, .pause: return .close
        }
        return .none
    }
}

// MARK: Moments

/// Something worth stopping for: an item for a guardian, a ride, a tool, a memory page.
struct FoundItem: Equatable, Identifiable {
    var id: String { title }
    var kicker: String, title: String, text: String, remark: String, emblem: Emblem
    static func item(_ i: KeyItem) -> FoundItem { FoundItem(kicker: "You found", title: i.title, text: i.purpose, remark: i.found, emblem: .item(i)) }
    static func ride(_ r: Int) -> FoundItem {
        let i = min(max(r, 0), 3), j = JournalRide.all(owned: [])[i]
        return FoundItem(kicker: "A new way to travel", title: j.title, text: j.how, remark: ["I shall sit in the basket. I am not getting out of the basket.", "Is it supposed to do that? It is supposed to do that. All right.", "I have a professional interest in not being blown away. Hold on to me.", "Downhill, in the dark, on two knives. Lovely. After you."][i], emblem: .ride(i))
    }
    static func page(_ i: Int) -> FoundItem { let p = MemoryPage.all[min(max(i, 0), MemoryPage.all.count - 1)]; return FoundItem(kicker: "A page out of the wind", title: p.title, text: p.text, remark: "", emblem: .page) }
}

struct WorldSummary: Equatable {
    var region: Int, glimmers = 0, errands = 0, allErrands = 0, pages = 0, allPages = 0
    var name: String { RegionNames.title[min(max(region, 0), 3)] }
    var next: Int? { region < 3 ? region + 1 : nil }
    static func of(_ region: Int, _ p: Progress) -> WorldSummary {
        let here = QuestID.allCases.filter { $0.info.region == region }
        return WorldSummary(region: region, glimmers: p.glimmers, errands: here.count { p.questsDone.contains($0.rawValue) }, allErrands: here.count, pages: p.pages.count, allPages: MemoryPage.all.count)
    }
}

/// What a guardian's defence still asks for.
struct BossNeed: Identifiable, Equatable {
    var id: String { title }
    var title: String, hint: String, emblem: Emblem, have: Bool
    static func all(for g: Guardian, _ p: Progress) -> [BossNeed] {
        g.needs.map { BossNeed(title: $0.title, hint: $0.hint, emblem: .item($0), have: p.keyItems.contains($0)) }
            + [BossNeed(title: g.needsTool.title, hint: "It waits in a chest somewhere in \(RegionNames.title[g.rawValue])", emblem: .tool(g.needsTool), have: p.tools.contains(g.needsTool))]
    }
}

extension InputDevice {
    /// Advice is written for thumbs. With a pad or a keyboard in use it names the right buttons: "Tap Jump" becomes "Press Jump (Space)".
    func words(_ text: String) -> String {
        guard self != .touch else { return text }
        let pad = self == .pad
        var s = text.replacingOccurrences(of: "Slide a thumb over the right side of the screen.", with: pad ? "Move the right stick." : "Drag with the mouse.")
        for (old, new) in [("Push the pad to walk", pad ? "Push the left stick to walk" : "Walk with W, A, S and D"), ("Push the pad the way", pad ? "Push the left stick the way" : "Hold W, A, S or D the way"), ("the button", pad ? "RB" : "E")] {
            s = s.replacingOccurrences(of: old, with: new)
        }
        let keys = [("Jump", "A", "Space"), ("Hop", "A", "Space"), ("Boost", "B", "K"), ("Dash", "B", "K"), ("Lantern Key", "X", "J"), ("Tool", "Y", "L"), ("Ride", "View", "F"), ("Talk", "RB", "E"), ("Light", "RB", "E"), ("Rummage", "RB", "E")]
        for (name, button, key) in keys {
            for verb in ["Tap ", "tap ", "Hold ", "hold ", "with "] {
                if let r = s.range(of: verb + name) { s.replaceSubrange(r, with: "\(verb)\(name) (\(pad ? button : key))"); break }       // once is enough
            }
        }
        return s.replacingOccurrences(of: "tap them", with: "strike them").replacingOccurrences(of: "Tap ", with: "Press ").replacingOccurrences(of: "tap ", with: "press ")
    }
}

/// Tricks landed one after another on a ride: named for a moment, counted while the next follows soon.
struct TrickRow {
    private var seen: Int?, row = 0, last = -10.0
    mutating func row(done: Int?, now: Double) -> Int {
        guard let done else { self = TrickRow(); return 0 }
        if let seen, done > seen { row = now - last < 6 ? row + 1 : 1; last = now }
        seen = done
        return now - last < 1.8 ? row : 0
    }
}
