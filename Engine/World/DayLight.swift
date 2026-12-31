import Foundation
import simd

/// Morning, day, dusk and night of each world, and what lies between. Every world keeps its character: a muted wood, a wet grey city, a harbour under old gold, cold blue peaks.
enum DayLight {
    /// The hour that the tale's own light looks like, by region.
    static func storyHour(_ region: Int) -> Float { [8.4, 22.6, 18.1, 1.0][min(max(region, 0), 3)] }

    // MARK: The way of the light

    private static let rise: Float = 5.6, fall: Float = 20.3, low: Float = 11 * .pi / 180
    /// Highest place of the sun and of the moon, radians.
    private static func height(_ region: Int) -> (sun: Float, moon: Float) { let h: [(Float, Float)] = [(56, 50), (60, 54), (52, 46), (33, 48)]; let k = h[min(max(region, 0), 3)]; return (k.0 * .pi / 180, k.1 * .pi / 180) }
    static func direction(_ around: Float, _ up: Float) -> Vec3 { Vec3(cos(up) * sin(around), sin(up), cos(up) * cos(around)) }

    /// Where the light comes from. One light goes round the sky once a day without a break: as the sun it climbs and sinks, at its lowest and faintest it hands over to the moon,
    /// which climbs from there. So there is never a frame without a light and shadows never jump. It passes the tale's own direction at the tale's own hour.
    static func direction(_ told: EnvironmentLook, region: Int, hour: Float) -> Vec3 {
        let h = DayClock.wrapped(hour), top = height(region), sunny = h >= rise && h < fall
        let part = sunny ? (h - rise) / (fall - rise) : DayClock.wrapped(h - fall) / (24 - fall + rise)
        let up = low + ((sunny ? top.sun : top.moon) - low) * pow(max(sin(part * .pi), 0), 1.15)
        return direction(atan2(told.sunDirection.x, told.sunDirection.z) + (h - storyHour(region)) * .pi / 12, up)
    }
    /// 0 by day, 1 by night.
    static func darkness(_ hour: Float) -> Float { let h = DayClock.wrapped(hour + 12); return smoothstep01((h - 7.6) / 1.8) * (1 - smoothstep01((h - 16.6) / 1.8)) }

    // MARK: Looks

    static func look(_ told: EnvironmentLook, region: Int, hour: Float, earned: Bool = false) -> EnvironmentLook {
        var day = palette[min(max(region, 0), 3)]
        if earned { day[0] = told; day[0].lamps = 0.9 }
        day[3].starAmount = max(day[3].starAmount, told.starAmount)                    // Mica's sky stays
        func twilight(_ a: Int, _ b: Int) -> EnvironmentLook { var e = EnvironmentLook.mix(day[a], day[b], 0.55); e.sunColor *= 0.42; e.ambientSky *= 1.06; return e }
        let h = DayClock.wrapped(hour - 4) + 4                                         // 4 to 28
        let keys: [(at: Float, look: EnvironmentLook)] = [(4, day[3]), (5.6, twilight(3, 0)), (7.2, day[0]), (10.6, day[1]), (15.8, day[1]), (19.3, day[2]), (20.3, twilight(2, 3)), (21.8, day[3]), (28, day[3])]
        let i = max((keys.firstIndex { $0.at > h } ?? keys.count - 1) - 1, 0)
        var e = EnvironmentLook.mix(keys[i].look, keys[i + 1].look, smoothstep01((h - keys[i].at) / (keys[i + 1].at - keys[i].at)))
        e.sunDirection = direction(told, region: region, hour: hour); e.rain = told.rain
        if earned { let k = 1 - smoothstep01(abs(h - 7.2) / 1.4); if k > 0 { e.sunDirection = EnvironmentLook.turn(e, told, k).sunDirection } }
        return e
    }

    private static func hour(_ sun: Vec3, _ sky: Vec3, _ ground: Vec3, zenith: Vec3, horizon: Vec3, fog: Vec3, _ density: Float, stars: Float = 0, exposure: Float = 1, lamps: Float, clear: Float = 0, grade: ColorGrade = ColorGrade()) -> EnvironmentLook {
        var e = EnvironmentLook(); e.sunColor = sun; e.ambientSky = sky; e.ambientGround = ground; e.skyZenith = zenith; e.skyHorizon = horizon; e.fogColor = fog; e.fogDensity = density
        e.starAmount = stars; e.exposure = exposure; e.lamps = lamps; e.clear = clear; e.grade = grade; return e
    }
    private static let gold = ColorGrade(shadows: Vec3(0.94, 1, 1.08), highlights: Vec3(1.03, 1, 0.95), saturation: 0.97, contrast: 1)
    private static let palette: [[EnvironmentLook]] = [
        [hour(Vec3(2.1, 1.68, 1.36), Vec3(0.42, 0.49, 0.63), Vec3(0.24, 0.24, 0.21), zenith: Vec3(0.27, 0.36, 0.50), horizon: Vec3(0.82, 0.74, 0.72), fog: Vec3(0.64, 0.65, 0.69), 0.0130, lamps: 0.9),
         hour(Vec3(3.4, 3.0, 2.4), Vec3(0.42, 0.51, 0.60), Vec3(0.29, 0.30, 0.22), zenith: Vec3(0.20, 0.35, 0.54), horizon: Vec3(0.66, 0.73, 0.75), fog: Vec3(0.56, 0.64, 0.67), 0.0045, lamps: 0.35),
         hour(Vec3(2.5, 1.34, 0.70), Vec3(0.34, 0.34, 0.46), Vec3(0.24, 0.19, 0.16), zenith: Vec3(0.15, 0.19, 0.33), horizon: Vec3(0.76, 0.50, 0.37), fog: Vec3(0.48, 0.39, 0.38), 0.0065, stars: 0.12, lamps: 1.2),
         hour(Vec3(0.52, 0.68, 0.98), Vec3(0.19, 0.25, 0.37), Vec3(0.12, 0.15, 0.17), zenith: Vec3(0.012, 0.026, 0.062), horizon: Vec3(0.080, 0.125, 0.185), fog: Vec3(0.075, 0.115, 0.155), 0.0060, stars: 0.9, exposure: 1.3, lamps: 1.7)],
        [hour(Vec3(1.30, 1.16, 1.04), Vec3(1.05, 1.13, 1.28), Vec3(0.66, 0.64, 0.66), zenith: Vec3(0.22, 0.26, 0.32), horizon: Vec3(0.46, 0.46, 0.50), fog: Vec3(0.36, 0.38, 0.43), 0.0100, exposure: 1.12, lamps: 0.5),
         hour(Vec3(1.65, 1.68, 1.72), Vec3(1.62, 1.73, 1.86), Vec3(1.10, 1.10, 1.13), zenith: Vec3(0.34, 0.39, 0.45), horizon: Vec3(0.56, 0.60, 0.64), fog: Vec3(0.46, 0.50, 0.54), 0.0080, exposure: 1.12, lamps: 0.22),
         hour(Vec3(1.15, 0.66, 0.56), Vec3(0.44, 0.40, 0.55), Vec3(0.30, 0.22, 0.25), zenith: Vec3(0.09, 0.09, 0.17), horizon: Vec3(0.40, 0.27, 0.30), fog: Vec3(0.25, 0.20, 0.26), 0.0100, exposure: 1.15, lamps: 0.95),
         hour(Vec3(0.42, 0.53, 0.80), Vec3(0.18, 0.235, 0.36), Vec3(0.16, 0.13, 0.16), zenith: Vec3(0.012, 0.021, 0.050), horizon: Vec3(0.080, 0.100, 0.165), fog: Vec3(0.070, 0.088, 0.140), 0.0075, stars: 0.5, exposure: 1.24, lamps: 1.1)],
        [hour(Vec3(2.3, 1.85, 1.35), Vec3(0.84, 0.92, 1.02), Vec3(0.60, 0.58, 0.55), zenith: Vec3(0.10, 0.16, 0.24), horizon: Vec3(0.46, 0.42, 0.36), fog: Vec3(0.44, 0.43, 0.42), 0.0055, exposure: 1.1, lamps: 0.8, grade: gold),
         hour(Vec3(2.9, 2.5, 1.95), Vec3(0.86, 0.96, 1.06), Vec3(0.62, 0.60, 0.56), zenith: Vec3(0.13, 0.23, 0.33), horizon: Vec3(0.48, 0.50, 0.48), fog: Vec3(0.44, 0.48, 0.50), 0.0036, exposure: 1.05, lamps: 0.4, grade: gold),
         hour(Vec3(2.4, 1.14, 0.52), Vec3(0.66, 0.62, 0.74), Vec3(0.50, 0.40, 0.38), zenith: Vec3(0.045, 0.055, 0.12), horizon: Vec3(0.40, 0.22, 0.15), fog: Vec3(0.32, 0.22, 0.20), 0.0045, stars: 0.2, exposure: 1.16, lamps: 1.25, grade: gold),
         hour(Vec3(0.60, 0.74, 1.04), Vec3(0.27, 0.34, 0.50), Vec3(0.19, 0.22, 0.28), zenith: Vec3(0.010, 0.020, 0.045), horizon: Vec3(0.075, 0.105, 0.145), fog: Vec3(0.075, 0.100, 0.130), 0.0045, stars: 0.8, exposure: 1.25, lamps: 1.6, grade: gold)],
        [hour(Vec3(2.2, 1.74, 1.48), Vec3(0.50, 0.60, 0.78), Vec3(0.44, 0.50, 0.58), zenith: Vec3(0.20, 0.33, 0.56), horizon: Vec3(0.80, 0.74, 0.76), fog: Vec3(0.62, 0.65, 0.73), 0.0045, stars: 0.05, lamps: 0.7, clear: 0.6),
         hour(Vec3(3.6, 3.25, 2.8), Vec3(0.60, 0.76, 1.00), Vec3(0.55, 0.64, 0.75), zenith: Vec3(0.17, 0.39, 0.76), horizon: Vec3(0.64, 0.80, 0.94), fog: Vec3(0.53, 0.69, 0.86), 0.0021, exposure: 0.90, lamps: 0.15, clear: 1),       // a low white sun, a pale sky, blue shade
         hour(Vec3(1.15, 0.80, 0.80), Vec3(0.26, 0.32, 0.47), Vec3(0.21, 0.24, 0.32), zenith: Vec3(0.055, 0.10, 0.21), horizon: Vec3(0.29, 0.26, 0.34), fog: Vec3(0.22, 0.23, 0.31), 0.0048, stars: 0.4, exposure: 1.08, lamps: 1.15),
         hour(Vec3(0.74, 0.92, 1.22), Vec3(0.165, 0.220, 0.310), Vec3(0.130, 0.165, 0.210), zenith: Vec3(0.008, 0.018, 0.046), horizon: Vec3(0.070, 0.130, 0.185), fog: Vec3(0.080, 0.125, 0.170), 0.0036, stars: 1, exposure: 1.2, lamps: 1.3)],
    ]
}
