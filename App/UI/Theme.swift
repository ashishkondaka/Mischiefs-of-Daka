import SwiftUI

nonisolated extension Color {
    init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
    static let parchment = Color(hex: 0xF6E9CB), parchmentShade = Color(hex: 0xE4CB98), ink = Color(hex: 0x3A281B), inkSoft = Color(hex: 0x77593C)
    static let teal = Color(hex: 0x1B6468), tealDeep = Color(hex: 0x0E3A41), tealNight = Color(hex: 0x08222B)
    static let amber = Color(hex: 0xF5AC3D), amberPale = Color(hex: 0xFFE3A1), ember = Color(hex: 0xE2622B), rose = Color(hex: 0xD9475B)
}

enum Lettering {
    static func display(_ size: CGFloat) -> Font { .custom("HoeflerText-Black", fixedSize: size) }
    static func text(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font { .system(size: size, weight: weight, design: .serif) }
}

private struct UIScaleKey: EnvironmentKey { nonisolated static let defaultValue: CGFloat = 1 }
private struct AccentKey: EnvironmentKey { nonisolated static let defaultValue = Accent.lamplight }
private struct StillKey: EnvironmentKey { nonisolated static let defaultValue = false }
extension EnvironmentValues {
    var ui: CGFloat { get { self[UIScaleKey.self] } set { self[UIScaleKey.self] = newValue } }
    var accent: Accent { get { self[AccentKey.self] } set { self[AccentKey.self] = newValue } }
    /// True while rendering to an image: no scrolling containers, hosted views or running clocks.
    var still: Bool { get { self[StillKey.self] } set { self[StillKey.self] = newValue } }
}

/// The colours of the HUD: teal and lamplight, or plum and tube light in the city that never sleeps.
nonisolated struct Accent: Equatable {
    var main, pale, high, mid, low, panel: Color
    static let lamplight = Accent(main: .amber, pale: .amberPale, high: Color(hex: 0x2A7F80), mid: .teal, low: .tealDeep, panel: .tealNight)
    static let city = Accent(main: Color(hex: 0x6FE3D2), pale: Color(hex: 0xD6FFF3), high: Color(hex: 0x6A4F93), mid: Color(hex: 0x41305F), low: Color(hex: 0x241A3A), panel: Color(hex: 0x171028))
    static func of(_ region: Int) -> Accent { region == 1 ? city : lamplight }
}

/// A rounded rectangle cut by hand: edges wander slightly, the same way every time for a given seed.
nonisolated struct HandCut: InsettableShape {
    var radius: CGFloat = 16, wobble: CGFloat = 1.6, seed: Double = 1, inset: CGFloat = 0
    func inset(by amount: CGFloat) -> HandCut { var s = self; s.inset += amount; return s }
    func path(in full: CGRect) -> Path {
        let r = full.insetBy(dx: inset, dy: inset)
        guard r.width > 2, r.height > 2 else { return Path() }
        let c = max(min(radius - inset * 0.6, min(r.width, r.height) / 2), 1), arc = c * .pi / 2
        let sides: [(CGPoint, CGVector, CGFloat)] = [
            (CGPoint(x: r.minX + c, y: r.minY), CGVector(dx: 1, dy: 0), r.width - 2 * c), (CGPoint(x: r.maxX, y: r.minY + c), CGVector(dx: 0, dy: 1), r.height - 2 * c),
            (CGPoint(x: r.maxX - c, y: r.maxY), CGVector(dx: -1, dy: 0), r.width - 2 * c), (CGPoint(x: r.minX, y: r.maxY - c), CGVector(dx: 0, dy: -1), r.height - 2 * c)]
        var points: [CGPoint] = [], travelled = 0.0
        func add(_ p: CGPoint, _ normal: CGVector) {
            let n = sin(travelled * 0.061 + seed * 2.1) * 0.6 + sin(travelled * 0.137 + seed * 5.3) * 0.4
            points.append(CGPoint(x: p.x + normal.dx * n * wobble, y: p.y + normal.dy * n * wobble))
        }
        for (start, d, length) in sides {
            let normal = CGVector(dx: d.dy, dy: -d.dx), steps = max(Int(length / 14), 1)
            for i in 0..<steps { let t = length * CGFloat(i) / CGFloat(steps); add(CGPoint(x: start.x + d.dx * t, y: start.y + d.dy * t), normal); travelled += length / CGFloat(steps) }
            let end = CGPoint(x: start.x + d.dx * length, y: start.y + d.dy * length), hub = CGPoint(x: end.x - normal.dx * c, y: end.y - normal.dy * c)
            for i in 0..<5 {
                let a = CGFloat(i) / 5 * .pi / 2, n = CGVector(dx: normal.dx * cos(a) + d.dx * sin(a), dy: normal.dy * cos(a) + d.dy * sin(a))
                add(CGPoint(x: hub.x + n.dx * c, y: hub.y + n.dy * c), n); travelled += arc / 5
            }
        }
        return Path.smooth(points)
    }
}

extension Path {
    /// Closed curve through the midpoints of a point ring.
    nonisolated static func smooth(_ p: [CGPoint]) -> Path {
        guard p.count > 2 else { return Path() }
        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
        var path = Path(); path.move(to: mid(p[p.count - 1], p[0]))
        for i in p.indices { path.addQuadCurve(to: mid(p[i], p[(i + 1) % p.count]), control: p[i]) }
        path.closeSubpath(); return path
    }
}

/// Warm paper with a stitched border and a curling vine in two corners.
struct ParchmentPanel: View {
    var radius: CGFloat = 20, seed: Double = 1, vines = true
    var body: some View {
        let shape = HandCut(radius: radius, seed: seed)
        ZStack {
            shape.fill(Color.black.opacity(0.35)).blur(radius: 9).offset(y: 6)
            shape.fill(LinearGradient(colors: [.parchment, Color(hex: 0xF0DDB4), .parchmentShade], startPoint: .topLeading, endPoint: .bottomTrailing))
            Canvas { g, size in
                var rng = SeededRandom(UInt64(seed * 77))
                for _ in 0..<Int(min(size.width * size.height / 900, 260)) {
                    let x = CGFloat(rng.unit()) * size.width, y = CGFloat(rng.unit()) * size.height, l = CGFloat(rng.range(2, 9)), a = CGFloat(rng.range(-0.5, 0.5))
                    var p = Path(); p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x + l, y: y + l * a))
                    g.stroke(p, with: .color(.inkSoft.opacity(0.13)), lineWidth: 0.7)
                }
                if vines {
                    vine(&g, at: CGPoint(x: 13, y: 13), flip: CGSize(width: 1, height: 1))
                    vine(&g, at: CGPoint(x: size.width - 13, y: 13), flip: CGSize(width: -1, height: 1))
                }
            }.clipShape(shape)
            shape.strokeBorder(Color.ink.opacity(0.75), lineWidth: 1.8)
            shape.inset(by: 6).stroke(Color.teal.opacity(0.45), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [6, 5]))
        }
        .accessibilityHidden(true)
    }
    private func vine(_ g: inout GraphicsContext, at o: CGPoint, flip: CGSize) {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: o.x + x * flip.width, y: o.y + y * flip.height) }
        var stem = Path(); stem.move(to: p(0, 40)); stem.addCurve(to: p(40, 0), control1: p(1, 14), control2: p(14, 1))
        stem.move(to: p(7, 18)); stem.addCurve(to: p(18, 15), control1: p(10, 26), control2: p(21, 25)); stem.addCurve(to: p(13, 17), control1: p(16, 9), control2: p(10, 12))
        g.stroke(stem, with: .color(.teal.opacity(0.75)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        for (x, y, dx, dy) in [(4.0, 26.0, 8.0, 9.0), (26, 4, 9, 8), (13, 10, 11, 2)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
            var leaf = Path(); leaf.move(to: p(x, y)); leaf.addQuadCurve(to: p(x + dx, y + dy), control: p(x + dx, y)); leaf.addQuadCurve(to: p(x, y), control: p(x, y + dy))
            g.fill(leaf, with: .color(.teal.opacity(0.8)))
        }
    }
}

/// Swallow-tailed cloth ribbon used for menu entries.
nonisolated struct Ribbon: InsettableShape {
    var inset: CGFloat = 0
    func inset(by amount: CGFloat) -> Ribbon { Ribbon(inset: inset + amount) }
    func path(in full: CGRect) -> Path {
        let r = full.insetBy(dx: inset, dy: inset), n = r.height * 0.26, b = r.height * 0.05
        var p = Path(); p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.minY + b * 2))
        p.addLine(to: CGPoint(x: r.maxX - n, y: r.midY + b)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY), control: CGPoint(x: r.midX, y: r.maxY + b * 2))
        p.addLine(to: CGPoint(x: r.minX + n, y: r.midY + b)); p.closeSubpath(); return p
    }
}

struct RibbonButton: ButtonStyle {
    var primary = false, focused = false
    @Environment(\.ui) private var ui
    @Environment(\.accessibilityReduceMotion) private var calm
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Lettering.text(18 * ui, .bold)).foregroundStyle(primary ? Color.ink : .parchment).lineLimit(1).minimumScaleFactor(0.55)
            .padding(.horizontal, 16 * ui).frame(maxWidth: .infinity).frame(height: max(46 * ui, 44))
            .background {
                ZStack {
                    Ribbon().fill(.black.opacity(0.4)).blur(radius: 4).offset(y: 4)
                    Ribbon().fill(LinearGradient(colors: primary ? [.amberPale, .amber, Color(hex: 0xD98324)] : [Color(hex: 0x2B7C7E), .teal, .tealDeep], startPoint: .top, endPoint: .bottom))
                    Ribbon(inset: 5).stroke((primary ? Color.ember : .amber).opacity(0.65), style: StrokeStyle(lineWidth: 1.1, dash: [5, 4]))
                    Ribbon().stroke(focused ? Color.amberPale : Color.tealNight.opacity(0.8), lineWidth: focused ? 3 : 1.5)
                }
            }
            .overlay { if focused { HStack { PetalFlame(lit: true).frame(width: 20 * ui, height: 26 * ui); Spacer(); PetalFlame(lit: true).frame(width: 20 * ui, height: 26 * ui) }.padding(.horizontal, -12 * ui) } }
            .scaleEffect((configuration.isPressed && !calm) ? 0.96 : 1).brightness(configuration.isPressed ? 0.06 : 0)
            .animation(calm ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

extension View {
    /// Legible lettering straight over the world.
    func inked(_ color: Color = .tealNight, _ r: CGFloat = 1) -> some View {
        shadow(color: color, radius: r * 0.5).shadow(color: color.opacity(0.95), radius: r, y: 1).shadow(color: color.opacity(0.55), radius: r * 4, y: 1)
    }
}
