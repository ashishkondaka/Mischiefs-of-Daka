import Foundation
import Testing
import simd

private func near(_ a: Float, _ b: Float, _ e: Float = 1e-3) -> Bool { abs(a - b) < e }
private func near(_ a: Vec3, _ b: Vec3, _ e: Float = 1e-3) -> Bool { simd_distance(a, b) < e }

struct MathTests {
    @Test(arguments: [-3.0, -1.2, 0, 0.7, 2.9] as [Float]) func yawRoundTrips(yaw: Float) {
        #expect(near(yawOf(yawForward(yaw)), yaw))
        #expect(near(simd_dot(yawForward(yaw), yawRight(yaw)), 0))
        #expect(near(simd_cross(yawForward(yaw), .up), yawRight(yaw)))
    }
    @Test func yawZeroFacesMinusZ() { #expect(near(yawForward(0), Vec3(0, 0, -1))) }

    @Test(arguments: [0, 3.5, -3.5, 9.9, -20] as [Float]) func wrapStaysInRange(a: Float) {
        let w = wrapAngle(a)
        #expect(w >= -.pi - 1e-4 && w <= .pi + 1e-4)
        #expect(near(cos(w), cos(a), 1e-2) && near(sin(w), sin(a), 1e-2))
    }

    @Test func dampIsFrameRateIndependent() {
        var many: Float = 0
        for _ in 0..<60 { many = damp(many, 10, 4, 1 / 60) }
        #expect(near(many, damp(0, 10, 4, 1), 1e-2))
    }

    @Test func reverseZMapsNearToOneAndFarToZero() {
        let p = simd_float4x4.perspectiveReverseZ(fovY: 1, aspect: 1.5, near: 0.1, far: 500)
        let n = p * Vec4(0, 0, -0.1, 1), f = p * Vec4(0, 0, -500, 1)
        #expect(near(n.z / n.w, 1)); #expect(near(f.z / f.w, 0))
    }

    @Test func lookAtPutsTheTargetStraightAhead() {
        let v = simd_float4x4.lookAt(eye: Vec3(3, 4, 5), target: Vec3(0, 1, 0)).point(Vec3(0, 1, 0))
        #expect(near(v.x, 0) && near(v.y, 0) && v.z < 0)
    }

    @Test func seededRandomRepeatsAndStaysInUnitRange() {
        var a = SeededRandom(7), b = SeededRandom(7)
        for _ in 0..<500 { let x = a.unit(); #expect(x == b.unit()); #expect(x >= 0 && x < 1) }
    }
}

struct MeshDataTests {
    /// Six times the signed volume: positive when faces point outward.
    private func volume(_ m: MeshData) -> Float {
        stride(from: 0, to: m.indices.count, by: 3).reduce(0) { v, i in
            let p = (0..<3).map { m.vertices[Int(m.indices[i + $0])].position.xyz }
            return v + simd_dot(p[0], simd_cross(p[1], p[2]))
        }
    }
    @Test func vertexMatchesTheShaderLayout() { #expect(MemoryLayout<Vertex>.stride == 48); #expect(MemoryLayout<ParticleInstance>.stride == 64) }

    @Test func boxFacesPointOutwardEvenWhenMirrored() {
        var b = MeshBuilder(); b.box(Vec3(2, 1, 3), .init(Vec3(1, 1, 1)))
        #expect(volume(b.mesh) > 0)
        var mirrored = MeshData(); mirrored.append(b.mesh, .scale(Vec3(-1, 1, 1)))
        #expect(volume(mirrored) > 0)
    }

    @Test func appendOffsetsIndicesAndTransformsNormals() {
        var b = MeshBuilder(); b.disc(radius: 1, .init(Vec3(1, 1, 1), .grass))
        var m = b.mesh; let n = m.vertices.count
        m.append(b.mesh, .translation(Vec3(0, 5, 0)) * .rotX(.pi))
        #expect(m.vertices.count == n * 2); #expect(m.indices.max() == UInt32(n * 2 - 1))
        #expect(near(m.vertices[n].normal.xyz, Vec3(0, -1, 0))); #expect(m.vertices[n].position.w == Float(Surface.grass.rawValue))
        #expect(near(m.bounds.min.y, 0) && near(m.bounds.max.y, 5))
    }
}

struct SavingTests {
    @Test func progressSurvivesCoding() throws {
        var p = Progress(); p.checkpoint = 4; p.glimmers = 210; p.maxHealth = 7; p.tools = [.emberToss, .burstSeed]; p.activeTool = .burstSeed
        p.litLanterns = [0, 2]; p.collected = [3, 1004, 2999]; p.playTime = 812.5; p.finished = true; p.endingPending = true
        p.scenes = [0, 60, 104]; p.questsBegun = [0, 3]; p.questsDone = [0]; p.questMarks = [301, 304]; p.pages = [2, 9]; p.choices = [1, 10]
        p.keyItems = [.sunLens]; p.beatenGuardians = Set(Guardian.allCases); p.upgrades = [Upgrade.staff.rawValue: 2]; p.spentGlimmers = 45
        p.rides = [.bike, .skiff]; p.trials = [0: 41.25, 5: 63]; p.rideLesson = 3
        #expect(try JSONDecoder().decode(Progress.self, from: JSONEncoder().encode(p)) == p)
    }
    @Test func storeRoundTripsAndClears() throws {
        let name = "tumblewick.tests.\(UUID())", store = SaveStore(defaults: try #require(UserDefaults(suiteName: name)))
        defer { UserDefaults.standard.removePersistentDomain(forName: name) }
        #expect(store.progress == nil)
        var p = Progress(); p.glimmers = 9; store.progress = p
        #expect(store.progress == p)
        store.progress = nil; #expect(store.progress == nil)
    }
    @Test func settingsTolerateMissingBrokenAndExtremeKeys() throws {
        let s = try JSONDecoder().decode(GameSettings.self, from: Data(#"{"renderScale": 9, "upscaler": "holograms", "mirrored": true, "music": "loud"}"#.utf8))
        #expect(s.renderScale == 1 && s.upscaler == .metalFXTemporal && s.mirrored && s.music == GameSettings().music)
    }
    @Test func newSettingsAreKeptAndExtraFramesNeedAFastCoolScreen() throws {
        var s = GameSettings(); s.cameraStyle = .close; s.keepLog = true; s.extraFrames = true; s.fps120 = true
        #expect(try JSONDecoder().decode(GameSettings.self, from: JSONEncoder().encode(s)) == s)
        #expect(s.render().frameInterpolation && s.render().targetFPS == 60 && s.render().measuresPasses)
        #expect(!GameSettings().render().frameInterpolation && !GameSettings().keepLog && GameSettings().cameraStyle == .automatic)
        for tired in [GameSettings.Strain(heat: .serious), .init(lowPower: true), .init(memoryTight: true), .init(screenRate: 60)] { #expect(!s.render(under: tired).frameInterpolation) }
    }
    /// Clothes have a drawer of their own: a new game empties the journey and nothing else.
    @Test func theWardrobeOutlivesANewGame() throws {
        let name = "tumblewick.tests.\(UUID())", store = SaveStore(defaults: try #require(UserDefaults(suiteName: name)))
        defer { UserDefaults.standard.removePersistentDomain(forName: name) }
        #expect(store.closet == Closet())
        var c = Closet(); c.wardrobe.outfit.headwear = .flowerCrown; c.wardrobe.outfit.scarfGlows = false; c.wardrobe.earned = ["headwear.flowerCrown"]; c.seen = ["headwear.flowerCrown"]
        store.closet = c; store.progress = Progress(); store.progress = nil
        #expect(store.closet == c)
        let odd = try JSONDecoder().decode(Outfit.self, from: Data(#"{"headwear": "saucepan", "cut": "coat"}"#.utf8))
        #expect(odd.headwear == Outfit().headwear && odd.cut == .coat)
    }
    @Test func balancedPresetIsTheDefault() { #expect(GameSettings.Preset.balanced.matches(GameSettings())) }
}
