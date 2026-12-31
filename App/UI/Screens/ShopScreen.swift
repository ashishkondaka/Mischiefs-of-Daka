import SwiftUI

/// Tuppence's pack: six improvements with three levels each, paid with glimmers.
struct ShopScreen: View {
    var wares: [ShopWare], purse: Int, greeting: String
    var layout: ControlLayout, device: InputDevice
    @Binding var cursor: ShopCursor
    var buy: (String) -> Void
    var close: () -> Void

    var body: some View {
        BookPage(title: "Tuppence, Tinker", layout: layout, seed: 9, close: close) { Purse(amount: purse) } content: { ShopBody(wares: wares, purse: purse, greeting: greeting, tall: layout.isTall, detail: min(layout.safe.width, 820) * 0.42, device: device, cursor: $cursor, buy: buy) }
            .pagePlace(layout, maxWidth: 820, maxHeight: layout.isTall ? 720 : 500).readable(layout, limit: 1.24).accessibilityAction(.escape, close)
    }
}

private struct ShopBody: View {
    var wares: [ShopWare], purse: Int, greeting: String, tall: Bool, detail: CGFloat, device: InputDevice
    @Binding var cursor: ShopCursor
    var buy: (String) -> Void
    @Environment(\.ui) private var ui
    var body: some View {
        let stack = tall ? AnyLayout(VStackLayout(spacing: 10 * ui)) : AnyLayout(HStackLayout(alignment: .top, spacing: 14 * ui))
        VStack(spacing: 7 * ui) {
            HStack(spacing: 8) {
                TinkerFace().frame(width: 40 * ui, height: 40 * ui)
                Text(cursor.note ?? greeting).font(Lettering.text(13.5 * ui, .semibold).italic()).foregroundStyle(Color.ink).lineLimit(3).minimumScaleFactor(0.75).frame(maxWidth: .infinity, alignment: .leading).accessibilityLabel("Tuppence says: \(cursor.note ?? greeting)")
            }
            InkRule()
            stack {
                PageScroll(focus: device == .touch ? nil : cursor.item) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7 * ui), count: 3), spacing: 7 * ui) { ForEach(Array(wares.enumerated()), id: \.element.id) { i, w in ware(i, w).id(i) } }.padding(3)
                }.frame(maxWidth: .infinity, maxHeight: tall ? 214 * ui : .infinity).layoutPriority(tall ? 1 : 0)
                if wares.indices.contains(cursor.item) { Detail(ware: wares[cursor.item], purse: purse, device: device) { purchase() }.frame(maxWidth: tall ? .infinity : detail, maxHeight: .infinity, alignment: .top) }
            }
        }
    }
    private func purchase() { if case .buy(let id) = cursor.buy(wares[cursor.item], purse: purse) { buy(id) } }
    private func ware(_ i: Int, _ w: ShopWare) -> some View {
        let on = i == cursor.item, shape = HandCut(radius: 12, wobble: 1, seed: Double(i) + 2)
        return Button { cursor.item = i; cursor.note = nil } label: {
            VStack(spacing: 2) {
                EmblemView(emblem: w.emblem, dimmed: w.needs != nil).frame(width: 40 * ui, height: 40 * ui)
                Text(w.title).font(Lettering.text(12.5 * ui, .bold)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.6)
                HStack(spacing: 4 * ui) {
                    HStack(spacing: 1) { ForEach(w.perks.indices, id: \.self) { k in LampIcon(lit: k < w.level, frame: .inkSoft).frame(width: 12 * ui, height: 14 * ui) } }
                    if let p = w.price { HStack(spacing: 1) { GlimmerIcon().frame(width: 12 * ui, height: 15 * ui); Text("\(p)").font(Lettering.text(12.5 * ui, .heavy)).foregroundStyle(p <= purse ? Color.ink : .rust).fixedSize() } } else if w.needs != nil { LockSign().frame(width: 12 * ui, height: 15 * ui) } else { GlyphIcon(glyph: .check, color: .moss).frame(width: 14 * ui, height: 14 * ui) }
                }
            }.padding(.horizontal, 3).padding(.vertical, 5 * ui).frame(maxWidth: .infinity)
                .background { shape.fill(on ? Color.honey.opacity(0.5) : .parchment.opacity(0.7)) }.inkOutline(shape, on && device != .touch, idle: on ? .ink : .inkSoft.opacity(0.4)).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(w.title).accessibilityValue("Level \(w.level) of \(w.perks.count). " + (w.price.map { "\($0) glimmers" } ?? w.needs ?? "Finished")).accessibilityAddTraits(on ? .isSelected : [])
    }
}

private struct Detail: View {
    var ware: ShopWare, purse: Int, device: InputDevice, buy: () -> Void
    @Environment(\.ui) private var ui
    var body: some View {
        VStack(alignment: .leading, spacing: 6 * ui) {
            PageScroll {
                VStack(alignment: .leading, spacing: 5 * ui) {
                    Text(ware.title).font(Lettering.display(19 * ui)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                    Text(ware.about).font(Lettering.text(13 * ui).italic()).foregroundStyle(Color.inkSoft).fixedSize(horizontal: false, vertical: true)
                    ForEach(Array(ware.perks.enumerated()), id: \.offset) { i, perk in
                        let have = i < ware.level, next = i == ware.level && ware.needs == nil
                        HStack(spacing: 8) {
                            LampIcon(lit: have, frame: next ? .ink : .inkSoft).frame(width: 25 * ui, height: 25 * ui)
                            Text(perk).font(Lettering.text(14.5 * ui, next ? .bold : .medium)).foregroundStyle(have || next ? Color.ink : .inkSoft).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                            Text(have ? "Done" : "\(Upgrade.prices[min(i, 2)])").font(Lettering.text(12.5 * ui, .bold)).foregroundStyle(have ? Color.moss : .inkSoft)
                        }.padding(.horizontal, 6).padding(.vertical, 3 * ui).background { if next { HandCut(radius: 9, wobble: 0.7).fill(Color.honey.opacity(0.28)) } }
                            .accessibilityElement(children: .ignore).accessibilityLabel("Level \(i + 1): \(perk)").accessibilityValue(have ? "Yours" : "\(Upgrade.prices[min(i, 2)]) glimmers")
                    }
                }
            }
            let can = ware.price.map { $0 <= purse } ?? false
            Button(action: buy) {
                HStack(spacing: 7) {
                    if device != .touch, can { KeyCap(text: device == .pad ? "A" : "Return") }
                    if let p = ware.price { Text(can ? "Improve for \(p)" : "\(p - purse) glimmers short"); GlimmerIcon().frame(width: 17 * ui, height: 22 * ui) } else { Text(ware.needs ?? "As good as it gets") }
                }.font(Lettering.text(16 * ui, .bold)).foregroundStyle(can ? Color.ink : .inkSoft).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 46)
                    .background(HandCut(radius: 14, wobble: 1.1).fill(can ? Color.honey : .parchmentShade.opacity(0.7))).overlay(HandCut(radius: 14, wobble: 1.1).stroke(can ? Color.ink : .inkSoft.opacity(0.5), lineWidth: 1.6)).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(ware.price.map { can ? "Improve \(ware.title) for \($0) glimmers" : "\($0 - purse) glimmers short of \(ware.title)" } ?? (ware.needs ?? "\(ware.title), as good as it gets")).accessibilityHint(can ? "Buys the next level" : "")
        }
    }
}

/// Tuppence: goggles, a kettle for a hat, and a scarf full of pockets.
private struct TinkerFace: View {
    var body: some View {
        Canvas { g, size in
            let b = Brush(g: g).at(size.width / 2, size.height / 2, min(size.width, size.height) / 100)
            b.oval(.slate, 0, 0, 48, 48); b.blob(.rust, [-34, 40, -20, 24, 20, 24, 34, 40, 0, 48]); b.blob(Color(hex: 0x7A5A48), [-24, -2, -22, 24, 0, 34, 22, 24, 24, -2, 0, -12]); b.blob(Color(hex: 0xC8BDB4), [-28, 6, -30, -12, -14, -20, 0, -12, 14, -20, 30, -12, 28, 6, 20, -4, -20, -4])
            for s in [-1.0, 1] { b.ring(.brass, 5, 11 * s, 6, 8.5, 8.5); b.oval(Color(hex: 0xBFD4CF), 11 * s, 6, 6, 6); b.oval(.ink, 11 * s, 7, 2.6, 3) }; b.line(.brass, 4, [-3, 5, 3, 5]); b.line(.ink, 2.6, [-6, 22, 2, 25, 9, 20])
            b.blob(b.down(Color(hex: 0xA9B4B4), Color(hex: 0x5E6E72), -46, -12), [-26, -14, -24, -34, -8, -42, 8, -42, 24, -34, 26, -14]); b.line(Color(hex: 0x5E6E72), 5, [24, -24, 36, -30, 38, -38]); b.oval(.brass, 0, -44, 4, 4)
        }.accessibilityHidden(true)
    }
}
