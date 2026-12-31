import SwiftUI

/// One picture of the storybook, painted in code. It fills whatever frame it gets: the board is 400 x 300 and the outer tenth may be cropped.
struct StoryPainting: View {
    var art: StoryArt, outfit = Outfit()
    var body: some View {
        Canvas { g, size in Self.onBoard(&g, size, CGSize(width: 400, height: 300), focus: art == .lampsOut ? 0.94 : art == .hushRemembers ? 0.16 : 0.5) { Self.paint(art, $0, outfit) } }
            .accessibilityElement().accessibilityLabel(art.caption).accessibilityAddTraits(.isImage)
    }

    static func onBoard(_ g: inout GraphicsContext, _ size: CGSize, _ board: CGSize, focus: Double = 0.5, low: Double = 0.5, _ paint: (Brush) -> Void) {
        let s = max(size.width / board.width, size.height / board.height)
        g.translateBy(x: (size.width - board.width * s) * focus, y: (size.height - board.height * s) * low); g.scaleBy(x: s, y: s)
        paint(Brush(g: g))
    }

    static func paint(_ art: StoryArt, _ b: Brush, _ outfit: Outfit) {
        switch art {
        case .twoKeepers: topStep(b, evening: true) { b.at(140, 236, 0.92).tallow(); b.at(250, 236, 0.86).hush(.open) }
        case .twoKeepersAgain: topStep(b, evening: false) { b.at(142, 236, 1, flip: true).daka(outfit, wind: 0.8); b.at(256, 236, 0.86).hush(.open); b.at(96, 112, 0.5).nib(.happy); biscuits(b.at(200, 238)) }
        case .lampsOut: hooks(b, outfit)
        case .gloamsRise: gloamsRise(b)
        case .wickSetsOut: setsOut(b, outfit)
        case .hushAtDawn: dawn(b)
        case .emptyChair: feast(b)
        case .coldWinter: winter(b)
        case .firstFlame: firstFlame(b)
        case .hushRemembers: soup(b, outfit)
        case .islesAlight: alight(b)
        }
        // Paper grain and a soft vignette tie the pictures together.
        var r = SeededRandom(UInt64(art.rawValue) + 40)
        for _ in 0..<130 { let x = Double(r.unit()) * 400, y = Double(r.unit()) * 300; b.line(Color.parchment.opacity(0.05), 0.8, [x, y, x + Double(r.range(4, 14)), y + Double(r.range(-2, 2))]) }
        b.g.fill(Path(CGRect(x: 0, y: 0, width: 400, height: 300)), with: .radialGradient(Gradient(colors: [.clear, .clear, Color(hex: 0x120F1C).opacity(0.5)]), center: CGPoint(x: 200, y: 145), startRadius: 60, endRadius: 270))
    }

    private static func sky(_ b: Brush, _ stops: [(UInt32, Double)]) {
        b.g.fill(Path(CGRect(x: 0, y: 0, width: 400, height: 300)), with: .linearGradient(Gradient(stops: stops.map { .init(color: Color(hex: $0.0), location: $0.1) }), startPoint: .zero, endPoint: CGPoint(x: 0, y: 300)))
    }
    private static func hill(_ b: Brush, _ c: UInt32, _ d: UInt32, _ v: [Double]) { b.blob(b.down(Color(hex: c), Color(hex: d), v[1] - 10, 300), [-60, 340] + v + [460, 340]) }
    private static func biscuits(_ b: Brush) { b.oval(Color(hex: 0xE8D8B8), 0, 0, 15, 4.5); for (x, y) in [(-6.0, -3.0), (3, -4), (8, -2), (-1, -7)] { b.oval(Color(hex: 0x8A5628), x, y, 5, 2.8); b.oval(Color(hex: 0xC99A58), x, y - 0.6, 3.8, 1.9) } }

    /// The top step of the Skyhearth, for the one minute at each end of the night.
    private static func topStep(_ b: Brush, evening: Bool, _ people: () -> Void) {
        sky(b, evening ? [(0x1D2445, 0), (0x4B4468, 0.36), (0xA8716A, 0.62), (0xD9A877, 0.80)] : [(0x2A3C5C, 0), (0x6B7488, 0.34), (0xCB9C86, 0.62), (0xEBCB98, 0.82)])
        b.stars(46, width: 400, height: 130, evening ? 1 : 0.5)
        b.glow(Color(hex: 0xFFE2AE), evening ? 60 : 340, 205, 170, 0.8)
        for (i, x) in [30.0, 330, 180, 400].enumerated() { b.cloud(x, 172 + Double(i % 2) * 34, 95 + Double(i) * 12, Color(hex: 0xF0CDB0).opacity(0.42), seed: UInt64(i) + 2) }
        b.at(58, 150, 24).isle(1, grass: Color(hex: 0x56707A), rock: Color(hex: 0x465A66), trees: false); b.at(345, 132, 30).isle(1, grass: Color(hex: 0x5E7A7E), rock: Color(hex: 0x4C606C), trees: false)
        // Broken ring of an old arch behind the lantern.
        for s in [-1.0, 1] { b.line(Color(hex: 0x665C74), 17, [200 + 92 * s, 236, 200 + 96 * s, 150, 200 + 78 * s, 96, 200 + 40 * s, 66]); b.line(Color(hex: 0x847790), 3, [200 + 86 * s, 230, 200 + 90 * s, 150, 200 + 73 * s, 100, 200 + 38 * s, 72]) }
        b.at(200, 222, 0.98).greatLantern(lit: true, stone: Color(hex: 0x74697C))
        for i in 0..<5 { let y = 220 + Double(i) * 18, w = 150 + Double(i) * 34; b.box(b.down(Color(hex: evening ? 0x8B7A83 : 0xA3918E), Color(hex: 0x4A4056), y, y + 20), 200 - w, y, w * 2, 24, 4); b.line(Color(hex: 0xF3D6AE).opacity(0.35), 1.6, [204 - w, y + 1.5, 200, y + 1, 196 + w, y + 1.5]) }
        for (x, y) in [(96.0, 220.0), (312, 220), (70, 238), (350, 256), (140, 274)] { b.blob(.moss, [x - 9, y + 2, x - 4, y - 5, x + 5, y - 4, x + 10, y + 2]) }
        people()
    }

    /// Nine hooks on a wall. Eight caps gather dust; the ninth is out working.
    private static func hooks(_ b: Brush, _ o: Outfit) {
        sky(b, [(0x3A3340, 0), (0x57463F, 0.7), (0x3A2C2B, 1)])
        for y in 0..<9 { for x in 0..<7 { let q = Double(x) * 66 + (y % 2 == 0 ? -10 : -43), r = Double((x * 7 + y * 5) % 5) * 0.022; b.box(Color.parchment.opacity(0.035 + r), q, Double(y) * 25 - 2, 62, 21, 4) } }
        b.box(Color(hex: 0x2A3850), 292, 28, 74, 92, 6); b.stars(12, width: 1, height: 1); b.at(292, 28).stars(16, width: 74, height: 60); b.glow(.mist, 342, 52, 34, 0.5); b.oval(Color(hex: 0xE9E1CC), 342, 52, 8, 8); b.oval(Color(hex: 0x2A3850), 338.5, 50, 7, 7)
        b.line(Color(hex: 0x5A3F2C), 7, [292, 28, 329, 27, 366, 28]); b.line(Color(hex: 0x5A3F2C), 6, [292, 28, 291, 74, 292, 120]); b.line(Color(hex: 0x5A3F2C), 6, [366, 28, 367, 74, 366, 120]); b.line(Color(hex: 0x5A3F2C), 9, [286, 121, 330, 122, 372, 121]); b.line(Color(hex: 0x5A3F2C), 3, [329, 28, 329, 120]); b.line(Color(hex: 0x5A3F2C), 3, [292, 76, 366, 76])
        b.box(b.down(Color(hex: 0x7A5638), Color(hex: 0x4E3424), 136, 150), 18, 136, 364, 13, 4)
        let caps: [UInt32] = [0x76604F, 0x5E6A63, 0x6F5A66, 0x7D6B4C, 0x576270, 0x71564A, 0x66705A, 0x6A5C70]
        for i in 0..<9 {
            let x = 40 + Double(i) * 40; b.line(Color(hex: 0xB38A4C), 3, [x, 146, x, 156, x + 6, 158, x + 7, 153])
            if i == 8 { b.glow(.amber, x, 150, 24, 0.35); continue }
            b.line(Color(hex: 0x3A2A22), 3, [x - 7, 250, x - 5, 200, x - 9, 118]); b.line(Color(hex: 0x6E5433), 5, [x - 9, 120, x - 9, 115])
            b.blob(Color(hex: caps[i]), [x - 15, 178, x - 12, 160, x - 1, 154, x + 11, 160, x + 15, 178, x, 183]); b.box(Color(hex: caps[i]).opacity(0.6), x - 14, 174, 29, 6, 3); b.line(Color.parchment.opacity(0.25), 1.8, [x - 8, 159, x, 156, x + 7, 159])
        }
        b.line(Color.parchment.opacity(0.35), 0.7, [52, 150, 66, 162, 80, 150]); b.line(Color.parchment.opacity(0.35), 0.7, [212, 150, 227, 165, 240, 150]); b.line(Color.parchment.opacity(0.3), 0.6, [20, 150, 26, 166, 40, 152])
        hill(b, 0x4A382F, 0x231A1C, [-20, 250, 200, 246, 420, 250])
        for i in 0..<8 { b.line(Color.black.opacity(0.22), 1.4, [Double(i) * 60 - 20, 300, Double(i) * 46 + 32, 250]) }
        b.glow(.amber, 330, 214, 120, 0.42); b.at(330, 276, 1.02).daka(o, wave: true, staff: false, wind: 0.2); b.at(366, 236, 0.42).handLamp()
        b.box(Color(hex: 0x6A4A32), 352, 276, 32, 5, 2)
        b.at(120, 268).biscuitCrumbs()
    }

    private static func gloamsRise(_ b: Brush) {
        sky(b, [(0x10142A, 0), (0x2A2A48, 0.45), (0x574A62, 0.75), (0x6E5A64, 1)])
        b.stars(40, width: 400, height: 110, 0.6)
        // The great bell, too big for the sky.
        b.glow(Color(hex: 0x8C7FA8), 215, 84, 190, 0.45)
        b.blob(b.across(Color(hex: 0x4E4668), Color(hex: 0x1C1930), 110, 330), [98, 152, 116, 128, 126, 78, 140, 34, 176, 8, 254, 8, 290, 34, 304, 78, 314, 128, 332, 152, 270, 164, 160, 164])
        b.ring(Color(hex: 0x3E3858), 9, 215, -4, 20, 16); b.line(Color(hex: 0x7E759A).opacity(0.7), 2.4, [120, 130, 215, 143, 310, 130]); b.line(Color(hex: 0x7E759A).opacity(0.4), 2, [140, 46, 215, 56, 290, 46]); b.oval(Color(hex: 0x0C0A18), 215, 153, 92, 9)
        for x in [184.0, 246] { b.glow(Color(hex: 0xF4DFA8), x, 88, 26, 0.5); b.blob(Color(hex: 0xF4DFA8), [x - 13, 88, x, 82, x + 13, 88, x, 95]) }
        for i in 0..<7 { let x = 145 + Double(i) * 23; b.line(Color(hex: 0x8C7FA8).opacity(0.2), 7, [x, 158, x + (x - 215) * 0.2, 200, x + (x - 215) * 0.5, 246]) }
        b.at(70, 196, 0.5).greatLantern(lit: false, stone: Color(hex: 0x4A4658)); b.at(334, 190, 0.46).greatLantern(lit: false, stone: Color(hex: 0x4A4658))
        b.cloud(200, 196, 200, Color(hex: 0x6E6280).opacity(0.4)); hill(b, 0x33344A, 0x14131F, [-20, 206, 90, 196, 210, 214, 330, 194, 420, 204])
        b.at(292, 224, 0.62).cottage(roof: Color(hex: 0x3B4A4A), wall: Color(hex: 0x565064)); b.at(356, 232, 0.5).cottage(roof: Color(hex: 0x4A3F52), wall: Color(hex: 0x4E4A5C))
        hill(b, 0x26283A, 0x0E0D17, [-20, 246, 110, 232, 240, 250, 420, 236])
        // They peel off the ground they used to lie on.
        for (x, y, s, l, t) in [(64.0, 262.0, 0.82, 3.0, -4.0), (138, 250, 0.6, -2, 3), (206, 274, 1.0, 2, 0), (284, 262, 0.72, -3, 5)] {
            b.blob(Color(hex: 0x0B0A14).opacity(0.75), [x - 10 * s, y, x + 50 * s, y - 3, x + 96 * s, y + 10, x + 44 * s, y + 12]); b.at(x, y, s, turn: t).gloam(l)
        }
        for (x, y) in [(110.0, 206.0), (172, 220), (250, 208), (322, 222)] { b.at(x, y, 0.3, alpha: 0.7).gloam() }
        b.turf(Color(hex: 0x191A28), from: 0, to: 400, tall: 12) { 290 + 4 * sin($0 * 0.03) }
    }

    private static func setsOut(_ b: Brush, _ o: Outfit) {
        sky(b, [(0x0F1A30, 0), (0x213A50, 0.5), (0x3F5A62, 0.8)]); b.stars(70, width: 400, height: 170)
        b.at(300, 78, 38).isle(1, grass: Color(hex: 0x3C5A62), rock: Color(hex: 0x31485A), lamp: false); b.at(214, 48, 20).isle(1, grass: Color(hex: 0x38525E), rock: Color(hex: 0x2D4254), trees: false); b.at(366, 34, 15).isle(1, grass: Color(hex: 0x38525E), rock: Color(hex: 0x2D4254), trees: false)
        for (i, x) in [170.0, 214, 262, 310, 352, 392].enumerated() { b.at(x, 214 + Double(i % 3) * 6, 0.74 + Double(i % 2) * 0.24).tree(Color(hex: i % 2 == 0 ? 0x1F3F44 : 0x27494A), trunk: Color(hex: 0x182730), seed: UInt64(i)) }
        hill(b, 0x2A4A48, 0x10201F, [-20, 226, 120, 214, 260, 222, 420, 200])
        b.blob(Color(hex: 0x8A7552), [84, 258, 150, 250, 230, 262, 300, 238, 350, 206, 366, 206, 330, 246, 262, 288, 180, 312, 60, 310]); b.blob(Color(hex: 0xB89A68).opacity(0.5), [90, 262, 150, 256, 218, 270, 262, 272, 200, 296, 80, 300])
        b.at(86, 262, 1.7).cottage(window: true, door: true)
        b.glow(.amber, 120, 262, 130, 0.45)
        b.at(214, 280, 1.06).daka(o); b.at(258, 176, 0.5).nib(.worried)
        for (x, y) in [(312.0, 256.0), (344, 270), (20, 282), (290, 288)] { b.at(x, y).blossom(0, -8, 7, Color(hex: 0xA8909A)); b.line(.moss, 1.4, [x, y - 6, x, y + 5]) }
        b.turf(Color(hex: 0x1C3533), from: 270, to: 400, tall: 14) { 296 - ($0 - 270) * 0.12 }; b.turf(Color(hex: 0x1C3533), from: 0, to: 60, tall: 12) { _ in 294 }
    }

    /// Hush on the roofs, before anybody is up, asking a lamp to go to sleep.
    private static func dawn(_ b: Brush) {
        sky(b, [(0x3E4E6C, 0), (0x8A8492, 0.36), (0xD6A98E, 0.66), (0xF0D2A2, 0.9)]); b.stars(18, width: 400, height: 80, 0.6)
        b.glow(Color(hex: 0xFFEBC0), 300, 184, 190, 0.85); b.oval(Color(hex: 0xFFF3D6), 300, 188, 25, 25)
        for (i, x) in [60.0, 210, 360].enumerated() { b.cloud(x, 118 + Double(i) * 26, 100, Color(hex: 0xF6DCC4).opacity(0.5), seed: UInt64(i) + 11) }
        hill(b, 0x8A8088, 0x6A6472, [-20, 206, 100, 188, 230, 204, 420, 182])
        for (x, y, s, r) in [(40.0, 236.0, 0.7, 0x6B6A72), (330, 226, 0.62, 0x776C70), (384, 238, 0.7, 0x625F6C)] as [(Double, Double, Double, UInt32)] { b.at(x, y, s).cottage(roof: Color(hex: r), wall: Color(hex: 0x8F8280)) }
        b.cloud(210, 236, 230, Color(hex: 0xF4E3CE).opacity(0.75), seed: 21)
        // The roof they stand on.
        b.blob(b.down(Color(hex: 0x5C6B5C), Color(hex: 0x2B3A3C), 226, 300), [-30, 320, 10, 268, 110, 240, 220, 236, 330, 262, 430, 320]); for r in 0..<4 { for i in 0..<13 { let x = 8 + Double(i) * 32 + Double(r % 2) * 16, y = 252 + Double(r) * 14 + pow((x - 190) / 200, 2) * 26; b.line(Color.black.opacity(0.16), 2, [x - 12, y - 4, x, y + 5, x + 12, y - 4]) } }
        b.line(Color(hex: 0x3E2E28), 6, [288, 262, 290, 190, 282, 124]); b.line(Color(hex: 0x3E2E28), 4, [282, 128, 270, 112, 248, 116]); b.at(247, 114, 0.5).handLamp(Color(hex: 0xE8C48C), lit: false)
        for (i, y) in [106.0, 86, 64].enumerated() { b.line(Color.white.opacity(0.42 - Double(i) * 0.12), 3, [250 + Double(i) * 6, y + 16, 240 + Double(i) * 9, y + 4, 256 + Double(i) * 7, y - 8]) }
        b.line(Color(hex: 0xC79A4E), 9, [208, 178, 226, 172, 238, 158]); b.oval(.brass, 240, 155, 6, 6)
        b.at(172, 252, 1.12).hush(.shut)
        for x in [70.0, 88, 104] { b.line(Color(hex: 0x4A4654), 2.4, [x - 7, 236 - x * 0.02, x, 232, x + 7, 236 - x * 0.02]); b.oval(Color(hex: 0x4A4654), x, 235, 5, 3.6) }
    }

    /// A long table, a great many lamps, and one chair that nobody can account for.
    private static func feast(_ b: Brush) {
        sky(b, [(0x3B2B34, 0), (0x6A4A3C, 0.55), (0x3E2B2A, 1)])
        b.box(Color(hex: 0x1D2A44), 152, 28, 96, 98, 46); b.at(156, 34).stars(22, width: 88, height: 70); b.at(200, 122, 0.36, alpha: 0.75).hush(.open, sad: true)
        b.g.stroke(Path(roundedRect: CGRect(x: 152, y: 28, width: 96, height: 98), cornerRadius: 46), with: .color(Color(hex: 0x4A3022)), lineWidth: 8); b.line(Color(hex: 0x4A3022), 3, [200, 30, 200, 124]); b.line(Color(hex: 0x4A3022), 11, [144, 128, 200, 129, 256, 128])
        b.line(Color(hex: 0x2E2230), 1.6, [-10, 22, 70, 62, 150, 18]); b.line(Color(hex: 0x2E2230), 1.6, [250, 18, 330, 62, 410, 22])
        for (x, y, c) in [(22.0, 38.0, 0xD9A45A), (60, 48, 0xB4603C), (98, 45, 0x9FB08A), (134, 28, 0xD9A45A), (266, 28, 0xB48A9A), (302, 45, 0xD9A45A), (342, 48, 0xB4603C), (380, 37, 0x8FA9B0)] as [(Double, Double, UInt32)] { b.glow(Color(hex: c), x, y + 9, 36, 0.6); b.blob(Color(hex: c), [x - 9, y + 2, x - 10, y + 12, x, y + 20, x + 10, y + 12, x + 9, y + 2, x, y - 1]); b.box(Color(hex: 0x3A281B), x - 5, y - 2, 10, 4, 1) }
        func chair(_ x: Double, _ s: Double, _ c: Color) { let q = b.at(x, 252, s); for k in [-20.0, 20] { q.line(c, 6, [k, 0, k * 1.02, -60, k * 0.86, -112]) }; q.blob(c, [-22, -108, -12, -122, 0, -126, 12, -122, 22, -108, 0, -102]); for y in [-92.0, -74] { q.line(c, 6, [-18, y, 0, y - 3, 18, y]) }; q.box(c, -26, -56, 52, 8, 3) }
        for x in [52.0, 118, 282, 348] { chair(x, 0.86, Color(hex: 0x4C3428)) }
        b.glow(.amberPale, 200, 178, 96, 0.55); chair(200, 1.12, Color(hex: 0xA87642)); b.at(200, 142).blossom(0, -30, 7, Color(hex: 0xE9D9C4))
        b.blob(Color(hex: 0x7C93A0), [178, 176, 200, 171, 222, 176, 224, 206, 200, 200, 176, 206]); b.line(Color.parchment.opacity(0.5), 1.4, [180, 186, 200, 181, 221, 186])
        b.blob(b.down(Color(hex: 0xEADBC0), Color(hex: 0xA8927A), 204, 300), [-30, 230, 90, 210, 200, 206, 310, 210, 430, 230, 430, 300, 420, 330, -20, 330]); b.line(.rust.opacity(0.6), 2, [-10, 246, 90, 228, 200, 224, 310, 228, 410, 246])
        for (x, y) in [(56.0, 238.0), (126, 228), (278, 228), (346, 238)] { b.oval(Color(hex: 0xC9B79A), x, y, 23, 7); b.oval(Color(hex: 0xF5ECDA), x, y - 1.5, 20, 5.6); b.oval(Color(hex: 0x9C6A4A), x - 3, y - 3, 9, 4); b.oval(.moss, x + 7, y - 3, 5, 3) }
        b.oval(Color(hex: 0xC9B79A), 200, 232, 25, 7.6); b.oval(Color(hex: 0xF8F1E2), 200, 230, 22, 6); biscuits(b.at(200, 229, 0.8))
        for (x, y) in [(162.0, 238.0), (240, 238), (88, 250), (314, 250)] { b.glow(.amber, x, y - 26, 34, 0.55); b.box(Color(hex: 0xF0E2C6), x - 3.5, y - 20, 7, 20, 2); b.flame(x, y - 21, 8, halo: 0); b.oval(.brass, x, y, 9, 3) }
        b.blob(Color(hex: 0x8E6A4C), [12, 262, 40, 252, 66, 264, 40, 276]); b.blob(Color(hex: 0xA3543E), [330, 270, 350, 258, 372, 268, 352, 282]); for i in 0..<5 { b.oval(Color(hex: 0x74506A), 192 + Double(i % 3) * 9, 268 + Double(i / 3) * 7, 5, 5) }
    }

    private static func winter(_ b: Brush) {
        sky(b, [(0x26344E, 0), (0x51657E, 0.5), (0x93A3B2, 0.86)]); b.stars(24, width: 400, height: 90, 0.6)
        for s in [-1.0, 1] { b.blob(b.down(Color(hex: 0x4A5A74), Color(hex: 0x6E8096), 60, 250), [318 + 62 * s, 262, 318 + 64 * s, 150, 318 + 50 * s, 70, 318 + 28 * s, 52, 318 + 30 * s, 110, 318 + 36 * s, 180, 318 + 34 * s, 262]) }
        b.blob(Color(hex: 0x4A5A74), [250, 82, 318, 28, 386, 82, 352, 74, 318, 60, 284, 74]); b.glow(.amber, 318, 184, 170, 0.85); b.flame(318, 224, 60, .honey); b.blob(Color(hex: 0x3E4C66), [278, 244, 286, 226, 350, 226, 358, 244])
        for (x, y, w) in [(268.0, 118.0, 20.0), (366, 118, 20), (318, 38, 38)] { b.blob(Color(hex: 0xE9EEF2), [x - w, y, x - w * 0.4, y - 8, x + w * 0.5, y - 7, x + w, y, x, y + 4]) }
        hill(b, 0xBCC8D4, 0x7C8CA2, [-20, 236, 120, 226, 260, 246, 420, 238]); hill(b, 0xDDE4EA, 0x8C9BB0, [-20, 262, 140, 252, 300, 258, 420, 254])
        for i in 0..<9 { let x = 8 + Double(i) * 13, y = 274 - Double(i) * 1.6; b.oval(Color(hex: 0x8496AE), x, y + (i % 2 == 0 ? -3 : 3), 4.6, 2) }
        b.blob(b.across(.clear, Color(hex: 0xFFD79A).opacity(0.5), 160, 330), [170, 262, 250, 250, 352, 252, 300, 272])
        b.at(150, 264, 0.8, turn: 3).hush(.heavy, sad: true)
        b.blob(Color(hex: 0xEEF2F5), [120, 168, 134, 160, 150, 157, 166, 160, 178, 168, 150, 170]); b.line(Color.white.opacity(0.5), 2.4, [190, 206, 202, 200, 200, 190])
        for x in [28.0, 66] { b.at(x, 244, 0.9).pine(Color(hex: 0x4F6676)); b.at(x, 242, 0.62).g.fill(Path.smooth([CGPoint(x: -15, y: -58), CGPoint(x: 0, y: -98), CGPoint(x: 15, y: -58), CGPoint(x: 0, y: -66)]), with: .color(Color(hex: 0xE3EAF0))) }
        var r = SeededRandom(6); for _ in 0..<150 { let k = Double(r.range(0.7, 2.4)); b.oval(Color.white.opacity(Double(r.range(0.35, 0.95))), Double(r.unit()) * 400, Double(r.unit()) * 300, k, k) }
        for i in 0..<6 { let y = 60 + Double(i) * 32; b.line(Color.white.opacity(0.13), 2, [-10, y, 90, y - 12, 190, y + 8, 290, y - 6]) }
    }

    /// Held a moment too long.
    private static func firstFlame(_ b: Brush) {
        sky(b, [(0x0C0A18, 0), (0x1E1930, 0.6), (0x0E0B18, 1)])
        b.glow(Color(hex: 0xC9803F), 200, 176, 230, 0.5)
        for i in 0..<9 { let a = Double(i) / 9 * .pi * 2 + 0.2; b.line(Color(hex: 0x4E4468).opacity(0.5), 13, [200 + cos(a) * 150, 160 + sin(a) * 118, 200 + cos(a + 0.35) * 190, 160 + sin(a + 0.35) * 150, 200 + cos(a + 0.5) * 250, 160 + sin(a + 0.5) * 200]) }
        b.at(200, 316, 2.1).hush(.shut, warm: 0.4, sad: true, shawl: false)
        // Both arms of the shawl close around the light.
        b.glow(.amberPale, 200, 226, 92, 1); b.flame(200, 250, 34, .honey)
        for s in [-1.0, 1] {
            b.blob(b.down(Color(hex: 0x9A5A44), Color(hex: 0x4A2C33), 190, 300), [200 + 112 * s, 200, 200 + 86 * s, 188, 200 + 56 * s, 214, 200 + 34 * s, 236, 200 + 27 * s, 252, 200 + 44 * s, 268, 200 + 80 * s, 292, 200 + 128 * s, 300])
            b.line(Color(hex: 0xE8B074).opacity(0.8), 2.6, [200 + 88 * s, 196, 200 + 58 * s, 217, 200 + 34 * s, 239, 200 + 30 * s, 253]); for i in 0..<3 { b.poly([Color.honey, .slate, .moss][i].opacity(0.55), [200 + (72 + Double(i) * 14) * s, 226 + Double(i) * 6, 200 + (84 + Double(i) * 14) * s, 224 + Double(i) * 6, 200 + (86 + Double(i) * 14) * s, 246 + Double(i) * 8, 200 + (74 + Double(i) * 14) * s, 248 + Double(i) * 8]) }
        }
        b.line(Color(hex: 0xFFD9A0).opacity(0.8), 2, [246, 74, 240, 96, 249, 112, 243, 128])
        var r = SeededRandom(8); for _ in 0..<26 { let x = 200 + Double(r.range(-120, 120)), y = Double(r.range(20, 200)); b.oval(Color(hex: 0xFFC97A).opacity(Double(r.range(0.2, 0.8))), x, y, 1.5, 1.5) }
        for (x, y, t) in [(36.0, 84.0, 1.0), (364, 70, 1), (56, 222, 0.8), (350, 226, 0.8)] { b.at(x, y, 0.34 * t, alpha: 0.7).greatLantern(lit: false, stone: Color(hex: 0x3A3450)) }
    }

    private static func soup(_ b: Brush, _ o: Outfit) {
        sky(b, [(0x3E3440, 0), (0x71534A, 0.6), (0x4A3432, 1)])
        for x in 0..<8 { b.line(Color.black.opacity(0.12), 2, [Double(x) * 56, 0, Double(x) * 56 + 2, 220]) }
        b.box(Color(hex: 0x24344C), 42, 40, 70, 78, 8); b.at(44, 42).stars(12, width: 66, height: 60); b.glow(Color(hex: 0xE5B28A), 78, 116, 40, 0.5); b.g.stroke(Path(roundedRect: CGRect(x: 42, y: 40, width: 70, height: 78), cornerRadius: 8), with: .color(Color(hex: 0x4A3022)), lineWidth: 7); b.line(Color(hex: 0x4A3022), 3, [77, 42, 77, 116]); b.line(Color(hex: 0x4A3022), 3, [44, 78, 110, 78])
        // Hearth on the right, shelf of cups above.
        b.blob(b.down(Color(hex: 0x857468), Color(hex: 0x4C4044), 86, 250), [288, 260, 286, 104, 410, 96, 420, 260]); b.blob(Color(hex: 0x1A1216), [312, 246, 312, 164, 352, 138, 400, 160, 402, 246]); b.glow(.amber, 356, 214, 170, 0.8); b.flame(356, 238, 42, .honey); b.line(Color(hex: 0x3B2A24), 9, [322, 242, 356, 236, 390, 243])
        b.box(Color(hex: 0x5A3E2C), 150, 72, 104, 7, 2); for (i, c) in [Color.moss, .rust, .slate, .honey].enumerated() { b.box(c, 158 + Double(i) * 24, 55, 14, 17, 4); b.ring(c, 2, 174 + Double(i) * 24, 63, 3.6, 4.6) }
        b.line(.moss, 2.4, [262, 0, 268, 26, 262, 44]); for y in [10.0, 22, 34, 46] { b.oval(Color(hex: 0x7F9468), 264, y, 8, 4) }
        hill(b, 0x6A4C3C, 0x2E2124, [-20, 238, 200, 232, 420, 238]); b.oval(Color(hex: 0x8C5344), 196, 266, 176, 26); b.oval(Color(hex: 0xC29A6A).opacity(0.5), 196, 266, 150, 20); b.oval(Color(hex: 0x74443C), 196, 266, 128, 16)
        b.glow(.amberPale, 206, 214, 110, 0.3)
        b.at(214, 270, 1.08).hush(.open, warm: 0.4)
        b.blob(Color(hex: 0x7F98A2), [154, 226, 176, 200, 200, 214, 214, 222, 230, 214, 252, 200, 276, 226, 280, 268, 214, 274, 148, 268]); b.line(Color.parchment.opacity(0.55), 1.8, [158, 238, 214, 247, 272, 238]); b.line(Color.parchment.opacity(0.35), 1.6, [154, 254, 214, 262, 276, 254])
        b.blob(Color(hex: 0xE9DCC2), [192, 224, 196, 242, 214, 248, 232, 242, 236, 224]); b.oval(Color(hex: 0xC98A4A), 214, 224, 21, 5.6); b.ring(Color(hex: 0xF7EFDF), 2, 214, 224, 21.5, 6)
        for (i, x) in [205.0, 215, 225].enumerated() { b.line(Color.white.opacity(0.4), 2.4, [x, 214, x - 6, 203, x + 5, 194, x - 1, 184 - Double(i % 2) * 6]) }
        b.at(108, 276, 1.0).daka(o, staff: false, wind: 0.1); b.at(276, 142, 0.6).nib(.happy); b.at(51, 275, 1.16).lanternKey(.amber)
    }

    private static func alight(_ b: Brush) {
        sky(b, [(0x101B36, 0), (0x24406A, 0.42), (0x5C6484, 0.74), (0xA57F7C, 1)]); b.stars(130, width: 400, height: 220)
        b.line(Color.mist.opacity(0.12), 34, [-20, 60, 120, 30, 260, 70, 420, 20]); b.line(Color.mist.opacity(0.12), 18, [-20, 62, 120, 36, 260, 74, 420, 28])
        for (i, x) in [40.0, 170, 300, 390].enumerated() { b.cloud(x, 206 + Double(i % 2) * 18, 120, Color(hex: 0xB49AA8).opacity(0.45), seed: UInt64(i) + 31) }
        b.at(206, 74, 34).isle(1, grass: Color(hex: 0x6E7F98), rock: Color(hex: 0x4C5876), trees: false, lamp: true)
        b.at(322, 128, 52).isle(1, grass: Color(hex: 0x5F7F88), rock: Color(hex: 0x40566A), lamp: true, seed: 5); b.at(84, 122, 58).isle(1, grass: Color(hex: 0x4C6E74), rock: Color(hex: 0x384E62), lamp: true)
        b.line(Color(hex: 0x33485C), 2, [140, 126, 176, 112, 190, 82]); b.line(Color(hex: 0x33485C), 2, [272, 130, 244, 110, 226, 82]); for (x, y) in [(158.0, 119.0), (178, 104), (258, 118), (240, 103)] { b.flame(x, y, 4) }
        hill(b, 0x2F4F54, 0x122329, [-20, 226, 110, 206, 240, 222, 420, 204])
        b.at(318, 236, 0.86).cottage(window: true, door: true); b.at(384, 238, 0.7).cottage(window: true, roof: Color(hex: 0x6A5662)); b.at(176, 242, 0.98).greatLantern(lit: true, stone: Color(hex: 0x5F6A74))
        hill(b, 0x223E40, 0x0D1A1E, [-20, 262, 120, 246, 260, 260, 420, 244])
        // Shadows on their way back to the feet they belong to.
        b.blob(Color(hex: 0x0B1518).opacity(0.7), [52, 270, 92, 266, 130, 274, 90, 279]); b.at(46, 272, 0.78).dakaNeighbour(.rust); b.blob(Color(hex: 0x0B1518).opacity(0.7), [262, 278, 292, 274, 320, 281, 290, 286]); b.at(256, 280, 0.7).dakaNeighbour(.slate)
        b.at(128, 272, 0.5, alpha: 0.85).gloam(-3); b.at(330, 280, 0.46, alpha: 0.8).gloam(-3)
        for (x, y) in [(100.0, 240.0), (226, 206), (280, 196), (60, 214), (356, 170)] { b.glow(.amberPale, x, y, 9, 0.9); b.oval(.amberPale, x, y, 1.6, 1.6) }
        b.turf(Color(hex: 0x14282B), from: 0, to: 400, tall: 11) { 294 + 3 * sin($0 * 0.04) }
    }
}

private extension Brush {
    func biscuitCrumbs() { for (x, y) in [(0.0, 0.0), (9, 3), (-7, 5), (4, 8)] { oval(Color(hex: 0xB98C54), x, y, 2.6, 1.6) } }
    /// Somebody from the village, seen from behind, looking up.
    func dakaNeighbour(_ coat: Color) {
        shadow(24); for x in [-7.0, 7] { box(Color(hex: 0x2B2430), x - 5, -22, 10, 22, 3) }
        blob(down(coat, Color(hex: 0x2B2430), -66, -10), [-12, -66, -22, -40, -24, -14, 0, -10, 24, -14, 22, -40, 12, -66]); oval(Color(hex: 0x5A3E30), 0, -78, 16, 16); blob(coat, [-18, -78, -14, -94, 4, -100, 16, -90, 18, -78, 0, -84])
    }
}

extension StoryArt {
    /// Said by VoiceOver in place of the picture.
    var caption: String {
        switch self {
        case .twoKeepers: "Two keepers on the top step at dusk: old Tallow with a tin of biscuits, and Hush, a brass bell in a patched shawl."
        case .lampsOut: "Nine hooks on a wall. Eight dusty caps hang there. Under the ninth, Daka holds up a hand."
        case .gloamsRise: "A bell as big as the sky hangs over dark isles, and shadows get up from the ground."
        case .wickSetsOut: "Daka steps out of a small lit cottage with the Lantern Key lit. The road leads up to dark isles."
        case .hushAtDawn: "At dawn, Hush stands on a mossy roof beside a lamp that has just gone out."
        case .emptyChair: "A long table laid for a feast, with one empty chair in the middle. Hush looks in at the window."
        case .coldWinter: "Hush stands in deep snow and looks at the great warm flame of the Skyhearth."
        case .firstFlame: "In the dark, Hush holds the first flame close, with eyes shut."
        case .hushRemembers: "Hush sits by the fire in a blanket with a bowl of soup. Daka and Nib keep company."
        case .islesAlight: "Every Great Lantern burns, and small shadows walk back to their people."
        case .twoKeepersAgain: "Daka and Hush on the top step at first light, with a plate of biscuits between them."
        }
    }
}

/// A wide picture of one of the four worlds, with its own ride. The board is 400 x 170.
struct WorldPainting: View {
    var region: Int, ride = true
    var body: some View {
        let i = min(max(region, 0), RegionNames.title.count - 1)
        let spoken = ride ? "\(RegionNames.title[i]), with its ride" : RegionNames.title[i]
        Canvas { g, size in StoryPainting.onBoard(&g, size, CGSize(width: 400, height: 170), focus: ride ? 0.38 : 0.5, low: ride ? 0.92 : 0.7) { Self.paint(min(max(region, 0), 3), $0, ride) } }
            .accessibilityElement().accessibilityLabel(spoken).accessibilityAddTraits(.isImage)
    }
    private static func paint(_ r: Int, _ b: Brush, _ ride: Bool) {
        func sky(_ a: UInt32, _ m: UInt32, _ z: UInt32) { b.g.fill(Path(CGRect(x: 0, y: 0, width: 400, height: 170)), with: .linearGradient(Gradient(colors: [Color(hex: a), Color(hex: m), Color(hex: z)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: 165))) }
        func ground(_ a: UInt32, _ z: UInt32, _ v: [Double]) { b.blob(b.down(Color(hex: a), Color(hex: z), v[1], 172), [-60, 230] + v + [460, 230]) }
        switch r {
        case 0:
            sky(0x3D5560, 0x8A9A86, 0xD8BE92); b.glow(.amberPale, 300, 92, 130, 0.6)
            for i in 0..<9 { b.at(Double(i) * 50, 116, 0.8 + Double(i % 3) * 0.16).tree(Color(hex: i % 2 == 0 ? 0x57725E : 0x6A7E60), trunk: Color(hex: 0x4A4A40), seed: UInt64(i) + 3) }
            ground(0x6F8458, 0x344A3A, [-20, 118, 110, 106, 250, 120, 420, 104]); b.at(70, 128, 0.62).cottage(window: true); b.at(142, 122, 0.5).cottage(window: true, roof: Color(hex: 0x8A5E48)); b.at(334, 120, 0.5).greatLantern(lit: true)
            b.blob(Color(hex: 0xB59A6A), [40, 176, 130, 140, 236, 146, 300, 126, 326, 120, 332, 124, 296, 142, 280, 176]); b.turf(Color(hex: 0x3E573E), from: 0, to: 400) { 168 - 5 * sin($0 * 0.02) }
        case 1:
            sky(0x15182E, 0x3A3354, 0x7A5668)
            let signs: [UInt32] = [0xC98A5A, 0x6FA3A0, 0xB5708A, 0xD9A45A]; var rnd = SeededRandom(12)
            for i in 0..<13 { let x = Double(i) * 32 - 6, h = Double(rnd.range(58, 132)); b.box(b.down(Color(hex: i % 2 == 0 ? 0x2B2C48 : 0x35304E), Color(hex: 0x1C1C30), 150 - h, 150), x, 150 - h, 30, h, 3); for k in 0..<Int(h / 13) { for q in 0..<3 where rnd.unit() > 0.45 { b.box(Color.honey.opacity(0.55), x + 5 + Double(q) * 8, 156 - h + Double(k) * 13, 4, 5, 1) } }
                if i % 2 == 1 { let c = Color(hex: signs[i / 2 % 4]); b.glow(c, x + 15, 128 - h * 0.35, 26, 0.6); b.g.stroke(Path(roundedRect: CGRect(x: x + 8, y: 112 - h * 0.35, width: 14, height: 32), cornerRadius: 4), with: .color(c), lineWidth: 2.6) } }
            ground(0x3A3852, 0x17172A, [-20, 138, 130, 132, 270, 140, 420, 130]); b.line(Color(hex: 0x6FA3A0).opacity(0.8), 2.4, [-10, 156, 140, 148, 280, 158, 410, 146]); b.line(Color(hex: 0xC98A5A).opacity(0.5), 2, [-10, 166, 140, 160, 280, 168, 410, 158])
        case 2:
            sky(0x4C6476, 0x93A6A6, 0xE0C49C); for (i, x) in [40.0, 170, 330].enumerated() { b.cloud(x, 48 + Double(i) * 18, 90, Color(hex: 0xF0E2CC).opacity(0.6), seed: UInt64(i) + 7) }
            for (x, y, s, c) in [(92.0, 74.0, 1.0, 0xA6705F), (292, 58, 0.8, 0x7F98A2)] as [(Double, Double, Double, UInt32)] { let q = b.at(x, y, s); q.blob(b.down(Color(hex: c), Color(hex: c).opacity(0.75), -34, 6), [-54, -14, -30, -34, 14, -36, 52, -16, 30, 2, -28, 4]); for k in [-24.0, 0, 26] { q.line(Color.parchment.opacity(0.4), 1.6, [k, -32, k * 1.3, -14, k, 2]) }; q.blob(Color(hex: 0x6B4A34), [-30, 16, 30, 16, 22, 34, -20, 34]); q.line(Color(hex: 0x3A2A22), 1.4, [-34, 0, -26, 17]); q.line(Color(hex: 0x3A2A22), 1.4, [34, -2, 26, 17]); q.line(Color(hex: 0x3A2A22), 1.2, [-20, 34, -28, 70, -10, 96]) }
            ground(0x8F8068, 0x4A4540, [-20, 140, 120, 134, 260, 142, 420, 130]); for i in 0..<14 { b.line(Color.black.opacity(0.18), 1.6, [Double(i) * 32, 138, Double(i) * 34 - 14, 172]) }; b.line(Color(hex: 0x4A3A30), 6, [360, 142, 361, 100, 360, 76]); b.at(200, 142, 0.42).greatLantern(lit: true)
        default:
            sky(0x232B4C, 0x6D6A8C, 0xD6A890); b.stars(50, width: 400, height: 90); b.glow(.amberPale, 262, 78, 130, 0.65)
            for i in 0..<7 { b.box(b.down(Color(hex: 0xB9BBCB), Color(hex: 0x6C6C88), 80 + Double(i) * 11, 98 + Double(i) * 11), 262 - 28 - Double(i) * 17, 80 + Double(i) * 11, 56 + Double(i) * 34, 14, 2) }
            for s in [-1.0, 1] { b.line(Color(hex: 0x8582A0), 9, [262 + 42 * s, 84, 262 + 44 * s, 46, 262 + 24 * s, 18]) }; b.flame(262, 78, 26, .honey)
            ground(0xD3DAE4, 0x7F8CA6, [-20, 142, 120, 128, 270, 146, 420, 134]); for x in [30.0, 62, 350, 382] { b.at(x, 146, 0.8).pine(Color(hex: 0x5C6C86)) }
            var rnd = SeededRandom(3); for _ in 0..<60 { b.oval(Color.white.opacity(0.7), Double(rnd.unit()) * 400, Double(rnd.unit()) * 170, 1.2, 1.2) }
        }
        if ride { b.at(150, 160, 0.66).ride(r) }
    }
}
