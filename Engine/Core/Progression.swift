/// How the journey is gated, decided by the owner. This replaces any earlier plan that put bosses beside the great lanterns.
///
/// In every region r = 0, 1, 2:
///  1. Explore and gather the region's `KeyItem`s. They are optional to notice but required to win.
///  2. Light the great lantern. Its light wakes the `Guardian` that holds the gate road to the next region.
///  3. Fight the guardian in an arena AT THE CONNECTION between the two regions, directly in front of the gate.
///     Without its key items the guardian cannot be beaten: it shrugs blows off, a line says what is missing, and leaving is always possible.
///  4. Beating it opens the gate for good. The gate needs both the lantern and the guardian.
/// Region 3 keeps The Snuffer as the final boss. Glimmers are the coins: they buy `Upgrade`s from the tinker.
enum Guardian: Int, Codable, CaseIterable {
    case meadow, grotto, cliffs
    /// What must be carried to break its defence. The first one is a true item hunt; later ones pair the region's tool with one item.
    var needs: [KeyItem] { switch self { case .meadow: [.gardenShears, .sunLens, .emberCharm]; case .grotto: [.tuningFork]; case .cliffs: [.stormVane] } }
    var needsTool: ToolKind { ToolKind(rawValue: rawValue)! }        // Ember Toss, Gust Bellows, Burst Seed: each from its own region
    func missing(_ p: Progress) -> [String] {
        needs.filter { !p.keyItems.contains($0) }.map(\.title) + (p.tools.contains(needsTool) ? [] : [needsTool.title])
    }
}

enum KeyItem: String, Codable, CaseIterable {
    case gardenShears   // cuts the root-tethers that heal the meadow guardian
    case sunLens        // gathers lantern light into a beam that stuns it and bares its heart
    case emberCharm     // lets embers burn away its thorn armour
    case tuningFork     // the city guardian hides in its own loops; the right note shows the true one
    case stormVane      // steadies Daka in the harbour guardian's gale
    var title: String { switch self { case .gardenShears: "Garden Shears"; case .sunLens: "Sun Lens"; case .emberCharm: "Ember Charm"; case .tuningFork: "Tuning Fork"; case .stormVane: "Storm Vane" } }
    var purpose: String {
        switch self {
        case .gardenShears: "Snips the roots that keep the gate guardian fed."
        case .sunLens: "Gathers lantern light into one bright, dazzling beam."
        case .emberCharm: "Makes embers hot enough to burn through old thorns."
        case .tuningFork: "One true note, and every echo loses its nerve."
        case .stormVane: "Points into the wind, and keeps your boots down."
        }
    }
    var region: Int { switch self { case .gardenShears, .sunLens, .emberCharm: 0; case .tuningFork: 1; case .stormVane: 2 } }
}

/// Bought with glimmers. None of these touches running or jumping, so every ledge stays reachable at any level.
enum Upgrade: String, Codable, CaseIterable {
    case staff, ember, bellows, seed, kindle, coat
    static let maxLevel = 3
    static let prices = [15, 30, 55]
    var title: String { switch self { case .staff: "Lantern Key"; case .ember: "Ember Toss"; case .bellows: "Gust Bellows"; case .seed: "Burst Seed"; case .kindle: "Kindle"; case .coat: "Padded Lining" } }
    /// Tools can only be improved once they have been found.
    var tool: ToolKind? { switch self { case .ember: .emberToss; case .bellows: .gustBellows; case .seed: .burstSeed; default: nil } }
    /// What the next level brings; index 0 is the first level bought.
    var perks: [String] {
        switch self {
        case .staff: ["Heavier blows", "Longer reach on the last swing", "Finishers send out a ring of light"]
        case .ember: ["Embers burn longer", "Throw two embers at once", "Fire leaps to a nearby foe"]
        case .bellows: ["Stronger gust", "Longer glide", "Gusts knock shots back"]
        case .seed: ["Bigger blast", "Shorter fuse, if you hold it", "Scatters three smaller seeds"]
        case .kindle: ["Fills faster", "Counters fill it more", "The flare also mends one heart"]
        case .coat: ["One more heart", "Longer safety after a hit", "One more heart, and a second chance once per rest"]
        }
    }
}

extension Progress {
    /// Glimmers left to spend. `glimmers` keeps counting everything ever found, because the wardrobe is earned with it.
    var purse: Int { max(glimmers - spentGlimmers, 0) }
    func level(of u: Upgrade) -> Int { min(max(upgrades[u.rawValue] ?? 0, 0), Upgrade.maxLevel) }
    func price(of u: Upgrade) -> Int? {
        let l = level(of: u)
        return l < Upgrade.maxLevel && (u.tool.map(tools.contains) ?? true) ? Upgrade.prices[l] : nil
    }
    @discardableResult mutating func buy(_ u: Upgrade) -> Bool {
        guard let cost = price(of: u), purse >= cost else { return false }
        spentGlimmers += cost; upgrades[u.rawValue] = level(of: u) + 1
        if u == .coat, level(of: u) != 2 { maxHealth += 1 }       // the hearts of the first and third lining
        return true
    }
}
