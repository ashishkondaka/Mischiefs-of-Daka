import Foundation
import simd

/// How the gate keepers look: each a few rigid parts moved by the fight's own state.
extension GateGuardian {
    func emit(into scene: inout FrameScene, world: World) {
        if who == .cliffs { HarbourWeather.emit(into: &scene, rides: world.level.rides, clock: world.time, fury: 1 - 0.75 * shrink) }      // the storm is his
        guard (gate - scene.camera.target).length < 75 else { return }
        let base = UInt64(10_000 + id * 16)
        let squash = jolt.squash(squash), shift = simd_float4x4.translation(jolt.shift), beat = 1 + squash, side = 1 - squash * 0.5
        var parts: [RenderInstance] = []
        defer { scene.instances += parts }
        func part(_ mesh: MeshID, _ n: UInt64, _ m: simd_float4x4, tint: Vec4 = .one, glow: Float = 0, flash f: Float? = nil) {
            parts.append(RenderInstance(mesh: mesh, transform: mesh == .gateSnare || mesh == .hedgeRoot ? m : shift * m, key: base + n, tint: tint, flash: f ?? flash * 0.8, glow: glow))
        }
        if hold > 0.02 {                                             // what keeps the gate shut
            let t: Vec4 = who == .meadow ? Vec4(1, 1.15, 0.8, 1) : who == .grotto ? Vec4(0.6, 1.3, 1.4, 1) : Vec4(0.8, 0.95, 1.6, 1)
            part(.gateSnare, 0, .trs(gate + out * 0.55 + Vec3(0, (hold - 1) * 1.4, 0), yaw: gateYaw) * .scale(Vec3(1, max(hold, 0.02), 1)), tint: t, glow: engaged ? 0.35 + 0.25 * sin(clock * 3) : 0.1, flash: 0)
        }
        let small = shrink, asleep = act == .asleep
        let angry = Vec4(lerp(Vec3(1, 1, 1), Vec3(1.35, 0.8, 0.8), rage), 1), doze = asleep ? sin(clock * 1.1) * 0.02 : 0
        let gold = act == .freeing ? smoothstep01(time / 1.4) * (1 - small) : 0
        let size = lerp(who == .cliffs ? 1.3 : who == .grotto ? 1.12 : 1, who == .meadow ? 0.2 : who == .grotto ? 0.3 : 0.24, small)
        var feet = position
        if small > 0 { feet = lerp(position, Vec3(position.x, arena.cells.isEmpty ? gate.y : arena.center.y, position.z) + yawRight(gateYaw) * 2.2, small) }
        let hop = small == 1 ? abs(sin(clock * 3.2)) * 0.12 : 0
        let look = small == 1 ? yawOf((world.player.position - feet).flat) : yaw
        switch who {
        case .meadow: hedge(feet, look, hop, size, beat, side, angry, gold, doze, asleep, { part($0, $1, $2, tint: $3, glow: $4, flash: $5) }, &scene)
        case .grotto: choir(feet, look, hop, size, beat, side, angry, gold, asleep, { part($0, $1, $2, tint: $3, glow: $4, flash: $5) }, &scene)
        case .cliffs: kite(feet, look, hop, size, beat, side, angry, gold, asleep, { part($0, $1, $2, tint: $3, glow: $4, flash: $5) }, &scene)
        }
        if isOpen || act == .closing {                              // the heart, bare
            let u = act == .closing ? 1 - smoothstep01(time / 0.7) : smoothstep01(time * 3), p = heart, throb = 1 + 0.08 * sin(clock * 9)
            part(.guardianHeart, 1, .translation(p) * .rotY(clock * 1.4) * .scale((who == .meadow ? 1.25 : 1.05) * u * throb + 0.001), glow: 0.8, flash: flash)
            scene.sprite(.soft, at: p, size: 2.1 * u * throb, color: Vec3(3.2, 1.9, 0.6), alpha: 0.35)
            scene.sprite(.ring, at: p, size: 1.3 + (clock * 0.9).truncatingRemainder(dividingBy: 1) * 1.1, color: Vec3(2.6, 1.7, 0.6), alpha: (1 - (clock * 0.9).truncatingRemainder(dividingBy: 1)) * 0.6 * u)
            scene.lights.append(PointLight(position: p, radius: 9, color: Vec3(5, 3, 1.1) * u))
        }
        if warning {                                                // the star that says: counter now
            let p = (who == .cliffs ? position : position + Vec3(0, who == .meadow ? 4.1 : 3.2, 0)), s = 0.7 + 0.3 * sin(clock * 30)
            scene.sprite(.star, at: p, size: 0.9 * s, color: Vec3(1.6, 0.05, 0.1), angle: clock * 3, additive: 0)
            scene.sprite(.star, at: p, size: 0.5 * s, color: Vec3(7, 4.5, 1.4), angle: clock * 3, additive: 0)
        }
        if let beam {
            let k = 1 - smoothstep01(beam.age / 0.7), n = 40
            for i in 0...n { scene.sprite(.soft, at: lerp(beam.from, beam.to, Float(i) / Float(n)), size: (0.16 + 0.1 * k) * (0.8 + 0.2 * sin(Float(i) + clock * 40)), color: Vec3(7, 5.2, 2.4), alpha: k) }
            for i in 0..<7 { let a = Float(i) * 0.9 + clock * 2; scene.sprite(.spark, at: beam.to + Vec3(cos(a), sin(a), 0) * (0.3 + beam.age), size: 0.3 * k + 0.05, color: Vec3(5, 3.6, 1.6), alpha: k, angle: a) }
            scene.lights.append(PointLight(position: beam.to, radius: 10, color: Vec3(7, 5, 2) * k))
        }
        if spent, who != .meadow, fighting, act != .open, revealed <= 0, lowered <= 0 {      // winded: now is the time to answer
            let u = (clock * 0.8).truncatingRemainder(dividingBy: 1)
            for p in who == .grotto ? echoes.map({ $0.position + Vec3(0, 3.3, 0) }) : [position + Vec3(0, 2.6, 0)] { scene.sprite(.ring, at: p, size: 0.25 + u * 0.5, color: Vec3(2.8, 2, 0.8), alpha: 0.9 * (1 - u)); scene.sprite(.soft, at: p, size: 0.24, color: Vec3(3.4, 2.2, 0.8), alpha: 0.8) }
        }
        if noteAge < 1.2 {                                          // rings of sound or turned wind
            for i in 0..<3 { let a = noteAge - Float(i) * 0.14; if a > 0 { scene.sprite(.ring, at: noteAt, size: a * 7, color: who == .grotto ? Vec3(0.8, 2.6, 2.8) : Vec3(1.6, 2.0, 2.8), alpha: (1 - a / 1.2) * 0.4) } }
        }
    }

    private typealias Part = (MeshID, UInt64, simd_float4x4, Vec4, Float, Float?) -> Void

    private func hedge(_ feet: Vec3, _ look: Float, _ hop: Float, _ size: Float, _ beat: Float, _ side: Float, _ angry: Vec4, _ gold: Float, _ doze: Float, _ asleep: Bool, _ part: Part, _ scene: inout FrameScene) {
        let slump: Float = asleep ? 0.22 : isOpen ? 0.28 : 0
        let root = simd_float4x4.translation(feet + Vec3(0, hop + (asleep ? -0.35 : 0), 0)) * .rotY(look) * .rotX(-slump * 0.7) * .scale(Vec3(side, beat + doze, side) * size)
        let tint = Vec4(lerp(asleep ? Vec3(0.72, 0.78, 0.8) : angry.xyz, Vec3(2.2, 2, 1), gold), 1)
        part(.hedgeBody, 2, root, tint, gold * 0.7, nil)
        for (i, s) in [Float(1), -1].enumerated() {
            let up = arms, sway = sin(clock * 1.6 + s) * 0.06
            let reach = act == .stomp && count > 0 ? smoothstep01(1 - (time - 0.95 * tempo - Float(count - 1) * 0.95 * tempo) / 0.4) : 0
            part(.hedgeArm, UInt64(3 + i), root * .translation(Vec3(1.22 * s, 2.15, -0.15)) * .rotX(up > 0 ? -2.5 * up + reach * 1.6 : -0.2 + slump) * .rotZ(s * (0.24 + sway - max(up, 0) * 0.2)) * .scale(Vec3(s, 1, 1)), tint, gold * 0.7, nil)
        }
        if shrink < 0.3 {
            let shut: Float = isOpen ? 0 : act == .closing ? smoothstep01(time / 0.7) : 1, layers = roots.isEmpty ? Float(thorns) / 3 : 1
            if shut * layers > 0.02 { part(.hedgeThorns, 5, root * .translation(Vec3(0, 1.4, -1.1)) * .scale(Vec3(repeating: (0.55 + 0.5 * layers) * shut)) * .translation(Vec3(0, -1.4, 1.1)), Vec4(lerp(Vec3(1, 1, 1), Vec3(4, 1.8, 0.6), max(thornFlash, thornsBurn > 0 ? 0.6 : 0)), 1), thornFlash * 2, nil) }
            else if !isOpen, !asleep { let h = root.point(Vec3(0, 1.4, -0.95)); part(.guardianHeart, 1, .translation(h) * .rotY(clock) * .scale(0.85), Vec4(0.6, 0.5, 0.5, 1), 0.1, nil) }
        }
        for (i, r) in roots.enumerated() {
            let grow = smoothstep01(r.age * 2.4), throb = 1 + 0.05 * sin(clock * 6 + Float(i))
            let to = (position - r.at).flat
            part(.hedgeRoot, UInt64(6 + i), .translation(r.at + r.jolt.shift) * .rotY(yawOf(to)) * .scale(Vec3(throb, grow * (1 + r.jolt.squash(0)), 1) * 1.15), Vec4.one, 0.4 + 0.4 * sin(clock * 6 + Float(i)), r.flash)
            let u = (clock * 0.7 + Float(i) * 0.33).truncatingRemainder(dividingBy: 1)      // sap running to the hedge
            for j in 0..<5 { let v = (u + Float(j) / 5).truncatingRemainder(dividingBy: 1); scene.sprite(.soft, at: lerp(r.at + Vec3(0, 0.25, 0), position + Vec3(0, 0.5, 0), v), size: 0.3, color: Vec3(2.6, 0.7, 1.1), alpha: 0.7 * sin(v * .pi)) }
            scene.lights.append(PointLight(position: r.at + Vec3(0, 0.8, 0), radius: 4, color: Vec3(1.6, 0.4, 0.6)))
            let bob = r.at + Vec3(0, 1.75 + 0.12 * sin(clock * 4 + Float(i)), 0)                // a marker that reads from across the arena
            scene.sprite(.soft, at: bob, size: 0.42, color: Vec3(2.4, 0.5, 0.9), alpha: 0.6); scene.sprite(.droplet, at: bob, size: 0.2, color: Vec3(4, 1.6, 2), angle: .pi)
        }
        if !asleep, shrink < 1 { scene.lights.append(PointLight(position: root.point(Vec3(0, 2.7, -1.6)), radius: 6, color: Vec3(1.8, 1.2, 0.4) * (0.6 + rage))) }
    }

    private func choir(_ feet: Vec3, _ look: Float, _ hop: Float, _ size: Float, _ beat: Float, _ side: Float, _ angry: Vec4, _ gold: Float, _ asleep: Bool, _ part: Part, _ scene: inout FrameScene) {
        let list = echoes.isEmpty || isOpen || shrink > 0 ? [Echo(position: feet, yaw: look, fade: 1)] : echoes, single = list.count == 1
        for (i, e) in list.enumerated() where e.fade > 0.03 {
            let real = single || (revealed > 0 && i == trueOne), ghost = !single && revealed > 0 && i != trueOne
            let slump: Float = isOpen ? 0.3 : asleep ? 0.18 : 0, sing = sin(clock * 2.3 + Float(i) * 1.7) * 0.05
            let root = simd_float4x4.translation(e.position + Vec3(0, hop - (asleep ? 0.3 : 0), 0)) * .rotY(e.yaw) * .rotX(-slump) * .rotZ(sing * 0.8) * .scale(Vec3(side, beat + sing * 0.4, side) * size * (ghost ? 0.94 : 1) * (0.4 + 0.6 * e.fade))
            var tint = angry; if ghost { tint = Vec4(0.24, 0.34, 0.5, 1) } else if real, !single { tint = Vec4(1.35, 1.25, 1.1, 1) }
            tint = Vec4(lerp(tint.xyz, Vec3(2.2, 2, 1), gold), 1)
            let n = UInt64(2 + i * 3), glow = (real && !single ? 0.5 + 0.2 * sin(clock * 12) : 0) + gold * 0.7
            part(.murmurBody, n, root, tint, glow, nil)
            for (j, s) in [Float(1), -1].enumerated() {
                let up = max(arms, 0) * 1.9 + (act == .volley || act == .marks ? 0.7 : 0.2) + sing * 2
                part(.murmurSleeve, n + 1 + UInt64(j), root * .translation(Vec3(0.31 * s, 1.50, 0)) * .rotX(-up) * .rotZ(s * (0.15 + up * 0.2)) * .scale(Vec3(s, 1, 1)), tint, glow, nil)
            }
            if !asleep, !ghost {                                   // the loop, leaving her horns in rings
                for q in 0..<3 { let u = (clock * 0.55 + Float(q) / 3 + Float(i) * 0.21).truncatingRemainder(dividingBy: 1); scene.sprite(.ring, at: root.point(Vec3(0, 1.95, 0.15)), size: (0.6 + 1.0 * u) * size, color: Vec3(1.5, 0.62, 0.52), alpha: 0.14 * sin(u * .pi) * (isOpen ? 0.3 : 1)) }
            }
            if !asleep { scene.lights.append(PointLight(position: root.point(Vec3(0, 1.8, -0.8)), radius: 5, color: (ghost ? Vec3(0.1, 0.2, 0.4) : Vec3(1.8, 0.85, 0.62)) * size)) }
            if real, !single, veil > 0 {                         // the veil still wrapped round the true one
                for q in 0..<8 { let a = clock * 1.8 + Float(q) * 0.785; scene.sprite(.soft, at: e.position + Vec3(cos(a) * 0.85, 0.5 + 0.22 * Float(q), sin(a) * 0.85), size: 0.55 * veil + 0.15, color: Vec3(1.1, 0.75, 1.5), alpha: 0.45 * veil) }
            }
        }
    }

    private func kite(_ feet: Vec3, _ look: Float, _ hop: Float, _ size: Float, _ beat: Float, _ side: Float, _ angry: Vec4, _ gold: Float, _ asleep: Bool, _ part: Part, _ scene: inout FrameScene) {
        let freed = shrink, limp: Float = isOpen || asleep ? 1 : 0
        let lift = Vec3(0, freed * (1.7 + 0.25 * sin(clock * 1.4)), 0), drop = act == .stomp && pulse >= 1 && pulse < 2 && time > 0.9 * tempo ? Float(1) : 0
        let lean = -0.18 - limp * 1.0 * (1 - freed) + drop * 0.9 + sin(clock * 1.9) * 0.07, roll = sin(clock * 1.3) * 0.14 * (1 - limp) + (act == .gale ? sin(clock * 9) * 0.05 : 0)
        let root = simd_float4x4.translation(feet + lift + Vec3(0, hop, 0)) * .rotY(look) * .rotX(lean) * .rotZ(roll) * .scale(Vec3(side, beat, 1) * size)
        let tint = Vec4(lerp(asleep ? Vec3(0.7, 0.75, 0.85) : angry.xyz, Vec3(2.2, 2, 1), gold), 1)
        part(.blusterBody, 2, root, tint, gold * 0.6 + rage * 0.15, nil)
        var p = root.point(Vec3(0, -1.75, 0.08)), dir = Vec3(0, -1, 0)
        for i in 0..<7 {                                             // the tail streams behind, wagging down its length
            let t = Float(i), wag = sin(clock * 3.4 - t * 0.8) * 0.5
            let want = (Vec3(0, -0.55 + limp * 0.3, 0) + simd_float4x4.rotY(look).direction(Vec3(wag, 0, 0.8 + windStrength))).unit
            dir = simd_normalize(lerp(dir, want, 0.6))
            part(.blusterTail, UInt64(3 + i), .translation(p) * .alignUp(-dir) * .rotY(look + t * 0.5) * .scale(size * (1.15 - t * 0.06)), tint, 0, nil)
            p += dir * 0.58 * size
            if asleep || isOpen { p.y = max(p.y, gate.y + 0.3) }
        }
        if freed > 0.5 {                                              // tied to the gate at last
            let a = root.point(.zero), b = gate + yawRight(gateYaw) * 2.6 + Vec3(0, 2.2, 0)
            for i in 0...14 { let u = Float(i) / 14; scene.sprite(.soft, at: lerp(a, b, u) - Vec3(0, sin(u * .pi) * 0.35, 0), size: 0.07, color: Vec3(1.2, 1, 0.7), alpha: 0.9, additive: 0) }
        }
        if !asleep, freed < 1 { scene.lights.append(PointLight(position: root.point(Vec3(0, 0.5, -1.2)), radius: 6, color: Vec3(0.8, 1.4, 2.2) * (0.7 + rage))) }
    }
}
