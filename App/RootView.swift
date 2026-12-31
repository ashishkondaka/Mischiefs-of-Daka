import MetalKit
import SwiftUI

/// Everything on screen: the Metal world, touch tracking, HUD and menus.
struct RootView: View {
    var session: GameSession, startPlaying = false
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        GeometryReader { geo in
            let e = geo.safeAreaInsets, size = CGSize(width: geo.size.width + e.leading + e.trailing, height: geo.size.height + e.top + e.bottom)
            let layout = ControlLayout(size: size, insets: .init(top: e.top, leading: e.leading, bottom: e.bottom, trailing: e.trailing), userScale: session.settings.controlSize, mirrored: session.settings.mirrored)
            ZStack {
                MetalView(session: session)
                InterfaceView(session: session, layout: layout)
            }
            .frame(width: size.width, height: size.height).ignoresSafeArea()
            .onChange(of: layout, initial: true) { session.input.touch.layout = layout }
            .onChange(of: calm, initial: true) { session.reduceMotion = calm }
        }
        .background(Color.tealNight.ignoresSafeArea())
        .task { await session.load(device: MTLCreateSystemDefaultDevice(), startPlaying: startPlaying) }
    }
}

struct InterfaceView: View {
    var session: GameSession, layout: ControlLayout
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorSchemeContrast) private var contrast
    /// Menus follow the system text size. Medium and large stay at the drawn size.
    private var menuScale: CGFloat {
        let factor: CGFloat = switch typeSize {
        case .xSmall: 0.92
        case .small: 0.96
        case .medium, .large: 1
        case .xLarge: 1.08
        case .xxLarge: 1.16
        default: 1.24
        }
        return layout.ui * factor
    }
    private var isLoading: Bool { if case .loading = session.screen { true } else { false } }
    private var hasFailed: Bool { if case .failed = session.screen { true } else { false } }
    private var inGame: Bool { session.screen == .playing }

    var body: some View {
        ZStack {
            if isLoading || hasFailed { StorybookScene().transition(.opacity) }
            if session.screen == .title { LinearGradient(colors: [.tealNight.opacity(0.62), .clear, .tealNight.opacity(0.5)], startPoint: .top, endPoint: .bottom).transition(.opacity) }
            if inGame, let scene = session.hud.scene, !session.deck.isUp {
                CutsceneOverlay(letterbox: scene.letterbox, line: scene.line, canSkip: scene.canSkip, layout: layout, device: session.device, progress: session.deck.hold.progress,
                                hold: { session.deck.hold.touched = $0 }, next: { session.world?.advanceCutscene() })
                Color.black.opacity(session.hud.fade).allowsHitTesting(false)
            } else if inGame, !session.deck.isUp {
                HUDView(session: session, layout: layout)
                DeckOverlay(deck: session.deck, boss: session.hud.boss?.name, needs: session.hud.needs, maxHealth: session.hud.maxHealth, boxIsOpen: !session.hud.dialogue.isEmpty, layout: layout, touch: session.device == .touch)
                if session.device == .touch { ControlsSkin(touch: session.input.touch, hud: session.hud, layout: layout).opacity(session.settings.controlOpacity) }
                TouchSurface(session: session, layout: layout)
                HUDButtons(session: session, layout: layout)
                Color.black.opacity(session.hud.fade).allowsHitTesting(false)
            }
            if (session.screen == .paused && !session.deck.isUp) || session.screen == .victory || session.sheet != nil { Color.tealNight.opacity(0.55).transition(.opacity) }
            if session.deck.isUp, session.sheet == nil { DeckView(deck: session.deck, supply: { session.supply }, layout: layout, device: session.device).transition(.opacity).modifier(MenuFit(scale: menuScale, strong: contrast == .increased)) } else { screenBody.transition(calm ? .opacity : .opacity.combined(with: .scale(scale: 0.97))).modifier(MenuFit(scale: menuScale, strong: contrast == .increased)) }
            if session.curtain { Color.tealNight.transition(.opacity) }
        }
        .environment(\.ui, layout.ui).environment(\.accent, .of(session.hud.region))
        .animation(calm ? nil : .easeInOut(duration: 0.35), value: session.curtain)
        .animation(calm ? nil : .easeOut(duration: isLoading ? 0.05 : 0.28), value: session.screen).animation(calm ? nil : .easeOut(duration: 0.18), value: session.sheet)
    }

    @ViewBuilder private var screenBody: some View {
        switch session.sheet {
        case .settings: SettingsPanel(session: session).padding(.vertical, 6).frame(width: layout.safe.width, height: layout.safe.height).position(x: layout.safe.midX, y: layout.safe.midY)
        case .confirmNewGame: ConfirmScreen(session: session, layout: layout)
        case nil:
            switch session.screen {
            case .loading, .title: TitleScreen(session: session, layout: layout)
            case .paused: PauseScreen(session: session, layout: layout)
            case .victory: VictoryScreen(session: session, layout: layout)
            case .failed(let why): FailureScreen(message: why, layout: layout)
            case .playing: EmptyView()
            }
        }
    }
}

/// Larger menu type when the system asks for it, and stronger contrast only then. Scale 1 leaves the drawn size alone.
private struct MenuFit: ViewModifier {
    var scale: CGFloat, strong: Bool
    func body(content: Content) -> some View { content.environment(\.ui, scale).contrast(strong ? 1.45 : 1) }
}
