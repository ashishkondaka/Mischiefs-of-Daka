import Foundation
import simd

/// `harness camera [region]`: walks the main road of one region and measures how well the follow camera shows it.
/// Hero: head and chest in the picture with nothing solid in front. Landing: the spot he jumps to, from half a second before take-off until he is down.
enum CameraTest {
    struct Tally {
        var frames = 0, hero = 0, share: Float = 0, landing = 0, landingSeen = 0, inWall = 0, distance: Float = 0, narrowLanding = 0, worstTurn: Float = 0
        var report: String {
            let n = Float(max(frames, 1)), l = Float(max(landing, 1))
            return String(format: "hero seen %.1f %%, hero height %.0f %% of the picture, landing seen %.1f %% wide / %.1f %% near-square, lens in a wall %d frames, distance %.1f m, fastest turn %.1f rad/s",
                          100 * Float(hero) / n, 100 * share / n, 100 * Float(landingSeen) / l, 100 * Float(narrowLanding) / l, inWall, distance / n, worstTurn)
        }
    }
    /// Is `p` inside the picture of this shape?
    static func inside(_ c: CameraState, _ p: Vec3, aspect: Float) -> Bool {
        let f = (c.target - c.position).unit, r = simd_cross(f, .up).unit, u = simd_cross(r, f), d = p - c.position, z = simd_dot(d, f), t = tan(c.fovY * 0.5)
        let half = aspect >= 1.5 ? t : min(t * (1.5 / aspect).squareRoot(), max(t, 1.1))
        return z > 0.2 && abs(simd_dot(d, u)) < z * half * 0.97 && abs(simd_dot(d, r)) < z * half * aspect * 0.97
    }
    static func open(_ w: World, _ a: Vec3, _ b: Vec3) -> Bool { let d = b - a; return w.collision.raycast(origin: a, direction: d.unit, maxDistance: d.length - 0.12) == nil }

    static func run(region: Int, prepare: (World) -> Void = { _ in }) -> Tally {
        var level = LevelData.build(); level.enemies.removeAll()
        var p = Progress(); p.tools = Set(ToolKind.allCases); p.collected = Set(level.objects.map(\.id)); p.litLanterns = [0, 1, 2]; p.beatenGuardians = Set(Guardian.allCases)
        p.scenes = Set(0...200)
        let w = World(level: level, progress: p), box = level.regions[region]; w.cutscenes.enabled = false; prepare(w)
        let nodes = level.path.indices.filter { let q = level.path[$0].position; return q.z > box.min.z && q.z < box.max.z }
        var out = Tally(), pending = 0, missed = 0
        guard let first = nodes.first else { return out }
        w.player.teleport(to: level.path[first].position, yaw: yawOf(level.path[min(first + 1, level.path.count - 1)].position - level.path[first].position)); w.camera.snap(behind: w.player)
        func step(_ input: InputState, landing: Vec3?) {
            let before = w.camera.yaw; w.step(dt: 1 / 60, input: input); _ = w.drainEvents()
            let c = w.camera.state, head = w.player.position + Vec3(0, 1.15, 0), chest = w.player.position + Vec3(0, 0.7, 0)
            out.frames += 1; out.distance += (c.position - head).length; out.worstTurn = max(out.worstTurn, abs(wrapAngle(w.camera.yaw - before)) * 60)
            if inside(c, head, aspect: 2.17), inside(c, chest, aspect: 2.17), open(w, c.position, head) || open(w, c.position, chest) { out.hero += 1 }
            out.share += 1.3 / max((c.position - chest).length * 2 * tan(c.fovY * 0.5), 0.1)
            if w.collision.sphereOverlaps(center: c.position, radius: 0.1) { out.inWall += 1 }
            if let landing {
                out.landing += 1; let q = landing + Vec3(0, 0.35, 0)
                if open(w, c.position, q) { if inside(c, q, aspect: 2.17) { out.landingSeen += 1 }; if inside(c, q, aspect: 1.42) { out.narrowLanding += 1 } }
            }
        }
        for i in nodes.dropFirst() {
            let node = level.path[i]; var t: Float = 0, jumps = 0, done = false
            var wants = 0; switch node.move { case .jump: wants = 1; case .doubleJump, .dashJump: wants = 2; default: break }
            while t < 25, !done {
                var input = InputState(); let q = w.player.position, to = node.position - q, flat = to.flat.length, ground = w.player.grounded; var dir = Vec3.zero
                switch node.move {
                case .waitFor(let id): if let x = w.objects.platformPosition(id: id), (x - node.position).length < 1.2 { done = true }
                case .ride(let id):
                    if let x = w.objects.platformPosition(id: id) {
                        if ground, (q - x).flat.length < 1.9, abs(q.y - x.y) < 0.5, (x - node.position).length < 0.7 { done = true }
                        let d = (x - q).flat; if d.length > 0.35 { dir = d.unit * min(1, d.length) }
                        if ground, abs(q.y - x.y) > 0.5 || d.length > 2.2 { input.jumpPressed = true }; input.jumpHeld = true
                    }
                default:
                    if flat > 0.12 { let want = to.flat - (ground ? .zero : w.player.velocity.flat * 0.16); dir = want.unit * min(1, max(want.length / 0.8, ground ? 0.35 : 0)) }
                    if wants > 0, flat > 0.5 {
                        input.jumpHeld = true; let d = to.flat.unit
                        let ahead = w.collision.raycast(origin: q + d * 0.55 + Vec3(0, 0.5, 0), direction: Vec3(0, -1, 0), maxDistance: 1.4), wall = w.collision.raycast(origin: q + Vec3(0, 0.4, 0), direction: d, maxDistance: 1)
                        if ground, jumps == 0, ahead == nil || wall != nil || flat < 3 || t > 1.5 { input.jumpPressed = true; jumps = 1 }
                        else if !ground, jumps == 1, wants == 2, w.player.velocity.y < 1 { input.jumpPressed = true; jumps = 2 }
                        else if ground, jumps > 0, t > 0.3, w.player.velocity.y <= 0 { jumps = 0 }
                    }
                    if flat < 0.7, abs(to.y) < 0.9, ground { done = true }
                }
                let y = w.camera.yaw; input.move = Vec2(simd_dot(dir, yawRight(y)), simd_dot(dir, yawForward(y)))
                pending = wants > 0 && (flat < 5.5 || !ground) ? 1 : 0
                step(input, landing: pending > 0 ? node.position : nil); t += 1 / 60
                if w.phase == .fallen { while w.phase == .fallen { w.step(dt: 1 / 60, input: InputState()) }; t = 99 }
            }
            if !done { missed += 1; w.player.teleport(to: node.position + Vec3(0, 0.1, 0), yaw: w.player.yaw); w.camera.snap(behind: w.player) }
        }
        if missed > 0 { print("missed \(missed) nodes") }
        return out
    }
}
