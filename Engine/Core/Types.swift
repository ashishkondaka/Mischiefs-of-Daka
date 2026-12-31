import Foundation
import simd

// MARK: Geometry

/// Surface kinds. The shader adds procedural detail per kind (normal detail, sparkle, veins, foam...).
nonisolated enum Surface: Int, CaseIterable { case matte = 0, grass, foliage, stone, wood, water, glow, crystal, metal, fabric, mushroom, cloud, skin, hair, leather, bark, eye, snow, ice,
                                 paving, wet, neon, pane, holo,      // the city: see `City` for what their colours mean
                                 cobble }                            // village lanes, see `TerrainKit.lane`

/// 48 bytes; mirrored exactly in Shaders.msl as three float4.
nonisolated struct Vertex {
    var position: Vec4   // xyz, w = Surface raw value
    var normal: Vec4     // xyz, w = wind sway weight 0...1
    var color: Vec4      // LINEAR rgb, a = emissive strength 0...8
}

nonisolated struct MeshData {
    var vertices: [Vertex] = []
    var indices: [UInt32] = []   // CCW front faces
    var isEmpty: Bool { indices.isEmpty }
    mutating func append(_ m: MeshData, _ t: simd_float4x4 = .identity) {
        let base = UInt32(vertices.count)
        let nrm = simd_float3x3(t.columns.0.xyz, t.columns.1.xyz, t.columns.2.xyz).inverse.transpose
        let flip = simd_determinant(t) < 0
        // Room grows by doubling: asking for exactly enough would copy a growing isle again for every pebble set on it.
        if vertices.capacity < vertices.count + m.vertices.count { vertices.reserveCapacity(max(vertices.count + m.vertices.count, vertices.capacity * 2)) }
        if indices.capacity < indices.count + m.indices.count { indices.reserveCapacity(max(indices.count + m.indices.count, indices.capacity * 2)) }
        for v in m.vertices {
            vertices.append(Vertex(position: Vec4(t.point(v.position.xyz), v.position.w), normal: Vec4((nrm * v.normal.xyz).unit, v.normal.w), color: v.color))
        }
        var i = 0
        while i + 2 < m.indices.count {
            let a = m.indices[i] + base, b = m.indices[i + 1] + base, c = m.indices[i + 2] + base
            indices.append(a); indices.append(flip ? c : b); indices.append(flip ? b : c); i += 3
        }
    }
    var bounds: (min: Vec3, max: Vec3) {
        guard let f = vertices.first?.position.xyz else { return (.zero, .zero) }
        return vertices.reduce(into: (min: f, max: f)) { $0.min = simd_min($0.min, $1.position.xyz); $0.max = simd_max($0.max, $1.position.xyz) }
    }
}

// MARK: Skinned characters

/// Which joints move a vertex. Weights should add up to 1; unused slots have weight 0.
nonisolated struct SkinVertex {
    var joints = SIMD4<UInt8>.zero
    var weights = Vec4(1, 0, 0, 0)
}
/// The single moves of a face. An expression is several of them at once.
nonisolated enum FaceMove: Int, CaseIterable {
    case blink, squint, wide                 // upper lid down, lower lid and cheek up, both lids open
    case lift, plead, scowl                  // brows: all of them up, only the inner ends up, down and in
    case smile, frown, smirk                 // corners of the mouth: up and out, down, only his left one up
    case open, teeth, purse                  // jaw and lower lip down, upper lip up, lips together and forward
    static let count = 12
}
/// How strongly each move shows, 0...1.
nonisolated struct FaceExpression: Equatable {
    var a = Vec4.zero, b = Vec4.zero, c = Vec4.zero
    init() {}
    init(_ moves: [FaceMove: Float]) { for (m, v) in moves { self[m] = v } }
    subscript(_ m: FaceMove) -> Float {
        get { let i = m.rawValue; return i < 4 ? a[i] : i < 8 ? b[i - 4] : c[i - 8] }
        set { let i = m.rawValue; if i < 4 { a[i] = newValue } else if i < 8 { b[i - 4] = newValue } else { c[i - 8] = newValue } }
    }
    static func mix(_ x: Self, _ y: Self, _ t: Float) -> Self { var e = Self(); e.a = x.a + (y.a - x.a) * t; e.b = x.b + (y.b - x.b) * t; e.c = x.c + (y.c - x.c) * t; return e }
    static func + (x: Self, y: Self) -> Self { var e = x; e.a += y.a; e.b += y.b; e.c += y.c; return e }
    var clamped: Self { var e = Self(); e.a = simd_clamp(a, .zero, Vec4(1, 1, 1, 1)); e.b = simd_clamp(b, .zero, Vec4(1, 1, 1, 1)); e.c = simd_clamp(c, .zero, Vec4(1, 1, 1, 1)); return e }
}

/// One smooth mesh over a skeleton, modelled in its bind pose.
nonisolated struct SkinnedMesh {
    var mesh = MeshData()
    var skin: [SkinVertex] = []          // one per vertex
    /// For each `FaceMove` how far every vertex goes when it is at 1, or empty. The moves add up; normals follow by themselves.
    var moves: [[Vec3]] = []
}
nonisolated enum SkinnedMeshID: Int, CaseIterable {
    case hero, villager, hush, gloamb, thornback, wispmoth, snuffer
    case heroMid, heroFar        // Daka again, for further away
    case heroFace, heroFaceMid   // his face, the only part that carries `FaceMove`s
}

// MARK: What the simulation hands the renderer every frame

/// A character drawn from a `SkinnedMesh`.
struct SkinnedInstance {
    var mesh: SkinnedMeshID
    /// Joint to world, each already multiplied by the joint's inverse bind matrix.
    var bones: [simd_float4x4]
    /// Stable across frames; last frame's bones are kept under it for motion vectors. 0 = no motion.
    var key: UInt64
    var tint = Vec4(1, 1, 1, 1), flash: Float = 0, glow: Float = 0     // as in RenderInstance
    var expression = FaceExpression()
}

/// The camera's lens for cutscenes and slow motion. The defaults cost nothing.
struct LensState {
    var focusDistance: Float = 6         // metres from the camera that are sharp
    var aperture: Float = 0              // 0 = everything sharp ... 1 = very shallow
    var motionBlur: Float = 0            // 0 ... 1; 0.5 is a film camera
    var letterbox: Float = 0             // 0 ... 1; 1 = cinema bars
    var desaturation: Float = 0          // 0 ... 1; 1 = black and white
}

struct RenderInstance {
    var mesh: MeshID
    var transform: simd_float4x4
    /// Stable across frames for the same moving part; the renderer keys last frame's transform on it for motion vectors. 0 = never moves.
    var key: UInt64
    var tint: Vec4 = Vec4(1, 1, 1, 1)      // rgb multiply, a = opacity (dithered)
    var flash: Float = 0                   // 0...1 blend to white (damage)
    var glow: Float = 0                    // added emissive, tint coloured
}

enum ParticleShape: Int { case soft = 0, spark, leaf, petal, star, ring, smoke, droplet }

/// Camera-facing sprite. Mirrored in the shader (four float4).
struct ParticleInstance {
    var positionSize: Vec4       // xyz, w = radius in metres
    var color: Vec4              // linear HDR rgb, a = opacity
    var velocityStretch: Vec4    // xyz world velocity (motion vectors + stretch), w = stretch factor (0 = round)
    var shape: Vec4              // x = ParticleShape raw, y = rotation, z = additive 0...1, w = seed 0...1
}

struct PointLight { var position: Vec3; var radius: Float; var color: Vec3 }   // colour is linear, HDR

struct CameraState {
    var position = Vec3(0, 4, 8)
    var target = Vec3(0, 1, 0)
    var fovY: Float = 58 * .pi / 180   // vertical FOV for landscape; renderer widens for tall aspect ratios
    var roll: Float = 0
}

/// Final colour correction. The defaults change nothing.
struct ColorGrade {
    var shadows = Vec3(1, 1, 1), highlights = Vec3(1, 1, 1)     // multiply the dark and the bright parts of the picture
    var saturation: Float = 1, contrast: Float = 1
    static func mix(_ a: Self, _ b: Self, _ t: Float) -> Self {
        Self(shadows: lerp(a.shadows, b.shadows, t), highlights: lerp(a.highlights, b.highlights, t), saturation: lerp(a.saturation, b.saturation, t), contrast: lerp(a.contrast, b.contrast, t))
    }
}

struct EnvironmentLook {
    var sunDirection = Vec3(-0.45, 0.75, 0.48).unit     // from surface TOWARD the sun
    var sunColor = Vec3(3.4, 2.9, 2.2)
    var ambientSky = Vec3(0.42, 0.55, 0.80)
    var ambientGround = Vec3(0.28, 0.30, 0.20)
    var skyZenith = Vec3(0.10, 0.32, 0.78)
    var skyHorizon = Vec3(0.75, 0.85, 0.92)
    var fogColor = Vec3(0.62, 0.78, 0.90)
    var fogDensity: Float = 0.006
    var starAmount: Float = 0       // 0 day ... 1 night
    var exposure: Float = 1
    var grade = ColorGrade()        // colour grading on top of what sky and sun already give
    var rain: Float = 0             // 0 dry ... 1 everything under open sky is wet
    var lamps: Float = 1            // how strongly fixed lamps, windows and signs burn; 1 = as painted
    var clear: Float = 0            // how few clouds stand in the sky by day: 0 as painted ... 1 only a rim of them
    static func mix(_ a: Self, _ b: Self, _ t: Float) -> Self {
        Self(sunDirection: lerp(a.sunDirection, b.sunDirection, t).unit, sunColor: lerp(a.sunColor, b.sunColor, t),
             ambientSky: lerp(a.ambientSky, b.ambientSky, t), ambientGround: lerp(a.ambientGround, b.ambientGround, t),
             skyZenith: lerp(a.skyZenith, b.skyZenith, t), skyHorizon: lerp(a.skyHorizon, b.skyHorizon, t),
             fogColor: lerp(a.fogColor, b.fogColor, t), fogDensity: lerp(a.fogDensity, b.fogDensity, t),
             starAmount: lerp(a.starAmount, b.starAmount, t), exposure: lerp(a.exposure, b.exposure, t), grade: .mix(a.grade, b.grade, t), rain: lerp(a.rain, b.rain, t), lamps: lerp(a.lamps, b.lamps, t), clear: lerp(a.clear, b.clear, t))
    }
}

struct FrameScene {
    var time: Float = 0
    var dt: Float = 1 / 60
    var camera = CameraState()
    var cameraCut = false               // true on teleports: reset temporal history
    var look = EnvironmentLook()
    var instances: [RenderInstance] = []
    var particles: [ParticleInstance] = []
    var lights: [PointLight] = []       // renderer uses the 12 nearest the camera target
    var focus = Vec3.zero               // player feet: shadow centre, grass bending
    var blobShadow: Vec4? = nil         // xyz ground point under the airborne player, w radius
    var skinned: [SkinnedInstance] = []
    var lens = LensState()
}

// MARK: Input

struct InputState {
    var move = Vec2.zero        // x right, y forward(up on the pad); length 0...1, camera-relative
    var look = Vec2.zero        // radians this frame: x = yaw right, y = pitch up
    var jumpPressed = false, jumpHeld = false
    var attackPressed = false, attackHeld = false
    var dashPressed = false, dashHeld = false
    var toolPressed = false, toolHeld = false
    var cycleTool = 0           // -1, 0, +1
    var interactPressed = false
    var recenterPressed = false
    var ridePressed = false     // calls the ride, or gets off it
    var timeHeld = false        // the sun and moon button: a tap for the next time of day, held down the hours run
    /// Edge flags must fire once even when one frame runs several sub-steps.
    mutating func clearEdges() { jumpPressed = false; attackPressed = false; dashPressed = false; toolPressed = false; cycleTool = 0; interactPressed = false; recenterPressed = false; ridePressed = false; look = .zero }
}

// MARK: Rules and tuning shared by player physics and level design

enum Tuning {
    static let playerRadius: Float = 0.38, playerHeight: Float = 1.3
    static let runSpeed: Float = 9.5            // on the ground, full push
    static let sprintSpeed: Float = 12.5        // after a second of steady running with no foe about
    static let airSpeed: Float = 7.6            // what a push is worth in the air: every gap in the level is measured against it
    static let gravity: Float = 30
    static let jumpHeight: Float = 2.5          // held full jump
    static let doubleJumpHeight: Float = 1.7    // extra, from the point of the second jump
    static let dashDistance: Float = 5
    static let maxSlopeDegrees: Float = 48
    // Level design limits for the CRITICAL path (comfortably inside the physics above):
    static let maxStepUp: Float = 2.0, maxStepUpDouble: Float = 3.3, maxGap: Float = 4.0, maxGapDouble: Float = 6.5
    static let springcapHeight: Float = 8       // apex above a bouncy springcap mushroom
}

enum ToolKind: Int, Codable, CaseIterable {
    case emberToss      // lobbed ember: damages, lights braziers
    case gustBellows    // cone of wind: shoves enemies, spins pinwheels; held in air = slow fall
    case burstSeed      // thrown seed, explodes after 1.2 s: heavy damage, breaks cracked rocks
    var title: String { ["Ember Toss", "Gust Bellows", "Burst Seed"][rawValue] }
}

enum HitSource {
    case staff, spin, stomp, ember, gust, burst
    case launch, slam, counter, flare           // heavy staff blows: they break guards and lift or topple what they hit
}
struct Hit { var center: Vec3; var radius: Float; var damage: Int; var knock: Vec3; var source: HitSource }

struct Progress: Codable, Equatable {
    var checkpoint = 0
    var maxHealth = 5
    var glimmers = 0
    var tools: Set<ToolKind> = []
    var activeTool: ToolKind? = nil
    var litLanterns: Set<Int> = []      // region indices 0...2, 3 = Skyhearth
    var collected: Set<Int> = []        // ids of pickups, chests, broken rocks, solved objects
    var finished = false
    var playTime: Float = 0
    // The tale. All sets of small numbers with empty defaults, so older saves load and unknown entries are harmless.
    var scenes: Set<Int> = []           // CutsceneID already begun; never played twice
    var questsBegun: Set<Int> = [], questsDone: Set<Int> = []      // QuestID
    var questMarks: Set<Int> = []       // QuestID * 100 + item found
    var pages: Set<Int> = []            // MemoryPage ids
    var choices: Set<Int> = []          // ChoiceID * 10 + option
    var keyItems: Set<KeyItem> = [], beatenGuardians: Set<Guardian> = []
    var upgrades: [String: Int] = [:], spentGlimmers = 0
    var endingPending = false           // finished, but the ending has not been on screen yet
    var rides: Set<RideKind> = []       // the ones Daka owns; one per region
    var trials: [Int: Float] = [:]      // best times by RideTrial.id, seconds
    var rideLesson = 0                  // steps of the first ride's lesson behind him; 3 = done
}

enum SoundCue {
    case jump, doubleJump, land, footstep, dash, swing, spin, stomp, hitEnemy, enemyDefeated, hurt, defeated, respawn
    case glimmer, bigGlimmer, petal, toolGet, toolSwitch, ember, gust, seedThrow, explosion, spring, checkpoint, lantern
    case gate, breakRock, pinwheel, enemyAlert, enemyShoot, bossRoar, bossSlam, bossHurt, victory, uiTap, talk, denied
    case counter, perfectDodge, finisher                    // fighting flourishes
    case questBegun, questDone, page, companion, bell       // the tale; companion = a chirp from Nib
    case humA, humB, humC, humD                             // the four humming caps, low to high
    case rideCall, rideHop, rideLand, rideBoost, rideBump, rideTrick, rideBell, rideSkid, rideRail      // on the way
    case stepGrass, stepWood, stepStone, stepSnow, landWood, landStone, landSnow, breakWood, coins, dress, uiConfirm, uiBack      // recorded
}

/// Queued by the simulation, drained once per frame by the app (audio, HUD, haptics).
enum GameEvent {
    case sound(SoundCue, at: Vec3?)
    case banner(title: String, subtitle: String)    // region names, lantern lit
    case message(speaker: String, text: String)     // signs, villagers, chests
    case shake(Float)                               // 0...1
    case checkpoint
    case toolUnlocked(ToolKind)
    case playerHurt
    case victory
    case story(StoryScene)                          // a lantern has finished flaring, or the last one has
    case shop                                       // the tinker opens the pack: show the upgrades, buy through World.buy
}
