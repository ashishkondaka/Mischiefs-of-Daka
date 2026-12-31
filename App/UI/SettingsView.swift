import SwiftUI

enum SettingsTab: Int, CaseIterable {
    case picture, sound, controls
    var title: String { ["Picture", "Sound", "Controls"][rawValue] }
    func neighbour(_ d: Int) -> SettingsTab { let n = Self.allCases.count; return SettingsTab(rawValue: (rawValue + d + n) % n) ?? .picture }
}

/// One adjustable line. The same description drives touch, pads and keyboards.
struct SettingsRow: Identifiable {
    enum Control {
        case toggle(WritableKeyPath<GameSettings, Bool>)
        case slider(WritableKeyPath<GameSettings, Double>, ClosedRange<Double>, step: Double, label: (Double) -> String)
        case choice([String], read: (GameSettings) -> Int?, write: (inout GameSettings, Int) -> Void)
    }
    var title: String, note = "", control: Control
    var id: String { title }

    func nudge(_ s: inout GameSettings, _ d: Int) {
        switch control {
        case .toggle(let k): s[keyPath: k].toggle()
        case .slider(let k, let r, let step, _): s[keyPath: k] = min(max(s[keyPath: k] + Double(d) * step, r.lowerBound), r.upperBound)
        case .choice(let names, let read, let write): write(&s, ((read(s) ?? (d > 0 ? -1 : names.count)) + d + names.count) % names.count)
        }
    }

    /// Set once the graphics device is known.
    static var offersExtraFrames = false, offersRayTracing = false
    private static let percent: (Double) -> String = { "\(Int(($0 * 100).rounded()))%" }
    static func rows(for tab: SettingsTab) -> [SettingsRow] {
        switch tab {
        case .picture: [
            SettingsRow(title: "Quality", control: .choice(GameSettings.Preset.allCases.map(\.rawValue), read: { s in GameSettings.Preset.allCases.firstIndex { $0.matches(s) } }, write: { GameSettings.Preset.allCases[$1].apply(to: &$0) })),
            .timeOfDay,
            SettingsRow(title: "MetalFX", note: "Sharp upscaling", control: .choice(["Temporal", "Spatial", "Off"], read: { UpscalerMode.allCases.firstIndex(of: $0.upscaler) }, write: { $0.upscaler = UpscalerMode.allCases[$1] })),
            SettingsRow(title: "Drawing scale", note: "Before upscaling", control: .slider(\.renderScale, GameSettings.scaleRange, step: 0.05, label: percent)),
            SettingsRow(title: "Hold frame rate", note: "Lowers scale when busy", control: .toggle(\.dynamicResolution)),
            SettingsRow(title: "Frame rate", control: .choice(["60 fps", "120 fps"], read: { $0.fps120 ? 1 : 0 }, write: { $0.fps120 = $1 == 1 })),
            SettingsRow(title: "Meadow grass", control: .slider(\.grass, 0...1, step: 0.1, label: percent)),
            SettingsRow(title: "Surface detail", control: .slider(\.detail, 0...1, step: 0.1, label: percent)),
            SettingsRow(title: "Lighting", note: "Soft shadows, reflections, light in the air", control: .slider(\.lighting, 0...1, step: 0.1, label: percent)),
            SettingsRow(title: "Richer contrast", note: "Deeper shadows, quieter greens", control: .toggle(\.vivid)),
            SettingsRow(title: "Shadows", control: .toggle(\.shadows)), SettingsRow(title: "Glow", control: .toggle(\.bloom)), SettingsRow(title: "Sunbeams", control: .toggle(\.godRays)),
            SettingsRow(title: "Performance readout", note: "Numbers over the game, for testing", control: .toggle(\.showStats)),
            SettingsRow(title: "Performance log", note: "The same once a second, in a file on this device", control: .toggle(\.keepLog))]
            + (offersExtraFrames ? [SettingsRow(title: "Extra frames", note: "MetalFX draws one between every two. Smoother, a little slower to answer", control: .toggle(\.extraFrames))] : [])
            + (offersRayTracing ? [SettingsRow(title: "Ray tracing", note: "True reflections and soft shadows. Everywhere uses more battery", control: .choice(["Off", "Story scenes", "Everywhere"], read: { RayTracing.allCases.firstIndex(of: $0.rayTracing) }, write: { $0.rayTracing = RayTracing.allCases[$1] }))] : [])
        case .sound: [
            SettingsRow(title: "Music", control: .slider(\.music, 0...1, step: 0.05, label: percent)),
            SettingsRow(title: "Effects", control: .slider(\.effects, 0...1, step: 0.05, label: percent))]
        case .controls: [
            SettingsRow(title: "Guide me", note: "What to do next and where", control: .toggle(\.guide)),
            SettingsRow(title: "Camera", note: "Automatic comes close in the city", control: .choice(["Automatic", "Close", "Classic"], read: { CameraStyle.allCases.firstIndex(of: $0.cameraStyle) }, write: { $0.cameraStyle = CameraStyle.allCases[$1] })),
            SettingsRow(title: "Camera speed", control: .slider(\.sensitivity, GameSettings.sensitivityRange, step: 0.1, label: percent)),
            SettingsRow(title: "Invert up and down", control: .toggle(\.invertY)),
            SettingsRow(title: "Calm camera", note: "No shake or zoom kicks", control: .toggle(\.calmCamera)),
            SettingsRow(title: "Button size", control: .slider(\.controlSize, GameSettings.sizeRange, step: 0.05, label: percent)),
            SettingsRow(title: "Button opacity", control: .slider(\.controlOpacity, GameSettings.opacityRange, step: 0.05, label: percent)),
            SettingsRow(title: "Left-handed", note: "Swaps pad and buttons", control: .toggle(\.mirrored)),
            SettingsRow(title: "Vibration", control: .toggle(\.haptics))]
        }
    }
}

struct SettingsPanel: View {
    @Bindable var session: GameSession
    @Environment(\.ui) private var ui
    @Environment(\.still) private var still
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4 * ui) {
                ForEach(SettingsTab.allCases, id: \.self) { tab in
                    let on = tab == session.settingsTab
                    Button { session.settingsTab = tab } label: {
                        Text(tab.title).font(Lettering.text(16 * ui, .bold)).foregroundStyle(on ? Color.parchment : .ink).lineLimit(1).minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity).frame(height: 40)
                            .background { if on { HandCut(radius: 12, wobble: 1, seed: 4).fill(Color.teal) } }.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                }
                Button { session.closeSheet() } label: {
                    GlyphIcon(glyph: .close, color: .parchment).padding(9).frame(width: 38, height: 38).background(HandCut(radius: 19, wobble: 1).fill(Color.ember)).padding(3).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("Close settings")
            }.padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 6)
            Rectangle().fill(Color.inkSoft.opacity(0.4)).frame(height: 1).padding(.horizontal, 20)
            if still { Color.clear.overlay(alignment: .top) { rows.fixedSize(horizontal: false, vertical: true) }.clipped() } else {
                ScrollViewReader { reader in
                    ScrollView { rows }.scrollIndicators(.hidden)
                        .onChange(of: session.focus) { if calm { reader.scrollTo(session.focus, anchor: .center) } else { withAnimation(.easeOut(duration: 0.15)) { reader.scrollTo(session.focus, anchor: .center) } } }
                }.id(session.settingsTab)
            }
        }
        .padding(.bottom, 12).background(ParchmentPanel(seed: 3, vines: false))
        .frame(maxWidth: 580 * ui, maxHeight: 400 + 200 * ui)
    }

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(Array(SettingsRow.rows(for: session.settingsTab).enumerated()), id: \.offset) { i, row in
                SettingsLine(row: row, settings: $session.settings, focused: session.device != .touch && i == session.focus).id(i)
            }
            if session.settingsTab == .controls { ControlsLegend(device: session.device) }
            if session.settingsTab == .sound { Text("Textures: ambientCG. Sounds: Kenney. Animations: Quaternius. CC0").font(Lettering.text(11.5 * ui)).foregroundStyle(Color.inkSoft).padding(.vertical, 8) }
        }.padding(.horizontal, 20).padding(.vertical, 6)
    }
}

private struct SettingsLine: View {
    var row: SettingsRow
    @Binding var settings: GameSettings
    var focused: Bool
    @Environment(\.ui) private var ui
    @Environment(\.dynamicTypeSize) private var type
    private var stacks: Bool { switch row.control { case .choice: true; case .slider: type > .large; case .toggle: false } }
    var body: some View {
        Group {
            if stacks {          // a long row of choices, or a slider in large text, goes under its title where there is no room beside it
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { title.fixedSize(); Spacer(minLength: 0); control }
                    VStack(alignment: .leading, spacing: 3) { title; control }.frame(maxWidth: .infinity, alignment: .leading)
                }
            } else { HStack(spacing: 12) { title.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading); control } }
        }
        .padding(.horizontal, 8).padding(.vertical, 5).frame(minHeight: 46)
        .background { if focused { HandCut(radius: 12, wobble: 1).fill(Color.amber.opacity(0.35)); HandCut(radius: 12, wobble: 1).stroke(Color.ember, lineWidth: 1.5) } }
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(row.title).font(Lettering.text(15.5 * ui, .semibold)).foregroundStyle(Color.ink)
            if !row.note.isEmpty { Text(row.note).font(Lettering.text(11.5 * ui)).foregroundStyle(Color.inkSoft) }
        }
    }

    @ViewBuilder private var control: some View {
        switch row.control {
        case .toggle(let key):
            let on = settings[keyPath: key]
            Button { settings[keyPath: key].toggle() } label: {
                HStack(spacing: 5) { Text(on ? "On" : "Off").font(Lettering.text(14 * ui, .bold)).foregroundStyle(on ? Color.teal : .inkSoft); LampIcon(lit: on).frame(width: 34, height: 34) }
                    .frame(minWidth: 84, minHeight: 44, alignment: .trailing).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(row.title).accessibilityValue(on ? "On" : "Off")
        case .slider(let key, let range, let step, let label):
            HStack(spacing: 8) {
                TwineSlider(value: $settings[dynamicMember: key], range: range, step: step).frame(width: 118 * ui, height: 40)
                Text(label(settings[keyPath: key])).font(Lettering.text(13 * ui, .bold)).monospacedDigit().foregroundStyle(Color.teal).frame(width: 46 * ui, alignment: .trailing)
            }
            .accessibilityElement(children: .ignore).accessibilityLabel(row.title).accessibilityValue(label(settings[keyPath: key]))
            .accessibilityAdjustableAction { d in settings[keyPath: key] = min(max(settings[keyPath: key] + (d == .increment ? step : -step), range.lowerBound), range.upperBound) }
        case .choice(let names, let read, let write):
            let current = read(settings)
            HStack(spacing: 2) {
                ForEach(names.indices, id: \.self) { i in
                    Button { write(&settings, i) } label: {
                        Text(names[i]).font(Lettering.text(13 * ui, .bold)).lineLimit(1).fixedSize().foregroundStyle(i == current ? Color.ink : .inkSoft).padding(.horizontal, (type > .large ? 4 : 7) * ui).frame(minHeight: 36)
                            .background { if i == current { HandCut(radius: 10, wobble: 0.8, seed: Double(i)).fill(Color.amber) } }.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("\(row.title), \(names[i])").accessibilityAddTraits(i == current ? .isSelected : [])
                }
            }.padding(2).background(HandCut(radius: 12, wobble: 0.8).stroke(Color.inkSoft.opacity(0.6), lineWidth: 1.2))
        }
    }
}

/// A glimmer threaded on twine.
private struct TwineSlider: View {
    @Binding var value: Double
    var range: ClosedRange<Double>, step: Double
    @State private var sideways: Bool?
    var body: some View {
        GeometryReader { geo in
            let w = max(geo.size.width - 22, 1), t = CGFloat((value - range.lowerBound) / (range.upperBound - range.lowerBound)), y = geo.size.height / 2
            let set = { (x: CGFloat) in
                let raw = Double(min(max((x - 11) / w, 0), 1)) * (range.upperBound - range.lowerBound), new = min(range.lowerBound + (raw / step).rounded() * step, range.upperBound)
                if new != value { value = new }
            }
            ZStack(alignment: .topLeading) {
                Capsule().fill(Color.inkSoft.opacity(0.35)).frame(width: w, height: 5).offset(x: 11, y: y - 2.5)
                Capsule().fill(LinearGradient(colors: [.teal, .amber], startPoint: .leading, endPoint: .trailing)).frame(width: max(w * t, 5), height: 5).offset(x: 11, y: y - 2.5)
                GlimmerIcon().frame(width: 24, height: 32).offset(x: 11 + w * t - 12, y: y - 16)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 5).onChanged { g in
                if sideways == nil { sideways = abs(g.translation.width) >= abs(g.translation.height) }
                if sideways == true { set(g.location.x) }
            }.onEnded { _ in sideways = nil })
            .simultaneousGesture(SpatialTapGesture().onEnded { set($0.location.x) })
        }
    }
}

private struct ControlsLegend: View {
    var device: InputDevice
    @Environment(\.ui) private var ui
    private var lines: [(String, String)] {
        device == .pad
            ? [("Move", "Left stick or D-pad"), ("Sprint", "A steady run, no extra button"), ("Camera", "Right stick, LT to recentre"), ("Jump, dash", "A, tap B"), ("Hold Dash", "Hold B: ride if there is room, else sprint"), ("Glide", "Hold B in the air, with the Gust Bellows"), ("Lantern Key, tool", "X, Y or RT"), ("Swap, interact", "LB, RB"), ("Ride, hop off", "View, or L3 to ride"), ("Time of day", "Press right stick, or hold")]
            : [("Move", "W A S D or arrows"), ("Sprint", "A steady run, no extra button"), ("Camera", "Drag, R to recentre"), ("Jump, dash", "Space, tap K or Shift"), ("Hold Dash", "Hold K or Shift: ride if room, else sprint"), ("Glide", "Hold K or Shift in the air, with the Gust Bellows"), ("Lantern Key, tool", "J or click, L"), ("Swap, interact", "Tab, E"), ("Ride, hop off", "F"), ("Time of day", "T, or hold")]
    }
    var body: some View {
        if device == .touch {
            Text("A steady run becomes a sprint, with no extra button. Tap Dash to dash. Hold it on the ground to ride, if you own one and there is room, or else to sprint. Hold it in the air to glide, once you have the Gust Bellows. A Ride button below the Lantern Key still calls the ride. While riding, Dash is the boost and Jump is a hop; hop once more in the air for a trick.")
                .font(Lettering.text(12.5 * ui)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(8)
        } else {
            VStack(spacing: 5) {
                Text(device == .pad ? "On your controller" : "On your keyboard").font(Lettering.text(14 * ui, .bold)).foregroundStyle(Color.teal)
                ForEach(lines, id: \.0) { l in HStack { Text(l.0).foregroundStyle(Color.inkSoft); Spacer(); Text(l.1).foregroundStyle(Color.ink) }.font(Lettering.text(13 * ui, .semibold)) }
            }.padding(8).padding(.top, 6)
        }
    }
}
