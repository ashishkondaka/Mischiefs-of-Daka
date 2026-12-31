import Foundation

/// How a wardrobe choice is earned. Thresholds are never spent, and nothing here changes how Daka plays.
enum Unlock: Equatable {
    case free, glimmers(Int), lantern(Int), stars(Int), finished
    func isMet(by p: Progress, stars: Int) -> Bool {
        switch self {
        case .free: true
        case .glimmers(let n): p.glimmers >= n
        case .lantern(let i): p.litLanterns.contains(i)
        case .stars(let n): stars >= n
        case .finished: p.finished
        }
    }
    var hint: String {
        switch self {
        case .free: ""
        case .glimmers(let n): "Gather \(n) glimmers"
        case .lantern(let i): "Light the lantern of \(RegionNames.title[min(max(i, 0), 3)])"
        case .stars(let n): n == 1 ? "Find a heart-star" : "Find \(n) heart-stars"
        case .finished: "Finish the journey"
        }
    }
}

protocol WardrobeOption: RawRepresentable, CaseIterable, Codable, Hashable where RawValue == String {
    static var slot: String { get }
    var title: String { get }
    var unlock: Unlock { get }
}
extension WardrobeOption { var key: String { Self.slot + "." + rawValue } }

enum Headwear: String, WardrobeOption {
    case acorn, leafHood, mushroom, stargazer, flowerCrown, bare
    static let slot = "headwear"
    var title: String { switch self { case .acorn: "Acorn cap"; case .leafHood: "Leaf hood"; case .mushroom: "Mushroom cap"; case .stargazer: "Star-gazer hat"; case .flowerCrown: "Flower crown"; case .bare: "Bare-headed" } }
    var unlock: Unlock { switch self { case .acorn, .leafHood, .bare: .free; case .flowerCrown: .lantern(0); case .mushroom: .lantern(1); case .stargazer: .stars(3) } }
}
enum Cut: String, WardrobeOption {
    case jacket, poncho, coat, tunic
    static let slot = "cut"
    var title: String { switch self { case .jacket: "Trail jacket"; case .poncho: "Shoulder cape"; case .coat: "Long coat"; case .tunic: "Belted tunic" } }
    var unlock: Unlock { switch self { case .jacket, .poncho, .tunic: .free; case .coat: .glimmers(60) } }
}
enum Dye: String, WardrobeOption {
    case lagoon, berry, moss, dusk, marigold, frost, ember
    static let slot = "dye"
    var title: String { switch self { case .lagoon: "Lagoon"; case .berry: "Berry"; case .moss: "Moss"; case .dusk: "Dusk"; case .marigold: "Marigold"; case .frost: "Frost"; case .ember: "Ember" } }
    var unlock: Unlock { switch self { case .lagoon, .berry, .moss: .free; case .dusk: .lantern(1); case .marigold: .lantern(2); case .frost: .glimmers(120); case .ember: .finished } }
}
enum SkinTone: String, WardrobeOption {
    case porcelain, peach, honey, bronze, umber, ebony
    static let slot = "skin"
    var title: String { rawValue.capitalized }
    var unlock: Unlock { .free }
}
enum EyeColour: String, WardrobeOption {
    case walnut, sea, fern, violet, amber
    static let slot = "eyes"
    var title: String { rawValue.capitalized }
    var unlock: Unlock { .free }
}
enum HairStyle: String, WardrobeOption {
    case fringe, curls, braids, bob, tuft, coils
    static let slot = "hair"
    var title: String { rawValue.capitalized }
    var unlock: Unlock { .free }
}
enum HairColour: String, WardrobeOption {
    case copper, chestnut, raven, straw, silver, rose
    static let slot = "hairColour"
    var title: String { rawValue.capitalized }
    var unlock: Unlock { .free }
}
enum ScarfPattern: String, WardrobeOption {
    case banded, plain, dots, zigzag
    static let slot = "scarfPattern"
    var title: String { rawValue.capitalized }
    var unlock: Unlock { switch self { case .banded, .plain: .free; case .dots: .stars(1); case .zigzag: .glimmers(90) } }
}
enum ScarfColour: String, WardrobeOption {
    case amber, rose, mint, sky, violet, starlight
    static let slot = "scarfColour"
    var title: String { rawValue.capitalized }
    var unlock: Unlock { switch self { case .starlight: .finished; case .violet: .stars(2); default: .free } }
}
enum LanternShape: String, WardrobeOption {
    case classic, moon, tulip, star
    static let slot = "lantern"
    var title: String { rawValue.capitalized }
    var unlock: Unlock { switch self { case .classic: .free; case .tulip: .lantern(0); case .moon: .lantern(2); case .star: .stars(5) } }
}
enum FlameColour: String, WardrobeOption {
    case amber, rose, jade, azure, violet
    static let slot = "flame"
    var title: String { rawValue.capitalized }
    var unlock: Unlock { switch self { case .amber: .free; case .jade: .glimmers(40); case .azure: .lantern(1); case .rose: .glimmers(150); case .violet: .finished } }
}

/// Everything about Daka's looks. Unknown or missing entries fall back one by one.
struct Outfit: Codable, Equatable {
    var headwear = Headwear.bare, cut = Cut.jacket, dye = Dye.lagoon
    var skin = SkinTone.peach, eyes = EyeColour.walnut, hair = HairStyle.fringe, hairColour = HairColour.copper
    var scarfPattern = ScarfPattern.banded, scarfColour = ScarfColour.amber, scarfGlows = true
    var lantern = LanternShape.classic, flame = FlameColour.amber
    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self), d = Outfit()
        func get<T: Decodable>(_ k: CodingKeys, _ fallback: T) -> T { ((try? c.decodeIfPresent(T.self, forKey: k)) ?? nil) ?? fallback }
        headwear = get(.headwear, d.headwear); cut = get(.cut, d.cut); dye = get(.dye, d.dye)
        skin = get(.skin, d.skin); eyes = get(.eyes, d.eyes); hair = get(.hair, d.hair); hairColour = get(.hairColour, d.hairColour)
        scarfPattern = get(.scarfPattern, d.scarfPattern); scarfColour = get(.scarfColour, d.scarfColour); scarfGlows = get(.scarfGlows, d.scarfGlows)
        lantern = get(.lantern, d.lantern); flame = get(.flame, d.flame)
        if isBorrowed { cut = .jacket }
    }
    /// A green hood or tall hat over a belted green tunic belongs to somebody else's hero. No choice, and no old save, may add up to it.
    var isBorrowed: Bool { (headwear == .stargazer || headwear == .leafHood) && cut == .tunic && dye == .moss }
}

/// Saved apart from the journey, so a new game keeps everything already earned.
struct Wardrobe: Codable, Equatable {
    var outfit = Outfit()
    var earned: Set<String> = []

    func has(_ o: some WardrobeOption) -> Bool { o.unlock == .free || earned.contains(o.key) }
    /// Records whatever this journey has earned and returns the titles that are new.
    mutating func earn(from p: Progress, stars: Int) -> [String] {
        var fresh: [String] = []
        func check<O: WardrobeOption>(_: O.Type) {
            for o in O.allCases where o.unlock != .free && !earned.contains(o.key) && o.unlock.isMet(by: p, stars: stars) { earned.insert(o.key); fresh.append(o.title) }
        }
        check(Headwear.self); check(Cut.self); check(Dye.self); check(ScarfPattern.self); check(ScarfColour.self); check(LanternShape.self); check(FlameColour.self)
        return fresh
    }
}
