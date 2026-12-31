import CoreGraphics
import Foundation
import ImageIO
import Metal
import simd

/// Contact sheets of Daka: `harness hero out.png sheet [cell width] [cell height]`.
final class HeroLab {
    let r: Renderer, w: Int, h: Int, target: MTLTexture
    var cells: [CGImage] = []

    init(_ w: Int, _ h: Int, meshes: [MeshID: MeshData] = [:], level: LevelData = LevelData()) throws {
        let dev = MTLCreateSystemDefaultDevice()!; self.w = w; self.h = h
        r = try Renderer(device: dev, shaderSource: shaderSource()); r.settings.dynamicResolution = false; r.settings.renderScale = 1; r.settings.upscaler = .metalFXTemporal
        try r.load(meshes: meshes, level: level)
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: w, height: h, mipmapped: false); d.usage = [.renderTarget, .shaderRead, .shaderWrite]; d.storageMode = .shared
        target = dev.makeTexture(descriptor: d)!
    }
    func shoot(frames: Int = 14, _ scene: (Int) -> FrameScene) {
        for i in 0..<frames {
            var s = scene(i); if i == 0 { s.cameraCut = true }
            let cb = r.queue.makeCommandBuffer()!; r.encode(scene: s, to: target, commandBuffer: cb); cb.commit(); cb.waitUntilCompleted(); if let e = cb.error { print("GPU error:", e) }
        }
        var px = [UInt8](repeating: 0, count: w * h * 4); target.getBytes(&px, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
        cells.append(CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info)!.makeImage()!)
    }
    func write(_ path: String, columns: Int) {
        let rows = (cells.count + columns - 1) / columns
        let c = CGContext(data: nil, width: w * columns, height: h * rows, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        for (i, x) in cells.enumerated() { c.draw(x, in: CGRect(x: i % columns * w, y: (rows - 1 - i / columns) * h, width: w, height: h)) }
        let to = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(to, c.makeImage()!, nil); CGImageDestinationFinalize(to); print("wrote", path, r.stats)
    }

    /// Plain studio light, the hero in his bind pose.
    static func bare(eye: Vec3, at: Vec3, fov: Float, face: FaceExpression = .calm, mesh: SkinnedMeshID = .hero, bones: [simd_float4x4]? = nil) -> FrameScene {
        var s = FrameScene(); s.camera.position = eye; s.camera.target = at; s.camera.fovY = fov; s.focus = Vec3(0, 0, 0)
        s.look.sunDirection = Vec3(0.5, 0.7, -0.75).unit; s.look.fogDensity = 0; s.look.skyZenith = Vec3(0.25, 0.3, 0.4); s.look.skyHorizon = Vec3(0.55, 0.58, 0.62)
        let bones = bones ?? .init(repeating: .identity, count: HeroJoint.count)
        for (m, k) in mesh == .hero ? [(SkinnedMeshID.hero, UInt64(1)), (.heroFace, UInt64(2))] : mesh == .heroMid ? [(SkinnedMeshID.heroMid, UInt64(1)), (.heroFaceMid, UInt64(2))] : [(mesh, UInt64(1))] { s.skinned.append(SkinnedInstance(mesh: m, bones: bones, key: k, expression: face)) }
        return s
    }
    /// Standing still with a face on, his staff out of the picture; `view` gets the middle of his head.
    static func posed(_ o: Outfit, _ face: FaceExpression, _ view: (Vec3) -> FrameScene) -> FrameScene {
        var p = HeroPose(), k = HeroSkeleton(); p.face = face; k.solve(p, root: .identity, eyes: .zero, breath: 0); var b = k.bones; for j in [HeroJoint.staff, .lantern] { b[j.rawValue] = .translation(Vec3(0, -50, 0)) }
        var f = view(k[.head].point(HeroBind.skull)); for i in f.skinned.indices { f.skinned[i].bones = b; f.skinned[i].expression = face }; return f
    }
    /// Ground and wall of one quiet grey, seen from `yaw`.
    static func studio(_ yaw: Float, _ far: Float, _ eye: Float, _ at: Float, _ fov: Float) -> FrameScene {
        var f = FrameScene(); f.camera.position = Vec3(sin(yaw) * far, eye, -cos(yaw) * far); f.camera.target = Vec3(0, at, 0); f.camera.fovY = fov
        f.look.sunDirection = simd_float4x4.rotY(-yaw).direction(Vec3(-0.5, 0.75, -0.65)).unit; f.look.fogDensity = 0; f.look.exposure = 0.72; f.look.skyZenith = Vec3(0.30, 0.33, 0.40); f.look.skyHorizon = Vec3(0.55, 0.57, 0.60)
        let back = Vec3(-sin(yaw), 0, cos(yaw)); f.instances = [RenderInstance(mesh: .heroLeg, transform: .identity, key: 901, tint: Vec4(0.62, 0.62, 0.66, 1)), RenderInstance(mesh: .heroLeg, transform: .translation(back * 5) * .alignUp(-back), key: 902, tint: Vec4(0.62, 0.62, 0.66, 1))]; return f
    }
    static func run(_ a: [String]) throws {
        let out = a[0], sheet = a.count > 1 ? a[1] : "bind", w = a.count > 2 ? Int(a[2])! : 640, h = a.count > 3 ? Int(a[3])! : 640
        let lab = try HeroLab(w, h); var o = Outfit()
        func dress() { let t = Date(); let m = MeshLibrary.heroSkin(o); let ms = Date().timeIntervalSince(t) * 1000; lab.r.replace(skinned: m); print(String(format: "%.1f ms,", ms), [SkinnedMeshID.hero, .heroFace, .heroMid, .heroFaceMid, .heroFar].map { "\($0) \(m[$0]!.mesh.indices.count / 3) triangles \(m[$0]!.mesh.vertices.count) vertices" }.joined(separator: ", ")) }
        func orbit(_ yaw: Float, _ far: Float, _ y: Float, _ rise: Float = 0) -> Vec3 { Vec3(sin(yaw) * far, y + rise, -cos(yaw) * far) }
        switch sheet {
        case "count":
            for d in [Float(1), 0.6, 0.34] {
                let c = HeroPalette(o); var line = "detail \(d):", last = 0; var s = HeroSculpt(detail: d)
                func mark(_ n: String) { let t = s.out.mesh.indices.count / 3; line += " \(n) \(t - last)"; last = t }
                s.head(o, c); mark("head"); s.hair(o, c); mark("hair"); s.headwear(o, c); mark("hat"); s.trousers(c); mark("trousers"); s.boot(1, c); s.boot(-1, c); mark("boots"); s.neck(c); s.forearm(1, .jacket, c); s.forearm(-1, .jacket, c); mark("forearms"); s.hand(1, c); s.hand(-1, c); mark("hands")
                s.jacket(c); mark("jacket"); s.cape(c); mark("cape"); s.coat(c); mark("coat"); s.tunic(c); mark("tunic"); s.belt(o.cut, c); mark("belt"); s.satchel(o.cut, c); mark("satchel"); s.scarf(o, c); mark("scarf"); s.staff(o, c); mark("staff"); print(line)
            }
            for (id, m) in MeshLibrary.heroSkin(o).sorted(by: { $0.key.rawValue < $1.key.rawValue }) { print("\(id): \(m.mesh.indices.count / 3) triangles, \(m.mesh.vertices.count) points") }
            var worst = 0.0, sum = 0.0, times = 0.0                                              // every hat with every hair and cut
            for hat in Headwear.allCases { for hair in HairStyle.allCases { for cut in Cut.allCases {
                var x = Outfit(); x.headwear = hat; x.hair = hair; x.cut = cut; let t = Date(); _ = MeshLibrary.heroSkin(x); let ms = Date().timeIntervalSince(t) * 1000; worst = max(worst, ms); sum += ms; times += 1
            } } }
            print("dressing all three levels of detail: \(sum / times) ms on average, \(worst) ms at worst")
            for h in HairStyle.allCases { var s = HeroSculpt(detail: 1); o.hair = h; s.hair(o, HeroPalette(o)); print(h, s.out.mesh.indices.count / 3) }
            for h in Headwear.allCases { var s = HeroSculpt(detail: 1); o.headwear = h; s.headwear(o, HeroPalette(o)); print(h, s.out.mesh.indices.count / 3) }
        case "measure":                                                                          // grip, feet and folds in every move
            var poses: [[simd_float4x4]] = []
            for (set, acts) in HeroAct.sets.sorted(by: { $0.key < $1.key }) { for act in acts {
                let m = HeroMeasure(act); poses += m.poses; print(set, act.name, String(format: "grip %.4f, fingers %.4f, feet slip %.3f m/s, sink %.4f", m.grip, m.finger, m.slip, m.sunk))
            } }
            for cut in Cut.allCases { o.cut = cut; for (id, m) in MeshLibrary.heroSkin(o).sorted(by: { $0.key.rawValue < $1.key.rawValue }) { let s = HeroMeasure.stretch(m, poses); print(cut, id, String(format: "stretch %.2f, worst %.2f at %.3f %.3f %.3f", s.most, s.worst, s.at.x, s.at.y, s.at.z), s.parts.sorted { $0.value > $1.value }.prefix(12).map { "\(HeroJoint(rawValue: $0.key).map { "\($0)" } ?? "\($0.key)") \(($0.value * 10).rounded() / 10)" }.joined(separator: ", ")) } }
        case "worlds":                                                                          // play distance in the four worlds, by day and by moonlight
            let level = LevelData.build(), lab = try HeroLab(w, h, meshes: MeshLibrary.build(), level: level); lab.r.replace(skinned: MeshLibrary.heroSkin(o))
            for (at, yaw) in [(Vec3(-6.4, 5, -99.4), Float(1.3)), (Vec3(28.3, 12, -391.3), -0.51), (Vec3(185.8, 36.5, -561), -0.09), (Vec3(2.8, 46, -782), 0.66)] { for night in [false, true] {
                let world = World(level: level); world.player.teleport(to: at, yaw: yaw); world.camera.snap(behind: world.player); var i = InputState(); var n = 0
                lab.shoot(frames: 70) { _ in
                    n += 1; i.move = n > 24 ? Vec2(0.25, 1) : .zero; world.step(dt: 1 / 60, input: i); var f = world.buildScene()
                    if night { f.look.sunDirection = Vec3(0.4, 0.8, 0.35).unit; f.look.sunColor = Vec3(0.30, 0.40, 0.62); f.look.ambientSky = f.look.ambientSky * Vec3(0.20, 0.24, 0.36); f.look.ambientGround = f.look.ambientGround * 0.2; f.look.skyZenith = Vec3(0.010, 0.018, 0.05); f.look.skyHorizon = Vec3(0.05, 0.08, 0.15); f.look.fogColor = Vec3(0.05, 0.08, 0.15); f.look.starAmount = 1 }
                    return f
                }
            } }
            lab.write(out, columns: 2)
        case "face", "talk":                                                                     // every feeling side by side, close or as far as one stands to talk
            if a.count > 4, let h = Headwear(rawValue: a[4]) { o.headwear = h }; dress(); let far: Float = sheet == "face" ? 1.5 : 3.4
            let all: [FaceExpression] = [.none, .calm, .grin, .happy, .laughing, .sad, .worried, .angry, .surprised, .afraid, .effort, .hurt, .proud, .cold, .shut, .surprised * 0.5]
            for (i, e) in all.enumerated() {
                var p = HeroPose(), k = HeroSkeleton(); p.face = e; k.solve(p, root: .identity, eyes: .zero, breath: 0); var b = [simd_float4x4](repeating: .identity, count: HeroJoint.count); let j = HeroJoint.jaw.rawValue; b[j] = k[.head].inverse * k[.jaw]
                let yaw: Float = i % 3 == 0 ? 0.05 : i % 3 == 1 ? 0.45 : -0.55; lab.shoot { _ in Self.bare(eye: orbit(yaw, far, 1.45), at: Vec3(0, 1.44, 0), fov: sheet == "face" ? 0.25 : 0.30, face: e, bones: b) }
            }
            lab.write(out, columns: 4)
        case "head":
            if a.count > 4, let h = HairStyle(rawValue: a[4]) { o.hair = h }; dress()
            for yaw in [Float(0), 0.6, 1.57, 2.6] { lab.shoot { _ in Self.bare(eye: orbit(yaw, 1.5, 1.46), at: Vec3(0, 1.45, 0), fov: 0.27) } }
            lab.write(out, columns: 4)
        case "hats":
            for hat in Headwear.allCases { o.headwear = hat; dress(); for yaw in [Float(0.5), 2.6] { lab.shoot { _ in Self.bare(eye: orbit(yaw, 2, 1.50, 0.15), at: Vec3(0, 1.48, 0), fov: 0.27) } } }
            lab.write(out, columns: 4)
        case "hair":
            for style in HairStyle.allCases { o.hair = style; o.headwear = .bare; dress(); for yaw in [Float(0.4), 1.5, 3.1] { lab.shoot { _ in Self.bare(eye: orbit(yaw, 2, 1.45, 0.1), at: Vec3(0, 1.43, 0), fov: 0.24) } } }
            lab.write(out, columns: 6)
        case "turn":                                                                             // front, three-quarter, side and back before a plain wall
            if a.count > 4, let c = Cut(rawValue: a[4]) { o.cut = c }; if a.count > 5, let h = Headwear(rawValue: a[5]) { o.headwear = h }; if a.count > 6, let h = HairStyle(rawValue: a[6]) { o.hair = h }
            let lab = try HeroLab(w, h, meshes: [.heroLeg: floor]); lab.r.replace(skinned: MeshLibrary.heroSkin(o))
            for yaw in [Float(0), 0.75, 1.57, 3.14] {
                let rig = HeroRig(); var c = HeroCues(); c.outfit = o; rig.cues = c; for _ in 0..<50 { rig.update(HeroAct.still(), dt: 1 / 60) }
                lab.shoot(frames: 12) { _ in rig.update(HeroAct.still(), dt: 1 / 60); var f = HeroLab.studio(yaw, 5, 1.05, 0.92, 0.42); rig.emit(into: &f, opacity: 1); return f }
            }
            lab.write(out, columns: 4)
        case "key":                                                                              // the Lantern Key in his hand: all of it from four sides, then the lamp, the bit, the bow and the grip: key [lantern] [flame]
            if a.count > 4, let l = LanternShape(rawValue: a[4]) { o.lantern = l }; if a.count > 5, let f = FlameColour(rawValue: a[5]) { o.flame = f }
            let lab = try HeroLab(w, h, meshes: [.heroLeg: floor]); lab.r.replace(skinned: MeshLibrary.heroSkin(o)); let rig = HeroRig(); var c = HeroCues(); c.outfit = o; rig.cues = c; for _ in 0..<80 { rig.update(HeroAct.still(), dt: 1 / 60) }
            func on(_ y: Float, _ out: Float = 0) -> Vec3 { rig.skeleton[.staff].point(HeroBind.staff + Vec3(0, y, 0) + HeroBind.bitOut * out) }
            for (at, yaw, far) in [(Vec3(0.1, 0.92, 0), Float(0), Float(4.6)), (Vec3(0.1, 0.92, 0), 0.7, 4.6), (Vec3(0.1, 0.92, 0), 1.57, 4.6), (Vec3(0.1, 0.92, 0), 3.14, 4.6), (on(0.66, 0.04), 0.1, 1.5), (on(0.66, 0.04), 2.7, 1.5), (on(-0.66), 0.2, 1.2), (on(0.22), 0.5, 1.1)] {
                lab.shoot(frames: 12) { _ in rig.update(HeroAct.still(), dt: 1 / 60); var f = HeroLab.studio(yaw, 5, 1, 1, 0.42); f.camera.position = at + Vec3(sin(yaw) * far, 0.08 * far, -cos(yaw) * far); f.camera.target = at; rig.emit(into: &f, opacity: 1, near: true); return f }
            }
            lab.write(out, columns: 4)
        case "lods":                                                                             // both versions at the distance where one takes over from the other
            let lab = try HeroLab(w, h, meshes: [.heroLeg: floor]); let all = MeshLibrary.heroSkin(o); lab.r.replace(skinned: all)
            for (far, a, b) in [(Float(2.3), SkinnedMeshID.hero, SkinnedMeshID.heroMid), (8, .heroMid, .heroFar)] { for yaw in [Float(0.4), 2.8] { for id in [a, b] {
                let rig = HeroRig(); var c = HeroCues(); c.outfit = o; rig.cues = c; for _ in 0..<50 { rig.update(HeroAct.still(), dt: 1 / 60) }
                lab.shoot(frames: 12) { _ in
                    rig.update(HeroAct.still(), dt: 1 / 60); var f = HeroLab.studio(yaw, far / tan(0.45), 1.3, 0.9, 0.9); rig.emit(into: &f, opacity: 1, near: id == .hero)
                    f.skinned.removeAll { $0.mesh == .hero || $0.mesh == .heroMid || $0.mesh == .heroFar || $0.mesh == .heroFace || $0.mesh == .heroFaceMid }
                    for m in id == .hero ? [SkinnedMeshID.hero, .heroFace] : id == .heroMid ? [.heroMid, .heroFaceMid] : [.heroFar] { f.skinned.append(SkinnedInstance(mesh: m, bones: rig.skeleton.bones, key: UInt64(700 + m.rawValue), expression: FaceExpression.calm)) }
                    return f
                }
            } } }
            lab.write(out, columns: 4)
        case "parts":                                                                            // standing still, seen close: chest, back, hands, belt, knees, boots
            if a.count > 4, let c = Cut(rawValue: a[4]) { o.cut = c }; if a.count > 5, let d = Dye(rawValue: a[5]) { o.dye = d }
            let lab = try HeroLab(w, h, meshes: [.heroLeg: Self.floor]); lab.r.replace(skinned: MeshLibrary.heroSkin(o)); let rig = HeroRig(); var c = HeroCues(); c.outfit = o; rig.cues = c; for _ in 0..<80 { rig.update(HeroAct.still(), dt: 1 / 60) }
            var b = FrameScene(); rig.emit(into: &b, opacity: 1); let bones = b.skinned[0].bones; func on(_ j: HeroJoint, _ p: Vec3) -> Vec3 { bones[j.rawValue].point(p) }
            let hold = Vec3(0, 0, 0), R = on(.handR, HeroBind.wrist(1)), L = on(.handL, HeroBind.wrist(-1)); _ = hold
            for (at, yaw, far) in [(Vec3(0, 1.10, 0), Float(0.35), Float(1.5)), (Vec3(0, 1.08, 0), 2.9, 1.5), (R, 0.3, 0.7), (R, 1.9, 0.7), (L, -0.6, 0.7), (L, -2.2, 0.7), (Vec3(0, 0.86, 0), 0.4, 1.1), (Vec3(0, 0.86, 0), 2.7, 1.1), (Vec3(0, 0.45, 0), 0.4, 1.1), (Vec3(0, 0.12, 0), 0.7, 1.1), (Vec3(0, 0.16, 0), 2.6, 1.1), (Vec3(0, 1.22, 0), 1.2, 1.1)] {
                lab.shoot(frames: 10) { _ in rig.update(HeroAct.still(), dt: 1e-4); var f = HeroLab.studio(yaw, 5, 1, 1, 0.36); f.camera.position = at + Vec3(sin(yaw) * far, 0.12 * far, -cos(yaw) * far); f.camera.target = at; rig.emit(into: &f, opacity: 1, near: true); return f }
            }
            lab.write(out, columns: 4)
        case "close":                                                                            // his head from all round, standing still, without the staff: close [hair] [colour] [hat] [cut] [far]
            if a.count > 4, let h = HairStyle(rawValue: a[4]) { o.hair = h }; if a.count > 5, let c = HairColour(rawValue: a[5]) { o.hairColour = c }; if a.count > 6, let h = Headwear(rawValue: a[6]) { o.headwear = h }; if a.count > 7, let c = Cut(rawValue: a[7]) { o.cut = c }
            dress(); let far = a.count > 8 ? Float(a[8])! : 1.5, faces: [FaceExpression] = [.calm, .calm, .calm, .calm, .calm, .calm, .grin, .grin]
            for (yaw, face) in zip([Float(0), 0.6, 1.57, 2.45, 3.14, -2.2, 0, -0.6], faces) { lab.shoot(frames: 10) { _ in Self.posed(o, face) { p in Self.bare(eye: p + orbit(yaw, far, 0, 0.04), at: p - Vec3(0, 0.01, 0), fov: 0.30) } } }
            lab.write(out, columns: 4)
        case "seams":                                                                            // neck and shoulders in his deepest poses, from all round
            if a.count > 4, let c = Cut(rawValue: a[4]) { o.cut = c }; dress()
            for (name, t) in [("idle", Float(0.5)), ("run", 0.1), ("finish", 0.16), ("spin", 0.2), ("slam", 0.2), ("wall", 0.4), ("holdAloft", 1.0), ("throw", 0.1), ("defeated", 0.7)] {
                let act = HeroAct.sets.values.flatMap { $0 }.first { $0.name == name }!, rig = HeroRig(); var x = -act.lead; while x < t { var (s, c) = act.at(x); c.outfit = o; rig.cues = c; rig.update(s, dt: 1 / 60); x += 1 / 60 }
                var f = FrameScene(); rig.emit(into: &f, opacity: 1, near: true); let p = rig.skeleton[.chest].point(Vec3(0, 1.21, 0)), turn = rig.skeleton[.chest]
                for d in [Vec3(0.35, 0.35, -1), Vec3(1, 0.5, -0.2), Vec3(0.3, 0.5, 1), Vec3(-1, 0.35, 0.3)] { lab.shoot(frames: 8) { _ in var b = Self.bare(eye: p + turn.direction(d.unit) * 1.5, at: p, fov: 0.32); b.skinned = f.skinned; b.look.sunDirection = (turn.direction(d.unit) + Vec3(0.3, 0.7, 0)).unit; return b } }
            }
            lab.write(out, columns: 8)
        case "act":
            let names = a.count > 4 ? a[4].split(separator: ",").map(String.init) : ["move"]; if a.count > 5, let c = Cut(rawValue: a[5]) { o.cut = c }; dress()
            let lab = try HeroLab(w, h, meshes: [.heroLeg: floor, .bellows: MeshLibrary.make(.bellows)]); lab.r.replace(skinned: MeshLibrary.heroSkin(o))
            for n in names { for act in HeroAct.sets[n] ?? HeroAct.sets.values.flatMap({ $0 }).filter({ $0.name == n }) { lab.play(act, shots: 8, outfit: o) } }
            lab.write(out, columns: 8)
        case "preview":
            let all = MeshLibrary.build(), skin = MeshLibrary.heroSkin(o)
            for (n, (yaw, close)) in [(Float(0.25), false), (-0.35, true)].enumerated() {
                let lab = try HeroLab(w, h, meshes: all); lab.r.replace(skinned: skin); var t: Float = 0; HeroPreview.reset()
                lab.shoot(frames: 90) { _ in t += 1 / 60; return HeroPreview.scene(outfit: o, yaw: yaw, time: t, dt: 1 / 60, closeUp: close, aspect: Float(w) / Float(h)) }
                lab.write(out.replacingOccurrences(of: ".png", with: "\(n).png"), columns: 1)
            }
        case "follow":                                                                           // over the shoulder, as the second village shows him
            let lab = try HeroLab(w, h, meshes: [.heroLeg: floor]), act = HeroAct.sets["move"]!; lab.r.replace(skinned: MeshLibrary.heroSkin(o))
            for n in [0, 1, 3] {
                let rig = HeroRig(); var t: Float = -1; for _ in 0..<60 { let (s, c) = act[n].at(t); rig.cues = c; rig.update(s, dt: 1 / 60); t += 1 / 60 }
                lab.shoot(frames: 24) { _ in
                    let (s, c) = act[n].at(t); rig.cues = c; rig.update(s, dt: 1 / 60); t += 1 / 60
                    var f = HeroLab.bare(eye: Vec3(0.60, 1.90, 3.2), at: Vec3(0.34, 1.20, -1.5), fov: 0.95); f.skinned = []; f.instances.append(RenderInstance(mesh: .heroLeg, transform: .identity, key: 1)); rig.emit(into: &f, opacity: 1); return f
                }
            }
            lab.write(out, columns: 3)
        case "options":                                                                          // everything there is to wear, posed
            let what = a.count > 4 ? a[4] : "cut"; var looks: [(Outfit, Float, Bool)] = []
            func each<T: CaseIterable>(_ p: WritableKeyPath<Outfit, T>, _ yaws: [Float], _ close: Bool, _ base: Outfit = Outfit()) { for v in T.allCases { var x = base; x[keyPath: p] = v; for y in yaws { looks.append((x, y, close)) } } }
            var plain = Outfit(); plain.headwear = .bare
            switch what {
            case "cut": each(\.cut, [0.4, 1.7, 3.1], false)
            case "dye": for c in Cut.allCases { var x = Outfit(); x.cut = c; each(\.dye, [0.35], false, x) }
            case "skin": each(\.skin, [0.25], true, plain)
            case "eyes": each(\.eyes, [0.15], true)
            case "hair": for hat in [Headwear.bare] + Headwear.allCases.filter({ $0 != .bare }) { var x = Outfit(); x.headwear = hat; each(\.hair, [0.45], true, x) }
            case "back": for hat in [Headwear.bare] + Headwear.allCases.filter({ $0 != .bare }) { var x = Outfit(); x.headwear = hat; each(\.hair, [2.6], true, x) }
            case "tint": each(\.hairColour, [0.5], true, plain)
            case "scarf": each(\.scarfPattern, [2.5], false); each(\.scarfColour, [2.5], false)
            default: each(\.lantern, [0.3], false); each(\.flame, [0.3], false)
            }
            for (x, yaw, close) in looks {
                lab.r.replace(skinned: MeshLibrary.heroSkin(x)); let rig = HeroRig(); var c = HeroCues(); c.outfit = x; rig.cues = c
                for _ in 0..<50 { rig.update(HeroAct.still(), dt: 1 / 60) }
                lab.shoot(frames: 9) { _ in
                    rig.update(HeroAct.still(), dt: 1 / 60); var f = HeroLab.bare(eye: orbit(yaw, close ? 2.1 : 5.0, close ? 1.46 : 1.0, 0.12), at: Vec3(close ? 0 : 0.05, close ? 1.45 : 0.87, 0), fov: close ? 0.27 : 0.40); f.skinned = []; rig.emit(into: &f, opacity: 1, near: true); return f
                }
            }
            lab.write(out, columns: ["skin": 6, "eyes": 5, "hair": 6, "back": 6, "tint": 6, "dye": 7, "cut": 3, "scarf": 5][what] ?? 5)
        default:
            if let hat = a.count > 4 ? Headwear(rawValue: a[4]) : nil { o.headwear = hat }; if let c = a.count > 5 ? Cut(rawValue: a[5]) : nil { o.cut = c }
            dress(); for yaw in [Float(0), 0.7, 1.57, 2.4, 3.14, -1.2] { lab.shoot { _ in Self.bare(eye: orbit(yaw, 5, 0.9, 0.2), at: Vec3(0.12, 0.84, 0), fov: 0.40) } }
            lab.write(out, columns: 3)
        }
    }
}

extension HeroLab {
    static var floor: MeshData {
        var m = MeshData(); for (x, z) in [(Float(-1), Float(-1)), (1, -1), (1, 1), (-1, 1)] { m.vertices.append(Vertex(position: Vec4(x * 6, 0, z * 6, Float(Surface.stone.rawValue)), normal: Vec4(0, 1, 0, 0), color: Vec4(0.30, 0.31, 0.34, 0))) }
        m.indices = [0, 2, 1, 0, 3, 2]; return m
    }
    /// Runs an act and photographs it `shots` times on the way.
    func play(_ act: HeroAct, shots: Int, outfit: Outfit, distance: Float = 5.0) {
        let rig = HeroRig(), h: Float = 1 / 60; var t = -act.lead, at = Vec3.zero, scenes: [FrameScene] = [], times: [Float] = (0..<shots).map { act.length * (Float($0) + 0.5) / Float(shots) }
        while !times.isEmpty {
            var (s, c) = act.at(t); c.outfit = outfit; at += s.velocity.flat * h; s.feet += at; rig.cues = c; rig.update(s, dt: h); t += h
            var f = FrameScene(); f.time = t; f.camera.position = at + Vec3(sin(act.side) * distance, 1.35, -cos(act.side) * distance); f.camera.target = at + Vec3(0, 0.90, 0); f.camera.fovY = 0.42; f.focus = at
            f.look.sunDirection = Vec3(-0.6, 0.75, -0.45).unit; f.look.fogDensity = 0; f.look.skyZenith = Vec3(0.25, 0.3, 0.4); f.look.skyHorizon = Vec3(0.55, 0.58, 0.62)
            rig.emit(into: &f, opacity: 1); f.instances.append(RenderInstance(mesh: .heroLeg, transform: .translation(at), key: 5)); scenes.append(f); if scenes.count > 7 { scenes.removeFirst() }
            if t > times[0] { times.removeFirst(); let run = scenes; shoot(frames: run.count) { run[$0] } }
        }
    }
}
