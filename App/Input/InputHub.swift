import Foundation
import GameController
import simd

enum InputDevice { case touch, pad, keyboard }
enum MenuCommand { case up, down, left, right, accept, back, tabLeft, tabRight, pause }

/// Physical controls shared by keyboards and game controllers.
enum GameKey: Hashable { case up, down, left, right, jump, attack, dash, tool, swap, swapBack, interact, recenter, ride, time, pause, accept, back, tabLeft, tabRight }

/// Merges touch, keyboard, mouse and game controller into one InputState per frame.
final class InputHub {
    let touch = TouchControls()
    var sensitivity: Float = 1, invertY = false
    var riding = false                          // a stick pressed in the heat of a ride must not end it
    private(set) var device: InputDevice
    var onDeviceChange: () -> Void = {}
    var onPadLost: () -> Void = {}

    private var keys: Set<GameKey> = [], padKeys: Set<GameKey> = [], edges: Set<GameKey> = []
    private var mouse = SIMD2<Float>.zero
    private var padInUse: ObjectIdentifier?
    private var repeatKey: GameKey?, repeatTimer: Float = 0

    init(device: InputDevice) {
        self.device = device
        touch.onPress = { [weak self] _ in self?.use(.touch) }
        let center = NotificationCenter.default
        func watch(_ name: Notification.Name, _ body: @escaping @MainActor (ObjectIdentifier?) -> Void) {
            center.addObserver(forName: name, object: nil, queue: .main) { note in
                let source = note.object.map { ObjectIdentifier($0 as AnyObject) }
                MainActor.assumeIsolated { body(source) }
            }
        }
        watch(.GCControllerDidConnect) { [weak self] _ in self?.attachPads() }
        watch(.GCControllerDidDisconnect) { [weak self] gone in
            guard let self, self.device == .pad, gone == nil || gone == padInUse else { return }      // a spare pad may come and go
            padKeys = []; padInUse = nil; onPadLost()
            if !GCController.controllers().contains(where: { ObjectIdentifier($0) != gone && $0.extendedGamepad != nil }) { use(Self.fallback) }
        }
        attachPads()
        #if os(iOS)
        watch(.GCKeyboardDidConnect) { [weak self] _ in self?.attachKeyboard() }
        attachKeyboard()
        #endif
    }

    #if os(iOS)
    static let fallback = InputDevice.touch
    #else
    static let fallback = InputDevice.keyboard
    #endif

    func use(_ d: InputDevice) { if d != device { device = d; onDeviceChange() } }
    /// Forget held keys, e.g. when a menu opens or the app loses focus.
    func releaseAll() { keys = []; edges = []; mouse = .zero; repeatKey = nil; touch.cancelAll() }

    // MARK: Keyboard and mouse

    func key(_ k: GameKey, down: Bool) {
        if down { if keys.insert(k).inserted { edges.insert(k) }; use(.keyboard) } else { keys.remove(k) }
    }
    /// The sun-and-moon button: held down or let go, or tapped by an assistive technology.
    func holdTime(_ on: Bool) { if on { if keys.insert(.time).inserted { edges.insert(.time) } } else { keys.remove(.time) } }
    func tapTime() { edges.insert(.time) }
    /// Pointer motion in points; +y is up.
    func mouseDragged(dx: Float, dy: Float) { mouse += SIMD2(dx, dy) }
    func mouseClicked() { edges.insert(.attack); use(.keyboard) }

    #if os(iOS)
    private static let keyMap: [GCKeyCode: [GameKey]] = [
        .keyW: [.up], .upArrow: [.up], .keyS: [.down], .downArrow: [.down], .keyA: [.left], .leftArrow: [.left], .keyD: [.right], .rightArrow: [.right],
        .spacebar: [.jump, .accept], .returnOrEnter: [.accept, .interact], .keyJ: [.attack], .keyK: [.dash], .leftShift: [.dash], .keyL: [.tool], .tab: [.swap, .tabRight],
        .keyQ: [.swapBack, .tabLeft], .keyE: [.interact], .keyR: [.recenter], .keyF: [.ride], .keyT: [.time], .escape: [.pause, .back], .keyP: [.pause],
    ]
    private func attachKeyboard() {
        GCKeyboard.coalesced?.keyboardInput?.keyChangedHandler = { [weak self] _, _, code, down in
            MainActor.assumeIsolated { for k in Self.keyMap[code] ?? [] { self?.key(k, down: down) } }
        }
    }
    #endif

    // MARK: Controllers

    /// The pad last touched; remotes without sticks are ignored.
    private var pad: GCController? {
        if let c = GCController.current, c.extendedGamepad != nil { return c }
        return GCController.controllers().first { $0.extendedGamepad != nil }
    }

    private func attachPads() {
        for c in GCController.controllers() {
            // Read on every change as well as every frame, so taps shorter than a frame still count.
            c.extendedGamepad?.valueChangedHandler = { [weak self] _, _ in MainActor.assumeIsolated { _ = self?.readPad() } }
        }
    }

    @discardableResult private func readPad() -> (move: SIMD2<Float>, look: SIMD2<Float>) {
        guard let source = pad, let g = source.extendedGamepad else { return (.zero, .zero) }
        padInUse = ObjectIdentifier(source)
        func stick(_ s: GCControllerDirectionPad) -> SIMD2<Float> {
            let v = SIMD2(s.xAxis.value, s.yAxis.value), l = simd_length(v)
            return l < 0.14 ? .zero : v / l * min((l - 0.14) / 0.8, 1)
        }
        let left = stick(g.leftThumbstick), look = stick(g.rightThumbstick), cross = SIMD2(g.dpad.xAxis.value, g.dpad.yAxis.value)
        let steer = simd_length(cross) > 0.3 ? cross : left
        var now: Set<GameKey> = []
        func on(_ pressed: Bool, _ ks: GameKey...) { if pressed { now.formUnion(ks) } }
        on(g.buttonA.isPressed, .jump, .accept); on(g.buttonX.isPressed, .attack); on(g.buttonB.isPressed, .dash, .back)
        on(g.buttonY.isPressed || g.rightTrigger.value > 0.3, .tool)
        on(g.leftShoulder.isPressed, .swap, .tabLeft); on(g.rightShoulder.isPressed, .interact, .tabRight)
        on(g.leftTrigger.value > 0.3, .recenter); on(g.buttonMenu.isPressed, .pause)
        on(g.buttonOptions?.isPressed == true || (!riding && g.leftThumbstickButton?.isPressed == true), .ride)
        on(g.rightThumbstickButton?.isPressed == true && (padKeys.contains(.time) || simd_length(look) < 0.4), .time)      // not while it steers the camera
        on(steer.y > 0.5, .up); on(steer.y < -0.5, .down); on(steer.x < -0.5, .left); on(steer.x > 0.5, .right)
        edges.formUnion(now.subtracting(padKeys)); padKeys = now
        if !now.isEmpty || simd_length(steer) > 0.2 || simd_length(look) > 0.2 { use(.pad) }
        return (simd_length(steer) > 1 ? simd_normalize(steer) : steer, look)
    }

    // MARK: Per frame

    func gameplay(dt: Float) -> (state: InputState, pause: Bool) {
        let pad = readPad(), tapped = touch.takeEdges(), drag = touch.takeDrag()
        var s = InputState()
        func held(_ k: GameKey) -> Bool { keys.contains(k) || padKeys.contains(k) }
        let wasd = SIMD2<Float>((keys.contains(.right) ? 1 : 0) - (keys.contains(.left) ? 1 : 0), (keys.contains(.up) ? 1 : 0) - (keys.contains(.down) ? 1 : 0))
        s.move = [touch.move, pad.move, wasd].max { simd_length_squared($0) < simd_length_squared($1) } ?? .zero
        if simd_length(s.move) > 1 { s.move = simd_normalize(s.move) }

        let curve = pad.look * simd_length(pad.look)
        s.look = (SIMD2(Float(drag.x), -Float(drag.y)) * 0.0062 + mouse * 0.0055 + curve * SIMD2(3.0, 2.0) * dt) * sensitivity
        if invertY { s.look.y = -s.look.y }
        mouse = .zero

        s.jumpPressed = tapped.contains(.jump) || edges.contains(.jump); s.jumpHeld = touch.pressed.contains(.jump) || held(.jump)
        s.attackPressed = tapped.contains(.attack) || edges.contains(.attack); s.attackHeld = touch.pressed.contains(.attack) || held(.attack)
        s.dashPressed = tapped.contains(.dash) || edges.contains(.dash); s.dashHeld = touch.pressed.contains(.dash) || held(.dash)
        s.toolPressed = tapped.contains(.tool) || edges.contains(.tool); s.toolHeld = touch.pressed.contains(.tool) || held(.tool)
        s.cycleTool = tapped.contains(.swap) || edges.contains(.swap) ? 1 : edges.contains(.swapBack) ? -1 : 0
        s.interactPressed = tapped.contains(.interact) || edges.contains(.interact)
        s.recenterPressed = tapped.contains(.recenter) || edges.contains(.recenter)
        s.ridePressed = tapped.contains(.ride) || edges.contains(.ride)
        s.timeHeld = held(.time) || edges.contains(.time)
        defer { edges.removeAll(keepingCapacity: true) }
        return (s, edges.contains(.pause))
    }

    /// Menu navigation, with key repeat while a direction is held.
    func menu(dt: Float) -> [MenuCommand] {
        readPad()
        var out: [MenuCommand] = []
        let directions: [(GameKey, MenuCommand)] = [(.up, .up), (.down, .down), (.left, .left), (.right, .right)]
        for (k, c) in directions where edges.contains(k) { out.append(c); repeatKey = k; repeatTimer = 0.4 }
        if let k = repeatKey, let c = directions.first(where: { $0.0 == k })?.1 {
            if keys.contains(k) || padKeys.contains(k) { repeatTimer -= dt; if repeatTimer <= 0 { out.append(c); repeatTimer = 0.09 } } else { repeatKey = nil }
        }
        for (k, c) in [(GameKey.accept, MenuCommand.accept), (.tabLeft, .tabLeft), (.tabRight, .tabRight)] where edges.contains(k) { out.append(c) }
        if edges.contains(.back) { out.append(.back) } else if edges.contains(.pause) { out.append(.pause) }
        edges.removeAll(keepingCapacity: true); mouse = .zero
        _ = touch.takeEdges(); _ = touch.takeDrag()
        return out
    }
}
