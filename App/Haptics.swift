import Foundation
#if os(iOS)
import UIKit
#endif

/// Taps and thumps for touch play. Does nothing on the Mac.
final class Haptics {
    typealias Feel = HapticPlan.Feel
    var enabled = true
    private var travelled: Float = 0
    /// Told once a frame. When a fight begins the generators are woken, so that its first thump is not late.
    var inFight = false { didSet { if plan.fight(inFight, at: now) { warm() } } }
    private var plan = HapticPlan()
    private var now: Double { ProcessInfo.processInfo.systemUptime }
    #if os(iOS)
    private let selection = UISelectionFeedbackGenerator(), light = UIImpactFeedbackGenerator(style: .light), soft = UIImpactFeedbackGenerator(style: .soft)
    private let medium = UIImpactFeedbackGenerator(style: .medium), heavy = UIImpactFeedbackGenerator(style: .heavy), rigid = UIImpactFeedbackGenerator(style: .rigid), notice = UINotificationFeedbackGenerator()
    #endif

    func play(_ feel: Feel) {
        #if os(iOS)
        guard enabled, plan.lets(feel, at: now) else { return }
        defer { if plan.used(at: now) { warm() } }
        switch feel {
        case .tick: selection.selectionChanged()
        case .tap: light.impactOccurred(intensity: 0.7)
        case .soft: soft.impactOccurred(intensity: 0.6)
        case .thump: medium.impactOccurred()
        case .heavy: heavy.impactOccurred()
        case .success: notice.notificationOccurred(.success)
        case .warning: notice.notificationOccurred(.error)
        }
        #endif
    }

    /// The ground under a ride, felt now and then: joints of a rail or a deck, stones, ruts. Snow, ice, water and air are smooth, and so is a board that never touches the road.
    func feel(_ ride: RideSound?, dt: Float) {
        guard let ride, ride.grounded, ride.speed > 3 else { travelled = 0; return }
        let step: (length: Float, strength: Double)? = switch ride.surface {
        case .rail: (1.7, 0.45)
        case .boards, .metal: ride.kind == .hoverboard ? nil : (1.5, 0.34)
        case .stone: ride.kind == .hoverboard ? nil : (2.3, 0.3)
        case .earth, .grass: ride.kind == .hoverboard ? nil : (3.1, 0.22)
        case .water, .ice, .snow, .air: nil
        }
        travelled += ride.speed * dt
        guard let step, travelled > max(step.length, ride.speed * 0.09) else { return }     // never more than eleven a second
        travelled = 0
        #if os(iOS)
        if enabled { light.impactOccurred(intensity: step.strength) }
        #endif
    }
    private func warm() {
        #if os(iOS)
        guard enabled else { return }
        medium.prepare(); heavy.prepare(); rigid.prepare(); soft.prepare(); notice.prepare()
        #endif
    }
    /// The few blows with a feel of their own: two beats that run together.
    private func play(_ beats: [HapticPlan.Beat]) {
        #if os(iOS)
        guard enabled else { return }
        plan.flourish(at: now)
        for b in beats {
            let tool = switch b.tool { case .soft: soft; case .rigid: rigid; case .heavy: heavy }
            if b.after == 0 { tool.impactOccurred(intensity: b.strength); continue }
            Task { try? await Task.sleep(for: .seconds(b.after)); if enabled { tool.impactOccurred(intensity: b.strength) } }
        }
        #endif
    }

    func play(for cue: SoundCue) {
        if let beats = HapticPlan.beats(for: cue) { return play(beats) }
        if cue == .swing, plan.stale(at: now) { warm() }
        switch cue {
        case .glimmer, .dash, .spring, .toolSwitch, .rideHop, .rideBell, .rideRail, .rideCall: play(.tap)
        case .rideLand, .rideBoost, .rideTrick: play(.soft)
        case .rideBump: play(.thump)
        case .land, .ember, .seedThrow, .petal: play(.soft)
        case .hitEnemy, .stomp, .enemyDefeated, .breakRock, .bossHurt: play(.thump)
        case .explosion, .bossSlam, .bossRoar: play(.heavy)
        case .checkpoint, .lantern, .toolGet, .bigGlimmer, .victory: play(.success)
        case .hurt, .defeated: play(.warning)
        default: break
        }
    }
}
