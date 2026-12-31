import Foundation
import Metal
import simd
import Testing

@MainActor struct RayTests {
    @Test func oldSettingsGetStoryScenesAndNewOnesSurvive() throws {
        #expect(try JSONDecoder().decode(GameSettings.self, from: Data(#"{"mirrored": true}"#.utf8)).rayTracing == .scenes)
        #expect(try JSONDecoder().decode(GameSettings.self, from: Data(#"{"rayTracing": "sometimes"}"#.utf8)).rayTracing == .scenes)
        for m in RayTracing.allCases { var s = GameSettings(); s.rayTracing = m; #expect(try JSONDecoder().decode(GameSettings.self, from: JSONEncoder().encode(s)) == s); #expect(s.render().rayTracing == m) }
    }

    @Test func aTiredDeviceTracesNothing() {
        var s = GameSettings(); s.rayTracing = .full
        for tired in [GameSettings.Strain(heat: .serious), .init(heat: .critical), .init(lowPower: true), .init(memoryTight: true)] { #expect(s.render(under: tired).rayTracing == .off) }
    }

    @Test func rowIsThereOnlyWhereItWorks() {
        let before = SettingsRow.offersRayTracing; defer { SettingsRow.offersRayTracing = before }
        SettingsRow.offersRayTracing = false; #expect(!SettingsRow.rows(for: .picture).contains { $0.title == "Ray tracing" })
        SettingsRow.offersRayTracing = true; var s = GameSettings()
        let row = SettingsRow.rows(for: .picture).first { $0.title == "Ray tracing" }; #expect(row != nil)
        row?.nudge(&s, 1); #expect(s.rayTracing == .full); row?.nudge(&s, 1); #expect(s.rayTracing == .off)
    }

    @Test func scenesGetEverythingAndPlayTheLightVersion() {
        typealias S = RayTracer.Share
        #expect(S.wanted(.off, scene: 1, level: 2, shadows: true) == S() && S.wanted(.full, scene: 1, level: 0, shadows: true) == S())
        #expect(S.wanted(.scenes, scene: 0, level: 2, shadows: true) == S())
        #expect(S.wanted(.scenes, scene: 1, level: 2, shadows: true) == S(mirrors: 1, sun: 1, ambient: 1, lamp: 1))
        #expect(S.wanted(.full, scene: 0, level: 2, shadows: true) == S(mirrors: 1, sun: 1))
        #expect(S.wanted(.full, scene: 1, level: 1, shadows: true) == S(mirrors: 1, sun: 1))
        #expect(S.wanted(.full, scene: 1, level: 2, shadows: false) == S(mirrors: 1, ambient: 1))
    }

    @Test func missedFramesTakeRaysAwayOneLevelAtATime() {
        var t = RayTracer.Temper(), frame = 0; func run(_ load: Float, _ n: Int, extras: Bool = true) -> Int { (0..<n).reduce(0) { a, _ in frame += 1; return a + (t.step(load: load, measured: frame, active: t.level > 0, extras: extras) ? 1 : 0) } }
        #expect(run(0.7, 500) == 0 && t.level == 2)                             // full, but in time
        #expect(run(0.95, 4) == 0 && t.level == 2)                              // a hiccup
        #expect(run(0.95, 1) == 1 && t.level == 1); #expect(run(0.95, 5) == 1 && t.level == 0); #expect(run(0.95, 50) == 0 && t.level == 0)
        #expect(run(0.4, 1200) == 0 && t.level == 0); _ = run(0.4, 1); #expect(t.level == 1)
        _ = run(0.95, 5); #expect(t.level == 0); _ = run(0.4, 2000); #expect(t.level == 0); _ = run(0.4, 500); #expect(t.level == 1)      // it failed soon, so the next try waits longer
        var light = RayTracer.Temper(); for i in 1...5 { _ = light.step(load: 0.95, measured: i, active: true, extras: false) }; #expect(light.level == 0)
        var same = RayTracer.Temper(); for _ in 0..<50 { _ = same.step(load: 0.95, measured: 3, active: true, extras: true) }; #expect(same.level == 2)       // one measurement counts once
    }

    @Test func shapesKeepEveryTriangleOnce() {
        var b = MeshBuilder(); b.box(Vec3(2, 1, 3), .init(Vec3(0.5, 0.25, 1))); let mesh = PackedMesh(b.mesh), s = RayShapes([(head: 7, mesh: mesh)])
        #expect(MemoryLayout<RayPrimitive>.stride == 16 && MemoryLayout<RayRecord>.stride == 48)
        #expect(s.ofHead == [7: 0] && s.shapes.count == 1); guard let one = s.shapes.first else { return }
        #expect(one.triangles == b.mesh.indices.count / 3 && !one.wide && one.indices % 16 == 0 && one.primitives % 16 == 0 && s.data.count >= one.primitives + one.triangles * 16)
        #expect(RayShapes([]).shapes.isEmpty)
    }
}
