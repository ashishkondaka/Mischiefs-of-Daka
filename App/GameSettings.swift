import Foundation

struct GameSettings: Codable, Equatable {
    // Picture
    var upscaler = UpscalerMode.metalFXTemporal
    var renderScale: Double = 0.6
    var dynamicResolution = true
    var fps120 = false
    var grass: Double = 1, detail: Double = 1, lighting: Double = 0.5    // lighting: shade in corners, soft shadows, reflections, light in the air
    var vivid = true                                                     // "Richer contrast": deeper shadows, calm greens. Off: flatter and paler
    var shadows = true, bloom = true, godRays = true
    var showStats = false, keepLog = false                               // numbers on screen, and the same once a second in a file
    var extraFrames = false                                              // MetalFX draws a picture between every two, where the device can
    var hour: Float?                                                     // time of day to play in, nil for the light the tale gives each place
    var rayTracing = RayTracing.scenes                                   // where the device can: real reflections, soft shadows and bounced light
    // Sound
    var music: Double = 0.7, effects: Double = 0.9
    // Controls
    var sensitivity: Double = 1
    var invertY = false, calmCamera = false, cameraStyle = CameraStyle.automatic
    var controlSize: Double = 1, controlOpacity: Double = 0.85
    var mirrored = false, haptics = true
    var guide = true                                                     // what to do next, lights that lead there, names on the buttons

    /// What the renderer should do right now: the player's wishes, held to what the device can sustain.
    func render(under strain: Strain = Strain()) -> RenderSettings {
        var r = RenderSettings()
        r.upscaler = upscaler; r.renderScale = Float(renderScale); r.dynamicResolution = dynamicResolution; r.targetFPS = Float(frameRate(under: strain))
        r.shadows = shadows; r.bloom = bloom; r.godRays = godRays; r.grassDensity = Float(grass); r.detail = Float(detail); r.vivid = vivid; r.measuresPasses = showStats || keepLog
        r.frameInterpolation = extraFrames && strain.heat == .none && !strain.lowPower && !strain.memoryTight && strain.screenRate >= 120
        r.rayTracing = strain.heat == .none && !strain.lowPower && !strain.memoryTight ? rayTracing : .off
        let e = Float(lighting) * (strain.heat == .none ? 1 : strain.heat == .serious ? 0.5 : 0); r.occlusion = e; r.softShadows = e; r.reflections = e; r.haze = e
        if strain.heat != .none || strain.memoryTight { r.renderScale = min(r.renderScale, strain.heat == .critical ? 0.42 : 0.5); r.dynamicResolution = true }
        if strain.heat != .none { r.godRays = false; r.grassDensity = min(r.grassDensity, strain.heat == .critical ? 0.3 : 0.6) }
        return r
    }

    /// Frames drawn each second. The ones MetalFX adds come on top.
    func frameRate(under strain: Strain) -> Int { min(fps120 && !extraFrames ? 120 : 60, strain.frameLimit) }

    /// Why the game may have to ease off: a warm device, Low Power Mode, little memory, or a slower screen.
    struct Strain: Equatable {
        enum Heat { case none, serious, critical }
        var heat = Heat.none, lowPower = false, memoryTight = false, screenRate = 120
        var frameLimit: Int { heat == .critical ? 30 : min(max(screenRate, 30), heat == .serious || lowPower ? 60 : 120) }
    }

    enum Preset: String, CaseIterable {
        case light = "Light", balanced = "Balanced", lush = "Lush", cinematic = "Cinematic"
        func apply(to s: inout GameSettings) {
            switch self {
            case .light: s.renderScale = 0.5; s.grass = 0.4; s.detail = 0.5; s.lighting = 0; s.godRays = false; s.dynamicResolution = true
            case .balanced: s.renderScale = 0.6; s.grass = 1; s.detail = 1; s.lighting = 0.5; s.godRays = true; s.dynamicResolution = true
            case .lush: s.renderScale = 0.75; s.grass = 1; s.detail = 1; s.lighting = 0.7; s.godRays = true; s.dynamicResolution = false
            case .cinematic: s.renderScale = 0.75; s.grass = 1; s.detail = 1; s.lighting = 1; s.godRays = true; s.dynamicResolution = false
            }
            s.upscaler = .metalFXTemporal; s.shadows = true; s.bloom = true
        }
        func matches(_ s: GameSettings) -> Bool { var c = s; apply(to: &c); return c == s }
    }

    init() {}
    /// Tolerates missing or unreadable keys, so settings survive updates that add options.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self), d = GameSettings()
        func get<T: Decodable>(_ k: CodingKeys, _ fallback: T) -> T { ((try? c.decodeIfPresent(T.self, forKey: k)) ?? nil) ?? fallback }
        func get(_ k: CodingKeys, _ fallback: Double, in r: ClosedRange<Double>) -> Double { min(max(get(k, fallback), r.lowerBound), r.upperBound) }
        upscaler = get(.upscaler, d.upscaler); renderScale = get(.renderScale, d.renderScale, in: Self.scaleRange)
        dynamicResolution = get(.dynamicResolution, d.dynamicResolution); fps120 = get(.fps120, d.fps120)
        grass = get(.grass, d.grass, in: 0...1); detail = get(.detail, d.detail, in: 0...1); lighting = get(.lighting, d.lighting, in: 0...1); vivid = get(.vivid, d.vivid)
        shadows = get(.shadows, d.shadows); bloom = get(.bloom, d.bloom); godRays = get(.godRays, d.godRays); showStats = get(.showStats, d.showStats)
        keepLog = get(.keepLog, d.keepLog); extraFrames = get(.extraFrames, d.extraFrames); cameraStyle = get(.cameraStyle, d.cameraStyle)
        rayTracing = get(.rayTracing, d.rayTracing)
        music = get(.music, d.music, in: 0...1); effects = get(.effects, d.effects, in: 0...1)
        sensitivity = get(.sensitivity, d.sensitivity, in: Self.sensitivityRange); invertY = get(.invertY, d.invertY); calmCamera = get(.calmCamera, d.calmCamera)
        controlSize = get(.controlSize, d.controlSize, in: Self.sizeRange); controlOpacity = get(.controlOpacity, d.controlOpacity, in: Self.opacityRange)
        mirrored = get(.mirrored, d.mirrored); haptics = get(.haptics, d.haptics); guide = get(.guide, d.guide)
        hour = (get(.hour, nil) as Float?).flatMap { $0.isFinite ? DayClock.wrapped($0) : nil }
    }
    static let scaleRange = 0.4...1.0, sensitivityRange = 0.3...2.0, sizeRange = 0.75...1.3, opacityRange = 0.25...1.0
}

/// Small JSON values in UserDefaults.
struct SaveStore {
    var defaults = UserDefaults.standard
    static let progressKey = "progress.v1", settingsKey = "settings.v1"

    var progress: Progress? {
        get { defaults.data(forKey: Self.progressKey).flatMap(Self.readProgress) }
        nonmutating set { write(newValue, Self.progressKey) }
    }
    var settings: GameSettings {
        get { defaults.data(forKey: Self.settingsKey).flatMap { try? JSONDecoder().decode(GameSettings.self, from: $0) } ?? GameSettings() }
        nonmutating set { write(newValue, Self.settingsKey) }
    }
    private func write<T: Encodable>(_ value: T?, _ key: String) {
        guard let value else { return defaults.removeObject(forKey: key) }
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }

    /// Reads a journey from any version of the game. Entries that are missing or broken fall back one by one, so an update never costs a whole save.
    static func readProgress(_ data: Data) -> Progress? {
        func decode(_ d: [String: Any]) -> Progress? { (try? JSONSerialization.data(withJSONObject: d)).flatMap { try? JSONDecoder().decode(Progress.self, from: $0) } }
        if let p = try? JSONDecoder().decode(Progress.self, from: data) { return p.mended }
        guard let saved = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], !saved.isEmpty,
              let fresh = try? JSONEncoder().encode(Progress()), var whole = (try? JSONSerialization.jsonObject(with: fresh)) as? [String: Any] else { return nil }
        for (key, value) in saved {
            func fits(_ v: Any) -> Bool { decode(whole.merging([key: v]) { $1 }) != nil }
            if fits(value) { whole[key] = value } else if let list = value as? [Any] { whole[key] = list.filter { fits([$0]) } }
        }
        return decode(whole)?.mended
    }
}

extension Progress {
    /// Brings impossible values back into range.
    var mended: Progress {
        var p = self
        p.checkpoint = max(p.checkpoint, 0); p.maxHealth = min(max(p.maxHealth, Progress().maxHealth), 30); p.glimmers = max(p.glimmers, 0)
        p.playTime = p.playTime.isFinite ? max(p.playTime, 0) : 0
        if p.activeTool.map({ !p.tools.contains($0) }) ?? true { p.activeTool = p.tools.min { $0.rawValue < $1.rawValue } }
        return p
    }
}
