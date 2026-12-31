import Foundation
import simd

/// What to do now, in plain words, and where.
struct GuideStep: Equatable {
    var id: String, title: String, how: String
    var target: Vec3?
}

/// Walks a new player through the main road: one thing to do at a time, lights on the ground that lead there, and a flame over the spot.
/// It only reads the world. It finds its way along `LevelData.path` and the side roads in `LevelData.detours`.
final class Guide {
    private(set) var step: GuideStep?
    private(set) var trail: [Vec3] = []                 // the next arrows, nearest first
    private var headings: [Vec3] = []                   // which way each one points
    private(set) var distance: Float = 0                // metres still to walk
    var enabled = true

    private struct Edge { var to: Int; var length: Float }
    private var nodes: [Vec3] = [], edges: [[Edge]] = []
    private var pace: Float = 0                         // metres a second while riding, 0 on foot
    private var clock: Float = 0, wait: Float = 0, looked: Float = 0, lastYaw: Float?, stepAge: Float = 0
    private static let hover: Float = 0.38
    private static let longWay: Float = 45              // from here on it is worth calling the ride
    /// Riders get bigger steps between the lights, and see them further ahead. Two sizes only, so that the lights do not crawl.
    private var spacing: Float { pace > 0 ? 3.8 : 1.9 }
    private var reach: Float { pace > 0 ? clamp(pace * 2.4, 24, 44) : 17 }

    init(level: LevelData) {
        func link(_ a: Int, _ b: Int, _ cost: Float = 1) { edges[a].append(Edge(to: b, length: simd_distance(nodes[a], nodes[b]) * cost)) }
        nodes = level.path.map(\.position); edges = Array(repeating: [], count: nodes.count)
        for i in nodes.indices.dropLast() { link(i, i + 1); link(i + 1, i) }
        let main = nodes.count
        for road in level.detours where road.count > 1 {
            let first = nodes.count
            nodes += road; edges += Array(repeating: [], count: road.count)
            for i in first..<nodes.count - 1 { link(i, i + 1) }
            // A side road is one way. Each end that lies near another road is joined to it.
            if let a = nearest(road[0], in: 0..<main, within: 9) { link(a, first) }
            if let b = nearest(road[road.count - 1], in: 0..<main, within: 9) { link(nodes.count - 1, b) }
        }
        for i in main..<max(nodes.count, main) { for j in main..<nodes.count where i != j && simd_distance(nodes[i], nodes[j]) < 1 { link(i, j) } }
    }
    private func nearest(_ p: Vec3, in range: Range<Int>, within limit: Float = .infinity) -> Int? {
        func far(_ i: Int) -> Float { let d = nodes[i] - p; return simd_length(Vec3(d.x, d.y * 2.5, d.z)) }          // a floor above or below is not near
        return range.min { far($0) < far($1) }.flatMap { far($0) <= limit ? $0 : nil }
    }

    // MARK: Each frame

    func update(world: World, dt: Float) {
        clock += dt; stepAge += dt; wait -= dt
        if let lastYaw { looked += abs(atan2(sin(world.camera.yaw - lastYaw), cos(world.camera.yaw - lastYaw))) }
        lastYaw = world.camera.yaw
        guard wait <= 0 else { return }
        wait = 0.2
        let next = enabled && world.phase == .playing && world.cutscene == nil ? Self.next(world, looked: looked) : nil
        if next?.id != step?.id { stepAge = 0 }
        step = next; pace = world.player.mount == nil ? 0 : max(world.player.velocity.flat.length, 1)
        trail = []; headings = []; distance = 0
        guard let goal = next?.target else { return }
        let way = road(from: world.player.position, to: goal)
        distance = zip(way, way.dropFirst()).reduce(0) { $0 + simd_distance($1.0, $1.1) }
        lay(way, on: world.collision)
        if let r = riding(world, way) { step?.title = r.title; step?.how = r.how }
    }

    /// The first ride's three short lessons, and a word about the ride when the way is long. The lights go on leading to the same place.
    private func riding(_ w: World, _ way: [Vec3]) -> (title: String, how: String)? {
        if let mount = w.player.mount {
            switch w.progress.rideLesson {
            case 0: return ("Ride along", "Push the pad the way you want to go. The \(mount.kind.name) picks up speed.")
            case 1: return ("Hop", "Tap Hop to jump over bumps and gaps. Tap it again in the air for a trick.")
            case 2: return ("Boost", "Tap Boost for a burst of speed. It needs a moment to come back.")
            default: return nil
            }
        }
        guard distance > Self.longWay, let ride = w.rides.status(w), ride.usable else { return nil }
        var gone: Float = 0                                                  // not when there is climbing to do right ahead
        for (a, b) in zip(way, way.dropFirst()) where gone < 24 { gone += simd_distance(a, b); if w.rides.isQuiet(b, w) { return nil } }
        return ("Hop on the \(ride.kind.name)", "Hold Dash, or tap Ride. \(Int(distance.rounded())) metres from here.")
    }

    /// The shortest way along known roads, or a straight line when that is just as good.
    func road(from start: Vec3, to goal: Vec3) -> [Vec3] {
        let all = 0..<nodes.count, direct = simd_distance(start, goal)
        guard direct > 7, let a = nearest(start, in: all), let b = nearest(goal, in: all), a != b else { return [start, goal] }
        var best = [Float](repeating: .infinity, count: nodes.count), from = [Int](repeating: -1, count: nodes.count), open: Set<Int> = [a]
        best[a] = 0
        while let i = open.min(by: { best[$0] < best[$1] }) {
            open.remove(i); if i == b { break }
            for e in edges[i] where best[i] + e.length < best[e.to] { best[e.to] = best[i] + e.length; from[e.to] = i; open.insert(e.to) }
        }
        guard best[b] < .infinity else { return [start, goal] }
        var way = [b]; while let i = way.last, from[i] >= 0 { way.append(from[i]) }
        var points = way.reversed().map { nodes[$0] }
        // Do not send anybody back to a node they have just passed.
        while points.count > 1, simd_distance(start, points[1]) < simd_distance(points[0], points[1]) + 0.4 { points.removeFirst() }
        return [start] + points + [goal]
    }

    /// Lights at even steps counted from the goal, so they stand still while the player walks past them.
    private func lay(_ way: [Vec3], on ground: CollisionWorld) {
        var left = distance.truncatingRemainder(dividingBy: spacing), walked: Float = 0
        for (a, b) in zip(way, way.dropFirst()) {
            let length = simd_distance(a, b); guard length > 0.01 else { continue }
            while left <= length {
                let at = walked + left; if at > reach { return }
                if at > 1.3, distance - at > 0.9 {
                    let p = a + (b - a) * (left / length), hit = ground.raycast(origin: p + Vec3(0, 1.5, 0), direction: Vec3(0, -1, 0), maxDistance: 3.2)
                    trail.append((hit?.point ?? p) + Vec3(0, Self.hover, 0)); headings.append((b - a) / length)
                }
                left += spacing
            }
            left -= length; walked += length
        }
    }

    // MARK: Drawing

    func emit(into s: inout FrameScene) {
        guard let step, let goal = step.target else { return }
        let shown = smoothstep01(stepAge / 0.6)
        for (i, p) in trail.enumerated() {
            // A pulse of light runs ahead along the way.
            let wave = pow(0.5 + 0.5 * sin(clock * 4.2 - Float(i) * 0.85), 3), d = headings[i], size = (0.8 + 0.2 * wave) * shown * (pace > 0 ? 1.45 : 1)
            let next = i + 1 < trail.count ? trail[i + 1] - p : d, slope = clamp(atan2(next.y, max(simd_length(next.flat), 0.1)), -0.7, 0.7)
            s.instances.append(RenderInstance(mesh: .guideArrow, transform: .translation(p + Vec3(0, 0.06 * wave, 0)) * .rotY(yawOf(d.flat)) * .rotX(slope + 0.5) * .scale(size), key: key(p), glow: 0.12 * wave))
        }
        let bob = sin(clock * 2.3) * 0.14, top = goal + Vec3(0, 2.55 + bob, 0)
        s.instances.append(RenderInstance(mesh: .lanternFlame, transform: .translation(top) * .rotY(clock * 1.4) * .scale(Vec3(0.8, 0.95, 0.8) * shown), key: 4_990_000, tint: Vec4(1, 0.6, 0.2, 1), glow: 1))
        s.lights.append(PointLight(position: top, radius: 6, color: Vec3(3.2, 1.9, 0.8) * shown))
    }
    /// The same light keeps the same key while it stands in one place.
    private func key(_ p: Vec3) -> UInt64 {
        let x = UInt64(bitPattern: Int64((p.x * 2).rounded())) & 0xFFFF, z = UInt64(bitPattern: Int64((p.z * 2).rounded())) & 0xFFFF
        return 0x4A00_0000_0000 | x << 16 | z
    }

    // MARK: What comes next

    static func next(_ w: World, looked: Float) -> GuideStep? {
        let log = w.questLog
        guard let main = log.tracked else { return nil }
        // The boss is free but the player has not left yet.
        if let r = Guardian.allCases.last(where: { "main\($0.rawValue + 1)" == main.id }), w.region >= 0, w.region <= r.rawValue {
            return GuideStep(id: "gate", title: "Go through the gate", how: "The next world is on the other side.", target: QuestPlaces.gate(r, in: w.level)?.position)
        }
        if main.id == "main1" { return city(w, main) }
        if main.id == "main3" { return hearth(w, main) }
        if main.id == "main2" { return harbour(w, main) }
        guard main.id == "main0" else {
            guard let i = main.steps.firstIndex(where: { !$0.done }) else { return nil }
            return GuideStep(id: "\(main.id).\(i)", title: main.steps[i].text, how: main.title, target: main.steps[i].target)
        }
        return meadow(w, main, looked)
    }

    static func object(_ w: World, _ match: (ObjectKind) -> Bool) -> Vec3? { w.level.objects.first { match($0.kind) }?.position }
}

nonisolated extension MeshLibrary {
    /// The arrow that lies on the way ahead. The dark rim keeps it readable on pale sand and on grass alike.
    static func guideArrow() -> MeshBuilder {
        var b = MeshBuilder()
        for side in [Float(-1), 1] {
            let turn = simd_float4x4.translation(Vec3(side * 0.2, 0, 0)) * .rotY(-side * 0.82)
            b.box(Vec3(0.66, 0.05, 0.3), bevel: 0.02, .init(Pal.hex(0x0E3B44), .matte), turn * .translation(Vec3(0, -0.03, 0)))
            b.box(Vec3(0.54, 0.06, 0.17), bevel: 0.02, .init(Pal.hex(0xFF8A1E), .matte, emissive: 0.55), turn)
        }
        return b
    }
}
