import simd

extension InputState {
    /// Adds the presses that Daka answers with his body. Everything else stays as it is.
    mutating func gather(_ o: InputState) {
        jumpPressed = jumpPressed || o.jumpPressed; attackPressed = attackPressed || o.attackPressed; dashPressed = dashPressed || o.dashPressed
    }
}

/// Dash kept down. A tap is a dash and nothing else; kept down, it flows on into the ride of this world, into a glide in the air, or into a sprint.
struct DashHold {
    /// From the press until the hold counts.
    static let time: Float = 0.35
    /// Seconds since the press that began it, nil when nothing is held. Only a fresh press begins one: a button still down after a scene or a hurt does nothing.
    private(set) var clock: Float?
    /// One press gets him on a ride once, and not at all when a foe was about.
    var spent = false

    var isFull: Bool { clock.map { $0 >= Self.time - 1e-4 } ?? false }
    /// 0...1 of the way there. The first moment does not show, so that a tap does not flicker.
    var progress: Float { clock.map { clamp(($0 - 0.1) / (Self.time - 0.1), 0, 1) } ?? 0 }

    mutating func run(held: Bool, pressed: Bool, _ dt: Float) {
        guard held else { return end() }
        if pressed { clock = 0; spent = false } else if let c = clock { clock = c + dt }
    }
    mutating func end() { clock = nil; spent = false }
}
/// What keeping Dash down leads to here.
enum DashOffer: Equatable { case ride(RideKind), glide, sprint }

extension PlayerAction.Move {
    /// The sound of this move when it connects with a foe, if it has one of its own.
    var flourish: SoundCue? {
        switch self {
        case .counter, .riposte: .counter
        case .chain(3), .bigSpin, .slam, .flare: .finisher
        default: nil
        }
    }
}

extension World {
    /// A foe is after him, or a guardian or the Snuffer has his eye on him.
    var isHunted: Bool { enemies.isHunting(near: player.position) }
    /// Too close to a fight for a ride to come by itself.
    var isBeset: Bool { isHunted || enemies.isClose(to: player.position) }
    /// Plays a flourish in place of the plain thuds of the same blow, which would only muddy it: events from `first` on.
    func flourish(_ cue: SoundCue, at p: Vec3, since first: Int) {
        let kept = events[first...].filter { if case .sound(.hitEnemy, _) = $0 { return false }; if case .sound(.stomp, _) = $0 { return false }; if case .sound(.explosion, _) = $0 { return false }; return true }
        events.replaceSubrange(first..., with: [.sound(cue, at: p)] + kept)
    }
}
