import SwiftUI

/// The storybook: one painted picture and a few lines at a time. Lies over the paused world, or over StorybookScene.
struct StoryScreen: View {
    var title: String, pages: [StoryPage], outfit = Outfit()
    var layout: ControlLayout, device: InputDevice
    @Binding var cursor: StoryCursor
    var turned: () -> Void = {}             // for the rustle of paper
    var close: () -> Void
    @Environment(\.accessibilityReduceMotion) private var calm

    private var page: Int { min(max(cursor.page, 0), max(pages.count - 1, 0)) }
    private func turn(_ d: Int) {
        guard d > 0 || page > 0 else { return }
        var c = cursor; if c.turn(d, of: pages.count) { close() } else { cursor = c; turned() }
    }

    var body: some View {
        let tall = layout.isTall
        ZStack {
            Color(hex: 0x14131C).opacity(0.82).ignoresSafeArea()
            if pages.indices.contains(page) {
                StoryLeaf(title: title, page: pages[page], number: page, count: pages.count, outfit: outfit, tall: tall, device: device, turn: turn, close: close)
                    .id(page).transition(calm ? .opacity : .modifier(active: PageTurn(angle: cursor.forward ? 74 : -74, tall: tall), identity: PageTurn(angle: 0, tall: tall)).combined(with: .opacity))
                    .pagePlace(layout, maxWidth: 860, maxHeight: tall ? 720 : 410)
            }
        }
        .animation(calm ? .easeOut(duration: 0.2) : .easeInOut(duration: 0.45), value: page)
        .swipes(turn).readable(layout)
        .accessibilityAction(.escape, close)
    }
}

/// The leaf swings around its spine.
private struct PageTurn: ViewModifier {
    var angle: Double, tall: Bool
    func body(content: Content) -> some View { content.rotation3DEffect(.degrees(angle), axis: tall ? (1, 0, 0) : (0, 1, 0), anchor: tall ? .top : .leading, perspective: 0.35) }
}

private struct StoryLeaf: View {
    var title: String, page: StoryPage, number: Int, count: Int, outfit: Outfit, tall: Bool, device: InputDevice, turn: (Int) -> Void, close: () -> Void
    @Environment(\.ui) private var ui
    private var last: Bool { number == count - 1 }
    var body: some View {
        let stack = tall ? AnyLayout(VStackLayout(spacing: 10 * ui)) : AnyLayout(HStackLayout(spacing: 16 * ui))
        stack {
            let picture = StoryPainting(art: page.art, outfit: outfit).clipShape(HandCut(radius: 12, wobble: 1.6, seed: Double(number) + 2))
                .overlay(HandCut(radius: 12, wobble: 1.6, seed: Double(number) + 2).stroke(Color.ink.opacity(0.75), lineWidth: 2))
                .overlay(HandCut(radius: 9, wobble: 1.2, seed: Double(number) + 2).inset(by: 5).stroke(Color.parchment.opacity(0.35), lineWidth: 1))
            if tall { picture.aspectRatio(1.32, contentMode: .fit) } else { picture.frame(maxWidth: .infinity, maxHeight: .infinity) }
            VStack(spacing: 6 * ui) {
                HStack(alignment: .top, spacing: 6) {
                    Text(title).font(Lettering.display(17 * ui)).foregroundStyle(Color.ink).lineLimit(2).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).accessibilityAddTraits(.isHeader)
                    if !last { Button(action: close) { Text("Skip").font(Lettering.text(15 * ui, .bold)).foregroundStyle(Color.rust).underline().padding(.horizontal, 8).frame(minWidth: 48, minHeight: 44).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel("Skip the story") }
                }
                InkRule()
                PageScroll(focus: nil) {
                    let first = String(page.text.prefix(1)), rest = String(page.text.dropFirst())
                    Text("\(Text(first).font(Lettering.display(25 * ui)).foregroundStyle(Color.rust))\(Text(rest).font(Lettering.text(16.5 * ui)).foregroundStyle(Color.ink))")
                        .lineSpacing(3.5 * ui).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 2).accessibilityLabel(page.text)
                }
                HStack(spacing: 8) {
                    if number > 0 { arrow("Page before", back: true) { turn(-1) } } else { Color.clear.frame(width: 48, height: 46) }
                    HStack(spacing: 5 * ui) { ForEach(0..<count, id: \.self) { i in Circle().fill(i == number ? Color.rust : .inkSoft.opacity(0.35)).frame(width: (i == number ? 9 : 6) * ui, height: (i == number ? 9 : 6) * ui) } }.frame(maxWidth: .infinity).accessibilityElement(children: .ignore).accessibilityLabel("Page \(number + 1) of \(count)")
                    if last {
                        Button(action: close) { HStack(spacing: 6) { if device != .touch { KeyCap(text: device == .pad ? "A" : "Return") }; Text("Close").fixedSize().font(Lettering.text(16 * ui, .bold)).foregroundStyle(Color.ink) }.padding(.horizontal, 14).frame(minHeight: 46).background(HandCut(radius: 14, wobble: 1).fill(Color.honey)).overlay(HandCut(radius: 14, wobble: 1).stroke(Color.ink, lineWidth: 1.6)).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel("Close the book")
                    } else { arrow("Next page", back: false) { turn(1) } }
                }
                if device != .touch, !last { KeyHints(device: device, hints: [("A", "Return", "Turn the page"), ("B", "Esc", "Skip")]) }
            }.frame(minWidth: tall ? 0 : 268 * ui, maxWidth: tall ? .infinity : 292 * ui)
        }
        .padding(.horizontal, 20).padding(.vertical, 18).background(ParchmentPanel(seed: Double(number) + 6, vines: false))
    }
    private func arrow(_ label: String, back: Bool, _ go: @escaping () -> Void) -> some View {
        Button(action: go) {
            GlyphIcon(glyph: .next, color: .ink).rotationEffect(.degrees(back ? 90 : -90)).padding(11).frame(width: 48, height: 46).background(HandCut(radius: 14, wobble: 1).fill(back ? Color.parchmentShade : .honey)).overlay(HandCut(radius: 14, wobble: 1).stroke(Color.ink.opacity(0.8), lineWidth: 1.6)).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(label)
    }
}
