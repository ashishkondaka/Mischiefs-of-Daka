import Foundation
import simd

/// What goes about its own business in Neverdusk: people in the rain, small carriers over the streets, steam, drips and the rain itself.
/// Nothing here has a state or a body: every place follows from the time and from where the hero is, and everybody makes room for him.
enum CityLife {
    /// Walks up and down in grid metres, all of them on flat ground and clear of furniture.
    private static let lanes: [(a: Vec3, b: Vec3, people: Int)] = [
        (Vec3(-2.7, 6, 1), Vec3(-2.7, 6, 45), 4), (Vec3(1.9, 6, 45), Vec3(1.9, 6, 7), 4), (Vec3(-29, 6, 26), Vec3(-17, 6, 10.5), 1),
        (Vec3(-113.6, 9, 83), Vec3(-113.6, 9, 98), 1), (Vec3(-101.4, 9, 85), Vec3(-101.4, 9, 97.6), 1),
        (Vec3(85.6, 19, 61), Vec3(85.6, 19, 99), 3), (Vec3(77.4, 19, 98), Vec3(77.4, 19, 81), 2), (Vec3(-34, 0, 122.8), Vec3(-60, 0, 123.4), 2), (Vec3(-40, 0, 132), Vec3(-28, 0, 134), 1)]
    private static let coats: [Vec3] = [Vec3(0.55, 0.62, 0.82), Vec3(0.95, 0.70, 0.52), Vec3(0.62, 0.80, 0.74), Vec3(0.86, 0.60, 0.68), Vec3(0.90, 0.86, 0.74)]
    private static let traffic: [(road: RideRoad, every: Float)] = [LevelGrotto.westway, LevelGrotto.highLine, LevelGrotto.dryCanal, LevelGrotto.homeward, LevelGrotto.choir].map { ($0, 46) }

    static func emit(into s: inout FrameScene, world: World) {
        let hero = world.player.position; guard world.regionIndex(at: hero) == 1 else { return }
        people(&s, hero, riding: world.player.mount != nil); carriers(&s, hero); gloams(&s, world); weather(&s)
    }

    private static func people(_ s: inout FrameScene, _ hero: Vec3, riding: Bool) {
        var id: UInt64 = 0; let sheet = Anchor.sheet[1], room: Float = riding ? 4.2 : 1.7
        for (l, lane) in lanes.enumerated() {
            let a = City.at(lane.a.x, lane.a.z, lane.a.y) + sheet, b = City.at(lane.b.x, lane.b.z, lane.b.y) + sheet, d = b - a, long = d.length, u = d / long
            for i in 0..<lane.people {
                id += 1; let h = Noise.hash(Int32(l), Int32(i), 3), pace = 0.62 + 0.5 * Noise.hash(Int32(l), Int32(i), 4), lap = 2 * long + 8          // four metres' worth of standing about at either end
                var x = (s.time * pace + (Float(i) + h * 0.6) / Float(lane.people) * lap).truncatingRemainder(dividingBy: lap), turn: Float = 0
                let still = x < 4 || (x > long + 4 && x < long + 8); turn = smoothstep01((x - 1.4) / 1.2) - smoothstep01((x - long - 5.4) / 1.2)
                x = x < long + 4 ? clamp(x - 4, 0, long) : clamp(2 * long + 8 - x, 0, long)
                var p = a + u * x + yawRight(yawOf(u)) * (0.5 * sin(x * 0.31 + h * 9)); let back = (s.camera.position - hero).flat, k = clamp(simd_dot((p - hero).flat, back) / max(simd_length_squared(back), 0.1), 0, 1.1)
                let from = (p - hero).flat - back * k, near = from.length                 // nor does anybody stand in the picture
                if near < room, abs(p.y - hero.y) < 2 { p += (near > 0.05 ? from / near : yawRight(yawOf(u))) * (room - near) * 0.85 }
                guard simd_distance(p, s.camera.position) < 40 else { continue }
                let step = still ? 0 : s.time * pace * 5.2, yaw = yawOf(u) + .pi * (1 - turn)
                let t = simd_float4x4.translation(p + Vec3(0, still ? 0 : 0.035 * abs(sin(step)), 0)) * .rotY(yaw) * .rotZ(still ? 0.02 * sin(s.time + h * 6) : 0.045 * sin(step)) * .rotX(still ? 0 : -0.05) * .scale(0.94 + 0.12 * h)
                s.instances.append(RenderInstance(mesh: [.cityWalkerA, .cityWalkerA, .cityWalkerB, .cityWalkerC][(l + i * 3) % 4], transform: t, key: 8_400_000 + id, tint: Vec4(coats[(l * 2 + i) % coats.count], 1)))
            }
        }
    }

    /// The Gloams of this town have wound themselves into stolen signs. The light stutters while they gather themselves to strike.
    private static func gloams(_ s: inout FrameScene, _ world: World) {
        for e in world.enemies.enemies where e.alive && simd_distance(e.position, s.camera.position) < 40 {
            let r = e.traits.radius * (e.flies ? 0.66 : e.kind == .lidling ? 0.84 : 1), big = e.kind == .stovegut, hue = [City.Hue.sea, City.Hue.rose, City.Hue.amber][e.id % 3]
            let stutter: Float = e.warning ? (sin(s.time * 47) > 0 ? 1.5 : 0.25) : e.helpless ? 0.2 : sin(s.time * 1.9 + Float(e.id)) > 0.985 ? 0.3 : 1
            let swell = Vec3(1 - e.squash * 0.5, 1 + e.squash, 1 - e.squash * 0.5) * r * Vec3(big ? 1.02 : 0.98, big ? 0.95 : 0.85, big ? 1.02 : 0.98)
            s.instances.append(RenderInstance(mesh: .cityGloamTube, transform: .translation(e.chest + Vec3(0, e.flies ? 0.05 : -0.04, 0)) * .rotY(e.yaw + (e.flies ? s.time * 0.6 : 0)) * .rotZ(0.12) * .rotation(e.roll, e.rollAxis) * .scale(swell), key: 8_600_000 + UInt64(e.id), tint: Vec4(hue * stutter, smoothstep01((simd_distance(e.chest, s.camera.position) - 0.9) / 0.9))))
        }
    }

    private static func carriers(_ s: inout FrameScene, _ hero: Vec3) {
        var id: UInt64 = 0; let sheet = Anchor.sheet[1]
        for (r, lane) in traffic.enumerated() {
            let line = lane.road.line, last = Float(line.count - 1), long = lane.road.length, n = max(Int(long / lane.every), 1)
            for way in 0..<2 { for i in 0..<n {
                id += 1; let u = (s.time * (5.2 + Float((r + way) % 3) * 0.7) / long + (Float(i) + 0.37 * Float(way)) / Float(n)).truncatingRemainder(dividingBy: 1), t = way == 0 ? u : 1 - u
                let f = t * last, k = min(Int(f), line.count - 2), mid = lerp(line[k], line[k + 1], f - Float(k)) + sheet
                guard simd_distance(mid, s.camera.position) < 70 else { continue }
                // They keep to their side, rise as he comes and let him through underneath.
                let d = (line[k + 1] - line[k]).unit * (way == 0 ? 1 : -1), right = yawRight(yawOf(d)), away = 1 - smoothstep01(((mid - hero).flat.length - 5) / 16), end = 1 - smoothstep01(min(u, 1 - u) * long / 14)
                let p = mid + right * (1.9 + 0.9 * away) + Vec3(0, 0.75 + 0.07 * sin(s.time * 1.7 + Float(id)) + 3.3 * away + 7 * end, 0), solid = smoothstep01(min(u, 1 - u) * long / 6); guard solid > 0.02 else { continue }
                let frame = simd_float4x4.translation(p) * .rotY(yawOf(d) - .pi / 2) * .rotZ(-0.10 * away) * .scale(0.62), tint = Vec4(1, 1, 1, solid)
                s.instances.append(RenderInstance(mesh: .cityCarrier, transform: frame, key: 8_500_000 + id * 2, tint: tint)); if id % 3 != 0, simd_distance(p, s.camera.position) < 40 { s.instances.append(RenderInstance(mesh: .cityCrates, transform: frame * .scale(1.05), key: 8_500_001 + id * 2, tint: tint)) }
                s.sprite(.soft, at: p + d * 0.95, size: 0.20, color: Vec3(2.6, 1.7, 0.8), alpha: 0.8 * solid); s.sprite(.soft, at: p - d * 0.95, size: 0.16, color: Vec3(2.4, 0.5, 0.35), alpha: 0.7 * solid)
            } }
        }
    }

    private static func weather(_ s: inout FrameScene) {
        let eye = s.camera.position, look = (s.camera.target - eye).unit, sheet = Anchor.sheet[1]
        for (i, v) in City.vents.enumerated() { let p = v + sheet, far = simd_distance(p, eye); guard far < 30, simd_dot((p - eye) / max(far, 0.1), look) > 0.2 else { continue }
            for q in 0..<5 {
                let u = (s.time * 0.23 + Float(q) / 5 + Float(i) * 0.37).truncatingRemainder(dividingBy: 1)
                s.sprite(.smoke, at: p + Vec3(0.35 * u * sin(s.time * 0.5 + Float(i + q)), 0.1 + 2.5 * u, 0.3 * u * cos(s.time * 0.4 + Float(q))), size: 0.22 + 0.85 * u, color: Vec3(0.34, 0.34, 0.40), alpha: 0.20 * sin(u * .pi) * (1 - smoothstep01((far - 20) / 10)), angle: Float(q) * 1.7 + u, additive: 0.25)
            }
        }
        for (i, e) in City.eaves.enumerated() { let a = e.a + sheet, b = e.b + sheet; guard simd_distance((a + b) * 0.5, eye) < 13 else { continue }
            for q in 0..<6 {
                let beat = s.time * 0.9 + Noise.hash(Int32(i), Int32(q), 5) * 7, n = beat.rounded(.down), u = beat - n, fall = 4.9 * u * u * 1.3, x = Noise.hash(Int32(i * 7 + q), Int32(n) & 1023, 6); guard fall < e.fall else { continue }
                s.streak(at: lerp(a, b, x) - Vec3(0, fall, 0), size: 0.012, velocity: Vec3(0, -9 * u, 0), color: Vec3(0.75, 0.82, 0.95), alpha: 0.5)
            }
        }
        // Rain in a box that goes with the lens; each drop keeps its own column of the world.
        let wind = Vec3(1.1, -15, 0.5), box = Vec3(18, 13, 18)
        for i in 0..<150 {
            let h = Vec3(Noise.hash(Int32(i), 1, 7), Noise.hash(Int32(i), 2, 7), Noise.hash(Int32(i), 3, 7)), q = h * box + wind * s.time - eye - look * 7
            let wrapped = q - (q / box).rounded(.down) * box - box * 0.5, p = eye + look * 7 + wrapped, far = simd_distance(p, eye); guard far > 1.6 else { continue }
            s.streak(at: p, size: 0.0075 + 0.0006 * far, velocity: wind, color: Vec3(0.60, 0.70, 0.88), alpha: 0.26 * (1 - smoothstep01((far - 9) / 7)))
        }
    }
}

private extension FrameScene {
    /// A drop drawn out along the way it falls.
    mutating func streak(at p: Vec3, size: Float, velocity: Vec3, color: Vec3, alpha: Float) {
        particles.append(ParticleInstance(positionSize: Vec4(p, size), color: Vec4(color, alpha), velocityStretch: Vec4(velocity, 6), shape: Vec4(Float(ParticleShape.soft.rawValue), 0, 0.4, 0.5)))
    }
}
