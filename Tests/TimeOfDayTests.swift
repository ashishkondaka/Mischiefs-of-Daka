import CoreGraphics
import Foundation
import simd
import Testing

struct TimeOfDayTests {
    private static func told(_ region: Int) -> EnvironmentLook { var e = EnvironmentLook(); e.sunDirection = DayLight.direction(Float(region) * 1.3 - 1, 0.7); e.rain = region == 1 ? 0.8 : 0; return e }
    private func light(_ e: EnvironmentLook) -> Float { (e.sunColor + e.ambientSky).sum() }
    private func run(_ c: inout DayClock, _ seconds: Float, held: Bool = false, onStage: Bool = false, cut: Bool = false) { for _ in 0..<Int((seconds * 60).rounded()) { c.update(dt: 1 / 60, held: held, onStage: onStage, cut: cut, region: 0) } }
    private func tap(_ c: inout DayClock) { run(&c, 0.1, held: true); run(&c, 5) }

    @Test func nothingChangesUntilItIsUsed() {
        var c = DayClock(); run(&c, 3)
        for r in 0..<4 { let t = Self.told(r), e = c.light(t, region: r); #expect(e.sunColor == t.sunColor && e.sunDirection == t.sunDirection && e.ambientSky == t.ambientSky && e.lamps == 1) }
        #expect(c.time == .story && c.choice == nil && c.darkness == nil)
    }

    @Test(arguments: [false, true]) func aTapGoesOnToTheNextTime(calm: Bool) {
        var c = DayClock(); c.calm = calm
        for t in [TimeOfDay.morning, .day, .dusk, .night, .story, .morning] { tap(&c); #expect(c.time == t); #expect(c.choice == t.hour); #expect(!c.isSweeping) }
    }

    @Test func holdingLetsTimeRunAndLettingGoStopsIt() {
        var c = DayClock(); c.restore(12); run(&c, 2, held: true)
        #expect(c.isRunning && c.hour > 14); let h = c.hour; run(&c, 2)
        #expect(!c.isRunning && c.hour == h && c.choice == h)
        run(&c, 11, held: true); #expect((0..<24).contains(c.hour))
    }

    @Test(arguments: 0..<4) func theLightNeverStopsOrJumps(region: Int) {
        let t = Self.told(region); var last = DayLight.look(t, region: region, hour: 0)
        for m in 1...2880 {
            let e = DayLight.look(t, region: region, hour: Float(m) / 120)
            #expect(e.sunDirection.y > 0.15 && e.sunDirection.y < 0.98 && abs(e.sunDirection.length - 1) < 0.001)
            #expect(simd_dot(e.sunDirection, last.sunDirection) > 0.9999)
            #expect(e.sunColor.min() > 0.05 && e.ambientSky.min() > 0.1 && e.exposure > 0.5 && light(e).isFinite)
            #expect(abs(light(e) - light(last)) < 0.03 * light(last)); #expect(e.rain == t.rain); last = e
        }
        #expect(DayLight.look(t, region: region, hour: 23.5).lamps > 2 * DayLight.look(t, region: region, hour: 13).lamps)
        #expect(DayLight.darkness(23.5) == 1 && DayLight.darkness(2) == 1 && DayLight.darkness(13) == 0)
    }

    @Test func aSceneTakesTheTalesLightAndGivesTheHourBack() {
        var c = DayClock(); c.restore(TimeOfDay.night.hour); let t = Self.told(0), night = c.light(t, region: 0)
        #expect(light(night) != light(t))
        run(&c, 1 / 60, onStage: true, cut: true); #expect(light(c.light(t, region: 0)) == light(t)); #expect(c.time == .night)
        run(&c, 1, held: true, onStage: true, cut: true); #expect(c.time == .night)
        run(&c, 4); #expect(abs(light(c.light(t, region: 0)) - light(night)) < 0.001)
    }

    @Test func theEarnedDawnIsTheMorning() {
        let dawn = Self.told(3), e = DayLight.look(dawn, region: 3, hour: 7.2, earned: true)
        #expect(simd_distance(e.sunColor, dawn.sunColor) < 0.001 && simd_dot(e.sunDirection, dawn.sunDirection.unit) > 0.999)
    }

    @Test func lampsScaleOnlyWhenTheHourAsks() {
        let l = [PointLight(position: .zero, radius: 4, color: Vec3(1, 1, 1))]; var e = EnvironmentLook()
        #expect(e.lit(l)[0].color == l[0].color); e.lamps = 1.5; #expect(e.lit(l)[0].color == Vec3(1.5, 1.5, 1.5))
    }

    @Test func theChoiceIsRememberedAndOldSettingsStillLoad() throws {
        var s = GameSettings(); #expect(s.hour == nil); s.hour = 19.3
        #expect(try JSONDecoder().decode(GameSettings.self, from: JSONEncoder().encode(s)) == s)
        let old = try JSONDecoder().decode(GameSettings.self, from: Data(#"{"music":0.4,"mirrored":true}"#.utf8)); #expect(old.hour == nil && old.mirrored)
        #expect(try JSONDecoder().decode(GameSettings.self, from: Data(#"{"hour":"noon","music":0.4}"#.utf8)).hour == nil)
        #expect(try JSONDecoder().decode(GameSettings.self, from: Data(#"{"hour":25}"#.utf8)).hour == 1)
        #expect(GameSettings.Preset.allCases.allSatisfy { p in var x = s; p.apply(to: &x); return x.hour == s.hour })
        var c = DayClock(); c.restore(.infinity); #expect(c.time == .story)
    }

    @Test(arguments: ControlLayoutTests.sizes + [(466, 678), (678, 466), (669, 951), (951, 669)]) func theButtonIsClearOfEverything(_ w: CGFloat, _ h: CGFloat) {
        for scale in [0.75, 1, 1.3] { for mirrored in [false, true] { for notch in [false, true] {
            let insets: ControlLayout.Insets = !notch ? .init() : w > h ? .init(top: 0, leading: 59, bottom: 21, trailing: 59) : .init(top: 59, leading: 0, bottom: 34, trailing: 0)
            if notch, min(w, h) < 375 { continue }
            let l = ControlLayout(size: CGSize(width: w, height: h), insets: insets, userScale: scale, mirrored: mirrored), here = "\(w)x\(h) x\(scale) mirrored \(mirrored) notch \(notch)"
            for chip in [false, true] {
                let d = l.dayButton(besideTool: chip), box = CGRect(x: d.center.x - d.radius, y: d.center.y - d.radius, width: d.radius * 2, height: d.radius * 2)
                #expect(l.safe.insetBy(dx: -0.5, dy: -0.5).contains(box), "off screen at \(here)")
                #expect(!box.intersects(l.bossBar), "on the boss bar at \(here), chip \(chip)")
                #expect(!box.intersects(l.dialogue), "on the dialogue at \(here)")
                #expect(!box.intersects(CGRect(x: l.hudX, y: l.safe.minY, width: l.hudWidth, height: 97 * l.ui)) || chip, "on the health block at \(here)")
                if !chip { #expect(!box.intersects(l.interactPill), "on the pill at \(here)")
                    for (b, o) in l.discs { #expect(hypot(o.center.x - d.center.x, o.center.y - d.center.y) > o.radius + d.radius + 2, "on \(b) at \(here)") } }
            }
        } } }
    }
}
