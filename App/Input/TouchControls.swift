import CoreGraphics
import Observation

/// Finger tracking for the on-screen pad, independent of UIKit. Views feed it touches; the game reads it once per frame.
@Observable final class TouchControls {
    /// Eight-way direction in 45 degree steps (0 = right, counter-clockwise), nil when idle.
    private(set) var direction: Int?
    private(set) var thumb = CGPoint.zero            // -1...1 inside the pad, for the drawn nub
    private(set) var pressed: Set<PadButton> = []

    @ObservationIgnored var layout = ControlLayout(size: CGSize(width: 852, height: 393)) { didSet { if oldValue != layout { cancelAll() } } }
    @ObservationIgnored var pillVisible = false
    @ObservationIgnored var rideVisible = false          // as they are drawn
    @ObservationIgnored var swapVisible = false
    @ObservationIgnored var onTick: () -> Void = {}          // direction changed
    @ObservationIgnored var onPress: (PadButton) -> Void = { _ in }
    @ObservationIgnored private var strength: Float = 0
    @ObservationIgnored private var edges: Set<PadButton> = []
    @ObservationIgnored private var drag = CGPoint.zero
    @ObservationIgnored private var touches: [Int: Role] = [:]

    private enum Role { case dpad, button(PadButton), camera(last: CGPoint), spent }

    func began(_ id: Int, at p: CGPoint) {
        if let b = layout.button(at: p, pillVisible: pillVisible, rideVisible: rideVisible, swapVisible: swapVisible) { touches[id] = .button(b); press(b) }
        else if layout.onDPad(p), !touches.values.contains(where: { if case .dpad = $0 { true } else { false } }) { touches[id] = .dpad; steer(p) }
        else { touches[id] = .camera(last: p) }
    }

    func moved(_ id: Int, to p: CGPoint) {
        switch touches[id] {
        case .dpad: steer(p)
        case .camera(let last):
            drag.x += p.x - last.x; drag.y += p.y - last.y
            touches[id] = .camera(last: p)
        case .button(let old):
            // Rolling the thumb from one action to the next presses it without lifting.
            guard let b = layout.button(at: p, pillVisible: false, rideVisible: false, swapVisible: swapVisible, slop: 2), b != old, old != .interact, old != .ride else { return }
            touches[id] = .button(b); release(old); press(b)
        case .spent, nil: break
        }
    }

    func ended(_ id: Int) {
        switch touches.removeValue(forKey: id) {
        case .dpad: direction = nil; strength = 0; thumb = .zero
        case .button(let b): release(b)
        default: break
        }
    }

    /// Lets go of everything (rotation, folding, pausing). Fingers still down do nothing until lifted.
    func cancelAll() {
        for id in touches.keys { touches[id] = .spent }
        if !pressed.isEmpty { pressed = [] }
        if direction != nil { direction = nil }
        strength = 0; thumb = .zero; edges = []; drag = .zero
    }

    /// A press and release with no finger, for assistive technologies.
    func tap(_ b: PadButton) { edges.insert(b); onPress(b) }

    /// Camera drag in points since the last call.
    func takeDrag() -> CGPoint { defer { drag = .zero }; return drag }
    func takeEdges() -> Set<PadButton> { defer { edges.removeAll(keepingCapacity: true) }; return edges }
    var move: SIMD2<Float> {
        guard let direction else { return .zero }
        let a = Float(direction) * .pi / 4
        return SIMD2(cosf(a), sinf(a)) * strength
    }

    private func press(_ b: PadButton) { pressed.insert(b); edges.insert(b); onPress(b) }
    private func release(_ b: PadButton) {
        let stillHeld = touches.values.contains { if case .button(b) = $0 { true } else { false } }
        if !stillHeld { pressed.remove(b) }
    }

    private func steer(_ p: CGPoint) {
        let v = CGPoint(x: (p.x - layout.dpad.center.x) / layout.dpad.radius, y: (layout.dpad.center.y - p.y) / layout.dpad.radius)
        let d = hypot(v.x, v.y)
        thumb = d > 1 ? CGPoint(x: v.x / d, y: v.y / d) : v
        guard d > (direction == nil ? 0.16 : 0.10) else {
            if direction != nil { direction = nil; strength = 0 }
            return
        }
        let t = Float(min(max((d - 0.38) / 0.34, 0), 1))     // walk near the hub, run from about three quarters out
        strength = 0.42 + 0.58 * t
        let turns = atan2(v.y, v.x) / (.pi / 4)
        // Hysteresis: hold the current octant until the thumb is clearly inside the next one.
        if let current = direction {
            var off = turns - CGFloat(current); off -= (off / 8).rounded() * 8
            if abs(off) < 0.6 { return }
        }
        let next = (Int(turns.rounded()) + 8) % 8
        if next != direction { direction = next; onTick() }
    }
}
