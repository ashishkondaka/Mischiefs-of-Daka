import SwiftUI

/// Something was found that deserves a stop: an item for a guardian, a ride, a page.
struct FoundCard: View {
    var item: FoundItem, layout: ControlLayout, device: InputDevice
    var close: () -> Void
    var body: some View {
        ZStack {
            Color(hex: 0x14131C).opacity(0.5).ignoresSafeArea().accessibilityHidden(true)
            FoundBody(item: item, tall: layout.isTall, device: device, close: close).frame(width: min(layout.safe.width, (layout.isTall ? 390 : 590) * layout.ui)).frame(maxHeight: layout.safe.height).position(x: layout.safe.midX, y: layout.safe.midY)
        }.readable(layout, limit: layout.isTall ? 1.36 : 1.12).accessibilityAddTraits(.isModal).accessibilityAction(.escape, close)
    }
}

private struct FoundBody: View {
    var item: FoundItem, tall: Bool, device: InputDevice, close: () -> Void
    @Environment(\.ui) private var ui
    @Environment(\.still) private var still
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var shown = false
    var body: some View {
        let stack = tall ? AnyLayout(VStackLayout(spacing: 6 * ui)) : AnyLayout(HStackLayout(spacing: 20 * ui)), up = shown || still || calm
        stack {
            ZStack { Halo(); EmblemView(emblem: item.emblem).padding(20 * ui).scaleEffect(up ? 1 : 0.6).rotationEffect(.degrees(up ? 0 : -14)) }.frame(width: 168 * ui, height: 168 * ui)
            VStack(spacing: 7 * ui) {
                Text(item.kicker).font(Lettering.text(14 * ui, .bold).italic()).foregroundStyle(Color.inkSoft)
                Text(item.title).font(Lettering.display(26 * ui)).foregroundStyle(Color.ink).multilineTextAlignment(.center).lineLimit(2).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                Text(item.text).font(Lettering.text(15.5 * ui)).foregroundStyle(Color.ink).multilineTextAlignment(.center).lineLimit(9).minimumScaleFactor(0.72).fixedSize(horizontal: false, vertical: true)
                if !item.remark.isEmpty { HStack(spacing: 8) { EmblemView(emblem: .nib(.cheeky)).frame(width: 34 * ui, height: 34 * ui); Text(item.remark).font(Lettering.text(13.5 * ui, .semibold).italic()).foregroundStyle(Color.slate).fixedSize(horizontal: false, vertical: true) }.accessibilityElement(children: .ignore).accessibilityLabel("Nib says: \(item.remark)") }
                GoButton(text: "Carry on", device: device, action: close).padding(.top, 3)
            }.frame(maxWidth: .infinity)
        }.padding(.horizontal, 26).padding(.vertical, 18).background(ParchmentPanel(seed: 14))
            .onAppear { withAnimation(.spring(duration: 0.5, bounce: 0.35)) { shown = true } }
    }
}

/// Quiet rays behind a find.
private struct Halo: View {
    var body: some View {
        Canvas { g, size in
            let b = Brush(g: g).at(size.width / 2, size.height / 2, min(size.width, size.height) / 200)
            for i in 0..<16 { let a = Double(i) / 16 * 2 * .pi, w = 0.09, r = i % 2 == 0 ? 96.0 : 78; b.poly(Color.honey.opacity(0.3), [cos(a - w) * 34, sin(a - w) * 34, cos(a - w * 0.7) * r, sin(a - w * 0.7) * r, cos(a + w * 0.7) * r, sin(a + w * 0.7) * r, cos(a + w) * 34, sin(a + w) * 34]) }
            b.glow(.amberPale, 0, 0, 84, 0.9)
        }.accessibilityHidden(true)
    }
}

private struct GoButton: View {
    var text: String, device: InputDevice, action: () -> Void
    @Environment(\.ui) private var ui
    var body: some View {
        let shape = HandCut(radius: 15, wobble: 1.1, seed: 4)
        Button(action: action) { HStack(spacing: 8) { if device != .touch { KeyCap(text: device == .pad ? "A" : "Return") }; Text(text).font(Lettering.text(17 * ui, .bold)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.7) }.padding(.horizontal, 24).frame(minWidth: 150 * ui, minHeight: 48).background(shape.fill(Color.honey)).overlay(shape.stroke(Color.ink, lineWidth: 1.8)).contentShape(Rectangle()) }.buttonStyle(.plain)
    }
}

/// A Great Lantern burns: what was done here, and where the road goes.
struct WorldCompleteCard: View {
    var summary: WorldSummary, layout: ControlLayout, device: InputDevice
    var close: () -> Void
    var body: some View {
        ZStack {
            Color(hex: 0x14131C).opacity(0.6).ignoresSafeArea().accessibilityHidden(true)
            WorldBody(s: summary, tall: layout.isTall, device: device, close: close).frame(width: min(layout.safe.width, (layout.isTall ? 460 : 700) * layout.ui)).frame(maxHeight: layout.safe.height).position(x: layout.safe.midX, y: layout.safe.midY)
        }.readable(layout, limit: layout.isTall ? 1.24 : 1.1).accessibilityAddTraits(.isModal).accessibilityAction(.escape, close)
    }
}

private struct WorldBody: View {
    var s: WorldSummary, tall: Bool, device: InputDevice, close: () -> Void
    @Environment(\.ui) private var ui
    var body: some View {
        let stack = tall ? AnyLayout(VStackLayout(spacing: 9 * ui)) : AnyLayout(HStackLayout(spacing: 18 * ui)), shape = HandCut(radius: 12, wobble: 1.4, seed: 3)
        stack {
            WorldPainting(region: s.next ?? s.region).frame(maxWidth: .infinity).frame(height: (tall ? 176 : 214) * ui).clipShape(shape).overlay(shape.stroke(Color.ink.opacity(0.7), lineWidth: 2))
                .overlay(alignment: .topLeading) { if let n = s.next { VStack(alignment: .leading, spacing: 0) { Text("Next").font(Lettering.text(13 * ui, .bold).italic()); Text(RegionNames.title[n]).font(Lettering.display(21 * ui)).lineLimit(1).minimumScaleFactor(0.6) }.foregroundStyle(Color.amberPale).inked().padding(12) } }
            VStack(spacing: 7 * ui) {
                Text("\(s.name) is alight").font(Lettering.display(23 * ui)).foregroundStyle(Color.ink).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader)
                Flourish().stroke(Color.slate, style: StrokeStyle(lineWidth: 1.8, lineCap: .round)).frame(width: 130 * ui, height: 8 * ui).accessibilityHidden(true)
                HStack(spacing: 14 * ui) { tally(.seed, "\(s.glimmers)", "Glimmers"); if s.allErrands > 0 { tally(.errand, "\(s.errands)/\(s.allErrands)", "Errands") }; if s.allPages > 0 { tally(.page, "\(s.pages)/\(s.allPages)", "Pages") } }
                Text(s.next.map { "The road goes on to \(RegionNames.title[$0]). \(RegionNames.subtitle[$0])." } ?? "There is no further to climb. Sit down a while.").font(Lettering.text(15 * ui)).foregroundStyle(Color.ink).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                GoButton(text: s.next == nil ? "Look around" : "On we go", device: device, action: close).padding(.top, 2)
            }.frame(maxWidth: .infinity)
        }.padding(.horizontal, 22).padding(.vertical, 18).background(ParchmentPanel(seed: 15, vines: false))
    }
    private func tally(_ e: Emblem, _ n: String, _ what: String) -> some View {
        VStack(spacing: 0) { EmblemView(emblem: e).frame(width: 34 * ui, height: 34 * ui); Text(n).font(Lettering.text(17 * ui, .heavy)).monospacedDigit().foregroundStyle(Color.ink); Text(what).font(Lettering.text(12 * ui, .semibold)).foregroundStyle(Color.inkSoft) }.accessibilityElement(children: .ignore).accessibilityLabel("\(what): \(n)")
    }
}

/// A passing remark from Nib. It never stops the game and takes no touches.
struct CompanionBubble: View {
    var text: String, mood: SpeakerMood, layout: ControlLayout
    var body: some View {
        BubbleBody(text: text, mood: mood).frame(maxWidth: min(layout.dialogue.width, 380 * layout.ui)).padding(.bottom, max(layout.size.height - layout.dialogue.maxY, 0)).frame(width: layout.size.width, height: layout.size.height, alignment: .bottom)
            .readable(layout, limit: 1.24).allowsHitTesting(false)
    }
}
private struct BubbleBody: View {
    var text: String, mood: SpeakerMood
    @Environment(\.ui) private var ui
    var body: some View {
        HStack(spacing: 2) {
            EmblemView(emblem: .nib(mood)).frame(width: 52 * ui, height: 52 * ui)
            Text(text).font(Lettering.text(14.5 * ui, .semibold)).foregroundStyle(Color.ink).lineLimit(4).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 20).padding(.trailing, 13).padding(.vertical, 8).background { SpeechShape().fill(Color.parchment.opacity(0.94)); SpeechShape().stroke(Color.ink.opacity(0.7), lineWidth: 1.6) }
        }.accessibilityElement(children: .ignore).accessibilityLabel("Nib says: \(text)")
    }
}
nonisolated private struct SpeechShape: Shape {
    func path(in r: CGRect) -> Path {
        let x = r.minX + 9, c = min(15, r.height / 2), m = r.midY
        var p = Path(); p.move(to: CGPoint(x: x + c, y: r.minY + 1)); p.addLine(to: CGPoint(x: r.maxX - c, y: r.minY)); p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + c), control: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX - 1, y: r.maxY - c)); p.addQuadCurve(to: CGPoint(x: r.maxX - c, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: x + c, y: r.maxY - 1)); p.addQuadCurve(to: CGPoint(x: x, y: r.maxY - c), control: CGPoint(x: x, y: r.maxY))
        p.addLine(to: CGPoint(x: x, y: min(m + 6, r.maxY - c))); p.addQuadCurve(to: CGPoint(x: r.minX, y: m), control: CGPoint(x: x - 2, y: m + 2)); p.addQuadCurve(to: CGPoint(x: x, y: max(m - 6, r.minY + c)), control: CGPoint(x: x - 2, y: m - 2)); p.addLine(to: CGPoint(x: x, y: r.minY + c)); p.addQuadCurve(to: CGPoint(x: x + c, y: r.minY + 1), control: CGPoint(x: x, y: r.minY)); p.closeSubpath(); return p
    }
}

/// What a guardian's defence still asks for. Stands where the guide card stands, which is hidden during that fight.
struct BossHint: View {
    var name: String, needs: [BossNeed], trailing = false, wide = false          // wide: low and broad, for a phone on its side
    @Environment(\.ui) private var ui
    private var missing: [BossNeed] { needs.filter { !$0.have } }
    var body: some View {
        if let first = missing.first {
            Group {
                if wide {
                    VStack(alignment: .leading, spacing: 3 * ui) {
                        HStack(spacing: 7 * ui) { items(18 * ui); Text("Cannot be hurt yet").font(Lettering.text(13.5 * ui, .heavy)).foregroundStyle(Color.amberPale).lineLimit(1).minimumScaleFactor(0.6) }
                        (Text("\(first.title). ").font(Lettering.text(12.5 * ui, .heavy)).foregroundStyle(Color.parchment) + Text(first.hint).font(Lettering.text(12.5 * ui, .semibold)).foregroundStyle(Color.parchment.opacity(0.92)))
                            .lineLimit(4).minimumScaleFactor(0.7)
                    }
                } else { VStack(alignment: .leading, spacing: 4 * ui) { words(first) } }
            }
            .padding(.horizontal, 10 * ui).padding(.vertical, 7 * ui).background(Color.tealNight.opacity(0.76), in: HandCut(radius: 11, wobble: 0.8))
            .accessibilityElement(children: .ignore).accessibilityLabel("\(name) cannot be hurt yet. Still missing: \(missing.map { "\($0.title). \($0.hint)" }.joined(separator: ". "))")
        }
    }
    @ViewBuilder private func words(_ first: BossNeed) -> some View {
        Text("\(name) cannot be hurt yet").font(Lettering.text(14 * ui, .heavy)).foregroundStyle(Color.amberPale).lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
        items(30 * ui)
        Text("Still missing: \(first.title)").font(Lettering.text(13 * ui, .bold)).foregroundStyle(Color.parchment).fixedSize(horizontal: false, vertical: true)
        Text(first.hint).font(Lettering.text(12.5 * ui, .semibold)).foregroundStyle(Color.parchment.opacity(0.9)).lineLimit(5).fixedSize(horizontal: false, vertical: true)
    }
    private func items(_ side: CGFloat) -> some View {
        HStack(spacing: side / 6) {
            ForEach(needs) { n in
                EmblemView(emblem: n.emblem, dimmed: !n.have).frame(width: side, height: side).padding(side / 10).background(Color.parchment.opacity(n.have ? 0.95 : 0.6), in: HandCut(radius: side / 4, wobble: 0.6))
                    .overlay(alignment: .bottomTrailing) { if n.have { GlyphIcon(glyph: .check, color: .moss).frame(width: side * 0.43, height: side * 0.43).background(Circle().fill(Color.parchment)).offset(x: 2, y: 2) } }
            }
        }
    }
}
