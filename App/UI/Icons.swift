import SwiftUI

/// Hand-built glyphs on a 100 x 100 board.
enum Glyph { case jump, staff, dash, ember, bellows, seed, swap, recenter, pause, close, check, emptyTool, next, clock
    init(_ tool: ToolKind?) { self = switch tool { case .emberToss: .ember; case .gustBellows: .bellows; case .burstSeed: .seed; case nil: .emptyTool } }
}

struct GlyphIcon: View {
    var glyph: Glyph, color = Color.parchment
    var body: some View {
        Canvas { g, size in
            let s = min(size.width, size.height) / 100
            g.translateBy(x: (size.width - 100 * s) / 2, y: (size.height - 100 * s) / 2); g.scaleBy(x: s, y: s)
            Self.draw(glyph, &g, color)
        }.accessibilityHidden(true)
    }

    private static func line(_ g: inout GraphicsContext, _ c: Color, _ w: CGFloat = 8, _ build: (inout Path) -> Void) {
        var p = Path(); build(&p); g.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }
    private static func fill(_ g: inout GraphicsContext, _ c: Color, _ build: (inout Path) -> Void) { var p = Path(); build(&p); g.fill(p, with: .color(c)) }
    private static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    private static func flame(_ p: inout Path, _ c: CGPoint, _ s: CGFloat) {
        p.move(to: pt(c.x + 2 * s, c.y - 26 * s))
        p.addCurve(to: pt(c.x + 18 * s, c.y + 6 * s), control1: pt(c.x + 3 * s, c.y - 12 * s), control2: pt(c.x + 18 * s, c.y - 8 * s))
        p.addCurve(to: pt(c.x, c.y + 24 * s), control1: pt(c.x + 18 * s, c.y + 17 * s), control2: pt(c.x + 10 * s, c.y + 24 * s))
        p.addCurve(to: pt(c.x - 18 * s, c.y + 5 * s), control1: pt(c.x - 11 * s, c.y + 24 * s), control2: pt(c.x - 18 * s, c.y + 16 * s))
        p.addCurve(to: pt(c.x - 8 * s, c.y - 12 * s), control1: pt(c.x - 18 * s, c.y - 3 * s), control2: pt(c.x - 12 * s, c.y - 6 * s))
        p.addCurve(to: pt(c.x + 2 * s, c.y - 26 * s), control1: pt(c.x - 4 * s, c.y - 8 * s), control2: pt(c.x + 2 * s, c.y - 14 * s))
        p.closeSubpath()
    }

    static func draw(_ glyph: Glyph, _ g: inout GraphicsContext, _ c: Color) {
        switch glyph {
        case .jump:            // a leaf leaping from a curl of ground
            fill(&g, c) { $0.move(to: pt(50, 10)); $0.addCurve(to: pt(50, 70), control1: pt(88, 30), control2: pt(76, 62)); $0.addCurve(to: pt(50, 10), control1: pt(24, 62), control2: pt(12, 30)) }
            g.blendMode = .destinationOut; line(&g, .black, 4.5) { $0.move(to: pt(50, 26)); $0.addLine(to: pt(50, 74)); $0.move(to: pt(50, 44)); $0.addLine(to: pt(63, 35)); $0.move(to: pt(50, 44)); $0.addLine(to: pt(37, 35)); $0.move(to: pt(50, 58)); $0.addLine(to: pt(62, 49)); $0.move(to: pt(50, 58)); $0.addLine(to: pt(38, 49)) }
            g.blendMode = .normal
            line(&g, c, 6.5) { $0.move(to: pt(20, 78)); $0.addQuadCurve(to: pt(80, 78), control: pt(50, 98)) }
        case .staff:           // the Lantern Key on its way through a swing
            func on(_ along: CGFloat, _ out: CGFloat) -> CGPoint { pt(16 + along * 0.70 + out * 0.714, 88 - along * 0.714 + out * 0.70) }      // up the shaft, then off to the side of the teeth
            line(&g, c, 7) { $0.move(to: on(22, 0)); $0.addCurve(to: on(-2, 0), control1: on(20, 15), control2: on(4, 15)); $0.addCurve(to: on(22, 0), control1: on(4, -15), control2: on(20, -15)) }
            line(&g, c, 8) { $0.move(to: on(22, 0)); $0.addLine(to: on(104, 0)) }
            fill(&g, c) { $0.move(to: on(41, 0)); $0.addQuadCurve(to: on(63, 0), control: on(52, 22)); $0.addQuadCurve(to: on(41, 0), control: on(52, -22)) }
            fill(&g, c) { $0.move(to: on(66, 0)); $0.addCurve(to: on(77, 25), control1: on(63, 14), control2: on(66, 25)); $0.addCurve(to: on(75, 0), control1: on(74, 17), control2: on(75, 10)) }
            fill(&g, c) { $0.move(to: on(86, 0)); $0.addLine(to: on(86, 14)); $0.addLine(to: on(82, 14)); $0.addLine(to: on(94, 29)); $0.addLine(to: on(106, 14)); $0.addLine(to: on(102, 14)); $0.addLine(to: on(102, 0)); $0.closeSubpath() }
            g.blendMode = .destinationOut; fill(&g, .black) { $0.move(to: on(47, 0)); $0.addQuadCurve(to: on(59, 0), control: on(52, 9)); $0.addQuadCurve(to: on(47, 0), control: on(52, -9)) }; g.blendMode = .normal
            line(&g, c.opacity(0.65), 5) { $0.move(to: pt(50, 92)); $0.addQuadCurve(to: pt(93, 58), control: pt(82, 86)) }
        case .dash:            // three curls of wind
            line(&g, c, 8) {
                $0.move(to: pt(10, 38)); $0.addLine(to: pt(58, 38)); $0.addCurve(to: pt(52, 16), control1: pt(80, 38), control2: pt(72, 8))
                $0.move(to: pt(24, 56)); $0.addLine(to: pt(76, 56)); $0.addCurve(to: pt(74, 32), control1: pt(98, 56), control2: pt(94, 26))
                $0.move(to: pt(14, 74)); $0.addLine(to: pt(56, 74)); $0.addCurve(to: pt(52, 92), control1: pt(74, 74), control2: pt(68, 98))
            }
        case .ember:           // a flame lobbed along an arc
            fill(&g, c) { flame(&$0, pt(62, 42), 1.35) }
            line(&g, c.opacity(0.75), 6) { $0.move(to: pt(12, 88)); $0.addQuadCurve(to: pt(36, 60), control: pt(16, 68)); $0.move(to: pt(32, 90)); $0.addQuadCurve(to: pt(46, 76), control: pt(35, 80)) }
        case .bellows:
            fill(&g, c) { $0.move(to: pt(36, 50)); $0.addCurve(to: pt(82, 20), control1: pt(46, 24), control2: pt(66, 12)); $0.addLine(to: pt(82, 80)); $0.addCurve(to: pt(36, 50), control1: pt(66, 88), control2: pt(46, 76)) }
            g.blendMode = .destinationOut; line(&g, .black, 4) { for x in [52.0, 63, 74] { $0.move(to: pt(x, 26)); $0.addQuadCurve(to: pt(x, 74), control: pt(x - 9, 50)) } }; g.blendMode = .normal
            line(&g, c, 9) { $0.move(to: pt(38, 50)); $0.addLine(to: pt(26, 50)); $0.move(to: pt(84, 24)); $0.addLine(to: pt(94, 18)); $0.move(to: pt(84, 76)); $0.addLine(to: pt(94, 82)) }
            line(&g, c.opacity(0.7), 5) { $0.move(to: pt(14, 50)); $0.addLine(to: pt(5, 50)); $0.move(to: pt(16, 38)); $0.addLine(to: pt(8, 33)); $0.move(to: pt(16, 62)); $0.addLine(to: pt(8, 67)) }
        case .seed:            // plump seed with a lit sprout
            fill(&g, c) { $0.addEllipse(in: CGRect(x: 20, y: 38, width: 54, height: 54)) }
            g.blendMode = .destinationOut; line(&g, .black, 4) { $0.move(to: pt(24, 58)); $0.addQuadCurve(to: pt(70, 58), control: pt(47, 72)); $0.move(to: pt(47, 65)); $0.addLine(to: pt(47, 90)) }; g.blendMode = .normal
            line(&g, c, 6) { $0.move(to: pt(48, 38)); $0.addQuadCurve(to: pt(68, 20), control: pt(50, 20)) }
            fill(&g, c) { for i in 0..<8 { let a = CGFloat(i) * .pi / 4, r: CGFloat = i % 2 == 0 ? 16 : 6; let q = pt(78 + cos(a) * r, 18 + sin(a) * r); i == 0 ? $0.move(to: q) : $0.addLine(to: q) }; $0.closeSubpath() }
        case .swap:
            line(&g, c, 9) {
                $0.addArc(center: pt(50, 50), radius: 30, startAngle: .degrees(200), endAngle: .degrees(330), clockwise: false)
                $0.move(to: pt(76, 65)); $0.addArc(center: pt(50, 50), radius: 30, startAngle: .degrees(30), endAngle: .degrees(150), clockwise: false)
            }
            fill(&g, c) { $0.move(to: pt(90, 24)); $0.addLine(to: pt(86, 50)); $0.addLine(to: pt(64, 38)); $0.closeSubpath(); $0.move(to: pt(10, 76)); $0.addLine(to: pt(14, 50)); $0.addLine(to: pt(36, 62)); $0.closeSubpath() }
        case .recenter:        // compass eye
            line(&g, c, 7) { $0.move(to: pt(10, 50)); $0.addQuadCurve(to: pt(90, 50), control: pt(50, 8)); $0.addQuadCurve(to: pt(10, 50), control: pt(50, 92)); $0.closeSubpath() }
            fill(&g, c) { $0.move(to: pt(50, 32)); $0.addLine(to: pt(61, 50)); $0.addLine(to: pt(50, 68)); $0.addLine(to: pt(39, 50)); $0.closeSubpath() }
        case .pause:
            fill(&g, c) { for x in [33.0, 67] as [CGFloat] { $0.move(to: pt(x, 18)); $0.addQuadCurve(to: pt(x, 82), control: pt(x + 20, 50)); $0.addQuadCurve(to: pt(x, 18), control: pt(x - 20, 50)) } }
        case .close: line(&g, c, 11) { $0.move(to: pt(26, 26)); $0.addLine(to: pt(74, 74)); $0.move(to: pt(74, 26)); $0.addLine(to: pt(26, 74)) }
        case .check: line(&g, c, 12) { $0.move(to: pt(20, 54)); $0.addLine(to: pt(42, 76)); $0.addLine(to: pt(82, 24)) }
        case .clock: line(&g, c, 8) { $0.addEllipse(in: CGRect(x: 14, y: 14, width: 72, height: 72)); $0.move(to: pt(50, 28)); $0.addLine(to: pt(50, 52)); $0.addLine(to: pt(66, 60)) }
        case .next: fill(&g, c) { $0.move(to: pt(18, 34)); $0.addQuadCurve(to: pt(82, 34), control: pt(50, 48)); $0.addLine(to: pt(50, 78)); $0.closeSubpath() }
        case .emptyTool: line(&g, c.opacity(0.5), 6) { for i in 0..<6 { let a = Double(i) * 60; $0.move(to: pt(50 + cos(a * .pi / 180) * 28, 50 + sin(a * .pi / 180) * 28)); $0.addArc(center: pt(50, 50), radius: 28, startAngle: .degrees(a), endAngle: .degrees(a + 30), clockwise: false) } }
        }
    }
}

/// One unit of health: a petal that burns like a flame, or its cold outline.
struct PetalFlame: View {
    var lit: Bool
    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            func petal(_ k: CGFloat, _ drop: CGFloat) -> Path {
                var p = Path(); let cx = w / 2, top = h * (0.04 + drop), bottom = h * 0.96
                p.move(to: CGPoint(x: cx + w * 0.05, y: top))
                p.addCurve(to: CGPoint(x: cx, y: bottom), control1: CGPoint(x: cx + w * 0.62 * k, y: h * 0.42), control2: CGPoint(x: cx + w * 0.5 * k, y: h * 0.92))
                p.addCurve(to: CGPoint(x: cx + w * 0.05, y: top), control1: CGPoint(x: cx - w * 0.5 * k, y: h * 0.92), control2: CGPoint(x: cx - w * 0.62 * k, y: h * 0.5))
                return p
            }
            let outer = petal(1, 0)
            if lit {
                g.fill(outer, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFB35C), .rose, Color(hex: 0xA92D4C)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
                g.fill(petal(0.55, 0.32), with: .linearGradient(Gradient(colors: [.amberPale, .amber]), startPoint: CGPoint(x: 0, y: h * 0.4), endPoint: CGPoint(x: 0, y: h)))
            } else { g.fill(outer, with: .color(.tealNight.opacity(0.5))) }
            g.stroke(outer, with: .color(lit ? .tealNight : .parchment.opacity(0.6)), lineWidth: max(w * 0.07, 1.2))
        }.accessibilityHidden(true)
    }
}

/// A glowing seed, the coin of the isles; or a heart-star.
struct GlimmerIcon: View {
    var star = false
    var body: some View {
        Canvas { g, size in
            let r = min(size.width * (star ? 0.44 : 0.62), size.height * 0.46)
            if star { Brush(g: g).heartStar(size.width / 2, size.height / 2, r) } else { Brush(g: g).glimmer(size.width / 2, size.height * 0.54, r) }
        }.accessibilityHidden(true)
    }
}

/// Little lamp used for switches, loading steps and the tally.
struct LampIcon: View {
    var lit: Bool, frame = Color.ink
    var body: some View {
        Canvas { g, size in
            let s = min(size.width, size.height) / 100
            g.translateBy(x: (size.width - 100 * s) / 2, y: (size.height - 100 * s) / 2); g.scaleBy(x: s, y: s)
            if lit { g.fill(Path(ellipseIn: CGRect(x: 0, y: 6, width: 100, height: 100)), with: .radialGradient(Gradient(colors: [.amber.opacity(0.75), .amber.opacity(0)]), center: CGPoint(x: 50, y: 56), startRadius: 4, endRadius: 50)) }
            var glass = Path(); glass.move(to: CGPoint(x: 34, y: 34)); glass.addLine(to: CGPoint(x: 66, y: 34)); glass.addQuadCurve(to: CGPoint(x: 64, y: 78), control: CGPoint(x: 84, y: 58)); glass.addLine(to: CGPoint(x: 36, y: 78)); glass.addQuadCurve(to: CGPoint(x: 34, y: 34), control: CGPoint(x: 16, y: 58)); glass.closeSubpath()
            g.fill(glass, with: lit ? .linearGradient(Gradient(colors: [.amberPale, .amber]), startPoint: CGPoint(x: 0, y: 34), endPoint: CGPoint(x: 0, y: 80)) : .color(.tealNight.opacity(0.65)))
            if lit { var f = Path(); f.move(to: CGPoint(x: 51, y: 42)); f.addQuadCurve(to: CGPoint(x: 50, y: 74), control: CGPoint(x: 68, y: 66)); f.addQuadCurve(to: CGPoint(x: 51, y: 42), control: CGPoint(x: 34, y: 64)); g.fill(f, with: .color(.ember)) }
            g.stroke(glass, with: .color(frame), lineWidth: 5)
            var cap = Path(); cap.addRoundedRect(in: CGRect(x: 28, y: 76, width: 44, height: 12), cornerSize: CGSize(width: 4, height: 4))
            cap.move(to: CGPoint(x: 26, y: 36)); cap.addLine(to: CGPoint(x: 50, y: 18)); cap.addLine(to: CGPoint(x: 74, y: 36)); cap.closeSubpath()
            g.fill(cap, with: .color(frame)); g.stroke(Path(ellipseIn: CGRect(x: 42, y: 4, width: 16, height: 16)), with: .color(frame), lineWidth: 5)
        }.accessibilityHidden(true)
    }
}
