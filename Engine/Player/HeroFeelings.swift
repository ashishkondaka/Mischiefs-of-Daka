import Foundation
import simd

/// What his face can say. One move alone hardly shows, so every feeling is made of several.
extension FaceExpression {
    static let none = FaceExpression(), shut = FaceExpression([.blink: 1])
    static let calm = FaceExpression([.smile: 0.18, .smirk: 0.42, .squint: 0.05])
    static let grin = FaceExpression([.smirk: 1.0, .smile: 0.70, .squint: 0.38, .lift: 0.34, .teeth: 0.72])
    static let happy = FaceExpression([.smile: 0.95, .squint: 0.55, .teeth: 0.55, .open: 0.18, .lift: 0.25])
    static let laughing = FaceExpression([.smile: 1, .squint: 0.75, .blink: 0.45, .teeth: 0.60, .open: 0.55, .lift: 0.30])
    static let proud = FaceExpression([.smile: 0.62, .squint: 0.25, .blink: 0.14, .lift: 0.35, .smirk: 0.20])
    static let sad = FaceExpression([.frown: 0.85, .plead: 0.95, .blink: 0.30, .purse: 0.15])
    static let worried = FaceExpression([.plead: 0.80, .frown: 0.40, .wide: 0.20])
    static let angry = FaceExpression([.scowl: 1, .squint: 0.40, .frown: 0.45, .purse: 0.45])
    static let surprised = FaceExpression([.lift: 1, .wide: 0.95, .open: 0.70])
    static let afraid = FaceExpression([.plead: 0.90, .lift: 0.55, .wide: 0.90, .frown: 0.45, .open: 0.35, .teeth: 0.25])
    static let effort = FaceExpression([.scowl: 0.70, .squint: 0.55, .teeth: 0.85, .frown: 0.25, .open: 0.10])
    static let hurt = FaceExpression([.blink: 0.80, .squint: 0.65, .scowl: 0.55, .plead: 0.30, .teeth: 0.90, .frown: 0.40, .open: 0.28])
    static let cold = FaceExpression([.blink: 0.25, .squint: 0.45, .plead: 0.45, .purse: 0.40, .frown: 0.25])

    static func * (x: Self, k: Float) -> Self { var e = x; e.a *= k; e.b *= k; e.c *= k; return e }
    static func += (x: inout Self, y: Self) { x = x + y }
    /// The strongest single move.
    var strength: Float { max(a.max(), b.max(), c.max()) }

    init(_ mood: SpeakerMood) {
        self = switch mood { case .calm: .calm; case .happy: .happy; case .sad: .sad; case .worried: .worried; case .proud: .proud; case .afraid: .afraid; case .cheeky: .grin; case .cold: .cold }
    }
    /// The mouth while he talks: open vowels, narrow ones and closed lips in an uneven row, two or three to the syllable.
    mutating func speak(_ t: Float) {
        let beat = max(sin(t * 15.1) * 0.6 + sin(t * 9.3 + 1.1) * 0.6, 0), wide = 0.5 + 0.5 * sin(t * 4.7 + 0.4), quiet = smoothstep01(abs(sin(t * 0.83 + 0.5)) * 6 - 0.4)
        self[.open] = max(self[.open] * 0.5, beat * (0.30 + 0.32 * wide) * quiet); self[.purse] = self[.purse] * 0.4 + (1 - wide) * beat * 0.55 * quiet
        self[.teeth] = max(self[.teeth] * 0.6, wide * beat * 0.40 * quiet); self[.smile] *= 1 - 0.35 * beat; self[.lift] = min(self[.lift] + 0.30 * max(sin(t * 1.9), 0), 1)
    }
}
