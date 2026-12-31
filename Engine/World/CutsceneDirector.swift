import Foundation
import simd

enum CutsceneID: Int, CaseIterable {
    case arrival = 0, nib, lantern0, lantern1, lantern2, confession, beforeSnuffer, afterSnuffer, ending
    case wake0, wake1, wake2, release0, release1, release2
    static let told = 60, aside = 100            // offsets in Progress.scenes: memory pages already shown, asides already made
    static func lantern(_ i: Int) -> Self { [.lantern0, .lantern1, .lantern2][min(max(i, 0), 2)] }
    static func wake(_ g: Guardian) -> Self { [.wake0, .wake1, .wake2][g.rawValue] }
    static func release(_ g: Guardian) -> Self { [.release0, .release1, .release2][g.rawValue] }
}

/// What the screen needs while a scene plays. Nil on the World when none does.
struct CutsceneState: Equatable {
    var id: CutsceneID
    var line: Dialogue?                 // draw as a subtitle, with the speaker's mood
    var letterbox: Float                // 0...1, share of the full bars
    var focusDistance: Float            // metres from the lens to what should be sharp
    var aperture: Float                 // 0...1, how soft the rest is
    var canSkip = true
}

enum StageActor { case wick, nib, hush }
enum StageGesture { case hop, nod, shiver, spin }
enum StageCue {
    case mark(StageActor, Vec3), walk(StageActor, Vec3), look(StageActor, Vec3), gesture(StageActor, StageGesture), hide(StageActor)
    case sound(SoundCue, Vec3), burst(ParticleEffect, Vec3, Float), shake(Float), black
}

/// One camera move. The lens glides from `a` to `b` over the length of the beat.
struct StageShot {
    var a: Vec3, b: Vec3, lookA: Vec3, lookB: Vec3
    var fov: Float = 44, aperture: Float = 0.5, solid = true          // solid: never look through walls
    init(_ a: Vec3, _ b: Vec3, at lookA: Vec3, _ lookB: Vec3? = nil, fov: Float = 44, aperture: Float = 0.5, solid: Bool = true) {
        self.a = a; self.b = b; self.lookA = lookA; self.lookB = lookB ?? lookA; self.fov = fov; self.aperture = aperture; self.solid = solid
    }
}
/// A shot, what happens at its start, and what is said during it. It lasts as long as its lines, or `seconds` when that is longer.
struct StageBeat {
    var seconds: Float = 0
    var shot: StageShot
    var cues: [StageCue] = []
    var lines: [Dialogue] = []
    var length: Float { max(seconds, lines.reduce(0.3) { $0 + $1.seconds }) }
}

/// Someone on stage who is not Daka.
struct StageFigure {
    var position = Vec3.zero, goal = Vec3.zero, yaw: Float = 0, look: Float = 0, shown = false
    var gesture: StageGesture?, since: Float = 0
    mutating func update(_ dt: Float, speed: Float) {
        let to = goal - position, d = to.length
        if d > 0.02 { position += to / d * min(d, speed * dt); look = to.flat.length > 0.05 && d > 0.3 ? yawOf(to) : look }
        yaw = dampAngle(yaw, look, 7, dt); since += dt
        if since > 1.1 { gesture = nil }
    }
    /// The little movement laid over the pose.
    var motion: simd_float4x4 {
        guard let gesture else { return .identity }
        let u = clamp(since / 1.1, 0, 1), swell = sin(u * .pi)
        return switch gesture {
        case .hop: .translation(Vec3(0, abs(sin(u * .pi * 2)) * 0.28, 0))
        case .nod: .rotX(-0.32 * swell)
        case .shiver: .translation(Vec3(sin(since * 46) * 0.018 * swell, 0, 0)) * .rotZ(sin(since * 39) * 0.03 * swell)
        case .spin: .rotY(smoothstep01(u) * 2 * .pi)
        }
    }
}

/// Plays the in-engine scenes. Only Daka's controls and the Gloams wait for it; the world keeps breathing.
/// A scene counts as seen from its first frame, and everything it leads to happens in `finish`, so skipping, falling, quitting and loading all end up in the same place.
final class CutsceneDirector {
    /// Off until a screen that can draw subtitles and a Skip button turns it on. Off, every scene ends the moment it begins.
    var enabled = false
    private(set) var state: CutsceneState?
    private(set) var camera: CameraState?
    private(set) var cut = false                       // the lens jumped: reset temporal history
    var nib = StageFigure(), hush = StageFigure()
    private(set) var current: CutsceneID?
    private var beats: [StageBeat] = [], beat = 0, clock: Float = 0, total: Float = 0
    private var black: Float = 0, handover: (from: CameraState, left: Float)?
    private static let blend: Float = 0.7

    var isPlaying: Bool { current != nil }
    /// 0...1 extra fade to black.
    var fade: Float { black }

    /// Starts a scene once in a lifetime. Returns false when it has been seen.
    @discardableResult func play(_ id: CutsceneID, world: World) -> Bool {
        guard current == nil, !world.progress.scenes.contains(id.rawValue) else { return false }
        world.progress.scenes.insert(id.rawValue)
        guard enabled, !world.player.isDead else { world.quests.sceneEnded(id, world: world); return true }
        beats = CutsceneScripts.beats(id, world: world); beat = 0; clock = 0; total = 0; current = id; handover = nil
        nib = StageFigure(); hush = StageFigure()
        nib.position = world.companion.position; nib.goal = nib.position; nib.shown = world.companion.isPresent; nib.yaw = world.companion.yaw; nib.look = nib.yaw
        if world.quests.hushIsHere(world) { hush.position = QuestPlaces.Hearth.hush; hush.goal = hush.position; hush.shown = true; hush.look = 0.6; hush.yaw = 0.6 }
        if beats.isEmpty { finish(world: world) } else { open(world); pose(world, dt: 0) }
        return true
    }

    /// The Skip button.
    func skip(world: World) { if current != nil { finish(world: world) } }
    /// A tap: on to the next line.
    func advance(world: World) {
        guard current != nil else { return }
        var t: Float = 0
        for l in beats[beat].lines { t += l.seconds; if clock < t { clock = t; return } }
        clock = beats[beat].length
    }

    func update(world: World, dt: Float) {
        cut = false
        if let h = handover { handover = h.left > dt ? (h.from, h.left - dt) : nil }
        guard let id = current else { black = max(black - dt * 2, 0); return }
        clock += dt; total += dt
        nib.update(dt, speed: 3.2); hush.update(dt, speed: 1.1)
        // Nothing may hold the player for long, and nothing may hold somebody who is falling.
        if total > 90 || world.player.isDead || world.phase == .fallen { return finish(world: world) }
        if clock >= beats[beat].length {
            guard beat + 1 < beats.count else { return finish(world: world) }
            beat += 1; clock = 0; open(world)
        }
        pose(world, dt: dt)
        state?.id = id
    }

    private func open(_ world: World) {
        cut = true; black = 0
        for cue in beats[beat].cues {
            switch cue {
            case .mark(let a, let p): with(a) { $0.position = p; $0.goal = p; $0.shown = true }
            case .walk(let a, let p): with(a) { $0.goal = p; $0.shown = true }
            case .look(let a, let p):
                if a == .wick { world.player.yaw = yawOf(p - world.player.position) } else { with(a) { $0.look = yawOf(p - $0.position) } }
            case .gesture(let a, let g): with(a) { $0.gesture = g; $0.since = 0 }
            case .hide(let a): with(a) { $0.shown = false }
            case .sound(let s, let p): world.play(s, at: p)
            case .burst(let e, let p, let k): world.particles.emit(e, at: p, scale: k)
            case .shake(let k): world.shake(k)
            case .black: black = 1
            }
        }
    }
    private func with(_ a: StageActor, _ f: (inout StageFigure) -> Void) { switch a { case .nib: f(&nib); case .hush: f(&hush); case .wick: break } }

    private func pose(_ world: World, dt: Float) {
        guard let id = current else { return }
        let b = beats[beat], s = b.shot, u = clamp(clock / b.length, 0, 1), e = lerp(u, smoothstep01(u), 0.7)
        var c = CameraState()
        c.target = lerp(s.lookA, s.lookB, e); c.position = lerp(s.a, s.b, e); c.fovY = s.fov * .pi / 180
        if s.solid {
            let out = c.position - c.target, d = out.length
            if let wall = world.collision.raycast(origin: c.target, direction: out.unit, maxDistance: d + 0.35), wall.distance > 0.6 { c.position = c.target + out.unit * max(wall.distance - 0.35, 0.6) }
        }
        if !world.camera.reduceMotion { c.position += Vec3(sin(total * 0.9), sin(total * 1.23 + 1), 0) * 0.012 }     // a hand holds the lens
        camera = c
        if black > 0, b.cues.contains(where: { if case .black = $0 { true } else { false } }) { black = max(1 - clock / 1.2, 0) }
        var said: Dialogue?, t: Float = 0.15
        for l in b.lines { if clock >= t { said = clock < t + l.seconds - 0.1 ? l : nil }; t += l.seconds }
        if let said, said != state?.line { world.quests.voice(said, world: world) }
        let last = beat == beats.count - 1 ? smoothstep01((b.length - clock) / 0.4) : 1
        state = CutsceneState(id: id, line: said, letterbox: min(smoothstep01(total / 0.5), last), focusDistance: simd_distance(c.position, c.target), aperture: s.aperture)
    }

    private func finish(world: World) {
        guard let id = current else { return }
        if let c = camera {
            let follow = world.camera.state
            if simd_distance(c.position, follow.position) < 16, !world.camera.reduceMotion { handover = (c, Self.blend) } else { cut = true }
        }
        world.companion.appear(at: nib.position, shown: nib.shown)
        current = nil; state = nil; camera = nil; beats = []; black = 0
        world.quests.sceneEnded(id, world: world)
    }

    /// The view to draw: the scene's own, or the follow camera easing back in.
    func view(_ follow: CameraState) -> CameraState {
        if let camera { return camera }
        guard let h = handover else { return follow }
        let w = smoothstep01(h.left / Self.blend)
        var c = follow
        c.position = lerp(follow.position, h.from.position, w); c.target = lerp(follow.target, h.from.target, w); c.fovY = lerp(follow.fovY, h.from.fovY, w)
        return c
    }

    func emit(into scene: inout FrameScene) {
        if hush.shown, isPlaying { QuestSystem.drawHush(at: hush.position, yaw: hush.yaw, motion: hush.motion, into: &scene) }
    }
}
