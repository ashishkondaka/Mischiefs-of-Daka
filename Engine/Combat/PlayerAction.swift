import simd

/// What the hero is doing in a fight, for the animator, the HUD and the camera. Only Player writes it.
struct PlayerAction {
    enum Move: Equatable {
        case none
        case chain(Int)             // staff blows 0...3; the last is a wide finisher
        case launcher               // rising blow that lifts a light foe (hold Attack on a later blow)
        case bigSpin                // charged twirl
        case aerial(Int)            // 0, 1
        case slam                   // dive with the staff first; `struck` turns true on impact
        case throughStrike          // dash that cuts through the target
        case counter                // Attack in the last moment of an enemy's warning
        case riposte                // the opening after a perfect dodge
        case flare                  // the Kindle finisher: the lantern bursts into light
    }
    /// What one tap of Attack would do right now, when it is something special.
    enum Prompt { case counter, riposte, flare }

    var move = Move.none
    var phase: Float = 0            // 0...1 through `move`
    var duration: Float = 0         // seconds the whole move takes
    var strikeAt: Float = 0         // phase at which it connects
    var struck = false              // it has connected (or whiffed) already
    var serial = 0                  // goes up with every new move, so two equal blows in a row can be told apart
    var target: Vec3?               // chest of the locked foe
    var combo = 0                   // hits without being hurt or pausing
    var kindle: Float = 0           // 0...1 lantern gauge, spent by `flare`
    var focus: Float = 0            // 0...1 what is left of the slowed moment after a perfect dodge
    var prompt: Prompt?
}

/// One foe (or part of a boss) the hero can lock on to.
struct CombatTarget {
    var id: Int, chest: Vec3, radius: Float
    var dazed = false, airborne = false, warning = false
}
