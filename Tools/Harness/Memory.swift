import Foundation
import Metal
import simd

/// `harness memory [off|scenes|full] [plain|spatial] [still]`: who holds the memory of the process, step by step from launch to a ride through all four worlds, in MB.
/// The columns come from `vmmap`, which stops the process for a moment, so times printed here mean nothing.
///   heap      malloc, used or freed but still dirty        tiler   the driver's lists of triangles per tile, in pieces of 512 KB
///   shared    buffers the CPU can see                      blocks  the driver's private memory in pieces of 8 MB: small textures, and what the shader cores need themselves
///   private   private textures and buffers on their own    metal   what Metal says it has handed out
enum Memory {
    struct Row { var total = 0.0, heap = 0.0, tiler = 0.0, shared = 0.0, blocks = 0.0, own = 0.0, rest = 0.0 }

    static func look() -> Row {
        let p = Process(), pipe = Pipe(); p.executableURL = URL(filePath: "/usr/bin/vmmap"); p.arguments = ["\(getpid())"]; p.standardOutput = pipe; p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return Row(total: footprint()) }
        let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self); p.waitUntilExit()
        var r = Row(total: footprint()), all = 0.0
        func size(_ s: Substring) -> Double { let n = Double(s.dropLast()) ?? 0; return switch s.last { case "K": n / 1024; case "M": n; case "G": n * 1024; default: 0 } }
        for line in text.split(separator: "\n") {
            guard let open = line.firstIndex(of: "["), let close = line.firstIndex(of: "]"), open < close else { continue }
            let sizes = line[line.index(after: open)..<close].split(separator: " "); guard sizes.count == 4 else { continue }
            let dirty = size(sizes[2]) + size(sizes[3]), graphics = line.contains("(graphics)"); if line.contains("(neural)") { continue }
            all += dirty
            if line.hasPrefix("Malloc") { r.heap += dirty } else if line.hasPrefix("owned unmapped") { if !graphics { r.tiler += dirty } else if size(sizes[0]) == 8 { r.blocks += dirty } else { r.own += dirty } } else if graphics { r.shared += dirty } else { r.rest += dirty }
        }
        return r
    }
    static func peak() -> Double {
        var info = task_vm_info_data_t(), count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        _ = withUnsafeMutablePointer(to: &info) { p in p.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        return Double(info.ledger_phys_footprint_peak) / 1_048_576
    }

    /// `harness memory build`: the same without a graphics chip, builder by builder: what is alive, what was freed but is still held, and what handing it back costs.
    static func build() {
        func mb(_ m: MeshData) -> Double { Double(m.vertices.count * 48 + m.indices.count * 4) / 1_048_576 }
        func say(_ name: String) {
            var s = malloc_statistics_t(); malloc_zone_statistics(nil, &s); let was = footprint(), t = Date(); malloc_zone_pressure_relief(nil, 0)
            print(name.padding(toLength: 12, withPad: " ", startingAt: 0), String(format: "held %5.0f  alive %5.0f  after handing back %5.0f, which took %.1f ms  peak %5.0f", was, Double(s.size_in_use) / 1_048_576, footprint(), Date().timeIntervalSince(t) * 1000, peak()))
        }
        var l = LevelData(); for (n, b) in zip(["meadow", "grotto", "cliffs", "hearth"], LevelData.builders) { b(&l); say(n) }
        print(String(format: "  collision %.0f, ground %.0f in %d, props %d, grass %d", mb(l.collision), l.chunks.reduce(0) { $0 + mb($1.mesh) }, l.chunks.count, l.props.count, l.grass.count))
        if let part = CommandLine.arguments.last, ["light", "shape"].contains(part) {                          // one half of the preparation alone
            let m = MeshFactory.build(); say("meshes")
            if part == "light" { let g = LightGrid(meshes: m, ground: l.chunks.map(\.mesh), props: l.props); say("light"); withExtendedLifetime(g) {} } else { let g = PreparedGeometry(meshes: m, ground: l.chunks.map(\.mesh), props: l.props); say("shape"); withExtendedLifetime(g) {} }
            return
        }
        do { let m = MeshFactory.build(); say("meshes"); print(String(format: "  meshes %.0f", m.values.reduce(0) { $0 + mb($1) }))
            let p = PreparedWorld(meshes: m, ground: l.chunks.map(\.mesh), props: l.props); say("prepared")
            print(String(format: "  shared %.0f + %.0f, pieces %.0f, rays %.0f", Double(p.geometry.shared.vertices.count * 28) / 1_048_576, Double(p.geometry.shared.indices.count * 4) / 1_048_576, Double(p.geometry.pieces.reduce(0) { $0 + $1.mesh.vertices.count * 28 + $1.mesh.indices.count * 4 }) / 1_048_576, Double(p.geometry.rays.data.count) / 1_048_576)) }
        l.chunks = []; l.props = []; l.grass = []; say("let go"); let w = World(level: l); say("world"); withExtendedLifetime(w) {}
    }

    static func run(_ a: [String]) throws -> Bool {
        if a.contains("build") { build(); if a.contains("wait") { Thread.sleep(forTimeInterval: 60) }; return true }
        let dev = MTLCreateSystemDefaultDevice()!; Pieces.waits = false
        func say(_ name: String) {
            let r = look(); print(name.padding(toLength: 22, withPad: " ", startingAt: 0), String(format: "%5.0f  peak %5.0f  heap %4.0f  tiler %4.0f  shared %4.0f  blocks %4.0f  private %4.0f  rest %3.0f  metal %4.0f", r.total, peak(), r.heap, r.tiler, r.shared, r.blocks, r.own, r.rest, Double(dev.currentAllocatedSize) / 1_048_576)); fflush(stdout)
        }
        say("device")
        let r = try Renderer(device: dev, shaderSource: shaderSource()); say("renderer")
        r.settings.dynamicResolution = false; if let m = a.compactMap(RayTracing.init).first { r.settings.rayTracing = m }
        if a.contains("plain") { r.settings.upscaler = .off } else if a.contains("spatial") { r.settings.upscaler = .metalFXSpatial }
        var level = LevelData.build(); say("level")
        do {
            let meshes = MeshFactory.build(); say("meshes")
            let ready = PreparedWorld(meshes: meshes, ground: level.chunks.map(\.mesh), props: level.props); say("prepared")
            try autoreleasepool { try r.load(ready, level: level, skinned: MeshLibrary.heroSkin(Outfit()), start: Anchor.start) }; say("uploaded")
        }
        level.chunks = []; level.props = []; level.grass = []; malloc_zone_pressure_relief(nil, 0); say("sources gone")
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: Budget.size.0, height: Budget.size.1, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .private
        let t = dev.makeTexture(descriptor: d)!, w = World(level: level, progress: Budget.journey()); say("world")
        var yaw: Float = 0
        func frame(at p: Vec3, cut: Bool) { autoreleasepool {
            r.waitForSlot(); w.player.teleport(to: p, yaw: yaw); w.step(dt: 1 / 60, input: InputState()); yaw += 4 / 60
            var s = w.buildScene(); s.focus = p; s.camera.target = p + Vec3(0, 1.2, 0); s.camera.position = s.camera.target - yawForward(yaw) * 6 + Vec3(0, 1.6, 0); s.cameraCut = cut
            let cb = r.queue.makeCommandBuffer()!; r.encode(scene: s, to: t, commandBuffer: cb); cb.commit()
        } }
        frame(at: Anchor.start, cut: true); say("first frame"); for _ in 0..<60 { frame(at: Anchor.start, cut: false) }; say("one second")
        if a.contains("still") { for n in 1...3 { for _ in 0..<120 { frame(at: Anchor.start, cut: false) }; say("still, \(1 + n * 2) s") }; return true }
        let line = level.path.map(\.position); var k = 0, p = line[0], n = 0
        while k < line.count - 1 {
            var step: Float = 17 / 60; while k < line.count - 1 { let l = simd_distance(line[k + 1], p); if l > step { p += (line[k + 1] - p) / l * step; break }; step -= l; k += 1; p = line[k] }
            frame(at: p, cut: false); n += 1; if n % 1500 == 0 { say("after \(n / 60) s") }
        }
        say("four worlds"); print("  rays", r.stats.rayMegabytes, "pieces", r.world!.pieces.bytes >> 20, "world", r.world!.bytes >> 20)
        return true
    }
}
