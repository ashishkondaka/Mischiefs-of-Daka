import SwiftUI

struct HUDView: View {
    var session: GameSession, layout: ControlLayout
    @Environment(\.ui) private var ui
    @Environment(\.accessibilityReduceMotion) private var calm
    private var hud: HUDModel { session.hud }

    /// Between the controls when there is room, else above the interact pill, else as narrow as the gap allows.
    private var bannerSpot: (width: CGFloat, y: CGFloat) {
        if layout.isTall { return (layout.safe.width, layout.size.height * 0.27) }
        let y = layout.size.height * 0.33, above = layout.interactPill.minY - 58 * ui
        if layout.middle < 300, above > layout.safe.minY + 86 * ui { return (above < y ? layout.size.width - 2 * (layout.safe.minX + 96 * ui) : layout.safe.width, min(y, above)) }
        return (layout.middle, y)
    }

    private var guideWidth: CGFloat { min(layout.isTall ? layout.safe.width * 0.8 : layout.safe.width * 0.5, 300 * ui) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if hud.hurtPulse > 0 { HurtVignette().id(hud.hurtPulse) }
            HealthBlock(hud: hud, trailing: layout.mirrored).frame(width: layout.hudWidth, alignment: layout.mirrored ? .trailing : .leading).offset(x: layout.hudX, y: layout.safe.minY)
            if let guide = hud.guide, hud.boss == nil, hud.toast == nil, hud.banner == nil {          // it comes back by itself; two texts on top of each other help nobody
                GuideCard(guide: guide, calm: calm).frame(width: guideWidth, alignment: layout.mirrored ? .trailing : .leading)
                    .offset(x: layout.mirrored ? layout.safe.maxX - guideWidth : layout.safe.minX, y: layout.safe.minY + CGFloat(68 + 31 * ((max(hud.maxHealth, 1) - 1) / 7)) * ui).transition(.opacity)
            }
            if session.device != .touch, hud.tool != nil { ToolChip(hud: hud, device: session.device).position(x: layout.pauseButton.center.x + (layout.mirrored ? 1 : -1) * (37 + 30 * ui), y: layout.safe.minY + 28 * ui) }
            if let boss = hud.boss { BossBar(boss: boss).frame(width: layout.bossBar.width, height: layout.bossBar.height).position(x: layout.bossBar.midX, y: layout.bossBar.midY).transition(.opacity) }
            if let banner = hud.banner {
                BannerView(banner: banner).id(banner.id).frame(width: min(bannerSpot.width, 620 * ui)).position(x: layout.size.width / 2, y: bannerSpot.y)
                    .transition(calm ? .opacity : .opacity.combined(with: .scale(scale: 0.94)))
            }
            if let toast = hud.toast {
                ToastView(kind: toast.kind, device: session.device).id(toast.id).frame(width: min(layout.isTall ? layout.safe.width - 8 : max(layout.dialogue.width, 260), 420 * ui))
                    .position(x: layout.isTall ? layout.size.width / 2 : layout.dialogue.midX, y: max(layout.safe.minY + (layout.isTall ? 128 : 88) * ui, hud.boss == nil ? 0 : layout.bossBar.maxY + 32 * ui))
                    .transition(calm ? .opacity : .opacity.combined(with: .offset(y: -20)))
            }
            if !hud.stats.isEmpty {
                Text(hud.stats).font(.system(size: 10.5, weight: .medium, design: .monospaced)).foregroundStyle(Color.parchment).padding(6).background(Color.tealNight.opacity(0.7), in: HandCut(radius: 7, wobble: 0.6))
                    .fixedSize().offset(x: layout.safe.minX, y: layout.safe.minY + (hud.guide == nil ? 108 : 170) * ui)
            }
        }
        .allowsHitTesting(false)
        .animation(calm ? nil : .easeOut(duration: 0.3), value: hud.banner).animation(calm ? nil : .easeOut(duration: 0.3), value: hud.toast).animation(calm ? nil : .easeOut(duration: 0.3), value: hud.boss == nil)
    }
}

/// The parts of the HUD that take taps: pause, the context pill and the dialogue box.
struct HUDButtons: View {
    var session: GameSession, layout: ControlLayout
    @Environment(\.ui) private var ui
    private var hud: HUDModel { session.hud }
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            Button { session.pause() } label: {
                ZStack { Circle().fill(Color.tealDeep.opacity(0.75)); Circle().strokeBorder(Color.parchment.opacity(0.8), lineWidth: 1.5); GlyphIcon(glyph: .pause).padding(9) }
                    .frame(width: layout.pauseButton.radius * 2, height: layout.pauseButton.radius * 2).contentShape(Circle().inset(by: -6))
            }.buttonStyle(.plain).accessibilityLabel("Pause").position(layout.pauseButton.center)
            DayButton(session: session, layout: layout)
            if let line = hud.dialogue.first {
                VStack { Spacer(minLength: 0); DialogueBox(line: line, more: hud.dialogue.count > 1, device: session.device) { session.advanceDialogue() } }
                    .frame(width: layout.dialogue.width, height: layout.dialogue.height).position(x: layout.dialogue.midX, y: layout.dialogue.midY)
            }
            if let label = hud.dialogue.isEmpty ? hud.prompt : (hud.dialogue.count > 1 ? "Next" : "Close") {
                if session.device == .touch {
                    PromptPill(label: label, key: nil, pressed: session.input.touch.pressed.contains(.interact)).frame(width: layout.interactPill.width, height: layout.interactPill.height)
                        .position(x: layout.interactPill.midX, y: layout.interactPill.midY).allowsHitTesting(false).accessibilityHidden(true)
                } else if hud.dialogue.isEmpty {
                    PromptPill(label: label, key: session.device == .pad ? "RB" : "E", pressed: false).frame(width: 170 * ui, height: 46).position(x: layout.size.width / 2, y: layout.safe.maxY - 60 * ui).allowsHitTesting(false)
                }
            }
            // On the screen's own buttons the Lantern Key lights up instead.
            if let now = hud.fight.prompt, hud.dialogue.isEmpty, hud.prompt == nil, session.device != .touch {
                PromptPill(label: now.title, key: session.device == .pad ? "X" : "J", pressed: false).frame(width: 170 * ui, height: 46).position(x: layout.size.width / 2, y: layout.safe.maxY - 60 * ui).allowsHitTesting(false)
            }
        }
        .animation(.easeOut(duration: 0.16), value: hud.prompt).animation(.easeOut(duration: 0.08), value: hud.fight.prompt).animation(.easeOut(duration: 0.2), value: hud.dialogue.first?.id)
    }
}

/// One thing to do, how to do it, and an arrow towards it.
private struct GuideCard: View {
    var guide: HUDModel.Guidance, calm: Bool
    @Environment(\.ui) private var ui
    @Environment(\.accent) private var accent
    var body: some View {
        HStack(alignment: .center, spacing: 9 * ui) {
            if let metres = guide.metres {
                VStack(spacing: 1) {
                    Image(systemName: "location.north.fill").font(.system(size: 19 * ui, weight: .bold)).foregroundStyle(accent.main).rotationEffect(.degrees(Double(guide.turn) * 11.25))
                    Text("\(metres) m").font(Lettering.text(11.5 * ui, .bold)).monospacedDigit().foregroundStyle(accent.pale).lineLimit(1).minimumScaleFactor(0.7)
                }.frame(width: 42 * ui)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(guide.title).font(Lettering.text(15.5 * ui, .heavy)).foregroundStyle(accent.pale).lineLimit(1).minimumScaleFactor(0.75)
                Text(guide.how).font(Lettering.text(12.5 * ui, .semibold)).monospacedDigit().foregroundStyle(Color.parchment).lineLimit(6).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 10 * ui).padding(.vertical, 7 * ui)
        .background(accent.panel.opacity(0.72), in: HandCut(radius: 11, wobble: 0.8))
        .id(guide.title).transition(calm ? .opacity : .opacity.combined(with: .offset(x: -16))).animation(calm ? nil : .easeOut(duration: 0.25), value: guide.title)
        .accessibilityElement(children: .ignore).accessibilityLabel("Next: \(guide.title). \(guide.how)").accessibilityValue(guide.metres.map { "\($0) metres" } ?? "")
    }
}

private struct HealthBlock: View {
    var hud: HUDModel, trailing: Bool
    @Environment(\.ui) private var ui
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        VStack(alignment: trailing ? .trailing : .leading, spacing: 5 * ui) {
            let count = max(hud.maxHealth, 1), across = 7
            VStack(alignment: trailing ? .trailing : .leading, spacing: 1) {
                ForEach(0..<(count + across - 1) / across, id: \.self) { row in
                    HStack(spacing: 1 * ui) { ForEach(row * across..<min((row + 1) * across, count), id: \.self) { i in
                        PetalFlame(lit: i < hud.health).frame(width: 24 * ui, height: 31 * ui).scaleEffect(i < hud.health ? 1 : 0.86).animation(calm ? .easeOut(duration: 0.12) : .spring(duration: 0.35, bounce: 0.5), value: hud.health)
                    } }
                }
            }.accessibilityElement(children: .ignore).accessibilityLabel("Health").accessibilityValue("\(hud.health) of \(hud.maxHealth)")
            HStack(spacing: 5 * ui) {
                GlimmerIcon().frame(width: 19 * ui, height: 26 * ui)
                Text("\(hud.glimmers)").font(Lettering.text(21 * ui, .heavy)).monospacedDigit().foregroundStyle(Color.amberPale).inked().contentTransition(.numericText()).animation(.easeOut(duration: 0.2), value: hud.glimmers)
                    .accessibilityLabel("Glimmers").accessibilityValue("\(hud.glimmers)")
                FightMarks(fight: hud.fight)
            }.padding(.leading, 3)
        }
    }
}

/// Light gathered for the flare, and blows landed in a row. Shown only while there is something to show.
private struct FightMarks: View {
    var fight: HUDModel.Fight
    @Environment(\.ui) private var ui
    @Environment(\.accent) private var accent
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        HStack(spacing: 6 * ui) {
            if fight.kindle > 0 {
                ZStack {
                    Circle().stroke(accent.panel.opacity(0.8), lineWidth: 5 * ui)
                    Circle().trim(from: 0, to: fight.kindle).stroke(fight.kindle >= 1 ? Color.ember : accent.main, style: StrokeStyle(lineWidth: 3 * ui, lineCap: .round)).rotationEffect(.degrees(-90))
                    LampIcon(lit: fight.kindle >= 1).padding(3 * ui)
                }.frame(width: 27 * ui, height: 27 * ui).accessibilityElement(children: .ignore).accessibilityLabel("Flare").accessibilityValue(fight.kindle >= 1 ? "Ready" : "\(Int(fight.kindle * 100)) percent")
            }
            if fight.tricks > 0 {
                Text(fight.tricks == 1 ? "Trick!" : "\(fight.tricks) tricks!").font(Lettering.text(16 * ui, .heavy).italic()).foregroundStyle(Color.amberPale).inked().fixedSize()
            } else if fight.combo > 2 {
                Text("\(fight.combo) hits").font(Lettering.text(15 * ui, .heavy).italic()).monospacedDigit().foregroundStyle(accent.pale).inked().fixedSize().contentTransition(.numericText())
            }
        }.padding(.leading, 7 * ui).animation(calm ? nil : .easeOut(duration: 0.15), value: fight)
    }
}

private struct ToolChip: View {
    var hud: HUDModel, device: InputDevice
    @Environment(\.ui) private var ui
    var body: some View {
        ZStack {
            Circle().fill(Color.tealDeep.opacity(0.8)); Circle().strokeBorder(Color.tealNight, lineWidth: 2)
            Circle().inset(by: 3).trim(from: 0, to: hud.charge).stroke(Color.amber, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
            GlyphIcon(glyph: Glyph(hud.tool)).padding(12 * ui)
            KeyCap(text: device == .pad ? "Y" : "L").offset(x: 20 * ui, y: 20 * ui)
        }.frame(width: 54 * ui, height: 54 * ui).accessibilityElement(children: .ignore).accessibilityLabel(hud.tool?.title ?? "No tool")
    }
}

struct KeyCap: View {
    var text: String
    var body: some View {
        Text(text).font(.system(size: 12, weight: .heavy, design: .rounded)).foregroundStyle(Color.ink).padding(.horizontal, 6).frame(minWidth: 22, minHeight: 22)
            .background(HandCut(radius: 6, wobble: 0.6).fill(Color.parchment)).overlay(HandCut(radius: 6, wobble: 0.6).stroke(Color.ink, lineWidth: 1.4))
    }
}

private struct PromptPill: View {
    var label: String, key: String?, pressed: Bool
    @Environment(\.ui) private var ui
    var body: some View {
        HStack(spacing: 8) {
            if let key { KeyCap(text: key) } else { LampIcon(lit: true).frame(width: 26, height: 26) }
            Text(label).font(Lettering.text(17 * ui, .bold)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 12).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { ZStack { HandCut(radius: 20, wobble: 1).fill(.black.opacity(0.35)).blur(radius: 4).offset(y: 3); HandCut(radius: 20, wobble: 1).fill(LinearGradient(colors: pressed ? [.amber, .ember] : [.amberPale, .amber], startPoint: .top, endPoint: .bottom)); HandCut(radius: 20, wobble: 1).stroke(Color.ink, lineWidth: 1.8) } }
        .scaleEffect(pressed ? 0.95 : 1).accessibilityElement(children: .ignore).accessibilityLabel(label)
    }
}

private struct BossBar: View {
    var boss: HUDModel.Boss
    @Environment(\.ui) private var ui
    var body: some View {
        VStack(spacing: 2 * ui) {
            Text(boss.name).font(Lettering.text(15 * ui, .heavy)).foregroundStyle(Color.parchment).inked().lineLimit(1).minimumScaleFactor(0.6)
            GeometryReader { geo in
                let t = CGFloat(boss.health) / CGFloat(boss.maxHealth), shape = HandCut(radius: 9, wobble: 0.8, seed: 6)
                ZStack(alignment: .leading) {
                    shape.fill(Color.tealNight.opacity(0.85))
                    Rectangle().fill(LinearGradient(colors: [Color(hex: 0xB79BFF), Color(hex: 0x6A3FA8), Color(hex: 0x3A1E66)], startPoint: .top, endPoint: .bottom)).frame(width: geo.size.width * t).clipShape(shape.inset(by: 2)).animation(.easeOut(duration: 0.35), value: boss.health)
                    shape.stroke(Color.parchment.opacity(0.9), lineWidth: 1.6)
                }
            }.frame(height: 17 * ui)
        }.accessibilityElement(children: .ignore).accessibilityLabel(boss.name).accessibilityValue("\(boss.health) of \(boss.maxHealth)")
    }
}

private struct BannerView: View {
    var banner: HUDModel.Banner
    @Environment(\.ui) private var ui
    var body: some View {
        VStack(spacing: 5 * ui) {
            Text(banner.title).font(Lettering.display(38 * ui)).foregroundStyle(LinearGradient(colors: [.parchment, .amberPale, .amber], startPoint: .top, endPoint: .bottom)).inked(.tealNight, 1.5).lineLimit(1).minimumScaleFactor(0.45)
            Flourish().stroke(Color.amberPale, style: StrokeStyle(lineWidth: 2, lineCap: .round)).frame(width: 210 * ui, height: 12 * ui).inked()
            if !banner.subtitle.isEmpty { Text(banner.subtitle).font(Lettering.text(17 * ui, .semibold).italic()).foregroundStyle(Color.parchment).inked().multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7) }
        }.accessibilityElement(children: .combine)
    }
}

nonisolated struct Flourish: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(); let m = r.midY
        for s in [-1.0, 1.0] as [CGFloat] {
            func q(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.midX + s * x * r.width / 2, y: m + y * r.height / 2) }
            p.move(to: q(0.07, 0)); p.addCurve(to: q(0.78, 0), control1: q(0.3, -1.3), control2: q(0.5, 1.3)); p.addCurve(to: q(0.88, -0.1), control1: q(0.98, -1), control2: q(1.04, 0.9))
        }
        p.move(to: CGPoint(x: r.midX, y: r.minY)); p.addLine(to: CGPoint(x: r.midX + r.height / 2, y: m)); p.addLine(to: CGPoint(x: r.midX, y: r.maxY)); p.addLine(to: CGPoint(x: r.midX - r.height / 2, y: m)); p.closeSubpath()
        return p
    }
}

private struct ToastView: View {
    var kind: HUDModel.Toast.Kind, device: InputDevice
    @Environment(\.ui) private var ui
    private func use(_ t: ToolKind) -> String {
        let button = switch device { case .touch: "the top button"; case .pad: "Y"; case .keyboard: "L" }
        return switch t {
        case .emberToss: "Press \(button) to lob a spark. It lights braziers and singes Gloams."
        case .gustBellows: "Hold \(button) to blow. Hold Dash in the air to glide."
        case .burstSeed: "Press \(button) to throw, then stand clear. It breaks cracked rock."
        }
    }
    var body: some View {
        switch kind {
        case .checkpoint:
            HStack(spacing: 7) { LampIcon(lit: true).frame(width: 30 * ui, height: 30 * ui); Text("Lamp lit. Journey saved.").font(Lettering.text(16 * ui, .bold)).foregroundStyle(Color.ink) }
                .padding(.leading, 12).padding(.trailing, 18).padding(.vertical, 6).background(ParchmentPanel(radius: 16, seed: 2, vines: false)).accessibilityElement(children: .combine)
        case .tool(let t):
            HStack(spacing: 14 * ui) {
                ZStack { Circle().fill(RadialGradient(colors: [.teal, .tealDeep], center: .top, startRadius: 0, endRadius: 50 * ui)); Circle().strokeBorder(Color.amber, lineWidth: 3); GlyphIcon(glyph: Glyph(t)).padding(13 * ui) }.frame(width: 60 * ui, height: 60 * ui)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.title).font(Lettering.display(20 * ui)).foregroundStyle(Color.ink)
                    Text(use(t)).font(Lettering.text(14 * ui)).foregroundStyle(Color.inkSoft).fixedSize(horizontal: false, vertical: true)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(.horizontal, 20).padding(.vertical, 14).background(ParchmentPanel(radius: 20, seed: 5, vines: false)).accessibilityElement(children: .combine)
        }
    }
}

private struct DialogueBox: View {
    var line: HUDModel.Dialogue, more: Bool, device: InputDevice, advance: () -> Void
    @Environment(\.ui) private var ui
    @Environment(\.still) private var still
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        Button(action: advance) {
            VStack(alignment: .leading, spacing: 5 * ui) {
                if still || calm || line.revealed { words(line.text.count) } else {
                    TimelineView(.periodic(from: line.opened, by: 1 / 30)) { t in words(line.visibleCount(at: t.date)) }
                }
            }
            .padding(.horizontal, 20).padding(.top, line.speaker.isEmpty ? 15 : 22).padding(.bottom, 17).frame(maxWidth: .infinity, alignment: .leading)
            .background(ParchmentPanel(radius: 18, seed: 8, vines: false))
            .overlay(alignment: .topLeading) {
                if !line.speaker.isEmpty {
                    Text(line.speaker).font(Lettering.text(15 * ui, .heavy)).foregroundStyle(Color.parchment).lineLimit(1).padding(.horizontal, 13).padding(.vertical, 5)
                        .background(HandCut(radius: 9, wobble: 0.8, seed: 3).fill(Color.teal)).overlay(HandCut(radius: 9, wobble: 0.8, seed: 3).stroke(Color.ink, lineWidth: 1.5)).offset(x: 14, y: -13)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                Group { if device == .touch { GlyphIcon(glyph: more ? .next : .check, color: .ember).frame(width: 20, height: 20) } else { KeyCap(text: device == .pad ? "RB" : "E") } }.padding(.trailing, 13).padding(.bottom, 9)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityLabel(line.speaker.isEmpty ? line.text : "\(line.speaker) says: \(line.text)").accessibilityHint(more ? "Goes on to the next line" : "Closes the message").accessibilityAddTraits(.isButton)
    }
    /// Unwritten letters are laid out but clear, so lines never reflow.
    private func words(_ shown: Int) -> some View {
        let cut = line.text.index(line.text.startIndex, offsetBy: min(shown, line.text.count))
        let written = Text(line.text[..<cut]).foregroundStyle(Color.ink), waiting = Text(line.text[cut...]).foregroundStyle(Color.clear)
        return Text("\(written)\(waiting)").font(Lettering.text(16 * ui)).lineSpacing(2).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Edges flush red once when Daka is hurt.
private struct HurtVignette: View {
    @State private var gone = false
    @Environment(\.still) private var still
    var body: some View {
        if !still {
            GeometryReader { geo in
                Rectangle().fill(RadialGradient(colors: [.clear, .rose.opacity(0.55)], center: .center, startRadius: min(geo.size.width, geo.size.height) * 0.42, endRadius: max(geo.size.width, geo.size.height) * 0.62))
            }.opacity(gone ? 0 : 1).onAppear { withAnimation(.easeOut(duration: 0.55)) { gone = true } }
        }
    }
}
