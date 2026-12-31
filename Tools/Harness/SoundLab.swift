import AVFoundation

/// Looks after the sounds without ears: `harness sounds <folder>` writes every code-made sound and every recorded one as raw samples to measure,
/// `harness mix out.wav` renders a busy half minute through the real director. `steps()` counts the ground under the boots on the whole route.
enum SoundLab {
    static func dump(_ folder: String) throws {
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        func write(_ x: [Float], _ name: String) throws { try x.withUnsafeBytes { try Data($0).write(to: URL(filePath: folder + "/" + name + ".f32")) } }
        for s in SoundRecipe.allCases {
            guard let r = s.recording else { continue }
            for v in 0..<s.elder.traits.variants { try write(s.elder.render(variant: v), "\(s)-code-\(v)") }
            guard let all = r.perform(over: s) else { print("\(s): recording missing"); continue }
            for (i, x) in all.enumerated() { try write(x, "\(s)-new-\(i)") }
        }
    }

    /// Steps, blows, breaking things, glimmers and music at once: peaks, clipped samples and jumps from one sample to the next.
    static func mix(_ out: String, seconds: Int) async throws {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2) else { return }
        let began = ContinuousClock.now, bank = await SoundRenderer.effects(), took = ContinuousClock.now - began
        print("effects ready in \(took), \(bank.reduce(0) { $0 + $1.reduce(0) { $0 + Int($1.buffer.frameLength) * 4 } } / 1024) KB")
        let director = AudioDirector(offline: format); director.start()
        while !director.isLoaded { try await Task.sleep(for: .milliseconds(20)) }
        guard let engine = director.graph?.engine, let b = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: 735) else { return }
        var left: [Float] = [], right: [Float] = [], random = SeededRandom(5); let steps: [SoundCue] = [.footstep, .stepGrass, .stepWood, .stepStone, .stepSnow]
        for f in 0..<seconds * 60 {
            func cue(_ c: SoundCue, _ d: Float = 0) { director.play(c, at: d == 0 ? nil : Vec3(random.range(-d, d), 0, random.range(-d, d)), listener: .zero, listenerYaw: 0) }
            if f % 17 == 0 { cue(steps[f / 300 % 5]) }
            if f % 23 == 0 { cue(.swing) }; if f % 23 == 6 { cue(.hitEnemy, 4) }; if f % 9 == 0, f % 300 < 90 { cue(.glimmer, 2) }
            if f % 97 == 0 { cue(.breakRock, 6) }; if f % 131 == 0 { cue(.breakWood, 6) }; if f % 71 == 0 { cue([.land, .landWood, .landStone, .landSnow][f / 71 % 4]) }
            if f % 400 == 200 { cue(.gate, 8) }; if f % 350 == 100 { cue(.coins) }; if f % 210 == 50 { cue([.uiTap, .uiConfirm, .uiBack, .denied, .dress, .toolSwitch][f / 210 % 6]) }; if f % 500 == 450 { cue(.explosion, 5) }
            director.update(region: 0, intensity: f % 600 > 300 ? 1 : 0, dt: 1 / 60)
            guard try engine.renderOffline(735, to: b) == .success, let d = b.floatChannelData else { continue }
            left += UnsafeBufferPointer(start: d[0], count: 735); right += UnsafeBufferPointer(start: d[1], count: 735)
        }
        let all = left + right, top = all.reduce(0) { max($0, abs($1)) }, rms = (all.reduce(0) { $0 + $1 * $1 } / Float(all.count)).squareRoot()
        print(String(format: "%d s: peak %.3f (%.1f dBFS), rms %.3f, samples at or over 1: %d", seconds, top, 20 * log10(top), rms, all.count { abs($0) >= 1 }))
        if let whole = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(left.count)), let d = whole.floatChannelData {
            d[0].update(from: left, count: left.count); d[1].update(from: right, count: right.count); whole.frameLength = whole.frameCapacity
            var plain = format.settings; plain[AVLinearPCMIsNonInterleaved] = false
            try AVAudioFile(forWriting: URL(filePath: out), settings: plain, commonFormat: .pcmFormatFloat32, interleaved: false).write(from: whole)
        }
    }

    static func steps() {
        var count: [String: Int] = [:], where_: [String: Vec3] = [:]
        _ = RouteBot.run(onFoot: true) { w in
            for case .sound(let c, let p) in w.drainEvents() where "\(c)".hasPrefix("step") || c == .footstep || "\(c)".hasPrefix("land") {
                let key = "\(w.region) \(c) \(w.collision.groundSurface)"; count[key, default: 0] += 1; where_[key] = p
            }
        }
        for (k, n) in count.sorted(by: { $0.key < $1.key }) { print(k, n, where_[k].map { "\($0)" } ?? "") }
    }
}
