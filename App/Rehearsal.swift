#if os(macOS)
import AppKit
import ImageIO
import MetalKit
import SwiftUI

/// `-rehearse <folder> [-walk <seconds>]` plays through the real app in its window: title, new game, pause, settings, quit, Continue from a later
/// checkpoint, focus loss while keys are held, then a long walk that watches memory. Uses its own save, prints what it saw and quits.
enum Rehearsal {
    static let suite = "com.tumblewick.rehearsal"
    static var folder: String? { option("-rehearse") }
    private static var walk: Double { option("-walk").flatMap(Double.init) ?? 60 }
    private static func option(_ name: String) -> String? {
        let all = CommandLine.arguments
        return all.firstIndex(of: name).flatMap { all.indices.contains($0 + 1) ? all[$0 + 1] : nil }
    }

    static func makeSession() -> GameSession {
        guard folder != nil, let own = UserDefaults(suiteName: suite) else { return GameSession() }
        own.removePersistentDomain(forName: suite)
        own.set(Data("{\"checkpoint\": \"seven\"".utf8), forKey: SaveStore.progressKey)          // a torn save must read as no save
        var quiet = GameSettings(); quiet.music = 0; quiet.effects = 0
        SaveStore(defaults: own).settings = quiet
        return GameSession(store: SaveStore(defaults: own))
    }

    static func run(_ s: GameSession) async {
        guard let folder, let own = UserDefaults(suiteName: suite) else { return }
        setvbuf(stdout, nil, _IOLBF, 0)
        let store = SaveStore(defaults: own), began = Date()
        var failures = 0, longest = 0.0, last = Date()
        func check(_ ok: Bool, _ what: String) { print(String(format: "%6.2f s  %@  %@", Date().timeIntervalSince(began), ok ? "ok  " : "FAIL", what)); if !ok { failures += 1 } }
        func wait(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
        func until(_ limit: Double, _ done: () -> Bool) async -> Bool { let end = Date() + limit; while !done(), Date() < end { await wait(0.02) }; return done() }
        func tap(_ k: GameKey) async { s.input.key(k, down: true); await wait(0.05); s.input.key(k, down: false); await wait(0.25) }
        func choose(_ title: String) async { for _ in 0..<s.menu.count { if s.menu.indices.contains(s.focus), s.menu[s.focus].title == title { break }; await tap(.right) }; await tap(.accept) }
        /// Widest gap between frames since the last look, in milliseconds.
        func hitch(_ what: String) { print(String(format: "          longest gap %.0f ms, %.0f MB (%.0f MB graphics)  %@", s.frames.longest * 1000, Platform.footprint(), Double(s.renderer?.device.currentAllocatedSize ?? 0) / 1_048_576, what)); s.frames.longest = 0 }
        func picture(_ name: String) async { let gap = s.frames.longest; check(snapshot(s, to: "\(folder)/\(name).png"), "picture \(name)"); await wait(0.3); s.frames.longest = gap }

        // Loading, with a heartbeat that shows how long the main thread was ever blocked.
        let pulse = Task { while !Task.isCancelled { await wait(0.004); longest = max(longest, Date().timeIntervalSince(last)); last = Date() } }
        check(await until(20) { s.screen == .title }, "title reached"); pulse.cancel(); hitch("first frames, behind the loading art")
        print(String(format: "loading blocked the main thread for at most %.0f ms", longest * 1000))
        check(!s.hasSave && s.menu.first?.title == "New Game", "a torn save offers a new game only")
        await wait(0.5); await picture("1-title")
        await choose("Wardrobe"); check(s.deck.top == .wardrobe, "the wardrobe opens from the title"); await wait(0.6)
        await tap(.tabRight); await tap(.tabRight); await tap(.tabRight); await tap(.right); await tap(.right); await tap(.accept)
        check(store.closet.wardrobe.outfit != Outfit(), "a new cut of clothes is worn and saved"); await wait(0.4); await picture("1-wardrobe"); await tap(.back); check(!s.deck.isUp, "the wardrobe closes")
        hitch("the wardrobe")

        await choose("New Game")
        check(await until(3) { s.screen == .playing && !s.curtain }, "new game starts")
        check(store.progress == Progress(), "a fresh journey is on disk"); hitch("title to play")
        check(s.deck.top == .story(.opening), "the opening pages are up"); await picture("2-opening")
        for _ in 0..<12 where s.deck.isUp { await tap(.accept) }
        check(!s.deck.isUp, "the pages can be turned to the end")
        _ = await until(4) { s.world?.cutscene != nil }; await wait(0.8); check(s.world?.cutscene != nil, "the arrival is staged"); await picture("2-arrival")
        s.input.key(.jump, down: true); _ = await until(4) { s.world?.cutscene == nil }; s.input.key(.jump, down: false)
        check(s.world?.cutscene == nil, "holding Jump leaves the scene"); hitch("story and first scene")
        await wait(1); let start = s.world?.player.position ?? .zero
        s.input.key(.up, down: true); await wait(1.2)
        check((s.world?.player.position ?? start).z < start.z - 4, "running moves Daka forward")
        s.resignActive()
        check(s.screen == .paused, "losing focus pauses")
        await wait(0.4); await picture("2-paused"); s.enterForeground(); await choose("Resume")
        let held = s.world?.player.position ?? .zero; await wait(0.8)
        check(s.screen == .playing && simd_distance(s.world?.player.position ?? .zero, held) < 1, "a key held through a focus loss is not stuck")
        s.input.key(.up, down: false); await picture("3-play")

        await tap(.pause); await choose("Journal"); check(s.deck.top == .journal, "the journal opens"); await wait(0.3); await picture("4-journal"); await tap(.back)
        check(s.screen == .paused, "and closes back to pause"); await choose("Settings"); check(s.sheet == .settings, "settings open")
        await tap(.tabRight); await tap(.tabRight); await tap(.right); await picture("4-settings"); await tap(.back); check(s.sheet == nil && s.screen == .paused, "settings close back to pause")
        await choose("Quit to title"); check(await until(3) { s.screen == .title && !s.curtain }, "quit to title")
        hitch("quit")
        check(s.hasSave && (store.progress?.playTime ?? 0) > 1 && store.settings == s.settings, "journey and settings were saved")

        // A later save, written as an older version with one entry missing and one unknown tool.
        store.progress = nil
        own.set(Data(#"{"checkpoint":\#(later(s)),"glimmers":140,"tools":[0,1,2,9],"litLanterns":[0,1],"collected":[],"finished":false,"playTime":900}"#.utf8), forKey: SaveStore.progressKey)
        await choose("Continue"); check(await until(3) { s.screen == .playing && !s.curtain }, "continue starts"); hitch("continue")
        if let w = s.world, let cp = w.level.checkpoints.first(where: { $0.index == later(s) }) {
            check(simd_distance(w.player.position, cp.position) < 1.5, "Daka stands at checkpoint \(cp.index), region \(cp.region)")
            check(w.progress.tools.count == 3 && w.progress.glimmers == 140 && w.progress.maxHealth == 5 && w.progress.litLanterns == [0, 1], "tools, glimmers and lanterns came back")
            for o in w.level.objects { if case .gate(let i) = o.kind {
                let shut = w.collision.raycast(origin: o.position + Vec3(0, 1.2, 0) + yawForward(o.yaw) * 1.5, direction: -yawForward(o.yaw), maxDistance: 3) != nil
                check(shut == (i > 1), "gate for lantern \(i) is \(shut ? "shut" : "open")")
            } }
        }
        await wait(1.5); await picture("5-continue")
        // Resizing while playing, as a folding phone does it.
        if let window = NSApplication.shared.windows.first(where: { $0.contentView != nil && $0.isVisible }) {
            let before = window.frame, keep = s.world?.progress.glimmers
            s.input.key(.up, down: true)
            for (w, h) in [(466.0, 678.0), (678, 466), (669, 951), (951, 669)] {
                window.setContentSize(NSSize(width: w, height: h)); await wait(0.7)
                check(s.screen == .playing && s.input.touch.layout.size.width == w, "plays on at \(Int(w)) x \(Int(h))")
            }
            s.input.key(.up, down: false); window.setFrame(before, display: true); await wait(0.5)
            check((s.world?.progress.glimmers ?? 0) >= keep ?? 0, "nothing is lost by folding"); hitch("folding four times")
        }

        // Walk about, leaving and returning now and then, and see whether memory settles.
        var sizes: [Double] = [], frames = s.frames.count; let walking = Date()
        while Date().timeIntervalSince(walking) < walk {
            for k in [GameKey.up, .left, .down, .right] { s.input.key(k, down: true); await tap(.jump); await tap(.attack); await tap(.tool); await wait(0.6); await tap(.dash); s.input.key(k, down: false) }
            if sizes.count % 4 == 3 { await tap(.pause); await choose("Quit to title"); _ = await until(3) { s.screen == .title && !s.curtain }; hitch("quit"); await choose("Continue"); _ = await until(3) { s.screen == .playing && !s.curtain }; hitch("continue") }
            let n = s.frames.count; sizes.append(Platform.footprint())
            print(String(format: "%6.2f s  %.0f MB  %d frames", Date().timeIntervalSince(began), sizes[sizes.count - 1], n - frames)); frames = n; hitch("walking")
        }
        if sizes.count > 5 { check(sizes[sizes.count - 1] - sizes[2] < 25, String(format: "memory grew %.1f MB after settling", sizes[sizes.count - 1] - sizes[2])) }
        print("rehearsal finished, \(failures) failures"); fflush(stdout)
        own.removePersistentDomain(forName: suite); NSApplication.shared.terminate(nil)
    }

    /// The first checkpoint of the third region.
    private static func later(_ s: GameSession) -> Int { s.world?.level.checkpoints.first { $0.region == 2 }?.index ?? 0 }

    /// The current world as the renderer draws it, with the interface on top.
    private static func snapshot(_ s: GameSession, to path: String) -> Bool {
        let size = CGSize(width: 1280, height: 720), layout = ControlLayout(size: size, insets: .init(), userScale: s.settings.controlSize)
        guard let world = photograph(s, width: 2560, height: 1440) else { return false }
        let r = ImageRenderer(content: ZStack { Image(decorative: world, scale: 2); InterfaceView(session: s, layout: layout) }.frame(width: size.width, height: size.height).environment(\.still, true)); r.scale = 2
        guard let image = r.cgImage, let out = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, "public.png" as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(out, image, nil); return CGImageDestinationFinalize(out)
    }
    private static func photograph(_ s: GameSession, width: Int, height: Int) -> CGImage? {
        guard let renderer = s.renderer, let scene = s.scene() else { return nil }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: width, height: height, mipmapped: false)
        d.usage = .renderTarget; d.storageMode = .shared
        guard let t = renderer.device.makeTexture(descriptor: d) else { return nil }
        renderer.scalers.blocks = true; defer { renderer.scalers.blocks = false }
        for _ in 0..<16 {                                   // enough for the upscaler to settle
            guard let cb = renderer.queue.makeCommandBuffer() else { return nil }
            renderer.encode(scene: scene, to: t, commandBuffer: cb); cb.commit(); cb.waitUntilCompleted()
        }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        t.getBytes(&bytes, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let data = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue), provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
#endif
