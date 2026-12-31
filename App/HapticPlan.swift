import Foundation

/// When to wake the haptic generators, which feels yield to a stronger one, and the beats of the three blows with a feel of their own.
struct HapticPlan {
    enum Feel { case tick, tap, soft, thump, heavy, success, warning }
    struct Beat: Equatable { enum Tool { case soft, rigid, heavy }; var tool: Tool, strength: Double, after: Double }

    static func beats(for cue: SoundCue) -> [Beat]? {
        switch cue {
        case .counter: [Beat(tool: .rigid, strength: 1, after: 0), Beat(tool: .rigid, strength: 0.55, after: 0.06)]           // a crisp double click
        case .perfectDodge: [Beat(tool: .soft, strength: 0.5, after: 0), Beat(tool: .soft, strength: 1, after: 0.09)]          // a breath that swells
        case .finisher: [Beat(tool: .heavy, strength: 1, after: 0), Beat(tool: .soft, strength: 0.8, after: 0.11)]             // a full blow and its echo
        default: nil
        }
    }

    private(set) var fighting = false
    private var warmedAt = -Double.infinity, quietUntil = -Double.infinity
    /// A woken generator goes back to sleep by itself after a second or two.
    private static let awake = 1.0

    /// True when the generators should be woken: a fight has just begun.
    mutating func fight(_ on: Bool, at now: Double) -> Bool {
        defer { fighting = on }
        return on && !fighting && wake(now)
    }
    /// After a feel was played: true while the fight goes on, so that the next one is ready.
    mutating func used(at now: Double) -> Bool { fighting && wake(now) }
    /// Before a blow lands: true if the generators have dozed off since.
    mutating func stale(at now: Double) -> Bool { fighting && now - warmedAt > Self.awake && wake(now) }
    private mutating func wake(_ now: Double) -> Bool { warmedAt = now; return true }

    /// The plain thumps of the same blow keep out of a flourish's way.
    mutating func flourish(at now: Double) { quietUntil = now + 0.12 }
    func lets(_ feel: Feel, at now: Double) -> Bool { now >= quietUntil || feel == .success || feel == .warning }
}
