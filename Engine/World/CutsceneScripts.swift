import Foundation
import simd

/// Every scene as data: camera, marks, gestures and lines. Positions hang on whoever or whatever the scene is about, so moving a landmark moves its scene.
enum CutsceneScripts {
    static func beats(_ id: CutsceneID, world: World) -> [StageBeat] {
        let hero = world.player.position, yaw = world.player.yaw
        /// Points around Daka: right, up, ahead.
        func near(_ r: Float, _ u: Float, _ f: Float) -> Vec3 { hero + yawRight(yaw) * r + yawForward(yaw) * f + Vec3(0, u, 0) }
        func wick(_ t: String, _ m: SpeakerMood = .calm) -> Dialogue { Dialogue("Daka", t, m) }
        func nib(_ t: String, _ m: SpeakerMood = .calm) -> Dialogue { Dialogue("Nib", t, m) }
        func hush(_ t: String, _ m: SpeakerMood = .calm) -> Dialogue { Dialogue("Hush", t, m) }
        let face = near(0, 1.36, 0), moth = near(-0.62, 1.47, 0.38)
        let pair = StageShot(near(0.55, 1.42, 2.5), near(0.35, 1.44, 2.2), at: near(-0.24, 1.36, 0.1), fov: 36, aperture: 0.8)      // Daka and Nib, from the front
        let overShoulder = StageShot(near(0.75, 1.92, -1.85), near(0.6, 1.88, -1.7), at: moth + Vec3(0, 0.02, 0), fov: 27, aperture: 0.9)

        switch id {
        case .arrival: return [
            StageBeat(seconds: 5, shot: StageShot(near(-15, 13, 14), near(-9, 7, 11), at: near(0, 2, -4), near(0, 1.2, 0), fov: 50, aperture: 0.1), cues: [.black, .sound(.bell, near(0, 6, -30))]),
            StageBeat(seconds: 2.4, shot: StageShot(near(-1.5, 1.12, 2.6), near(-1.1, 1.22, 2.3), at: face, fov: 34, aperture: 0.8), cues: [.look(.wick, near(-1.6, 0, 6))],
                      lines: [wick("Thursday. It was only Thursday. I put my hand up for one night a week.", .worried)]),
            StageBeat(seconds: 3, shot: StageShot(near(-1.4, 1.9, -3.2), near(-0.7, 2.6, -4.4), at: near(0, 1.2, 1), near(0, 2.2, 14), fov: 48, aperture: 0.15), cues: [.look(.wick, near(0, 0, 10))],
                      lines: [wick("Right. One lamp left, one road up. Up, then.", .calm)])]

        case .nib: return [
            StageBeat(seconds: 1.8, shot: StageShot(near(0.7, 1.38, 2.9), near(0.45, 1.42, 2.5), at: near(-0.12, 1.30, 0.1), fov: 37, aperture: 0.8),
                      cues: [.mark(.nib, near(0.40, 1.25, 0.3)), .walk(.nib, moth), .look(.nib, face), .burst(.emberBurst, near(0.40, 1.3, 0.3), 0.8), .sound(.ember, moth), .gesture(.nib, .shiver)],
                      lines: [nib("Excuse me. Some of us were asleep in there.", .cheeky), wick("You live in my lamp?", .calm)]),
            StageBeat(shot: overShoulder, cues: [.look(.nib, face), .look(.wick, moth)],
                      lines: [nib("I am Nib. I do not live here. I am only here for the warmth.", .proud), nib("Did you see it go over? The big one. The bell.", .worried)]),
            StageBeat(seconds: 2, shot: pair, cues: [.gesture(.nib, .spin)],
                      lines: [wick("You know what it is.", .calm), nib("No! No. I am a moth. What would I know. ...Shall we go? I will come along. For the warmth.", .worried)])]

        case .lantern0, .lantern1, .lantern2:
            let i = id.rawValue - CutsceneID.lantern0.rawValue
            guard let l = world.level.objects.first(where: { if case .greatLantern(i) = $0.kind { true } else { false } }) else { return [] }
            let base = l.position, out = (hero - base).flat.length > 0.3 ? (hero - base).flat.unit : Vec3(0, 0, 1), side = Vec3(-out.z, 0, out.x), s = l.scale
            let flame = base + Vec3(0, 3.6 * s, 0)
            let gate = Guardian(rawValue: i).flatMap { QuestPlaces.gate($0, in: world.level)?.position } ?? base
            let toGate = (gate - base).flat.unit, perch = flame - toGate * 7 + Vec3(0, 3, 0)
            let said: [Dialogue] = [
                [nib("It smells of bread. And of somebody. It smells of somebody being very careful.", .sad)],
                [nib("One chair short. Every year. You would think a person would count.", .sad), nib("...Or a moth would. A moth could have said something.", .worried)],
                [nib("I did not know it got that cold in there. I went, and it got that cold.", .sad), wick("Went? Went from where?", .worried), nib("Later. At the top. I promise.", .afraid)]][i]
            return [
                StageBeat(seconds: 3, shot: StageShot(base + out * 7.5 + side * 3.5 + Vec3(0, 1.2, 0), base + out * 8.5 + side * 1.5 + Vec3(0, 2.4, 0), at: base + Vec3(0, 2 * s, 0), flame, fov: 50, aperture: 0.2), cues: [.look(.wick, base)]),
                StageBeat(seconds: 2.6, shot: StageShot(perch, perch + Vec3(0, 1.5, 0), at: flame, lerp(flame, gate, 0.6), fov: 52, aperture: 0.05, solid: false)),
                StageBeat(shot: pair, cues: [.mark(.nib, moth), .look(.nib, flame), .look(.wick, base)], lines: said)]

        case .wake0, .wake1, .wake2, .release0, .release1, .release2:
            let waking = id.rawValue < CutsceneID.release0.rawValue
            guard let g = Guardian(rawValue: (id.rawValue - CutsceneID.wake0.rawValue) % 3), let gate = QuestPlaces.gate(g, in: world.level) else { return [] }
            let front = (hero - gate.position).flat.unit == .zero ? yawForward(gate.yaw) : (hero - gate.position).flat.unit, side = Vec3(-front.z, 0, front.x), stage = gate.position + front * 5
            let tale = g.tale, theirs = waking ? tale.waking : tale.released
            if waking { return [
                StageBeat(seconds: 2.2, shot: StageShot(stage + front * 9 + side * 5 + Vec3(0, 1, 0), stage + front * 8 + side * 3 + Vec3(0, 1.4, 0), at: gate.position + Vec3(0, 2, 0), fov: 46, aperture: 0.2),
                          cues: [.look(.wick, gate.position), .shake(0.35), .sound(.bossRoar, gate.position), .burst(.dust, stage, 2)]),
                StageBeat(shot: pair, cues: [.mark(.nib, moth), .look(.nib, gate.position), .gesture(.nib, .shiver)], lines: theirs)] }
            return [
                StageBeat(seconds: 2, shot: StageShot(stage + front * 7 - side * 4 + Vec3(0, 1.2, 0), stage + front * 8 - side * 2 + Vec3(0, 2.6, 0), at: stage + Vec3(0, 1.2, 0), gate.position + Vec3(0, 2, 0), fov: 46, aperture: 0.25),
                          cues: [.look(.wick, stage), .burst(.lanternIgnite, stage + Vec3(0, 1, 0), 1.4), .sound(.bell, stage)], lines: Array(theirs.prefix(1))),
                StageBeat(shot: pair, cues: [.mark(.nib, moth), .look(.nib, stage)], lines: Array(theirs.dropFirst()))]

        case .confession: return [
            StageBeat(seconds: 2, shot: StageShot(near(3.4, 1.6, -3.2), near(2.6, 1.5, -2.8), at: near(-0.2, 1.1, 0.3), near(-0.2, 1.5, 3), fov: 44, aperture: 0.4), cues: [.mark(.nib, moth), .look(.nib, near(0, 0, 20))],
                      lines: [nib("Daka? Stop a moment. This is the top, and I said I would.", .worried)]),
            StageBeat(shot: overShoulder, cues: [.look(.nib, face), .look(.wick, moth), .gesture(.nib, .shiver)],
                      lines: [nib("I used to live in a bell. Its name was Hush. It put the lamps to bed every morning, and it never once complained about me.", .sad),
                              nib("Then came a winter that would not end, and the bell went cold, and I got scared. There was a little lamp in a window, and I went and got in it. I did not say goodbye.", .sad)]),
            StageBeat(shot: pair,
                      lines: [wick("Mine. That is why it never went out. It was never me at all.", .sad), nib("I kept it lit. You kept it fed. You were the only one who still did. That is why I stayed.", .proud)])]

        case .beforeSnuffer:
            let c = Anchor.hearthCenter, to = (c - hero).flat.unit
            return [
                StageBeat(seconds: 3.2, shot: StageShot(c + to * 13 + Vec3(5, 1.2, 0), c + to * 11 + Vec3(2, 1.6, 0), at: c + Vec3(0, 3.4, 0), c + Vec3(0, 2.6, 0), fov: 46, aperture: 0.2), cues: [.look(.wick, c), .sound(.bell, c), .shake(0.2)]),
                StageBeat(shot: pair, cues: [.mark(.nib, moth), .look(.nib, c)],
                          lines: [nib(world.progress.choice(.nib) == 0 ? "Hush? It is me. I came to say... no. It cannot hear me. It is all ink in there." : "That is Hush. Under all of that. Look how small the voice is.", .afraid),
                                  wick("It does not want the light. It wants to be warm.", .calm)])]

        case .afterSnuffer:
            let c = Anchor.hearthCenter, to = (hero - c).flat.length > 0.5 ? (hero - c).flat.unit : Vec3(0, 0, 1), side = Vec3(-to.z, 0, to.x), h = c + Vec3(0, 0.02, 0)
            let nibLine = world.progress.choice(.nib) == 0 ? nib("It was me. I left you in the cold, and I did not say goodbye. I am sorry. I have been sorry for nine years.", .sad)
                : nib("Hello. It is only me. ...Is there room?", .worried)
            let answer = world.progress.choice(.nib) == 0 ? hush("You are warm. You were always warm. Come in, you are letting the draught out.", .happy) : hush("There was always room. I kept the hook clear.", .happy)
            let turned = yawOf(c - hero)                                     // he kneels facing the middle, wherever he looked when the fight ended
            func lone(_ r: Float, _ u: Float, _ f: Float) -> Vec3 { hero + yawRight(turned) * r + yawForward(turned) * f + Vec3(0, u, 0) }
            return [
                StageBeat(seconds: 2.2, shot: StageShot(h + to * 3.2 + side * 1.6 + Vec3(0, 0.7, 0), h + to * 2.6 + side * 1.2 + Vec3(0, 0.8, 0), at: h + Vec3(0, 0.6, 0), fov: 36, aperture: 0.8),
                          cues: [.black, .mark(.hush, h), .look(.hush, h + to * 5), .look(.wick, c), .burst(.sleepyFirefly, h + Vec3(0, 1, 0), 1), .gesture(.hush, .shiver)],
                          lines: [hush("Oh. It is bright. I am sorry. I only wanted to hold it for a moment.", .sad)]),
                StageBeat(shot: StageShot(h + to * 2.7 - side * 1.5 + Vec3(0, 0.95, 0), h + to * 2.4 - side * 1.3 + Vec3(0, 0.95, 0), at: h + to * 0.25 + side * 0.35 + Vec3(0, 0.8, 0), fov: 36, aperture: 0.85),
                          cues: [.mark(.nib, h + to * 1.5 + side * 1.2 + Vec3(0, 1.3, 0)), .walk(.nib, h + to * 0.75 + side * 0.95 + Vec3(0, 0.85, 0)), .look(.nib, h), .gesture(.hush, .nod)], lines: [nibLine, answer]),
                StageBeat(shot: StageShot(lone(1.3, 0.98, 1.9), lone(1.0, 1.02, 1.7), at: face - Vec3(0, 0.42, 0), fov: 36, aperture: 0.8), cues: [.look(.wick, c)],
                          lines: [wick("I was asleep. On my watch. I never even saw you.", .worried), hush("Nobody does. You left your lamp in the window. I was very careful not to wake you.", .calm)]),
                StageBeat(seconds: 2.4, shot: StageShot(h + to * 6 - side * 5 + Vec3(0, 1.8, 0), h + to * 7 - side * 3 + Vec3(0, 2.6, 0), at: h + Vec3(0, 1, 0), QuestPlaces.Hearth.hush + Vec3(0, 3, -5), fov: 48, aperture: 0.2),
                          cues: [.look(.hush, QuestPlaces.Hearth.hush), .gesture(.hush, .nod)], lines: [hush("There is one lamp left. Would you? I only know how to put them out.", .calm)])]

        case .ending:
            let l = world.level.objects.first { if case .greatLantern(3) = $0.kind { true } else { false } }?.position ?? Anchor.hearthCenter
            let flame = l + Vec3(0, 3.6, 0), top = l + Vec3(0, 0.02, 0)
            func lamp(_ i: Int) -> Vec3 { world.level.objects.first { if case .greatLantern(i) = $0.kind { true } else { false } }?.position ?? .zero }
            let a = lamp(2), b = lamp(1), c = lamp(0)
            let turned = yawOf(top + Vec3(3.2, 0, 3.6) - hero)               // he turns to Hush for the last words, from whichever side he lit the lamp
            func ahead(_ r: Float, _ f: Float) -> Vec3 { hero + yawRight(turned) * r + yawForward(turned) * f + Vec3(0, 1.38, 0) }
            return [
                StageBeat(seconds: 3.4, shot: StageShot(flame + Vec3(5, -1.6, 9), flame + Vec3(3, 2, 13), at: flame, fov: 48, aperture: 0.15, solid: false), cues: [.mark(.hush, top + Vec3(3.2, 0, 3.6)), .look(.hush, flame), .look(.wick, l)]),
                StageBeat(seconds: 3, shot: StageShot(a + Vec3(9, 9, 15), a + Vec3(5, 11, 20), at: a + Vec3(0, 4, 0), fov: 50, aperture: 0.05, solid: false)),
                StageBeat(seconds: 3, shot: StageShot(b + Vec3(9, 7, -13), b + Vec3(13, 9, -16), at: b + Vec3(0, 4, 0), fov: 50, aperture: 0.05, solid: false)),
                StageBeat(seconds: 3, shot: StageShot(c + Vec3(16, 9, 14), c + Vec3(20, 13, 16), at: c + Vec3(0, 4, 0), fov: 50, aperture: 0.05, solid: false)),
                StageBeat(seconds: 2, shot: StageShot(top + Vec3(4.4, 1.1, 7.6), top + Vec3(3.8, 1.2, 6.8), at: top + Vec3(3.2, 0.8, 3.6), fov: 36, aperture: 0.8),
                          cues: [.look(.hush, top + Vec3(4, 0, 9)), .gesture(.hush, .nod), .mark(.nib, top + Vec3(2.5, 1.3, 4)), .look(.nib, top + Vec3(3.2, 1, 3.6))],
                          lines: [hush("Look at them all. I used to know every one by its smoke.", .happy), nib("We could do mornings. Hush and me. If you did the evenings.", .proud)]),
                StageBeat(shot: StageShot(ahead(1.2, 2.0), ahead(0.95, 1.75), at: face, fov: 34, aperture: 0.85),
                          cues: [.look(.wick, top + Vec3(3.2, 0, 3.6)), .mark(.nib, top + Vec3(4.2, 1.4, 4.6)), .look(.nib, top + Vec3(3.2, 1, 3.6))],
                          lines: [wick("Not only Thursdays, then.", .happy), hush("Good night, Daka.", .calm), wick("Good morning, Hush.", .happy)])]
        }
    }
}
