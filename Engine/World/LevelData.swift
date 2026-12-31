import Foundation
import simd

struct StaticChunk { var mesh: MeshData }                      // baked terrain, ~40-60 m pieces for culling
struct PropInstance { var mesh: MeshID; var transform: simd_float4x4; var tint: Vec4 = Vec4(1, 1, 1, 1) }
struct GrassBlade { var positionHeight: Vec4; var colorYaw: Vec4 }   // xyz + height; LINEAR root-ish rgb + yaw

enum EnemyKind { case gloamb, thornback, wispmoth, boss }
/// `cast` names one of the later Gloams that stands in for `kind` here.
struct EnemySpawn { var id: Int; var kind: EnemyKind; var position: Vec3; var leash: Float = 9; var cast: GloamKind? = nil }

enum PickupKind { case glimmer, bigGlimmer, petal }            // petal restores 1 health; bigGlimmer = +1 max health & full heal
struct PickupSpawn { var id: Int; var kind: PickupKind; var position: Vec3 }

/// Travels a -> b -> a with smooth ease. If `group` != 0 it only runs once that pinwheel/brazier group is activated.
struct PlatformSpawn {
    var id: Int; var mesh: MeshID                              // platformWood / platformStone / platformLeaf
    var a: Vec3; var b: Vec3; var period: Float; var phase: Float = 0
    var group = 0; var yaw: Float = 0; var spin: Float = 0     // rad/s around Y
    var crumbles = false                                       // falls 0.7 s after being stood on, returns after 4 s
}

enum ObjectKind {
    case springcap
    case greatLantern(index: Int)              // walk up + interact (or attack) to light. The region goal.
    case checkpoint(index: Int)                // auto-activates on touch
    case chest(ToolKind)
    case crackedRock                           // only burstSeed breaks it; has a collider until broken
    case gate(requiresLantern: Int)            // slides open when that lantern is lit
    case pinwheel(group: Int)                  // gustBellows activates
    case brazier(group: Int)                   // emberToss (or staff) lights
    case sign(String)
    case villager(name: String, lines: [String])
    case windmill                              // decorative rotating sails
    case keyItem(KeyItem)                      // touch to find; stays in the pack for good
    case tinker                                // Tuppence, who sells improvements: emits GameEvent.shop
}
struct ObjectSpawn { var id: Int; var kind: ObjectKind; var position: Vec3; var yaw: Float = 0; var scale: Float = 1 }

/// Posts are passed in the order in which the worlds list them; the numbers only have to stay the same for old saves.
struct CheckpointInfo { var index: Int; var position: Vec3; var yaw: Float; var region: Int }

struct RegionInfo {
    var name: String; var subtitle: String
    var min: Vec3; var max: Vec3               // AABB; regions blend by distance
    var look: EnvironmentLook
    var killY: Float                           // feet below this inside the region = fell
    var ambientParticle: ParticleShape; var ambientColor: Vec3
}

/// What the four worlds are called, for the level builders, the journal and the signs. Index = region.
enum RegionNames {
    static let title = ["Tumblewick", "Neverdusk", "Galehitch", "The Skyhearth"]
    static let subtitle = ["A village in the crook of the wood", "Bright everywhere, warm nowhere", "Where the sky is tied up for the night", "One minute to dawn, for nine years"]
    /// What stands on the end of each boss road, in the words of a signpost.
    static let road = ["To the wood gate", "To the smog gate", "To the long pier", "To the first flame"]
}

/// One step of the intended route. The test bot walks these with the real physics to prove the level is completable.
struct PathNode {
    enum Move {
        case walk, jump, doubleJump, dashJump, spring, ride(platformID: Int), waitFor(platformID: Int)
        case drive                             // along a ride road: on this world's ride if it is owned, else on foot. May cross a gap that is a jump on foot.
    }
    var position: Vec3; var move: Move = .walk
}

/// Everything about the world. Builders append to it. IDs must be unique: region r uses r*1000 + n for every kind of thing.
struct LevelData {
    var chunks: [StaticChunk] = []
    var collision = MeshData()                 // walkable/solid triangles (CCW outward). Usually same mesh as visuals, simplified.
    var props: [PropInstance] = []
    var grass: [GrassBlade] = []
    var enemies: [EnemySpawn] = []
    var pickups: [PickupSpawn] = []
    var platforms: [PlatformSpawn] = []
    var objects: [ObjectSpawn] = []
    var checkpoints: [CheckpointInfo] = []     // index 0 = start
    var regions: [RegionInfo] = []
    var path: [PathNode] = []
    var detours: [[Vec3]] = []                 // one-way side roads for `Guide`, each starting beside a known road; add one there and one back
    var lights: [PointLight] = []              // static glows (mushrooms, lamps)
    var paved: [Vec3] = []                     // along the paved lanes, a metre apart: stone under the boots
    private(set) var settled = false           // `settle` has run
    var rides = RideMap()                      // roads, rails, wind, water, stunts and stands; see RideRoads.swift

    /// Append a terrain piece that is both seen and stood on.
    mutating func addSolid(_ mesh: MeshData) { chunks.append(StaticChunk(mesh: mesh)); collision.append(mesh) }
    mutating func addProp(_ id: MeshID, _ t: simd_float4x4, tint: Vec4 = Vec4(1, 1, 1, 1)) { props.append(PropInstance(mesh: id, transform: t, tint: tint)) }

    static func build() -> LevelData {
        var l = LevelData()
        for build in builders { build(&l) }
        return l
    }
    /// The four worlds in order; the last one calls `settle`.
    static let builders: [@MainActor (inout LevelData) -> Void] = [LevelMeadow.build, LevelGrotto.build, LevelCliffs.build, LevelHearth.build]

    /// Does checkpoint `a` lie further along than `b`?
    func isFurther(_ a: Int, than b: Int) -> Bool {
        (checkpoints.firstIndex { $0.index == a } ?? -1) > (checkpoints.firstIndex { $0.index == b } ?? -1)
    }

    /// Runs `draw` on an empty sheet and sets everything it makes down `d` metres further on, so land keeps its shape wherever its world lies.
    mutating func set(down d: Vec3, _ draw: (inout LevelData) -> Void) {
        var s = LevelData(); draw(&s)
        let d4 = Vec4(d, 0)
        for i in s.chunks.indices { for v in s.chunks[i].mesh.vertices.indices { s.chunks[i].mesh.vertices[v].position += d4 } }
        for v in s.collision.vertices.indices { s.collision.vertices[v].position += d4 }
        for i in s.props.indices { s.props[i].transform.columns.3 += d4 }
        for i in s.grass.indices { s.grass[i].positionHeight += d4 }
        for i in s.enemies.indices { s.enemies[i].position += d }
        for i in s.pickups.indices { s.pickups[i].position += d }
        for i in s.platforms.indices { s.platforms[i].a += d; s.platforms[i].b += d }
        for i in s.objects.indices { s.objects[i].position += d }
        for i in s.checkpoints.indices { s.checkpoints[i].position += d }
        for i in s.path.indices { s.path[i].position += d }
        for i in s.lights.indices { s.lights[i].position += d }
        paved += s.paved.map { $0 + d }
        for i in s.regions.indices { s.regions[i].min += d; s.regions[i].max += d }
        chunks += s.chunks; collision.append(s.collision); props += s.props; grass += s.grass; enemies += s.enemies; pickups += s.pickups
        platforms += s.platforms; objects += s.objects; checkpoints += s.checkpoints; path += s.path; lights += s.lights; regions += s.regions
        detours += s.detours.map { $0.map { $0 + d } }; rides += s.rides.moved(by: d)
    }

    /// Once all worlds stand: nothing adrift may hang over a road of the next one, no weeds where the tale needs room, and ladders of platforms are for feet.
    /// The builder of the last world calls it; the validator complains when nobody did.
    mutating func settle() {
        settled = true
        var spots = CircleIndex(); for s in QuestPlaces.census { spots.append(Vec3(s.hint.x, s.hint.z, s.radius + 0.45)) }
        let weeds: Set<MeshID> = [.fern, .flowerA, .flowerB, .tallGrassClump, .mushroomGlowSmall, .mushroomGlowTall, .bush, .rockSmall]
        props.removeAll { weeds.contains($0.mesh) && spots.covers($0.transform.position.xz) }
        let gates = [Anchor.start, Anchor.meadowToGrotto, Anchor.grottoToCliffs, Anchor.cliffsToHearth, Anchor.hearthCenter]
        var lanes = CircleIndex()
        for r in rides.roads { for p in r.line { lanes.append(Vec3(p.x, p.z, r.width * 0.5 + 9)) } }
        props.removeAll { p in
            guard p.mesh == .floatingRock else { return false }
            let q = p.transform.position.xz; return lanes.covers(q) || gates.contains { simd_distance($0.xz, q) < 24 }
        }
        // One gap alone is something to hop over; two close together, a platform or a springcap are a ladder.
        func climbs(_ i: Int) -> Bool { guard path.indices.contains(i) else { return false }; switch path[i].move { case .walk, .drive: return false; default: return true } }
        for (i, n) in path.enumerated() where climbs(i) {
            var alone = !(1...3).contains { climbs(i - $0) || climbs(i + $0) }
            switch n.move { case .ride, .waitFor, .spring: alone = false; default: break }
            if !alone { for q in [i > 0 ? path[i - 1].position : n.position, n.position] { rides.quiet.append(NoRide(center: q, radius: 3, height: 4)) } }
        }
    }
}

/// Fixed hand-over points between region builders: flat 6 m-radius ground discs, centre top at these points.
enum Anchor {
    static let start = Vec3(0, 0, 0)                 // checkpoint 0, facing -Z
    static let meadowToGrotto = Vec3(0, 6, -230)     // built by LevelMeadow, incl. gate(requiresLantern: 0) at z -234
    static let grottoToCliffs = Vec3(80, 14, -460)   // built by LevelGrotto, incl. gate(requiresLantern: 1) at z -464
    static let cliffsToHearth = Vec3(80, 44, -700)   // built by LevelCliffs, incl. gate(requiresLantern: 2) at z -704
    static let hearthCenter = Vec3(80, 48, -880)     // boss arena centre, radius 22
    /// How far each world is set down from the sheet it is drawn on. A builder that draws in world coordinates does not need it.
    static let sheet = [Vec3(0, 0, 0), Vec3(0, 0, -100), Vec3(10, 0, -200), Vec3(10, 0, -440)]
    /// Gates stand 4 m behind the hand-over point.
    static func gate(_ region: Int) -> Vec3 { [meadowToGrotto, grottoToCliffs, cliffsToHearth][region] - Vec3(0, 0, 4) }
}
