import SwiftUI

/// What the sun-and-moon button shows. Hours come in quarters, so a sweep redraws it only when the dial has visibly turned.
struct DayDial: Equatable {
    var time = TimeOfDay.story, quarters: Int?, running = false, open = true
    init() {}
    init(_ world: World) {
        let d = world.daytime
        time = d.time; quarters = d.choice == nil ? nil : Int(d.hour * 4); running = d.isRunning; open = !world.cutscenes.isPlaying && world.phase == .playing
    }
}

extension GameSession {
    /// Puts a new world under the hour that was chosen.
    func underChosenHour(_ w: World) -> World { w.restore(hour: settings.hour); return w }
    /// Once per frame: the world tells the settings what was chosen with the button. A running clock is written down when it stops.
    func rememberHour(of world: World) {
        world.daytime.calm = world.camera.reduceMotion
        if !world.daytime.isRunning, settings.hour != world.daytime.choice { settings.hour = world.daytime.choice }
    }
    /// The settings screen chose another time.
    func followHour(from old: Float?) {
        guard settings.hour != old, let world, settings.hour != world.daytime.choice else { return }
        world.daytime.choose(settings.hour.map(TimeOfDay.named) ?? .story, region: max(world.region, 0))
    }
}

extension SettingsRow {
    static var timeOfDay: SettingsRow {
        SettingsRow(title: "Time of day", control: .choice(["Story", "Morning", "Day", "Dusk", "Night"], read: { ($0.hour.map(TimeOfDay.named) ?? .story).rawValue }, write: { $0.hour = TimeOfDay(rawValue: $1)?.hour }))
    }
}

/// A tap goes on to the next time of day, holding lets the hours run. The name of the new time shows for a moment underneath.
struct DayButton: View {
    var session: GameSession, layout: ControlLayout
    @Environment(\.ui) private var ui
    @Environment(\.still) private var still
    @Environment(\.accessibilityReduceMotion) private var calm
    @GestureState private var held = false
    @State private var named = false
    private var dial: DayDial { session.hud.dial }

    var body: some View {
        if dial.open {
            let chip = session.device != .touch && session.hud.tool != nil, d = layout.dayButton(besideTool: chip)
            ZStack {
                Circle().fill(Color.tealDeep.opacity(held ? 0.95 : 0.75)); Circle().strokeBorder(held || dial.running ? Color.amber : .parchment.opacity(0.8), lineWidth: 1.5)
                SkyDial(quarters: dial.quarters).padding(6)
            }
            .frame(width: d.radius * 2, height: d.radius * 2).scaleEffect((held && !calm) ? 0.94 : 1).contentShape(Circle().inset(by: -4))
            .gesture(DragGesture(minimumDistance: 0).updating($held) { _, on, _ in on = true })
            .onChange(of: held) { session.input.holdTime(held) }.onDisappear { session.input.holdTime(false) }
            .accessibilityElement(children: .ignore).accessibilityLabel("Time of day").accessibilityValue(dial.time.title).accessibilityHint("Goes on to \(dial.time.next.title). Hold to let the hours run.").accessibilityAddTraits(.isButton)
            .accessibilityAction { session.input.tapTime() }
            .overlay(alignment: .top) {
                if named || dial.running || (still && dial.quarters != nil) {
                    Text(dial.time.title).font(Lettering.text(13.5 * ui, .heavy)).foregroundStyle(Color.amberPale).fixedSize().padding(.horizontal, 9).padding(.vertical, 1.5)
                        .background(Color.tealNight.opacity(0.78), in: HandCut(radius: 9, wobble: 0.7)).offset(x: chip ? (layout.mirrored ? 14 : -14) * ui : 0, y: d.radius * 2 + 2).allowsHitTesting(false).accessibilityHidden(true).transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.2), value: named).animation(.easeOut(duration: 0.2), value: dial.running)
            .task(id: dial.time) {
                if session.hud.dialShown == dial.time { return }
                session.hud.dialShown = dial.time; named = true
                try? await Task.sleep(for: .seconds(2.2)); if !Task.isCancelled { named = false }
            }
            .position(d.center)
        }
    }
}

/// Sun and moon on a wheel behind the horizon: whichever is up is what shines. In the tale's own light both wait at the edge.
private struct SkyDial: View {
    var quarters: Int?
    /// Half a turn for the day, a little longer than the night, so that morning and dusk still show the sun.
    private static func turn(_ q: Int) -> CGFloat {
        let h = (CGFloat(q) / 4 - 5 + 24).truncatingRemainder(dividingBy: 24), day: CGFloat = 16
        return (h < day ? 0.5 + h / day : 1.5 + (h - day) / (24 - day)) * .pi
    }
    var body: some View {
        Canvas { g, size in
            let s = min(size.width, size.height), c = CGPoint(x: size.width / 2, y: size.height / 2), ground = c.y + s * 0.22
            let turn = quarters.map(Self.turn) ?? 1.5 * .pi, reach = quarters == nil ? s * 0.27 : s * 0.38, hub = CGPoint(x: c.x, y: quarters == nil ? c.y - s * 0.03 : ground)
            func place(_ a: CGFloat) -> CGPoint { CGPoint(x: hub.x - sin(a) * reach * 0.8, y: hub.y + cos(a) * reach) }
            g.drawLayer { l in
                l.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: ground - s * 0.04)))
                let sun = place(turn), moon = place(turn + .pi), r = s * 0.15
                for i in 0..<8 {
                    let a = CGFloat(i) * .pi / 4; var ray = Path(); ray.move(to: CGPoint(x: sun.x + cos(a) * r * 1.4, y: sun.y + sin(a) * r * 1.4)); ray.addLine(to: CGPoint(x: sun.x + cos(a) * r * 1.85, y: sun.y + sin(a) * r * 1.85))
                    l.stroke(ray, with: .color(.amber), style: StrokeStyle(lineWidth: s * 0.05, lineCap: .round))
                }
                l.fill(Path(ellipseIn: CGRect(x: sun.x - r, y: sun.y - r, width: 2 * r, height: 2 * r)), with: .color(.amber))
                let m = r * 1.25; var crescent = Path(); crescent.addArc(center: moon, radius: m, startAngle: .degrees(-60), endAngle: .degrees(150), clockwise: false)
                crescent.addQuadCurve(to: CGPoint(x: moon.x + m * 0.5, y: moon.y - m * 0.866), control: CGPoint(x: moon.x + m * 0.25, y: moon.y + m * 0.25)); l.fill(crescent, with: .color(.parchment))
            }
            var line = Path(); line.move(to: CGPoint(x: c.x - s * 0.42, y: ground)); line.addLine(to: CGPoint(x: c.x + s * 0.42, y: ground))
            g.stroke(line, with: .color(.parchment), style: StrokeStyle(lineWidth: s * 0.06, lineCap: .round))
        }
    }
}
