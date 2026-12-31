import Foundation
import Metal
import CoreGraphics
import CoreText
import ImageIO
import simd

/// Renders many views with one load: `harness tour views.txt outFolder [frames] [w h] [tier]`. Each line of the file is
/// `name play x y z yaw` (the game's own camera behind the hero) or `name free ex ey ez tx ty tz [fov]` (a camera set by hand).
/// Also writes contact sheets of six (sheet0.png ...) and prints GPU time, draws and triangles per view. Lines starting with # are skipped.
enum Tour {
    static func run(_ list: String, to folder: String, frames: Int, size: (Int, Int), tier: RenderTier) throws {
        let views = try String(contentsOfFile: list, encoding: .utf8).split(separator: "\n").map { $0.split(separator: " ").map(String.init) }.filter { $0.count >= 6 && !$0[0].hasPrefix("#") }
        let dev = MTLCreateSystemDefaultDevice()!, r = try Renderer(device: dev, shaderSource: shaderSource()), level = LevelData.build()
        tier.apply(to: &r.settings); r.settings.dynamicResolution = false
        try r.load(meshes: MeshLibrary.build(), level: level, skinned: MeshLibrary.heroSkin(Outfit()))
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: size.0, height: size.1, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead, .shaderWrite]; d.storageMode = .shared
        let t = dev.makeTexture(descriptor: d)!
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        var tiles: [(String, CGImage)] = [], sheet = 0, worst = (ms: Float(0), draws: 0, tris: 0)
        for v in views {
            let n = v.dropFirst(2).compactMap(Float.init), world = World(level: level), free = v[1] == "free" && n.count >= 6
            world.player.teleport(to: free ? Vec3(n[3], n[4], n[5]) : Vec3(n[0], n[1], n[2]), yaw: free ? 0 : n[3]); world.camera.snap(behind: world.player)
            let seen = regionLook(level, free ? Vec3(n[3], n[4], n[5]) : Vec3(n[0], n[1], n[2]))       // the light has long settled
            var most = (draws: 0, tris: 0, shadow: 0)                                      // the wide shadow is not drawn in full every frame: the heavier of two counts
            for i in 0..<max(frames, 2) {
                world.step(dt: 1 / 60, input: InputState()); var s = world.buildScene()
                if free {
                    s.camera.position = Vec3(n[0], n[1], n[2]); s.camera.target = Vec3(n[3], n[4], n[5]); s.cameraCut = i == 0; s.focus = s.camera.target
                    if n.count > 6 { s.camera.fovY = n[6] * .pi / 180 }
                    s.skinned = []; s.blobShadow = nil
                }
                if let seen { s.look = seen }
                let cb = r.queue.makeCommandBuffer()!; r.encode(scene: s, to: t, commandBuffer: cb); cb.commit(); cb.waitUntilCompleted()
                if let e = cb.error { print("GPU error:", e) }
                if i >= frames - 2 { most = (max(most.draws, r.stats.drawCalls), max(most.tris, r.stats.triangles), max(most.shadow, r.stats.shadowTriangles)) }
            }
            writePNG(t, folder + "/" + v[0] + ".png")
            let s = r.stats; worst = (max(worst.ms, s.gpuMilliseconds), max(worst.draws, most.draws), max(worst.tris, most.tris))
            print(v[0].padding(toLength: 22, withPad: " ", startingAt: 0), String(format: "%5.2f ms  %3d draws  %4dk tris, %3dk of them shadow, %3dk grass", s.gpuMilliseconds, most.draws, most.tris / 1000, most.shadow / 1000, s.grassTriangles / 1000))
            if let image = load(folder + "/" + v[0] + ".png") { tiles.append((v[0], image)) }
            if tiles.count == 6 { save(tiles, folder + "/sheet\(sheet).png"); sheet += 1; tiles = [] }
        }
        if !tiles.isEmpty { save(tiles, folder + "/sheet\(sheet).png") }
        print(String(format: "worst: %.2f ms, %d draws, %dk triangles; Metal memory %.0f MB", worst.ms, worst.draws, worst.tris / 1000, r.stats.allocatedMegabytes))
    }
    /// Triangles of every scenery mesh and of the ground, per level of detail with its drift in millimetres, and how often each stands in the world.
    static func weights() {
        let level = LevelData.build(), meshes = MeshLibrary.build().sorted { $0.key.rawValue < $1.key.rawValue }, uses = Dictionary(grouping: level.props, by: \.mesh).mapValues(\.count)
        let used = meshes.filter { uses[$0.key] != nil }, coarse = MeshLOD.build(used.map(\.value), steps: MeshLOD.props, lockEdges: false)
        for ((id, m), l) in zip(used, coarse) { print("\(id)".padding(toLength: 20, withPad: " ", startingAt: 0), "x\(uses[id] ?? 0)".padding(toLength: 7, withPad: " ", startingAt: 0), m.indices.count / 3, l.map { "\($0.mesh.indices.count / 3) @\(Int($0.error * 1000))" }.joined(separator: "  ")) }
        let g = level.chunks.map(\.mesh), c = MeshLOD.build(g, steps: MeshLOD.terrain, lockEdges: true)
        print("ground", g.count, "chunks", g.reduce(0) { $0 + $1.indices.count / 3 }, (0..<3).map { k in c.reduce(0) { $0 + ($1.count > k ? $1[k].mesh.indices.count / 3 : $1.last?.mesh.indices.count ?? 0) } })
    }
    private static func regionLook(_ level: LevelData, _ p: Vec3) -> EnvironmentLook? {
        level.regions.min { simd_length((simd_clamp(p, $0.min, $0.max) - p).flat) < simd_length((simd_clamp(p, $1.min, $1.max) - p).flat) }?.look
    }
    static func load(_ path: String) -> CGImage? { CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) } }
    static func save(_ tiles: [(String, CGImage)], _ path: String) {
        let w = 980, h = w * tiles[0].1.height / tiles[0].1.width, rows = (tiles.count + 1) / 2
        guard let c = CGContext(data: nil, width: w * 2, height: h * rows, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return }
        c.interpolationQuality = .high
        for (i, t) in tiles.enumerated() {
            let x = i % 2 * w, y = h * (rows - 1 - i / 2); c.draw(t.1, in: CGRect(x: x, y: y, width: w - 4, height: h - 4))
            let text = CTLineCreateWithAttributedString(NSAttributedString(string: t.0, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Menlo-Bold" as CFString, 20, nil), NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 1, green: 1, blue: 0.4, alpha: 1)]))
            c.textPosition = CGPoint(x: x + 8, y: y + 10); CTLineDraw(text, c)
        }
        guard let image = c.makeImage(), let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, "public.png" as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(dst, image, nil); CGImageDestinationFinalize(dst)
    }
}
