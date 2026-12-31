import SwiftUI
import QuartzCore

/// Painted dusk over the isles: the backdrop while the world is being grown, and behind previews.
struct StorybookScene: View {
    @Environment(\.still) private var still
    var body: some View {
        ZStack {
            Canvas(rendersAsynchronously: false) { g, size in Self.paint(&g, size) }
            if !still { Fireflies() }
        }
        .accessibilityHidden(true)
    }

    private static func paint(_ g: inout GraphicsContext, _ size: CGSize) {
        let w = size.width, h = size.height, unit = min(w, h)
        g.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(stops: [
            .init(color: Color(hex: 0x172A42), location: 0), .init(color: Color(hex: 0x3A5A6C), location: 0.38), .init(color: Color(hex: 0xBE8E72), location: 0.74), .init(color: Color(hex: 0xDDC094), location: 1)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        let sun = CGPoint(x: w * 0.70, y: h * 0.66)
        g.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(Gradient(colors: [Color(hex: 0xFBE6BC).opacity(0.8), Color(hex: 0xE8B878).opacity(0.34), .clear]), center: sun, startRadius: unit * 0.05, endRadius: unit * 0.75))
        var rng = SeededRandom(11)
        for _ in 0..<70 {
            let p = CGPoint(x: CGFloat(rng.unit()) * w, y: CGFloat(rng.unit()) * h * 0.42), r = CGFloat(rng.range(0.5, 1.5))
            g.fill(Path(ellipseIn: CGRect(x: p.x, y: p.y, width: r * 2, height: r * 2)), with: .color(.amberPale.opacity(Double(rng.range(0.2, 0.8)) * (1 - p.y / (h * 0.45)))))
        }
        for i in 0..<5 { cloud(&g, CGPoint(x: w * [0.12, 0.86, 0.46, 0.02, 0.98][i], y: h * [0.50, 0.40, 0.60, 0.74, 0.70][i]), unit * [0.22, 0.26, 0.2, 0.3, 0.28][i], &rng) }
        isle(&g, CGPoint(x: w * 0.30, y: h * 0.52), unit * 0.20, Color(hex: 0x5C8F92), 0.6, &rng)
        isle(&g, CGPoint(x: w * 0.88, y: h * 0.56), unit * 0.24, Color(hex: 0x4A8085), 0.7, &rng)
        isle(&g, CGPoint(x: w * 0.60, y: h * 0.66), unit * 0.30, Color(hex: 0x2F6C70), 0.85, &rng)
        // Near hill with a lit lamp, and Daka with the Lantern Key.
        var hill = Path(); hill.move(to: CGPoint(x: 0, y: h)); hill.addLine(to: CGPoint(x: 0, y: h * 0.84))
        hill.addCurve(to: CGPoint(x: w, y: h * 0.90), control1: CGPoint(x: w * 0.28, y: h * 0.70), control2: CGPoint(x: w * 0.6, y: h * 0.98)); hill.addLine(to: CGPoint(x: w, y: h)); hill.closeSubpath()
        g.fill(hill, with: .linearGradient(Gradient(colors: [Color(hex: 0x1A5054), .tealNight]), startPoint: CGPoint(x: 0, y: h * 0.74), endPoint: CGPoint(x: 0, y: h)))
        for i in 0..<60 {
            let x = CGFloat(i) / 59 * w, t = x / w, y = h * (pow(1 - t, 3) * 0.84 + 3 * pow(1 - t, 2) * t * 0.70 + 3 * (1 - t) * t * t * 0.98 + t * t * t * 0.90)
            var blade = Path(); blade.move(to: CGPoint(x: x - 2, y: y + 4)); blade.addQuadCurve(to: CGPoint(x: x + CGFloat(rng.range(-5, 9)), y: y - unit * CGFloat(rng.range(0.012, 0.035))), control: CGPoint(x: x, y: y - 6)); blade.addLine(to: CGPoint(x: x + 3, y: y + 4))
            g.fill(blade, with: .color(Color(hex: 0x1A5054)))
        }
        lamp(&g, CGPoint(x: w * 0.155, y: h * 0.80), unit * 0.24); Brush(g: g).at(w * 0.155 + unit * 0.17, h * 0.797, unit * 0.0016).daka()
    }

    private static func cloud(_ g: inout GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ rng: inout SeededRandom) {
        var p = Path()
        for i in 0..<6 { let k = CGFloat(i) / 5 - 0.5, s = r * CGFloat(rng.range(0.16, 0.26)) * (1.25 - abs(k)); p.addEllipse(in: CGRect(x: c.x + k * r * 1.5 - s, y: c.y - s * 0.8, width: s * 2, height: s * 1.3)) }
        g.fill(p, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFE9CF).opacity(0.55), Color(hex: 0xC99A86).opacity(0.16)]), startPoint: CGPoint(x: 0, y: c.y - r * 0.2), endPoint: CGPoint(x: 0, y: c.y + r * 0.2)))
    }
    private static func isle(_ g: inout GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ color: Color, _ depth: Double, _ rng: inout SeededRandom) {
        var rock = Path(); rock.move(to: CGPoint(x: c.x - r, y: c.y))
        rock.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: CGPoint(x: c.x, y: c.y - r * 0.22))
        rock.addCurve(to: CGPoint(x: c.x + r * 0.05, y: c.y + r * 0.95), control1: CGPoint(x: c.x + r * 0.75, y: c.y + r * 0.35), control2: CGPoint(x: c.x + r * 0.2, y: c.y + r * 0.45))
        rock.addCurve(to: CGPoint(x: c.x - r, y: c.y), control1: CGPoint(x: c.x - r * 0.3, y: c.y + r * 0.6), control2: CGPoint(x: c.x - r * 0.7, y: c.y + r * 0.3)); rock.closeSubpath()
        for i in 0..<4 {
            let x = c.x + r * [-0.62, -0.28, 0.34, 0.66][i], t = r * CGFloat(rng.range(0.34, 0.6)), base = c.y - r * 0.05
            g.fill(Path(CGRect(x: x - t * 0.04, y: base - t * 0.6, width: t * 0.08, height: t * 0.6)), with: .color(color))
            var crown = Path(); crown.addEllipse(in: CGRect(x: x - t * 0.32, y: base - t, width: t * 0.64, height: t * 0.62)); crown.addEllipse(in: CGRect(x: x - t * 0.14, y: base - t * 1.2, width: t * 0.4, height: t * 0.42))
            g.fill(crown, with: .color(color))
        }
        g.fill(rock, with: .linearGradient(Gradient(colors: [color, color.opacity(0.35)]), startPoint: CGPoint(x: 0, y: c.y), endPoint: CGPoint(x: 0, y: c.y + r)))
        let lamp = CGPoint(x: c.x + r * 0.05, y: c.y - r * 0.3)
        g.fill(Path(ellipseIn: CGRect(x: lamp.x - r * 0.3, y: lamp.y - r * 0.3, width: r * 0.6, height: r * 0.6)), with: .radialGradient(Gradient(colors: [.amberPale.opacity(depth), .clear]), center: lamp, startRadius: 0, endRadius: r * 0.3))
        g.fill(Path(CGRect(x: lamp.x - r * 0.015, y: lamp.y, width: r * 0.03, height: r * 0.24)), with: .color(color))
    }
    private static func lamp(_ g: inout GraphicsContext, _ foot: CGPoint, _ s: CGFloat) {
        let top = CGPoint(x: foot.x, y: foot.y - s), glass = CGPoint(x: foot.x + s * 0.2, y: top.y + s * 0.18)
        g.fill(Path(ellipseIn: CGRect(x: glass.x - s * 0.7, y: glass.y - s * 0.7, width: s * 1.4, height: s * 1.4)), with: .radialGradient(Gradient(colors: [.amberPale.opacity(0.85), .amber.opacity(0.3), .clear]), center: glass, startRadius: 0, endRadius: s * 0.7))
        var post = Path(); post.move(to: foot); post.addCurve(to: top, control1: CGPoint(x: foot.x - s * 0.05, y: foot.y - s * 0.5), control2: CGPoint(x: foot.x - s * 0.02, y: top.y + s * 0.1))
        post.addCurve(to: CGPoint(x: glass.x, y: glass.y - s * 0.08), control1: CGPoint(x: foot.x + s * 0.06, y: top.y - s * 0.08), control2: CGPoint(x: glass.x, y: top.y - s * 0.06))
        g.stroke(post, with: .color(.tealNight), style: StrokeStyle(lineWidth: s * 0.045, lineCap: .round))
        g.drawLayer { l in l.translateBy(x: glass.x - s * 0.13, y: glass.y - s * 0.12); l.scaleBy(x: s * 0.0026, y: s * 0.0026)
            var p = Path(); p.addRoundedRect(in: CGRect(x: 22, y: 26, width: 56, height: 60), cornerSize: CGSize(width: 18, height: 18)); l.fill(p, with: .color(.amberPale)); l.stroke(p, with: .color(.tealNight), lineWidth: 8)
            var r = Path(); r.move(to: CGPoint(x: 12, y: 30)); r.addLine(to: CGPoint(x: 50, y: 4)); r.addLine(to: CGPoint(x: 88, y: 30)); r.closeSubpath(); l.fill(r, with: .color(.tealNight)) }
    }
}

/// Drifting motes run entirely by Core Animation, so they keep moving while the main thread is busy growing the world.
struct Fireflies: View {
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View { if !calm { EmitterHost().allowsHitTesting(false) } }

    fileprivate static func emitter() -> CAEmitterLayer {
        let layer = CAEmitterLayer(), cell = CAEmitterCell()
        cell.contents = mote; cell.birthRate = 5; cell.lifetime = 9; cell.lifetimeRange = 3; cell.velocity = 14; cell.velocityRange = 12; cell.emissionRange = .pi * 2
        cell.yAcceleration = -1.5; cell.scale = 0.16; cell.scaleRange = 0.12; cell.alphaSpeed = -0.1; cell.color = CGColor(red: 1, green: 0.86, blue: 0.5, alpha: 0.95)
        layer.emitterShape = .rectangle; layer.emitterMode = .surface; layer.renderMode = .additive; layer.emitterCells = [cell]; layer.beginTime = CACurrentMediaTime() - 8
        return layer
    }
    fileprivate static func place(_ layer: CAEmitterLayer, in r: CGRect) {
        layer.frame = r; layer.emitterPosition = CGPoint(x: r.midX, y: r.midY); layer.emitterSize = r.size
    }
    private static let mote: CGImage? = {
        let n = 64, space = CGColorSpaceCreateDeviceRGB()
        guard let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let glow = CGGradient(colorsSpace: space, colors: [CGColor(red: 1, green: 1, blue: 1, alpha: 1), CGColor(red: 1, green: 1, blue: 1, alpha: 0.35), CGColor(red: 1, green: 1, blue: 1, alpha: 0)] as CFArray, locations: [0, 0.25, 1]) else { return nil }
        c.drawRadialGradient(glow, startCenter: CGPoint(x: 32, y: 32), startRadius: 0, endCenter: CGPoint(x: 32, y: 32), endRadius: 32, options: [])
        return c.makeImage()
    }()
}

#if os(iOS)
private struct EmitterHost: UIViewRepresentable {
    final class Host: UIView {
        let emitter = Fireflies.emitter()
        override init(frame: CGRect) { super.init(frame: frame); isUserInteractionEnabled = false; layer.addSublayer(emitter) }
        required init?(coder: NSCoder) { nil }
        override func layoutSubviews() { super.layoutSubviews(); Fireflies.place(emitter, in: bounds) }
    }
    func makeUIView(context: Context) -> Host { Host() }
    func updateUIView(_ view: Host, context: Context) {}
}
#else
private struct EmitterHost: NSViewRepresentable {
    final class Host: NSView {
        let emitter = Fireflies.emitter()
        override init(frame: NSRect) { super.init(frame: frame); wantsLayer = true; layer?.addSublayer(emitter) }
        required init?(coder: NSCoder) { nil }
        override func layout() { super.layout(); Fireflies.place(emitter, in: bounds) }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
    func makeNSView(context: Context) -> Host { Host() }
    func updateNSView(_ view: Host, context: Context) {}
}
#endif
