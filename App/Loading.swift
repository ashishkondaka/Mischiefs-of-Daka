import Metal

/// The slow parts of launch, cut into pieces short enough for the loading screen to stay alive between them.
enum Loading {
    typealias Pause = () async -> Void

    /// Same isles as `LevelData.build()`, one region at a time.
    static func level(_ pause: Pause) async -> LevelData {
        var l = LevelData()
        for build in LevelData.builders { build(&l); await pause() }
        return l
    }

    /// Compiles the shaders off the main actor. Metal remembers the result, so the renderer then gets them at once; if this fails, the renderer reports why.
    @concurrent nonisolated static func compileAhead(_ source: String, _ gpu: MTLDevice) async {
        _ = try? await gpu.makeLibrary(source: source, options: nil)
    }
}
