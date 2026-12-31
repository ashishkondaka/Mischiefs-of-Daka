import simd

/// Every small Gloam the fighting code knows. Level data places the first three and names the later ones with `EnemySpawn.cast`.
enum GloamKind {
    case gloamb, thornback, wispmoth
    case lidling        // hides behind a saucepan lid: go round it, break the lid's hold with a heavy blow, or blow it away
    case drizzle        // rains courage on its friends from under a parasol: take it first, embers love paper
    case stovegut       // slow, heavy, shrugs off light blows: answer its warning, or let it wear itself out
    init(_ k: EnemyKind) { self = switch k { case .gloamb, .boss: .gloamb; case .thornback: .thornback; case .wispmoth: .wispmoth } }
    var flies: Bool { self == .wispmoth || self == .drizzle }
}

/// Which Gloam a level spawn really is.
enum Roster {
    static func kind(of s: EnemySpawn) -> GloamKind { s.cast ?? GloamKind(s.kind) }
}

extension HitSource {
    /// Swung with the staff, as opposed to thrown, blown or stomped.
    var isStaff: Bool { switch self { case .staff, .spin, .launch, .slam, .counter, .flare: true; default: false } }
    /// Heavy enough to break a guard and topple the big ones.
    var isHeavy: Bool { switch self { case .launch, .slam, .counter, .flare, .burst: true; default: false } }
}

/// Fixed numbers per kind. `chest` is the height of the hit sphere's centre, `top` the height a stomp lands on.
struct EnemyTraits {
    var health: Int, radius: Float, chest: Float, top: Float
    var sight: Float, patrolSpeed: Float, chaseSpeed: Float, glimmers: Int
    var weight: Float = 1                       // how little it moves when hit
    static func of(_ kind: GloamKind) -> EnemyTraits {
        switch kind {
        case .gloamb: EnemyTraits(health: 2, radius: 0.45, chest: 0.4, top: 0.75, sight: 10.5, patrolSpeed: 1.3, chaseSpeed: 4.2, glimmers: 3)
        case .thornback: EnemyTraits(health: 4, radius: 0.62, chest: 0.48, top: 0.9, sight: 13.5, patrolSpeed: 1.0, chaseSpeed: 2.7, glimmers: 6, weight: 2)
        case .wispmoth: EnemyTraits(health: 2, radius: 0.45, chest: 0, top: 0.35, sight: 14.5, patrolSpeed: 1.2, chaseSpeed: 3.7, glimmers: 4)
        case .lidling: EnemyTraits(health: 3, radius: 0.45, chest: 0.5, top: 0.95, sight: 11.5, patrolSpeed: 1.1, chaseSpeed: 3.3, glimmers: 5)
        case .drizzle: EnemyTraits(health: 2, radius: 0.5, chest: 0, top: 0.6, sight: 14.5, patrolSpeed: 1.0, chaseSpeed: 3.4, glimmers: 5)
        case .stovegut: EnemyTraits(health: 9, radius: 0.85, chest: 0.85, top: 1.75, sight: 12.5, patrolSpeed: 0.9, chaseSpeed: 2.4, glimmers: 10, weight: 4)
        }
    }
}
