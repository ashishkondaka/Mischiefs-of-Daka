import MetalKit
import SwiftUI

enum Platform {
    static func keepAwake(_ on: Bool) {
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = on
        #endif
    }
    /// Memory the system counts against the app, in MB.
    static func footprint() -> Double {
        var info = task_vm_info_data_t(), count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        _ = withUnsafeMutablePointer(to: &info) { p in p.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        return Double(info.phys_footprint) / 1_048_576
    }
    static var heat: String { switch ProcessInfo.processInfo.thermalState { case .nominal: "cool"; case .fair: "warm"; case .serious: "hot"; case .critical: "too hot"; @unknown default: "unknown" } }
    /// Calls back when heat or power state changes, and with `true` when memory runs short.
    static func watchDevice(_ changed: @escaping @MainActor (_ memoryTight: Bool) -> Void) {
        func watch(_ name: Notification.Name, tight: Bool = false) {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in MainActor.assumeIsolated { changed(tight) } }
        }
        watch(ProcessInfo.thermalStateDidChangeNotification); watch(.NSProcessInfoPowerStateDidChange)
        #if os(iOS)
        watch(UIApplication.didReceiveMemoryWarningNotification, tight: true)
        #endif
    }
    static func strain(_ view: MTKView?) -> GameSettings.Strain {
        let info = ProcessInfo.processInfo
        var s = GameSettings.Strain(); s.lowPower = info.isLowPowerModeEnabled
        s.heat = switch info.thermalState { case .serious: .serious; case .critical: .critical; default: .none }
        #if os(iOS)
        let rate = view?.window?.screen.maximumFramesPerSecond
        #else
        let rate = view?.window?.screen?.maximumFramesPerSecond
        #endif
        if let rate, rate > 0 { s.screenRate = rate }
        return s
    }
    static func configure(_ view: MTKView, _ session: GameSession) {
        view.device = MTLCreateSystemDefaultDevice()
        view.colorPixelFormat = .bgra8Unorm_srgb; view.depthStencilPixelFormat = .invalid; view.framebufferOnly = true
        view.clearColor = MTLClearColor(red: 0.03, green: 0.13, blue: 0.17, alpha: 1)
        view.isPaused = true; view.enableSetNeedsDisplay = false            // FrameClock asks for every frame
        view.delegate = session; session.view = view
    }
}

/// Asks the view for frames in step with the display. Unlike MTKView's own timer it can request ProMotion rates exactly,
/// and it tells when a frame will be seen, which paces motion more evenly than the clock at the moment it is drawn.
final class FrameClock: NSObject {
    weak var view: MTKView? { didSet { if view !== oldValue { attach() } } }
    var rate = 60 { didSet { if rate != oldValue { applyRate() } } }
    /// Every second frame only. Changing `rate` instead would make the display link stumble for a fifth of a second.
    var isResting = false
    var isRunning = true { didSet { link?.isPaused = !isRunning } }
    private(set) var shownAt = CACurrentMediaTime()
    private(set) var count = 0
    var longest = 0.0                           // widest gap between frames since last cleared
    private var link: CADisplayLink?, skipped = false

    private func attach() {
        link?.invalidate(); link = nil
        guard let view else { return }
        #if os(iOS)
        let l = CADisplayLink(target: self, selector: #selector(tick))
        #else
        let l = view.displayLink(target: self, selector: #selector(tick))
        #endif
        link = l; l.isPaused = !isRunning; applyRate(); l.add(to: .main, forMode: .common)
    }
    private func applyRate() {
        let r = Float(rate)
        link?.preferredFrameRateRange = CAFrameRateRange(minimum: rate > 60 ? 60 : r, maximum: r, preferred: r)
    }
    @objc private func tick(_ l: CADisplayLink) {
        guard let view else { l.invalidate(); link = nil; return }
        skipped = isResting && !skipped
        if skipped { return }
        longest = max(longest, count == 0 ? 0 : l.targetTimestamp - shownAt); count += 1
        shownAt = l.targetTimestamp; view.draw()
    }
}

#if os(iOS)
struct MetalView: UIViewRepresentable {
    var session: GameSession
    func makeUIView(context: Context) -> MTKView { let v = MTKView(); Platform.configure(v, session); v.isUserInteractionEnabled = false; return v }
    func updateUIView(_ view: MTKView, context: Context) {}
}

/// Full-screen multitouch tracking for the pad and camera.
struct TouchSurface: UIViewRepresentable {
    var session: GameSession, layout: ControlLayout
    func makeUIView(context: Context) -> TouchView { TouchView(session: session) }
    func updateUIView(_ view: TouchView, context: Context) { view.refresh(layout, prompt: session.hud.dialogue.isEmpty ? session.hud.prompt : "Continue", hud: session.hud) }
    static func dismantleUIView(_ view: TouchView, coordinator: ()) { view.session.input.touch.cancelAll() }

    final class TouchView: UIView {
        let session: GameSession
        private var ids: [ObjectIdentifier: Int] = [:]
        private static var nextID = 0               // shared, so a finger left over from before a pause never releases a new one
        private struct Labels: Equatable { var layout: ControlLayout, prompt: String?, tool: ToolKind?, swaps: Bool, ride: HUDModel.Ride? }
        private var described: Labels?
        private var touch: TouchControls { session.input.touch }

        init(session: GameSession) {
            self.session = session
            super.init(frame: .zero)
            isMultipleTouchEnabled = true; backgroundColor = .clear; isAccessibilityElement = false
        }
        required init?(coder: NSCoder) { nil }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            session.input.use(.touch)
            for t in touches { Self.nextID += 1; ids[ObjectIdentifier(t)] = Self.nextID; touch.began(Self.nextID, at: t.location(in: self)) }
        }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { for t in touches { if let id = ids[ObjectIdentifier(t)] { touch.moved(id, to: t.location(in: self)) } } }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { for t in touches { if let id = ids.removeValue(forKey: ObjectIdentifier(t)) { touch.ended(id) } } }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { touchesEnded(touches, with: event) }

        /// VoiceOver and Switch Control see each control as a button. The D-pad and camera take direct touch.
        func refresh(_ layout: ControlLayout, prompt: String?, hud: HUDModel) {
            let tool = hud.tool, riding = hud.ride?.riding == true, now = Labels(layout: layout, prompt: prompt, tool: tool, swaps: hud.toolCount > 1, ride: hud.ride)
            guard described != now else { return }
            described = now
            func element(_ label: String, _ frame: CGRect, _ traits: UIAccessibilityTraits, _ button: PadButton?, _ hint: String? = nil) -> PadElement {
                let e = PadElement(accessibilityContainer: self); e.accessibilityLabel = label; e.accessibilityHint = hint; e.accessibilityFrameInContainerSpace = frame; e.accessibilityTraits = traits
                e.press = button.map { b in { [weak self] in self?.touch.tap(b) } }
                return e
            }
            func box(_ d: ControlLayout.Disc) -> CGRect { CGRect(x: d.center.x - d.radius, y: d.center.y - d.radius, width: d.radius * 2, height: d.radius * 2) }
            var all = [element("Movement pad", box(layout.dpad), .allowsDirectInteraction, nil, riding ? "Steers the ride." : "Walk near the middle, run at the edge. A steady run becomes a sprint.")]
            var names: [(PadButton, String, String?)] = [(.jump, riding ? "Hop" : "Jump", nil), (.attack, "Swing the Lantern Key", nil), (.dash, riding ? "Boost" : "Dash", riding ? "Tap for a burst of speed." : "Tap to dash. Hold on the ground to ride or sprint. Hold in the air to glide, with the Gust Bellows."), (.tool, tool.map { "Use \($0.title)" } ?? "Tool, none yet", nil), (.recenter, "Recentre camera", nil)]
            if now.swaps { names.append((.swap, "Swap tool", nil)) }
            if let ride = hud.ride { names.append((.ride, riding ? "Hop off the \(ride.kind.title)" : "Ride the \(ride.kind.title)", nil)) }
            for (b, name, hint) in names { if let d = layout.discs[b] { all.append(element(name, box(d), .button, b, hint)) } }
            if let prompt { all.append(element(prompt, layout.interactPill, .button, .interact)) }
            accessibilityElements = all
        }
    }
    private final class PadElement: UIAccessibilityElement {
        var press: (() -> Void)?
        override func accessibilityActivate() -> Bool { press?(); return press != nil }
    }
}
#else
struct MetalView: NSViewRepresentable {
    var session: GameSession
    func makeNSView(context: Context) -> GameView { let v = GameView(); v.session = session; Platform.configure(v, session); (v.layer as? CAMetalLayer)?.colorspace = CGColorSpace(name: CGColorSpace.sRGB); return v }
    func updateNSView(_ view: GameView, context: Context) {}

    /// Metal view that also takes keys and the mouse.
    final class GameView: MTKView {
        weak var session: GameSession?
        private var travelled: CGFloat = 0
        private static let keyMap: [UInt16: [GameKey]] = [
            13: [.up], 126: [.up], 1: [.down], 125: [.down], 3: [.ride], 0: [.left], 123: [.left], 2: [.right], 124: [.right], 49: [.jump, .accept], 36: [.accept, .interact], 76: [.accept],
            38: [.attack], 40: [.dash], 37: [.tool], 48: [.swap, .tabRight], 12: [.swapBack, .tabLeft], 14: [.interact], 15: [.recenter], 53: [.pause, .back], 35: [.pause], 17: [.time],
        ]
        override var acceptsFirstResponder: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); window?.makeFirstResponder(self) }
        override func keyDown(with event: NSEvent) {
            guard !event.modifierFlags.contains(.command) else { return super.keyDown(with: event) }
            if !event.isARepeat { for k in Self.keyMap[event.keyCode] ?? [] { session?.input.key(k, down: true) } }
        }
        override func keyUp(with event: NSEvent) { for k in Self.keyMap[event.keyCode] ?? [] { session?.input.key(k, down: false) } }
        override func flagsChanged(with event: NSEvent) { session?.input.key(.dash, down: event.modifierFlags.contains(.shift)) }
        override func mouseDown(with event: NSEvent) { travelled = 0; window?.makeFirstResponder(self) }
        override func mouseDragged(with event: NSEvent) { travelled += hypot(event.deltaX, event.deltaY); session?.input.mouseDragged(dx: Float(event.deltaX), dy: Float(-event.deltaY)) }
        override func rightMouseDragged(with event: NSEvent) { session?.input.mouseDragged(dx: Float(event.deltaX), dy: Float(-event.deltaY)) }
        override func mouseUp(with event: NSEvent) { if travelled < 4 { session?.input.mouseClicked() } }
        override func scrollWheel(with event: NSEvent) { if event.hasPreciseScrollingDeltas { session?.input.mouseDragged(dx: Float(-event.scrollingDeltaX), dy: Float(event.scrollingDeltaY)) } }
    }
}

/// The Mac has no touch pad overlay; the Metal view underneath takes the mouse.
struct TouchSurface: View {
    var session: GameSession, layout: ControlLayout
    var body: some View { Color.clear.allowsHitTesting(false) }
}
#endif
