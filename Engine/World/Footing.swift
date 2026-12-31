import simd

/// What the hero stands on, as far as his boots are concerned.
enum Footing {
    case earth, grass, wood, stone, snow
    var step: SoundCue { switch self { case .earth: .footstep; case .grass: .stepGrass; case .wood: .stepWood; case .stone: .stepStone; case .snow: .stepSnow } }
    var landing: SoundCue { switch self { case .earth, .grass: .land; case .wood: .landWood; case .stone: .landStone; case .snow: .landSnow } }
}

extension World {
    var footing: Footing {
        let p = player.position, roads = rides.index
        if roads.isSnow(p) { return .snow }
        if player.grounded, let r = roads.road(at: p, reach: 0) {
            switch roads.map.roads[r.road].surface { case .boards: return .wood; case .stone, .metal, .ice: return .stone; case .snow: return .snow; case .grass: return .grass; default: break }
        }
        switch collision.groundSurface {
        case .grass, .foliage, .matte, .mushroom:
            if level.paved.contains(where: { simd_distance_squared($0.xz, p.xz) < 1 && abs($0.y - p.y) < 0.8 }) { return .stone }
            return collision.groundSurface == .matte ? .earth : .grass
        case .wood, .bark: return .wood
        case .stone, .paving, .cobble, .crystal, .metal: return .stone
        case .snow: return .snow
        default: return .earth
        }
    }
}
