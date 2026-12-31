import AVFoundation
import Foundation
import Testing
import simd

/// The shipped isles and the real simulation, without a window.
struct JourneyTests {
    @Test func theWholeRouteCanBePlayed() {
        let run = RouteBot.run(), where_ = run.failures.map { "node \($0.node) \($0.move) \($0.reason)" }
        #expect(run.failures.isEmpty, "\(where_)")
        #expect(run.world.phase == .victory)
        #expect(run.world.progress.litLanterns == [0, 1, 2, 3] && run.world.progress.tools.count == ToolKind.allCases.count)
    }

    /// Problems that were looked at and accepted would be listed here by the start of their line. There are none now.
    private static let accepted: [String] = []
    @Test func theLevelHasNoKnownFaults() {
        let level = LevelData.build()
        let found = LevelValidator.problems(in: level).filter { line in !Self.accepted.contains { line.hasPrefix($0) } }
        #expect(found.isEmpty, "\(found.joined(separator: "\n"))")
    }

    /// Continue puts Daka where the save says, with the way behind him open and the way ahead shut.
    @Test func everyCheckpointCanBeContinuedFrom() {
        let level = LevelData.build()
        #expect(!level.checkpoints.isEmpty)
        for cp in level.checkpoints {
            var p = Progress(); p.checkpoint = cp.index; p.tools = [.emberToss]; p.activeTool = .emberToss; p.glimmers = 12
            p.litLanterns = Set(0..<cp.region)
            let w = World(level: level, progress: p)
            for _ in 0..<90 { w.step(dt: 1 / 60, input: InputState()) }
            #expect(simd_distance(w.player.position, cp.position) < 1.5, "checkpoint \(cp.index) starts Daka at \(w.player.position), not \(cp.position)")
            #expect(w.phase == .playing && w.progress.tools == p.tools && w.progress.glimmers >= 12 && w.progress.litLanterns == p.litLanterns)
        }
    }
    @Test func aCheckpointThatNoLongerExistsStillStarts() {
        var p = Progress(); p.checkpoint = 9999
        let w = World(level: LevelData.build(), progress: p)
        for _ in 0..<60 { w.step(dt: 1 / 60, input: InputState()) }
        #expect(w.phase == .playing && w.player.position.x.isFinite)
    }
}

struct ArtTests {
    @Test func everyMeshIsBuiltAndSound() {
        for id in MeshID.allCases {
            let m = MeshLibrary.make(id)
            #expect(!m.indices.isEmpty && m.indices.count % 3 == 0, "\(id) is empty")
            #expect(m.indices.allSatisfy { Int($0) < m.vertices.count }, "\(id) points past its vertices")
            #expect(m.vertices.allSatisfy { $0.position.x.isFinite && $0.position.y.isFinite && $0.position.z.isFinite && simd_length($0.normal.xyz) > 0.5 }, "\(id) has broken vertices")
        }
    }
}

struct SoundTests {
    private static let cues: [SoundCue] = [
        .jump, .doubleJump, .land, .footstep, .dash, .swing, .spin, .stomp, .hitEnemy, .enemyDefeated, .hurt, .defeated, .respawn,
        .glimmer, .bigGlimmer, .petal, .toolGet, .toolSwitch, .ember, .gust, .seedThrow, .explosion, .spring, .checkpoint, .lantern,
        .gate, .breakRock, .pinwheel, .enemyAlert, .enemyShoot, .bossRoar, .bossSlam, .bossHurt, .victory, .uiTap, .talk, .denied,
        .counter, .perfectDodge, .finisher, .questBegun, .questDone, .page, .companion, .bell, .humA, .humB, .humC, .humD,
        .rideCall, .rideHop, .rideLand, .rideBoost, .rideBump, .rideTrick, .rideBell, .rideSkid, .rideRail,
        .stepGrass, .stepWood, .stepStone, .stepSnow, .landWood, .landStone, .landSnow, .breakWood, .coins, .dress, .uiConfirm, .uiBack]

    /// Each cue goes through the real director and mixer, captured offline.
    @Test func everyCueIsHeard() async throws {
        #expect(Self.cues.count == SoundRecipe.allCases.count, "a cue is missing from this list")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2)), director = AudioDirector(offline: format)
        director.start()
        for _ in 0..<600 where !director.isLoaded { try await Task.sleep(for: .milliseconds(50)) }
        try #require(director.isLoaded)
        let engine = try #require(director.graph?.engine), buffer = try #require(AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: 1024))
        func peak(_ blocks: Int) throws -> Float {
            var top: Float = 0
            for _ in 0..<blocks {
                #expect(try engine.renderOffline(1024, to: buffer) == .success)
                for c in 0..<2 { if let s = buffer.floatChannelData?[c] { for i in 0..<Int(buffer.frameLength) { top = max(top, abs(s[i])) } } }
            }
            return top
        }
        for cue in Self.cues {
            for _ in 0..<400 where try peak(1) > 0.0005 {}                 // let the last one ring out
            director.play(cue, at: nil, listener: .zero, listenerYaw: 0)
            let p = try peak(12)
            #expect(p > 0.01 && p <= 1, "\(cue) peaks at \(p)")
        }
    }
}

struct OldSaveTests {
    private func read(_ s: String) -> Progress? { SaveStore.readProgress(Data(s.utf8)) }

    @Test func anOlderSaveKeepsWhatItHas() throws {
        let p = try #require(read(#"{"checkpoint": 20, "glimmers": 140, "tools": [0, 9], "litLanterns": [0, 1], "playTime": 900, "hats": 3}"#))
        #expect(p.checkpoint == 20 && p.glimmers == 140 && p.playTime == 900 && p.litLanterns == [0, 1])
        #expect(p.tools == [.emberToss] && p.activeTool == .emberToss && p.maxHealth == Progress().maxHealth)
    }
    @Test func oneBrokenEntryDoesNotCostTheRest() throws {
        let p = try #require(read(#"{"checkpoint": "far", "glimmers": -4, "maxHealth": 900, "tools": 7, "collected": [3, "x", 5], "finished": true}"#))
        #expect(p.checkpoint == 0 && p.glimmers == 0 && p.maxHealth <= 30 && p.tools.isEmpty && p.activeTool == nil && p.collected == [3, 5] && p.finished)
    }
    @Test(arguments: ["", "{", "[]", "{}", "null", "7", "{\"checkpoint\": 3"]) func rubbishIsNoSave(text: String) { #expect(read(text) == nil) }

    @Test func aHotOrTiredDeviceGetsLessWork() {
        var s = GameSettings(); s.fps120 = true; s.renderScale = 0.75; s.dynamicResolution = false
        #expect(s.render().targetFPS == 120 && s.render().renderScale == 0.75)
        #expect(s.render(under: .init(lowPower: true)).targetFPS == 60)
        let hot = s.render(under: .init(heat: .serious)), burning = s.render(under: .init(heat: .critical))
        #expect(hot.targetFPS == 60 && hot.renderScale == 0.5 && hot.dynamicResolution && !hot.godRays)
        #expect(burning.targetFPS == 30 && burning.renderScale < hot.renderScale && burning.grassDensity < hot.grassDensity)
        #expect(s.render(under: .init(screenRate: 60)).targetFPS == 60)
    }
}
