import CoreGraphics
import Testing

struct ControlLayoutTests {
    nonisolated static let sizes: [(CGFloat, CGFloat)] = [(320, 568), (568, 320), (375, 667), (667, 375), (393, 852), (852, 393), (440, 956), (956, 440), (540, 720), (720, 540), (900, 800), (800, 900),
                                              (744, 1133), (1133, 744), (1024, 1366), (1366, 1024), (507, 1024), (600, 600), (466, 678), (678, 466), (669, 951), (951, 669)]

    @Test(arguments: sizes) func nothingOverlapsOrLeavesTheScreen(_ w: CGFloat, _ h: CGFloat) throws {
        for scale in [0.75, 1, 1.3] { for mirrored in [false, true] { for notch in [false, true] {
            let insets: ControlLayout.Insets = !notch ? .init() : w > h ? .init(top: 0, leading: 59, bottom: 21, trailing: 59) : .init(top: 59, leading: 0, bottom: 34, trailing: 0)
            if notch, min(w, h) < 375 { continue }
            let l = ControlLayout(size: CGSize(width: w, height: h), insets: insets, userScale: scale, mirrored: mirrored)
            let round = l.discs.map { ("\($0.key)", $0.value) } + [("dpad", l.dpad), ("pause", l.pauseButton)]
            for (i, a) in round.enumerated() {
                let r = CGRect(x: a.1.center.x - a.1.radius, y: a.1.center.y - a.1.radius, width: a.1.radius * 2, height: a.1.radius * 2)
                #expect(l.safe.insetBy(dx: -0.5, dy: -0.5).contains(r), "\(a.0) off screen at \(w)x\(h) x\(scale) mirrored \(mirrored)")
                #expect(!l.interactPill.intersects(r), "\(a.0) under the pill at \(w)x\(h) x\(scale)")
                for b in round[(i + 1)...] {
                    let gap = hypot(a.1.center.x - b.1.center.x, a.1.center.y - b.1.center.y) - a.1.radius - b.1.radius
                    #expect(gap > 2, "\(a.0) touches \(b.0) at \(w)x\(h) x\(scale): \(gap)")
                }
            }
            #expect(l.safe.insetBy(dx: -0.5, dy: -0.5).contains(l.interactPill))
            let health = CGRect(x: l.hudX, y: l.safe.minY, width: l.hudWidth, height: 97 * l.ui)      // two rows of petals and the counter
            for r in [l.interactPill, l.bossBar] { #expect(!health.intersects(r), "health block covered at \(w)x\(h) x\(scale) mirrored \(mirrored)") }
            #expect(!l.bossBar.intersects(l.interactPill), "boss bar under the pill at \(w)x\(h) x\(scale)")
            if !l.isTall {
                for r in [l.interactPill, l.bossBar, health] { #expect(!l.hint.intersects(r), "boss hint over something at \(w)x\(h) x\(scale) mirrored \(mirrored)") }
                for (n, d) in round + [("day", l.dayButton())] { #expect(hypot(max(l.hint.minX - d.center.x, 0, d.center.x - l.hint.maxX), max(l.hint.minY - d.center.y, 0, d.center.y - l.hint.maxY)) > d.radius, "boss hint under \(n) at \(w)x\(h) x\(scale) mirrored \(mirrored)") }
                #expect(l.hint.width >= 160 && l.safe.insetBy(dx: -0.5, dy: -0.5).contains(l.hint), "no room for the boss hint at \(w)x\(h) x\(scale): \(l.hint)")
            }
            #expect(hypot(max(health.minX - l.dpad.center.x, 0, l.dpad.center.x - health.maxX), l.dpad.center.y - health.maxY) > l.dpad.radius, "health over the pad at \(w)x\(h) x\(scale)")
            #expect(try #require(l.discs[.jump]).radius >= (scale < 1 ? 22 : 28))
        } } }
    }
}

struct TouchControlsTests {
    private func make() -> TouchControls { let t = TouchControls(); t.layout = ControlLayout(size: CGSize(width: 852, height: 393)); return t }
    private func on(_ t: TouchControls, _ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: t.layout.dpad.center.x + x * t.layout.dpad.radius, y: t.layout.dpad.center.y - y * t.layout.dpad.radius) }

    @Test(arguments: 0..<8) func everyDirectionIsReachable(d: Int) {
        let t = make(), a = CGFloat(d) * .pi / 4
        t.began(1, at: on(t, cos(a) * 0.9, sin(a) * 0.9))
        #expect(t.direction == d)
        #expect(abs(t.move.x - Float(cos(a))) < 1e-3 && abs(t.move.y - Float(sin(a))) < 1e-3)
    }

    @Test func slidesBetweenDirectionsWithoutLiftingAndTicksOncePerChange() {
        let t = make(); var ticks = 0; t.onTick = { ticks += 1 }
        t.began(1, at: on(t, 0.8, 0))
        for i in 0...90 { let a = CGFloat(i) / 90 * .pi / 2; t.moved(1, to: on(t, cos(a) * 0.8, sin(a) * 0.8)) }
        #expect(t.direction == 2); #expect(ticks == 3)
        t.ended(1); #expect(t.direction == nil && t.move == .zero)
    }

    @Test func centreWalksAndEdgeRuns() {
        let t = make()
        t.began(1, at: on(t, 0.3, 0)); let walk = t.move.x
        t.moved(1, to: on(t, 0.95, 0)); let run = t.move.x
        #expect(walk > 0.3 && walk < 0.6); #expect(run == 1)
        t.moved(1, to: on(t, 0.02, 0)); #expect(t.move == .zero)
        t.moved(1, to: on(t, -4, 0)); #expect(t.direction == 4 && t.move.x == -1)      // keeps steering beyond the pad
    }

    @Test func moveJumpAndLookAtOnce() throws {
        let t = make(), jump = try #require(t.layout.discs[.jump])
        t.began(1, at: on(t, 0, 0.9)); t.began(2, at: jump.center); t.began(3, at: CGPoint(x: 426, y: 120)); t.moved(3, to: CGPoint(x: 446, y: 110))
        #expect(t.direction == 2 && t.pressed == [.jump]); #expect(t.takeEdges() == [.jump]); #expect(t.takeEdges().isEmpty)
        #expect(t.takeDrag() == CGPoint(x: 20, y: -10)); #expect(t.takeDrag() == .zero)
        t.ended(2); #expect(t.pressed.isEmpty && t.direction == 2)
    }

    @Test func quickTapBetweenFramesStillCounts() throws {
        let t = make(), dash = try #require(t.layout.discs[.dash])
        t.began(1, at: dash.center); t.ended(1)
        #expect(t.takeEdges() == [.dash])
    }

    @Test func thumbRollsFromAttackToTool() throws {
        let t = make(), a = try #require(t.layout.discs[.attack]), b = try #require(t.layout.discs[.tool])
        t.began(1, at: a.center); t.moved(1, to: b.center)
        #expect(t.pressed == [.tool]); #expect(t.takeEdges() == [.attack, .tool])
    }

    /// A button that is not drawn must leave the finger to the camera.
    @Test(arguments: [PadButton.swap, .ride]) func hiddenButtonsAreCameraRoom(b: PadButton) throws {
        let t = make(), d = try #require(t.layout.discs[b])
        t.began(1, at: d.center); t.moved(1, to: CGPoint(x: d.center.x - 30, y: d.center.y - 5))
        #expect(t.pressed.isEmpty && t.takeEdges().isEmpty); #expect(t.takeDrag() == CGPoint(x: -30, y: -5)); t.ended(1)
        t.swapVisible = true; t.rideVisible = true; t.began(2, at: d.center)
        #expect(t.takeEdges() == [b])
    }

    /// The right thumb rests on Jump; Ride has to be within its reach on a phone and on both screens of one that folds.
    @Test(arguments: [(852, 393), (393, 852), (466, 678), (678, 466), (669, 951), (951, 669)] as [(CGFloat, CGFloat)]) func rideIsNextToTheThumb(_ w: CGFloat, _ h: CGFloat) throws {
        let l = ControlLayout(size: CGSize(width: w, height: h)), ride = try #require(l.discs[.ride]), jump = try #require(l.discs[.jump])
        #expect(hypot(ride.center.x - jump.center.x, ride.center.y - jump.center.y) < 130 && ride.radius >= 20)
        #expect(l.button(at: ride.center, pillVisible: false) == .ride)
    }

    /// Dash is held as long as a finger or a key is on it, and nothing stays held through a pause or a fold.
    @Test func dashIsHeldUntilLetGoOrTakenAway() throws {
        let hub = InputHub(device: .touch), t = hub.touch; t.layout = ControlLayout(size: CGSize(width: 852, height: 393)); let dash = try #require(t.layout.discs[.dash])
        func now() -> InputState { hub.gameplay(dt: 1 / 60).state }
        t.began(1, at: dash.center); var s = now(); #expect(s.dashPressed && s.dashHeld)
        s = now(); #expect(!s.dashPressed && s.dashHeld)
        t.ended(1); #expect(!now().dashHeld)
        t.began(2, at: dash.center); t.ended(2); s = now(); #expect(s.dashPressed && !s.dashHeld)          // a tap shorter than a frame
        t.tap(.dash); s = now(); #expect(s.dashPressed && !s.dashHeld)                                      // spoken controls only tap
        t.began(3, at: dash.center); _ = now(); hub.releaseAll(); s = now(); #expect(!s.dashPressed && !s.dashHeld)
        t.ended(3); t.began(4, at: dash.center); _ = now(); t.layout = ControlLayout(size: CGSize(width: 900, height: 800)); #expect(!now().dashHeld)
        hub.key(.dash, down: true); s = now(); #expect(s.dashPressed && s.dashHeld); hub.key(.dash, down: true); s = now(); #expect(!s.dashPressed && s.dashHeld)
        hub.key(.dash, down: false); #expect(!now().dashHeld)
        hub.key(.dash, down: true); _ = now(); hub.releaseAll(); #expect(!now().dashHeld)
    }

    @Test func foldingLetsGoOfEverything() {
        let t = make(); t.began(1, at: on(t, 0.9, 0))
        t.layout = ControlLayout(size: CGSize(width: 900, height: 800))
        #expect(t.direction == nil && t.move == .zero)
        t.moved(1, to: CGPoint(x: 10, y: 10)); #expect(t.takeDrag() == .zero)
    }
}
