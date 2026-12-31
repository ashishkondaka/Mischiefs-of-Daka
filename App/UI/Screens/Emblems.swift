import SwiftUI

/// Little full-colour pictures for shelves, cards and tabs, on a 100 x 100 board.
enum Emblem: Hashable {
    case headwear(Headwear, HairColour), cut(Cut, Dye), dye(Dye), skin(SkinTone), eyes(EyeColour), hair(HairStyle, HairColour), hairColour(HairColour)
    case scarf(ScarfPattern, ScarfColour), scarfColour(ScarfColour), scarfGlow(Bool), lantern(LanternShape, FlameColour), flame(FlameColour)
    case item(KeyItem), upgrade(Upgrade), ride(Int), nib(SpeakerMood)
    case road, errand, page, heart, seed, star, tool(ToolKind)
}

struct EmblemView: View {
    var emblem: Emblem, dimmed = false
    var body: some View {
        Canvas { g, size in
            let s = min(size.width, size.height) / 100
            g.translateBy(x: (size.width - 100 * s) / 2, y: (size.height - 100 * s) / 2); g.scaleBy(x: s, y: s)
            Brush(g: g).emblem(emblem)
        }.saturation(dimmed ? 0.15 : 1).opacity(dimmed ? 0.42 : 1).accessibilityHidden(true)
    }
}

extension Brush {
    fileprivate func emblem(_ e: Emblem) {
        func outfit(_ f: (inout Outfit) -> Void) -> HeroPalette { var o = Outfit(); f(&o); return HeroPalette(o) }
        switch e {
        case .headwear(let h, let hair):
            let c = outfit { $0.hairColour = hair }, tall = h == .stargazer, s = tall ? 0.98 : 1.22
            let b = at(tall ? 48 : 50, tall ? 174 : 180, s); if h != .bare { b.blob(Color(c.hair), [-22, -92, -21, -80, 21, -80, 22, -92]) } else { b.oval(Color(c.skin), 0, -88, 17, 14); b.oval(Color(hex: 0x3E1F10), -7, -84, 2, 2.6); b.oval(Color(hex: 0x3E1F10), 7, -84, 2, 2.6) }
            b.headwear(h, c)
        case .cut(let k, let dye):
            let c = outfit { $0.dye = dye }, cloth = down(Color(c.cloth), Color(c.clothDark), 14, 92), trim = Color(c.trim)
            switch k {
            case .poncho: blob(Color(c.shirt), [30, 40, 28, 88, 72, 88, 70, 40]); blob(cloth, [36, 14, 16, 30, 8, 58, 28, 62, 50, 74, 72, 62, 92, 58, 84, 30, 64, 14, 50, 20]); line(trim, 4, [9, 55, 29, 58, 50, 69, 71, 58, 91, 55]); line(trim, 4, [36, 17, 50, 27, 64, 17]); line(Color(c.strap), 7, [28, 84, 72, 84], cap: .butt)
            case .jacket:
                blob(cloth, [35, 12, 13, 26, 5, 58, 18, 64, 28, 44, 25, 80, 47, 82, 47, 22, 53, 22, 53, 82, 75, 80, 72, 44, 82, 64, 95, 58, 87, 26, 65, 12, 50, 18]); blob(Color(c.shirt), [44, 22, 44, 82, 56, 82, 56, 22, 50, 19]); line(Color(c.lining), 7, [6, 58, 18, 63], cap: .butt); line(Color(c.lining), 7, [94, 58, 82, 63], cap: .butt)
                line(trim, 1.8, [42, 24, 41, 50, 41, 80]); line(trim, 1.8, [58, 24, 59, 50, 59, 80]); poly(Color(c.clothDark), [35, 12, 46, 24, 38, 34, 28, 20]); poly(Color(c.clothDark), [65, 12, 54, 24, 62, 34, 72, 20]); box(Color(c.clothDark), 62, 44, 9, 9, 1.5); box(Color(c.clothDark), 29, 44, 9, 9, 1.5); for y in [40.0, 54, 68] { oval(.brass, 60.5, y, 1.8, 1.8) }
            case .coat:
                blob(cloth, [34, 12, 12, 30, 8, 60, 22, 62, 26, 46, 22, 92, 50, 95, 78, 92, 74, 46, 78, 62, 92, 60, 88, 30, 66, 12, 50, 17]); line(trim, 3, [50, 24, 51, 60, 50, 93]); line(trim, 4, [35, 15, 50, 27, 65, 15]); for y in [40.0, 54, 68] { oval(.brass, 57, y, 3, 3) }; line(trim, 3, [24, 88, 50, 91, 76, 88])
            case .tunic:
                blob(cloth, [34, 12, 10, 28, 12, 46, 26, 46, 22, 80, 50, 84, 78, 80, 74, 46, 88, 46, 90, 28, 66, 12, 50, 17]); line(Color(c.strap), 8, [25, 58, 50, 61, 75, 58], cap: .butt); box(.brass, 44, 54, 12, 12, 3); line(trim, 4, [35, 15, 50, 27, 65, 15]); line(trim, 3, [24, 76, 50, 80, 76, 76])
            }
        case .dye(let d): let c = outfit { $0.dye = d }; bolt(Color(c.cloth), Color(c.clothDark), Color(c.trim))
        case .skin(let t): let c = outfit { $0.skin = t }; oval(down(Color(c.skin), Color(c.blush), 20, 130), 50, 50, 36, 37); oval(Color(c.blush).opacity(0.5), 28, 60, 8, 5.4); oval(Color(c.blush).opacity(0.5), 72, 60, 8, 5.4); for x in [37.0, 63] { oval(Color(hex: 0x3A281B), x, 48, 3.4, 4.6) }; line(Color(c.lip), 3, [43, 66, 50, 70, 57, 66])
        case .eyes(let k): let c = outfit { $0.eyes = k }; blob(Color(hex: 0xFFF8EA), [6, 50, 28, 24, 72, 24, 94, 50, 72, 76, 28, 76]); oval(down(Color(c.irisDeep), Color(c.iris), 26, 74), 50, 50, 23, 24); oval(Color(hex: 0x1B1220), 50, 50, 10.5, 12); oval(.white, 58, 40, 5, 6); line(Color(hex: 0x3A281B), 4.6, [6, 48, 28, 21, 72, 21, 94, 48])
        case .hair(let h, let k): let c = outfit { $0.hairColour = k }; hairdo(h, Color(c.hair), Color(c.hairDeep), Color(c.hairLight), Color(c.skin))
        case .hairColour(let k): let c = outfit { $0.hairColour = k }
            blob(down(Color(c.hair), Color(c.hairDeep), 8, 96), [34, 10, 20, 34, 30, 58, 26, 80, 48, 95, 74, 82, 70, 58, 80, 34, 64, 9]); for (i, x) in [38.0, 48, 58].enumerated() { line(Color(i == 1 ? c.hairLight : c.hairDeep), 3, [x, 16, x - 9, 36, x + 3, 60, x - 2, 84]) }; box(.rust, 32, 14, 36, 9, 4)
        case .scarf(let p, let k): let c = outfit { $0.scarfColour = k }; scarf(p, Color(c.scarf), Color(c.scarfDeep), Color(c.scarfLight))
        case .scarfColour(let k): let c = outfit { $0.scarfColour = k }; bolt(Color(c.scarf), Color(c.scarfDeep), Color(c.scarfLight))
        case .scarfGlow(let on): let c = HeroPalette(Outfit()); if on { glow(.amber, 50, 52, 52, 0.9) }; at(9, 9, 0.82).scarf(.plain, on ? Color(c.scarf) : Color(hex: 0x9A7E58), on ? Color(c.scarfDeep) : Color(hex: 0x6A5440), on ? Color(c.scarfLight) : Color(hex: 0xB79E78)); if on { for (x, y) in [(16.0, 24.0), (84, 30), (76, 84), (18, 74)] { spark(x, y, 5, .honey) } }
        case .lantern(let l, let f): at(50, 2, 0.96).handLamp(Color(HeroPalette.flame(f)), shape: l)
        case .flame(let f): flame(50, 82, 52, Color(HeroPalette.flame(f)), halo: 0.32)
        case .item(let i): item(i)
        case .upgrade(let u): upgrade(u)
        case .ride(let r): at(50, 88, 0.76).ride(r)
        case .nib(let m): at(50, 56, 1.18).nib(m)
        case .road: line(.brassDeep, 6, [30, 94, 31, 50, 30, 12]); poly(.honey, [14, 20, 70, 18, 86, 30, 70, 43, 14, 42]); line(.brassDeep, 2.4, [22, 30, 46, 29, 66, 30]); poly(Color(hex: 0xA8804C), [18, 50, 24, 48, 76, 49, 76, 70, 26, 70, 12, 60]); line(.moss, 5, [12, 95, 40, 90, 84, 95])
        case .errand: box(Color(hex: 0xF3E4C2), 14, 26, 72, 50, 4); g.stroke(Path(roundedRect: CGRect(x: 14, y: 26, width: 72, height: 50), cornerRadius: 4), with: .color(.ink), lineWidth: 4); line(.ink, 3.4, [16, 30, 50, 58, 84, 30]); oval(.rust, 50, 60, 10, 10); at(50, 60, 0.6).flame(0, 8, 14, .amberPale, halo: 0)
        case .page: at(50, 50, turn: -7).at(-50, -50).slip(2)
        case .heart: heart(50, 52, 34, .rust)
        case .seed: glimmer(50, 52, 40)
        case .star: heartStar(50, 52, 42)
        case .tool(let t): switch t { case .emberToss: upgrade(.ember); case .gustBellows: upgrade(.bellows); case .burstSeed: upgrade(.seed) }
        }
    }

    private func bolt(_ a: Color, _ b: Color, _ trim: Color) {
        blob(down(a, b, 20, 96), [14, 22, 50, 14, 86, 22, 90, 54, 84, 88, 64, 82, 50, 92, 34, 83, 16, 88, 10, 54]); for x in [32.0, 52, 71] { line(b.opacity(0.7), 3, [x, 24, x - 3, 52, x + 2, 78]) }; line(trim, 5, [15, 31, 50, 23, 85, 31])
    }
    private func hairdo(_ h: HairStyle, _ a: Color, _ d: Color, _ l: Color, _ skin: Color) {
        switch h {
        case .braids: for s in [-1.0, 1] { for i in 0..<4 { oval(i % 2 == 0 ? a : d, 50 + (31 + Double(i % 2) * 2) * s, 52 + Double(i) * 11, 8, 7.4) }; oval(.rust, 50 + 32 * s, 92, 6, 4) }
        case .bob: blob(down(a, d, 20, 90), [14, 40, 14, 80, 32, 86, 50, 78, 68, 86, 86, 80, 86, 40])
        case .coils: for i in 0..<14 { let t = Double(i) / 13 * .pi * 1.25 + .pi * 0.875; oval(i % 2 == 0 ? a : d, 50 + cos(t) * 33, 48 + sin(t) * 31, 11, 11) }
        default: blob(d, [18, 40, 20, 68, 34, 76, 66, 76, 80, 68, 82, 40])
        }
        oval(skin, 50, 58, 25, 26); for x in [40.0, 60] { oval(Color(hex: 0x3A281B), x, 60, 2.8, 3.8) }; line(Color(hex: 0x9A5A48), 2.2, [45, 72, 50, 74.5, 55, 72])
        switch h {
        case .fringe: blob(down(a, d, 10, 74), [20, 58, 17, 32, 34, 14, 66, 14, 83, 32, 80, 58, 73, 44, 65, 52, 57, 43, 48, 52, 40, 43, 31, 52, 27, 44]); line(l, 3, [32, 24, 48, 18, 64, 23])
        case .curls: for (x, y, r) in [(24.0, 42.0, 11.0), (28, 27, 12), (42, 19, 12), (58, 18, 12), (72, 27, 12), (77, 42, 11), (38, 34, 9), (52, 33, 9), (65, 36, 9)] { oval(a, x, y, r, r); ring(d, 2.4, x + 1, y, r * 0.52, r * 0.52) }
        case .braids: blob(down(a, d, 10, 70), [19, 56, 17, 32, 34, 15, 50, 20, 66, 15, 83, 32, 81, 56, 70, 38, 50, 29, 30, 38]); line(d, 2.4, [50, 18, 50, 29])
        case .bob: blob(down(a, d, 10, 80), [15, 62, 15, 32, 34, 13, 66, 13, 85, 32, 85, 62, 75, 47, 50, 45, 25, 47]); line(l, 3, [28, 26, 48, 19, 68, 25])
        case .tuft: blob(down(a, d, 4, 70), [24, 50, 20, 34, 34, 22, 36, 8, 50, 14, 62, 2, 66, 18, 80, 32, 76, 50, 66, 38, 34, 38]); line(l, 3, [42, 22, 52, 14, 60, 11])
        case .coils: for i in 0..<9 { let x = 26 + Double(i % 5) * 12, y = i < 5 ? 34.0 - 5 * sin(Double(i) / 4 * .pi) : 20.0; oval(i % 2 == 0 ? a : l.opacity(0.9), i < 5 ? x : x + 6, y, 8.4, 8.4); ring(d, 2, i < 5 ? x : x + 6, y, 4, 4) }
        }
    }
    private func scarf(_ p: ScarfPattern, _ a: Color, _ d: Color, _ l: Color) {
        let shape: [Double] = [26, 6, 60, 8, 74, 22, 66, 44, 70, 70, 82, 92, 52, 95, 44, 72, 42, 46, 30, 34, 14, 30, 14, 16]; blob(across(a, d, 20, 90), shape)
        var b = self; b.g.clip(to: Path.smooth(stride(from: 0, to: shape.count, by: 2).map { CGPoint(x: shape[$0], y: shape[$0 + 1]) }))
        switch p {
        case .banded: for i in 0..<4 { b.line(l, 6, [36, 40 + Double(i) * 16, 84, 34 + Double(i) * 17], cap: .butt) }
        case .plain: b.line(l.opacity(0.7), 3, [50, 30, 54, 60, 64, 92])
        case .dots: for i in 0..<9 { b.oval(l, 47 + Double(i % 2) * 14, 28 + Double(i) * 8, 4, 4) }
        case .zigzag: for i in 0..<3 { let y = 40 + Double(i) * 20; var z = Path(); z.addLines([CGPoint(x: 34, y: y), CGPoint(x: 45, y: y - 8), CGPoint(x: 55, y: y + 2), CGPoint(x: 66, y: y - 8), CGPoint(x: 86, y: y + 4)]); b.g.stroke(z, with: .color(l), lineWidth: 5) }
        }
        line(d, 3, [15, 20, 34, 24, 60, 20]); for x in [56.0, 64, 72, 79] { line(l, 2.6, [x, 91, x + 1, 98]) }
    }
    private func item(_ i: KeyItem) {
        glow(.amberPale, 50, 50, 50, 0.6)
        switch i {
        case .gardenShears:
            for s in [-1.0, 1] { let b = at(50, 52, flip: s < 0, turn: 0); b.blob(b.down(Color(hex: 0xE6ECEE), Color(hex: 0x8E9FA6), -46, 0), [-3, 2, -4, -22, 10, -48, 18, -24, 9, 3]); b.line(.brassDeep, 5, [2, 2, 8, 12, 12, 20]); b.line(.rust, 8, [12, 20, 20, 32, 13, 46]) }; oval(.brass, 50, 52, 6, 6); oval(.brassDeep, 50, 52, 2, 2)
        case .sunLens:
            line(Color(hex: 0x6E4A2C), 9, [56, 62, 66, 78, 74, 94]); line(.brass, 4, [54, 66, 60, 63]); for k in 0..<12 { let a = Double(k) / 12 * 2 * .pi, r = k % 2 == 0 ? 42.0 : 38; line(.brass, 4, [46 + cos(a) * 30, 40 + sin(a) * 30, 46 + cos(a) * r, 40 + sin(a) * r]) }
            oval(down(Color(hex: 0xFFF3D2), Color(hex: 0x9CC0BE), 12, 68), 46, 40, 27, 27); ring(.brass, 6, 46, 40, 28, 28); ring(.brassDeep, 1.6, 46, 40, 32, 32); line(.white.opacity(0.85), 4, [30, 38, 34, 27, 44, 21])
        case .emberCharm:
            line(.brassDeep, 3, [34, 6, 40, 20, 50, 26]); line(.brassDeep, 3, [66, 6, 60, 20, 50, 26]); blob(down(Color(hex: 0x9A5A42), Color(hex: 0x4F2C28), 26, 94), [50, 24, 74, 40, 80, 64, 66, 88, 50, 94, 34, 88, 20, 64, 26, 40]); ring(.brass, 3, 50, 62, 23, 25); flame(50, 78, 27, .amber, halo: 0.4)
        case .tuningFork:
            line(Color(hex: 0x9FB0B4), 8, [32, 6, 31, 34, 36, 52, 50, 56, 64, 52, 69, 34, 68, 6]); line(Color(hex: 0xE4ECEC), 2.4, [30, 8, 29.4, 34, 34, 50]); line(Color(hex: 0x9FB0B4), 8, [50, 56, 50, 72]); line(Color(hex: 0x6E4A2C), 11, [50, 72, 50, 92]); for s in [-1.0, 1] { line(.honey, 3, [50 + 30 * s, 12, 50 + 36 * s, 24, 50 + 30 * s, 36]); line(Color.honey.opacity(0.6), 2.4, [50 + 39 * s, 6, 50 + 46 * s, 24, 50 + 39 * s, 42]) }
        case .stormVane:
            line(.brassDeep, 5, [50, 30, 50, 94]); line(.brass, 3, [28, 62, 72, 62]); oval(.brass, 28, 62, 4, 4); oval(.brass, 72, 62, 4, 4); blob(.brassDeep, [36, 94, 44, 86, 56, 86, 64, 94]); poly(down(.brass, .brassDeep, 14, 48), [94, 30, 74, 14, 74, 24, 34, 24, 16, 12, 22, 30, 16, 48, 34, 36, 74, 36, 74, 46]); oval(.rust, 50, 30, 7, 7); line(.mist, 3, [8, 74, 24, 70, 34, 77]); line(.mist, 3, [66, 80, 82, 75, 94, 82])
        }
    }
    private func upgrade(_ u: Upgrade) {
        switch u {
        case .staff: at(31, 128, 1.12, turn: 24).lanternKey(.amber, bold: 1.35, short: 36)
        case .ember: line(.brassDeep, 4, [6, 90, 16, 70, 34, 60]); line(.brass, 3, [24, 96, 32, 82, 44, 76]); flame(60, 72, 44, .amber, halo: 0.36); oval(.rust, 22, 38, 3, 3); oval(.honey, 88, 80, 3, 3)
        case .bellows: blob(down(Color(hex: 0xA6684A), Color(hex: 0x5E3528), 14, 88), [34, 50, 48, 24, 72, 12, 86, 20, 84, 50, 86, 80, 72, 88, 48, 76]); for x in [54.0, 65, 76] { line(Color(hex: 0x3C221C), 3, [x, 22 - (x - 54) * 0.2, x - 7, 50, x, 78 + (x - 54) * 0.2]) }; line(.brass, 8, [36, 50, 22, 50]); line(Color(hex: 0x6E4A2C), 7, [82, 20, 94, 12]); line(Color(hex: 0x6E4A2C), 7, [82, 80, 94, 88]); for (y, w) in [(38.0, 10.0), (50, 14), (62, 10)] { line(Color(hex: 0x7F9CA0), 3, [16, y, 16 - w * 0.5, y - 2, 16 - w, y + 1]) }
        case .seed: oval(down(Color(hex: 0x8E7A4A), Color(hex: 0x4A4030), 36, 94), 46, 64, 30, 30); line(Color(hex: 0x3A3024), 3, [18, 60, 46, 72, 74, 60]); line(Color(hex: 0x3A3024), 3, [46, 71, 46, 93]); line(Color(hex: 0xCDB982), 3, [28, 50, 38, 42, 48, 41]); line(.moss, 5, [48, 36, 52, 20, 68, 18]); spark(76, 18, 13, .honey); oval(.amberPale, 76, 18, 4, 4)
        case .kindle: heart(50, 58, 38, Color(hex: 0x8C4A44)); flame(50, 78, 34, .amber, halo: 0.36)
        case .coat: blob(down(Color(hex: 0x4F7C7A), Color(hex: 0x2A4448), 12, 92), [34, 12, 12, 30, 10, 58, 24, 60, 24, 90, 50, 94, 76, 90, 76, 60, 90, 58, 88, 30, 66, 12, 50, 20]); for i in 0..<4 { line(Color(hex: 0xE7D6AE).opacity(0.55), 1.8, [26, 40 + Double(i) * 14, 50, 36 + Double(i) * 14, 74, 40 + Double(i) * 14]) }; line(Color(hex: 0xE7D6AE), 5, [35, 15, 50, 27, 65, 15]); heart(50, 62, 15, .rust)
        }
    }
    func heart(_ x: Double, _ y: Double, _ r: Double, _ c: Color) {
        blob(c, [x, y - r * 0.62, x + r * 0.55, y - r * 1.05, x + r * 1.12, y - r * 0.5, x + r * 0.72, y + r * 0.34, x, y + r * 1.12, x - r * 0.72, y + r * 0.34, x - r * 1.12, y - r * 0.5, x - r * 0.55, y - r * 1.05]); line(Color.parchment.opacity(0.55), r * 0.12, [x - r * 0.66, y - r * 0.1, x - r * 0.72, y - r * 0.5, x - r * 0.4, y - r * 0.7])
    }
    /// A torn slip of paper with a few written lines.
    func slip(_ seed: UInt64) {
        var r = SeededRandom(seed); blob(Color.black.opacity(0.2), [18, 14, 84, 14, 86, 94, 18, 95]); blob(down(Color(hex: 0xF8EED6), Color(hex: 0xE2CDA0), 8, 92), [15, 10, 48, 8, 82, 11, 83, 50, 81, 88, 50, 91, 16, 88, 17, 50])
        for i in 0..<6 { let y = 24 + Double(i) * 10.5, w = Double(r.range(26, 52)); line(Color(hex: 0x6A5138), 2.2, [24, y, 24 + w * 0.3, y - 1.6, 24 + w * 0.7, y + 1.4, 24 + w, y]) }; oval(.rust.opacity(0.85), 72, 78, 6, 6)
    }

    /// The four rides from the side, 120 wide, standing on the origin and going to the right.
    func ride(_ kind: Int) {
        let wood = Color(hex: 0x9C6E44), dark = Color(hex: 0x4C3424), pale = Color(hex: 0xC99C64)
        func wheel(_ x: Double, _ r: Double) { ring(dark, 5, x, -r, r - 2.5, r - 2.5); ring(pale, 1.6, x, -r, r - 5.6, r - 5.6); for i in 0..<4 { let a = Double(i) * .pi / 4 + 0.3; line(wood, 2.2, [x - cos(a) * (r - 5), -r - sin(a) * (r - 5), x + cos(a) * (r - 5), -r + sin(a) * (r - 5)]) }; oval(.brass, x, -r, 4, 4) }
        switch kind {
        case 0:
            shadow(56, 0.28); wheel(-36, 22); wheel(38, 22)
            line(wood, 6.5, [-36, -22, -14, -26, 0, -24]); line(wood, 6.5, [-14, -52, -8, -38, 0, -24]); line(wood, 7.5, [-13, -47, 8, -54, 28, -52]); line(wood, 6.5, [0, -24, 16, -38, 28, -52]); line(dark, 5.5, [38, -22, 32, -44, 26, -68, 14, -73]); line(.brass, 3, [-20, -54, -14, -52])
            blob(.rust, [-29, -56, -14, -62, 2, -57, -4, -53, -22, -52]); oval(dark, 0, -23, 5, 5); line(dark, 3, [-6, -14, 0, -23, 6, -32]); line(dark, 5, [2, -12, -12, -12]); box(b(pale, wood), 28, -80, 20, 15, 4); line(dark, 1.6, [29, -74, 47, -74]); at(47, -62, 0.24).handLamp(); blossom(33, -82, 7, Color(hex: 0xE9D9C4)); blob(.moss, [38, -80, 44, -91, 49, -84])
        case 1:
            shadow(46, 0.2); glow(Color(hex: 0x86C4BE), 0, -14, 62, 0.55); for x in [-32.0, 32] { oval(Color(hex: 0xBFEAE0).opacity(0.85), x, -20, 15, 4.4); oval(Color(hex: 0xBFEAE0).opacity(0.3), x, -10, 11, 3) }
            blob(down(Color(hex: 0x4F4A70), Color(hex: 0x2A2944), -40, -22), [-60, -40, -48, -31, 48, -31, 60, -40, 58, -31, 46, -22, -46, -22, -58, -31]); line(Color(hex: 0x8FC9C2), 2.6, [-54, -33, -44, -29, 44, -29, 54, -33]); box(Color(hex: 0xB0736C), -34, -36, 20, 5, 2); box(Color(hex: 0xB0736C), 14, -36, 20, 5, 2); oval(.honey, 0, -27, 4, 3); line(Color(hex: 0x8FC9C2).opacity(0.5), 2.4, [-74, -30, -94, -28]); line(Color(hex: 0x8FC9C2).opacity(0.35), 2, [-68, -22, -84, -20])
        case 2:
            shadow(54, 0.28); wheel(-26, 13); wheel(38, 13); blob(down(wood, dark, -40, -14), [-58, -40, -40, -34, 30, -34, 62, -46, 50, -22, 30, -14, -36, -14, -52, -24]); line(pale, 2.4, [-54, -36, -36, -30, 30, -30, 57, -42]); line(dark, 5, [-2, -34, -1, -80, 0, -126])
            blob(across(Color(hex: 0xEADBBB), Color(hex: 0xC5A67A), 0, 58), [3, -120, 34, -104, 54, -70, 50, -46, 24, -50, 3, -48]); blob(Color(hex: 0x7F98A2), [-4, -112, -30, -88, -38, -58, -18, -52, -4, -50]); for y in [-68.0, -88] { line(.rust, 2.6, [4, y, 26, y - 3, 46 - (y + 68) * -0.3, y]) }; blob(.rust, [0, -124, -18, -130, -26, -122, -12, -118]); line(dark, 1.4, [50, -48, 57, -44]); line(dark, 1.4, [-36, -56, -48, -38])
        default:
            shadow(54, 0.2); for y in [-4.0] { line(Color(hex: 0x8EA2B4), 5, [-54, y, 0, y, 40, y, 58, y - 8, 60, y - 24, 50, y - 28]) }; for x in [-36.0, -4, 28] { line(dark, 5, [x - 3, -6, x, -24]) }; blob(down(wood, dark, -34, -18), [-56, -32, 48, -34, 54, -26, 44, -20, -54, -20]); line(pale, 2.2, [-50, -29, 46, -30]); line(dark, 5, [-46, -30, -62, -58, -56, -82, -38, -84]); line(.rust, 6, [-56, -80, -46, -85, -36, -84])
            blob(Color(hex: 0x7F98A2), [-34, -34, -30, -46, 4, -48, 14, -36]); line(Color.parchment.opacity(0.7), 2, [-28, -40, -8, -43, 8, -40]); at(56, -30, 0.26).handLamp(Color(hex: 0xA9D2DC)); blob(Color(hex: 0xE6EEF3), [-70, 0, -62, -8, -50, -3, -40, 0])
        }
        func b(_ x: Color, _ y: Color) -> Paint { down(x, y, -80, -64) }
    }

    /// The coin of the isles: a seed of light that somebody dropped, with two seed leaves.
    func glimmer(_ x: Double, _ y: Double, _ r: Double) {
        glow(.amber, x, y, r * 1.25, 0.75)
        for s in [-1.0, 1] { blob(Color(hex: 0x8FA266), [x, y - r * 0.55, x + r * 0.16 * s, y - r * 1.02, x + r * 0.62 * s, y - r * 1.1, x + r * 0.5 * s, y - r * 0.74]) }
        blob(down(Color(hex: 0xFFF3CF), Color(hex: 0xD98A34), y - r * 0.6, y + r), [x, y - r * 0.72, x + r * 0.5, y - r * 0.3, x + r * 0.56, y + r * 0.3, x + r * 0.3, y + r * 0.76, x, y + r * 0.92, x - r * 0.3, y + r * 0.76, x - r * 0.56, y + r * 0.3, x - r * 0.5, y - r * 0.3])
        line(Color(hex: 0xA8602A).opacity(0.7), r * 0.07, [x + r * 0.05, y - r * 0.5, x + r * 0.24, y + r * 0.1, x + r * 0.06, y + r * 0.76]); oval(Color.white.opacity(0.9), x - r * 0.17, y - r * 0.12, r * 0.12, r * 0.24)
        edge(Color(hex: 0x5A3516).opacity(0.85), r * 0.09, [x, y - r * 0.72, x + r * 0.5, y - r * 0.3, x + r * 0.56, y + r * 0.3, x + r * 0.3, y + r * 0.76, x, y + r * 0.92, x - r * 0.3, y + r * 0.76, x - r * 0.56, y + r * 0.3, x - r * 0.5, y - r * 0.3])
    }
    func heartStar(_ x: Double, _ y: Double, _ r: Double) {
        glow(.amber, x, y, r * 1.2, 0.7); let v = (0..<10).flatMap { i -> [Double] in let a = Double(i) / 10 * 2 * .pi - .pi / 2, k = i % 2 == 0 ? r * 1.1 : r * 0.52; return [x + cos(a) * k, y + sin(a) * k] }
        blob(down(Color(hex: 0xFFF1C8), Color(hex: 0xDB9440), y - r, y + r), v); edge(Color(hex: 0x5A3516).opacity(0.85), r * 0.08, v); heart(x, y + r * 0.02, r * 0.27, .rust)
    }
}
