import SwiftUI

/// The name of the game on a board of 640 x 330: brass storybook capitals over the Lantern Key, with a flame for the dot on the second i.
struct TitleLettering: View {
    var width: CGFloat
    static let shape = 640.0 / 330
    var body: some View {
        Canvas { g, size in g.scaleBy(x: size.width / 640, y: size.width / 640); Self.paint(g) }.frame(width: width, height: width / Self.shape)
            .accessibilityElement(children: .ignore).accessibilityLabel("Mischiefs of Daka, The Lantern Isles").accessibilityAddTraits(.isHeader)
    }

    private static let board = CGSize(width: 640, height: 330), night = GraphicsContext.Shading.color(.tealNight)
    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private static func paint(_ g: GraphicsContext) {
        // One soft shadow under everything keeps it readable over any sky.
        g.drawLayer { l in l.addFilter(.blur(radius: 26)); l.fill(Path(roundedRect: CGRect(x: 112, y: 62, width: 490, height: 196), cornerRadius: 90), with: .color(.tealNight.opacity(0.42))) }
        key(g)
        var word = Array("Mischiefs"); word[5] = "\u{0131}"
        brass(g, word, size: 106, x0: 136, y: 110, leans: [-4, 3.5, -2, 4, -3, 7, -4, 3, -5], bobs: [1, -2.5, 2, -1, 2.5, -3, 1.5, -2, 2], flameAt: 5)
        vine(g)
        slipped(g)
        brass(g, Array("Daka"), size: 112, x0: 296, y: 206, leans: [-8, 5, -3.5, 8], bobs: [2, -3.5, 1.5, -2.5], flameAt: nil)
        line(g, "The Lantern Isles", Lettering.text(29, .semibold).italic(), p(360, 303))
    }

    private static func line(_ g: GraphicsContext, _ words: String, _ font: Font, _ at: CGPoint) {
        var t = g.resolve(Text(words).font(font).kerning(1.2)); t.shading = night
        for i in 0..<16 { let a = CGFloat(i) / 16 * 2 * .pi; g.draw(t, at: p(at.x + cos(a) * 3.4, at.y + sin(a) * 3.4 + 1.4)) }
        t.shading = .linearGradient(Gradient(colors: [Color(hex: 0xFFF6DE), Color(hex: 0xF2D9A0)]), startPoint: p(0, -20), endPoint: p(0, 20)); g.draw(t, at: at)
    }

    /// The Lantern Key lies under the word: its bow by the last letter, its lamp lit, and on the bit a house, a leaf and a wave stand up under the M.
    private static func key(_ g: GraphicsContext) {
        func path(_ draw: (inout Path) -> Void) -> Path { var q = Path(); draw(&q); return q }
        let wood = GraphicsContext.Shading.linearGradient(Gradient(colors: [Color(hex: 0xB98A54), Color(hex: 0x7E5636)]), startPoint: p(0, 252), endPoint: p(0, 276))
        let brass = GraphicsContext.Shading.linearGradient(Gradient(colors: [Color(hex: 0xF6DDA0), Color(hex: 0xB98440)]), startPoint: p(0, 186), endPoint: p(0, 290))
        let shaft = path { $0.move(to: p(556, 258)); $0.addCurve(to: p(36, 262), control1: p(400, 270), control2: p(200, 260)) }
        let bow = path { $0.move(to: p(556, 258)); $0.addCurve(to: p(618, 252), control1: p(570, 228), control2: p(604, 230)); $0.addCurve(to: p(556, 258), control1: p(606, 280), control2: p(572, 284)); $0.closeSubpath() }
        let house = path { $0.move(to: p(50, 258)); $0.addLine(to: p(50, 212)); $0.addLine(to: p(80, 212)); $0.addLine(to: p(80, 258)); $0.closeSubpath() }
        let roof = path { $0.move(to: p(43, 214)); $0.addLine(to: p(65, 193)); $0.addLine(to: p(87, 214)); $0.closeSubpath() }
        let leaf = path { $0.move(to: p(98, 258)); $0.addCurve(to: p(100, 208), control1: p(84, 238), control2: p(90, 222)); $0.addCurve(to: p(98, 258), control1: p(114, 222), control2: p(114, 242)); $0.closeSubpath() }
        let wave = path { $0.move(to: p(118, 258)); $0.addCurve(to: p(146, 206), control1: p(116, 230), control2: p(124, 206)); $0.addCurve(to: p(152, 226), control1: p(158, 207), control2: p(161, 222)); $0.addCurve(to: p(137, 258), control1: p(143, 219), control2: p(133, 230)); $0.closeSubpath() }
        let cage = path { $0.move(to: p(158, 246)); $0.addQuadCurve(to: p(212, 246), control: p(185, 222)); $0.addLine(to: p(212, 276)); $0.addQuadCurve(to: p(158, 276), control: p(185, 300)); $0.closeSubpath() }
        let collars = path { for (x, h) in [(CGFloat(152), CGFloat(13)), (218, 13), (330, 8), (440, 8), (552, 11)] { $0.move(to: p(x, 261 - h)); $0.addLine(to: p(x, 261 + h)) } }
        let round = { (w: CGFloat) in StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }
        g.stroke(shaft, with: night, style: round(21)); g.stroke(bow, with: night, style: round(18)); g.stroke(collars, with: night, style: round(15))
        for q in [house, roof, leaf, wave, cage] { g.stroke(q, with: night, style: round(11)); g.fill(q, with: night) }
        g.fill(Path(ellipseIn: CGRect(x: 107, y: 183, width: 156, height: 156)), with: .radialGradient(Gradient(colors: [.amberPale.opacity(0.75), .amber.opacity(0.25), .clear]), center: p(185, 261), startRadius: 0, endRadius: 78))
        g.stroke(shaft, with: wood, style: round(11)); g.stroke(bow, with: brass, style: round(8)); g.stroke(path { $0.move(to: p(560, 257)); $0.addQuadCurve(to: p(604, 253), control: p(584, 258)) }, with: brass, style: round(3.4))
        g.stroke(path { $0.move(to: p(532, 257)); $0.addCurve(to: p(236, 261), control1: p(430, 264), control2: p(320, 261)) }, with: .color(Color(hex: 0xE9C48C).opacity(0.8)), style: round(2.2))
        for q in [house, leaf, wave] { g.fill(q, with: brass) }
        g.fill(leaf, with: .color(Color(hex: 0x8FA65E).opacity(0.75))); g.fill(wave, with: .color(Color(hex: 0x6FA9A6).opacity(0.75))); g.fill(roof, with: .color(Color(hex: 0xC4683F)))
        g.fill(path { $0.addRect(CGRect(x: 59, y: 220, width: 12, height: 14)) }, with: .color(Color(hex: 0xFFF3CC))); g.stroke(path { $0.move(to: p(98, 252)); $0.addLine(to: p(100, 222)) }, with: night, style: round(2.4))
        g.fill(cage, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFF3CC), .amber]), startPoint: p(0, 236), endPoint: p(0, 288))); g.stroke(collars, with: brass, style: round(7))
        g.stroke(cage, with: .color(Color(hex: 0x9A6A34)), style: round(3.6)); g.fill(flame(p(184, 264), 0.52), with: .color(.ember))
    }

    private static func flame(_ c: CGPoint, _ k: CGFloat) -> Path {
        var f = Path(); f.move(to: p(c.x + 4 * k, c.y - 34 * k)); f.addCurve(to: p(c.x, c.y + 24 * k), control1: p(c.x + 30 * k, c.y - 4 * k), control2: p(c.x + 24 * k, c.y + 24 * k)); f.addCurve(to: p(c.x + 4 * k, c.y - 34 * k), control1: p(c.x - 27 * k, c.y + 24 * k), control2: p(c.x - 18 * k, c.y - 8 * k)); f.closeSubpath(); return f
    }

    /// A short curl by the last letter, where the old pair of vines used to sit.
    private static func vine(_ g: GraphicsContext) {
        var v = Path(); v.move(to: p(548, 78)); v.addCurve(to: p(604, 64), control1: p(566, 58), control2: p(586, 86)); v.addCurve(to: p(612, 52), control1: p(614, 54), control2: p(608, 48))
        g.stroke(v, with: night, style: StrokeStyle(lineWidth: 7, lineCap: .round)); g.stroke(v, with: .color(.amberPale), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
        var leaf = Path(); leaf.move(to: p(578, 70)); leaf.addQuadCurve(to: p(596, 54), control: p(578, 54)); leaf.addQuadCurve(to: p(578, 70), control: p(596, 72)); g.fill(leaf, with: .color(.amberPale))
    }

    /// "of" tips over, as if it had been nudged.
    private static func slipped(_ g: GraphicsContext) {
        g.drawLayer { l in
            l.translateBy(x: 236, y: 202); l.rotate(by: .degrees(-16))
            var t = l.resolve(Text("of").font(Lettering.text(44, .bold).italic()))
            t.shading = night; l.draw(t, at: p(1.4, 1.8))
            t.shading = .linearGradient(Gradient(colors: [Color(hex: 0xFFF6DE), Color(hex: 0xE2B86A)]), startPoint: p(0, -16), endPoint: p(0, 16)); l.draw(t, at: .zero)
        }
    }

    /// Brass capitals from `x0`, shrunk until they end by x 620. `flameAt` is a dotless i whose dot is a flame.
    private static func brass(_ g: GraphicsContext, _ letters: [Character], size: CGFloat, x0: CGFloat, y: CGFloat, leans: [Double], bobs: [CGFloat], flameAt: Int?) {
        func measured(_ point: CGFloat) -> [CGFloat] {
            let font = Lettering.display(point)
            return letters.enumerated().map { g.resolve(Text(String($1)).font(font)).measure(in: board).width * ($0 == 0 ? 0.88 : 0.93) }
        }
        var used = size
        var spans = measured(used)
        var total = spans.reduce(0, +)
        let room = 620 - x0
        if total > room, total > 0 {
            used *= room / total
            spans = measured(used)
            total = spans.reduce(0, +)
        }
        let font = Lettering.display(used), s = used / 188
        var spots: [(Int, Character, CGPoint, Double)] = [], x = x0
        for (i, c) in letters.enumerated() {
            let mid = x + spans[i] / 2, along = total > 0 ? (mid - (x0 + total / 2)) / (total / 2) : 0
            spots.append((i, c, p(mid, y + (i < bobs.count ? bobs[i] : 0) + along * along * 5), (i < leans.count ? leans[i] : 0) + Double(along) * 3))
            x += spans[i]
        }
        for pass in 0..<3 {
            for (i, c, at, angle) in spots {
                g.drawLayer { l in
                    l.translateBy(x: at.x, y: at.y); l.rotate(by: .degrees(angle))
                    var text = l.resolve(Text(String(c)).font(font))
                    let dot = i == flameAt ? flame(p(4 * s, -84 * s), max(0.98 * s, 0.34)) : nil
                    switch pass {
                    case 0:
                        text.shading = night
                        let edge = max(9 * s, 2.4), drop = max(14 * s, 3)
                        for n in 0..<20 { let a = CGFloat(n) / 20 * 2 * .pi; l.draw(text, at: p(cos(a) * edge, sin(a) * edge + drop * 0.25)) }
                        l.draw(text, at: p(0, drop))
                        if let dot {
                            let gx = 4 * s, gy = -84 * s, gr = max(90 * s, 16)
                            l.fill(Path(ellipseIn: CGRect(x: gx - gr, y: gy - gr, width: gr * 2, height: gr * 2)), with: .radialGradient(Gradient(colors: [.amberPale.opacity(0.8), .amber.opacity(0.2), .clear]), center: p(gx, gy), startRadius: 0, endRadius: gr))
                            l.stroke(dot, with: night, style: StrokeStyle(lineWidth: max(18 * s, 3.5), lineJoin: .round))
                        }
                    case 1:
                        text.shading = .color(Color(hex: 0xFFF8E4)); l.draw(text, at: p(-1.2 * s, -2 * s))
                    default:
                        text.shading = .linearGradient(Gradient(stops: [.init(color: Color(hex: 0xFBE9BE), location: 0), .init(color: Color(hex: 0xE9BE6E), location: 0.46), .init(color: Color(hex: 0xC98A42), location: 0.52), .init(color: Color(hex: 0xF0CB86), location: 1)]), startPoint: p(0, -62 * s), endPoint: p(0, 60 * s))
                        l.draw(text, at: .zero)
                        if let dot {
                            l.fill(dot, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFF3C8), .amber, .ember]), startPoint: p(0, -112 * s), endPoint: p(0, -60 * s)))
                            l.fill(flame(p(3 * s, -76 * s), max(0.42 * s, 0.16)), with: .color(Color(hex: 0xFFF6DC).opacity(0.9)))
                        }
                    }
                }
            }
        }
    }
}

private struct MenuList: View {
    var session: GameSession, sideways = false, columns = 1
    @Environment(\.ui) private var ui
    var body: some View {
        let stack = sideways ? AnyLayout(HStackLayout(spacing: 12 * ui)) : AnyLayout(VStackLayout(spacing: 9 * ui))
        if columns > 1 {
            LazyVGrid(columns: Array(repeating: GridItem(spacing: 10 * ui), count: columns), spacing: 10 * ui) { entries }
        } else { stack { entries } }
    }
    private var entries: some View {
        ForEach(Array(session.menu.enumerated()), id: \.element.id) { i, item in
            Button(item.title) { session.activate(item) }.buttonStyle(RibbonButton(primary: item.role == .primary, focused: session.device != .touch && session.focus == i))
        }
    }
}

struct TitleScreen: View {
    var session: GameSession, layout: ControlLayout
    @Environment(\.ui) private var ui
    private static let whispers = ["Trimming the wicks", "Planting the meadow", "Waking the acorn-folk", "Hanging the isles", "Lighting the first lamp", "Mind the Gloams"]
    var body: some View {
        let wide = !layout.isTall && layout.size.width > 540, sign = min(layout.safe.width * 0.96, layout.size.height * (layout.isTall ? 0.31 : 0.54) * TitleLettering.shape, 760)
        ZStack(alignment: .bottom) {
            TitleLettering(width: sign).position(x: layout.safe.width / 2, y: layout.safe.height * (layout.isTall ? 0.25 : 0.34))
            Group {
                if case .loading(let step) = session.screen {
                    VStack(spacing: 6 * ui) {
                        HStack(spacing: 10 * ui) { ForEach(0..<GameSession.loadSteps, id: \.self) { LampIcon(lit: $0 < step, frame: .parchmentShade).frame(width: 40 * ui, height: 40 * ui).shadow(color: .tealNight.opacity(0.7), radius: 2) } }
                        Text(Self.whispers[min(step, Self.whispers.count - 1)] + "\u{2026}").font(Lettering.text(16 * ui, .semibold).italic()).foregroundStyle(Color.parchment).inked()
                    }.accessibilityElement(children: .ignore).accessibilityLabel("Loading").accessibilityValue("\(step) of \(GameSession.loadSteps)")
                } else { MenuList(session: session, sideways: wide).frame(maxWidth: wide ? 200 * ui * CGFloat(session.menu.count) : 290 * ui).padding(.horizontal, wide ? 10 * ui : 0).padding(.bottom, layout.size.height * (layout.isTall ? 0.12 : 0.09)) }
            }
        }
        .frame(width: layout.safe.width, height: layout.safe.height).position(x: layout.safe.midX, y: layout.safe.midY)
    }
}

/// Parchment card in the middle of a dimmed world.
struct CardScreen<Content: View>: View {
    var layout: ControlLayout, width: CGFloat, title: String
    @ViewBuilder var content: Content
    @Environment(\.ui) private var ui
    var body: some View {
        VStack(spacing: 9 * ui) {
            Text(title).font(Lettering.display(28 * ui)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 24).accessibilityAddTraits(.isHeader)
            Flourish().stroke(Color.teal, style: StrokeStyle(lineWidth: 1.8, lineCap: .round)).frame(width: 150 * ui, height: 9 * ui)
            content
        }
        .padding(.horizontal, 30 * ui).padding(.vertical, 18 * ui).background(ParchmentPanel(seed: 2))
        .frame(width: min(layout.safe.width, width * ui)).position(x: layout.size.width / 2, y: layout.safe.midY)
    }
}

struct PauseScreen: View {
    var session: GameSession, layout: ControlLayout
    var body: some View { CardScreen(layout: layout, width: layout.isTall ? 350 : 560, title: "A quiet moment") { MenuList(session: session, columns: layout.isTall ? 1 : 2) } }
}

struct ConfirmScreen: View {
    var session: GameSession, layout: ControlLayout
    @Environment(\.ui) private var ui
    var body: some View {
        CardScreen(layout: layout, width: 400, title: "Begin again?") {
            Text("Your saved journey will be replaced. The lanterns you lit go dark once more.").font(Lettering.text(16 * ui)).foregroundStyle(Color.ink).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.bottom, 4)
            MenuList(session: session)
        }
    }
}

struct VictoryScreen: View {
    var session: GameSession, layout: ControlLayout
    @Environment(\.ui) private var ui
    var body: some View {
        let t = session.tally, wide = !layout.isTall && layout.size.width > 540
        CardScreen(layout: layout, width: wide ? 640 : 360, title: "The Isles are alight!") {
            Text("Every Great Lantern burns again, and the Gloams have gone quietly home.").font(Lettering.text(15.5 * ui).italic()).foregroundStyle(Color.inkSoft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Grid(horizontalSpacing: 18 * ui, verticalSpacing: 5 * ui) {
                let cells: [AnyView] = [stat("Lanterns", "\(t.lanterns) of 4") { LampIcon(lit: true) }, stat("Glimmers", "\(t.glimmers)") { GlimmerIcon() }, stat("Heart-stars", t.allStars > 0 ? "\(t.stars) of \(t.allStars)" : "\(t.stars)") { GlimmerIcon(star: true) }, stat("Time", t.time) { GlyphIcon(glyph: .clock, color: .teal) }]
                if wide { GridRow { ForEach(cells.indices, id: \.self) { cells[$0] } } } else { ForEach([0, 2], id: \.self) { r in GridRow { cells[r]; cells[r + 1] } } }
            }.padding(.vertical, 4 * ui)
            MenuList(session: session, sideways: wide)
        }
    }
    private func stat(_ name: String, _ value: String, @ViewBuilder icon: () -> some View) -> AnyView {
        AnyView(VStack(spacing: 1) {
            icon().frame(width: 34 * ui, height: 38 * ui)
            Text(value).font(Lettering.text(19 * ui, .heavy)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: true)
            Text(name).font(Lettering.text(12.5 * ui, .semibold)).foregroundStyle(Color.inkSoft)
        }.frame(maxWidth: .infinity).accessibilityElement(children: .combine))
    }
}

struct FailureScreen: View {
    var message: String, layout: ControlLayout
    @Environment(\.ui) private var ui
    var body: some View {
        CardScreen(layout: layout, width: 440, title: "The lamp won't catch") {
            Text(message).font(Lettering.text(15 * ui)).foregroundStyle(Color.ink).multilineTextAlignment(.center).lineLimit(10).fixedSize(horizontal: false, vertical: true)
        }
    }
}
