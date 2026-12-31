import SwiftUI

/// Draws the touch controls. Touches are tracked by TouchControls, never by these views.
struct ControlsSkin: View {
    var touch: TouchControls, hud: HUDModel, layout: ControlLayout
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            DPadSkin(direction: touch.direction, thumb: touch.thumb).frame(width: layout.dpad.radius * 2, height: layout.dpad.radius * 2).position(layout.dpad.center)
            ForEach(PadButton.allCases, id: \.self) { b in
                let now = b == .attack ? hud.fight.prompt : nil
                if let d = layout.discs[b], b != .swap || hud.toolCount > 1, b != .ride || hud.ride != nil {
                    DiscSkin(button: b, tool: hud.tool, ride: hud.ride, charge: b == .dash && hud.ride?.riding == true ? hud.boost : hud.charge, pressed: touch.pressed.contains(b), special: now != nil, hold: b == .dash ? hud.hold : nil)
                        .frame(width: d.radius * 2, height: d.radius * 2).position(d.center)
                    if let name = now?.title ?? (hud.names && (b != .tool || hud.tool != nil) ? b.name(hud.ride, room: d.radius * 2.6) : nil) {
                        Text(name).font(Lettering.text(max(10, d.radius * (now == nil ? 0.36 : 0.46)), .heavy)).foregroundStyle(now == nil ? Color.parchment : .amberPale).inked().lineLimit(1).minimumScaleFactor(0.5).frame(width: d.radius * 2.6).position(x: d.center.x, y: d.center.y + d.radius * 0.8)
                    }
                }
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private extension PadButton {
    /// `room` is the width for the word. Where the player has made the buttons small, "Lantern Key" would shrink under nine points, so it is cut short.
    func name(_ ride: HUDModel.Ride?, room: CGFloat) -> String? {
        switch self {
        case .jump: ride?.riding == true ? "Hop" : "Jump"
        case .attack: room < 60 ? "Key" : "Lantern Key"
        case .dash: ride?.riding == true ? "Boost" : "Dash"
        case .tool: "Tool"
        case .ride: ride?.riding == true ? "Hop off" : "Ride"
        case .swap, .recenter, .interact: nil
        }
    }
}

private struct DiscSkin: View {
    var button: PadButton, tool: ToolKind?, ride: HUDModel.Ride?, charge: Double, pressed: Bool, special = false, hold: HUDModel.Hold?
    @Environment(\.accent) private var accent
    @Environment(\.accessibilityReduceMotion) private var calm
    private var lit: Bool { pressed || special }
    private var glyph: Glyph { switch button { case .jump: .jump; case .attack: .staff; case .dash: hold?.offer == .glide ? .bellows : .dash; case .tool: Glyph(tool); case .swap: .swap; case .recenter: .recenter; case .interact, .ride: .next } }
    private var small: Bool { button == .swap || button == .recenter || button == .ride }
    /// The ride whose picture belongs on this button now.
    private var called: RideKind? { if button == .ride { ride?.kind } else if case .ride(let k) = hold?.offer { k } else { nil } }
    private var boosts: Bool { button == .dash && ride?.riding == true }
    var body: some View {
        GeometryReader { geo in
            let d = geo.size.width, ready = !(button == .tool || boosts) || charge >= 1
            ZStack {
                Circle().fill(.black.opacity(0.28)).blur(radius: 5).offset(y: 3)
                Circle().fill(RadialGradient(colors: lit ? [.amberPale, .amber, .ember] : [accent.high, accent.mid, accent.low], center: UnitPoint(x: 0.42, y: 0.3), startRadius: 0, endRadius: d * 0.68)).opacity(lit ? 0.95 : 0.78)
                Circle().inset(by: d * 0.075).stroke(Color.parchment.opacity(pressed ? 0.9 : 0.35), style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [3, 4]))
                Circle().strokeBorder(accent.panel, lineWidth: d * 0.045)
                Circle().inset(by: d * 0.025).stroke(button == .jump ? accent.main : .parchment.opacity(0.8), lineWidth: d * 0.028)
                if (button == .tool && tool != nil) || boosts {
                    Circle().inset(by: d * 0.03).trim(from: 0, to: charge).stroke(ready ? accent.main : accent.pale, style: StrokeStyle(lineWidth: d * 0.075, lineCap: .round)).rotationEffect(.degrees(-90))
                }
                if let hold {                                              // outside the rim, where the thumb does not cover it
                    Circle().inset(by: -d * 0.085).stroke(Color.black.opacity(0.4), lineWidth: d * 0.1)
                    Circle().inset(by: -d * 0.085).trim(from: 0, to: hold.fill).stroke(hold.fill >= 1 ? Color.amberPale : .amber, style: StrokeStyle(lineWidth: d * 0.065, lineCap: .round)).rotationEffect(.degrees(-90))
                }
                if let called { RideIcon(kind: called, color: pressed ? .ink : ride?.riding == true ? .amberPale : .parchment).padding(d * 0.2) }
                else { GlyphIcon(glyph: glyph, color: lit ? .ink : .parchment).padding(d * (small ? 0.22 : 0.235)).opacity(ready ? 1 : 0.5) }
            }
            .scaleEffect(pressed ? 0.93 : (special && !calm) ? 1.1 : 1).animation(calm ? nil : .easeOut(duration: 0.08), value: pressed).animation(calm ? nil : .spring(duration: 0.18, bounce: 0.4), value: special)
        }
    }
}

/// One plain silhouette for each ride: two wheels and a lamp, a board on light, a sail, runners.
private struct RideIcon: View {
    var kind: RideKind, color: Color
    var body: some View {
        Canvas { g, size in
            let s = min(size.width, size.height) / 100, o = CGPoint(x: size.width / 2 - 50 * s, y: size.height / 2 - 50 * s)
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: o.x + x * s, y: o.y + y * s) }
            func ring(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: o.x + (x - r) * s, y: o.y + (y - r) * s, width: 2 * r * s, height: 2 * r * s)) }
            func line(_ w: CGFloat, _ make: (inout Path) -> Void) { var p = Path(); make(&p); g.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: w * s, lineCap: .round, lineJoin: .round)) }
            func fill(_ make: (inout Path) -> Void) { var p = Path(); make(&p); g.fill(p, with: .color(color)) }
            switch kind {
            case .bike:
                for x in [21, 79] as [CGFloat] { g.stroke(ring(x, 66, 18), with: .color(color), lineWidth: 8 * s) }
                line(8) { $0.move(to: pt(21, 66)); $0.addLine(to: pt(38, 38)); $0.addLine(to: pt(70, 38)); $0.addLine(to: pt(50, 66)); $0.addLine(to: pt(38, 38)); $0.move(to: pt(79, 66)); $0.addLine(to: pt(68, 24)); $0.addLine(to: pt(80, 20)); $0.move(to: pt(30, 28)); $0.addLine(to: pt(46, 28)) }
            case .hoverboard:
                line(13) { $0.move(to: pt(8, 36)); $0.addQuadCurve(to: pt(24, 48), control: pt(12, 47)); $0.addLine(to: pt(76, 48)); $0.addQuadCurve(to: pt(92, 36), control: pt(88, 47)) }
                line(7) { $0.move(to: pt(24, 68)); $0.addLine(to: pt(76, 68)); $0.move(to: pt(38, 84)); $0.addLine(to: pt(62, 84)) }
            case .skiff:
                line(8) { $0.move(to: pt(46, 10)); $0.addLine(to: pt(46, 72)) }
                fill { $0.move(to: pt(54, 12)); $0.addQuadCurve(to: pt(88, 60), control: pt(84, 34)); $0.addLine(to: pt(54, 60)); $0.closeSubpath(); $0.move(to: pt(38, 26)); $0.addLine(to: pt(38, 60)); $0.addLine(to: pt(16, 60)); $0.closeSubpath() }
                fill { $0.move(to: pt(8, 72)); $0.addLine(to: pt(94, 72)); $0.addQuadCurve(to: pt(68, 90), control: pt(86, 88)); $0.addLine(to: pt(26, 90)); $0.closeSubpath() }
            case .sled:
                line(8) { $0.move(to: pt(8, 80)); $0.addLine(to: pt(74, 80)); $0.addQuadCurve(to: pt(90, 44), control: pt(100, 78)); $0.move(to: pt(28, 78)); $0.addLine(to: pt(32, 52)); $0.move(to: pt(62, 78)); $0.addLine(to: pt(66, 52)) }
                line(13) { $0.move(to: pt(16, 48)); $0.addLine(to: pt(80, 48)) }
            }
        }
    }
}

/// Rounded cross, pivoting under the thumb.
nonisolated private struct Cross: Shape {
    var inset: CGFloat = 0
    func path(in r: CGRect) -> Path {
        let c = CGPoint(x: r.midX, y: r.midY), R = r.width / 2 - inset, a = r.width * 0.175 - inset * 0.8, k = r.width * 0.075
        var p = Path()
        for i in 0..<4 {
            let t = CGAffineTransform(translationX: c.x, y: c.y).rotated(by: CGFloat(i) * .pi / 2)
            func q(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y).applying(t) }
            if i == 0 { p.move(to: q(-a, -a - k)) }
            p.addLine(to: q(-a, -R + k)); p.addQuadCurve(to: q(-a + k, -R), control: q(-a, -R)); p.addLine(to: q(a - k, -R)); p.addQuadCurve(to: q(a, -R + k), control: q(a, -R))
            p.addLine(to: q(a, -a - k)); p.addQuadCurve(to: q(a + k, -a), control: q(a, -a))
        }
        p.closeSubpath(); return p
    }
}

private struct DPadSkin: View {
    var direction: Int?, thumb: CGPoint
    @Environment(\.accent) private var accent
    var body: some View {
        GeometryReader { geo in
            let d = geo.size.width, lean = direction == nil ? .zero : thumb
            ZStack {
                Circle().fill(RadialGradient(colors: [.tealNight.opacity(0.05), .tealNight.opacity(0.42)], center: .center, startRadius: d * 0.2, endRadius: d * 0.5))
                Circle().strokeBorder(Color.parchment.opacity(0.28), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [2, 6]))
                ZStack {
                    Cross(inset: d * 0.03).fill(.black.opacity(0.35)).blur(radius: 5).offset(y: 4)
                    Cross(inset: d * 0.03).fill(RadialGradient(colors: [accent.high, accent.mid, accent.low], center: UnitPoint(x: 0.42, y: 0.34), startRadius: 0, endRadius: d * 0.6)).opacity(0.86)
                    Canvas { g, size in Self.arms(&g, size.width, direction, accent) }.mask(Cross(inset: d * 0.03))
                    Cross(inset: d * 0.03).stroke(accent.panel, lineWidth: d * 0.022)
                    Cross(inset: d * 0.045).stroke(Color.parchment.opacity(0.75), lineWidth: d * 0.011)
                    Circle().fill(RadialGradient(colors: [direction == nil ? accent.low : accent.pale, direction == nil ? accent.panel : accent.main], center: .center, startRadius: 0, endRadius: d * 0.1))
                        .overlay(Circle().stroke(Color.parchment.opacity(0.8), lineWidth: 1.2)).frame(width: d * 0.17, height: d * 0.17).offset(x: lean.x * d * 0.12, y: -lean.y * d * 0.12)
                }
                .rotation3DEffect(.degrees(9 * hypot(lean.x, lean.y)), axis: (x: lean.y, y: lean.x, z: 0), perspective: 0.4)
            }
        }
    }
    /// Lit arms and carved arrowheads. Diagonals light both neighbours.
    private static func arms(_ g: inout GraphicsContext, _ d: CGFloat, _ direction: Int?, _ accent: Accent) {
        let c = CGPoint(x: d / 2, y: d / 2)
        for arm in 0..<4 {                                     // right, up, left, down
            let octant = arm * 2, off = direction.map { abs(($0 - octant + 12) % 8 - 4) } ?? 9, lit = off <= 1, a = -CGFloat(arm) * .pi / 2
            g.drawLayer { l in
                l.translateBy(x: c.x, y: c.y); l.rotate(by: .radians(a))
                if lit { l.fill(Path(CGRect(x: d * 0.12, y: -d * 0.2, width: d * 0.4, height: d * 0.4)), with: .linearGradient(Gradient(colors: [accent.main.opacity(0), accent.main, accent.pale]), startPoint: CGPoint(x: d * 0.12, y: 0), endPoint: CGPoint(x: d * 0.48, y: 0))) }
                var leaf = Path(); leaf.move(to: CGPoint(x: d * 0.43, y: 0)); leaf.addQuadCurve(to: CGPoint(x: d * 0.29, y: d * 0.085), control: CGPoint(x: d * 0.35, y: d * 0.08)); leaf.addQuadCurve(to: CGPoint(x: d * 0.29, y: -d * 0.085), control: CGPoint(x: d * 0.325, y: 0)); leaf.addQuadCurve(to: CGPoint(x: d * 0.43, y: 0), control: CGPoint(x: d * 0.35, y: -d * 0.08))
                l.fill(leaf, with: .color(lit ? .ink : .parchment.opacity(0.9)))
            }
        }
    }
}
