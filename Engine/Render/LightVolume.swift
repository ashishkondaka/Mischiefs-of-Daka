import Metal
import simd

/// Light that has bounced once, how open the sky is, and the glow of the fixed lamps, on a coarse grid over all the isles.
/// Baked on the GPU while loading from the level's own colours, each region under its own sun, and scaled by the current sun at run time.
struct LightVolume {
    let bounce, open, glow: MTLTexture
    private(set) var corner = Vec3.zero, size = Vec3(1, 1, 1)
    var textures: [MTLTexture] { [bounce, open, glow] }

    struct Region { var lo, hi, sun: Vec4 }
    struct Params { var corner, cell: Vec4; var counts: SIMD4<UInt32> }

    init(device: MTLDevice, queue: MTLCommandQueue, pipelines: RenderPipelines, grid g: LightGrid, regions places: [RegionInfo], lights: [PointLight]) throws {
        corner = g.corner; size = g.size; let lo = g.corner, hi = g.corner + g.size, step = g.step, grid = g.grid, count = g.count
        func texture(_ label: String, _ format: MTLPixelFormat, _ n: SIMD3<Int>, shared: Bool = false) throws -> MTLTexture {
            let d = MTLTextureDescriptor(); d.textureType = .type3D; d.pixelFormat = format; d.width = n.x; d.height = n.y; d.depth = n.z
            d.usage = shared ? .shaderRead : [.shaderRead, .shaderWrite]; d.storageMode = shared ? .shared : .private
            guard let t = device.makeTexture(descriptor: d) else { throw RendererError.resource(label) }
            t.label = label; return t
        }
        bounce = try texture("bounced light", .rgba8Unorm, count); open = try texture("open sky", .rgba8Unorm, count); glow = try texture("lamp glow", .rgba16Float, count)
        let solid = try texture("solid cells", .rgba8Unorm, grid, shared: true), damp = try texture("damp cells", .r8Unorm, count, shared: true), lit = try texture("sunlit cells", .rgba16Float, grid)
        g.solid.withUnsafeBytes { solid.replace(region: MTLRegionMake3D(0, 0, 0, grid.x, grid.y, grid.z), mipmapLevel: 0, slice: 0, withBytes: $0.baseAddress!, bytesPerRow: grid.x * 4, bytesPerImage: grid.x * grid.y * 4) }
        g.wet.withUnsafeBytes { damp.replace(region: MTLRegionMake3D(0, 0, 0, count.x, count.y, count.z), mipmapLevel: 0, slice: 0, withBytes: $0.baseAddress!, bytesPerRow: count.x, bytesPerImage: count.x * count.y) }

        var regions = places.map { Region(lo: Vec4($0.min, 0.10 + 0.45 * $0.look.starAmount), hi: Vec4($0.max, 0), sun: Vec4($0.look.sunDirection.unit, 0)) }
        if regions.isEmpty { regions = [Region(lo: Vec4(lo, 0.1), hi: Vec4(hi, 0), sun: Vec4(EnvironmentLook().sunDirection, 0))] }
        var lamps = lights.map { GPULight(positionRadius: Vec4($0.position, $0.radius), color: Vec4($0.color, 0)) }; if lamps.isEmpty { lamps = [GPULight(positionRadius: .zero, color: .zero)] }
        guard let rb = device.makeBuffer(bytes: regions, length: regions.count * MemoryLayout<Region>.stride), let lb = device.makeBuffer(bytes: lamps, length: lamps.count * MemoryLayout<GPULight>.stride),
              let cb = queue.makeCommandBuffer(), let e = cb.makeComputeCommandEncoder() else { throw RendererError.resource("light volume") }
        cb.label = "bake light"
        var u = Params(corner: Vec4(lo, 0), cell: Vec4(step, 0), counts: SIMD4(UInt32(regions.count), UInt32(lights.count), 0, 0))
        e.setBytes(&u, length: MemoryLayout<Params>.stride, index: 0); e.setBuffer(rb, offset: 0, index: 1); e.setBuffer(lb, offset: 0, index: 2)
        func run(_ k: MTLComputePipelineState, _ textures: [MTLTexture], _ n: SIMD3<Int>) {
            e.setComputePipelineState(k); for (i, t) in textures.enumerated() { e.setTexture(t, index: i) }
            e.dispatchThreadgroups(MTLSize(width: (n.x + 3) / 4, height: (n.y + 3) / 4, depth: (n.z + 3) / 4), threadsPerThreadgroup: MTLSize(width: 4, height: 4, depth: 4))
        }
        run(pipelines.lightSolids, [solid, lit], grid); run(pipelines.bakeVolume, [lit, damp, bounce, open, glow], count)
        e.endEncoding(); cb.commit()
    }
}
