import SwiftUI

/// A small paint box over a graphics context. Copies share the canvas, so moving the origin for one figure disturbs nobody else.
struct Brush {
    var g: GraphicsContext
    typealias Paint = GraphicsContext.Shading

    func at(_ x: Double, _ y: Double, _ s: Double = 1, flip: Bool = false, turn: Double = 0, alpha: Double = 1) -> Brush {
        var b = self; b.g.translateBy(x: x, y: y); if turn != 0 { b.g.rotate(by: .degrees(turn)) }; b.g.scaleBy(x: flip ? -s : s, y: s); b.g.opacity *= alpha; return b
    }
    private static func points(_ v: [Double]) -> [CGPoint] { stride(from: 0, to: v.count - 1, by: 2).map { CGPoint(x: v[$0], y: v[$0 + 1]) } }
    static func open(_ v: [Double]) -> Path {
        let p = points(v); var path = Path(); guard let first = p.first, let last = p.last else { return path }
        path.move(to: first)
        if p.count > 2 { for i in 1..<p.count - 1 { let q = i == p.count - 2 ? last : CGPoint(x: (p[i].x + p[i + 1].x) / 2, y: (p[i].y + p[i + 1].y) / 2); path.addQuadCurve(to: q, control: p[i]) } } else { path.addLine(to: last) }
        return path
    }
    func down(_ a: Color, _ b: Color, _ y0: Double, _ y1: Double) -> Paint { .linearGradient(Gradient(colors: [a, b]), startPoint: CGPoint(x: 0, y: y0), endPoint: CGPoint(x: 0, y: y1)) }
    func across(_ a: Color, _ b: Color, _ x0: Double, _ x1: Double) -> Paint { .linearGradient(Gradient(colors: [a, b]), startPoint: CGPoint(x: x0, y: 0), endPoint: CGPoint(x: x1, y: 0)) }

    /// Soft closed shape that leans on its points.
    func blob(_ c: Paint, _ v: [Double]) { g.fill(Path.smooth(Self.points(v)), with: c) }
    func blob(_ c: Color, _ v: [Double]) { blob(.color(c), v) }
    func poly(_ c: Paint, _ v: [Double]) { var p = Path(); p.addLines(Self.points(v)); p.closeSubpath(); g.fill(p, with: c) }
    func poly(_ c: Color, _ v: [Double]) { poly(.color(c), v) }
    func line(_ c: Color, _ w: Double, _ v: [Double], cap: CGLineCap = .round) { g.stroke(Self.open(v), with: .color(c), style: StrokeStyle(lineWidth: w, lineCap: cap, lineJoin: .round)) }
    func edge(_ c: Color, _ w: Double, _ v: [Double]) { g.stroke(Path.smooth(Self.points(v)), with: .color(c), lineWidth: w) }
    func oval(_ c: Paint, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double) { g.fill(Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)), with: c) }
    func oval(_ c: Color, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double) { oval(.color(c), x, y, rx, ry) }
    func ring(_ c: Color, _ w: Double, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double) { g.stroke(Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)), with: .color(c), lineWidth: w) }
    func box(_ c: Paint, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 0) { g.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r), with: c) }
    func box(_ c: Color, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 0) { box(.color(c), x, y, w, h, r) }
    func glow(_ c: Color, _ x: Double, _ y: Double, _ r: Double, _ a: Double = 1) {
        oval(.radialGradient(Gradient(colors: [c.opacity(a), c.opacity(a * 0.36), c.opacity(a * 0.09), c.opacity(0)]), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r), x, y, r, r)
    }
    func flame(_ x: Double, _ y: Double, _ s: Double, _ c: Color = .amber, halo: Double = 1) {
        if halo > 0 { glow(c, x, y - s * 0.5, s * 3.2 * halo, 0.7) }
        blob(c, [x + s * 0.06, y - s * 1.25, x + s * 0.42, y - s * 0.5, x + s * 0.36, y - s * 0.02, x, y + s * 0.10, x - s * 0.38, y - s * 0.04, x - s * 0.34, y - s * 0.5])
        blob(Color(hex: 0xFFF3CF), [x + s * 0.02, y - s * 0.72, x + s * 0.2, y - s * 0.26, x, y + s * 0.02, x - s * 0.2, y - s * 0.24])
    }
}

extension Color {
    init(_ v: Vec3) { self.init(.sRGB, red: Double(v.x), green: Double(v.y), blue: Double(v.z)) }
    // The quieter end of the paint box, used by the pages of the storybook.
    static let honey = Color(hex: 0xD9A45A), rust = Color(hex: 0xB4603C), moss = Color(hex: 0x5F7B58), plum = Color(hex: 0x54425F), slate = Color(hex: 0x35505C), mist = Color(hex: 0xAFC0BC), brass = Color(hex: 0xC79A4E), brassDeep = Color(hex: 0x7C5429)
}

/// The people of the tale. Every figure stands on the origin and is about 110 units tall; y points down.
extension Brush {
    enum Lids { case open, heavy, shut }

    func shadow(_ rx: Double, _ a: Double = 0.35) { oval(Color.black.opacity(a), 0, 0, rx, rx * 0.16) }

    /// Daka: long legs, a short jacket, a long scarf and the Lantern Key; about 118 tall.
    func daka(_ o: Outfit = Outfit(), back: Bool = false, wave: Bool = false, staff: Bool = true, wind: Double = 1, smile: Bool = true) {
        let c = HeroPalette(o), cloth = Color(c.cloth), dark = Color(c.clothDark), scarf = Color(c.scarf), deep = Color(c.scarfDeep), skin = Color(c.skin), boot = Color(c.boot), trim = Color(c.trim)
        shadow(26); let streamer = at(1, -29.5, 0.86)
        if !back { streamer.tail(scarf, deep, wind) }
        for s in [-1.0, 1] {
            line(Color(c.trousers), 9.5, [4.5 * s, -55, 6.5 * s, -36, 7 * s, -18]); blob(Color(c.patch), [6.4 * s - 3.6, -37, 6.4 * s + 3.6, -37, 6.6 * s + 3.4, -30, 6.6 * s - 3.4, -30])
            blob(boot, [7 * s - 5.6, -23, 7 * s + 5.6, -23, 7 * s + 5.4, -8, 7 * s + (back ? 6 : 6 + 3 * s), 0, 7 * s - (back ? 6 : 6 - 3 * s), 0, 7 * s - 5.4, -8]); line(Color(c.wrap), 1.1, [7 * s - 3, -19, 7 * s + 3, -16]); line(Color(c.wrap), 1.1, [7 * s - 3, -14, 7 * s + 3, -11]); box(Color(c.bootDark), 7 * s - 7.4, -1.8, 14.8, 2.6, 1.2)
        }
        let long = o.cut == .coat, belted = o.cut == .tunic
        func arm(_ v: [Double], _ hand: (Double, Double)) { line(o.cut == .poncho ? Color(c.shirt) : dark, 7.2, Array(v.prefix(4))); line(skin, 5, Array(v.suffix(4))); line(Color(c.wrap), 5.6, [v[2] * 0.4 + v[4] * 0.6, v[3] * 0.4 + v[5] * 0.6, v[4], v[5]]); oval(skin, hand.0, hand.1, 3.4, 3.8) }
        if wave { arm([-14, -84, -26, -88, -32, -104], (-33, -108)) } else if staff { arm([-14, -84, -24, -70, -29, -59], (-30, -57)) } else { arm([-14, -84, -19, -70, -18, -56], (-18, -51)) }
        arm([14, -84, 20, -70, 19, -56], (19, -51))
        if long || belted { let low = long ? -29.0 : -42; blob(down(cloth, dark, -60, low), [-10.5, -60, 10.5, -60, 16, low, 4, low - 1.5, 0, long ? -50 : low, -4, low - 1.5, -16, low]) }
        blob(down(cloth, dark, -90, -50), [-9, -90, -16, -85, -13, -70, -10.5, -62, -11.5, -52, 11.5, -52, 10.5, -62, 13, -70, 16, -85, 9, -90])
        if !back, o.cut == .jacket || long { blob(Color(c.shirt), [-4, -88, -3, -68, -3.6, -53, 3.6, -53, 3, -68, 4, -88]); line(trim, 1, [-5, -86, -4.4, -68, -5, -54]); line(trim, 1, [5, -86, 4.4, -68, 5, -54]) }
        box(Color(c.strap), -11.4, belted ? -61 : -55, 22.8, 4, 1.4); if !back { box(Color(c.brass), -2.6, belted ? -61.4 : -55.4, 5.2, 4.8, 1) }; blob(Color(c.strap), [6, -52, 12, -52, 12, -45, 6, -45])
        if o.cut == .poncho { blob(down(cloth, dark, -92, -66), [-8, -91, -18, -84, -21, -70, -11, -68, 0, -62, 11, -68, 21, -70, 18, -84, 8, -91]); line(trim, 1.5, [-20, -72, -10, -70.5, 0, -65, 10, -70.5, 20, -72]) } else { line(Color(c.strap), 2.2, [-11, -87, 0, -72, 11, -56]) }
        if staff {
            at(-31, 1, 1).lanternKey(Color(c.flame), shape: o.lantern)
            if !wave { for i in 0..<3 { line(skin, 2.2, [-32.4, -59.5 + Double(i) * 2.3, -28, -59 + Double(i) * 2.3]) } }
        }
        // The head, then the scarf round his neck.
        let h = at(0, -48.5, 0.60)
        line(skin, 7, [0, -94, 0, -86])
        if back { h.blob(Color(c.hairDeep), [-21, -92, -20, -76, -10, -67, 0, -70, 10, -67, 20, -76, 21, -92]) } else {
            h.blob(Color(c.hair), [-22, -94, -21.5, -82, -16, -74, 16, -74, 21.5, -82, 22, -94])
            h.blob(skin, [-17.5, -96, -17, -80, -11, -69, 0, -64, 11, -69, 17, -80, 17.5, -96]); h.oval(Color(c.blush).opacity(0.35), -11, -77, 3.4, 2); h.oval(Color(c.blush).opacity(0.35), 11, -77, 3.4, 2)
            for x in [-7.2, 7.2] { h.oval(Color(hex: 0xFFF8EA), x, -83, 3.5, 2.9); h.oval(Color(c.irisDeep), x + 0.4, -82.8, 2.2, 2.7); h.oval(.white, x + 1.2, -83.9, 0.8, 0.8); h.line(Color(c.hairDeep), 1.8, [x - 4, -88.4, x, -90, x + 4, -88.6]) }
            h.line(Color(c.lip), 1.7, smile ? [-4, -71.4, 0, -69.4, 5, -72.4] : [-3, -70.6, 0, -71.2, 3, -70.6])
            h.blob(Color(c.hair), [-20, -100, -18, -87, -11, -92, -4, -88, 3, -94, 10, -91, 18, -90, 20, -100])
        }
        blob(scarf, [-10, -92, 0, -89.5, 10, -92, 11, -86, 0, -82, -11, -86]); line(deep, 1.1, [-9, -88.4, 0, -86, 9, -88.4])
        if back { streamer.tail(scarf, deep, wind) }
        h.headwear(o.headwear, c)
    }
    private func tail(_ scarf: Color, _ deep: Color, _ k: Double) {
        blob(across(scarf, deep, 8, 62), [10, -68, 30, -66 - 6 * k, 46, -50 - 14 * k, 66, -44 - 16 * k, 62, -33 - 14 * k, 44, -38 - 12 * k, 28, -52 - 4 * k, 9, -58])
        for t in [0.45, 0.68, 0.9] { let x = 10 + t * 54, y = -63 + t * 14 - k * t * 15; line(Color.amberPale.opacity(0.7), 2.4, [x, y - 6, x - 3, y + 6], cap: .butt) }
    }
    /// What sits on the head of a figure drawn by `daka`: the brow is at y = -92.
    func headwear(_ h: Headwear, _ c: HeroPalette) {
        switch h {
        case .acorn:
            blob(down(Color(hex: 0xC08A4C), Color(hex: 0x6B4022), -118, -90), [-27, -93, -25, -110, -11, -121, 11, -121, 25, -110, 27, -93, 14, -88, 0, -86.5, -14, -88])
            for r in 0..<3 { for i in 0..<(6 - r) { let x = (Double(i) - Double(5 - r) / 2) * 8.6, y = -94 - Double(r) * 7.5; line(Color(hex: 0x4A2A16).opacity(0.6), 1.2, [x - 4, y - 2.5, x, y + 2.5, x + 4, y - 2.5]) } }
            line(Color(hex: 0x5A3820), 4, [0, -119, 2, -126, 8, -129])
        case .leafHood:
            blob(down(Color(hex: 0xC07A3A), Color(hex: 0x8A3D22), -120, -86), [-26, -88, -26, -108, -8, -121, 12, -120, 25, -108, 26, -88, 16, -92, 0, -94, -16, -92])
            for x in [-14.0, 0, 14] { line(Color(hex: 0x5E2A18).opacity(0.6), 1.2, [x * 0.3, -118, x * 0.8, -106, x, -95]) }; blob(Color(hex: 0xC98A3E), [0, -118, 8, -130, 18, -131, 12, -121])
        case .mushroom:
            blob(down(Color(hex: 0x8E6AA0), Color(hex: 0xC98A78), -122, -90), [-38, -92, -30, -110, -10, -122, 10, -122, 30, -110, 38, -92, 18, -87, -18, -87])
            for (x, y, r) in [(-18.0, -103.0, 3.6), (-2, -112, 4.4), (15, -104, 3.8), (28, -96, 2.4), (-29, -95, 2.2)] { oval(Color(hex: 0xF6E9DC).opacity(0.85), x, y, r, r * 0.8) }
        case .stargazer:
            blob(down(Color(hex: 0x4A4C8C), Color(hex: 0x23264E), -160, -90), [-22, -95, -14, -118, -4, -142, 14, -160, 25, -152, 12, -142, 12, -118, 22, -95]); blob(Color(hex: 0x2E315F), [-36, -92, -20, -98, 20, -98, 36, -92, 20, -87, -20, -87])
            line(.rust, 3, [-21, -98, 0, -95, 21, -98]); for (x, y) in [(-5.0, -112.0), (6, -124), (3, -104), (4, -140)] { spark(x, y, 3, .amberPale) }
        case .flowerCrown:
            blob(Color(c.hair), [-23, -90, -22, -108, 0, -116, 22, -108, 23, -90, 0, -93]); line(.moss, 4, [-23, -97, 0, -103, 23, -97])
            for (i, x) in [-19.0, -10, 0, 10, 19].enumerated() { let y = -101 - 3.4 * (1 - abs(x) / 19); blossom(x, y, 4.6, i % 2 == 0 ? Color(hex: 0xF3E4D0) : Color(hex: 0xC98292)) }
        case .bare:
            blob(Color(c.hair), [-24, -90, -23, -108, -8, -117, 10, -117, 23, -108, 24, -90, 12, -92, 2, -88, -9, -92]); line(Color(c.hairLight), 2, [-12, -109, -2, -112, 8, -110])
        }
    }
    func spark(_ x: Double, _ y: Double, _ r: Double, _ c: Color) { blob(c, [x, y - r * 1.5, x + r * 0.3, y - r * 0.3, x + r * 1.5, y, x + r * 0.3, y + r * 0.3, x, y + r * 1.5, x - r * 0.3, y + r * 0.3, x - r * 1.5, y, x - r * 0.3, y - r * 0.3]) }
    func blossom(_ x: Double, _ y: Double, _ r: Double, _ c: Color) { for i in 0..<5 { let a = Double(i) / 5 * 2 * .pi - .pi / 2; oval(c, x + cos(a) * r * 0.55, y + sin(a) * r * 0.55, r * 0.46, r * 0.46) }; oval(.honey, x, y, r * 0.32, r * 0.32) }

    /// The Lantern Key standing on its bow, 128 units tall, teeth to the left. For small pictures `bold` thickens it and `short` takes a piece out of the shaft, from below.
    func lanternKey(_ flame: Color, shape: LanternShape = .classic, bold: Double = 1, short: Double = 0) {
        let wood = Color(hex: 0x4A2E1E), brass = Color(hex: 0xC99A50), dark = Color(hex: 0x7A5426)
        let foot = at(0, -short); foot.line(dark, 4.6 * bold, [0, -17, -6.6, -12, -6, -4, 0, -1.6, 6, -4, 6.6, -12, 0, -17]); foot.line(brass, 2.8 * bold, [0, -17, -6.6, -12, -6, -4, 0, -1.6, 6, -4, 6.6, -12, 0, -17]); foot.line(brass, 1.3 * bold, [0, -16, 0, -3])
        line(wood, 3.8 * bold, [0, -17 - short, 0.6, -52 - short / 2, 0, -86]); line(Color(hex: 0x8A5C38), 1.2 * bold, [-0.8, -20 - short, -0.2, -52 - short / 2, -0.8, -84]); line(wood, 3.8 * bold, [0, -100, 0, -125]); for y in [-18.0 - short, -41, -61, -85] where y > -86 && (short == 0 || y != -41) { line(brass, 2.4 * bold, [-2.6 * bold, y, 2.6 * bold, y]) }
        blob(Color(hex: 0x5F9A98), [0, -103, -9, -101.4, -17, -102, -22, -106, -21, -110.5, -17.5, -110, -17.4, -106.6, -11, -106, 0, -108]); blob(Color(hex: 0x8A9E58), [0, -109.6, -8, -108.4, -16.5, -112, -8, -115, 0, -113.6])
        box(brass, -20, -118.4, 20, 2.6, 0.6); poly(brass, [-19, -117, -19, -122.6, -13.5, -126.6, -8, -122.6, -8, -117]); poly(Color(hex: 0xB9603F), [-21.6, -121.6, -13.5, -129, -5.4, -121.6, -7.6, -121, -13.5, -125.6, -19.4, -121]); box(flame, -15.2, -122, 3.4, 3.4, 0.3)
        oval(brass, 0, -126, 2.8, 2.8); at(0, -93 - 9 * (0.6 + 0.4 * bold), 0.165 * (0.6 + 0.4 * bold)).handLamp(flame, shape: shape, frame: dark)
    }

    /// A hand lamp hanging from the origin, 100 units tall.
    func handLamp(_ flameColor: Color = .amber, lit: Bool = true, shape: LanternShape = .classic, frame: Color = Color(hex: 0x3A281B)) {
        if lit { glow(flameColor, 0, 56, 130, 0.65) }
        let glass = lit ? down(Color(hex: 0xFFF1CC), flameColor, 20, 96) : down(Color(hex: 0x44525A), Color(hex: 0x1F2B33), 20, 96)
        ring(frame, 6, 0, 6, 9, 9)
        switch shape {
        case .classic:
            blob(glass, [-24, 30, -34, 58, -24, 86, 24, 86, 34, 58, 24, 30]); poly(frame, [-34, 32, 0, 12, 34, 32]); box(frame, -26, 84, 52, 12, 4); line(frame, 4, [-10, 32, -14, 58, -10, 86]); line(frame, 4, [10, 32, 14, 58, 10, 86])
        case .moon:
            blob(glass, [8, 16, -26, 26, -36, 60, -14, 92, 18, 94, 32, 82, 6, 78, -6, 58, 4, 36, 26, 28]); g.stroke(Path.smooth([CGPoint(x: 8, y: 16), CGPoint(x: -26, y: 26), CGPoint(x: -36, y: 60), CGPoint(x: -14, y: 92), CGPoint(x: 18, y: 94), CGPoint(x: 32, y: 82), CGPoint(x: 6, y: 78), CGPoint(x: -6, y: 58), CGPoint(x: 4, y: 36), CGPoint(x: 26, y: 28)]), with: .color(frame), lineWidth: 5)
        case .tulip:
            blob(glass, [-26, 26, -34, 60, -18, 92, 18, 92, 34, 60, 26, 26, 13, 42, 0, 20, -13, 42]); line(frame, 4, [0, 24, 0, 60, 0, 94]); line(frame, 5, [-26, 28, -35, 60, -18, 91, 0, 95, 18, 91, 35, 60, 26, 28]); poly(frame, [-9, 14, 9, 14, 0, 26])
        case .star:
            var p = Path(); p.addLines((0..<10).map { let a = Double($0) / 10 * 2 * .pi - .pi / 2, r = $0 % 2 == 0 ? 46.0 : 24; return CGPoint(x: cos(a) * r, y: 56 + sin(a) * r) }); p.closeSubpath()
            g.fill(p, with: glass); g.stroke(p, with: .color(frame), style: StrokeStyle(lineWidth: 5, lineJoin: .round))
        }
        if lit { flame(0, 76, 22, .rust, halo: 0) }
    }

    /// Hush: a big old bell with heavy lids and a patched shawl.
    func hush(_ lids: Lids = .heavy, warm: Double = 0, sad: Bool = false, shawl: Bool = true) {
        shadow(56, 0.4)
        for x in [-18.0, 18] { oval(.brassDeep, x, -5, 13, 7) }
        ring(.brass, 6, 0, -136, 12, 13); line(.brass, 3, [0, -148, 4, -157, 11, -158])
        if warm > 0 { glow(.amber, 0, -30, 100, warm) }
        blob(across(Color(hex: 0xD9AE62), Color(hex: 0x8C6233), -50, 60), [-54, -9, -49, -24, -44, -52, -41, -86, -30, -116, -8, -126, 8, -126, 30, -116, 41, -86, 44, -52, 49, -24, 54, -9, 26, -4, -26, -4])
        blob(Color(hex: 0xF3D79A).opacity(0.45), [-33, -98, -22, -114, -14, -112, -26, -92, -30, -64, -36, -62])
        for (x, y, r) in [(24.0, -108.0, 9.0), (33, -70, 7), (-16, -120, 6), (38, -30, 6)] { oval(Color(hex: 0x6FA294).opacity(0.35), x, y, r, r * 0.7) }
        line(Color(hex: 0x6E4A24), 2.4, [-49, -22, 0, -15, 49, -22]); line(Color(hex: 0xEBCB88), 1.4, [-38, -100, 0, -94, 38, -100])
        for s in [-1.0, 1] {
            let x = 15 * s
            switch lids {
            case .shut: line(Color(hex: 0x3D2417), 2.6, [x - 8, -82, x, -77, x + 8, -82])
            case .open, .heavy:
                oval(Color(hex: 0x2B1B2E), x, -81, 8.4, 9.6); oval(Color(hex: 0xFFCF7A), x, -80, 6, 6.8); oval(Color(hex: 0x3A1C16), x, -79.4, 2.9, 3.8); oval(.white, x + 2, -82, 1.3, 1.5)
                if lids == .heavy { blob(Color(hex: 0xB78746), [x - 10, -83, x - 9, -93, x + 9, -93, x + 10, -83, x, -81]) }
            }
            line(Color(hex: 0xF4E7C8), 3, sad ? [x - 9 * s, -98, x, -97, x + 9 * s, -92] : [x - 9, -96, x, -99, x + 9, -96])
            oval(.rust.opacity(0.4), 26 * s, -70, 5, 3.4)
        }
        line(Color(hex: 0x4A2418), 2, sad ? [-6, -65, 0, -67, 6, -65] : [-6, -67, 0, -65, 6, -67])
        guard shawl else { return }
        let cloth: [Color] = [.rust, .honey, .moss, .plum, .slate, Color(hex: 0xA6705F)]
        for s in [-1.0, 1] { for i in 0..<3 { let x0 = (14 + Double(i) * 12) * s, x1 = (26 + Double(i) * 12) * s, d = Double(i) * 3
            poly(cloth[(i + (s > 0 ? 3 : 0)) % 6], [x0, -56 + d * 0.4, x1, -54 + d * 0.2, x1 + 2 * s, -24 + d, x0 + 1 * s, -18 + d]); line(Color.parchment.opacity(0.35), 0.9, [x0 + 3 * s, -46, x0 + 8 * s, -45, x1 - 1 * s, -46]); line(Color.parchment.opacity(0.35), 0.9, [x0 + 3 * s, -35, x0 + 8 * s, -34, x1 - 1 * s, -35]) } }
        blob(Color(hex: 0xA6705F), [-52, -55, -26, -60, 0, -54, 26, -60, 52, -55, 26, -51, 0, -45, -26, -51]); oval(.brass, 0, -49, 4.4, 4.4)
    }

    /// Old Tallow, keeper of dusk: a long coat, a beard, a knitted cap and a pole with a wick.
    func tallow(tin: Bool = true) {
        shadow(34)
        for x in [-8.0, 9] { blob(Color(hex: 0x3B2A24), [x - 8, -10, x + 8, -10, x + 12, 0, x - 9, 0]) }
        line(Color(hex: 0x4A3324), 3.6, [31, 0, 32, -80, 30, -168]); line(Color(hex: 0x4A3324), 3, [30, -164, 36, -176, 44, -172]); flame(30, -170, 10)
        blob(down(Color(hex: 0x6B5570), Color(hex: 0x372B45), -110, -8), [-14, -112, -26, -84, -30, -40, -34, -8, 0, -5, 34, -8, 29, -40, 26, -84, 14, -112])
        line(Color(hex: 0x2A2036), 1.6, [0, -84, 1, -50, 0, -7]); for y in [-74.0, -58, -42] { oval(.brass, 5, y, 2.2, 2.2) }
        line(Color(hex: 0x5D4A64), 11, [21, -96, 32, -80, 31, -66]); oval(Color(hex: 0xD6A27C), 31, -64, 5.5, 5.5); line(Color(hex: 0x5D4A64), 11, [-21, -96, -33, -78, -28, -64]); oval(Color(hex: 0xD6A27C), -27, -62, 5.5, 5.5)
        if tin { box(.rust, -48, -66, 26, 14, 3); box(.honey, -50, -70, 30, 6, 3); for x in [-44.0, -36, -28] { oval(Color(hex: 0xC48E50), x, -72, 5, 3) } }
        oval(Color(hex: 0xD6A27C), 0, -124, 15, 16)
        blob(Color(hex: 0xE3DCD0), [-15, -124, -17, -106, -9, -88, 2, -80, 10, -90, 17, -106, 15, -124, 7, -114, 0, -112, -7, -114]); line(Color(hex: 0xBDB3A6), 1.2, [-6, -108, -4, -98, 0, -88]); line(Color(hex: 0xBDB3A6), 1.2, [7, -108, 5, -98, 2, -89])
        for x in [-6.0, 6] { line(Color(hex: 0x3D2417), 2, [x - 3, -126, x, -128.6, x + 3, -126]); line(Color(hex: 0xE3DCD0), 2.6, [x - 4, -133, x, -135, x + 4, -133]) }; oval(Color(hex: 0xC7805F), 0, -121, 3.4, 3)
        blob(.rust, [-18, -132, -16, -148, -2, -158, 10, -156, 26, -146, 30, -134, 18, -143, 18, -132, 0, -137]); box(Color(hex: 0xE0C9A2), -18, -138, 36, 7, 3.5); oval(Color(hex: 0xE0C9A2), 30, -132, 4.5, 4.5)
    }

    /// Nib, a moth around a live coal. Drawn about its middle, 60 units wide.
    func nib(_ mood: SpeakerMood = .calm) {
        glow(.amber, 0, 12, 46, 0.5)
        for s in [-1.0, 1] {
            blob(across(Color(hex: 0xC9A98E), Color(hex: 0x7C5F62), 0, 34 * s), [2 * s, -4, 16 * s, -26, 34 * s, -28, 36 * s, -12, 24 * s, 2, 6 * s, 4]); blob(Color(hex: 0x9A7A74), [3 * s, 3, 20 * s, 4, 26 * s, 16, 14 * s, 20, 4 * s, 12])
            oval(Color.amberPale.opacity(0.7), 25 * s, -17, 4, 4); line(Color(hex: 0x5A4B66), 1.6, [4 * s, -22, 9 * s, -36, 17 * s, -38]); oval(Color(hex: 0xE8C08A), 17 * s, -38, 2.2, 2.2)
        }
        blob(down(Color(hex: 0xFFE3A1), .rust, -2, 28), [-9, 0, -11, 12, 0, 29, 11, 12, 9, 0]); blob(Color(hex: 0xEBD9BC), [-13, -4, -9, 6, 0, 3, 9, 6, 13, -4, 0, -10])
        oval(down(Color(hex: 0x9C8AA0), Color(hex: 0x5F5069), -28, -4), 0, -14, 13, 12)
        for s in [-1.0, 1] {
            if mood == .happy { line(Color(hex: 0x1B1220), 2.2, [6 * s - 3.4, -13, 6 * s, -17, 6 * s + 3.4, -13]) } else { oval(Color(hex: 0x1B1220), 6 * s, -14, 4.2, 5); oval(.white, 6 * s + 1.4, -16, 1.3, 1.5) }
            let lift: Double = switch mood { case .worried, .sad, .afraid: 3; case .cheeky: s > 0 ? -4 : 1; case .proud: -2.5; default: 0 }
            line(Color(hex: 0xF0E2CC), 2, [2.5 * s, -21 - lift, 6 * s, -23, 10 * s, -21 + lift * 0.6])
        }
    }

    /// A shadow that has got up and wandered off.
    func gloam(_ look: Double = 0, alpha: Double = 1) {
        let b = at(0, 0, 1, alpha: alpha); b.shadow(26, 0.3)
        b.blob(down(Color(hex: 0x3C3148), Color(hex: 0x17121F), -60, 0), [-20, -48, -25, -22, -17, -4, 0, -1, 17, -4, 25, -22, 20, -48])
        b.blob(Color(hex: 0x241B2E), [-33, -46, -25, -60, -7, -68, 9, -67, 26, -59, 33, -46, 0, -40]); b.line(Color(hex: 0x241B2E), 4, [2, -64, 5, -72, 11, -74])
        for x in [-8.0, 8] { b.blob(Color(hex: 0xF2D391), [x + look, -38, x + 3.6 + look, -28, x + look, -24, x - 3.6 + look, -28]) }
        b.line(Color(hex: 0x17121F), 5, [-22, -30, -31, -20, -30, -14]); b.line(Color(hex: 0x17121F), 5, [22, -30, 31, -20, 30, -14])
    }
}

/// Places. All stand on the origin too.
extension Brush {
    /// One of the four Great Lanterns, 170 units tall.
    func greatLantern(lit: Bool, stone: Color = Color(hex: 0x7F7A80)) {
        blob(down(stone, stone.opacity(0.75), -26, 2), [-46, 2, -42, -12, 42, -12, 46, 2]); blob(stone, [-32, -10, -29, -24, 29, -24, 32, -10])
        line(Color(hex: 0x6E4E2C), 13, [0, -22, 4, -46, -3, -70, 0, -88]); line(.brass, 3, [-4, -24, 0, -46, -7, -70, -4, -88])
        if lit { glow(.amber, 0, -116, 150, 0.6) }
        blob(lit ? down(Color(hex: 0xFFF4D6), .honey, -140, -90) : down(Color(hex: 0x4B5A66), Color(hex: 0x232E3A), -140, -90), [-22, -138, -30, -114, -20, -91, 20, -91, 30, -114, 22, -138])
        if lit { flame(0, -100, 20, .rust, halo: 0) }
        for x in [-24.0, -9, 9, 24] { line(Color(hex: 0x5C4226), 2.6, [x * 0.8, -138, x * 1.12, -114, x * 0.76, -91]) }; blob(Color(hex: 0x6E4E2C), [-24, -93, -20, -84, 20, -84, 24, -93])
        blob(down(Color(hex: 0x4F7C72), Color(hex: 0x24484A), -168, -134), [-37, -134, -24, -150, -6, -166, 6, -166, 24, -150, 37, -134, 0, -139]); oval(.brass, 0, -168, 4, 5)
    }
    /// A cottage under a mossy roof, 120 units wide.
    func cottage(window: Bool = false, door: Bool = false, roof: Color = .moss, wall: Color = Color(hex: 0x9C8B74)) {
        blob(down(wall, wall.opacity(0.8), -80, 0), [-44, 0, -46, -44, -36, -66, 36, -66, 46, -44, 44, 0]); box(Color(hex: 0x4A3324), -46, -5, 92, 6, 2)
        blob(down(roof, Color(hex: 0x2C4238), -112, -46), [-66, -44, -48, -66, -20, -100, 6, -112, 26, -98, 48, -68, 68, -42, 36, -50, 0, -54, -34, -50])
        for i in 0..<9 { let x = -48 + Double(i) * 12; line(Color.black.opacity(0.18), 1.6, [x - 4, -58, x, -53, x + 4, -58]) }
        box(Color(hex: 0x6A5A50), 22, -122, 13, 30, 3)
        let glass = window ? Color.amberPale : Color(hex: 0x2A3440); if window { glow(.amber, 22, -34, 44, 0.7) }
        oval(Color(hex: 0x4A3324), 22, -34, 13, 13); oval(glass, 22, -34, 10, 10); line(Color(hex: 0x4A3324), 2, [22, -44, 22, -24]); line(Color(hex: 0x4A3324), 2, [12, -34, 32, -34])
        if door { glow(.amber, -16, -20, 60, 0.6) }
        blob(door ? down(Color(hex: 0xFFE9B8), .honey, -48, 0) : .color(Color(hex: 0x5B3D2A)), [-30, 0, -30, -34, -16, -50, -2, -34, -2, 0]); if !door { oval(.brass, -7, -20, 2, 2) }
    }
    func tree(_ c: Color, trunk: Color = Color(hex: 0x3B2A24), seed: UInt64 = 1) {
        var r = SeededRandom(seed); line(trunk, 7, [0, 0, 2, -30, -1, -62]); line(trunk, 3.4, [1, -36, 12, -50, 18, -58])
        for i in 0..<9 { let a = Double(i) / 9 * 2 * .pi, k = Double(r.range(17, 25)); oval(c, cos(a) * 24, -76 + sin(a) * 19, k, k * 0.86) }; oval(c, 0, -76, 26, 24)
        for _ in 0..<12 { oval(Color.white.opacity(0.07), Double(r.range(-34, 24)), Double(r.range(-104, -70)), Double(r.range(4, 9)), Double(r.range(3, 6))) }
    }
    func pine(_ c: Color) { box(Color(hex: 0x3B2A24), -3, -16, 6, 16); for (y, w) in [(-8.0, 26.0), (-32, 21), (-56, 15)] { blob(c, [-w, y, -w * 0.45, y - 22, 0, y - 42, w * 0.45, y - 22, w, y, 0, y - 5]) } }
    /// A floating isle; the origin is the middle of its lawn.
    func isle(_ r: Double, grass: Color, rock: Color, trees: Bool = true, lamp: Bool? = nil, seed: UInt64 = 3) {
        var rnd = SeededRandom(seed)
        blob(down(rock, rock.opacity(0.35), 0, r), [-r, 0, -r * 0.72, r * 0.30, -r * 0.40, r * 0.46, -r * 0.16, r * 0.86, r * 0.10, r * 0.92, r * 0.30, r * 0.50, r * 0.74, r * 0.28, r, 0])
        blob(grass, [-r * 1.04, 0, -r * 0.6, -r * 0.13, 0, -r * 0.16, r * 0.6, -r * 0.12, r * 1.04, 0, r * 0.6, r * 0.12, 0, r * 0.15, -r * 0.6, r * 0.12])
        if trees { for x in [-0.66, -0.36, 0.52, 0.74] { at(x * r, -r * 0.05, r * 0.005 * Double(rnd.range(0.8, 1.25))).tree(grass, trunk: rock, seed: seed + UInt64(abs(x) * 100)) } }
        if let lamp { at(r * 0.06, -r * 0.08, r * 0.0052).greatLantern(lit: lamp, stone: rock) }
    }
    func cloud(_ x: Double, _ y: Double, _ r: Double, _ c: Color, seed: UInt64 = 5) {
        var rnd = SeededRandom(seed); var p = Path()
        for i in 0..<8 { let k = Double(i) / 7 - 0.5, s = r * Double(rnd.range(0.16, 0.27)) * (1.25 - abs(k)); p.addEllipse(in: CGRect(x: x + k * r * 1.7 - s, y: y - s * Double(rnd.range(0.75, 1)), width: s * 2, height: s * 1.35)) }
        g.fill(p, with: down(c, c.opacity(0.1), y - r * 0.26, y + r * 0.22))
    }
    func stars(_ n: Int, width: Double, height: Double, seed: UInt64 = 9, _ a: Double = 1) {
        var r = SeededRandom(seed)
        for _ in 0..<n { let x = Double(r.unit()) * width, y = Double(r.unit()) * height, k = Double(r.range(0.5, 1.4)); oval(Color.amberPale.opacity(a * Double(r.range(0.25, 0.9)) * (1 - y / height * 0.7)), x, y, k, k) }
    }
    /// Blades of grass along a line.
    func turf(_ c: Color, from x0: Double, to x1: Double, tall: Double = 9, seed: UInt64 = 4, _ y: (Double) -> Double) {
        var r = SeededRandom(seed), x = x0
        while x < x1 { let h = tall * Double(r.range(0.5, 1.2)), b = y(x); blob(c, [x - 1.6, b + 3, x + Double(r.range(-4, 6)), b - h, x + 1.8, b + 3]); x += Double(r.range(2.5, 6)) }
    }
}
