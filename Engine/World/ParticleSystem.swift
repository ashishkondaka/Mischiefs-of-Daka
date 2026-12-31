import Foundation
import simd

enum ParticleEffect {
    case dust, jumpPuff, landPuff, dashTrail, swingArc, spinRing, hitSpark, stompBurst, enemyPoof, emberTrail, emberBurst
    case gust, seedFuse, explosion, glimmerPop, petalPop, chestOpen, lanternIgnite, lanternFire, checkpoint, springPuff, rockBreak
    case waterSplash, bossSlam, bossCharge, bossDeath, respawn, footGrass, sleepyFirefly
}

final class ParticleSystem {
    /// Everything on screen, ambient motes included.
    static let budget = 2600
    private static let moteCount = 220, poolSize = budget - moteCount

    private struct Particle {
        var position: Vec3, velocity: Vec3, tint: Vec3
        var age: Float, life: Float, size: Float, angle: Float, spin: Float, seed: Float
        var layer: Int32, tinted: Bool
    }
    private struct Mote {
        var position = Vec3.zero, color = Vec3.zero, shape = ParticleShape.soft
        var phase: Float = 0, period: Float = 8, seed: Float = 0, angle: Float = 0, alpha: Float = 0, velocity = Vec3.zero
        var alive = false
    }

    private var pool: [Particle] = []
    private var motes = [Mote](repeating: Mote(), count: ParticleSystem.moteCount)
    private var layers: [ParticleLayer] = []                          // recipes used so far, flattened
    private var recipes: [ParticleEffect: Range<Int>] = [:]
    private var output: [ParticleInstance] = []
    private var random = SeededRandom(0x51AB)
    private var time: Float = 0, cursor = 0
    private var center = Vec3.zero, hasCenter = false, motesPlaced = false

    var activeCount: Int { pool.count }

    init() {
        pool.reserveCapacity(Self.poolSize); output.reserveCapacity(Self.budget)
        layers.reserveCapacity(128)
    }

    func clear() { pool.removeAll(keepingCapacity: true); motesPlaced = false; for i in motes.indices { motes[i].alive = false; motes[i].alpha = 0 } }

    // MARK: Emission

    /// One-shot burst, or call every frame with `count` scaled for continuous effects.
    /// `scale` multiplies the particle count and, more gently, size and speed. Fractional counts are dithered over calls.
    func emit(_ effect: ParticleEffect, at p: Vec3, direction: Vec3 = .up, scale: Float = 1, tint: Vec3? = nil) {
        guard scale > 0, p.x.isFinite, p.y.isFinite, p.z.isFinite else { return }
        let distance = hasCenter ? (p - center).length : 0
        guard distance < 110 else { return }
        let thin: Float = distance < 35 ? 1 : lerp(1, 0.35, (distance - 35) / 75)
        let amount = min(scale, 3) * thin, grow = pow(min(scale, 4), 0.5)
        let axis = direction.length > 1e-4 ? direction.unit : .up, aim = Frame(axis), flat = Frame(.up)
        let sweep: Float = random.unit() < 0.5 ? 1 : -1
        var crescent = flat
        crescent.side = axis.flat.length > 0.05 ? axis.flat.unit : Vec3(0, 0, -1); crescent.other = simd_cross(crescent.side, .up) * sweep
        for l in recipe(effect) {
            let layer = layers[l]
            var n = layer.count > 1.01 || layer.trickle ? layer.count * amount : 1            // single flashes and rings never multiply
            n = floor(n + random.unit() * 0.999)
            if layer.minor, pool.count > Self.poolSize * 3 / 4 { n = 0 }
            let turn = random.unit() * 2 * .pi, total = max(n, 1)
            for i in 0..<Int(n) {
                let step = (Float(i) + 0.5 + random.range(-0.35, 0.35)) / total
                if layer.arc {
                    spawn(layer, l, p - crescent.side * 0.75, crescent, around: (step * 2 - 1) * 1.25, late: step * 0.08, grow, tint)
                } else {
                    spawn(layer, l, p, layer.level ? flat : aim, around: turn + step * 2 * .pi, late: 0, grow, tint)
                }
            }
        }
    }

    private func recipe(_ effect: ParticleEffect) -> Range<Int> {
        if let known = recipes[effect] { return known }
        let start = layers.count
        layers += ParticleLayer.recipe(for: effect)
        recipes[effect] = start..<layers.count
        return start..<layers.count
    }

    /// Emission axis with two perpendiculars.
    private struct Frame {
        var axis: Vec3, side: Vec3, other: Vec3
        init(_ a: Vec3) { axis = a; side = simd_cross(a, abs(a.y) < 0.9 ? .up : Vec3(1, 0, 0)).unit; other = simd_cross(a, side) }
    }

    private func spawn(_ layer: ParticleLayer, _ index: Int, _ p: Vec3, _ f: Frame, around: Float, late: Float, _ grow: Float, _ tint: Vec3?) {
        let axis = f.axis, outward = f.side * cos(around) + f.other * sin(around), ball = random.inSphere()
        var offset = ball * layer.radius * layer.jitter, heading = (axis * (1 - layer.spread) + ball.unit * layer.spread).unit
        if layer.ring || layer.arc {
            offset += outward * layer.radius
            heading = (heading * (1 - abs(layer.radial)) + outward * layer.radial).unit
            heading = lerp(heading, f.other * cos(around) - f.side * sin(around), layer.swirl)
        }
        let speed = random.range(layer.speed.lowerBound, layer.speed.upperBound) * grow
        let seed = random.unit()
        let q = Particle(position: p + (offset + axis * layer.raise) * grow, velocity: heading * speed + Vec3(0, layer.lift * grow, 0), tint: tint ?? .zero,
                         age: -late - random.range(layer.delay.lowerBound, layer.delay.upperBound), life: random.range(layer.life.lowerBound, layer.life.upperBound),
                         size: random.range(layer.size.lowerBound, layer.size.upperBound) * grow, angle: layer.upright ? 0 : seed * 2 * .pi,
                         spin: random.range(-1, 1) * layer.spin, seed: seed, layer: Int32(index), tinted: tint != nil && layer.tintable)
        if pool.count < Self.poolSize { pool.append(q) } else if !layer.minor { pool[cursor] = q; cursor = (cursor + 97) % Self.poolSize }
    }

    // MARK: Simulation

    /// Integrates, and keeps drifting ambient motes (pollen, spores, petals, embers) around the player from the region look.
    func update(world: World, dt: Float) {
        time += dt
        center = world.player.position; hasCenter = true
        integrate(dt)
        guard !world.level.regions.isEmpty else { return }
        let r = world.region >= 0 ? world.region : world.regionIndex(at: center)
        let region = world.level.regions[min(r, world.level.regions.count - 1)]
        updateMotes(around: center + Vec3(0, 2.5, 0) + yawForward(world.camera.yaw) * 3, shape: region.ambientParticle, color: region.ambientColor, dt: dt)
    }

    private func integrate(_ dt: Float) {
        let t = time
        var count = pool.count
        pool.withUnsafeMutableBufferPointer { pool in layers.withUnsafeBufferPointer { layers in
            var i = 0
            while i < count {
                pool[i].age += dt
                let age = pool[i].age
                if age >= pool[i].life { count -= 1; if i != count { pool[i] = pool[count] }; continue }
                if age > 0 {
                    let l = Int(pool[i].layer), p = pool[i].position, s = pool[i].seed * 40
                    var v = pool[i].velocity
                    v.y -= layers[l].gravity * dt
                    let chaos = layers[l].turbulence
                    if chaos > 0 {
                        v += Vec3(sin(p.y * 1.9 + t * 1.7 + s), 0.6 * sin(p.x * 2.1 + t * 1.3 + s * 1.7), sin(p.z * 1.7 - t * 1.5 + s * 2.3)) * (chaos * dt)
                    }
                    let drag = layers[l].drag
                    if drag > 0 { v *= exp(-drag * dt) }
                    pool[i].velocity = v
                    pool[i].position = p + v * dt
                    pool[i].angle += pool[i].spin * dt
                }
                i += 1
            }
        } }
        if count < pool.count { pool.removeLast(pool.count - count) }
        if cursor >= max(pool.count, 1) { cursor = 0 }
    }

    /// Motes live in a box that follows the player. They fade to nothing at its faces, so wrapping to the far side is invisible,
    /// and each one adopts the current region's look only while it is fully transparent.
    private func updateMotes(around c: Vec3, shape: ParticleShape, color: Vec3, dt: Float) {
        let half = Vec3(15, 7.5, 15), wind = Vec3(0.45 + 0.35 * sin(time * 0.13), 0, 0.30 * cos(time * 0.17))
        for i in motes.indices {
            var m = motes[i]
            if !m.alive {
                m.seed = random.unit(); m.period = random.range(6, 12)
                m.phase = motesPlaced ? 0 : random.unit()                                      // first fill starts mid-flight
                m.position = c + Vec3(random.range(-1, 1), random.range(-1, 1), random.range(-1, 1)) * half
                m.angle = random.range(0, 2 * .pi); m.shape = shape; m.color = color; m.alive = true
            }
            m.phase += dt / m.period
            if m.phase >= 1 { m.alive = false; m.alpha = 0; motes[i] = m; continue }
            let s = m.seed * 2 * .pi, w = time * (0.6 + m.seed)
            var v = wind
            switch m.shape {
            case .petal, .leaf:
                v = wind * 1.6 + Vec3(sin(w * 1.9 + s) * 0.55, -0.45 - 0.35 * m.seed + 0.22 * sin(w * 3.8 + s), cos(w * 1.6 + s) * 0.55)
                m.angle += (1.2 + sin(w * 1.9 + s) * 2.2) * dt * (m.seed > 0.5 ? 1 : -1)
            case .spark: v = wind * 1.2 + Vec3(sin(w * 2.3 + s) * 0.4, 0.7 + 0.8 * m.seed, cos(w * 2.0 + s) * 0.4)
            case .smoke, .ring: v = wind * 0.9 + Vec3(0, 0.05, 0); m.angle += 0.08 * dt
            case .droplet: v = wind + Vec3(0, -5.5 - m.seed, 0)
            case .soft, .star: v = wind * 0.5 + Vec3(sin(w * 1.1 + s) * 0.22, 0.10 + 0.16 * sin(w * 0.7 + s), cos(w * 0.9 + s) * 0.22)
            }
            m.velocity = v; m.position += v * dt
            let d = m.position - c
            m.position -= 2 * half * (d / (2 * half)).rounded(.toNearestOrAwayFromZero)
            let edge = (half - abs(m.position - c)) / (half * 0.3)
            m.alpha = smoothstep01(edge.x) * smoothstep01(edge.y) * smoothstep01(edge.z) * smoothstep01(m.phase * 6) * smoothstep01((1 - m.phase) * 6)
            motes[i] = m
        }
        motesPlaced = true
    }

    // MARK: Drawing

    /// Appends this frame's sprites. The renderer depth-sorts them together with everyone else's.
    func emit(into scene: inout FrameScene) {
        let eye = scene.camera.position, forward = (scene.camera.target - eye).unit
        output.removeAll(keepingCapacity: true)
        for p in pool where p.age > 0 { appendSprite(p, eye, forward) }
        appendMotes(eye, forward)
        if scene.particles.isEmpty { scene.particles = output } else { scene.particles += output }
    }

    /// Fades sprites that are about to fill the lens and skips those behind it.
    @inline(__always) private func lensFade(_ p: Vec3, _ radius: Float, _ eye: Vec3, _ forward: Vec3) -> Float {
        smoothstep01((simd_dot(p - eye, forward) - 0.35 - radius * 0.5) / (0.9 + radius * 1.5))
    }

    private func appendSprite(_ p: Particle, _ eye: Vec3, _ forward: Vec3) {
        layers.withUnsafeBufferPointer { layers in
            let l = Int(p.layer), u = p.age / p.life
            let size = p.size * layers[l].grow.at(u)
            let fade = lensFade(p.position, size, eye, forward)
            var alpha = layers[l].alpha * smoothstep01(u / layers[l].fadeIn) * (1 - smoothstep01((u - layers[l].fadeOut) / (1 - layers[l].fadeOut))) * fade
            let flicker = layers[l].flicker
            if flicker > 0 { alpha *= 1 - flicker * (0.5 + 0.5 * sin(p.age * (11 + 9 * p.seed) + p.seed * 50)) }
            guard alpha > 0.004, size > 0.002 else { return }
            var color = layers[l].color.at(u)
            if p.tinted {                                                                     // keep the layer's brightness, take the caller's hue
                let hue = p.tint / max(p.tint.max(), 1e-3)
                color = hue * color.max() * 0.85 + color * 0.15
            }
            output.append(ParticleInstance(positionSize: Vec4(p.position, size), color: Vec4(color, min(alpha, 1)),
                                           velocityStretch: Vec4(p.velocity, layers[l].stretch),
                                           shape: Vec4(Float(layers[l].shape.rawValue), p.angle, layers[l].additive, p.seed)))
        }
    }

    private func appendMotes(_ eye: Vec3, _ forward: Vec3) {
        for m in motes where m.alpha > 0.01 {
            let style = MoteStyle(m.shape)
            let size = style.size * (0.7 + 0.6 * m.seed)
            var alpha = m.alpha * style.alpha * lensFade(m.position, size, eye, forward)
            if style.twinkle > 0 { alpha *= 1 - style.twinkle * (0.5 + 0.5 * sin(time * (1.6 + 2.4 * m.seed) + m.seed * 60)) }
            guard alpha > 0.006 else { continue }
            let shade = 0.8 + 0.4 * m.seed
            output.append(ParticleInstance(positionSize: Vec4(m.position, size), color: Vec4(m.color * (style.boost * shade), alpha),
                                           velocityStretch: Vec4(m.velocity, style.stretch), shape: Vec4(Float(m.shape.rawValue), m.angle, style.glow ? 1 : 0, m.seed)))
        }
    }

    private struct MoteStyle {
        var size: Float, alpha: Float, boost: Float, twinkle: Float, stretch: Float, glow: Bool
        init(_ shape: ParticleShape) {
            (size, alpha, boost, twinkle, stretch, glow) = switch shape {
            case .soft: (0.075, 0.90, 2.0, 0.75, 0, true)
            case .spark: (0.070, 1.0, 3.2, 0.55, 0.6, true)
            case .star: (0.080, 0.9, 2.2, 0.90, 0, true)
            case .petal: (0.115, 0.95, 1.0, 0, 0, false)
            case .leaf: (0.120, 0.95, 1.0, 0, 0, false)
            case .ring: (0.120, 0.30, 1.4, 0.60, 0, true)
            case .smoke: (1.100, 0.07, 1.0, 0, 0, false)
            case .droplet: (0.030, 0.55, 1.0, 0, 0.8, false)
            }
        }
    }
}
