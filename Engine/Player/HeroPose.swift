import Foundation
import simd

/// Gestures for scenes, finds and quiet moments.
enum HeroGesture: Equatable { case talk, wave, kneel, offerLantern, lookUp, sad, laugh, holdAloft, nod, shiver }

/// What the hero shows besides how he moves. `Player` hands it over each step; the defaults suit a bare rig.
struct HeroCues {
    var outfit = Outfit(), action = PlayerAction()
    var tool: ToolKind?, toolCharge: Float = 1
    var gesture: HeroGesture?, mood: SpeakerMood?, speaking = false
    var gaze: Vec3?                                            // something worth looking at, in the world

    init() {}
    init(_ w: World) {
        outfit = w.outfit; action = w.player.action; tool = w.progress.activeTool; toolCharge = w.tools.charge; gaze = action.target
        if w.objects.isAdmiring { gesture = .holdAloft; mood = .happy }
        guard let scene = w.cutscene else {
            if gaze == nil, w.companion.isPresent, simd_distance(w.companion.position, w.player.chest) < 5, fmodf(w.time, 9) < 2.2 { gaze = w.companion.position }
            return
        }
        speaking = scene.line?.speaker == "Daka"
        if let l = scene.line {
            mood = speaking ? l.mood : [.sad: .worried, .afraid: .worried, .worried: .worried, .happy: .happy, .cheeky: .happy, .proud: .happy][l.mood] ?? .calm
            if speaking { gesture = switch l.mood { case .sad: .sad; case .happy: .laugh; case .cheeky: .wave; case .afraid: .shiver; case .proud: .offerLantern; default: .talk } }
        }
        let s = w.cutscenes
        switch scene.id {
        case .lantern0, .lantern1, .lantern2, .release0, .release1, .release2, .ending: if !speaking { gesture = .lookUp }
        case .wake0, .wake1, .wake2, .beforeSnuffer: if !speaking { mood = .worried }
        case .afterSnuffer: if gesture == nil || gesture == .talk { gesture = .kneel }; gaze = s.hush.position + Vec3(0, 0.8, 0)
        default: break
        }
        if gaze == nil, scene.id != .arrival, s.nib.shown, gesture != .lookUp { gaze = s.nib.position }
    }
}

/// Where a sole is in hero space (the floor at y = 0), how far its toes point up and out. `bow` turns the knee about the line from hip to ankle.
struct HeroFoot {
    var at: Vec3, toe: Float = 0, out: Float = 0.12, bow: Float = 0
    static func mix(_ a: Self, _ b: Self, _ t: Float) -> Self { Self(at: lerp(a.at, b.at, t), toe: lerp(a.toe, b.toe, t), out: lerp(a.out, b.out, t), bow: lerp(a.bow, b.bow, t)) }
}

/// One readable pose. Hands are given where they would be if the chest had not moved from the bind pose, so they travel with it.
/// Angles are (pitch, yaw, roll): positive pitch leans back or looks up, positive yaw turns left.
struct HeroPose {
    var hips = Vec3.zero, turn = Vec3.zero, body = Vec3.zero, head = Vec3.zero
    var handR = Vec3(0.300, 0.985, -0.240), staff = Vec3(0.05, 1, -0.03), hook = Vec3(0.40, 0, -1), grip: Float = 0.195
    var handL = Vec3(-0.262, 0.728, -0.050), thumbL = Vec3(0.30, 0, -1), onStaff: Float = 0, gripL: Float = -0.30
    var elbowR = Vec3(0.55, -0.50, 0.75), elbowL = Vec3(-0.45, -0.40, 0.85), curlL: Float = 0.30, pointL: Float = 0
    var footR = HeroFoot(at: Vec3(0.098, 0, 0.019)), footL = HeroFoot(at: Vec3(-0.098, 0, -0.028)), kneel: Float = 0
    var face = FaceExpression.none
    /// Finer things that recorded moves bring along: how the lowest and the topmost joint of the spine differ from their usual share of `body`, and the neck from its share of `head`;
    /// the collar bones (up, forward) beyond what the arms ask of them; how far the left hand is bent towards its palm, and each finger beyond `curlL`.
    var low = Vec3.zero, high = Vec3.zero, nod = Vec3.zero, shrugR = Vec2.zero, shrugL = Vec2.zero, bendL: Float = 0, fingersL = Vec4.zero
    /// Hands that hold on to something outside him: how much (right, left) and where, in hero space. `stow` lays the staff down at `stowAt` along `stowUp`.
    var reins = Vec2.zero, reinR = Vec3(0.2, 1, -0.3), reinL = Vec3(-0.2, 1, -0.3), thumbR = Vec3(-1, 0, 0), stow: Float = 0, stowAt = Vec3(0.1, 0.6, -0.3), stowUp = Vec3(0, 0.4, -0.9)

    /// From one direction to another round the sphere, never through its middle.
    static func swing(_ a: Vec3, _ b: Vec3, _ t: Float) -> Vec3 {
        let u = a.unit, v = b.unit, c = clamp(simd_dot(u, v), -1, 1); if c > 0.9995 { return lerp(u, v, t).unit }
        var axis = simd_cross(u, v); if axis.length < 1e-3 { axis = simd_cross(u, abs(u.y) < 0.9 ? .up : Vec3(1, 0, 0)) }
        return simd_quatf(angle: acosf(c) * t, axis: axis.unit).act(u)
    }
    /// Small turns of the whole body blend angle by angle, big ones, as when he falls over, the short way round.
    static func tip(_ a: Vec3, _ b: Vec3, _ t: Float) -> Vec3 {
        max(simd_reduce_max(simd_abs(a)), simd_reduce_max(simd_abs(b))) < 0.9 ? lerp(a, b, t) : HeroSkeleton.angles(simd_slerp(HeroSkeleton.turning(a), HeroSkeleton.turning(b), t))
    }
    static func mix(_ a: Self, _ b: Self, _ t: Float, legs: Float? = nil) -> Self {
        let l = legs ?? t; var p = a
        p.hips = lerp(a.hips, b.hips, l); p.turn = tip(a.turn, b.turn, t); p.body = lerp(a.body, b.body, t); p.head = lerp(a.head, b.head, t)
        p.handR = lerp(a.handR, b.handR, t); p.staff = swing(a.staff, b.staff, t); p.hook = lerp(a.hook, b.hook, t); p.grip = lerp(a.grip, b.grip, t)
        p.handL = lerp(a.handL, b.handL, t); p.thumbL = lerp(a.thumbL, b.thumbL, t); p.onStaff = lerp(a.onStaff, b.onStaff, t); p.gripL = lerp(a.gripL, b.gripL, t)
        p.elbowR = lerp(a.elbowR, b.elbowR, t); p.elbowL = lerp(a.elbowL, b.elbowL, t); p.curlL = lerp(a.curlL, b.curlL, t); p.pointL = lerp(a.pointL, b.pointL, t)
        p.footR = .mix(a.footR, b.footR, l); p.footL = .mix(a.footL, b.footL, l); p.kneel = lerp(a.kneel, b.kneel, l); p.face = .mix(a.face, b.face, t)
        p.low = lerp(a.low, b.low, t); p.high = lerp(a.high, b.high, t); p.nod = lerp(a.nod, b.nod, t); p.shrugR = lerp(a.shrugR, b.shrugR, t); p.shrugL = lerp(a.shrugL, b.shrugL, t); p.bendL = lerp(a.bendL, b.bendL, t); p.fingersL = a.fingersL + (b.fingersL - a.fingersL) * t
        if a.reins != .zero || b.reins != .zero || a.stow + b.stow > 0 {
            p.reins += (b.reins - a.reins) * t; p.stow = lerp(a.stow, b.stow, t); p.thumbR = lerp(a.thumbR, b.thumbR, l)
            let fresh = a.reins == .zero && a.stow == 0, u = fresh ? 1 : b.stow + b.reins.x + b.reins.y == 0 ? 0 : l            // where to hold on is not blended from nowhere
            p.reinR = lerp(a.reinR, b.reinR, u); p.reinL = lerp(a.reinL, b.reinL, u); p.stowAt = lerp(a.stowAt, b.stowAt, u); p.stowUp = lerp(a.stowUp, b.stowUp, u)
        }
        return p
    }
    /// How the chest is turned, in hero space.
    var trunk: simd_quatf { let s = HeroSkeleton.share; return HeroSkeleton.turning(turn) * HeroSkeleton.turning(body * s.low + low) * HeroSkeleton.turning(body * (1 - s.low - s.high) - low - high) * HeroSkeleton.turning(body * s.high + high) }
    static func average(_ all: [Self]) -> Self { var p = all.first ?? Self(); for (i, q) in all.enumerated().dropFirst() { p = .mix(p, q, 1 / Float(i + 1)) }; return p }
    /// Runs through poses at given moments, easing in and out of each.
    static func through(_ keys: [(at: Float, pose: Self)], _ t: Float) -> Self {
        guard let i = keys.firstIndex(where: { $0.at > t }) else { return keys[keys.count - 1].pose }
        guard i > 0 else { return keys[0].pose }
        return mix(keys[i - 1].pose, keys[i].pose, smoothstep01((t - keys[i - 1].at) / (keys[i].at - keys[i - 1].at)))
    }
    /// Takes over what a recorded move does with the trunk, the left arm and the legs. The right hand has the staff to carry.
    mutating func wear(_ q: Self, trunk: Float, arm: Float, legs: Float = 0) {
        hips = lerp(hips, q.hips, trunk); turn = Self.tip(turn, q.turn, trunk); body = lerp(body, q.body, trunk); head = lerp(head, q.head, trunk); low = lerp(low, q.low, trunk); high = lerp(high, q.high, trunk); nod = lerp(nod, q.nod, trunk); shrugR = lerp(shrugR, q.shrugR * 0.5, trunk)
        handL = lerp(handL, q.handL, arm); thumbL = lerp(thumbL, q.thumbL, arm); elbowL = lerp(elbowL, q.elbowL, arm); curlL = lerp(curlL, q.curlL, arm); shrugL = lerp(shrugL, q.shrugL, arm); bendL = lerp(bendL, q.bendL, arm); fingersL += (q.fingersL - fingersL) * arm; onStaff = lerp(onStaff, 0, arm)
        footR = .mix(footR, q.footR, legs); footL = .mix(footL, q.footL, legs)
    }
    /// Only what the trunk does around its average, for moves that keep his own way of standing.
    func around(_ m: Self) -> Self {
        var p = self; p.hips -= m.hips; p.turn -= m.turn; p.body -= m.body; p.head -= m.head; p.low -= m.low; p.high -= m.high; p.nod -= m.nod; p.shrugR -= m.shrugR; return p
    }
    mutating func stand(right: Vec3, left: Vec3, toes: Vec2 = .zero) { footR = HeroFoot(at: right, toe: toes.x); footL = HeroFoot(at: left, toe: toes.y) }
    /// Legs hanging or kicking from the hips: `pitch` forward, `reach` as a share of the leg.
    mutating func hang(_ right: Float, _ left: Float, spread: Float = 0, reach: Float = 1) {
        func foot(_ s: Float, _ pitch: Float) -> HeroFoot { let l: Float = 0.815 * reach; return HeroFoot(at: Vec3(s * (0.082 + sin(spread) * l), 0.815 - cos(pitch) * l, -sin(pitch) * l) + hips, toe: pitch * 0.6 - 0.35) }
        footR = foot(1, right); footL = foot(-1, left)
    }
}

/// The blows. `q` runs from -1 (wound up) over 0 (contact) to 1 (followed through).
enum HeroMoves {
    /// Two hands on the staff, sweeping round him at an angle: `side` 1 goes from his right to his left.
    static func sweep(_ side: Float, _ q: Float, rise: (Float, Float), wide: Float = 2.0, low: Float = 0) -> HeroPose {
        var p = HeroPose(); let a = q * wide * side, e = lerp(rise.0, rise.1, q * 0.5 + 0.5), f = yawForward(a)
        p.staff = f * cos(e) + .up * sin(e); p.hook = Vec3(0, -1, 0); p.grip = -0.168; p.onStaff = 1; p.gripL = -0.504
        p.handR = Vec3(0.02, 1.060 + e * 0.13 - low * 0.7, 0) + yawForward(a * 0.42) * lerp(0.36, 0.46, 1 - abs(q)); p.elbowR = Vec3(0.7, -0.35, 0.3); p.elbowL = Vec3(-0.7, -0.45, 0.3)
        p.turn = Vec3(-0.08, a * 0.24, 0); p.body = Vec3(-0.17 - low * 0.8, a * 0.34, -a * 0.09); p.head = Vec3(0.12 + low, -a * 0.42, a * 0.04)
        p.hips = Vec3(0, -0.120 - low * 1.6, -0.120 * q); let front: Float = side > 0 ? -1 : 1
        p.stand(right: Vec3(0.140, 0, front > 0 ? -0.34 : 0.30), left: Vec3(-0.140, 0, front > 0 ? 0.30 : -0.34), toes: front > 0 ? Vec2(0, -0.5) : Vec2(-0.5, 0))
        p.face = .mix(.angry * 0.7, .effort, 1 - abs(q))
        return p
    }
    /// An arc in the upright plane: `a` 0 points ahead, a quarter turn points up.
    static func upright(_ a: Float, hand: Vec3) -> HeroPose {
        var p = HeroPose(); p.staff = Vec3(0.06, sin(a), -cos(a)); p.hook = Vec3(0, cos(a), sin(a)) * -1; p.handR = hand; p.grip = -0.168; p.onStaff = 1; p.gripL = -0.476
        p.elbowR = Vec3(0.8, -0.2, 0.2); p.elbowL = Vec3(-0.8, -0.2, 0.2); p.face = .effort * 0.8; return p
    }

    /// The pose of a blow at `t` (0...1 of its length), connecting at `hit`.
    static func pose(_ move: PlayerAction.Move, _ t: Float, hit: Float, struck: Bool, grounded: Bool) -> HeroPose {
        let wind = hit * 0.42, q: Float = t < wind ? -1 : t < hit ? lerp(-1, 0, powf((t - wind) / max(hit - wind, 1e-3), 1.5)) : 1 - powf(1 - clamp((t - hit) / 0.26, 0, 1), 3)
        var p: HeroPose
        switch move {
        case .chain(1): p = sweep(-1, q, rise: (-0.45, 0.55))
        case .chain(2): p = sweep(1, q, rise: (0.95, -0.75), wide: 1.6, low: 0.03 + 0.05 * max(q, 0)); p.hips.y += 0.080 * (1 - abs(q))
        case .chain(3), .riposte:                                                               // the whole body turns: arms stay long, one knee deep
            p = sweep(1, -0.30 + 0.55 * smoothstep01(t * 1.5), rise: move == .riposte ? (-0.5, 0.75) : (-0.10, 0.14), low: 0.05 * sin(clamp(t * 1.6, 0, 1) * .pi)); p.handR += Vec3(0.035, 0, -0.053)
            if grounded { p.stand(right: Vec3(0.204, 0.045, 0.093), left: Vec3(-0.108, 0, -0.046), toes: Vec2(-0.7, 0)) }
        case .launcher:
            let a = q < 0 ? lerp(-2.5, -0.5, q + 1) : lerp(-0.5, 1.85, q), u = smoothstep01((q + 0.5) / 1.3)
            p = upright(a, hand: lerp(Vec3(0.16, 0.84, -0.20), Vec3(0.05, 1.52, -0.30), u)); p.hips = Vec3(0, lerp(-0.208, 0.072, u), 0); p.body = Vec3(lerp(-0.45, 0.24, u), lerp(-0.4, 0.1, u), 0); p.head = Vec3(lerp(0.3, 0.25, u), lerp(0.3, 0, u), 0)
            p.stand(right: Vec3(0.120, 0, 0.232), left: Vec3(-0.120, 0, -0.264), toes: Vec2(lerp(-0.2, -0.75, u), 0))
        case .bigSpin:
            p = sweep(1, -0.42, rise: (0.05, 0.05)); p.handR = Vec3(0.317, 1.156, -0.289); p.onStaff = 0; p.handL = Vec3(-0.519, 1.332, 0.036); p.thumbL = Vec3(0, 1, -0.3); p.curlL = 0.1; p.elbowL = Vec3(-0.4, -0.8, 0.3)
            p.body = Vec3(-0.05, -0.15, -0.16); p.head = Vec3(0.06, 0.25, 0.12); p.hips.y = -0.056; p.face = .grin
            if grounded { p.footL = HeroFoot(at: Vec3(-0.024, 0, 0), toe: -0.45); p.footR = HeroFoot(at: Vec3(0.240, 0.300, -0.155), toe: -0.5) }
        case .aerial(1):                                                                        // over the top and down
            p = upright(lerp(2.6, -0.7, smoothstep01(t * 1.7)), hand: lerp(Vec3(0.05, 1.56, -0.12), Vec3(0.05, 0.98, -0.45), smoothstep01(t * 1.7))); p.body.x = lerp(0.2, -0.6, smoothstep01(t * 1.7)); p.hang(1.1, 0.7, spread: 0.1, reach: 0.62)
        case .aerial:
            p = sweep(1, -0.2 + 0.4 * t, rise: (0.15, -0.1)); p.hips = .zero; p.body = Vec3(-0.12, 0, 0.08); p.hang(0.95, 0.35, spread: 0.15, reach: 0.68)
        case .slam where !struck:
            p = upright(-1.25, hand: Vec3(0.05, 1.28, -0.38)); p.gripL = 0.224; p.grip = 0.070; p.body = Vec3(-0.35, 0, 0); p.head = Vec3(0.1, 0, 0); p.hang(-0.9, -1.25, spread: 0.12, reach: 0.72); p.face = .angry * 0.8 + .effort * 0.4
        case .slam:
            p = upright(-0.62, hand: Vec3(0.04, 0.98, -0.46)); p.gripL = -0.280; p.grip = -0.084; p.hips = Vec3(0, -0.272, 0.032); p.body = Vec3(-0.42, 0, 0); p.head = Vec3(0.45, 0, 0); p.stand(right: Vec3(0.168, 0, 0.155), left: Vec3(-0.168, 0, -0.186), toes: Vec2(-0.6, 0)); p.face = .effort
        case .throughStrike:
            p = sweep(1, 1, rise: (0, 0.25), low: 0.07); p.body.x = -0.5; p.head.x = 0.45; p.stand(right: Vec3(0.132, 0, 0.465), left: Vec3(-0.120, 0, -0.372), toes: Vec2(-0.8, 0))
        case .counter:                                                                          // turn the blow aside, then straight through the middle
            let a = max(q, 0); p = upright(lerp(0.75, 0.04, smoothstep01(q + 1)), hand: lerp(Vec3(0.20, 1.10, -0.12), Vec3(0.045, 1.14, -0.48), smoothstep01(q + 1)))
            p.gripL = -0.364; p.body = Vec3(-0.22 - 0.06 * a, lerp(-0.6, 0.35, smoothstep01(q + 1)), 0); p.head = Vec3(0.15, -p.body.y * 0.8, 0); p.hips = Vec3(0, -0.120, -0.096 * a); p.stand(right: Vec3(0.120, 0, 0.341), left: Vec3(-0.120, 0, -0.357), toes: Vec2(-0.65, 0))
        case .flare:
            var down = HeroPose(); down.staff = Vec3(0, 1, 0); down.hook = Vec3(0, 0, -1); down.handR = Vec3(0.114, 0.980, -0.351); down.grip = 0.028; down.hips.y = -0.192; down.body.x = -0.30; down.head.x = -0.15; down.onStaff = 1; down.gripL = 0.238; down.face = .shut * 0.9 + .effort * 0.4
            down.stand(right: Vec3(0.156, 0, 0.078), left: Vec3(-0.156, 0, -0.078))
            var up = HeroPose(); up.staff = Vec3(0, 1, -0.05); up.hook = Vec3(0, 0, -1); up.handR = Vec3(0.045, 1.640, -0.200); up.grip = -0.280; up.onStaff = 1; up.gripL = -0.532; up.hips.y = 0.080; up.body.x = 0.24; up.head.x = 0.42; up.stand(right: Vec3(0.120, 0, 0.062), left: Vec3(-0.120, 0, -0.062), toes: Vec2(-0.55, -0.55)); up.face = .surprised * 0.5 + .happy * 0.3
            var burst = HeroPose(); burst.staff = Vec3(0.02, 1, -0.02); burst.hook = Vec3(0, 0, -1); burst.handR = Vec3(0.220, 1.236, -0.439); burst.grip = -0.028; burst.handL = Vec3(-0.537, 1.438, -0.034); burst.thumbL = Vec3(0, 1, -0.2); burst.curlL = 0; burst.hips.y = -0.160; burst.body.x = 0.12; burst.head.x = 0.12; burst.stand(right: Vec3(0.204, 0, 0.139), left: Vec3(-0.204, 0, -0.155)); burst.face = .surprised * 0.4 + .effort * 0.6
            return .through([(0, down), (hit * 0.45, down), (hit * 0.92, up), (hit * 1.12, burst), (1, burst)], t)
        default: p = sweep(1, q, rise: (0.6, -0.40))
        }
        if !grounded, move != .slam, p.footR.at.y < 0.1 { p.hips = .zero; p.hang(0.7, -0.2, spread: 0.10, reach: 0.8) }
        return p
    }
    /// Whole turns of the body during a blow, and forward somersaults.
    static func turns(_ move: PlayerAction.Move) -> (round: Float, over: Float) {
        switch move { case .chain(3), .riposte: (1, 0); case .bigSpin: (3, 0); case .aerial(1): (0, 1); case .aerial: (2, 0); default: (0, 0) }
    }

    // MARK: Gestures

    static func apply(_ g: HeroGesture, to p: inout HeroPose, _ w: Float, time t: Float, age: Float) {
        var q = p; let slow = sin(t * 1.9)
        switch g {
        case .talk:
            q.handL = Vec3(-0.250 - 0.03 * slow, 1.060 + 0.045 * sin(t * 3.1), -0.330); q.thumbL = Vec3(-0.7, 0.75, 0.2); q.curlL = 0.14 + 0.1 * slow; q.elbowL = Vec3(-0.5, -0.8, 0.3); q.head += Vec3(0.05 * sin(t * 2.7), 0, 0.06 * slow); q.body.y += 0.06 * slow
        case .wave:
            q.handL = Vec3(-0.360 + 0.080 * sin(t * 9), 1.560, -0.150); q.thumbL = Vec3(0.7, 0.2, -0.2); q.curlL = 0.02; q.elbowL = Vec3(-0.9, -0.4, 0); q.head.z += 0.12; q.body.z -= 0.06; q.face = .grin
        case .kneel:
            q.hips = Vec3(0, -0.375, 0.030); q.kneel = 1; q.footR = HeroFoot(at: Vec3(0.105, 0, 0.330), toe: -1.20, out: 0); q.footL = HeroFoot(at: Vec3(-0.120, 0, -0.270)); q.body.x = -0.10; q.head.x = -0.05
            q.handR = Vec3(0.300, 1.255, -0.300); q.grip = 0.100; q.staff = Vec3(0.02, 1, 0.05); q.handL = Vec3(-0.130, 0.900, -0.330); q.thumbL = Vec3(1, 0.2, -0.3); q.curlL = 0.25
        case .offerLantern:
            q.handR = Vec3(0.150, 1.300, -0.440); q.staff = Vec3(-0.05, 0.86, -0.42); q.grip = 0.070; q.hook = Vec3(0, 0, -1); q.handL = Vec3(-0.062, 1.016, -0.439); q.onStaff = 1; q.gripL = -0.260; q.body.x = -0.10; q.head.x = 0.12; q.face = .proud
        case .lookUp: q.head = Vec3(0.55, 0.08 * slow, 0); q.body.x = 0.10; q.handL = Vec3(-0.141, 1.077, -0.289); q.thumbL = Vec3(0.6, 0.8, 0); q.curlL = 0.35; q.face = .surprised * 0.45 + .happy * 0.35
        case .sad: q.head = Vec3(-0.42, 0.05 * slow, 0.05); q.body.x = -0.20; q.hips.y -= 0.024; q.handL = Vec3(-0.235, 0.735, -0.110); q.face = .sad
        case .laugh:
            let ha = abs(sin(t * 8.5)); q.body.x = 0.10 + 0.05 * ha; q.hips.y -= 0.022 * ha; q.head = Vec3(0.24 + 0.06 * ha, 0, 0.07 * slow); q.handL = Vec3(-0.114, 0.954, -0.289); q.thumbL = Vec3(0.8, 0.5, 0); q.curlL = 0.3; q.face = .laughing
        case .holdAloft:
            let up = smoothstep01(age * 2.6); q.hips.y = lerp(-0.144, 0.032, up); q.handL = lerp(Vec3(-0.114, 0.945, -0.386), Vec3(-0.215, 1.745, -0.130), up); q.thumbL = Vec3(0.1, 0.2, 1); q.curlL = 0.12; q.elbowL = Vec3(-1, -0.1, -0.3); q.head.x = lerp(-0.2, 0.44, up); q.body.x = lerp(-0.2, 0.10, up); q.handR.x += 0.050; q.face = .happy + .surprised * 0.25
        case .nod: q.head.x += -0.22 * max(sin(t * 5), 0)
        case .shiver: q.body += Vec3(-0.12, 0.02 * sin(t * 41), 0); q.handL = Vec3(-0.044, 1.016, -0.298); q.thumbL = Vec3(0.5, 0.8, 0); q.curlL = 0.7; q.head += Vec3(-0.05, 0.03 * sin(t * 37), 0); q.face = .afraid
        }
        p = .mix(p, q, w)
    }

    /// Small life while nobody touches the controls. `t` runs on, `w` is how settled he is.
    static func idle(_ p: inout HeroPose, _ t: Float, _ clock: Float, _ w: Float) {
        let round = fmodf(t, 34), shift = sin(clock * 0.72)
        func window(_ a: Float, _ b: Float) -> Float { smoothstep01((round - a) / 0.5) * smoothstep01((b - round) / 0.5) * w }
        p.hips.x += shift * 0.032 * w; p.turn.z += shift * 0.045 * w; p.body.z -= shift * 0.060 * w; p.body.y += Noise.value(Vec3(clock * 0.35, 3.7, 0)) * 0.16 * w
        p.head += Vec3(Noise.value(Vec3(clock * 0.4, 9.1, 0)) * 0.12, Noise.value(Vec3(clock * 0.38, 1.7, 0)) * 0.75, shift * 0.05) * w
        let tend = window(3, 6.2), hat = window(9.5, 12.2), tune = window(15.5, 20), stretch = window(23, 26), warm = window(28.8, 32.6)
        if tend > 0 {                                                                           // looks after the flame
            var q = p; q.handR = Vec3(0.240, 1.030, -0.330); q.staff = Vec3(-0.16, 0.80, -0.50); q.grip = 0.300; q.hook = Vec3(-0.2, 0, -1); q.handL = Vec3(-0.060, 1.400, -0.430); q.thumbL = Vec3(0.3, 0.6, -0.4); q.curlL = 0.55 + 0.25 * sin(clock * 6); q.head = Vec3(0.12, -0.05, 0.08); q.face = .proud * 0.7; p = .mix(p, q, tend)
        }
        if hat > 0 { var q = p; q.handL = Vec3(-0.100, 1.600 + 0.010 * sin(clock * 9), -0.030); q.thumbL = Vec3(0.1, 0.3, 1); q.curlL = 0.45; q.elbowL = Vec3(-1, -0.1, 0.1); q.head += Vec3(-0.10, 0.05, 0.13 + 0.04 * sin(clock * 9)); q.face = .grin * 0.7; p = .mix(p, q, hat) }
        if tune > 0 { let b = sin(clock * 6.6); p.footL.toe += max(b, 0) * 0.42 * tune; p.head.z += sin(clock * 3.3) * 0.15 * tune; p.body.z += sin(clock * 3.3) * 0.05 * tune; p.hips.x += sin(clock * 3.3) * 0.019 * tune; p.face += (.shut * 0.5 + .happy * 0.4 + FaceExpression([.purse: 0.5])) * tune }
        if stretch > 0 { var q = p; q.handL = Vec3(-0.230, 1.700, 0.020); q.thumbL = Vec3(0.3, 0, -1); q.curlL = 0.1; q.elbowL = Vec3(-1, 0, 0.2); q.body.x += 0.22; q.body.z += 0.12; q.head.x += 0.28; q.hips.y += 0.040; q.footR.toe -= 0.4; q.footL.toe -= 0.4; q.face = .shut * 0.9 + FaceExpression([.open: 0.75, .lift: 0.5]); p = .mix(p, q, stretch) }
        if warm > 0 { var q = p; q.handL = Vec3(-0.190, 0.900, 0.060); q.elbowL = Vec3(-1, 0.1, 0.5); q.thumbL = Vec3(-0.4, 0.6, 0.3); q.curlL = 0.55; q.head += Vec3(0.12, 0.65, -0.05); q.body.y += 0.22; q.face = .happy * 0.3; p = .mix(p, q, warm) }
    }
}
