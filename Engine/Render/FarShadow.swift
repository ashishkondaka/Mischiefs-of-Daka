import simd

/// The wide shadow cascade changes slowly, so it is redrawn in two halves over two frames into a spare layer, which then takes the place of the one in use.
/// No frame pays for all of it, except after a cut.
struct FarShadow {
    private(set) var matrix = simd_float4x4.identity, layer = 1             // what the picture is lit with
    private(set) var target = 2, light = simd_float4x4.identity             // what is being drawn
    /// The halves to draw this frame: 0 = ground and the few things that are not part of a tile, 1 = everything else.
    private(set) var halves = 0..<0

    private var drawnSun = Vec3.zero

    /// A sun on its way (the hour is being changed) starts the next redraw at once instead of waiting for its turn.
    mutating func step(frame: Int, interval: Int, reset: Bool, sun: Vec3, aim: () -> simd_float4x4) {
        let moved = simd_distance_squared(sun, drawnSun) > 5e-5
        if reset { halves = 0..<2 } else if halves == 0..<1 { halves = 1..<2 } else { halves = moved || frame % interval == 0 ? 0..<1 : 0..<0 }
        if halves.contains(0) { light = aim(); drawnSun = sun; target = 3 - layer }
        if halves.contains(1) { matrix = light; layer = target }
    }
}
