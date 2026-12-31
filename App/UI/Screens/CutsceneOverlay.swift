import SwiftUI

/// Letterbox, subtitles and the skip button of a staged scene. The world goes on being drawn underneath.
struct CutsceneOverlay: View {
    var letterbox: Double                   // 0…1, from CutsceneState
    var line: Dialogue?, canSkip: Bool
    var layout: ControlLayout, device: InputDevice
    var progress: Double                    // HoldToSkip.progress
    var hold: (Bool) -> Void                // a finger on the skip button, down and up
    var next: () -> Void                    // a tap on the picture: next line

    var body: some View {
        let bar = max(layout.size.height * (layout.isTall ? 0.085 : 0.095), 34) * letterbox
        ZStack {
            Color.clear.contentShape(Rectangle()).onTapGesture(perform: next).accessibilityElement().accessibilityLabel("Scene").accessibilityHint("Goes on to the next line").accessibilityAddTraits(.isButton).accessibilityAction(.default, next)
            VStack(spacing: 0) { Color(hex: 0x0E0D14).frame(height: bar); Spacer(minLength: 0); Color(hex: 0x0E0D14).frame(height: bar) }.allowsHitTesting(false).accessibilityHidden(true)
            if let line {
                Subtitle(line: line).frame(maxWidth: min(layout.safe.width, 620 * layout.ui)).padding(.bottom, max(layout.size.height - layout.safe.maxY, bar) + 8)
                    .frame(maxHeight: .infinity, alignment: .bottom).allowsHitTesting(false).id(line.text).transition(.opacity)
            }
            if canSkip { SkipButton(device: device, progress: progress, hold: hold).frame(width: layout.safe.width, alignment: .trailing).position(x: layout.safe.midX, y: max(layout.safe.minY + 23, bar * 0.5)) }
        }
        .frame(width: layout.size.width, height: layout.size.height).readable(layout).animation(.easeOut(duration: 0.2), value: line?.text)
    }
}

private struct Subtitle: View {
    var line: Dialogue
    @Environment(\.ui) private var ui
    var body: some View {
        VStack(spacing: 3 * ui) {
            if !line.speaker.isEmpty { Text(line.speaker).font(Lettering.text(14 * ui, .heavy)).foregroundStyle(Color.honey) }
            Text(line.text).font(Lettering.text(18 * ui, .semibold)).foregroundStyle(Color.parchment).multilineTextAlignment(.center).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 18).padding(.vertical, 9).background(Color(hex: 0x14131C).opacity(0.78), in: HandCut(radius: 12, wobble: 1))
        .accessibilityElement(children: .ignore).accessibilityLabel(line.speaker.isEmpty ? line.text : "\(line.speaker): \(line.text)")
    }
}

private struct SkipButton: View {
    var device: InputDevice, progress: Double, hold: (Bool) -> Void
    @Environment(\.ui) private var ui
    @State private var down = false
    var body: some View {
        HStack(spacing: 7) {
            ZStack {
                Circle().stroke(Color.parchment.opacity(0.3), lineWidth: 3)
                Circle().trim(from: 0, to: progress).stroke(Color.honey, style: StrokeStyle(lineWidth: 3.6, lineCap: .round)).rotationEffect(.degrees(-90))
                if device == .touch { GlyphIcon(glyph: .next).rotationEffect(.degrees(-90)).padding(6) } else { Text(device == .pad ? "A" : "Sp").font(Lettering.text(10.5 * ui, .heavy)).foregroundStyle(Color.parchment) }
            }.frame(width: 26 * ui, height: 26 * ui)
            Text("Hold to skip").font(Lettering.text(13 * ui, .bold)).foregroundStyle(Color.parchment).fixedSize()
        }
        .padding(.horizontal, 9).frame(minHeight: 44).background(Color(hex: 0x14131C).opacity(0.7), in: HandCut(radius: 14, wobble: 0.9)).contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { _ in if !down { down = true; hold(true) } }.onEnded { _ in down = false; hold(false) })
        .onDisappear { if down { hold(false) } }
        .accessibilityElement(children: .ignore).accessibilityLabel("Skip the scene").accessibilityAddTraits(.isButton).accessibilityAction { hold(true) }
    }
}

/// A question with two or three answers. Nothing is lost by thinking it over.
struct ChoiceCard: View {
    var question: String, options: [String]
    var layout: ControlLayout, device: InputDevice
    @Binding var cursor: ChoiceCursor
    var pick: (Int) -> Void
    var later: () -> Void

    var body: some View {
        ZStack {
            Color(hex: 0x14131C).opacity(0.42).ignoresSafeArea().accessibilityHidden(true)
            ChoiceBody(question: question, options: options, device: device, focus: cursor.focus, pick: pick, later: later)
                .frame(width: min(layout.safe.width, 460 * layout.ui)).frame(maxHeight: layout.safe.height).position(x: layout.safe.midX, y: layout.safe.midY)
        }.readable(layout, limit: layout.isTall ? 1.36 : 1.16).accessibilityAddTraits(.isModal).accessibilityAction(.escape, later)
    }
}

private struct ChoiceBody: View {
    var question: String, options: [String], device: InputDevice, focus: Int, pick: (Int) -> Void, later: () -> Void
    @Environment(\.ui) private var ui
    var body: some View {
        VStack(spacing: 9 * ui) {
            Text(question).font(Lettering.display(20 * ui)).foregroundStyle(Color.ink).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Flourish().stroke(Color.slate, style: StrokeStyle(lineWidth: 1.8, lineCap: .round)).frame(width: 130 * ui, height: 8 * ui).accessibilityHidden(true)
            ForEach(Array(options.enumerated()), id: \.offset) { i, o in
                let shape = HandCut(radius: 14, wobble: 1.1, seed: Double(i) + 2), on = device != .touch && i == focus
                Button { pick(i) } label: {
                    HStack(spacing: 8) { if on { KeyCap(text: device == .pad ? "A" : "Return") }; Text(o).font(Lettering.text(16 * ui, .bold)).foregroundStyle(Color.ink).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
                        .padding(.horizontal, 14).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 48).background(shape.fill(on ? Color.honey.opacity(0.7) : .honey.opacity(0.32))).inkOutline(shape, on, idle: .ink.opacity(0.6)).contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            Button(action: later) { HStack(spacing: 7) { if device != .touch { KeyCap(text: device == .pad ? "B" : "Esc") }; Text("Let me think about it").font(Lettering.text(14.5 * ui, .semibold)).underline().foregroundStyle(Color.inkSoft) }.frame(minHeight: 44).padding(.horizontal, 12).contentShape(Rectangle()) }.buttonStyle(.plain)
        }.padding(.horizontal, 26).padding(.top, 20).padding(.bottom, 10).background(ParchmentPanel(seed: 12, vines: false))
    }
}
