import Foundation
import simd

/// The five lights to play in. `story` is the light the tale gives each place; the others are one hour for all the worlds.
enum TimeOfDay: Int, CaseIterable, Codable {
    case story, morning, day, dusk, night
    var title: String { ["Story light", "Morning", "Day", "Dusk", "Night"][rawValue] }
    /// Nil for the tale's own light.
    var hour: Float? { self == .story ? nil : [0, 7.2, 13, 19.3, 23.5][rawValue] }
    var next: Self { Self(rawValue: (rawValue + 1) % Self.allCases.count) ?? .story }
    /// What people would call an hour.
    static func named(_ hour: Float) -> Self {
        switch DayClock.wrapped(hour) { case 5.6..<10: .morning; case 10..<17: .day; case 17..<21: .dusk; default: .night }
    }
}

/// The hour that the light follows. It changes nothing but the light: no quest, foe, timer or saved step ever reads it.
/// A tap sweeps on to the next time; holding lets the hours run and they stop where the finger lifts. While a scene plays the tale's own light is back.
struct DayClock {
    /// What the player chose: an hour from 0 to 24, or nil for the tale's own light. This is what a settings file remembers.
    private(set) var choice: Float?
    /// Reduced motion: the light cross-fades in place, the sky does not race.
    var calm = false

    /// A place on the day: an hour, and how much of the tale's own light there is instead.
    private struct Moment { var hour: Float = 0, story: Float = 1 }
    private var now = Moment(), from = Moment(), goal = Moment()
    private var passed: Float = 1, length: Float = 1                 // of the sweep, seconds
    private var pressed: Float = 0, pace: Float = 0, busy: Float = 0
    private var stage: Float = 0, wasOnStage = false, snapped = false       // 1 while a scene holds the light; the scene took it at a cut of the camera

    static let holdDelay: Float = 0.35, hoursPerSecond: Float = 2.2, sweepSeconds: Float = 3
    static func wrapped(_ hour: Float) -> Float { let h = hour.truncatingRemainder(dividingBy: 24); return h < 0 ? h + 24 : h }

    var time: TimeOfDay { choice.map(TimeOfDay.named) ?? .story }
    var isSweeping: Bool { passed < length }
    var isRunning: Bool { pace > 0 }
    /// How quickly the picture follows, per second. High while the hours move, so that light and shadow keep step; at a cut there is nothing to follow.
    var quickness: Float { snapped ? .infinity : busy > 0 ? 9 : 0.9 }
    /// The hour in the sky right now, whatever the tale lays over it.
    var hour: Float { Self.wrapped(now.hour) }
    /// How dark it is, 0 by day to 1 by night, for sounds that follow the hour. Nil in the tale's own light.
    var darkness: Float? { now.story + stage > 0.5 ? nil : DayLight.darkness(now.hour) }

    /// Straight to a remembered choice, without a sweep.
    mutating func restore(_ hour: Float?) {
        choice = hour.flatMap { $0.isFinite ? Self.wrapped($0) : nil }
        now = Moment(hour: choice ?? 0, story: choice == nil ? 1 : 0); from = now; goal = now; passed = 1; length = 1; pace = 0; pressed = 0
    }
    mutating func next(region: Int) { choose(time.next, region: region) }
    mutating func choose(_ t: TimeOfDay, region: Int) {
        if now.story >= 1 { now.hour = DayLight.storyHour(region) }
        choice = t.hour; pace = 0
        var way = Self.wrapped((t.hour ?? DayLight.storyHour(region)) - now.hour); if way > 17 { way -= 24 }      // on, not back, unless it is only just past
        from = now; goal = Moment(hour: now.hour + way, story: t == .story ? 1 : 0); passed = 0; length = calm ? 2.2 : Self.sweepSeconds + max(abs(way) - 8, 0) * 0.08
    }

    /// Once per frame. `held` is the button; `onStage` that a scene or the ending has the light, `cut` that it began with a new view.
    mutating func update(dt: Float, held: Bool, onStage: Bool, cut: Bool = false, region: Int) {
        snapped = cut && onStage && !wasOnStage; wasOnStage = onStage
        stage = onStage ? (snapped ? 1 : min(stage + dt / 1.2, 1)) : max(stage - dt / 2.4, 0)
        if held && !onStage {
            pressed += dt
            if pressed > Self.holdDelay {
                if now.story >= 1 { now.hour = DayLight.storyHour(region) }
                passed = length; pace = min(pace + dt * 2.5, 1)
                now.hour = Self.wrapped(now.hour + pace * Self.hoursPerSecond * (calm ? 0.5 : 1) * dt); now.story = max(now.story - dt / 0.9, 0); choice = now.hour
            }
        } else {
            if pressed > 0, pressed <= Self.holdDelay, !onStage { next(region: region) }
            if pressed > Self.holdDelay, now.story > 0 { from = now; goal = Moment(hour: now.hour, story: 0); passed = 0; length = max(now.story * 0.9, 0.1) }     // let go early: the rest of the tale's light leaves
            pressed = 0; pace = 0
        }
        if passed < length {
            passed = min(passed + dt, length); let u = passed / length, e = smoothstep01(u)
            // The tale's light goes in the first half of a sweep and comes back in the second.
            now = passed == length ? goal : Moment(hour: lerp(from.hour, goal.hour, e), story: lerp(from.story, goal.story, smoothstep01(goal.story > from.story ? u * 2 - 1 : u * 2)))
            if passed == length { now.hour = Self.wrapped(now.hour) }
        }
        busy = isSweeping || isRunning || (stage > 0 && stage < 1 && choice != nil) ? 0.7 : max(busy - dt, 0)
    }

    /// The light at a place where the tale would have `told`. `earned`: the last lantern burns, and its dawn is the morning here from now on.
    func light(_ told: EnvironmentLook, region: Int, earned: Bool = false) -> EnvironmentLook {
        if now.story >= 1, !isSweeping { return told }
        func at(_ m: Moment) -> EnvironmentLook { m.story >= 1 ? told : .turn(DayLight.look(told, region: region, hour: m.hour, earned: earned), told, m.story) }
        let own: EnvironmentLook = calm && isSweeping ? .turn(at(from), at(goal), smoothstep01(passed / length)) : at(now)
        return stage <= 0 ? own : .turn(own, told, smoothstep01(stage))
    }
}

extension EnvironmentLook {
    /// From `a` to `b` with the light carried round the sky, never through the ground. A long way round happens while a cloud seems to pass, so that no shadow is seen to race.
    static func turn(_ a: Self, _ b: Self, _ t: Float) -> Self {
        if t <= 0 { return a }; if t >= 1 { return b }
        var e = mix(a, b, t); let p = a.sunDirection.unit, q = b.sunDirection.unit, far = acos(clamp(simd_dot(p, q), -1, 1)), veil = sin(t * .pi) * smoothstep01((far - 0.35) / 0.9)
        let from = atan2(p.x, p.z), way = remainder(atan2(q.x, q.z) - from, 2 * .pi), k = lerp(t, smoothstep01((t - 0.2) / 0.6), smoothstep01(far))
        e.sunDirection = DayLight.direction(from + way * k, lerp(asin(clamp(p.y, -1, 1)), asin(clamp(q.y, -1, 1)), k))
        e.ambientSky += e.sunColor * (0.10 * veil); e.sunColor *= 1 - 0.7 * veil
        return e
    }
    /// The fixed lamps as they burn at this hour.
    func lit(_ lights: [PointLight]) -> [PointLight] { lamps == 1 ? lights : lights.map { var l = $0; l.color *= lamps; return l } }
}
