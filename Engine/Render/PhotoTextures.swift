import Foundation
import Metal

/// Where the files of the Media folder are: in the app, in the tests, and beside the headless tools, which run from the project folder.
nonisolated enum Media {
    private final class Here {}
    static func url(_ name: String) -> URL? {
        let project = URL(filePath: FileManager.default.currentDirectoryPath, directoryHint: .isDirectory).appending(path: "Media", directoryHint: .isDirectory)
        return [Bundle.main.resourceURL, Bundle(for: Here.self).resourceURL, project].lazy.compactMap { $0?.appending(path: name) }.first { FileManager.default.isReadableFile(atPath: $0.path) }
    }
}

/// The photographed materials as Tools/textures.py leaves them: a header, then tint and detail, each layer by layer and level by level in ASTC blocks.
nonisolated struct PhotoFile: Sendable {
    let size, layers, levels: Int
    private let data: Data
    static let name = "photographs.astc"
    private static let header = 32, block = 16
    /// Read once. The file is mapped, so it costs no memory of its own.
    static let shipped: PhotoFile? = Media.url(name).flatMap { PhotoFile($0) }
    /// Reads the file ahead, away from the main thread, so that nobody waits for the disk later.
    @concurrent static func warm() async { shipped?.data.withUnsafeBytes { p in var sum: UInt8 = 0; for i in stride(from: 0, to: p.count, by: 4096) { sum &+= p[i] }; withExtendedLifetime(sum) {} } }

    /// Nil when the file is missing, cut short or not what we expect.
    init?(_ url: URL) {
        guard let d = try? Data(contentsOf: url, options: .mappedIfSafe), d.count > Self.header, d.prefix(8).elementsEqual("PHOTOTEX".utf8) else { return nil }
        let n = d.withUnsafeBytes { p in (0..<5).map { Int(p.loadUnaligned(fromByteOffset: 8 + $0 * 4, as: UInt32.self).littleEndian) } }
        guard n[0] == 1, (64...4096).contains(n[1]), n[1].nonzeroBitCount == 1, n[2] == PhotoTextures.Layer.allCases.count, n[3] >= 1, n[1] >> (n[3] - 1) >= 4, n[4] == Self.block else { return nil }
        size = n[1]; layers = n[2]; levels = n[3]; data = d
        guard d.count == Self.header + 2 * layers * bytesPerLayer else { return nil }
    }
    private func bytes(_ level: Int) -> Int { let blocks = (size >> level) / 4; return blocks * blocks * Self.block }
    private var bytesPerLayer: Int { (0..<levels).reduce(0) { $0 + bytes($1) } }

    /// Fills both arrays from a buffer that is gone once the GPU has copied it.
    func upload(to textures: [MTLTexture], on device: MTLDevice, with e: MTLBlitCommandEncoder) -> Bool {
        guard let staging = data.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else { return false }
        var at = Self.header
        for t in textures { for layer in 0..<layers { for level in 0..<levels {
            let n = size >> level
            e.copy(from: staging, sourceOffset: at, sourceBytesPerRow: n / 4 * Self.block, sourceBytesPerImage: bytes(level), sourceSize: MTLSize(width: n, height: n, depth: 1), to: t, destinationSlice: layer, destinationLevel: level, destinationOrigin: MTLOrigin())
            at += bytes(level)
        } } }
        return true
    }
}

/// Bark and the mossy setts of the village lanes. Photographs when the file is there and the GPU reads ASTC; otherwise the painted versions take their place.
struct PhotoTextures {
    /// In the order of the slices; `painted` is what stands in for the photograph.
    nonisolated enum Layer: Int, CaseIterable { case bark, cobble; var painted: MaterialLayer { self == .bark ? .bark : .cobble } }
    let tint, detail: MTLTexture
    let isPhotographed: Bool

    init(device: MTLDevice, file: PhotoFile?, blit: MTLBlitCommandEncoder) throws {
        let file = device.supportsFamily(.apple2) ? file : nil
        func texture(_ label: String, _ f: PhotoFile?) throws -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f == nil ? .rgba8Unorm : .astc_4x4_ldr, width: f?.size ?? MaterialTextures.size, height: f?.size ?? MaterialTextures.size, mipmapped: true)
            d.textureType = .type2DArray; d.arrayLength = Layer.allCases.count; d.storageMode = .private; d.usage = f == nil ? [.shaderRead, .shaderWrite] : .shaderRead
            if let f { d.mipmapLevelCount = f.levels }
            guard let t = device.makeTexture(descriptor: d) else { throw RendererError.resource(label) }
            t.label = label; return t
        }
        if let file, let a = try? texture("photo tint", file), let b = try? texture("photo detail", file), file.upload(to: [a, b], on: device, with: blit) { tint = a; detail = b; isPhotographed = true; return }
        tint = try texture("photo tint, painted", nil); detail = try texture("photo detail, painted", nil); isPhotographed = false
    }
}
