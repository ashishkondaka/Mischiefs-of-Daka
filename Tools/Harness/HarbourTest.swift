import simd

/// Flies the long glides of Galehitch the way a hurried thumb does: crooked, late, wavering, slow.
enum HarbourTest {
    static func run() -> Bool {
        var l = LevelData.build(), good = 0, all = 0; l.enemies.removeAll { $0.kind != .boss }
        let flights: [(String, Vec3, Vec3, floor: Float)] = [
            ("sail floor to salt", Vec3(50, 20.6, -514.5), Vec3(-40, 16.5, -508), 15.5), ("wreck to salt", Vec3(-70, 20.7, -577), Vec3(-55, 16.5, -508), 15.5),
            ("ledge to Halfway Rock", Vec3(188, 36.6, -567), Vec3(74, 24.6, -562), 23.5), ("Lamp Rock to salt", Vec3(-121, 43.1, -613), Vec3(-58, 16.5, -508), 15.5)]
        for (name, from, to, floor) in flights {
            var p = Progress(); p.rides = [.skiff]; p.rideLesson = 3; p.litLanterns = [0, 1, 2]; p.beatenGuardians = Set(Guardian.allCases); p.scenes = Set(CutsceneID.allCases.map(\.rawValue))
            let w = World(level: l, progress: p); w.cutscenes.enabled = false
            var lost: [String] = [], least: Float = 99
            for aim in [Float(-12), -6, 0, 6, 12] { for style in ["clean", "late", "wavering", "no hop"] {
                let yaw = yawOf(to - from); for _ in 0..<600 where w.phase != .playing { w.step(dt: 1 / 60, input: InputState()) }                        // back from the last fall
                if w.player.mount != nil { w.player.dismount(w) }
                w.player.teleport(to: from, yaw: yaw); w.camera.snap(behind: w.player); for _ in 0..<45 { w.step(dt: 1 / 60, input: InputState()) }
                var i = InputState(); i.ridePressed = true; w.step(dt: 1 / 60, input: i)
                var t: Float = 0, air: Float = 0, flown = false, down = false
                while t < 20, !down, w.phase == .playing {
                    t += 1 / 60; i = InputState(); let at = w.player.position, off = air > 0 ? aim : 0
                    // Aims at the middle of the far rock until it is near, always a little wrong.
                    let wave: Float = style == "wavering" ? 14 * sin(t * 2.6) : 0, d = (to - at).flat, course = yawOf(d) + (off + wave) * .pi / 180
                    RideTest.steer(w, yawForward(course), &i)
                    if !w.player.grounded { if air == 0, style == "clean" || style == "wavering" { i.jumpPressed = true }; air += 1 / 60; i.jumpHeld = (style != "late" || air > 0.4) && d.length > 20 }          // folds the sail over the rock
                     else if air > 0.6 { down = true } else { air = 0 }
                    flown = flown || air > 0.6; w.step(dt: 1 / 60, input: i)
                }
                all += 1; let at = w.player.position
                if down, flown, at.y > floor { good += 1; least = min(least, at.y - floor) } else { lost.append("\(style) \(Int(aim)) at \(Int(at.x)) \(Int(at.y)) \(Int(at.z))") }
            } }
            print("\(name): \(20 - lost.count) of 20 land", lost.isEmpty ? "" : lost.joined(separator: "; "))
        }
        print("harbour: \(good) of \(all) glides land"); return good >= all * 9 / 10
    }
}
