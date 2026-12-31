#if os(macOS)
import ImageIO
import SwiftUI

/// `-uishot <path.png> <w> <h> <screen> [over=<frame.png>] [mirrored] [large] …` paints one interface screen to a file, without a window or a world.
/// `time=<0...4>` turns the sun-and-moon button. `over` puts a frame from the harness behind it, to judge legibility against the real game.
enum UIShot {
    /// The screens of App/UI/Screens, with sample values. Add `pad` or `keys` for the focus of a controller or keyboard, `bigtype` for large text, `page=<n>` for another page or part.
    static let parts = ["wardrobe", "story", "ending", "scene", "choice", "road", "errands", "pages", "rides", "shop", "found", "ride", "world", "bubble", "needs", "guarded"]
    static let screens = ["loading", "title", "titlefresh", "hud", "hudpad", "dialogue", "boss", "tool", "fight", "city", "riding", "pause", "settings", "sound", "controls", "confirm", "victory", "error", "icon"] + parts

    /// Returns true when the arguments asked for a picture, whether or not it could be made.
    static func runIfAsked(_ args: [String]) -> Bool {
        guard let at = args.firstIndex(of: "-uishot") else { return false }
        guard args.count > at + 4, let w = Double(args[at + 2]), let h = Double(args[at + 3]), w >= 100, h >= 100, screens.contains(args[at + 4]) else {
            print("usage: -uishot <path.png> <w> <h> <\(screens.joined(separator: "|"))>"); return true
        }
        let ok = save(render(args[at + 4], CGSize(width: w, height: h), options: Set(args.dropFirst(at + 5))), to: args[at + 1])
        print(ok ? "wrote \(args[at + 1])" : "could not write \(args[at + 1])")
        return true
    }

    private static func render(_ screen: String, _ size: CGSize, options: Set<String>) -> CGImage? {
        if screen == "icon" { let r = ImageRenderer(content: AppIconArt().frame(width: size.width, height: size.height)); r.scale = 1; r.isOpaque = true; return r.cgImage }
        let session = GameSession(store: SaveStore(defaults: UserDefaults(suiteName: "uishot") ?? .standard)), hud = session.hud
        session.settings = GameSettings()
        if options.contains("mirrored") { session.settings.mirrored = true }
        if options.contains("large") { session.settings.controlSize = GameSettings.sizeRange.upperBound }
        hud.health = 4; hud.maxHealth = 6; hud.glimmers = 128; hud.tool = .emberToss; hud.toolCount = 2
        if let t = options.first(where: { $0.hasPrefix("time=") }).flatMap({ Int($0.dropFirst(5)) }).flatMap(TimeOfDay.init) { hud.dial.time = t; hud.dial.quarters = t.hour.map { Int($0 * 4) }; session.settings.hour = t.hour }
        switch screen {
        case "loading": session.stage(.loading(step: 3))
        case "title": session.stage(.title)
        case "titlefresh": session.stage(.title, hasSave: false, device: .pad)
        case "pause": session.stage(.paused)
        case "settings", "sound", "controls": session.stage(.paused, sheet: .settings, device: screen == "controls" ? .pad : .touch); session.settingsTab = screen == "sound" ? .sound : screen == "controls" ? .controls : .picture
        case "confirm": session.stage(.title, sheet: .confirmNewGame)
        case "victory": session.stage(.victory)
        case "error": session.stage(.failed("A piece of the game is missing: Shaders.msl."))
        default:
            session.stage(.playing, device: screen == "hudpad" ? .pad : .touch)
            switch screen {
            case "dialogue":
                hud.dialogue = [.init(speaker: "Miller Tansy", text: "Mind the step, it has moved again. The Great Lantern on the hill has been dark for nine nights. Take the lane past the pond, and keep your flame high.", revealed: true), .init(speaker: "", text: "Next")]
            case "boss": hud.boss = .init(name: "The Snuffer", health: 14, maxHealth: 24, phase: 1); hud.tool = .gustBellows; hud.charge = 0.4; hud.maxHealth = 9; hud.health = 6; hud.toast = .init(kind: .checkpoint)
            case "fight": hud.names = true; hud.fight = .init(combo: 7, kindle: 0.75, prompt: .counter)
            case "city": hud.names = true; hud.region = 1; hud.fight = .init(combo: 0, kindle: 0.4, prompt: nil); hud.guide = .init(title: "Climb to the tram deck", how: "Take the lit stairs beside the noodle stall, then cross the wires.", metres: 41, turn: 29)
            case "riding":
                hud.fight = .init(tricks: options.contains("on") ? 2 : 0)
                let k = RideKind(rawValue: options.compactMap { $0.hasPrefix("page=") ? Int($0.dropFirst(5)) : nil }.first ?? 0) ?? .bike
                hud.names = true; hud.region = k.rawValue; hud.ride = .init(kind: k, riding: options.contains("on")); hud.boost = 0.6
                hud.guide = options.contains("on") ? .init(title: "Down to the mill", how: "0:23.4   gate 4 of 9   goal 0:45.0", metres: 24, turn: 1) : .init(title: "Follow the lane to the mill", how: "Hold Dash, or tap Ride, to get on the bike. Hold the pad forward and lean into the bends.", metres: 180, turn: 1)
            case "tool": hud.tool = .burstSeed; hud.toast = .init(kind: .tool(.burstSeed)); hud.prompt = "Open"
            default:
                if options.contains("guide") {
                    hud.names = true; hud.guide = .init(title: "Cross to the village", how: "Tap Jump at the ledge. At the gap, tap Jump, then Jump again in the air.", metres: 24, turn: 2); break
                }
                hud.banner = .init(title: RegionNames.title[0], subtitle: RegionNames.subtitle[0]); hud.prompt = "Read"
                if screen == "hud" { session.input.touch.layout = layout(size, session); let d = session.input.touch.layout.dpad; session.input.touch.began(1, at: CGPoint(x: d.center.x + d.radius * 0.6, y: d.center.y - d.radius * 0.6))
                    if let a = session.input.touch.layout.discs[.attack] { session.input.touch.began(2, at: a.center) } }
            }
        }
        if let o = options.first(where: { $0.hasPrefix("hold=") })?.dropFirst(5) {                      // Dash kept down: hold=ride:0.6, hold=glide:1, hold=sprint:0.4
            let p = o.split(separator: ":"); hud.names = true
            hud.hold = .init(offer: p.first == "glide" ? .glide : p.first == "sprint" ? .sprint : .ride(hud.ride?.kind ?? .bike), fill: p.count > 1 ? Double(p[1]) ?? 1 : 1)
            session.input.touch.layout = layout(size, session); if let d = session.input.touch.layout.discs[.dash] { session.input.touch.began(3, at: d.center) }
        }
        let content = ZStack {
            if case .loading = session.screen { Color.black }
            else if let over = options.first(where: { $0.hasPrefix("over=") }), let frame = NSImage(contentsOfFile: String(over.dropFirst(5))) { Image(nsImage: frame).resizable() }
            else {
                LinearGradient(colors: [Color(hex: 0x6FB7E0), Color(hex: 0xBFE3E6), Color(hex: 0x7DB866), Color(hex: 0x3C7A3F)], startPoint: .top, endPoint: .bottom)
            }
            if parts.contains(screen) { part(screen, layout(size, session), options) } else { InterfaceView(session: session, layout: layout(size, session)) }
        }.frame(width: size.width, height: size.height).environment(\.still, true).environment(\.dynamicTypeSize, options.contains("bigtype") ? .accessibility1 : .large)
        let r = ImageRenderer(content: content); r.scale = 2; return r.cgImage
    }

    /// A journey about half way through, for the screens of App/UI/Screens.
    @ViewBuilder private static func part(_ screen: String, _ layout: ControlLayout, _ options: Set<String>) -> some View {
        let device: InputDevice = options.contains("pad") ? .pad : options.contains("keys") ? .keyboard : .touch
        let page = options.compactMap { $0.hasPrefix("page=") ? Int($0.dropFirst(5)) : nil }.first ?? 0
        let progress = { var p = Progress(); p.glimmers = 128; p.keyItems = [.gardenShears]; p.tools = [.emberToss]; p.upgrades = [Upgrade.staff.rawValue: 2, Upgrade.kindle.rawValue: 1]; return p }()
        let wardrobe = { var w = Wardrobe(); w.earned = [Headwear.flowerCrown.key, Dye.dusk.key, ScarfPattern.dots.key]; w.outfit.dye = .moss; return w }()
        let log = QuestLog(main: [
            QuestEntry(id: "main.0", title: "Light the first lantern", text: "Tumblewick has been dark for nine nights. The Great Lantern on the hill wants a flame, and the gardener who guards it wants something else.", hint: "Find the Garden Shears", steps: [.init(text: "Find the Garden Shears", done: true), .init(text: "Find the Sun Lens", done: false), .init(text: "Talk to the gardener on the hill", done: false)], found: 1, total: 3, reward: "The road to Neverdusk", isDone: false),
            QuestEntry(id: "main.1", title: "The town that never sleeps", text: "Somebody in Neverdusk will not let anybody go to bed.", hint: "", steps: [], found: 0, total: 1, reward: "", isDone: false)], side: [
            QuestEntry(id: "side.0", title: "Nine lost geese", text: "The geese have left in protest. They would come back for an apology, or for bread.", hint: "Look by the mill pond", steps: [], found: 4, total: 9, reward: "30 glimmers and a feather", isDone: false),
            QuestEntry(id: "side.1", title: "A letter for the miller", text: "It was delivered. He read it twice, and then he read it to the donkey.", hint: "", steps: [], found: 1, total: 1, reward: "12 glimmers", isDone: true)], pages: [0, 2, 5])
        switch screen {
        case "wardrobe": WardrobeScreen(wardrobe: wardrobe, seen: [ScarfPattern.dots.key], layout: layout, device: device, cursor: .constant({ var c = WardrobeCursor(); c.part = WardrobePart(rawValue: page) ?? .hat; c.item = 2; return c }()), wear: { _ in }, reset: {}, close: {})
        case "story", "ending":
            let story: StoryScene = screen == "ending" ? .ending : .opening
            StoryScreen(title: story.title, pages: story.pages(for: progress), layout: layout, device: device, cursor: .constant(StoryCursor(page: page)), close: {})
        case "scene": CutsceneOverlay(letterbox: 1, line: Dialogue("Hush", "You kept a chair for me. I walked past the window every winter, and I never once looked at the chair.", .sad), canSkip: true, layout: layout, device: device, progress: 0.6, hold: { _ in }, next: {})
        case "choice": ChoiceCard(question: "The gardener asks what the hill should smell of now.", options: ["Roses, as it always did", "Bread, if it is all the same to you"], layout: layout, device: device, cursor: .constant(ChoiceCursor()), pick: { _ in }, later: {})
        case "road", "errands", "pages", "rides":
            let tab: JournalCursor.Tab = screen == "road" ? .road : screen == "errands" ? .errands : screen == "pages" ? .pages : .rides
            JournalScreen(log: log, rides: JournalRide.all(owned: [0, 1], trials: [0: [.init(name: "Down to the mill", best: 41.3, par: 45), .init(name: "Once around the pond", best: nil, par: 60)]]), layout: layout, device: device, cursor: .constant({ var c = JournalCursor(); c.tab = tab; c.item = page; return c }()), close: {})
        case "shop": ShopScreen(wares: ShopWare.all(for: progress), purse: progress.purse, greeting: "Mend, sharpen, improve. I do not do haircuts any more.", layout: layout, device: device, cursor: .constant({ var c = ShopCursor(); c.item = page; return c }()), buy: { _ in }, close: {})
        case "found": FoundCard(item: page < KeyItem.allCases.count ? .item(KeyItem.allCases[page]) : .page(page - KeyItem.allCases.count), layout: layout, device: device, close: {})
        case "ride": FoundCard(item: .ride(page), layout: layout, device: device, close: {})
        case "world": WorldCompleteCard(summary: WorldSummary(region: page, glimmers: 86, errands: 3, allErrands: 5, pages: 2, allPages: 4), layout: layout, device: device, close: {})
        case "bubble": CompanionBubble(text: "That is a very large bell. I would like it noted that I said so first.", mood: [.cheeky, .happy, .worried, .afraid][page % 4], layout: layout)
        case "guarded":          // the whole screen at the moment a guardian cannot be hurt yet
            let session = { let s = GameSession(store: SaveStore(defaults: UserDefaults(suiteName: "uishot") ?? .standard)); s.stage(.playing); s.hud.health = 4; s.hud.maxHealth = 6; s.hud.glimmers = 128; s.hud.tool = .emberToss; s.hud.boss = .init(name: "The Overgrown Gardener", health: 14, maxHealth: 14, phase: 0); return s }()
            ZStack(alignment: .topLeading) { DeckOverlay(deck: session.deck, boss: "The Overgrown Gardener", needs: page == 0 ? BossNeed.all(for: .meadow, Progress()) : BossNeed.all(for: .grotto, Progress()).sorted { $0.hint.count > $1.hint.count }, maxHealth: 6, boxIsOpen: false, layout: layout); InterfaceView(session: session, layout: layout); ControlsSkin(touch: session.input.touch, hud: session.hud, layout: layout) }
        default: BossHint(name: "The Overgrown Gardener", needs: BossNeed.all(for: .meadow, progress)).frame(maxWidth: 230 * layout.ui, maxHeight: .infinity, alignment: .topLeading).padding(.top, layout.safe.minY + 110 * layout.ui).padding(.leading, layout.safe.minX).frame(maxWidth: .infinity, alignment: .leading).readable(layout)
        }
    }

    /// Typical notch and home indicator insets for phone shapes.
    private static func layout(_ size: CGSize, _ s: GameSession) -> ControlLayout {
        let phone = min(size.width, size.height) < 500 && max(size.width, size.height) > 700
        let insets: ControlLayout.Insets = !phone ? .init() : size.width > size.height ? .init(top: 0, leading: 59, bottom: 21, trailing: 59) : .init(top: 59, leading: 0, bottom: 34, trailing: 0)
        return ControlLayout(size: size, insets: insets, userScale: s.settings.controlSize, mirrored: s.settings.mirrored)
    }

    private static func save(_ image: CGImage?, to path: String) -> Bool {
        guard let image, let out = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, "public.png" as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(out, image, nil); return CGImageDestinationFinalize(out)
    }
}

/// Source art for the app icon.
private struct AppIconArt: View {
    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width
            ZStack {
                LinearGradient(colors: [Color(hex: 0x12304F), Color(hex: 0x1F6F78), Color(hex: 0xE9A66B)], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [.amberPale, .amber.opacity(0.6), .clear], center: .center, startRadius: 0, endRadius: s * 0.52)
                LampIcon(lit: true).frame(width: s * 0.86, height: s * 0.86).offset(y: -s * 0.01)
            }
        }
    }
}
#endif
