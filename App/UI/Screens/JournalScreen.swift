import SwiftUI

/// The journal: the main road, errands, pages out of the wind, and the four rides. It only tells; what to do next is the guide card's job.
struct JournalScreen: View {
    var log: QuestLog, rides: [JournalRide]
    var layout: ControlLayout, device: InputDevice
    @Binding var cursor: JournalCursor
    var close: () -> Void

    var body: some View {
        JournalBody(log: log, rides: rides, tall: layout.isTall, device: device, cursor: $cursor, close: close)
            .pagePlace(layout, maxWidth: 880, maxHeight: layout.isTall ? 800 : 540).readable(layout, limit: 1.24).accessibilityAction(.escape, close)
    }
}

private struct JournalBody: View {
    var log: QuestLog, rides: [JournalRide], tall: Bool, device: InputDevice
    @Binding var cursor: JournalCursor
    var close: () -> Void
    @Environment(\.ui) private var ui

    private var item: Int { min(max(cursor.item, 0), max(cursor.count(log) - 1, 0)) }
    var body: some View {
        let split = tall ? AnyLayout(VStackLayout(spacing: 9 * ui)) : AnyLayout(HStackLayout(alignment: .top, spacing: 14 * ui))
        VStack(spacing: 7) {
            HStack(spacing: 6) {
                if !tall { Text("Journal").font(Lettering.display(23 * ui)).foregroundStyle(Color.ink).fixedSize().accessibilityAddTraits(.isHeader).padding(.trailing, 4) }
                EmblemTabs(items: JournalCursor.Tab.allCases.map { .init(id: $0.rawValue, title: $0.title, emblem: [.road, .errand, .page, .ride(0)][$0.rawValue]) }, selected: cursor.tab.rawValue) { cursor.tab = JournalCursor.Tab(rawValue: $0) ?? .road }
                CloseButton(label: "Close the journal", action: close)
            }
            InkRule()
            if cursor.count(log) == 0 { empty } else {
                split {
                    PageScroll(focus: device == .touch ? nil : item) { list.padding(3) }.frame(maxWidth: tall ? .infinity : 250 * ui, maxHeight: tall ? listHeight : .infinity)
                    if !tall { Rectangle().fill(Color.inkSoft.opacity(0.3)).frame(width: 1).accessibilityHidden(true) } else { InkRule() }
                    PageScroll { detail.padding(.horizontal, 3).padding(.vertical, 2).frame(maxWidth: .infinity, alignment: .leading) }.id("\(cursor.tab)\(item)").frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            if device != .touch { KeyHints(device: device, hints: [("LB RB", "Q Tab", "Chapter"), ("D-pad", "Arrows", "Entry"), ("B", "Esc", "Close")]) }
        }.padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 14).background(ParchmentPanel(seed: 7, vines: false))
    }
    private var listHeight: CGFloat {
        switch cursor.tab { case .road: CGFloat(min(log.main.count, 4)) * 47 * ui + 10; case .errands: CGFloat(min(log.side.count, 4)) * 47 * ui + 10; case .pages: 186 * ui; case .rides: 88 * ui }
    }
    private var empty: some View {
        VStack(spacing: 8) { EmblemView(emblem: .errand).frame(width: 70 * ui, height: 70 * ui); Text("Nothing written down yet. People like to be talked to, and most of them have lost something.").font(Lettering.text(16 * ui).italic()).foregroundStyle(Color.inkSoft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }.padding(24).frame(maxWidth: 420 * ui, maxHeight: .infinity)
    }

    // MARK: Lists

    @ViewBuilder private var list: some View {
        switch cursor.tab {
        case .road: entries(log.main)
        case .errands: entries(log.side)
        case .pages:
            VStack(alignment: .leading, spacing: 6 * ui) {
                Text("\(log.pages.count) of \(MemoryPage.all.count) found, in the order they were written").font(Lettering.text(12.5 * ui, .semibold).italic()).foregroundStyle(Color.inkSoft).fixedSize(horizontal: false, vertical: true)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 46 * ui), spacing: 5)], spacing: 5) {
                    ForEach(MemoryPage.all.indices, id: \.self) { i in
                        let id = log.pages.indices.contains(i) ? log.pages[i] : nil, shape = HandCut(radius: 9, wobble: 0.8, seed: Double(i))
                        Button { cursor.item = i } label: {
                            Group { if id != nil { EmblemView(emblem: .page) } else { shape.stroke(Color.inkSoft.opacity(0.45), style: StrokeStyle(lineWidth: 1.4, dash: [4, 4])).padding(7) } }
                                .frame(height: 44 * ui).frame(maxWidth: .infinity).background { if i == item { shape.fill(Color.honey.opacity(0.5)) } }.inkOutline(shape, i == item && device != .touch).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel(id.map { MemoryPage.all[$0].title } ?? "A page still in the wind").accessibilityAddTraits(i == item ? .isSelected : []).id(i)
                    }
                }
            }
        case .rides:
            let grid = tall ? AnyLayout(HStackLayout(spacing: 6)) : AnyLayout(VStackLayout(spacing: 6))
            grid { ForEach(Array(rides.enumerated()), id: \.element.id) { i, r in
                let shape = HandCut(radius: 11, wobble: 0.9, seed: Double(i) + 1), inner = tall ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 9))
                Button { cursor.item = i } label: {
                    inner {
                        EmblemView(emblem: .ride(r.id), dimmed: !r.isOwned).frame(width: 48 * ui, height: 46 * ui)
                        Text(r.isOwned ? r.title : "Not yet").font(Lettering.text((tall ? 12 : 15) * ui, .bold)).foregroundStyle(r.isOwned ? Color.ink : .inkSoft).lineLimit(1).minimumScaleFactor(0.55).frame(maxWidth: .infinity, alignment: tall ? .center : .leading)
                    }.padding(5).frame(maxWidth: .infinity).background(shape.fill(i == item ? Color.honey.opacity(0.5) : .parchment.opacity(0.6))).inkOutline(shape, i == item && device != .touch, idle: .inkSoft.opacity(0.35)).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(r.isOwned ? r.title : "A ride you have not found, in \(r.world)").accessibilityAddTraits(i == item ? .isSelected : []).id(i)
            } }
        }
    }
    private func entries(_ all: [QuestEntry]) -> some View {
        VStack(spacing: 5 * ui) {
            ForEach(Array(all.enumerated()), id: \.element.id) { i, q in
                let shape = HandCut(radius: 11, wobble: 0.9, seed: Double(i) + 3)
                Button { cursor.item = i } label: {
                    HStack(spacing: 7) {
                        LampIcon(lit: q.isDone, frame: q.isDone ? .ink : .inkSoft).frame(width: 25 * ui, height: 25 * ui)
                        Text(q.title).font(Lettering.text(14 * ui, .bold)).foregroundStyle(q.isDone ? Color.inkSoft : .ink).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                        if !q.isDone, q.total > 1 { Text("\(q.found)/\(q.total)").font(Lettering.text(12.5 * ui, .bold)).monospacedDigit().foregroundStyle(Color.slate) }
                    }.padding(.horizontal, 7).frame(minHeight: max(42 * ui, 44)).background(shape.fill(i == item ? Color.honey.opacity(0.5) : .parchment.opacity(0.6))).inkOutline(shape, i == item && device != .touch, idle: .inkSoft.opacity(0.35)).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(q.title).accessibilityValue(q.isDone ? "Done" : "\(q.found) of \(q.total)").accessibilityAddTraits(i == item ? .isSelected : []).id(i)
            }
        }
    }

    // MARK: The page on the right

    @ViewBuilder private var detail: some View {
        switch cursor.tab {
        case .road: if log.main.indices.contains(item) { EntryPage(entry: log.main[item], picture: item) }
        case .errands: if log.side.indices.contains(item) { EntryPage(entry: log.side[item]) }
        case .pages: MemoryLeaf(page: log.pages.indices.contains(item) ? MemoryPage.all[log.pages[item]] : nil)
        case .rides: if rides.indices.contains(item) { RidePage(ride: rides[item]) }
        }
    }
}

private struct Heading: View {
    var text: String
    @Environment(\.ui) private var ui
    var body: some View { Text(text).font(Lettering.display(20 * ui)).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader) }
}
private struct Prose: View {
    var text: String, soft = false
    @Environment(\.ui) private var ui
    var body: some View { Text(text).font(Lettering.text(15 * ui)).foregroundStyle(soft ? Color.inkSoft : .ink).lineSpacing(2).fixedSize(horizontal: false, vertical: true) }
}

private struct EntryPage: View {
    var entry: QuestEntry, picture: Int?
    init(entry: QuestEntry, picture: Int? = nil) { self.entry = entry; self.picture = picture }
    @Environment(\.ui) private var ui
    var body: some View {
        VStack(alignment: .leading, spacing: 7 * ui) {
            if let picture { WorldPainting(region: picture, ride: false).frame(height: 78 * ui).clipShape(HandCut(radius: 10, wobble: 1)).overlay(HandCut(radius: 10, wobble: 1).stroke(Color.ink.opacity(0.6), lineWidth: 1.5)) }
            Heading(text: entry.title); Prose(text: entry.text)
            ForEach(Array(entry.steps.enumerated()), id: \.offset) { _, s in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Group { if s.done { GlyphIcon(glyph: .check, color: .moss) } else { Circle().stroke(Color.inkSoft, lineWidth: 1.6).padding(2) } }.frame(width: 15 * ui, height: 15 * ui).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
                    Text(s.text).font(Lettering.text(13.5 * ui, .semibold)).foregroundStyle(s.done ? Color.inkSoft : .ink).fixedSize(horizontal: false, vertical: true)
                }.accessibilityElement(children: .ignore).accessibilityLabel(s.text).accessibilityValue(s.done ? "Done" : "Still to do")
            }
            if entry.steps.isEmpty, !entry.hint.isEmpty {
                HStack(spacing: 8) { EmblemView(emblem: .road).frame(width: 24 * ui, height: 24 * ui); Text(entry.hint).font(Lettering.text(14 * ui, .bold)).foregroundStyle(Color.slate).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0); if entry.total > 1 { Text("\(entry.found) of \(entry.total)").font(Lettering.text(13 * ui, .bold)).foregroundStyle(Color.slate) } }
                    .padding(8).background(HandCut(radius: 10, wobble: 0.8).fill(Color.slate.opacity(0.12)))
            }
            if !entry.reward.isEmpty { HStack(alignment: .top, spacing: 7) { GlimmerIcon().frame(width: 15 * ui, height: 19 * ui); Text(entry.isDone ? "Given: \(entry.reward)" : "In return: \(entry.reward)").font(Lettering.text(13 * ui).italic()).foregroundStyle(Color.inkSoft).fixedSize(horizontal: false, vertical: true) } }
        }
    }
}

private struct MemoryLeaf: View {
    var page: MemoryPage?
    @Environment(\.ui) private var ui
    var body: some View {
        if let page {
            VStack(alignment: .leading, spacing: 9 * ui) {
                Text(page.title).font(Lettering.display(19 * ui)).foregroundStyle(Color(hex: 0x4A3826)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                Text(page.text).font(.custom("Noteworthy-Bold", fixedSize: 16.5 * ui)).foregroundStyle(Color(hex: 0x3D3350)).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                Text(page.hand).font(Lettering.text(13 * ui, .semibold).italic()).foregroundStyle(Color.inkSoft).frame(maxWidth: .infinity, alignment: .trailing)
            }.padding(.horizontal, 20 * ui).padding(.vertical, 16 * ui).frame(maxWidth: 460 * ui, alignment: .leading)
                .background { ZStack { HandCut(radius: 5, wobble: 2.4, seed: 8).fill(Color.black.opacity(0.22)).blur(radius: 5).offset(y: 4); HandCut(radius: 5, wobble: 2.4, seed: 8).fill(LinearGradient(colors: [Color(hex: 0xFBF4E2), Color(hex: 0xEADBB6)], startPoint: .topLeading, endPoint: .bottomTrailing)); HandCut(radius: 5, wobble: 2.4, seed: 8).stroke(Color.inkSoft.opacity(0.5), lineWidth: 1) } }
                .rotationEffect(.degrees(-1)).padding(8).frame(maxWidth: .infinity)
        } else {
            VStack(spacing: 8) { EmblemView(emblem: .page, dimmed: true).frame(width: 74 * ui, height: 74 * ui); Prose(text: "This one is still in the wind. Pages settle in corners, on ledges and behind things.", soft: true).multilineTextAlignment(.center) }.padding(20).frame(maxWidth: .infinity)
        }
    }
}

private struct RidePage: View {
    var ride: JournalRide
    @Environment(\.ui) private var ui
    private func time(_ t: Float) -> String { String(format: "%d:%04.1f", Int(t) / 60, t - Float(Int(t) / 60 * 60)) }
    var body: some View {
        VStack(alignment: .leading, spacing: 7 * ui) {
            WorldPainting(region: ride.id, ride: ride.isOwned).saturation(ride.isOwned ? 1 : 0.3).frame(height: 112 * ui).clipShape(HandCut(radius: 10, wobble: 1)).overlay(HandCut(radius: 10, wobble: 1).stroke(Color.ink.opacity(0.6), lineWidth: 1.5))
            Heading(text: ride.isOwned ? ride.title : "Something waits in \(ride.world)")
            if ride.isOwned {
                Prose(text: ride.story); Prose(text: ride.how)
                ForEach(ride.tricks, id: \.self) { t in HStack(alignment: .top, spacing: 7) { GlimmerIcon(star: true).frame(width: 17 * ui, height: 17 * ui); Text(t).font(Lettering.text(13.5 * ui, .semibold)).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true) }.accessibilityElement(children: .combine) }
                ForEach(ride.trials, id: \.name) { t in
                    HStack(spacing: 8) { GlyphIcon(glyph: .clock, color: .slate).frame(width: 19 * ui, height: 19 * ui); Text(t.name).font(Lettering.text(13.5 * ui, .bold)).foregroundStyle(Color.ink).lineLimit(2).minimumScaleFactor(0.9).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 4); Text(t.best.map(time) ?? "Not run yet").font(Lettering.text(13.5 * ui, .bold)).monospacedDigit().foregroundStyle((t.best ?? .infinity) <= t.par ? Color.moss : .ink); Text("Goal \(time(t.par))").font(Lettering.text(12 * ui)).monospacedDigit().foregroundStyle(Color.inkSoft) }
                        .lineLimit(1).padding(7).background(HandCut(radius: 9, wobble: 0.7).fill(Color.slate.opacity(0.11))).accessibilityElement(children: .combine)
                }
            } else { Prose(text: "Every world has its own way to get about. You will know this one when you see it. Walking always works too.", soft: true) }
        }
    }
}
