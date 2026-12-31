import simd

/// Three keys across a particle's life (birth, early peak, death), eased between.
struct LifeCurve {
    var birth: Float, peak: Float, death: Float
    init(_ birth: Float, _ peak: Float, _ death: Float) { self.birth = birth; self.peak = peak; self.death = death }
    func at(_ u: Float) -> Float { u < 0.3 ? lerp(birth, peak, smoothstep01(u / 0.3)) : lerp(peak, death, (u - 0.3) / 0.7) }
}
struct LifeColor {
    var birth: Vec3, middle: Vec3, death: Vec3
    init(_ birth: Vec3, _ middle: Vec3, _ death: Vec3) { self.birth = birth; self.middle = middle; self.death = death }
    init(_ only: Vec3) { self.init(only, only, only) }
    func at(_ u: Float) -> Vec3 { u < 0.35 ? lerp(birth, middle, u / 0.35) : lerp(middle, death, (u - 0.35) / 0.65) }
}

/// One designed layer of an effect. Units are metres and seconds; colours are linear HDR.
struct ParticleLayer {
    var shape: ParticleShape
    var count: Float
    var life: ClosedRange<Float>
    var size: ClosedRange<Float>
    var color: LifeColor
    var speed: ClosedRange<Float> = 0...0
    var spread: Float = 1                          // 0 follows the emit direction ... 1 any direction
    var grow = LifeCurve(0.6, 1, 1)
    var alpha: Float = 1
    var additive: Float = 0
    var ring = false                               // spawn on a circle around the direction, `radial` pushes out (+) or in (-)
    var arc = false                                // spawn along a level crescent in front, swept from one side to the other
    var level = false                              // stay horizontal whatever the emit direction
    var radius: Float = 0, jitter: Float = 1, radial: Float = 1, swirl: Float = 0, raise: Float = 0
    var lift: Float = 0, gravity: Float = 0, drag: Float = 0, turbulence: Float = 0
    var stretch: Float = 0, spin: Float = 0, flicker: Float = 0
    var fadeIn: Float = 0.06, fadeOut: Float = 0.45
    var delay: ClosedRange<Float> = 0...0
    var tintable = false, upright = false
    var minor = false                              // first to go when the pool fills up
    var trickle = false                            // continuous: count is per call and may be below one

    private static let fire = LifeColor(Vec3(7.5, 4.6, 1.5), Vec3(5.2, 1.7, 0.28), Vec3(1.3, 0.16, 0.03))
    /// Fire for large overlapping sprites: dim enough that only the overlaps burn white. Mostly covering, so it stays orange over sunlit ground.
    private static let flame = LifeColor(Vec3(2.6, 1.35, 0.40), Vec3(1.9, 0.62, 0.11), Vec3(0.60, 0.08, 0.015))
    private static let gold = LifeColor(Vec3(6.5, 5.0, 2.2), Vec3(5.0, 2.7, 0.55), Vec3(2.2, 0.7, 0.10))
    private static let ink = LifeColor(Vec3(0.10, 0.035, 0.20), Vec3(0.045, 0.018, 0.10), Vec3(0.02, 0.012, 0.05))
    private static let hex = LifeColor(Vec3(3.6, 0.9, 5.2), Vec3(2.0, 0.3, 3.6), Vec3(0.5, 0.05, 1.2))
    private static let soil = LifeColor(Vec3(0.50, 0.41, 0.28), Vec3(0.56, 0.48, 0.36), Vec3(0.62, 0.57, 0.48))
    private static let mist = LifeColor(Vec3(0.80, 0.88, 0.95))
    private static let soot = LifeColor(Vec3(0.30, 0.14, 0.08), Vec3(0.13, 0.10, 0.10), Vec3(0.20, 0.18, 0.19))
    private static let blades = LifeColor(Vec3(0.16, 0.42, 0.07), Vec3(0.20, 0.46, 0.09), Vec3(0.28, 0.42, 0.10))

    /// A single bright pulse that sells the first frames of an impact.
    private static func flash(_ size: Float, _ color: Vec3, life: Float = 0.16, tint: Bool = false, delay: ClosedRange<Float> = 0...0) -> Self {
        Self(shape: .soft, count: 1, life: life...life, size: size...size, color: LifeColor(color * 0.40, color * 0.26, color * 0.08), grow: LifeCurve(0.6, 1, 1.3),
             alpha: 0.8, additive: 1, fadeIn: 0.02, fadeOut: 0.05, delay: delay, tintable: tint)
    }
    /// Expanding halo.
    private static func halo(_ size: Float, _ color: Vec3, life: Float = 0.4, alpha: Float = 0.7, tint: Bool = false, delay: ClosedRange<Float> = 0...0) -> Self {
        Self(shape: .ring, count: 1, life: life...life, size: size...size, color: LifeColor(color * 0.55, color * 0.32, color * 0.12), grow: LifeCurve(0.2, 0.75, 1.1),
             alpha: alpha * 0.36, additive: 1, fadeIn: 0.03, fadeOut: 0.1, delay: delay, tintable: tint, upright: true)
    }
    /// Low rolling dust pushed out along the ground.
    private static func skirt(_ count: Float, radius: Float, speed: ClosedRange<Float>, size: ClosedRange<Float>, _ color: LifeColor, alpha: Float = 0.42, life: ClosedRange<Float> = 0.4...0.8, level: Bool = true) -> Self {
        Self(shape: .smoke, count: count, life: life, size: size, color: color, speed: speed, spread: 0.3, grow: LifeCurve(0.45, 1, 1.75), alpha: alpha,
             ring: true, level: level, radius: radius, jitter: 0.25, radial: 0.92, raise: 0.1, lift: 0.25, gravity: -0.4, drag: 4.2, turbulence: 0.8, spin: 1.2, fadeOut: 0.2)
    }

    static func recipe(for effect: ParticleEffect) -> [ParticleLayer] {
        switch effect {

        // MARK: Moving around
        case .dust: [
            Self(shape: .smoke, count: 5, life: 0.45...0.9, size: 0.14...0.26, color: soil, speed: 0.3...1.0, spread: 0.7, grow: LifeCurve(0.5, 1, 1.8), alpha: 0.38,
                 radius: 0.18, lift: 0.35, gravity: -0.3, drag: 3, turbulence: 1, spin: 1.4, fadeOut: 0.2, minor: true)]
        case .footGrass: [
            Self(shape: .leaf, count: 4, life: 0.35...0.6, size: 0.035...0.06, color: blades, speed: 0.7...1.7, spread: 0.55, radius: 0.12, gravity: 7, drag: 1.4, spin: 9, minor: true, trickle: true),
            Self(shape: .smoke, count: 2, life: 0.3...0.55, size: 0.09...0.15, color: soil, speed: 0.2...0.5, spread: 0.7, grow: LifeCurve(0.5, 1, 1.7), alpha: 0.24, radius: 0.08, drag: 3, spin: 1, fadeOut: 0.2, minor: true, trickle: true)]
        case .jumpPuff: [                          // also the double jump, so it reads in mid-air
            skirt(9, radius: 0.22, speed: 1.4...2.3, size: 0.13...0.22, LifeColor(Vec3(0.78, 0.78, 0.74), Vec3(0.82, 0.83, 0.82), Vec3(0.86, 0.88, 0.9)), alpha: 0.42, level: false),
            Self(shape: .soft, count: 5, life: 0.3...0.6, size: 0.03...0.05, color: gold, speed: 1.0...2.0, spread: 0.3, additive: 1, ring: true, radius: 0.25, radial: 0.8, drag: 2.4, turbulence: 2, minor: true)]
        case .landPuff: [
            skirt(12, radius: 0.28, speed: 1.8...3.2, size: 0.16...0.28, soil, alpha: 0.46),
            Self(shape: .leaf, count: 6, life: 0.45...0.8, size: 0.035...0.065, color: blades, speed: 1.6...3.0, spread: 0.6, radius: 0.3, gravity: 8, drag: 1.2, spin: 11, minor: true)]
        case .springPuff: [                        // spores tossed off a bouncy cap
            halo(1.5, Vec3(1.2, 2.6, 2.2), life: 0.35, alpha: 0.5),
            skirt(9, radius: 0.7, speed: 1.6...2.6, size: 0.18...0.30, LifeColor(Vec3(0.85, 0.72, 0.80), Vec3(0.80, 0.74, 0.86), Vec3(0.75, 0.78, 0.9)), alpha: 0.40),
            Self(shape: .soft, count: 18, life: 0.7...1.5, size: 0.035...0.07, color: LifeColor(Vec3(2.6, 4.2, 3.0), Vec3(1.2, 3.0, 2.6), Vec3(0.3, 0.9, 1.2)), speed: 2.0...4.6, spread: 0.45,
                 additive: 1, radius: 0.6, gravity: 1.6, drag: 2.0, turbulence: 5, flicker: 0.5)]
        case .waterSplash: [
            Self(shape: .droplet, count: 30, life: 0.5...1.0, size: 0.05...0.11, color: LifeColor(Vec3(0.75, 0.95, 1.15), Vec3(0.55, 0.80, 1.0), Vec3(0.6, 0.85, 1.0)), speed: 3.2...7.0, spread: 0.42,
                 alpha: 0.8, radius: 0.35, gravity: 13, drag: 0.4, stretch: 0.56, fadeOut: 0.6),
            skirt(12, radius: 0.5, speed: 1.6...3.4, size: 0.30...0.5, mist, alpha: 0.42, life: 0.6...1.1),
            Self(shape: .smoke, count: 7, life: 0.5...0.9, size: 0.3...0.5, color: mist, speed: 1.8...3.6, spread: 0.25, grow: LifeCurve(0.4, 1, 1.6), alpha: 0.4, radius: 0.3, gravity: 3, drag: 1.6, spin: 1, fadeOut: 0.25),
            halo(1.7, Vec3(0.8, 1.2, 1.5), life: 0.55, alpha: 0.45)]

        // MARK: Staff and dash
        case .dashTrail: [
            Self(shape: .soft, count: 5, life: 0.16...0.36, size: 0.12...0.22, color: flame, speed: 1.5...4, spread: 0.08, grow: LifeCurve(1, 0.9, 0.15),
                 alpha: 0.42, additive: 0.25, radius: 0.24, drag: 2, stretch: 1.4, tintable: true, trickle: true),
            Self(shape: .spark, count: 2, life: 0.25...0.5, size: 0.053...0.095, color: gold, speed: 1.0...2.8, spread: 0.5, grow: LifeCurve(1, 1, 0.3), additive: 1, radius: 0.25, drag: 2.5, turbulence: 3, stretch: 0.9, tintable: true, trickle: true),
            Self(shape: .smoke, count: 0.8, life: 0.3...0.6, size: 0.12...0.2, color: soil, speed: 0.2...0.6, grow: LifeCurve(0.5, 1, 1.7), alpha: 0.24, radius: 0.12, drag: 2, spin: 1, fadeOut: 0.2, minor: true, trickle: true)]
        case .swingArc: [                          // a crescent of lantern light left hanging behind the staff
            Self(shape: .soft, count: 16, life: 0.14...0.24, size: 0.17...0.25, color: LifeColor(Vec3(2.0, 1.25, 0.45), Vec3(1.4, 0.55, 0.12), Vec3(0.5, 0.10, 0.02)), speed: 0.4...1.0, spread: 0, grow: LifeCurve(1, 0.9, 0.15),
                 alpha: 0.5, additive: 1, arc: true, radius: 1.35, jitter: 0.03, radial: 0.3, swirl: 0.8, tintable: true),
            Self(shape: .spark, count: 18, life: 0.16...0.40, size: 0.05...0.09, color: gold, speed: 2.5...5.5, spread: 0.1, grow: LifeCurve(1, 1, 0.25), additive: 1, arc: true, radius: 1.4, jitter: 0.08, radial: 0.45, swirl: 0.75,
                 gravity: 3, drag: 3, stretch: 1, tintable: true)]
        case .spinRing: [                          // lantern light flung round in a hoop
            Self(shape: .spark, count: 34, life: 0.22...0.5, size: 0.063...0.116, color: gold, speed: 5...8.5, spread: 0.1, grow: LifeCurve(1, 1, 0.2), additive: 1, ring: true, level: true, radius: 0.9, jitter: 0.12, radial: 0.9, swirl: 0.72,
                 drag: 4, stretch: 0.9, tintable: true),
            Self(shape: .soft, count: 14, life: 0.2...0.42, size: 0.16...0.26, color: LifeColor(Vec3(2.0, 1.1, 0.32), Vec3(1.3, 0.45, 0.09), Vec3(0.4, 0.07, 0.02)), speed: 3...5, grow: LifeCurve(0.8, 1, 0.3), alpha: 0.5, additive: 1,
                 ring: true, level: true, radius: 1.0, jitter: 0.1, radial: 0.8, swirl: 0.8, drag: 4, tintable: true),
            skirt(10, radius: 0.9, speed: 1.6...2.8, size: 0.16...0.26, soil, alpha: 0.28)]

        // MARK: Hits
        case .hitSpark: [
            flash(0.55, Vec3(8, 6.4, 4.0), life: 0.12, tint: true),
            Self(shape: .star, count: 1, life: 0.18...0.18, size: 0.50...0.62, color: LifeColor(Vec3(8, 7, 5), Vec3(6, 4, 1.6), Vec3(2, 0.8, 0.2)), grow: LifeCurve(0.4, 1, 0.5), additive: 1, spin: 3, fadeIn: 0.02, fadeOut: 0.3, tintable: true),
            Self(shape: .spark, count: 14, life: 0.18...0.42, size: 0.059...0.116, color: gold, speed: 4...10, spread: 0.75, grow: LifeCurve(1, 1, 0.2), additive: 1, radius: 0.1, gravity: 9, drag: 4, stretch: 0.9, fadeIn: 0.01, tintable: true),
            Self(shape: .droplet, count: 6, life: 0.3...0.55, size: 0.04...0.075, color: ink, speed: 2...5, spread: 0.7, alpha: 0.9, radius: 0.12, gravity: 13, drag: 1, stretch: 0.49, minor: true)]
        case .stompBurst: [
            flash(0.8, Vec3(6, 5, 3), life: 0.13),
            halo(1.5, Vec3(4.0, 3.0, 1.3), life: 0.32, alpha: 0.75),
            Self(shape: .star, count: 7, life: 0.4...0.7, size: 0.10...0.17, color: gold, speed: 3.4...5.4, spread: 0.2, grow: LifeCurve(0.5, 1, 0.3), additive: 1, ring: true, level: true, radius: 0.35, radial: 0.72, gravity: 8, drag: 1.8, spin: 6, tintable: true),
            skirt(12, radius: 0.35, speed: 2.4...4.0, size: 0.18...0.30, soil, alpha: 0.42)]
        case .enemyPoof: [                         // ink bursts, and the light it had swallowed escapes
            flash(1.0, Vec3(3.4, 1.8, 5.4), life: 0.18),
            Self(shape: .smoke, count: 16, life: 0.5...1.1, size: 0.26...0.46, color: ink, speed: 0.9...3.0, grow: LifeCurve(0.5, 1, 1.35), alpha: 0.82, radius: 0.28, lift: 0.7, gravity: -0.6, drag: 3.2, turbulence: 2.2, spin: 1.8, fadeOut: 0.3),
            Self(shape: .droplet, count: 10, life: 0.4...0.8, size: 0.05...0.10, color: ink, speed: 2.6...5.4, spread: 0.7, alpha: 0.95, radius: 0.2, gravity: 13, drag: 0.6, stretch: 0.49, fadeOut: 0.6),
            Self(shape: .soft, count: 15, life: 0.8...1.6, size: 0.05...0.10, color: gold, speed: 1.0...2.6, spread: 0.6, grow: LifeCurve(0.3, 1, 0.4), additive: 1, radius: 0.3, lift: 0.9, gravity: -1.6, drag: 2.0, turbulence: 5, flicker: 0.45, delay: 0.05...0.28, tintable: true),
            halo(1.3, Vec3(2.2, 1.0, 3.6), life: 0.36, alpha: 0.6)]

        // MARK: Tools
        case .emberTrail: [
            Self(shape: .soft, count: 1.8, life: 0.16...0.34, size: 0.13...0.22, color: flame, speed: 0.1...0.5, grow: LifeCurve(1, 0.85, 0.15), alpha: 0.7, additive: 0.25, radius: 0.05, lift: 0.4, drag: 2, turbulence: 3, tintable: true, trickle: true),
            Self(shape: .spark, count: 0.9, life: 0.3...0.7, size: 0.042...0.076, color: fire, speed: 0.5...1.8, grow: LifeCurve(1, 1, 0.2), additive: 1, radius: 0.08, gravity: 3, drag: 1.2, turbulence: 4, stretch: 0.63, flicker: 0.3, tintable: true, trickle: true),
            Self(shape: .smoke, count: 0.4, life: 0.4...0.8, size: 0.10...0.17, color: soot, speed: 0.1...0.3, grow: LifeCurve(0.5, 1, 1.9), alpha: 0.24, lift: 0.5, drag: 1, spin: 1, fadeOut: 0.2, minor: true, trickle: true)]
        case .emberBurst: [
            flash(1.0, Vec3(8, 4.4, 1.4), life: 0.16),
            Self(shape: .soft, count: 14, life: 0.25...0.55, size: 0.20...0.36, color: flame, speed: 1.0...3.4, grow: LifeCurve(0.6, 1, 0.2), alpha: 0.75, additive: 0.25, radius: 0.15, lift: 0.9, gravity: -2, drag: 3.6, turbulence: 4),
            Self(shape: .spark, count: 20, life: 0.35...0.9, size: 0.055...0.101, color: fire, speed: 3...7, spread: 0.7, grow: LifeCurve(1, 1, 0.2), additive: 1, radius: 0.1, gravity: 9, drag: 1.6, stretch: 0.81, flicker: 0.3),
            Self(shape: .smoke, count: 6, life: 0.6...1.2, size: 0.22...0.38, color: soot, speed: 0.5...1.4, grow: LifeCurve(0.4, 1, 1.7), alpha: 0.32, radius: 0.2, lift: 0.9, gravity: -0.5, drag: 1.8, turbulence: 1.5, spin: 1, fadeOut: 0.2, delay: 0.03...0.14)]
        case .gust: [                              // ribbons of pale air with a few leaves caught in them
            Self(shape: .spark, count: 6, life: 0.25...0.5, size: 0.059...0.105, color: LifeColor(Vec3(1.2, 1.5, 1.6), Vec3(0.9, 1.2, 1.35), Vec3(0.4, 0.6, 0.7)), speed: 7...12, spread: 0.12, grow: LifeCurve(0.7, 1, 0.5),
                 alpha: 0.5, additive: 1, radius: 0.4, drag: 1.8, turbulence: 5, stretch: 1.17, fadeIn: 0.2, tintable: true),
            Self(shape: .smoke, count: 4, life: 0.35...0.65, size: 0.22...0.36, color: LifeColor(Vec3(0.88, 0.95, 0.98)), speed: 5...8.5, spread: 0.14, grow: LifeCurve(0.35, 1, 2.1), alpha: 0.13, radius: 0.18, drag: 1.6, turbulence: 3, spin: 2.4, fadeIn: 0.15, fadeOut: 0.25, tintable: true),
            Self(shape: .leaf, count: 0.8, life: 0.6...1.1, size: 0.05...0.085, color: blades, speed: 5...9, spread: 0.18, radius: 0.35, lift: 0.6, gravity: 1.6, drag: 1.6, turbulence: 9, spin: 9, minor: true, trickle: true)]
        case .seedFuse: [
            Self(shape: .spark, count: 2.4, life: 0.12...0.32, size: 0.038...0.071, color: LifeColor(Vec3(8, 7, 3.4), Vec3(6, 3, 0.6), Vec3(2, 0.4, 0.05)), speed: 1.4...3.4, spread: 0.6, grow: LifeCurve(1, 1, 0.2), additive: 1, gravity: 6, drag: 1.5, stretch: 0.72, tintable: true, trickle: true),
            Self(shape: .soft, count: 0.8, life: 0.08...0.12, size: 0.13...0.18, color: LifeColor(Vec3(2.2, 1.2, 0.35)), alpha: 0.6, additive: 1, tintable: true, trickle: true),
            Self(shape: .smoke, count: 0.6, life: 0.4...0.8, size: 0.07...0.12, color: LifeColor(Vec3(0.62, 0.60, 0.58)), speed: 0.1...0.3, grow: LifeCurve(0.4, 1, 2.2), alpha: 0.30, lift: 0.7, drag: 0.8, turbulence: 1.6, spin: 1, fadeOut: 0.2, minor: true, trickle: true)]
        case .explosion: [
            flash(3.2, Vec3(9, 6.0, 2.6), life: 0.2),
            halo(3.6, Vec3(5.0, 2.8, 1.0), life: 0.42, alpha: 0.75),
            Self(shape: .soft, count: 24, life: 0.25...0.62, size: 0.42...0.85, color: flame, speed: 2.4...7.0, grow: LifeCurve(0.5, 1, 0.25), alpha: 0.72, additive: 0.25, radius: 0.35, lift: 1.0, gravity: -2.5, drag: 5, turbulence: 5),
            Self(shape: .smoke, count: 28, life: 1.0...2.1, size: 0.55...1.05, color: soot, speed: 1.6...4.6, grow: LifeCurve(0.35, 1, 1.6), alpha: 0.72, radius: 0.4, lift: 1.2, gravity: -0.7, drag: 2.8, turbulence: 1.8, spin: 1.1, fadeIn: 0.12, fadeOut: 0.25, delay: 0.02...0.16),
            Self(shape: .spark, count: 40, life: 0.45...1.2, size: 0.074...0.147, color: fire, speed: 6...14, spread: 0.85, grow: LifeCurve(1, 1, 0.2), additive: 1, radius: 0.2, gravity: 11, drag: 1.7, stretch: 0.72, flicker: 0.25),
            Self(shape: .leaf, count: 14, life: 0.8...1.4, size: 0.06...0.12, color: LifeColor(Vec3(0.30, 0.17, 0.07), Vec3(0.24, 0.13, 0.05), Vec3(0.16, 0.09, 0.04)), speed: 4...8.5, spread: 0.6, radius: 0.3, gravity: 13, drag: 0.7, spin: 14, fadeOut: 0.75)]

        // MARK: Rewards
        case .glimmerPop: [
            flash(0.55, Vec3(4.4, 5.0, 3.0), life: 0.16, tint: true),
            halo(0.70, Vec3(2.6, 3.2, 1.8), life: 0.30, alpha: 0.6, tint: true),
            Self(shape: .star, count: 6, life: 0.35...0.65, size: 0.07...0.13, color: LifeColor(Vec3(6, 6, 3.4), Vec3(4.6, 3.8, 1.2), Vec3(1.8, 1.0, 0.2)), speed: 1.4...2.8, grow: LifeCurve(0.4, 1, 0.1), additive: 1, radius: 0.1, lift: 0.8, gravity: 2.5, drag: 2.6, spin: 5, flicker: 0.3, tintable: true),
            Self(shape: .soft, count: 9, life: 0.4...0.9, size: 0.028...0.05, color: LifeColor(Vec3(4.6, 5.0, 2.6), Vec3(3.2, 2.8, 0.9), Vec3(1, 0.6, 0.1)), speed: 0.8...2.2, additive: 1, radius: 0.12, lift: 0.9, drag: 2.4, turbulence: 4, tintable: true)]
        case .petalPop: [
            flash(0.8, Vec3(4.6, 1.7, 2.3), life: 0.2),
            Self(shape: .petal, count: 12, life: 0.9...1.7, size: 0.07...0.12, color: LifeColor(Vec3(1.0, 0.42, 0.55), Vec3(0.98, 0.34, 0.48), Vec3(0.9, 0.42, 0.55)), speed: 1.8...3.4, spread: 0.6, grow: LifeCurve(0.3, 1, 0.8), radius: 0.15, lift: 0.8, gravity: 2.4, drag: 2.2, turbulence: 6, spin: 5, fadeOut: 0.7),
            Self(shape: .soft, count: 12, life: 0.6...1.2, size: 0.04...0.075, color: LifeColor(Vec3(5, 2.2, 2.6), Vec3(3.4, 1.0, 1.5), Vec3(1.0, 0.2, 0.4)), speed: 0.6...1.8, additive: 1, ring: true, radius: 0.4, radial: 0.2, swirl: 0.6, lift: 1.3, drag: 1.6, turbulence: 3, flicker: 0.3)]
        case .chestOpen: [                         // a fountain of gold light
            flash(1.5, Vec3(7, 5, 2), life: 0.4),
            halo(1.6, Vec3(4.4, 3.0, 1.0), life: 0.6, alpha: 0.55),
            Self(shape: .soft, count: 12, life: 0.7...1.3, size: 0.28...0.5, color: LifeColor(Vec3(1.5, 1.0, 0.32), Vec3(1.1, 0.6, 0.14), Vec3(0.3, 0.1, 0.02)), speed: 1.0...2.4, spread: 0.12, grow: LifeCurve(0.4, 1, 0.5), alpha: 0.35, additive: 1, radius: 0.35, drag: 0.8, delay: 0...0.5),
            Self(shape: .spark, count: 36, life: 0.7...1.5, size: 0.063...0.116, color: gold, speed: 3.4...6.8, spread: 0.22, grow: LifeCurve(1, 1, 0.2), additive: 1, radius: 0.3, gravity: 5.5, drag: 0.9, turbulence: 2, stretch: 0.63, flicker: 0.35, delay: 0...0.55),
            Self(shape: .star, count: 12, life: 0.8...1.5, size: 0.09...0.18, color: gold, speed: 1.6...3.6, spread: 0.3, grow: LifeCurve(0.3, 1, 0.1), additive: 1, radius: 0.35, gravity: 1.2, drag: 1.4, spin: 4, flicker: 0.4, delay: 0.05...0.6)]
        case .checkpoint: [
            flash(1.0, Vec3(7, 4.4, 1.6), life: 0.24),
            halo(1.4, Vec3(4.2, 2.5, 0.8), life: 0.5, alpha: 0.6),
            Self(shape: .soft, count: 8, life: 0.4...0.8, size: 0.14...0.24, color: flame, speed: 0.4...1.2, grow: LifeCurve(0.5, 1, 0.2), alpha: 0.6, additive: 0.25, radius: 0.12, lift: 0.9, drag: 1.6, turbulence: 3),
            Self(shape: .soft, count: 24, life: 1.0...1.9, size: 0.035...0.065, color: gold, speed: 1.2...2.2, additive: 1, ring: true, radius: 0.55, jitter: 0.2, radial: 0.3, swirl: 0.85, lift: 1.1, drag: 1.0, turbulence: 2.4, flicker: 0.4, delay: 0...0.35)]
        case .lanternIgnite: [                     // the heart of the game: light rushes in, blooms, then drifts down like snow
            Self(shape: .spark, count: 26, life: 0.28...0.36, size: 0.084...0.147, color: gold, speed: 7...9, spread: 0.1, additive: 1, ring: true, radius: 2.4, jitter: 0.3, radial: -0.95, swirl: 0.15, stretch: 0.9, fadeIn: 0.3, fadeOut: 0.8),
            flash(3.4, Vec3(4.6, 2.7, 0.9), life: 0.5, delay: 0.26...0.26),
            halo(4.2, Vec3(5, 3.2, 1.2), life: 0.7, alpha: 0.65, delay: 0.28...0.28),
            halo(6.5, Vec3(3.0, 1.8, 0.7), life: 1.1, alpha: 0.4, delay: 0.42...0.42),
            Self(shape: .soft, count: 24, life: 0.5...1.1, size: 0.35...0.7, color: flame, speed: 1.2...3.8, grow: LifeCurve(0.4, 1, 0.2), alpha: 0.65, additive: 0.25, radius: 0.3, lift: 1.8, gravity: -2, drag: 2.6, turbulence: 5, delay: 0.26...0.5),
            Self(shape: .spark, count: 50, life: 0.8...1.8, size: 0.074...0.147, color: fire, speed: 4...9.5, spread: 0.8, grow: LifeCurve(1, 1, 0.2), additive: 1, radius: 0.3, gravity: 5, drag: 1.5, turbulence: 3, stretch: 0.63, flicker: 0.3, delay: 0.26...0.4),
            Self(shape: .star, count: 26, life: 1.6...3.4, size: 0.08...0.17, color: gold, speed: 2.0...5.5, grow: LifeCurve(0.3, 1, 0.2), additive: 1, radius: 0.5, lift: 1.4, gravity: 1.1, drag: 1.7, turbulence: 2.4, spin: 2, flicker: 0.7, fadeOut: 0.6, delay: 0.3...0.9)]
        case .lanternFire: [
            Self(shape: .soft, count: 3, life: 0.45...0.9, size: 0.16...0.30, color: flame, speed: 0.1...0.4, grow: LifeCurve(0.55, 1, 0.1), alpha: 0.5, additive: 0.25, radius: 0.16, lift: 1.2, gravity: -0.8, drag: 0.6, turbulence: 2.6, fadeIn: 0.2, delay: 0...0.1, tintable: true, trickle: true),
            Self(shape: .spark, count: 1.1, life: 0.9...1.9, size: 0.038...0.071, color: fire, speed: 0.3...0.9, spread: 0.6, grow: LifeCurve(1, 1, 0.3), additive: 1, radius: 0.2, lift: 1.1, gravity: -0.4, drag: 0.7, turbulence: 4, stretch: 0.45, flicker: 0.5, delay: 0...0.1, tintable: true, minor: true, trickle: true),
            Self(shape: .smoke, count: 0.25, life: 1.0...1.8, size: 0.14...0.24, color: LifeColor(Vec3(0.34, 0.27, 0.24)), speed: 0.1...0.2, grow: LifeCurve(0.4, 1, 2.2), alpha: 0.13, radius: 0.08, raise: 0.5, lift: 0.9, drag: 0.4, turbulence: 0.9, spin: 0.7, fadeIn: 0.25, fadeOut: 0.3, minor: true, trickle: true)]
        case .respawn: [                           // light spirals up and becomes Daka again
            Self(shape: .soft, count: 40, life: 0.7...1.3, size: 0.04...0.08, color: gold, speed: 1.6...2.6, grow: LifeCurve(0.3, 1, 0.2), additive: 1, ring: true, radius: 0.75, jitter: 0.12, radial: -0.35, swirl: 0.86, lift: 1.9, drag: 0.8, turbulence: 1.4, flicker: 0.3, delay: 0...0.55),
            halo(1.2, Vec3(3.8, 2.4, 0.9), life: 0.5, alpha: 0.6),
            flash(1.3, Vec3(5, 3.6, 1.6), life: 0.45, delay: 0.1...0.1),
            Self(shape: .star, count: 9, life: 0.6...1.1, size: 0.08...0.15, color: gold, speed: 0.6...1.8, grow: LifeCurve(0.3, 1, 0.1), additive: 1, radius: 0.5, raise: 0.7, lift: 0.7, drag: 1.4, spin: 3, flicker: 0.5, delay: 0.2...0.7)]
        case .sleepyFirefly: [
            Self(shape: .soft, count: 1, life: 2.6...4.8, size: 0.035...0.055, color: LifeColor(Vec3(3.4, 4.6, 1.0), Vec3(3.8, 4.2, 0.8), Vec3(2.2, 2.0, 0.3)), speed: 0.2...0.5, additive: 1, radius: 0.5, drag: 0.5, turbulence: 1.1, flicker: 0.95, fadeIn: 0.15, fadeOut: 0.75, tintable: true, minor: true, trickle: true),
            Self(shape: .soft, count: 0.5, life: 2.0...3.4, size: 0.16...0.24, color: LifeColor(Vec3(0.6, 0.85, 0.2)), speed: 0.1...0.4, alpha: 0.16, additive: 1, radius: 0.5, drag: 0.5, turbulence: 1.0, flicker: 0.8, fadeIn: 0.3, fadeOut: 0.5, tintable: true, minor: true, trickle: true)]

        // MARK: Destruction
        case .rockBreak: [
            flash(1.3, Vec3(6, 2.8, 0.8), life: 0.16),
            Self(shape: .smoke, count: 18, life: 0.7...1.5, size: 0.34...0.62, color: LifeColor(Vec3(0.44, 0.41, 0.38), Vec3(0.52, 0.49, 0.46), Vec3(0.6, 0.58, 0.56)), speed: 1.4...4.0, grow: LifeCurve(0.4, 1, 1.6), alpha: 0.5, radius: 0.5, lift: 0.5, drag: 3.2, turbulence: 1.4, spin: 1.2, fadeOut: 0.2),
            Self(shape: .droplet, count: 24, life: 0.7...1.3, size: 0.05...0.13, color: LifeColor(Vec3(0.34, 0.31, 0.30), Vec3(0.28, 0.26, 0.25), Vec3(0.24, 0.22, 0.22)), speed: 3...7.5, spread: 0.65, radius: 0.6, gravity: 15, drag: 0.5, spin: 13, fadeIn: 0.01, fadeOut: 0.8),
            Self(shape: .spark, count: 18, life: 0.4...0.9, size: 0.063...0.116, color: fire, speed: 4...8, spread: 0.8, grow: LifeCurve(1, 1, 0.2), additive: 1, radius: 0.5, gravity: 10, drag: 1.5, stretch: 0.72)]

        // MARK: The Snuffer
        case .bossSlam: [
            flash(2.6, Vec3(5.2, 2.6, 6.4), life: 0.18),
            Self(shape: .soft, count: 40, life: 0.30...0.55, size: 0.35...0.6, color: LifeColor(Vec3(2.4, 1.1, 3.4), Vec3(1.2, 0.35, 2.0), Vec3(0.3, 0.05, 0.7)), speed: 9...12, spread: 0, grow: LifeCurve(0.7, 1, 0.5),
                 alpha: 0.5, additive: 1, ring: true, level: true, radius: 0.8, jitter: 0.15, radial: 1, raise: 0.15, drag: 1.6),
            skirt(34, radius: 0.9, speed: 6...10, size: 0.4...0.75, LifeColor(Vec3(0.34, 0.29, 0.36), Vec3(0.44, 0.40, 0.45), Vec3(0.52, 0.5, 0.54)), alpha: 0.5, life: 0.6...1.2),
            Self(shape: .spark, count: 30, life: 0.35...0.8, size: 0.084...0.158, color: hex, speed: 5...11, spread: 0.3, grow: LifeCurve(1, 1, 0.2), additive: 1, ring: true, radius: 0.9, radial: 0.75, gravity: 9, drag: 1.6, stretch: 0.81),
            Self(shape: .droplet, count: 16, life: 0.7...1.3, size: 0.05...0.12, color: LifeColor(Vec3(0.22, 0.19, 0.25)), speed: 4...8, spread: 0.4, radius: 0.8, gravity: 15, drag: 0.5, spin: 12, fadeOut: 0.8)]
        case .bossCharge: [                        // light sucked out of the air
            Self(shape: .spark, count: 3, life: 0.32...0.42, size: 0.074...0.126, color: LifeColor(Vec3(1.2, 0.3, 2.0), Vec3(3.4, 1.0, 5.0), Vec3(6, 3.4, 7)), speed: 5...6.5, spread: 0.15, additive: 1, ring: true, radius: 2.2, jitter: 0.5, radial: -0.95, swirl: 0.25, stretch: 0.99, fadeIn: 0.4, fadeOut: 0.85, tintable: true, trickle: true),
            Self(shape: .smoke, count: 1.2, life: 0.4...0.6, size: 0.24...0.4, color: ink, speed: 2.6...3.6, grow: LifeCurve(1, 0.9, 0.3), alpha: 0.6, ring: true, radius: 1.7, jitter: 0.5, radial: -0.9, swirl: 0.4, spin: 3, fadeIn: 0.3, trickle: true),
            Self(shape: .soft, count: 1, life: 0.12...0.2, size: 0.4...0.7, color: LifeColor(Vec3(1.1, 0.35, 1.8)), alpha: 0.4, additive: 1, radius: 0.1, fadeIn: 0.3, tintable: true, trickle: true)]
        case .bossDeath: [                         // rolling bursts, then every stolen light set free at once
            flash(3.0, Vec3(5, 3, 7), life: 0.25),
            flash(3.0, Vec3(7, 4, 5), life: 0.25, delay: 0.45...0.45),
            flash(3.6, Vec3(8, 5, 4), life: 0.28, delay: 0.9...0.9),
            flash(7.0, Vec3(9, 7, 4), life: 0.7, delay: 1.5...1.5),
            halo(4.0, Vec3(3, 1.4, 4.6), life: 0.5, delay: 0.45...0.45),
            halo(9.0, Vec3(5, 3.4, 1.5), life: 1.0, delay: 1.5...1.5),
            Self(shape: .smoke, count: 44, life: 0.9...2.0, size: 0.6...1.25, color: ink, speed: 1.6...5.0, grow: LifeCurve(0.4, 1, 1.4), alpha: 0.8, radius: 1.5, lift: 1.4, gravity: -0.9, drag: 2.2, turbulence: 2.2, spin: 1.4, fadeOut: 0.3, delay: 0...1.5),
            Self(shape: .spark, count: 80, life: 0.7...1.8, size: 0.095...0.189, color: gold, speed: 7...15, grow: LifeCurve(1, 1, 0.2), additive: 1, radius: 0.8, gravity: 5, drag: 1.6, stretch: 0.63, flicker: 0.3, delay: 1.45...1.6),
            Self(shape: .soft, count: 60, life: 2.2...4.6, size: 0.07...0.14, color: gold, speed: 2...8, additive: 1, radius: 1.3, lift: 1.5, gravity: -0.5, drag: 1.8, turbulence: 3.2, flicker: 0.6, fadeOut: 0.6, delay: 1.5...2.2),
            Self(shape: .star, count: 30, life: 1.4...3.2, size: 0.14...0.28, color: gold, speed: 3...9, grow: LifeCurve(0.3, 1, 0.1), additive: 1, radius: 0.8, gravity: 1.2, drag: 1.6, spin: 3, flicker: 0.6, delay: 1.5...1.9)]
        }
    }
}
