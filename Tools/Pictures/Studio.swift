import CoreText
import ImageIO
import Metal
import SwiftUI
import simd

/// One line of the list: a name, then `key=value` words.
struct View3D {
    var name: String, words: [String: String] = [:]
    init?(_ line: Substring) {
        let parts = line.split(separator: " ").map(String.init)
        guard let first = parts.first, !first.hasPrefix("#") else { return nil }
        name = first
        for p in parts.dropFirst() { let kv = p.split(separator: "=", maxSplits: 1).map(String.init); words[kv[0]] = kv.count > 1 ? kv[1] : "yes" }
    }
    subscript(_ key: String) -> String? { words[key] }
    func numbers(_ key: String) -> [Float] { words[key]?.split(separator: ",").compactMap { Float($0) } ?? [] }
    func number(_ key: String, _ fallback: Float) -> Float { numbers(key).first ?? fallback }
}

/// Plays each view up to its moment with the buttons a player has, then draws the last frames and lays the interface over them.
final class Studio {
    let size: CGSize, scale: Double, level = LevelData.build()
    private let device: MTLDevice, renderer: Renderer, target: MTLTexture, width: Int, height: Int
    private static let suite = "pictures", kept = 28          // frames drawn before the picture counts, for the upscaler and the exposure to settle
    private var tiles: [(String, CGImage)] = []

    init(size: CGSize, scale: Double) throws {
        self.size = size; self.scale = scale; width = Int(size.width * scale); height = Int(size.height * scale)
        guard let dev = MTLCreateSystemDefaultDevice() else { throw RendererError.noDevice }
        device = dev; renderer = try Renderer(device: dev, shaderSource: ShaderSource.load(from: URL(filePath: "Engine/Shaders")))
        var s = GameSettings(); GameSettings.Preset.cinematic.apply(to: &s); renderer.settings = s.render()          // a choice every player has
        try renderer.load(meshes: MeshLibrary.build(), level: level, skinned: MeshLibrary.heroSkin(Outfit()))
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: width, height: height, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead, .shaderWrite]; d.storageMode = .shared
        guard let t = dev.makeTexture(descriptor: d) else { throw RendererError.noDevice }
        target = t
    }

    func run(_ list: String, to folder: String, only: [String]) throws -> Bool {
        let views = try String(contentsOfFile: list, encoding: .utf8).split(separator: "\n").compactMap(View3D.init).filter { v in only.isEmpty || only.contains { v.name.hasPrefix($0) } }
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        var ok = !views.isEmpty, sheet = 0
        for v in views {
            let began = Date(), path = "\(folder)/\(v.name).png"
            try? FileManager.default.removeItem(atPath: path)          // no old picture may pass for a new one
            guard let image = paint(v), Self.save(image, path) else { print("FAILED", v.name); ok = false; continue }
            print("\(v.name)  \(image.width) x \(image.height)", String(format: "%.1f s", Date().timeIntervalSince(began)))
            tiles.append((v.name, image)); if tiles.count == 6 { contactSheet("\(folder)/sheet\(sheet).png"); sheet += 1 }
        }
        if !tiles.isEmpty { contactSheet("\(folder)/sheet\(sheet).png") }
        UserDefaults(suiteName: Self.suite)?.removePersistentDomain(forName: Self.suite)
        return ok
    }

    // MARK: One picture

    private func paint(_ v: View3D) -> CGImage? {
        autoreleasepool {
            let layout = ControlLayout(size: size, insets: .init(top: 0, leading: 62, bottom: 21, trailing: 62))          // the notch and home bar of a 6.9 inch phone on its side
            guard let own = UserDefaults(suiteName: Self.suite) else { return nil }
            own.removePersistentDomain(forName: Self.suite); let store = SaveStore(defaults: own)
            var closet = Closet(); if v["do"] == "wardrobe" { closet.wardrobe = Self.wardrobe(v); closet.seen = [ScarfPattern.dots.key] }
            store.closet = closet
            let session = GameSession(store: store); session.settings.guide = v["guide"] != "off"; session.settings.hour = v.numbers("hour").first
            session.input.touch.layout = layout; session.stage(.playing)
            renderer.replace(skinned: MeshLibrary.heroSkin(closet.wardrobe.outfit))
            let scenes: [FrameScene]
            if v["do"] == "wardrobe" {
                session.stage(.title); session.deck.show(.wardrobe); session.deck.wardrobe.part = WardrobePart(rawValue: Int(v.number("part", 0))) ?? .hat; session.deck.wardrobe.item = Int(v.number("item", 2)); session.deck.wardrobe.yaw = v.number("turn", 0.4)
                let window = WardrobeScreen.window(layout), up = session.deck.wardrobe.part.closeUp && v["far"] == nil
                HeroPreview.reset()
                scenes = (0..<90).map { i in HeroPreview.scene(outfit: closet.wardrobe.outfit, yaw: session.deck.heroYaw(0, .touch), time: Float(i) / 60, dt: 1 / 60, closeUp: up, aspect: Float(window.width / max(window.height, 1))).framed(in: window, of: size) }.suffix(Self.kept)
            } else { scenes = play(v, session) }
            guard !scenes.isEmpty, let world = photograph(scenes) else { return nil }
            if v["hud"] == "off" { return world }
            let r = ImageRenderer(content: ZStack { Image(decorative: world, scale: scale); InterfaceView(session: session, layout: layout) }.frame(width: size.width, height: size.height).environment(\.still, true))
            r.scale = scale; r.isOpaque = true; return r.cgImage
        }
    }

    /// Runs the world to the wanted moment and returns its last frames. The session's HUD is left as the game would show it then.
    private func play(_ v: View3D, _ session: GameSession) -> [FrameScene] {
        let (world, drive, done) = Direction.of(v, level: level), guide = Guide(level: level)
        world.restore(hour: v.numbers("hour").first); world.camera.style = v["style"].flatMap(CameraStyle.init) ?? .automatic
        let view = v.numbers("view"), fixed = v.numbers("cam"), letGo = v.number("hold", 999), most = Int(v.number("most", 90) * 60)
        guide.enabled = session.settings.guide
        var last: [FrameScene] = [], input = InputState(), pressed: [(PadButton, Int)] = [], i = 0, after = Int(v.number("after", 0) * 60), found = false
        while i < most {
            input = drive(world, Float(i) / 60)
            let want = fixed.count > 1 ? fixed : view.count > 1 ? [world.player.yaw + view[0], view[1]] : [], c = world.camera
            if want.count > 1, Float(i) / 60 < letGo {                   // a thumb on the glass turns the camera and holds it there: cam=yaw,pitch in the world, view=yaw,pitch from behind Daka
                input.look = Vec2(wrapAngle(c.yaw - want[0]), c.pitch - want[1]) * 0.3
            }
            for (b, down) in [(PadButton.attack, input.attackPressed || input.attackHeld), (.jump, input.jumpPressed || input.jumpHeld), (.dash, input.dashPressed || input.dashHeld), (.tool, input.toolPressed || input.toolHeld)] where down { pressed.append((b, i)) }
            world.step(dt: 1 / 60, input: input); _ = world.drainEvents(); i += 1
            session.hud.update(from: world); guide.update(world: world, dt: 1 / 60); session.hud.show(guide, world: world, device: .touch)
            var s = world.buildScene(); if !world.cutscenes.isPlaying { guide.emit(into: &s) }
            last.append(s); if last.count > Self.kept { last.removeFirst() }
            if !found, i >= Self.kept, done(world, Float(i) / 60) { found = true }
            if found { if after == 0 { break }; after -= 1 }
        }
        if !found { print("  \(v.name): the moment never came"); return [] }
        let p = world.player
        print(String(format: "  %@ after %.2f s, Daka at %.1f %.1f %.1f yaw %.2f, camera yaw %.2f, %.1f m away, region %d, %@", v.name, Float(i) / 60, p.position.x, p.position.y, p.position.z, p.yaw, world.camera.yaw, simd_distance(world.camera.state.position, p.chest), world.region, "\(p.action.move) \(p.action.phase)"))
        if !session.settings.guide { session.hud.guide = nil }
        let touch = session.input.touch, layout = touch.layout                  // thumbs where the player has them
        touch.rideVisible = session.hud.ride != nil; touch.swapVisible = session.hud.toolCount > 1; touch.pillVisible = session.hud.prompt != nil
        if input.move != .zero { let m = input.move / max(simd_length(input.move), 1) * 0.9; touch.began(1, at: CGPoint(x: layout.dpad.center.x + layout.dpad.radius * CGFloat(m.x), y: layout.dpad.center.y - layout.dpad.radius * CGFloat(m.y))) }
        for (b, at) in pressed.suffix(1) where i - at < 9 { if let d = layout.discs[b] { touch.began(2, at: d.center) } }
        return last
    }

    private static func wardrobe(_ v: View3D) -> Wardrobe {
        var w = Wardrobe(); w.earned = [Headwear.flowerCrown.key, Dye.dusk.key, ScarfPattern.dots.key]; if let d = v["dye"], let dye = Dye.allCases.first(where: { "\($0)" == d }) { w.outfit.dye = dye }
        if let h = v["hat"], let hat = Headwear.allCases.first(where: { "\($0)" == h }) { w.outfit.headwear = hat }; if let s = v["scarf"], let scarf = ScarfPattern.allCases.first(where: { "\($0)" == s }) { w.outfit.scarfPattern = scarf }
        return w
    }

    // MARK: Pixels

    private func photograph(_ scenes: [FrameScene]) -> CGImage? {
        renderer.scalers.blocks = true
        for (i, scene) in scenes.enumerated() {
            guard let cb = renderer.queue.makeCommandBuffer() else { return nil }
            var s = scene; if i == 0 { s.cameraCut = true }
            renderer.encode(scene: s, to: target, commandBuffer: cb); cb.commit(); cb.waitUntilCompleted()
            if let e = cb.error { print("GPU error:", e); return nil }
        }
        var px = [UInt8](repeating: 0, count: width * height * 4)
        target.getBytes(&px, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let data = CGDataProvider(data: Data(px) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue), provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
    /// PNG in sRGB without an alpha channel, as the store asks.
    static func save(_ image: CGImage, _ path: String) -> Bool {
        guard let c = canvas(image.width, image.height) else { return false }
        c.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let flat = c.makeImage(), let out = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, "public.png" as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(out, flat, nil); return CGImageDestinationFinalize(out)
    }
    private static func canvas(_ w: Int, _ h: Int) -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue); c?.interpolationQuality = .high; return c
    }
    private func contactSheet(_ path: String) {
        let w = 980, h = w * height / width, rows = (tiles.count + 1) / 2
        defer { tiles = [] }
        guard let c = Self.canvas(w * 2, h * rows) else { return }
        for (i, t) in tiles.enumerated() {
            let x = i % 2 * w, y = h * (rows - 1 - i / 2); c.draw(t.1, in: CGRect(x: x, y: y, width: w - 4, height: h - 4))
            c.textPosition = CGPoint(x: x + w / 2 - 60, y: y + 8)
            CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: t.0, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Menlo-Bold" as CFString, 18, nil), NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 1, green: 1, blue: 0.4, alpha: 1)])), c)
        }
        if let image = c.makeImage() { _ = Self.save(image, path) }
    }

    static func places() {
        let l = LevelData.build()
        func at(_ p: Vec3) -> String { String(format: "%.1f,%.1f,%.1f", p.x, p.y, p.z) }
        for c in l.checkpoints { print("checkpoint \(c.index) region \(c.region) \(at(c.position)) yaw \(String(format: "%.2f", c.yaw))") }
        for (i, r) in l.rides.roads.enumerated() { print("road \(i): \(Int(r.length)) m, \(r.line.count) points, \(at(r.line[0])) to \(at(r.line[r.line.count - 1]))") }
        for e in l.enemies { print("foe \(e.id) \(e.kind) \(at(e.position))") }
    }
}
