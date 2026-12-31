import Foundation

/// Recipes for every sound effect. One case per `SoundCue`, usable off the main actor.
/// Pitched cues stay on G A B D E so they always sit in key with the region music.
nonisolated enum SoundRecipe: Int, CaseIterable, Sendable {
    case jump, doubleJump, land, footstep, dash, swing, spin, stomp, hitEnemy, enemyDefeated, hurt, defeated, respawn
    case glimmer, bigGlimmer, petal, toolGet, toolSwitch, ember, gust, seedThrow, explosion, spring, checkpoint, lantern
    case gate, breakRock, pinwheel, enemyAlert, enemyShoot, bossRoar, bossSlam, bossHurt, victory, uiTap, talk, denied
    case counter, perfectDodge, finisher, questBegun, questDone, page, companion, bell, humA, humB, humC, humD
    case rideCall, rideHop, rideLand, rideBoost, rideBump, rideTrick, rideBell, rideSkid, rideRail
    case stepGrass, stepWood, stepStone, stepSnow, landWood, landStone, landSnow, breakWood, coins, dress, uiConfirm, uiBack

    static let rate: Float = 44_100

    /// How the mixer treats the sound.
    struct Traits {
        var gain: Float                      // mix level
        var variants = 3                     // pre-rendered takes, so repeats never sound identical
        var limit = 2                        // simultaneous voices of this sound
        var spacing: Float = 0.05            // seconds before it may retrigger
        var priority = 1                     // higher steals lower when the pool is full
        var reach: Float = 6                 // metres at full level before distance falloff
        var duck: Float = 0                  // seconds the music steps back
        var melodic = false                  // quick repeats climb the variants like a scale
    }
    var traits: Traits {
        switch self {
        case .footstep: Traits(gain: 0.16, variants: 6, limit: 2, spacing: 0.09, priority: 0, reach: 3)
        case .jump: Traits(gain: 0.34)
        case .doubleJump: Traits(gain: 0.36)
        case .land: Traits(gain: 0.34, spacing: 0.10)
        case .dash: Traits(gain: 0.42)
        case .swing: Traits(gain: 0.34, variants: 4)
        case .spin: Traits(gain: 0.42, limit: 1, spacing: 0.15)
        case .stomp: Traits(gain: 0.60, priority: 2)
        case .hitEnemy: Traits(gain: 0.58, variants: 4, limit: 3, spacing: 0.03, priority: 2)
        case .enemyDefeated: Traits(gain: 0.50, limit: 3, priority: 2)
        case .hurt: Traits(gain: 0.62, variants: 2, limit: 1, spacing: 0.2, priority: 4)
        case .defeated: Traits(gain: 0.62, variants: 1, limit: 1, spacing: 0.5, priority: 5, duck: 2.2)
        case .respawn: Traits(gain: 0.46, variants: 1, limit: 1, spacing: 0.5, priority: 3)
        case .glimmer: Traits(gain: 0.34, variants: 8, limit: 4, spacing: 0.035, priority: 2, melodic: true)
        case .bigGlimmer: Traits(gain: 0.55, variants: 1, limit: 1, priority: 4, duck: 1.4)
        case .petal: Traits(gain: 0.46, variants: 1, priority: 3)
        case .toolGet: Traits(gain: 0.60, variants: 1, limit: 1, spacing: 0.5, priority: 5, duck: 2.6)
        case .toolSwitch: Traits(gain: 0.30, variants: 2, limit: 1, spacing: 0.04)
        case .ember: Traits(gain: 0.46)
        case .gust: Traits(gain: 0.40, limit: 1, spacing: 0.24)
        case .seedThrow: Traits(gain: 0.38)
        case .explosion: Traits(gain: 0.85, variants: 2, limit: 2, priority: 4, reach: 12)
        case .spring: Traits(gain: 0.52, priority: 2)
        case .checkpoint: Traits(gain: 0.54, variants: 1, limit: 1, priority: 4, duck: 1.0)
        case .lantern: Traits(gain: 0.72, variants: 1, limit: 1, spacing: 1, priority: 5, reach: 14, duck: 3.4)
        case .gate: Traits(gain: 0.60, variants: 1, limit: 1, spacing: 0.5, priority: 3, reach: 14)
        case .breakRock: Traits(gain: 0.70, variants: 2, priority: 3, reach: 9)
        case .pinwheel: Traits(gain: 0.42, variants: 2, limit: 2, spacing: 0.2, reach: 8)
        case .enemyAlert: Traits(gain: 0.40, limit: 2, spacing: 0.15, reach: 7)
        case .enemyShoot: Traits(gain: 0.40, limit: 3, spacing: 0.05, reach: 7)
        case .bossRoar: Traits(gain: 0.85, variants: 1, limit: 1, spacing: 0.5, priority: 5, reach: 25, duck: 1.2)
        case .bossSlam: Traits(gain: 0.90, variants: 2, limit: 2, spacing: 0.08, priority: 5, reach: 20)
        case .bossHurt: Traits(gain: 0.72, variants: 2, limit: 1, spacing: 0.1, priority: 5, reach: 20)
        case .victory: Traits(gain: 0.72, variants: 1, limit: 1, spacing: 2, priority: 6, duck: 5.0)
        case .uiTap: Traits(gain: 0.28, variants: 2, limit: 1, spacing: 0.03, priority: 3)
        case .talk: Traits(gain: 0.30, variants: 6, limit: 1, spacing: 0.05, priority: 2)
        case .denied: Traits(gain: 0.32, variants: 1, limit: 1, spacing: 0.15, priority: 2)
        case .counter: Traits(gain: 0.66, variants: 3, limit: 2, spacing: 0.06, priority: 4)
        case .perfectDodge: Traits(gain: 0.60, variants: 2, limit: 1, spacing: 0.2, priority: 4, duck: 0.7)
        case .finisher: Traits(gain: 0.86, variants: 2, limit: 1, spacing: 0.2, priority: 5, reach: 12, duck: 0.8)
        case .questBegun: Traits(gain: 0.46, variants: 1, limit: 1, spacing: 0.5, priority: 4, duck: 1.2)
        case .questDone: Traits(gain: 0.62, variants: 1, limit: 1, spacing: 0.5, priority: 5, duck: 2.6)
        case .page: Traits(gain: 0.50, variants: 2, limit: 1, spacing: 0.2, priority: 4, duck: 0.9)
        case .companion: Traits(gain: 0.24, variants: 6, limit: 1, spacing: 0.08, priority: 2)
        case .bell: Traits(gain: 0.55, variants: 2, limit: 2, spacing: 0.1, priority: 4, reach: 14)
        case .humA, .humB, .humC, .humD: Traits(gain: 0.55, variants: 1, limit: 2, spacing: 0.08, priority: 4, reach: 16, duck: 0.8)
        case .rideCall: Traits(gain: 0.44, variants: 2, limit: 1, spacing: 0.2, priority: 3)
        case .rideHop: Traits(gain: 0.36, variants: 3)
        case .rideLand: Traits(gain: 0.42, variants: 3, spacing: 0.12)
        case .rideBoost: Traits(gain: 0.50, variants: 2, limit: 1, spacing: 0.2, priority: 2)
        case .rideBump: Traits(gain: 0.52, variants: 3, limit: 1, spacing: 0.2, priority: 2)
        case .rideTrick: Traits(gain: 0.46, variants: 2, limit: 1, spacing: 0.2, priority: 3)
        case .rideBell: Traits(gain: 0.42, variants: 2, limit: 1, spacing: 0.15, priority: 3, reach: 12)
        case .rideSkid: Traits(gain: 0.30, variants: 3, limit: 1, spacing: 0.22)
        case .rideRail: Traits(gain: 0.38, variants: 2, limit: 1, spacing: 0.25, priority: 2)
        case .coins: Traits(gain: 0.44, limit: 1, spacing: 0.1, priority: 4)
        case .stepGrass, .stepWood, .stepStone, .stepSnow, .landWood, .landStone, .landSnow, .breakWood, .dress, .uiConfirm, .uiBack: elder.traits
        }
    }

    private static let scale: [Float] = [79, 81, 83, 86, 88, 91, 93, 95]     // G5 A5 B5 D6 E6 G6 A6 B6

    private static let hums: [Float] = [69, 71, 74, 76]                        // the four pitches of Hush's lullaby

    /// Renders one take. `variant` shifts pitch by a few cents and re-rolls the noise.
    func render(variant: Int) -> [Float] {
        var c = ToneCanvas(rate: Self.rate, seconds: 0)
        let spread: [Float] = [0, -0.45, 0.5, -0.9, 0.95, 0.2], bend = exp2(spread[variant % spread.count] / 12)
        let seed = rawValue * 101 + variant * 13 + 7
        func n(_ midi: Float) -> Float { hertz(midi: midi) }
        switch self {

        case .stepGrass, .stepWood, .stepStone, .stepSnow, .landWood, .landStone, .landSnow, .breakWood, .coins, .dress, .uiConfirm, .uiBack: return elder.render(variant: variant)

        // MARK: Movement
        case .jump:                                     // springy "hwip": rising reed plus cloth
            c.reset(seconds: 0.24)
            c.tone(0, 0.22, 330 * bend, to: 720 * bend, sweep: 0.13, TonePartial.round, env: .hit(0.075, attack: 0.006), gain: 0.8)
            c.noise(0, 0.12, .band, 1400, to: 3600, q: 0.8, env: .hit(0.035, attack: 0.008), seed: seed, gain: 0.35)
        case .doubleJump:                               // airy flip with a twinkle on top
            c.reset(seconds: 0.42)
            c.tone(0, 0.20, 480 * bend, to: 1080 * bend, sweep: 0.12, TonePartial.round, env: .hit(0.07, attack: 0.005), gain: 0.65)
            c.tone(0.05, 0.36, n(91), TonePartial.glass, env: .hit(0.09), gain: 0.30)
            c.tone(0.09, 0.32, n(95), TonePartial.glass, env: .hit(0.08), gain: 0.22)
            c.noise(0, 0.20, .band, 1800, to: 5200, q: 0.9, env: .hit(0.06, attack: 0.02), seed: seed, gain: 0.40)
        case .land:                                     // soft boots on turf
            c.reset(seconds: 0.26)
            c.tone(0, 0.24, 190 * bend, to: 85, sweep: 0.06, TonePartial.round, env: .hit(0.05, attack: 0.001), gain: 0.9)
            c.noise(0, 0.16, .low, 1500 * bend, to: 420, q: 0.7, env: .hit(0.035, attack: 0.001), seed: seed, gain: 0.8)
        case .footstep:
            c.reset(seconds: 0.11)
            let heel = 1 + 0.12 * Float(variant % 3)
            c.tone(0, 0.08, 175 * heel, to: 105, sweep: 0.03, env: .hit(0.018, attack: 0.001), gain: 0.6)
            c.noise(0, 0.05, .low, 1250 * heel, q: 0.8, env: .hit(0.011, attack: 0.001), seed: seed, gain: 0.9)
            c.noise(0.018, 0.08, .band, 3300 * heel, q: 0.7, env: .hit(0.015, attack: 0.006), seed: seed + 1, gain: 0.28)
        case .dash:                                     // quick fabric whoosh with a low push
            c.reset(seconds: 0.42)
            c.noise(0, 0.40, .band, 700 * bend, to: 3400 * bend, q: 1.1, env: ToneEnvelope(attack: 0.035, decay: 0.10, release: 0.1), seed: seed, gain: 0.95)
            c.noise(0, 0.30, .low, 500, to: 160, q: 0.8, env: .hit(0.08, attack: 0.012), seed: seed + 1, gain: 0.7)
            c.tone(0, 0.26, 300 * bend, to: 620 * bend, env: .hit(0.07, attack: 0.02), gain: 0.16)
        case .spring:                                   // rubbery mushroom boing
            c.reset(seconds: 0.62)
            c.tone(0, 0.60, 165 * bend, to: 520 * bend, sweep: 0.26, TonePartial.hollow, env: .hit(0.15, attack: 0.003), vibrato: Vibrato(rate: 17, depth: 1.7, delay: 0.03), gain: 0.85)
            c.tone(0, 0.14, 120, to: 70, env: .hit(0.04, attack: 0.001), gain: 0.6)
            c.noise(0, 0.05, .band, 2400, q: 0.8, env: .hit(0.01), seed: seed, gain: 0.25)

        // MARK: Riding
        case .rideCall:                                 // a door opens in the air: rising fifth, then wood and wheels set down
            c.reset(seconds: 0.62)
            for (i, m) in [Float(74), 79, 86].enumerated() { c.tone(Float(i) * 0.05, 0.34, n(m) * bend, TonePartial.glass, env: .hit(0.11), gain: 0.26) }
            c.noise(0, 0.26, .band, 600, to: 3000 * bend, q: 1, env: ToneEnvelope(attack: 0.10, decay: 0.07, release: 0.06), seed: seed, gain: 0.45)
            c.tone(0.20, 0.20, 240 * bend, to: 120, sweep: 0.05, TonePartial.marimba, env: .hit(0.045, attack: 0.001), gain: 0.6)
            c.noise(0.20, 0.12, .low, 1300, to: 500, env: .hit(0.03, attack: 0.001), seed: seed + 1, gain: 0.5)
        case .rideHop:                                  // springs let go
            c.reset(seconds: 0.30)
            c.tone(0, 0.24, 180 * bend, to: 430 * bend, sweep: 0.12, TonePartial.hollow, env: .hit(0.07, attack: 0.004), gain: 0.55)
            c.noise(0, 0.20, .band, 800, to: 2400, q: 1, env: .hit(0.05, attack: 0.015), seed: seed, gain: 0.45)
        case .rideLand:                                 // weight comes down, loose parts rattle after it
            c.reset(seconds: 0.36)
            c.tone(0, 0.24, 150 * bend, to: 62, sweep: 0.05, TonePartial.round, env: .hit(0.06, attack: 0.001), gain: 0.9)
            c.noise(0, 0.14, .low, 1100 * bend, to: 350, q: 0.7, env: .hit(0.035, attack: 0.001), seed: seed, gain: 0.7)
            for i in 0..<3 { c.tone(0.05 + 0.045 * Float(i), 0.08, (900 + 210 * Float(i)) * bend, TonePartial.marimba, env: .hit(0.012, attack: 0.001), gain: 0.18 / Float(i + 1)) }
        case .rideBoost:                                // a breath drawn and let go
            c.reset(seconds: 0.85)
            c.noise(0, 0.82, .band, 380 * bend, to: 2100 * bend, q: 1.1, env: ToneEnvelope(attack: 0.07, decay: 0.22, release: 0.3), seed: seed, gain: 0.95)
            c.noise(0, 0.5, .low, 420, to: 140, q: 0.8, env: .hit(0.14, attack: 0.02), seed: seed + 1, gain: 0.8)
            c.tone(0.02, 0.6, n(55) * bend, to: n(67) * bend, sweep: 0.3, TonePartial.round, env: ToneEnvelope(attack: 0.05, decay: 0.18, release: 0.2), gain: 0.28)
        case .rideBump:
            c.reset(seconds: 0.36)
            c.tone(0, 0.22, 310 * bend, to: 96, sweep: 0.05, TonePartial.marimba, env: .hit(0.05, attack: 0.001), gain: 0.95)
            c.noise(0, 0.12, .band, 1500 * bend, to: 600, q: 0.8, env: .hit(0.025, attack: 0.0008), seed: seed, gain: 0.8)
            c.tone(0.07, 0.22, 1480 * bend, TonePartial.bell, env: .hit(0.04), gain: 0.10)
        case .rideTrick:
            c.reset(seconds: 0.60)
            for (i, m) in [Float(83), 86, 91].enumerated() { c.tone(Float(i) * 0.06, 0.40, n(m) * bend, TonePartial.marimba, env: .hit(0.12), gain: 0.42) }
        case .rideBell:                                 // brr-ring, a thumb on a small brass bell
            c.reset(seconds: 0.95)
            for (i, at) in [Float(0), 0.055, 0.11, 0.30, 0.355, 0.41].enumerated() { c.tone(at, 0.50, (i < 3 ? 2093 : 2217) * bend, TonePartial.bell, env: .hit(0.13, attack: 0.0008), gain: 0.30) }
        case .rideSkid:
            c.reset(seconds: 0.34)
            c.noise(0, 0.32, .band, 1500 * bend, to: 800 * bend, q: 1.2, env: ToneEnvelope(attack: 0.02, decay: 0.10, release: 0.1), seed: seed, gain: 0.8)
            c.noise(0, 0.30, .low, 500, q: 0.8, env: .hit(0.09, attack: 0.01), seed: seed + 1, gain: 0.5)
        case .rideRail:                                 // glass on brass
            c.reset(seconds: 0.55)
            c.tone(0, 0.50, 1175 * bend, TonePartial.bell, env: .hit(0.12, attack: 0.001), gain: 0.35); c.tone(0, 0.30, 587 * bend, to: 660 * bend, TonePartial.hollow, env: .hit(0.09, attack: 0.004), gain: 0.28)
            c.noise(0, 0.40, .band, 4200, q: 2, env: ToneEnvelope(attack: 0.01, decay: 0.09, release: 0.1), seed: seed, gain: 0.35)

        // MARK: Staff and combat
        case .swing:                                    // the Lantern Key through air: a heavy head, and a little brass from its teeth
            c.reset(seconds: 0.30)
            c.noise(0, 0.22, .band, 900 * bend, to: 2700 * bend, q: 1.6, env: ToneEnvelope(attack: 0.05, decay: 0.05, release: 0.05), seed: seed, gain: 1)
            c.tone(0.07, 0.22, 1568 * bend, TonePartial.bell, env: .hit(0.05, attack: 0.002), gain: 0.07); c.tone(0.095, 0.18, 2350 * bend, TonePartial.bell, env: .hit(0.03, attack: 0.001), gain: 0.035)
        case .spin:                                     // two turns of the key
            c.reset(seconds: 0.62)
            for (i, at) in [Float(0), 0.16, 0.31].enumerated() {
                c.noise(at, 0.27, .band, (800 + 260 * Float(i)) * bend, to: (2300 + 500 * Float(i)) * bend, q: 1.7, env: ToneEnvelope(attack: 0.07, decay: 0.06, release: 0.08), seed: seed + i, gain: 0.9)
            }
            c.tone(0.02, 0.58, 392 * bend, to: 784 * bend, sweep: 0.5, TonePartial.round, env: ToneEnvelope(attack: 0.12, decay: 0.18, release: 0.1), gain: 0.16)
        case .stomp:                                    // squash, then a cork pop
            c.reset(seconds: 0.36)
            c.tone(0, 0.20, 260 * bend, to: 70, sweep: 0.08, TonePartial.round, env: .hit(0.06, attack: 0.001), gain: 1)
            c.noise(0, 0.12, .low, 2400, to: 500, env: .hit(0.03, attack: 0.001), seed: seed, gain: 0.7)
            c.tone(0.055, 0.22, 420 * bend, to: 980 * bend, sweep: 0.06, TonePartial.hollow, env: .hit(0.045, attack: 0.002), gain: 0.6)
        case .hitEnemy:                                 // a brass knock on wood over a felt thud
            c.reset(seconds: 0.26)
            c.tone(0, 0.18, 620 * bend, to: 410 * bend, sweep: 0.03, TonePartial.marimba, env: .hit(0.035, attack: 0.0008), gain: 0.8)
            c.tone(0, 0.22, 210 * bend, to: 90, sweep: 0.06, env: .hit(0.05, attack: 0.001), gain: 0.8)
            c.tone(0, 0.24, 1318 * bend, TonePartial.bell, env: .hit(0.045, attack: 0.0008), gain: 0.16)
            c.noise(0, 0.08, .band, 2900 * bend, to: 1300, q: 0.8, env: .hit(0.013, attack: 0.0005), seed: seed, gain: 0.8)
        case .enemyDefeated:                            // ink bubble bursts and light escapes upward
            c.reset(seconds: 0.72)
            c.tone(0, 0.22, 520 * bend, to: 130 * bend, sweep: 0.13, TonePartial.hollow, env: .hit(0.07, attack: 0.002), gain: 0.7)
            c.noise(0.07, 0.30, .low, 2600, to: 400, env: .hit(0.07, attack: 0.004), seed: seed, gain: 0.6)
            for (i, m) in [79, 83, 86, 91].enumerated() { c.tone(0.13 + Float(i) * 0.045, 0.45, n(Float(m)), TonePartial.glass, env: .hit(0.09), gain: 0.24) }
        case .hurt:                                     // startled reed squeak and a bump
            c.reset(seconds: 0.42)
            c.tone(0, 0.20, 760 * bend, to: 360 * bend, sweep: 0.15, TonePartial.hollow, env: .hit(0.075, attack: 0.003), vibrato: Vibrato(rate: 26, depth: 0.7, delay: 0), gain: 0.7)
            c.tone(0.11, 0.28, 480 * bend, to: 250 * bend, sweep: 0.18, TonePartial.round, env: .hit(0.08, attack: 0.005), gain: 0.42)
            c.noise(0, 0.09, .low, 1700, to: 500, env: .hit(0.022, attack: 0.001), seed: seed, gain: 0.8)
        case .defeated:                                 // the lamp gutters out: falling fourths, a last sigh
            c.reset(seconds: 2.1)
            for (i, m) in [74, 71, 69, 64].enumerated() {
                c.tone(Float(i) * 0.26, 1.0, n(Float(m)), to: n(Float(m) - (i == 3 ? 1.5 : 0)), sweep: 0.8, TonePartial.round, env: .hit(i == 3 ? 0.40 : 0.20, attack: 0.012), vibrato: Vibrato(rate: 5, depth: 0.25, delay: 0.1), gain: 0.6)
            }
            c.noise(0.85, 1.1, .band, 1400, to: 320, q: 0.9, env: ToneEnvelope(attack: 0.2, decay: 0.35, release: 0.3), seed: seed, gain: 0.22)
        case .respawn:                                  // light gathers itself back together
            c.reset(seconds: 1.25)
            c.noise(0, 0.7, .band, 700, to: 5200, q: 1.4, env: .hold(0.5, 0.18), seed: seed, gain: 0.22)
            for (i, m) in [67, 71, 74, 79, 83].enumerated() { c.fm(0.08 + Float(i) * 0.085, 0.75, n(Float(m)), ratio: 2, index: 0.8, indexDecay: 0.1, env: .hit(0.20, attack: 0.012), gain: 0.36) }

        // MARK: Pickups and progress
        case .glimmer:                                  // each take is the next note of the scale
            c.reset(seconds: 0.62)
            let m = Self.scale[variant % Self.scale.count]
            c.tone(0, 0.5, n(m), TonePartial.glass, env: .hit(0.10, attack: 0.001), gain: 0.65)
            c.tone(0.055, 0.55, n(m + 12), TonePartial.pure, env: .hit(0.13, attack: 0.002), gain: 0.42)
            c.noise(0, 0.03, .high, 7000, env: .hit(0.006, attack: 0.0005), seed: seed, gain: 0.12)
        case .bigGlimmer:
            c.reset(seconds: 1.9)
            for (i, m) in [67, 74, 79, 83, 86, 91].enumerated() {
                c.fm(Float(i) * 0.075, 1.3, n(Float(m)), ratio: 3, index: 1.0, indexDecay: 0.12, env: .hit(0.36, attack: 0.002), gain: 0.34)
                c.tone(0.03 + Float(i) * 0.075, 1.2, n(Float(m) + 12), TonePartial.glass, env: .hit(0.24), gain: 0.12)
            }
            c.noise(0, 0.9, .high, 6500, env: ToneEnvelope(attack: 0.3, decay: 0.2, release: 0.2), seed: seed, gain: 0.05)
        case .petal:                                    // warm two-note sip, like breath on a bottle
            c.reset(seconds: 0.72)
            c.tone(0, 0.30, n(74), TonePartial.round, env: .hit(0.11, attack: 0.018), gain: 0.55)
            c.tone(0.12, 0.58, n(79), TonePartial.round, env: .hit(0.17, attack: 0.018), vibrato: Vibrato(rate: 6, depth: 0.25, delay: 0.05), gain: 0.65)
            c.tone(0.14, 0.4, n(91), env: .hit(0.12, attack: 0.02), gain: 0.14)
            c.noise(0, 0.35, .band, 1900, q: 1.2, env: .hit(0.10, attack: 0.03), seed: seed, gain: 0.10)
        case .toolGet:                                  // a proud little cadence: C, D, G
            c.reset(seconds: 2.7)
            let chords: [(Float, [Float], Float)] = [(0, [60, 64, 67, 72], 0.16), (0.24, [62, 66, 69, 74], 0.16), (0.48, [67, 71, 74, 79, 83], 0.62)]
            for (at, notes, decay) in chords { for (i, m) in notes.enumerated() {
                c.pluck(at + Float(i) * 0.012, min(2.1, 2.7 - at - 0.1), n(m), tone: 0.6, sustain: decay * 4, seed: seed + i, gain: 0.34)
                c.tone(at, min(decay * 4, 2.1), n(m), TonePartial.round, env: .hit(decay, attack: 0.03), vibrato: Vibrato(rate: 5.2, depth: 0.16), gain: 0.22)
            } }
            for i in 0..<5 { c.tone(0.60 + Float(i) * 0.08, 0.9, n(Self.scale[i + 3]), TonePartial.glass, env: .hit(0.18), gain: 0.11) }
        case .toolSwitch:                               // latch click and a small wooden note
            c.reset(seconds: 0.16)
            c.tone(0, 0.14, n(variant == 0 ? 79 : 83), TonePartial.marimba, env: .hit(0.03, attack: 0.001), gain: 0.7)
            c.noise(0, 0.02, .band, 4200, q: 1.2, env: .hit(0.004, attack: 0.0004), seed: seed, gain: 0.45)
        case .checkpoint:                               // lamp catches: strike, whump, two bells
            c.reset(seconds: 1.7)
            c.noise(0, 0.28, .low, 700, to: 2400, env: .hit(0.08, attack: 0.03), seed: seed, gain: 0.5)
            c.tone(0.10, 1.4, n(74), TonePartial.bell, env: .hit(0.34), gain: 0.46)
            c.tone(0.26, 1.4, n(79), TonePartial.bell, env: .hit(0.42), gain: 0.50)
            c.tone(0.26, 1.0, n(91), env: .hit(0.22), gain: 0.10)
        case .lantern:                                  // a great flame whooshes up, then a chord of bells blooms
            c.reset(seconds: 4.4)
            c.noise(0, 1.1, .low, 260, to: 2600, q: 0.9, env: .hold(0.55, 0.45), seed: seed, gain: 0.75)
            c.tone(0, 1.0, 55, to: 110, sweep: 0.7, TonePartial.round, env: .hold(0.4, 0.4), gain: 0.55)
            c.drum(0.62, 82, decay: 0.30, slap: 0.2, seed: seed, gain: 0.9)
            for (i, m) in [55, 62, 67, 71, 74, 79, 83, 86].enumerated() {
                let at = 0.62 + Float(i) * 0.055
                c.tone(at, 4.4 - at - 0.05, n(Float(m)), TonePartial.bell, env: .hit(0.95, attack: 0.004), gain: 0.23)
                c.tone(0.66, 3.4, n(Float(m)), TonePartial.round, env: ToneEnvelope(attack: 0.4, decay: 1.0, release: 0.7), vibrato: Vibrato(rate: 4.9, depth: 0.12), gain: 0.085)
            }
        case .victory:                                  // Skyhearth relit: fanfare in G for bells, strings and drum
            c.reset(seconds: 5.6)
            let lead: [(Float, Float, Float)] = [(0, 67, 0.22), (0.2, 71, 0.22), (0.4, 74, 0.22), (0.6, 79, 0.5), (1.1, 76, 0.28), (1.35, 79, 0.28), (1.6, 81, 0.5), (2.1, 83, 0.24), (2.3, 81, 0.24), (2.5, 86, 2.8)]
            for (at, m, length) in lead {
                c.tone(at, length + 0.25, n(m), [TonePartial(ratio: 1, gain: 1), TonePartial(ratio: 2, gain: 0.45), TonePartial(ratio: 3, gain: 0.22), TonePartial(ratio: 4, gain: 0.10)], env: .hold(0.018, 0.22), vibrato: Vibrato(rate: 5.4, depth: 0.22, delay: 0.25), gain: 0.36)
                c.tone(at, min(2.2, 5.5 - at), n(m + 12), TonePartial.bell, env: .hit(0.4), gain: 0.10)
            }
            let harmony: [(Float, [Float], Float)] = [(0.6, [55, 62, 67, 71], 0.5), (1.1, [48, 60, 64, 67], 0.5), (1.6, [50, 62, 66, 69], 0.85), (2.5, [55, 62, 67, 71, 74, 79], 2.9)]
            for (at, notes, length) in harmony { for m in notes {
                c.ensemble(at, length, n(m), .strings(n(m)), detune: [-7, 6], env: .hold(0.05, 0.3), vibrato: Vibrato(rate: 5, depth: 0.12), gain: 0.16)
            } }
            for (at, level) in [(0.6, 0.6), (1.1, 0.5), (1.6, 0.6), (2.1, 0.35), (2.3, 0.45), (2.5, 0.9)] as [(Float, Float)] { c.drum(at, 90, decay: 0.24, slap: 0.35, seed: seed, gain: level * 0.7) }
            for i in 0..<8 { c.tone(2.7 + Float(i) * 0.11, 1.4, n(Self.scale[i]), TonePartial.glass, env: .hit(0.28), gain: 0.10) }

        // MARK: Tools
        case .ember:                                    // match flare tossed forward
            c.reset(seconds: 0.46)
            c.noise(0, 0.40, .band, 2600 * bend, to: 700, q: 0.8, env: .hit(0.10, attack: 0.012), seed: seed, gain: 0.9)
            c.tone(0, 0.26, 620 * bend, to: 210 * bend, sweep: 0.2, TonePartial.round, env: .hit(0.07, attack: 0.004), gain: 0.5)
            var spit = ToneNoise(seed + 5)
            for _ in 0..<7 { c.noise(spit.range(0.06, 0.38), 0.02, .band, spit.range(2500, 6000), q: 2, env: .hit(0.003, attack: 0.0004), seed: seed + Int(spit.range(0, 90)), gain: spit.range(0.2, 0.55)) }
        case .gust:                                     // bellows: a breathy, vowel-like push of air
            c.reset(seconds: 0.62)
            c.noise(0, 0.60, .band, 420 * bend, to: 1050 * bend, q: 1.5, env: ToneEnvelope(attack: 0.09, decay: 0.30, release: 0.22), seed: seed, gain: 1)
            c.noise(0, 0.60, .band, 1700 * bend, to: 2700 * bend, q: 2.2, env: ToneEnvelope(attack: 0.13, decay: 0.24, release: 0.22), seed: seed + 1, gain: 0.42)
            c.noise(0, 0.50, .low, 260, q: 0.9, env: ToneEnvelope(attack: 0.05, decay: 0.2, release: 0.2), seed: seed + 2, gain: 0.5)
        case .seedThrow:                                // cheeky pip: plucked husk and a tail that arcs down
            c.reset(seconds: 0.36)
            c.pluck(0, 0.2, 392 * bend, tone: 0.7, sustain: 0.18, seed: seed, gain: 0.55)
            c.tone(0.01, 0.33, 900 * bend, to: 380 * bend, sweep: 0.3, TonePartial.round, env: .hit(0.10, attack: 0.01), gain: 0.42)
            c.noise(0, 0.14, .band, 1600, to: 3200, q: 1, env: .hit(0.035, attack: 0.012), seed: seed, gain: 0.35)
        case .explosion:                                // round, storybook boom with husks pattering down
            c.reset(seconds: 1.5)
            c.tone(0, 0.9, 150 * bend, to: 38, sweep: 0.35, TonePartial.round, env: .hit(0.22, attack: 0.001), gain: 1.1)
            c.noise(0, 1.1, .low, 5200, to: 260, q: 0.8, env: .hit(0.17, attack: 0.001), seed: seed, gain: 1.2)
            c.noise(0, 0.10, .band, 2300, q: 0.7, env: .hit(0.016, attack: 0.0004), seed: seed + 1, gain: 0.8)
            debris(&c, from: 0.28, to: 1.25, count: 12, seed: seed, gain: 0.26)
        case .pinwheel:                                 // clicking ratchet spinning up to a chime
            c.reset(seconds: 1.1)
            for i in 0..<11 {
                let x = Float(i) / 10, at = 0.62 * (1 - pow(1 - x, 1.6)) * 0.95
                c.noise(at, 0.025, .band, (1500 + 1900 * x) * bend, q: 2.2, env: .hit(0.005, attack: 0.0005), seed: seed + i, gain: 0.45)
            }
            c.noise(0, 0.8, .band, 500, to: 1700, q: 1.4, env: .hold(0.35, 0.35), seed: seed + 20, gain: 0.35)
            c.tone(0.60, 0.48, n(86), TonePartial.glass, env: .hit(0.12), gain: 0.35)
            c.tone(0.68, 0.40, n(91), TonePartial.glass, env: .hit(0.12), gain: 0.30)

        // MARK: World
        case .gate:                                     // heavy stone rolls aside and settles
            c.reset(seconds: 2.4)
            c.noise(0, 2.0, .low, 240, to: 330, q: 1.6, env: .hold(0.18, 0.25), seed: seed, gain: 1)
            c.noise(0, 1.95, .band, 720, to: 560, q: 1.2, env: .hold(0.25, 0.2), seed: seed + 1, gain: 0.30)
            var grit = ToneNoise(seed + 2)
            for i in 0..<16 { c.tone(0.1 + Float(i) * 0.115 + grit.range(0, 0.04), 0.12, grit.range(90, 170), env: .hit(0.025, attack: 0.002), gain: grit.range(0.15, 0.4)) }
            c.tone(1.95, 0.42, 120, to: 52, sweep: 0.12, TonePartial.round, env: .hit(0.10, attack: 0.001), gain: 1.1)
            c.noise(1.95, 0.25, .low, 1400, to: 300, env: .hit(0.05, attack: 0.001), seed: seed + 3, gain: 0.8)
        case .breakRock:
            c.reset(seconds: 1.15)
            c.tone(0, 0.35, 190 * bend, to: 60, sweep: 0.12, TonePartial.round, env: .hit(0.08, attack: 0.001), gain: 0.9)
            c.noise(0, 0.35, .band, 1500 * bend, to: 420, q: 0.6, env: .hit(0.06, attack: 0.0006), seed: seed, gain: 1)
            debris(&c, from: 0.04, to: 0.95, count: 22, seed: seed, gain: 0.55)

        // MARK: Creatures
        case .enemyAlert:                               // inquisitive ink-blip: "wup-wip?"
            c.reset(seconds: 0.36)
            c.tone(0, 0.13, 240 * bend, to: 330 * bend, TonePartial.hollow, env: .hit(0.05, attack: 0.008), gain: 0.7)
            c.tone(0.13, 0.22, 340 * bend, to: 640 * bend, sweep: 0.12, TonePartial.hollow, env: .hit(0.07, attack: 0.008), vibrato: Vibrato(rate: 22, depth: 0.5, delay: 0.02), gain: 0.8)
        case .enemyShoot:                               // spat ink: wet pop and falling whistle
            c.reset(seconds: 0.38)
            c.tone(0, 0.07, 300 * bend, to: 900 * bend, env: .hit(0.02, attack: 0.001), gain: 0.8)
            c.fm(0.03, 0.34, 820 * bend, to: 300 * bend, ratio: 1.41, index: 2.2, indexDecay: 0.12, env: .hit(0.09, attack: 0.005), gain: 0.55)
            c.noise(0, 0.12, .band, 1200, to: 2600, q: 1.3, env: .hit(0.03, attack: 0.003), seed: seed, gain: 0.3)
        case .bossRoar:                                 // a huge bell throat: growl, resonant clang, breath
            c.reset(seconds: 2.3)
            c.tone(0, 2.2, 72, to: 118, sweep: 0.5, TonePartial.growl, env: ToneEnvelope(attack: 0.16, decay: 0.85, release: 0.5), vibrato: Vibrato(rate: 11, depth: 1.1, delay: 0.05), gain: 0.42)
            c.tone(0, 2.2, 108, to: 176, sweep: 0.6, TonePartial.growl, env: ToneEnvelope(attack: 0.22, decay: 0.7, release: 0.5), vibrato: Vibrato(rate: 13, depth: 1.4, delay: 0.05), gain: 0.28)
            c.noise(0, 2.1, .band, 420, to: 760, q: 1.5, env: ToneEnvelope(attack: 0.2, decay: 0.7, release: 0.5), seed: seed, gain: 0.8)
            c.tone(0.02, 2.2, 155, TonePartial.bell, env: .hit(0.6), gain: 0.30)
        case .bossSlam:
            c.reset(seconds: 1.3)
            c.tone(0, 0.9, 118 * bend, to: 36, sweep: 0.22, TonePartial.round, env: .hit(0.20, attack: 0.001), gain: 1.2)
            c.noise(0, 0.7, .low, 3000, to: 180, env: .hit(0.10, attack: 0.001), seed: seed, gain: 1)
            c.tone(0, 1.2, 233 * bend, TonePartial.bell, env: .hit(0.24), gain: 0.16)
            debris(&c, from: 0.10, to: 0.9, count: 9, seed: seed, gain: 0.22)
        case .bossHurt:                                 // cracked bell and a yelp
            c.reset(seconds: 1.0)
            c.tone(0, 0.95, 311 * bend, TonePartial.bell, env: .hit(0.24, attack: 0.001), gain: 0.65)
            c.tone(0, 0.95, 329 * bend, TonePartial.bell, env: .hit(0.20, attack: 0.001), gain: 0.35)
            c.tone(0.03, 0.42, 420 * bend, to: 170 * bend, sweep: 0.3, TonePartial.growl, env: .hit(0.13, attack: 0.01), gain: 0.35)
            c.noise(0, 0.08, .band, 2700, q: 0.8, env: .hit(0.015, attack: 0.0005), seed: seed, gain: 0.7)

        // MARK: Interface and speech
        case .uiTap:
            c.reset(seconds: 0.09)
            c.tone(0, 0.085, n(variant == 0 ? 86 : 88), TonePartial.marimba, env: .hit(0.016, attack: 0.001), gain: 0.8)
        case .talk:                                     // acorn-folk babble: short vowel chirps
            c.reset(seconds: 0.13)
            let pitches: [Float] = [67, 71, 69, 74, 64, 72], f = n(pitches[variant % pitches.count])
            c.ensemble(0, 0.12, f, .choir(f, open: Float(variant % 3) * 0.5), detune: [0], env: ToneEnvelope(attack: 0.012, decay: 0.06, release: 0.03), vibrato: Vibrato(rate: 14, depth: 0.5, delay: 0), gain: 0.9)
            c.noise(0, 0.02, .band, 2600, q: 1.2, env: .hit(0.005), seed: seed, gain: 0.16)
        case .denied:                                   // two muffled knocks a whole step down
            c.reset(seconds: 0.28)
            c.tone(0, 0.12, n(57), TonePartial.hollow, env: .hit(0.035, attack: 0.003), gain: 0.8)
            c.tone(0.11, 0.16, n(55), TonePartial.hollow, env: .hit(0.045, attack: 0.003), gain: 0.8)

        // MARK: Fighting flourishes
        case .counter:                                  // the staff turns the blow: a hard ring, a snap and air rushing back
            c.reset(seconds: 0.72)
            c.noise(0, 0.05, .band, 3600 * bend, q: 0.8, env: .hit(0.008, attack: 0.0004), seed: seed, gain: 1)
            c.tone(0, 0.70, n(83) * bend, TonePartial.bell, env: .hit(0.16, attack: 0.0008), gain: 0.75)
            c.tone(0.012, 0.60, n(90) * bend, TonePartial.glass, env: .hit(0.12, attack: 0.0008), gain: 0.40)
            c.tone(0, 0.16, 240 * bend, to: 95, sweep: 0.06, env: .hit(0.04, attack: 0.001), gain: 0.9)
            c.noise(0.05, 0.40, .band, 1100, to: 4200, q: 1.4, env: ToneEnvelope(attack: 0.09, decay: 0.09, release: 0.1), seed: seed + 1, gain: 0.55)
        case .perfectDodge:                             // time takes a breath: air sucked in, a drop, one held glass note
            c.reset(seconds: 1.25)
            c.noise(0, 0.26, .band, 900, to: 5200 * bend, q: 1.8, env: ToneEnvelope(attack: 0.20, decay: .infinity, release: 0.04), seed: seed, gain: 0.8)
            c.tone(0.24, 0.85, 520 * bend, to: 130, sweep: 0.7, TonePartial.round, env: .hit(0.24, attack: 0.01), gain: 0.5)
            for (i, m) in [86, 91, 95].enumerated() { c.tone(0.25 + Float(i) * 0.03, 0.95, n(Float(m)), TonePartial.glass, env: .hit(0.32), vibrato: Vibrato(rate: 7, depth: 0.10), gain: 0.26) }
        case .finisher:                                 // everything behind one blow, and light flying out of it
            c.reset(seconds: 1.5)
            c.tone(0, 0.8, 165 * bend, to: 42, sweep: 0.2, TonePartial.round, env: .hit(0.17, attack: 0.001), gain: 1.25)
            c.noise(0, 0.5, .low, 4200, to: 260, env: .hit(0.09, attack: 0.0006), seed: seed + 1, gain: 1)
            for (i, m) in [55, 67, 74, 79, 83].enumerated() { c.tone(0.02 + Float(i) * 0.018, 1.2, n(Float(m)), TonePartial.bell, env: .hit(0.34), gain: 0.24) }
            for i in 0..<5 { c.tone(0.13 + Float(i) * 0.05, 0.5, n(Self.scale[i + 3]), TonePartial.glass, env: .hit(0.10), gain: 0.14) }

        // MARK: The tale
        case .questBegun:                               // three plucked notes that end on a question
            c.reset(seconds: 1.5)
            for (i, m) in [67, 71, 76].enumerated() { c.pluck(Float(i) * 0.13, 1.1, n(Float(m)), tone: 0.55, sustain: 1.3, seed: seed + i, gain: 0.6); c.tone(Float(i) * 0.13, 0.9, n(Float(m) + 12), TonePartial.glass, env: .hit(0.14), gain: 0.10) }
        case .questDone:                                // Daka's own tune, quick and pleased
            c.reset(seconds: 2.6)
            for (at, m, long) in [(0, 71, 0.3), (0.21, 72, 0.12), (0.30, 74, 0.35), (0.55, 69, 0.3), (0.78, 79, 1.2)] as [(Float, Float, Float)] {
                c.tone(at, long + 0.25, n(m), [TonePartial(ratio: 1, gain: 1), TonePartial(ratio: 2, gain: 0.35), TonePartial(ratio: 3, gain: 0.14)], env: .hold(0.02, 0.2), vibrato: Vibrato(rate: 5.3, depth: 0.2, delay: 0.2), gain: 0.5)
                c.pluck(at, 1.2, n(m - 12), tone: 0.5, sustain: 1.4, seed: seed + Int(m), gain: 0.35)
            }
            for (i, m) in [67, 71, 74, 79, 83].enumerated() { c.tone(0.80 + Float(i) * 0.05, 1.6, n(Float(m)), TonePartial.bell, env: .hit(0.40), gain: 0.15) }
        case .page:                                     // a dry leaf of paper uncurls; something old remembers a note
            c.reset(seconds: 1.4)
            var rustle = ToneNoise(seed + 3)
            for i in 0..<9 { c.noise(0.02 + Float(i) * 0.035 + rustle.range(0, 0.02), 0.06, .band, rustle.range(2400, 6200), q: 1, env: .hit(rustle.range(0.006, 0.018), attack: 0.004), seed: seed + i, gain: rustle.range(0.25, 0.7)) }
            for (at, m) in [(0.22, 76), (0.40, 74), (0.58, 71)] as [(Float, Float)] { c.fm(at, 0.8, n(m + 12), ratio: 4, index: 0.5, indexDecay: 0.1, env: .hit(0.20), gain: 0.34) }
        case .companion:                                // Nib: a dry little trill with an opinion in it
            c.reset(seconds: 0.30)
            let shape: [(Float, Float, Float)] = [(93, 97, 0.07), (98, 93, 0.09), (95, 95, 0.05), (91, 98, 0.10), (97, 90, 0.12), (93, 94, 0.05)]
            let (a, b, long) = shape[variant % shape.count]
            c.tone(0, long, n(a), to: n(b), TonePartial.round, env: .hold(0.008, 0.03), vibrato: Vibrato(rate: 38, depth: 0.9, delay: 0), gain: 0.7)
            c.tone(long + 0.02, long * 1.2, n(b), to: n(a + 1), TonePartial.round, env: .hold(0.008, 0.04), vibrato: Vibrato(rate: 34, depth: 0.7, delay: 0), gain: 0.55)
            c.noise(0, 0.24, .band, 5200, q: 2.4, env: .hit(0.05, attack: 0.01), seed: seed, gain: 0.16)
        case .bell:                                     // Hush, struck softly by nobody
            c.reset(seconds: 3.4)
            c.tone(0, 3.3, n(variant == 0 ? 64 : 71), TonePartial.bell, env: .hit(0.85, attack: 0.004), gain: 0.8)
            c.tone(0, 3.0, n(variant == 0 ? 52 : 59), TonePartial.round, env: .hit(0.70, attack: 0.02), vibrato: Vibrato(rate: 3.1, depth: 0.08), gain: 0.35)
        case .humA, .humB, .humC, .humD:                // the caps sing with their mouths closed
            c.reset(seconds: 0.95)
            let m = Self.hums[rawValue - SoundRecipe.humA.rawValue], f = n(m)
            c.ensemble(0, 0.9, f, .choir(f, open: 0.15), detune: [-6, 5], env: ToneEnvelope(attack: 0.05, decay: 0.55, release: 0.25), vibrato: Vibrato(rate: 5.4, depth: 0.22, delay: 0.15), gain: 0.8)
            c.tone(0, 0.6, f, TonePartial.marimba, env: .hit(0.12, attack: 0.002), gain: 0.4)
        }
        c.finish(peak: 0.80, drive: 0.6)
        return c.samples
    }

    /// Scattered pebbles: tuned knocks that thin out and quieten.
    private func debris(_ c: inout ToneCanvas, from: Float, to: Float, count: Int, seed: Int, gain: Float) {
        var r = ToneNoise(seed + 71)
        for i in 0..<count {
            let x = Float(i) / Float(count), at = from + (to - from) * pow(x, 1.4) + r.range(0, 0.03), level = gain * (1 - 0.8 * x) * r.range(0.5, 1), f = r.range(280, 1100)
            c.tone(at, 0.09, f, to: f * 0.8, TonePartial.marimba, env: .hit(0.016, attack: 0.0008), gain: level)
            c.noise(at, 0.05, .band, f * 3, q: 1.4, env: .hit(0.010, attack: 0.0006), seed: seed + i * 3, gain: level * 0.7)
        }
    }
}
