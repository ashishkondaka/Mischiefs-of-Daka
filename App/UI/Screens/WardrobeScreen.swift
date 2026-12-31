import simd
import SwiftUI

/// Dressing Daka. The left (or upper) part stays clear: the renderer draws the living hero there with `HeroPreview` and `FrameScene.framed`.
struct WardrobeScreen: View {
    var wardrobe: Wardrobe, seen: Set<String>
    var layout: ControlLayout, device: InputDevice
    @Binding var cursor: WardrobeCursor
    var wear: (WardrobeEntry) -> Void       // put `entry.outfit` on and remember `entry.id` as seen
    var reset: () -> Void
    var close: () -> Void
    @State private var turnedFrom: Float?

    /// Where the hero stands, in points of the whole screen.
    static func window(_ layout: ControlLayout) -> CGRect {
        let s = layout.safe
        return layout.isTall ? CGRect(x: s.minX, y: s.minY + 44, width: s.width, height: s.height * 0.40 - 44) : CGRect(x: s.minX, y: s.minY + 40, width: s.width * 0.38, height: s.height - 86)
    }
    private var panel: CGRect {
        let s = layout.safe
        return layout.isTall ? CGRect(x: s.minX, y: s.minY + s.height * 0.42, width: s.width, height: s.height * 0.58) : CGRect(x: s.minX + s.width * 0.40, y: s.minY, width: s.width * 0.60, height: s.height)
    }

    var body: some View {
        let view = Self.window(layout)
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [.tealNight.opacity(0.5), .clear, .clear], startPoint: .top, endPoint: .bottom).allowsHitTesting(false)
            Stage(name: cursor.part.title, device: device, turn: { cursor.yaw += $0 * .pi / 4 }).frame(width: view.width, height: layout.isTall ? view.maxY - layout.safe.minY : layout.safe.height).offset(x: view.minX, y: layout.safe.minY)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 4).onChanged { d in if turnedFrom == nil { turnedFrom = cursor.yaw }; cursor.yaw = (turnedFrom ?? 0) - Float(d.translation.width) * 0.011 }.onEnded { _ in turnedFrom = nil })
            Shelves(wardrobe: wardrobe, seen: seen, device: device, roomy: min(layout.size.width, layout.size.height) > 600, cursor: $cursor, choose: choose, reset: { cursor.note = nil; reset() }, close: close)
                .frame(width: panel.width, height: panel.height).offset(x: panel.minX, y: panel.minY)
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading).readable(layout, limit: 1.24).accessibilityAction(.escape, close)
    }
    private func choose(_ e: WardrobeEntry) { if case .wear(let e) = cursor.choose(e) { wear(e) } }
}

private struct Stage: View {
    var name: String, device: InputDevice, turn: (Float) -> Void
    @Environment(\.ui) private var ui
    var body: some View {
        VStack {
            Text("Wardrobe").font(Lettering.display(26 * ui)).foregroundStyle(Color.amberPale).inked().frame(minHeight: 40).accessibilityAddTraits(.isHeader)
            Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity).accessibilityElement(children: .ignore).accessibilityLabel("Daka, dressed as chosen").accessibilityAddTraits(.isImage)
            HStack {
                ForEach([-1, 1] as [Float], id: \.self) { d in
                    Button { turn(d) } label: { GlyphIcon(glyph: .next).rotationEffect(.degrees(d < 0 ? 90 : -90)).padding(12).frame(width: 46, height: 46).background(Circle().fill(Color.tealNight.opacity(0.6))).overlay(Circle().stroke(Color.parchment.opacity(0.6), lineWidth: 1.3)).contentShape(Circle()) }.buttonStyle(.plain).accessibilityLabel(d < 0 ? "Turn Daka to the left" : "Turn Daka to the right")
                    if d < 0 { Text(device == .touch ? "Drag to turn" : "").font(Lettering.text(12.5 * ui, .semibold).italic()).foregroundStyle(Color.parchment).inked().multilineTextAlignment(.center).frame(maxWidth: .infinity).accessibilityHidden(true) }
                }
            }
        }
    }
}

private struct Shelves: View {
    var wardrobe: Wardrobe, seen: Set<String>, device: InputDevice, roomy: Bool
    @Binding var cursor: WardrobeCursor
    var choose: (WardrobeEntry) -> Void, reset: () -> Void, close: () -> Void
    @Environment(\.ui) private var ui
    var body: some View {
        let shelves = cursor.part.shelves(wardrobe, seen: seen), held = device == .touch ? nil : cursor.entry(in: shelves)
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                EmblemTabs(items: WardrobePart.allCases.map { .init(id: $0.rawValue, title: $0.title, emblem: sign($0), news: $0.hasNews(wardrobe, seen: seen)) }, selected: cursor.part.rawValue) { cursor.part = WardrobePart(rawValue: $0) ?? .hat }
                CloseButton(label: "Close the wardrobe", action: close)
            }
            InkRule()
            PageScroll(focus: held?.id) {
                VStack(alignment: .leading, spacing: 9 * ui) {
                    ForEach(shelves) { s in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(s.title).font(Lettering.text(14 * ui, .heavy)).foregroundStyle(Color.inkSoft).accessibilityAddTraits(.isHeader)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: (roomy ? 86 : 70) * ui, maximum: (roomy ? 132 : 104) * ui), spacing: 6 * ui)], alignment: .leading, spacing: 6 * ui) {
                                ForEach(s.entries) { e in Tile(entry: e, focused: held?.id == e.id, picture: roomy ? 62 : 46) { choose(e) }.id(e.id) }
                            }
                        }
                    }
                }.padding(.horizontal, 3).padding(.vertical, 4)
            }
            InkRule()
            HStack(spacing: 10) {
                Group {
                    if let note = cursor.note ?? held?.hint { Label { Text(note) } icon: { LockSign().frame(width: 15 * ui, height: 18 * ui) }.foregroundStyle(Color.rust) } else if device == .touch { Text("Looks only. Nothing here changes how Daka plays.").foregroundStyle(Color.inkSoft) } else { KeyHints(device: device, hints: [("A", "Return", "Wear"), ("LB RB", "Q Tab", "Part"), ("B", "Esc", "Close")]) }
                }.font(Lettering.text(13 * ui, .semibold)).lineLimit(2).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading)
                Button(action: reset) { Text("Start over").font(Lettering.text(14 * ui, .bold)).foregroundStyle(Color.ink).padding(.horizontal, 12).frame(minHeight: 44).background(HandCut(radius: 12, wobble: 0.9).fill(Color.parchmentShade)).inkOutline(HandCut(radius: 12, wobble: 0.9), device != .touch && cursor.shelf == shelves.count, idle: .ink.opacity(0.5)).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel("Start over with the first outfit")
            }
        }.padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 12).background(ParchmentPanel(seed: 5, vines: false))
    }
    private func sign(_ p: WardrobePart) -> Emblem {
        let o = wardrobe.outfit
        return switch p { case .hat: .headwear(o.headwear == .bare ? .acorn : o.headwear, o.hairColour); case .hair: .hair(o.hair, o.hairColour); case .face: .skin(o.skin); case .clothes: .cut(o.cut, o.dye); case .scarf: .scarf(o.scarfPattern, o.scarfColour); case .lantern: .lantern(o.lantern, o.flame) }
    }
}

struct LockSign: View {
    var body: some View { Canvas { g, s in let k = s.width / 30, b = Brush(g: g).at(0, 0, k); b.ring(.inkSoft, 4, 15, 13, 8, 10); b.box(Color.rust, 3, 15, 24, 19, 4); b.oval(.parchment, 15, 24, 3, 3.6) }.accessibilityHidden(true) }
}

private struct Tile: View {
    var entry: WardrobeEntry, focused: Bool, picture: CGFloat, choose: () -> Void
    @Environment(\.ui) private var ui
    var body: some View {
        let shape = HandCut(radius: 12, wobble: 1, seed: Double(entry.title.count)), locked = entry.hint != nil
        Button(action: choose) {
            VStack(spacing: 1) {
                EmblemView(emblem: entry.emblem, dimmed: locked).frame(width: picture * ui, height: picture * ui)
                Text(entry.title).font(Lettering.text(11.5 * ui, .bold)).foregroundStyle(locked ? Color.inkSoft : .ink).lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 3).padding(.vertical, 5 * ui).frame(maxWidth: .infinity)
            .background { shape.fill(entry.isWorn ? Color.honey.opacity(0.55) : Color.parchment.opacity(0.7)) }
            .inkOutline(shape, focused, idle: entry.isWorn ? .ink : .inkSoft.opacity(0.4))
            .overlay(alignment: .topTrailing) { if locked { LockSign().frame(width: 17 * ui, height: 20 * ui).padding(5) } else if entry.isWorn { GlyphIcon(glyph: .check, color: .moss).frame(width: 18 * ui, height: 18 * ui).padding(4) } }
            .overlay(alignment: .topLeading) { if entry.isNew { Text("New").font(Lettering.text(10.5 * ui, .heavy)).foregroundStyle(Color.parchment).padding(.horizontal, 6).padding(.vertical, 1).background(HandCut(radius: 6, wobble: 0.5).fill(Color.rust)).offset(x: -3, y: -3) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(entry.title + (entry.isNew ? ", new" : "")).accessibilityValue(locked ? "Locked. \(entry.hint ?? "")" : entry.isWorn ? "Worn" : "").accessibilityAddTraits(entry.isWorn ? .isSelected : [])
    }
}

extension FrameScene {
    /// Moves the lens so that what filled the picture now fills `window` of a screen of `size`. Build the scene with the aspect of the window.
    func framed(in window: CGRect, of size: CGSize) -> FrameScene {
        guard window.height > 1, size.height > 1 else { return self }
        var s = self
        // The renderer opens the lens in narrow pictures: ask for what it would show in the window, then for the angle that gives it on this screen.
        let half = Renderer.halfHeight(fovY: camera.fovY, aspect: Float(window.width / window.height)) * Float(size.height / window.height), wide = max(1.5 / max(Float(size.width / size.height), 0.2), 1).squareRoot(), way = camera.target - camera.position, d = simd_length(way), ahead = way / max(d, 0.001)
        let right = simd_normalize(simd_cross(ahead, Vec3(0, 1, 0))), up = simd_cross(right, ahead), metres = 2 * d * half / Float(size.height)
        let shift = -right * Float(window.midX - size.width / 2) * metres + up * Float(window.midY - size.height / 2) * metres
        s.camera.fovY = 2 * atan(half > 1.1 ? half : half / wide); s.camera.position += shift; s.camera.target += shift
        return s
    }
}
