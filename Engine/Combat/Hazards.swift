import Foundation
import simd

/// Things that hurt the ground they are on, for the heavy Gloams and the gate guardians: waves to jump and marked spots to leave.
/// Every one of them is announced on the floor first.
final class Hazards {
    enum Style { case ink, thorns, spores, spark }
    struct Ring { var center: Vec3, radius: Float, speed: Float, limit: Float, serial: Int, style: Style, age: Float = 0, hit = false }
    struct Mark { var center: Vec3, radius: Float, delay: Float, serial: Int, style: Style, age: Float = 0, struck = false }
    private(set) var rings: [Ring] = [], marks: [Mark] = []
    private var serial = 0, clock: Float = 0
    private static let linger: Float = 0.55

    func ring(at p: Vec3, speed: Float = 7.5, limit: Float = 9, style: Style = .ink) {
        serial += 1
        if rings.count >= 6 { rings.removeFirst() }
        rings.append(Ring(center: p, radius: 0.9, speed: speed, limit: limit, serial: serial, style: style))
    }
    func mark(at p: Vec3, radius: Float = 1.25, delay: Float, style: Style) {
        serial += 1
        if marks.count >= 24 { marks.removeFirst() }
        marks.append(Mark(center: p, radius: radius, delay: delay, serial: serial, style: style))
    }
    func clear() { rings.removeAll(keepingCapacity: true); marks.removeAll(keepingCapacity: true) }

    func update(world: World, dt: Float) {
        guard !rings.isEmpty || !marks.isEmpty else { return }
        clock += dt
        let hero = world.player.position, live = world.phase == .playing
        for i in rings.indices {
            rings[i].age += dt                                          // gathers pace, so standing near the impact is survivable
            let pace = rings[i].speed * lerp(0.35, 1, smoothstep01(rings[i].age / 0.6))
            rings[i].radius += pace * dt
            let r = rings[i], d = (hero - r.center).flat.length
            if !r.hit, live, abs(d - r.radius) < 0.26 + pace * dt * 0.5, hero.y < r.center.y + 0.42, hero.y > r.center.y - 1 {
                rings[i].hit = world.player.takeDamage(1, from: r.center, world: world)
            }
        }
        for i in marks.indices {
            marks[i].age += dt
            guard !marks[i].struck, marks[i].age >= marks[i].delay else { continue }
            marks[i].struck = true
            let m = marks[i]
            switch m.style {
            case .thorns: world.particles.emit(.rockBreak, at: m.center + Vec3(0, 0.2, 0), scale: 0.7); world.play(.breakWood, at: m.center)
            case .spores: world.particles.emit(.springPuff, at: m.center, scale: 2); world.play(.spring, at: m.center)
            case .spark: world.particles.emit(.explosion, at: m.center + Vec3(0, 0.2, 0), scale: 0.6, tint: Vec3(0.7, 1.1, 2)); world.play(.explosion, at: m.center); world.shake(0.16)
            case .ink: world.particles.emit(.bossSlam, at: m.center, scale: 0.6); world.play(.bossSlam, at: m.center)
            }
            if live, (hero - m.center).flat.length < m.radius + Tuning.playerRadius * 0.2, hero.y < m.center.y + 1.7, hero.y > m.center.y - 1 { world.player.takeDamage(1, from: m.center, world: world) }
        }
        rings.removeAll { $0.radius > $0.limit }; marks.removeAll { $0.age > $0.delay + Self.linger }
    }

    // MARK: Drawing (instance keys 9_000...9_999)

    private static func color(_ s: Style) -> Vec4 {
        switch s { case .ink: Vec4(1.5, 0.45, 0.8, 1); case .thorns: Vec4(1.5, 0.5, 0.45, 1); case .spores: Vec4(0.5, 1.3, 1.5, 1); case .spark: Vec4(0.7, 1.1, 2, 1) }
    }
    func emit(into scene: inout FrameScene) {
        for r in rings {
            let n = 40, fade = smoothstep01((r.limit - r.radius) / 2.5), width = 2 * .pi * r.radius / Float(n)
            for i in 0..<n {
                let a = Float(i) / Float(n) * 2 * .pi, wave = 0.8 + 0.2 * sin(clock * 18 + Float(i) * 1.7)
                let m = simd_float4x4.translation(r.center + yawForward(a) * r.radius + Vec3(0, 0.02, 0)) * .rotY(a) * .scale(Vec3(width * 1.04, 0.95 * wave * fade + 0.03, 0.95 * smoothstep01(r.radius / 1.6)))
                scene.instances.append(RenderInstance(mesh: .crestWave, transform: m, key: UInt64(9_000 + (r.serial % 12) * 40 + i), tint: Self.color(r.style), glow: 0.15))
            }
        }
        for m in marks {
            let k = UInt64(m.serial % 96), u = min(m.age / m.delay, 1), tint = Self.color(m.style)
            if !m.struck {                                              // a stain that fills up to its rim, then goes off
                let r = m.radius, inner = r * 3.7 * smoothstep01(u) + 0.02
                scene.instances.append(RenderInstance(mesh: .inkTide, transform: .translation(m.center + Vec3(0, 0.02, 0)) * .rotY(Float(m.serial)) * .scale(Vec3(r, 1, r) * smoothstep01(m.age / 0.18) + 0.01), key: 9_500 + k, tint: tint, glow: 0.3 + 0.4 * u))
                scene.instances.append(RenderInstance(mesh: .gloamShot, transform: .translation(m.center + Vec3(0, 0.04, 0)) * .rotY(1) * .scale(Vec3(inner, 0.09, inner)), key: 9_600 + k, tint: tint, glow: 0.4 + u * 1.2))
                for i in 0..<10 {                                     // and a rim of motes, so it reads in tall grass too
                    let p = m.center + yawForward(Float(i) * 0.628 + m.age) * r + Vec3(0, 0.3 + 0.35 * u, 0)
                    scene.sprite(.soft, at: p, size: 0.13 + 0.09 * u, color: tint.xyz * 1.5, alpha: 0.35 + 0.65 * u)
                }
                if m.style == .spark { scene.sprite(.soft, at: m.center + Vec3(0, 0.3 + (1 - u) * 6, 0), size: 0.35 + u * 0.3, color: Vec3(1.2, 2, 4), alpha: u) }
            } else {
                let t = (m.age - m.delay) / Self.linger, up = smoothstep01(t * 9) * (1 - smoothstep01((t - 0.55) / 0.45))
                if m.style == .thorns { scene.instances.append(RenderInstance(mesh: .thornBurst, transform: .translation(m.center) * .rotY(Float(m.serial) * 1.9) * .scale(Vec3(m.radius, m.radius * 1.15 * up + 0.01, m.radius)), key: 9_700 + k, glow: 0.2)) }
                if m.style == .spark, t < 0.4 {                         // one crooked bolt
                    let w = 1 - t * 2.5, n = 64
                    for i in 0..<n {
                        let y = Float(i) / Float(n - 1) * 8.5, f = y * 0.75, j = Int32(f), u = f - Float(j)
                        func kink(_ q: Int32) -> Vec3 { q == 0 ? .zero : Vec3(Noise.hash(q, Int32(k), 1) - 0.5, 0, Noise.hash(q, Int32(k), 2) - 0.5) * 1.5 }
                        scene.sprite(.soft, at: m.center + lerp(kink(j), kink(j + 1), u) + Vec3(0, y, 0), size: 0.15 * w + 0.02, color: Vec3(3.2, 4.6, 8), alpha: w)
                    }
                    scene.sprite(.soft, at: m.center + Vec3(0, 0.4, 0), size: 2.2 * w, color: Vec3(0.8, 1.3, 2.6), alpha: 0.5 * w)
                }
                if t < 0.5 { scene.lights.append(PointLight(position: m.center + Vec3(0, 0.8, 0), radius: 6, color: tint.xyz * 2.4 * (1 - t * 2))) }
            }
        }
    }
}
