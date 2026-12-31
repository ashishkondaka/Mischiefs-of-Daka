import SwiftUI

/// Lets the system's text size reach the storybook, within what the pages can hold.
private struct Readable: ViewModifier {
    var base: CGFloat, limit: CGFloat
    @Environment(\.dynamicTypeSize) private var size
    private var factor: CGFloat {
        switch size { case .xSmall: 0.92; case .small: 0.96; case .medium, .large: 1; case .xLarge: 1.08; case .xxLarge: 1.16; case .xxxLarge: 1.24; default: 1.36 }
    }
    func body(content: Content) -> some View { content.environment(\.ui, base * min(factor, limit)) }
}
extension ControlLayout {
    /// The scale of pages and cards: an iPad has room for bigger ones than its buttons need.
    var pageUI: CGFloat { ui * (min(size.width, size.height) > 740 ? 1.26 : 1) }
}
extension View {
    /// Sets the scale of type and parts from the layout and the player's text size.
    func readable(_ layout: ControlLayout, limit: CGFloat = 1.36) -> some View { modifier(Readable(base: layout.ui, limit: limit)) }
    func inkOutline(_ shape: HandCut, _ focused: Bool, idle: Color = .clear) -> some View { overlay { shape.stroke(focused ? Color.rust : idle, lineWidth: focused ? 3 : 1.3) } }
}

/// Scrolls when there is more than fits, follows the focus of a pad, and stands still while a picture is taken.
struct PageScroll<Content: View>: View {
    var focus: AnyHashable?
    @ViewBuilder var content: Content
    @Environment(\.still) private var still
    @Environment(\.accessibilityReduceMotion) private var calm
    init(focus: AnyHashable? = nil, @ViewBuilder content: () -> Content) { self.focus = focus; self.content = content() }
    var body: some View {
        if still { Color.clear.overlay(alignment: .top) { content.fixedSize(horizontal: false, vertical: true) }.clipped() } else {
            ScrollViewReader { r in
                ScrollView { content }.scrollBounceBehavior(.basedOnSize)
                    .onChange(of: focus) { guard let focus else { return }; if calm { r.scrollTo(focus) } else { withAnimation(.easeOut(duration: 0.18)) { r.scrollTo(focus) } } }
            }
        }
    }
}

struct CloseButton: View {
    var label: String, action: () -> Void
    var body: some View {
        Button(action: action) {
            GlyphIcon(glyph: .close, color: .parchment).padding(10).frame(width: 38, height: 38).background(HandCut(radius: 19, wobble: 1).fill(Color.rust)).overlay(HandCut(radius: 19, wobble: 1).stroke(Color.ink.opacity(0.7), lineWidth: 1.4)).frame(width: 46, height: 46).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(label)
    }
}

/// Cloth tabs with a picture each. A lit dot marks news.
struct EmblemTabs: View {
    struct Item: Identifiable { var id: Int, title: String, emblem: Emblem, news = false }
    var items: [Item], selected: Int, choose: (Int) -> Void
    @Environment(\.ui) private var ui
    var body: some View {
        HStack(spacing: 2) {
            ForEach(items) { t in
                let on = t.id == selected
                Button { choose(t.id) } label: {
                    VStack(spacing: 0) {
                        EmblemView(emblem: t.emblem).frame(width: 25 * ui, height: 25 * ui).background { if on { Circle().fill(Color.parchment.opacity(0.92)).padding(-1.5 * ui) } }          // brown pictures are lost on the slate
                        Text(t.title).font(Lettering.text(12 * ui, .bold)).foregroundStyle(on ? Color.parchment : .ink).lineLimit(1).minimumScaleFactor(0.62)
                    }
                    .padding(.horizontal, 2).frame(maxWidth: .infinity, minHeight: 46).background { if on { HandCut(radius: 11, wobble: 0.9, seed: 4).fill(Color.slate) } }
                    .overlay(alignment: .topTrailing) { if t.news { NewDot().offset(x: -3, y: 2) } }.contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(t.title).accessibilityValue(t.news ? "Something new" : "").accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}
struct NewDot: View {
    @Environment(\.ui) private var ui
    var body: some View { Circle().fill(Color.rust).overlay(Circle().stroke(Color.parchment, lineWidth: 1.6)).frame(width: 12 * ui, height: 12 * ui).accessibilityHidden(true) }
}

/// Which buttons do what, for people who are not touching the screen.
struct KeyHints: View {
    var device: InputDevice, hints: [(pad: String, key: String, does: String)], tint = Color.inkSoft
    @Environment(\.ui) private var ui
    var body: some View {
        if device != .touch {
            HStack(spacing: 11 * ui) { ForEach(hints, id: \.does) { h in HStack(spacing: 4) { KeyCap(text: device == .pad ? h.pad : h.key); Text(h.does).font(Lettering.text(12 * ui, .semibold)).foregroundStyle(tint).lineLimit(1).fixedSize() } } }.accessibilityHidden(true)
        }
    }
}

struct Purse: View {
    var amount: Int
    @Environment(\.ui) private var ui
    var body: some View {
        HStack(spacing: 5) { GlimmerIcon().frame(width: 22 * ui, height: 28 * ui); Text("\(amount)").fixedSize().font(Lettering.text(20 * ui, .heavy)).monospacedDigit().foregroundStyle(Color.ink).contentTransition(.numericText()) }
            .padding(.horizontal, 10 * ui).padding(.vertical, 2).background(HandCut(radius: 12, wobble: 0.8).fill(Color.honey.opacity(0.35))).accessibilityElement(children: .ignore).accessibilityLabel("Purse").accessibilityValue("\(amount) glimmers")
    }
}

/// The open page all large screens lie on: a title, whatever goes beside it, a cross, and the content.
struct BookPage<Side: View, Content: View>: View {
    var title: String, layout: ControlLayout, seed: Double = 3, close: (() -> Void)?
    @ViewBuilder var side: Side
    @ViewBuilder var content: Content
    @Environment(\.ui) private var ui
    var body: some View {
        VStack(spacing: 6 * ui) {
            HStack(spacing: 10 * ui) {
                Text(title).font(Lettering.display(23 * ui)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.55).accessibilityAddTraits(.isHeader).layoutPriority(1)
                Spacer(minLength: 0); side
                if let close { CloseButton(label: "Close \(title)", action: close) }
            }.frame(minHeight: 46)
            content
        }
        .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 14).background(ParchmentPanel(seed: seed, vines: false))
    }
}
/// The place of a large page on the screen.
extension View {
    func pagePlace(_ layout: ControlLayout, maxWidth: CGFloat = 900, maxHeight: CGFloat = 640) -> some View {
        frame(maxWidth: maxWidth * layout.ui, maxHeight: maxHeight * layout.ui).padding(.vertical, 2).frame(width: layout.safe.width, height: layout.safe.height).position(x: layout.safe.midX, y: layout.safe.midY)
    }
}
struct InkRule: View { var body: some View { Rectangle().fill(Color.inkSoft.opacity(0.35)).frame(height: 1).accessibilityHidden(true) } }

/// Moves on with a swipe, whatever the direction; used by pages that can be turned.
extension View {
    func swipes(_ turn: @escaping (Int) -> Void) -> some View {
        simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { d in if abs(d.translation.width) > 44, abs(d.translation.width) > abs(d.translation.height) * 1.4 { turn(d.translation.width < 0 ? 1 : -1) } })
    }
}
