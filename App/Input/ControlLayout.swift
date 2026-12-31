import CoreGraphics

enum PadButton: Int, CaseIterable { case jump, attack, dash, tool, swap, recenter, interact, ride }

/// Where every on-screen control and HUD block sits for a given screen. Pure geometry, so it can be tested at any size.
struct ControlLayout: Equatable {
    struct Insets: Equatable { var top: CGFloat = 0, leading: CGFloat = 0, bottom: CGFloat = 0, trailing: CGFloat = 0 }
    struct Disc: Equatable { var center: CGPoint; var radius: CGFloat }

    let size: CGSize
    let safe: CGRect                    // screen minus insets and a comfortable margin
    let scale: CGFloat                  // control size actually used, after fitting
    let ui: CGFloat                     // type and panel scale
    let dpad: Disc
    let discs: [PadButton: Disc]        // everything round
    let interactPill: CGRect
    let pauseButton: Disc
    let mirrored: Bool
    let hudWidth: CGFloat               // health and glimmer block, in the top corner over the D-pad
    var hudX: CGFloat { mirrored ? safe.maxX - hudWidth : safe.minX }
    let middle: CGFloat                 // centred width that clears the pill
    let bossBar: CGRect
    let dialogue: CGRect                // widest box; content is aligned to its bottom edge
    var isTall: Bool { size.height > size.width * 1.1 }

    init(size: CGSize, insets: Insets = Insets(), userScale: CGFloat = 1, mirrored: Bool = false) {
        func clamp(_ x: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { min(max(x, lo), hi) }
        let short = min(size.width, size.height), margin = clamp(short * 0.028, 10, 30)
        let safe = CGRect(x: max(insets.leading, margin), y: max(insets.top, margin),
                          width: max(size.width - max(insets.leading, margin) - max(insets.trailing, margin), 1),
                          height: max(size.height - max(insets.top, margin) - max(insets.bottom, margin), 1))
        self.size = size; self.safe = safe; self.mirrored = mirrored
        ui = clamp(short / 393, 0.84, 1.3)

        // Artboard numbers at scale 1: D-pad radius 80, a 180 x 194 diamond, then the pill (46 + 10) and the pause row (60) above it.
        let wanted = clamp(short / 393, 0.9, 1.3) * userScale
        // A boss bar that does not fit beside the health block goes under it, and large controls make room for it.
        let healthWidth = min(200 * ui, safe.width - 60), roomBeside = min(size.width / 2 - max(safe.minX, size.width - safe.maxX) - healthWidth, safe.width / 2 - 60) - 10
        let bossWide = roomBeside >= 130, free = safe.height - 56 - (bossWide ? 62 : 150 * ui)
        let s = max(min(wanted, (safe.width - 16) / 340, (safe.height - 118) / 194, max(free / 194, 1)), 0.4)
        scale = s
        // On big or tall screens thumbs rest above the corner.
        let lift = min(clamp((size.height - 430) * 0.13, 0, 120), max(free - 194 * s, 0))
        let bottom = safe.maxY - lift

        func flip(_ x: CGFloat) -> CGFloat { mirrored ? size.width - x : x }
        // Mirroring reflects about the screen centre, so reflect the side margins too.
        let near = mirrored ? size.width - safe.maxX : safe.minX, far = mirrored ? size.width - safe.minX : safe.maxX
        dpad = Disc(center: CGPoint(x: flip(near + 80 * s), y: bottom - 92 * s), radius: 80 * s)
        let hub = CGPoint(x: far - 90 * s, y: bottom - 104 * s)
        func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Disc { Disc(center: CGPoint(x: flip(hub.x + x * s), y: hub.y + y * s), radius: r * s) }
        discs = [.jump: disc(0, 66, 38), .attack: disc(-61, 0, 29), .dash: disc(61, 0, 29), .tool: disc(0, -61, 29),
                 .swap: disc(-61, -61, 21), .recenter: disc(61, -61, 21), .ride: disc(-66, 64, 21)]          // Ride is shown only where a ride can be called or left
        let pill = CGSize(width: min(150 * ui, 180 * s), height: 46)
        interactPill = CGRect(x: flip(hub.x) - pill.width / 2, y: hub.y - 90 * s - 10 - pill.height, width: pill.width, height: pill.height)
        pauseButton = Disc(center: CGPoint(x: mirrored ? safe.minX + 23 : safe.maxX - 23, y: safe.minY + 23), radius: 23)

        middle = max(2 * (abs(interactPill.midX - size.width / 2) - pill.width / 2) - 28, 160)
        hudWidth = healthWidth
        let bossY = safe.minY + (bossWide ? 0 : 98 * ui)
        let besidePill = bossY + 44 * ui + 8 > interactPill.minY
        let bossW = min(bossWide ? min(roomBeside * 2, 460 * ui) : min(safe.width - 16, 400), besidePill ? middle : .infinity)
        bossBar = CGRect(x: size.width / 2 - bossW / 2, y: bossY, width: bossW, height: 44 * ui)

        let left = min(dpad.center.x + dpad.radius, discs.values.map { $0.center.x + $0.radius }.max() ?? 0)
        let right = max(dpad.center.x - dpad.radius, discs.values.map { $0.center.x - $0.radius }.min() ?? 0)
        let gap = right - left - 24
        if gap >= 280 || size.width > size.height * 1.3 {          // between the thumbs
            let w = min(gap, 560 * ui)
            dialogue = CGRect(x: (left + right) / 2 - w / 2, y: safe.minY + 60, width: w, height: safe.height - 60)
        } else {                                                    // above the controls
            let w = min(safe.width, 560 * ui), base = interactPill.minY - 12
            dialogue = CGRect(x: size.width / 2 - w / 2, y: safe.minY + 60, width: w, height: max(base - safe.minY - 60, 80))
        }
    }

    /// What a guardian's defence still asks for, on screens that are not tall: clear of the thumbs, the health block and the buttons in the corner.
    var hint: CGRect {
        let day = dayButton(), gap: CGFloat = 8
        if bossBar.minY > safe.minY + 1 {                           // the bar hangs low: over it, between health and the corner
            let from = mirrored ? day.center.x + day.radius + gap : hudX + hudWidth + gap, to = mirrored ? hudX - gap : day.center.x - day.radius - gap
            return CGRect(x: from, y: safe.minY, width: max(to - from, 0), height: min(92 * ui, interactPill.minY - safe.minY - 4))
        }
        let y = bossBar.maxY + 6, tall = 92 * ui, mid = size.width / 2                     // under the bar, in the middle
        let clear = ([dpad, day, pauseButton] + discs.values).filter { $0.center.y - $0.radius < y + tall + gap }.map { 2 * (abs($0.center.x - mid) - $0.radius - gap) }.min() ?? .infinity
        let health = 2 * (mirrored ? hudX - mid : mid - hudX - hudWidth) - 2 * gap
        let w = min(clear, health, 420 * ui, y + tall + gap > interactPill.minY ? middle : .infinity)
        return CGRect(x: mid - w / 2, y: y, width: w, height: tall)
    }

    /// Nearest control under a finger, with a generous margin around each disc. Buttons that are not drawn leave their place to the camera.
    func button(at p: CGPoint, pillVisible: Bool, rideVisible: Bool = true, swapVisible: Bool = true, slop: CGFloat = 14) -> PadButton? {
        if pillVisible, interactPill.insetBy(dx: -10, dy: -8).contains(p) { return .interact }
        var best: (PadButton, CGFloat)?
        for (b, d) in discs where (b != .ride || rideVisible) && (b != .swap || swapVisible) {
            let over = hypot(p.x - d.center.x, p.y - d.center.y) - d.radius
            if over < slop, over < (best?.1 ?? .infinity) { best = (b, over) }
        }
        return best?.0
    }
    /// The sun-and-moon button, beside pause and past the chip that shows the tool when no finger is on the glass.
    func dayButton(besideTool chip: Bool = false) -> Disc {
        let step = pauseButton.radius + 8 + 22 + (chip ? 14 + 57 * ui : 0)
        return Disc(center: CGPoint(x: pauseButton.center.x + (mirrored ? step : -step), y: pauseButton.center.y), radius: 22)
    }
    func onDPad(_ p: CGPoint) -> Bool { hypot(p.x - dpad.center.x, p.y - dpad.center.y) < dpad.radius * 1.3 }
}
