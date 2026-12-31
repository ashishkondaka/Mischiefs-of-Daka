import Foundation
import Observation
import QuartzCore

/// A line of a cutscene. The HUD has a Dialogue of its own: the box that is tapped away.
typealias StagedLine = Dialogue

/// What the HUD shows. The session writes only values that changed, so SwiftUI redraws only what it must.
@Observable final class HUDModel {
    struct Boss: Equatable { var name: String; var health: Int; var maxHealth: Int; var phase: Int }
    struct Banner: Equatable { var id = UUID(); var title: String; var subtitle: String }
    struct Toast: Equatable {
        enum Kind: Equatable { case checkpoint, tool(ToolKind) }
        var id = UUID(); var kind: Kind
    }
    struct Dialogue: Equatable {
        var id = UUID(); var speaker: String; var text: String
        var opened = Date(); var revealed = false
        static let lettersPerSecond = 46.0
        func visibleCount(at now: Date) -> Int { revealed ? text.count : min(text.count, max(0, Int(now.timeIntervalSince(opened) * Self.lettersPerSecond))) }
        func finished(at now: Date = Date()) -> Bool { visibleCount(at: now) >= text.count }
    }

    /// What to do next. `turn` is where it lies, clockwise from straight ahead, in 1/32 turns.
    struct Guidance: Equatable { var title: String; var how: String; var metres: Int?; var turn: Int }

    /// The ride that can be called or left here.
    struct Ride: Equatable { var kind: RideKind; var riding: Bool }

    /// Dash kept down: how far the ring round the button is, and what it leads to.
    struct Hold: Equatable { var offer: DashOffer; var fill: Double }

    /// A staged scene: its line, how far the bars are in, and whether it may be left.
    struct Scene: Equatable { var line: StagedLine?; var letterbox: Double; var canSkip: Bool }

    /// The fight as it goes: blows landed in a row, light gathered for the flare, and what one tap of Attack would do now.
    struct Fight: Equatable { var combo = 0; var kindle: Double = 0; var prompt: PlayerAction.Prompt?; var tricks = 0 }

    var scene: Scene?
    var fight = Fight()
    @ObservationIgnored private var tricks = TrickRow()
    var needs: [BossNeed] = []                  // what the guardian in front of Daka still asks for
    var guide: Guidance?
    var ride: Ride?
    var boost: Double = 1                       // how full the ride's boost is, in 1/32 steps
    var hold: Hold?                             // nil while Dash is up or only tapped
    var names = false                           // write its name under every touch button
    var health = 5
    var maxHealth = 5
    var glimmers = 0
    var tool: ToolKind?
    var toolCount = 0
    var charge: Double = 1                      // in 1/32 steps
    var prompt: String?
    var boss: Boss?
    var fade: Double = 0
    var region = 0
    var banner: Banner?
    var toast: Toast?
    var dialogue: [Dialogue] = []               // first is on screen
    var hurtPulse = 0                           // bumps on every hit
    var stats = ""
    var dial = DayDial()                        // the sun-and-moon button
    var dialShown = TimeOfDay.story             // the last time of day whose name was shown

    func set<T: Equatable>(_ path: ReferenceWritableKeyPath<HUDModel, T>, _ value: T) {
        if self[keyPath: path] != value { self[keyPath: path] = value }
    }

    func reset() {
        banner = nil; toast = nil; dialogue = []; boss = nil; scene = nil; needs = []; prompt = nil; guide = nil; ride = nil; hold = nil; fight = Fight(); boost = 1; fade = 0; charge = 1
    }

    func update(from world: World) {
        set(\.health, max(world.player.health, 0)); set(\.maxHealth, world.progress.maxHealth); set(\.glimmers, world.progress.purse)
        set(\.tool, world.progress.activeTool); set(\.toolCount, world.progress.tools.count)
        set(\.charge, Double((world.tools.charge * 32).rounded()) / 32)
        set(\.prompt, world.phase == .playing ? world.objects.prompt : nil)
        let r = world.phase == .playing && !world.cutscenes.isPlaying ? world.rides.status(world) : nil
        set(\.ride, r.flatMap { $0.usable ? Ride(kind: $0.kind, riding: $0.riding) : nil }); set(\.boost, Double(((r?.boost ?? 1) * 32).rounded()) / 32)
        let dash = world.player.hold, gliding = dash.isFull && !world.player.grounded
        set(\.hold, dash.progress > 0 ? world.rides.offer(world).map { Hold(offer: $0, fill: Double(((gliding && $0 == .glide ? world.tools.air : dash.progress) * 24).rounded()) / 24) } : nil)
        let a = world.player.action
        set(\.fight, Fight(combo: a.combo, kindle: Double((a.kindle * 24).rounded()) / 24, prompt: a.prompt, tricks: tricks.row(done: world.player.mount?.tricks, now: CACurrentMediaTime())))
        set(\.boss, world.enemies.bossStatus.map { Boss(name: $0.name, health: max($0.health, 0), maxHealth: max($0.maxHealth, 1), phase: $0.phase) })
        set(\.fade, Double((world.fade * 48).rounded()) / 48)
        set(\.region, max(world.region, 0)); set(\.dial, DayDial(world))
        set(\.scene, world.cutscene.map { Scene(line: $0.line, letterbox: Double(($0.letterbox * 32).rounded()) / 32, canSkip: $0.canSkip) })
        set(\.needs, boss == nil ? [] : Guardian(rawValue: world.region).map { BossNeed.all(for: $0, world.progress) } ?? [])
    }

    func show(_ g: Guide, world: World, device: InputDevice) {
        let p = world.player.position, camera = world.camera.state
        guard let step = g.step else { return set(\.guide, nil) }
        let to = ((g.trail.count > 1 ? g.trail[1] : step.target) ?? p) - p, ahead = (camera.target - camera.position).flat
        let turn = atan2(to.x * -ahead.z + to.z * ahead.x, to.x * ahead.x + to.z * ahead.z)
        let race = world.rides.trialLine(world)
        set(\.guide, Guidance(title: race?.title ?? step.title, how: race?.detail ?? device.words(step.how), metres: step.target == nil ? nil : Int(g.distance.rounded()), turn: Int((turn / (2 * .pi) * 32).rounded())))
    }

    /// First press finishes the typewriter, the next one closes the box. Returns false when nothing was open.
    @discardableResult func advanceDialogue() -> Bool {
        guard let first = dialogue.first else { return false }
        if first.finished() { dialogue.removeFirst(); if !dialogue.isEmpty { dialogue[0].opened = Date() } } else { dialogue[0].revealed = true }
        return true
    }
}

extension PlayerAction.Prompt {
    var title: String { switch self { case .counter: "Counter"; case .riposte: "Strike back"; case .flare: "Flare" } }
}
