import Foundation
import simd

private typealias T = simd_float4x4

/// The people of the isles: one pattern, cut differently for each of them. Pivot = ground; they face -Z.
nonisolated struct Folk {
    enum Hair { case short, bun, long, bald, bob, plaits, wild }
    enum Hat { case none, straw, band, knit, captain, hood, phones, peak, kerchief, baker }
    enum Arms { case rest, hold, hips, raise }
    enum Prop { case none, knitting, stick, mallet, flour, basket, pot, pipe, baby, ladle, parcel, microphone, spanner, brush, rope, jar, satchel, spyglass, loaf, spoon, needle, knot, oilcan }
    var tall: Float = 1, wide: Float = 1, head: Float = 1, stoop: Float = 0, old = false
    var skin = Pal.skin, hair = Pal.hex(0x5B3A26), eyes = Pal.hex(0x6B4A2B)
    var style = Hair.short, hat = Hat.none, hatColor = Pal.mustard, arms = Arms.rest, prop = Prop.none
    var coat = Pal.teal, trim = Pal.cream, legs = Pal.hex(0x4A3B4E), skirt = false
    var apron: Vec3?, scarf: Vec3?, beard = false, moustache = false, glasses = false, stripes = false

    static let cast: [MeshID: Folk] = [
        // Tumblewick: wool, bark brown, berry and moss
        .residentBurr: Folk(tall: 0.86, wide: 1.12, stoop: 0.10, old: true, skin: Pal.hex(0xF2C39A), hair: Pal.hex(0xECE6E0), eyes: Pal.hex(0x5E88A8), style: .bun, arms: .hold, prop: .knitting, coat: Pal.hex(0x9C4A5A), trim: Pal.hex(0xF0D9B0), skirt: true, scarf: Pal.hex(0xD98F3A), glasses: true),
        .residentPip: Folk(tall: 0.66, head: 1.24, skin: Pal.hex(0xC98A5E), hair: Pal.hex(0x3A2418), style: .wild, arms: .raise, prop: .stick, coat: Pal.hex(0xD9A03C), trim: Pal.hex(0x7A3F2B), legs: Pal.hex(0x5E7A58)),
        .residentTamsin: Folk(tall: 0.94, wide: 1.04, old: true, skin: Pal.hex(0x9A6242), hair: Pal.hex(0xC9C4C6), eyes: Pal.hex(0x3E2A1E), style: .short, hat: .kerchief, hatColor: Pal.hex(0x4C7E8E), arms: .hips, prop: .mallet, coat: Pal.hex(0x5E7F6A), trim: Pal.hex(0xE8D2A4), apron: Pal.hex(0x8A5A38)),
        .residentOat: Folk(tall: 1.02, wide: 1.22, old: true, skin: Pal.hex(0xF4C8A0), hair: Pal.hex(0xE6E1D8), eyes: Pal.hex(0x7E9A8A), style: .bald, prop: .flour, coat: Pal.hex(0xB9A98C), trim: Pal.hex(0x6E8AA0), apron: Pal.hex(0xF1E8D6), moustache: true),
        .residentHazel: Folk(tall: 1.0, wide: 0.96, skin: Pal.hex(0xE0A878), hair: Pal.hex(0x7E3B22), eyes: Pal.hex(0x6E8A3E), style: .plaits, hat: .straw, hatColor: Pal.hex(0xE2BE72), prop: .basket, coat: Pal.hex(0x6E8F3E), trim: Pal.hex(0xD9C08A), apron: Pal.hex(0x7A5636)),
        .residentOrrin: Folk(tall: 1.06, wide: 1.18, skin: Pal.hex(0x7E4E34), hair: Pal.hex(0x2A1C18), eyes: Pal.hex(0x3A241A), style: .short, arms: .hold, prop: .pot, coat: Pal.hex(0x8C5038), trim: Pal.hex(0xE3B98A), apron: Pal.hex(0xC98E62), beard: true),
        .residentLinnet: Folk(tall: 0.90, wide: 0.86, head: 1.06, skin: Pal.hex(0xF7D2B0), hair: Pal.hex(0xD9A24A), eyes: Pal.hex(0x4E7EA8), style: .long, arms: .hold, prop: .pipe, coat: Pal.hex(0x4E6E9A), trim: Pal.hex(0xF0E2C0), skirt: true, scarf: Pal.hex(0xC2503C)),
        .residentDob: Folk(tall: 1.03, wide: 0.98, skin: Pal.hex(0xEBB98E), hair: Pal.hex(0x6B4426), eyes: Pal.hex(0x5A7A4A), style: .wild, arms: .hold, prop: .baby, coat: Pal.hex(0x7D8C5C), trim: Pal.hex(0xE8D8B4), stripes: true),
        // Neverdusk: wet black, rubber, one loud colour each
        .residentOdalie: Folk(tall: 0.96, wide: 1.14, skin: Pal.hex(0xE8B488), hair: Pal.hex(0x2B2530), eyes: Pal.hex(0x4A2E22), style: .bun, hat: .band, hatColor: Pal.hex(0xE2503C), prop: .ladle, coat: Pal.hex(0x39404E), trim: Pal.hex(0xE2503C), apron: Pal.hex(0xE9DCC6)),
        .residentInes: Folk(tall: 0.97, wide: 0.92, skin: Pal.hex(0x8A5638), hair: Pal.hex(0x1E1820), eyes: Pal.hex(0xB8762C), style: .bob, hat: .peak, hatColor: Pal.hex(0xF08A2C), arms: .hold, prop: .parcel, coat: Pal.hex(0xE77B26), trim: Pal.hex(0x2C3444), legs: Pal.hex(0x2C3444)),
        .residentStatic: Folk(tall: 0.92, wide: 1.06, old: true, skin: Pal.hex(0x5E3A28), hair: Pal.hex(0xE9E4EE), eyes: Pal.hex(0x6A8E5E), style: .wild, hat: .phones, hatColor: Pal.hex(0x9A5CC8), arms: .hold, prop: .microphone, coat: Pal.hex(0x5A3A86), trim: Pal.hex(0x7CE0D0), skirt: true, glasses: true),
        .residentMica: Folk(tall: 0.72, head: 1.22, skin: Pal.hex(0xF2C9A0), hair: Pal.hex(0x26303E), eyes: Pal.hex(0x3E8E8A), style: .plaits, arms: .hold, prop: .spanner, coat: Pal.hex(0xF0C63C), trim: Pal.hex(0x3A4A60), legs: Pal.hex(0x3A4A60)),
        .residentVero: Folk(tall: 1.05, wide: 0.90, stoop: 0.05, old: true, skin: Pal.hex(0xE6B890), hair: Pal.hex(0xD9D6D2), eyes: Pal.hex(0x6C86A0), style: .long, hat: .none, prop: .brush, coat: Pal.hex(0x3C5A5E), trim: Pal.hex(0xD9A441), scarf: Pal.hex(0xC24F6A), beard: true),
        .residentKit: Folk(tall: 0.99, wide: 0.88, skin: Pal.hex(0xC48A5C), hair: Pal.hex(0xB83E5E), eyes: Pal.hex(0x7A5AA0), style: .short, hat: .band, hatColor: Pal.hex(0x2FC4B8), arms: .hips, prop: .rope, coat: Pal.hex(0x2E3648), trim: Pal.hex(0x2FC4B8), legs: Pal.hex(0x4E5568)),
        .residentGladwyn: Folk(tall: 1.08, wide: 1.0, skin: Pal.hex(0xF3CBA6), hair: Pal.hex(0xA8783C), eyes: Pal.hex(0x8A6A32), style: .short, hat: .none, arms: .hold, prop: .jar, coat: Pal.hex(0xE8C866), trim: Pal.hex(0x8A3E4E), moustache: true, stripes: true),
        // Galehitch: oilskin, sailcloth, navy and salt
        .residentTansy: Folk(tall: 0.98, wide: 0.88, skin: Pal.hex(0xE2AA7C), hair: Pal.hex(0xE9C66E), eyes: Pal.hex(0x4E92B0), style: .wild, hat: .band, hatColor: Pal.hex(0x5E8FC0), prop: .satchel, coat: Pal.hex(0x5E8FC0), trim: Pal.hex(0xF6EBD0), scarf: Pal.hex(0xF1D05A)),
        .residentMarrow: Folk(tall: 1.10, wide: 1.06, skin: Pal.hex(0x6E4430), hair: Pal.hex(0x8E8890), eyes: Pal.hex(0xB08A3A), style: .plaits, hat: .captain, hatColor: Pal.hex(0x27385A), arms: .hold, prop: .spyglass, coat: Pal.hex(0x27385A), trim: Pal.hex(0xD9A441), skirt: true),
        .residentPell: Folk(tall: 0.95, wide: 1.28, skin: Pal.hex(0xF6CFAA), hair: Pal.hex(0xB5562C), eyes: Pal.hex(0x6A8A9A), style: .short, hat: .baker, hatColor: Pal.hex(0xFAF3E4), arms: .hold, prop: .loaf, coat: Pal.hex(0xD8785A), trim: Pal.hex(0xFAF3E4), apron: Pal.hex(0xFAF3E4), moustache: true),
        .residentOatley: Folk(tall: 0.84, wide: 1.16, stoop: 0.08, old: true, skin: Pal.hex(0xB87A54), hair: Pal.hex(0xF0ECE6), eyes: Pal.hex(0x4A3426), style: .bun, prop: .spoon, coat: Pal.hex(0x3E7C86), trim: Pal.hex(0xF3DDA8), skirt: true, apron: Pal.hex(0xF3E6CC)),
        .residentHesper: Folk(tall: 1.02, wide: 0.94, skin: Pal.hex(0xD69C70), hair: Pal.hex(0x4A2C3A), eyes: Pal.hex(0x8A4E5E), style: .long, arms: .hold, prop: .needle, coat: Pal.hex(0xB4485A), trim: Pal.hex(0xF4E8CC), skirt: true),
        .residentCorin: Folk(tall: 0.77, head: 1.18, skin: Pal.hex(0xF4C9A4), hair: Pal.hex(0xC07A38), eyes: Pal.hex(0x4E9A7A), style: .short, hat: .knit, hatColor: Pal.hex(0xC8463A), arms: .hold, prop: .knot, coat: Pal.hex(0xEDE3CC), trim: Pal.hex(0x35507E), legs: Pal.hex(0x35507E), stripes: true),
        .residentBramwick: Folk(tall: 1.0, wide: 0.92, stoop: 0.12, old: true, skin: Pal.hex(0xE9BC94), hair: Pal.hex(0xEDEAE4), eyes: Pal.hex(0x8AA0AC), style: .bald, hat: .hood, hatColor: Pal.hex(0x6A6F52), prop: .oilcan, coat: Pal.hex(0x6A6F52), trim: Pal.hex(0xD9A441), skirt: true, beard: true)]
}

nonisolated extension MeshLibrary {
    static func resident(_ id: MeshID) -> MeshBuilder { person(Folk.cast[id] ?? Folk()) }

    private static func person(_ f: Folk) -> MeshBuilder {
        var b = MeshBuilder()
        let w = f.wide, cloth = Paint(f.coat, .fabric), trim = Paint(f.trim, .fabric), dark = Paint(f.legs, .fabric), leather = Paint(Pal.hex(0x5A3A28), .leather), skin = Paint(f.skin, .skin), brass = Paint(Pal.brass, .metal)
        // Boots and legs
        for s in [Float(-1), 1] {
            let x = 0.095 * w * s
            b.limb([Vec3(x * 0.9, 0.52, 0), Vec3(x, 0.30, 0.004), Vec3(x, 0.12, 0.006)], [0.082 * w, 0.066, 0.058], steps: 3, segments: 8, dark)
            let k = b.mark
            b.puff(Vec3(0.066, 0.070, 0.118), 3, leather, .translation(Vec3(x, 0.050, -0.036)) * .rotY(-0.14 * s))
            for i in k..<b.mark { b.mesh.vertices[i].position.y = max(b.mesh.vertices[i].position.y, 0.004) }
            b.lathe([Vec2(0.060, 0.07), Vec2(0.068, 0.15), Vec2(0.076, 0.205), Vec2(0.066, 0.215), Vec2(0.05, 0.20)], segments: 10, leather, .translation(Vec3(x, 0, 0.004)))
        }
        // Coat: one soft bell from hem to collar
        var k = b.mark
        let hem: Float = f.skirt ? 0.16 : 0.37, flare: Float = (f.skirt ? 0.265 : 0.205) * w
        var cut = [Vec2(flare * 0.86, hem + 0.02), Vec2(flare, hem), Vec2(flare * 1.005, hem + 0.044), Vec2(flare * 1.0, hem + 0.050), Vec2(lerp(flare, 0.185 * w, 0.6), lerp(hem, 0.58, 0.6)), Vec2(0.182 * w, 0.60), Vec2(0.190 * w, 0.70), Vec2(0.186 * w, 0.82), Vec2(0.150 * w, 0.93), Vec2(0.088, 0.99), Vec2(0.062, 1.0)]
        if f.stripes { cut = cut[..<4] + (4..<cut.count).flatMap { i in let n = Int((cut[i].y - cut[i - 1].y) / 0.018) + 1; return (1...n).map { cut[i - 1] + (cut[i] - cut[i - 1]) * (Float($0) / Float(n)) } } }
        b.lathe(cut, segments: 24, cloth, .scale(Vec3(1, 1, 0.86)))
        b.warp(from: k) { p in                                    // folds towards the hem, a belly for those who have one
            let low = smoothstep01((0.62 - p.y) / 0.4), a = atan2(p.x, p.z), fold = 1 + low * 0.045 * sin(a * 9 + p.y * 3)
            let front = smoothstep01(-p.z / 0.12) * exp(-pow((p.y - 0.66) / 0.13, 2)) * max(w - 1.02, 0) * 0.34
            return Vec3(p.x * fold, p.y, p.z * fold - front)
        }
        b.blend(from: k, f.trim) { p, _ in p.y < hem + 0.047 && p.y > hem - 0.01 ? 1 : 0 }
        if f.stripes { b.blend(from: k, f.trim) { p, _ in 0.8 * smoothstep01((sin(p.y * 62) - 0.25) / 0.3) } }
        if let apron = f.apron {
            k = b.mark
            b.lathe([Vec2(0.215 * w, hem + 0.05), Vec2(0.200 * w, 0.50), Vec2(0.198 * w, 0.62), Vec2(0.200 * w, 0.655), Vec2(0.200 * w, 0.665), Vec2(0.202 * w, 0.72), Vec2(0.194 * w, 0.84)], segments: 28, Paint(apron, .fabric), .scale(Vec3(1, 1, 0.90)))
            b.warp(from: k) { p in
                let a = atan2(p.x, -p.z), wide: Float = p.y > 0.66 ? 0.62 : 1.05, c = clamp(a, -wide, wide), r = p.flat.length + 0.014
                let front = exp(-pow((p.y - 0.66) / 0.13, 2)) * max(w - 1.02, 0) * 0.34, spread = p.y < 0.5 ? (0.5 - p.y) * (flare - 0.17 * w) * 1.6 : 0
                return Vec3(sin(c) * (r + spread), p.y, -cos(c) * (r + spread) - front)
            }
            b.ring(0.196 * w, 0.014, segments: 20, sides: 5, flat: 1.6, leather, .translation(Vec3(0, 0.625, 0)) * .scale(Vec3(1, 1, 0.88)))
            b.softBox(Vec3(0.12, 0.09, 0.016), round: 0.008, Paint(apron * 0.86, .fabric), .translation(Vec3(0.03, 0.55, -0.188 * w - max(w - 1.02, 0) * 0.25)) * .rotX(0.06))
        } else {
            k = b.mark
            b.ring(0.192 * w, 0.017, segments: 24, sides: 5, flat: 1.5, leather, .translation(Vec3(0, 0.605, 0)) * .scale(Vec3(1, 1, 0.88)))
            b.warp(from: k) { p in p - Vec3(0, 0, smoothstep01(-p.z / 0.12) * max(w - 1.02, 0) * 0.29) }
            b.softBox(Vec3(0.056, 0.046, 0.018), round: 0.008, brass, .translation(Vec3(0, 0.605, -0.172 * w - max(w - 1.02, 0) * 0.3)))
            for y in [Float(0.70), 0.78, 0.86] { b.puff(Vec3(0.013, 0.013, 0.008), 1, brass, .translation(Vec3(0, y, -(y > 0.8 ? 0.154 : 0.170) * w - exp(-pow((y - 0.66) / 0.13, 2)) * max(w - 1.02, 0) * 0.34))) }
        }
        // Arms. The right one (+X) carries.
        func arm(_ s: Float, _ hand: Vec3, _ elbow: Vec3) {
            let shoulder = Vec3(0.148 * w * s, 0.885, 0)
            b.limb([shoulder, elbow, lerp(elbow, hand, 0.80)], [0.066, 0.056, 0.060], steps: 5, segments: 8, cloth)
            b.ring(0.052, 0.015, segments: 10, sides: 5, trim, .translation(lerp(elbow, hand, 0.80)) * turn(.up, (hand - elbow).unit))
            b.puff(Vec3(0.042, 0.050, 0.042), 3, skin, .translation(hand))
            b.puff(Vec3(0.015, 0.026, 0.015), 1, skin, .translation(hand + Vec3(-0.030 * s, 0.012, -0.022)))
        }
        let side: (Float) -> (Vec3, Vec3) = { s in (Vec3(0.262 * w * s, 0.515, -0.055), Vec3(0.248 * w * s, 0.70, 0.02)) }
        let front: (Float) -> (Vec3, Vec3) = { s in (Vec3(0.075 * s, 0.735, -0.255 * w), Vec3(0.235 * w * s, 0.70, -0.075)) }
        let left = f.arms == .hold ? front(-1) : f.arms == .hips ? (Vec3(-0.185 * w, 0.635, -0.05), Vec3(-0.325 * w, 0.735, 0.03)) : side(-1)
        let right = f.arms == .hold ? front(1) : f.arms == .raise ? (Vec3(0.30, 1.06, -0.12), Vec3(0.30 * w, 0.85, -0.03)) : side(1)
        arm(-1, left.0, left.1); arm(1, right.0, right.1)
        // Head, tilted by age
        let neck = Vec3(0, 0.985, -f.stoop * 0.25), h = T.translation(neck) * .rotX(-f.stoop * 0.6) * .scale(f.head)
        b.limb([Vec3(0, 0.95, 0), neck + Vec3(0, 0.07, 0)], [0.058, 0.054], steps: 1, segments: 10, skin)
        if let scarf = f.scarf {
            for (y, r) in [(Float(0.985), Float(0.098)), (1.025, 0.088)] { b.ring(r, 0.034, segments: 16, sides: 6, Paint(scarf, .fabric), .translation(Vec3(0, y, neck.z * 0.6)) * .rotX(0.08)) }
            b.limb([Vec3(0.06, 0.98, -0.10), Vec3(0.085, 0.88, -0.175 * w), Vec3(0.09, 0.74, -0.20 * w)], [0.036, 0.040, 0.044], steps: 6, segments: 8, flat: 0.35, side: Vec3(1, 0, 0), Paint(scarf, .fabric))
        }
        head(&b, f, h)
        prop(&b, f, right.0, left.0)
        b.occlude(0.12, strength: 0.5, shade: Pal.hex(0x7A4C58), ground: 0.08)
        if f.stoop > 0 { b.warp(from: 0) { p in Vec3(p.x, p.y, p.z - f.stoop * 0.9 * pow(max(p.y - 0.55, 0), 2)) } }
        let size = T.scale(f.tall)
        for i in b.mesh.vertices.indices { b.mesh.vertices[i].position = Vec4(size.point(b.mesh.vertices[i].position.xyz), b.mesh.vertices[i].position.w) }
        return b
    }

    /// Turns `a` onto `b`.
    private static func turn(_ a: Vec3, _ b: Vec3) -> T { T(simd_quatf(from: a, to: simd_dot(a, b) < -0.999 ? (b + Vec3(0.01, 0, 0)).unit : b)) }

    private static func head(_ b: inout MeshBuilder, _ f: Folk, _ h: T) {
        let c = Vec3(0, 0.215, -0.012), skin = Paint(f.skin, .skin), hair = Paint(f.hair, .hair)
        var k = b.mark
        let radii = Vec3(0.200, 0.205, 0.188)
        func shape(_ d: Vec3) -> Float { 1 - 0.13 * smoothstep01((-d.y - 0.15) / 0.85) * smoothstep01(abs(d.x) * 1.4) + 0.035 * exp(-pow((d.y + 0.28) / 0.25, 2)) * smoothstep01(-d.z) }
        func face(_ x: Float, _ y: Float) -> Vec3 {                        // the point of the face at that height and side
            let q = Vec3(x / radii.x, y / radii.y, 0), d = Vec3(q.x, q.y, -sqrt(max(1 - q.x * q.x - q.y * q.y, 0.02))).unit
            return c + d * radii * shape(d)
        }
        b.puff(radii, 8, skin, h * .translation(c)) { shape($0) }
        let inverse = h.inverse
        for s in [Float(-1), 1] { b.blend(from: k, lerp(f.skin, Pal.hex(0xE8604E), 0.42)) { p, _ in 0.75 * (1 - smoothstep01((simd_distance(inverse.point(p), face(0.115 * s, -0.062)) - 0.012) / 0.058)) } }
        let lash = Paint(lerp(f.hair, Pal.hex(0x2A1A20), 0.7)), brow = f.old ? Paint(lerp(f.hair, Vec3(1, 1, 1), 0.3), .hair) : hair
        for s in [Float(-1), 1] {
            if f.style != .long, f.style != .bob { b.puff(Vec3(0.030, 0.044, 0.022), 2, skin, h * .translation(c + Vec3(0.196 * s, -0.012, 0.012)) * .rotY(0.3 * s)) }
            let e = face(0.076 * s, 0.006), open: Float = f.old ? 0.80 : 1, t = h * .translation(e + Vec3(0, 0, 0.007)) * .rotY(-0.36 * s)
            b.puff(Vec3(0.041, 0.048 * open, 0.016), 3, Paint(Pal.hex(0xFBF6EE), .eye), t)
            b.puff(Vec3(0.027, 0.033 * open, 0.010), 3, Paint(f.eyes, .crystal), t * .translation(Vec3(-0.003 * s, 0, -0.0095)))
            b.puff(Vec3(0.014, 0.018 * open, 0.007), 2, Paint(Pal.hex(0x140C12)), t * .translation(Vec3(-0.003 * s, 0, -0.0145)))
            b.puff(Vec3(0.0075, 0.009, 0.004), 1, Paint(Vec3(1, 1, 1), .glow, emissive: 1.1), t * .translation(Vec3(0.007, 0.012, -0.0205)))
            b.limb([Vec3(-0.041, -0.004, -0.004), Vec3(-0.022, 0.036 * open, -0.013), Vec3(0.022, 0.036 * open, -0.013), Vec3(0.041, -0.004, -0.004)].map { Vec3($0.x, $0.y + 0.007, $0.z) }, [0.002, 0.0062, 0.0062, 0.002], steps: 7, segments: 4, lash, t)
            let y: Float = 0.080
            b.limb([face(0.036 * s, y - 0.004), face(0.080 * s, y + 0.012), face(0.122 * s, y - 0.006)].map { $0 + Vec3(0, 0, -0.003) }, f.old ? [0.007, 0.014, 0.005] : [0.005, 0.0095, 0.003], steps: 5, segments: 4, brow, h)
            if f.glasses { b.ring(0.056, 0.0055, segments: 16, sides: 4, Paint(Pal.brass, .metal), t * .translation(Vec3(0, -0.004, -0.030)) * .rotX(.pi / 2)); b.limb([e + Vec3(0.055 * s, 0.006, -0.016), c + Vec3(0.200 * s, 0.012, -0.02)], [0.004], steps: 1, segments: 5, Paint(Pal.brass, .metal), h) }
        }
        if f.glasses { b.limb([face(-0.022, 0.012) + Vec3(0, 0, -0.022), face(0, 0.022) + Vec3(0, 0, -0.022), face(0.022, 0.012) + Vec3(0, 0, -0.022)], [0.0045], steps: 4, segments: 5, Paint(Pal.brass, .metal), h) }
        b.puff(f.old ? Vec3(0.030, 0.026, 0.030) : Vec3(0.021, 0.019, 0.022), 3, Paint(lerp(f.skin, Pal.hex(0xE8604E), 0.16), .skin), h * .translation(face(0, -0.040) + Vec3(0, 0, -0.004)))
        let lip = Paint(lerp(f.skin, Pal.hex(0x9A3038), 0.62), .skin)
        b.limb([face(-0.040, -0.094), face(-0.018, -0.106), face(0.018, -0.106), face(0.040, -0.094)].map { $0 + Vec3(0, 0, -0.001) }, [0.002, 0.0062, 0.0062, 0.002], steps: 6, segments: 4, lip, h)
        if f.moustache { for s in [Float(-1), 1] { b.limb([face(0.006 * s, -0.068), face(0.052 * s, -0.082), face(0.098 * s, -0.066)].map { $0 + Vec3(0, 0, -0.010) }, [0.017, 0.019, 0.003], steps: 7, segments: 8, hair, h) } }
        if f.beard {
            for row in 0..<3 { for i in -4...4 {
                let x = Float(i) * (0.035 - Float(row) * 0.004) + (row % 2 == 0 ? 0 : 0.012), p = face(x, -0.120 - Float(row) * 0.020 + abs(Float(i)) * 0.013)
                b.spike(p + Vec3(0, 0.02, 0.014), p + Vec3(x * 0.15, -0.092 + abs(x) * 0.25, -0.012 + Float(row) * 0.01), 0.026, bend: Vec3(0, 0, -0.014), rings: 2, segments: 5, hair, h)
            } }
        }
        // Hair: a cap that dips under the skin where the face is, and locks on top of it.
        k = b.mark
        let covered = f.hat != .none && f.hat != .band && f.hat != .phones
        func edge(_ d: Vec3) -> Float { let brow: Float = 0.42 + 0.10 * abs(d.x), back = smoothstep01((d.z + 0.25) / 0.45); return lerp(brow, f.style == .bald ? 0.08 : -0.55, back) }
        if f.style != .bald || covered {
            b.puff(Vec3(0.214, 0.218, 0.206), 7, hair, h * .translation(c + Vec3(0, 0.004, 0.008))) { d in lerp(0.86, 1, smoothstep01((d.y - edge(d) + 0.10) / 0.14)) }
        }
        func locks(_ n: Int, _ from: Float, _ to: Float, _ drop: Float, _ r: Float, lift: Float = 0.012, y: Float = 0.62) {
            for i in 0..<n {
                let u = (Float(i) + 0.5) / Float(n), a = lerp(from, to, u), j = Noise.hash(Int32(i), Int32(n), 5) - 0.5
                let d0 = Vec3(sin(a) * 0.55, y + 0.12 + j * 0.1, -cos(a) * 0.55).unit, d1 = Vec3(sin(a + j * 0.25), y - drop + j * 0.14, -cos(a + j * 0.25)).unit
                let p0 = c + d0 * 0.206, p1 = c + d1 * (0.206 + lift)
                b.limb([p0, c + (d0 + d1).unit * (0.216 + lift), p1], [r * 0.7, r, r * 0.12], steps: 4, segments: 5, flat: 0.5, side: simd_cross((p1 - p0).unit, d0).unit, hair, h)
            }
        }
        if !covered && f.style != .bald { locks(9, -1.0, 1.0, 0.30, 0.036); locks(12, 1.1, 2 * .pi - 1.1, 0.95, 0.044, lift: 0.010) } else if f.style != .bald { locks(10, 1.2, 2 * .pi - 1.2, 0.95, 0.038, lift: 0.006, y: 0.3) }
        switch f.style {
        case .short: break
        case .bald: for s in [Float(-1), 1] { for i in 0..<4 { let p = c + Vec3(0.190 * s, 0.045 - Float(i) * 0.022, 0.02 + Float(i) * 0.024); b.spike(p, p + Vec3(0.036 * s, -0.030, 0.035), 0.028, rings: 2, hair, h) } }
        case .bun: b.puff(Vec3(0.088, 0.080, 0.084), 4, hair, h * .translation(c + Vec3(0, 0.185, 0.125))) { d in 1 + 0.035 * sin(atan2(d.y, d.x) * 8) }; b.ring(0.064, 0.012, segments: 16, sides: 6, Paint(f.trim, .fabric), h * .translation(c + Vec3(0, 0.155, 0.095)) * .rotX(0.7))
        case .long: for i in 0..<9 { let a = lerp(Float(0.62), 2 * .pi - 0.62, (Float(i) + 0.5) / 9), d = Vec3(sin(a), 0, -cos(a)); b.limb([c + d * 0.17 + Vec3(0, 0.05, 0), c + d * 0.215 + Vec3(0, -0.10, 0), c + d * 0.19 + Vec3(0, -0.25, 0.01), c + d * 0.20 + Vec3(0, -0.34 - 0.03 * sin(Float(i) * 2.1), 0.02)], [0.05, 0.056, 0.046, 0.006], steps: 7, segments: 6, flat: 0.55, side: Vec3(cos(a), 0, sin(a)), hair, h) }
        case .bob: for i in 0..<11 { let a = lerp(Float(0.85), 2 * .pi - 0.85, (Float(i) + 0.5) / 11), d = Vec3(sin(a), 0, -cos(a)); b.limb([c + d * 0.16 + Vec3(0, 0.08, 0), c + d * 0.222 + Vec3(0, -0.04, 0), c + d * 0.196 + Vec3(0, -0.155, 0)], [0.05, 0.052, 0.018], steps: 5, segments: 6, flat: 0.55, side: Vec3(cos(a), 0, sin(a)), hair, h) }
        case .plaits: for s in [Float(-1), 1] {
            for i in 0..<5 { let u = Float(i) / 4; b.puff(Vec3(0.034, 0.036, 0.034) * (1 - u * 0.3), 2, hair, h * .translation(c + Vec3((0.196 + 0.02 * sin(u * 3)) * s, -0.06 - u * 0.20, 0.02 - u * 0.055))) }
            b.ring(0.022, 0.010, segments: 12, sides: 5, Paint(f.trim, .fabric), h * .translation(c + Vec3(0.200 * s, -0.285, -0.035)))
            b.spike(c + Vec3(0.200 * s, -0.285, -0.035), c + Vec3(0.206 * s, -0.350, -0.045), 0.026, rings: 2, hair, h)
        }
        case .wild: for i in 0..<16 { let a = Float(i) * 2.399, y = 0.30 + 0.66 * Float(i) / 16, r = sqrt(1 - y * y), d = Vec3(sin(a) * r, y, max(cos(a) * r, -0.62)).unit; b.spike(c + d * 0.17, c + (d + Vec3(0, 0.12, 0.05)).unit * (0.262 + 0.02 * Float(i % 3)), 0.050, bend: Vec3(0, 0.022, 0), rings: 2, segments: 5, hair, h) }
        }
        hat(&b, f, h * .translation(c), hair)
    }

    private static func hat(_ b: inout MeshBuilder, _ f: Folk, _ t: T, _ hair: Paint) {
        let p = Paint(f.hatColor, .fabric), trim = Paint(f.trim, .fabric)
        switch f.hat {
        case .none: break
        case .straw:
            b.lathe([Vec2(0.20, 0.098), Vec2(0.385, 0.052), Vec2(0.392, 0.062), Vec2(0.225, 0.122), Vec2(0.205, 0.20), Vec2(0.165, 0.262), Vec2(0, 0.285)], segments: 32, Paint(f.hatColor, .wood), t * .rotX(0.10))
            b.ring(0.214, 0.017, segments: 26, sides: 6, flat: 1.6, trim, t * .rotX(0.10) * .translation(Vec3(0, 0.150, 0)))
            for i in 0..<3 { b.puff(Vec3(0.026, 0.018, 0.026), 2, Paint([Pal.coral, Pal.cream, Pal.mustard][i], .foliage), t * .rotX(0.10) * .rotY(0.5 + Float(i) * 0.28) * .translation(Vec3(0, 0.155, -0.232))) }
        case .band:
            b.ring(0.214, 0.021, segments: 30, sides: 7, flat: 1.7, p, t * .translation(Vec3(0, 0.094, 0.004)) * .rotX(0.16))
            for s in [Float(-1), 1] { b.blade(0.17, [0.018, 0.034, 0.030, 0.012], curl: 0.6, p, t * .translation(Vec3(0.03 * s, 0.045, 0.214)) * .rotY(0.3 * s) * .rotX(2.5)) }
        case .knit:
            let k = b.mark
            b.lathe([Vec2(0.222, 0.055), Vec2(0.236, 0.085), Vec2(0.228, 0.125), Vec2(0.218, 0.130), Vec2(0.205, 0.190), Vec2(0.150, 0.258), Vec2(0, 0.292)], segments: 30, p, t * .rotX(0.10))
            b.blend(from: k, f.trim) { q, n in let l = t.inverse.point(q); return l.y < 0.130 ? 1 : 0 }
            b.puff(Vec3(repeating: 0.052), 4, trim, t * .rotX(0.10) * .translation(Vec3(0, 0.315, 0))) { d in 1 + 0.10 * sin(d.x * 17) * sin(d.y * 19) }
        case .captain:
            b.lathe([Vec2(0.216, 0.070), Vec2(0.224, 0.100), Vec2(0.224, 0.150), Vec2(0.268, 0.215), Vec2(0.262, 0.242), Vec2(0, 0.262)], segments: 32, p, t * .rotX(0.10))
            b.ring(0.227, 0.012, segments: 30, sides: 6, Paint(Pal.brass, .metal), t * .rotX(0.10) * .translation(Vec3(0, 0.108, 0)))
            b.slab((0..<13).map { let a = Float($0) / 12 * .pi; return Vec2(cos(a) * 0.165, sin(a) * 0.105) }, depth: 0.014, bevel: 0.005, Paint(Pal.hex(0x1A1E2A), .leather), t * .rotX(0.10) * .translation(Vec3(0, 0.086, -0.182)) * .rotX(-.pi / 2 - 0.28))
            b.puff(Vec3(0.026, 0.034, 0.012), 3, Paint(Pal.brassLight, .metal), t * .rotX(0.10) * .translation(Vec3(0, 0.160, -0.232)))
        case .hood:
            b.puff(Vec3(0.238, 0.245, 0.232), 8, p, t * .translation(Vec3(0, 0.012, 0.020))) { d in lerp(0.80, 1, smoothstep01((d.z + 0.62 + max(d.y, 0) * 0.38) / 0.10)) }
            b.spike(Vec3(0, 0.15, 0.17), Vec3(0, 0.12, 0.37), 0.11, bend: Vec3(0, 0.05, 0), rings: 5, segments: 12, p, t)
        case .phones:
            b.limb([Vec3(-0.226, 0, 0), Vec3(-0.17, 0.20, 0), Vec3(0, 0.272, 0), Vec3(0.17, 0.20, 0), Vec3(0.226, 0, 0)], [0.017], steps: 14, segments: 7, Paint(Pal.hex(0x2A2E3A), .leather), t)
            for s in [Float(-1), 1] { b.cylinder(bottom: 0.066, top: 0.058, height: 0.048, segments: 20, Paint(f.hatColor, .leather), t * .translation(Vec3(0.200 * s, -0.008, 0)) * .rotZ(-.pi / 2 * s)); b.ring(0.036, 0.007, segments: 18, sides: 5, Paint(Pal.rune, .glow, emissive: 1.6), t * .translation(Vec3(0.250 * s, -0.008, 0)) * .rotZ(.pi / 2)) }
        case .peak:
            b.lathe([Vec2(0.220, 0.060), Vec2(0.226, 0.095), Vec2(0.216, 0.175), Vec2(0.150, 0.245), Vec2(0, 0.268)], segments: 30, p, t * .rotX(0.08))
            b.slab((0..<13).map { let a = Float($0) / 12 * .pi; return Vec2(cos(a) * 0.150, sin(a) * 0.155) }, depth: 0.014, bevel: 0.005, Paint(f.trim, .leather), t * .translation(Vec3(0, 0.082, -0.170)) * .rotX(-.pi / 2 - 0.12))
            b.softBox(Vec3(0.090, 0.050, 0.012), round: 0.005, Paint(Pal.cream, .glow, emissive: 0.5), t * .translation(Vec3(0, 0.142, -0.224)) * .rotX(-0.20))
        case .kerchief:
            b.puff(Vec3(0.226, 0.232, 0.222), 7, p, t * .translation(Vec3(0, 0.012, 0.010))) { d in lerp(0.84, 1, smoothstep01((d.y - lerp(0.42, -0.42, smoothstep01((d.z + 0.2) / 0.6))) / 0.08)) }
            for s in [Float(-1), 1] { b.blade(0.13, [0.016, 0.034, 0], curl: 0.5, p, t * .translation(Vec3(0.02 * s, -0.10, 0.200)) * .rotY(0.4 * s) * .rotX(2.3)) }
        case .baker:
            b.ring(0.206, 0.030, segments: 30, sides: 8, flat: 1.5, p, t * .translation(Vec3(0, 0.120, 0)) * .rotX(0.10))
            b.puff(Vec3(0.262, 0.130, 0.255), 6, p, t * .rotX(0.10) * .translation(Vec3(0.02, 0.225, 0.01))) { d in 1 + 0.045 * sin(atan2(d.x, d.z) * 9) * (1 - abs(d.y)) }
        }
    }

    /// What they are never seen without. `r` and `l` are the hands.
    private static func prop(_ b: inout MeshBuilder, _ f: Folk, _ r: Vec3, _ l: Vec3) {
        let wood = Paint(Pal.wood, .wood), steel = Paint(Pal.hex(0xAEB9C8), .metal), brass = Paint(Pal.brass, .metal), m = (r + l) * 0.5, trim = Paint(f.trim, .fabric), leather = Paint(Pal.hex(0x6A4630), .leather)
        func rod(_ a: Vec3, _ c: Vec3, _ w: Float, _ p: Paint) { b.limb([a, c], [w, w], steps: 1, segments: 8, p) }
        switch f.prop {
        case .none: break
        case .knitting:
            rod(l + Vec3(-0.05, -0.04, -0.04), l + Vec3(0.12, 0.13, -0.02), 0.006, wood); rod(r + Vec3(0.05, -0.04, -0.04), r + Vec3(-0.12, 0.13, -0.02), 0.006, wood)
            let k = b.mark
            b.softBox(Vec3(0.13, 0.19, 0.022), round: 0.010, cuts: 4, Paint(Pal.mustard, .fabric), .translation(m + Vec3(0, -0.075, -0.045)) * .rotX(0.12))
            b.blend(from: k, Pal.coral) { p, _ in sin(p.y * 95) > 0.2 ? 1 : 0 }
            b.puff(Vec3(repeating: 0.055), 4, Paint(Pal.mustard, .fabric), .translation(Vec3(-0.20, 0.50, -0.17))) { d in 1 + 0.04 * sin(d.x * 20 + d.y * 14) }
        case .stick: b.limb([r + Vec3(-0.02, -0.22, 0.02), r, r + Vec3(0.02, 0.26, -0.04), r + Vec3(0.07, 0.42, -0.06)], [0.016, 0.019, 0.014, 0.007], steps: 8, segments: 7, Paint(Pal.acorn, .bark)); b.blade(0.08, [0.006, 0.024, 0], curl: 0.4, Paint(Pal.leafLight, .foliage), .translation(r + Vec3(0.02, 0.27, -0.04)) * .rotZ(0.8))
        case .mallet: rod(r + Vec3(0, -0.22, 0), r + Vec3(0, 0.08, 0), 0.016, wood); b.cylinder(bottom: 0.062, top: 0.062, height: 0.16, segments: 16, Paint(Pal.woodLight, .wood), .translation(r + Vec3(0, -0.24, -0.08)) * .rotX(.pi / 2))
        case .flour: b.puff(Vec3(0.135, 0.175, 0.115), 6, Paint(Pal.hex(0xE7D9BC), .fabric), .translation(r + Vec3(0.055, -0.20, 0))) { d in 1 + 0.05 * sin(d.x * 9 + d.y * 7) - 0.35 * smoothstep01((d.y - 0.75) / 0.25) }; b.ring(0.045, 0.012, segments: 14, sides: 6, Paint(Pal.rope, .fabric), .translation(r + Vec3(0.05, -0.045, 0)))
        case .basket:
            let o = r + Vec3(0.055, -0.20, 0)
            b.lathe([Vec2(0, -0.055), Vec2(0.095, -0.050), Vec2(0.128, 0.06), Vec2(0.136, 0.075), Vec2(0.112, 0.065), Vec2(0.085, -0.03), Vec2(0, -0.035)], segments: 24, Paint(Pal.woodLight, .wood), .translation(o))
            b.limb([o + Vec3(0, 0.06, -0.125), o + Vec3(0, 0.17, -0.08), r, o + Vec3(0, 0.17, 0.08), o + Vec3(0, 0.06, 0.125)], [0.010], steps: 12, segments: 6, wood)
            for i in 0..<6 { let a = Float(i) * 1.05; b.puff(Vec3(repeating: 0.036), 3, Paint(i % 3 == 0 ? Pal.hex(0x7A3A78) : Pal.leaf, .foliage), .translation(o + Vec3(cos(a) * 0.055, 0.055, sin(a) * 0.055))) }
        case .pot: b.lathe([Vec2(0, -0.075), Vec2(0.055, -0.070), Vec2(0.098, 0.01), Vec2(0.070, 0.085), Vec2(0.080, 0.105), Vec2(0.060, 0.095), Vec2(0.075, 0.01), Vec2(0, -0.05)], segments: 26, Paint(Pal.hex(0xC56A42)), .translation(m + Vec3(0, 0.035, -0.05))); b.ring(0.093, 0.007, segments: 26, sides: 5, Paint(Pal.cream), .translation(m + Vec3(0, 0.055, -0.05)))
        case .pipe: rod(m + Vec3(0.02, -0.08, -0.07), m + Vec3(0, 0.235, 0.015), 0.013, Paint(Pal.hex(0xD9C27A), .wood)); for i in 0..<4 { b.ring(0.0135, 0.004, segments: 10, sides: 5, Paint(Pal.coral, .fabric), .translation(lerp(m + Vec3(0.02, -0.08, -0.07), m + Vec3(0, 0.235, 0.015), 0.15 + 0.2 * Float(i)))) }
        case .baby:
            let o = m + Vec3(0, 0.065, 0.020), t = T.translation(o) * .rotZ(1.15) * .rotX(0.25)
            b.puff(Vec3(0.088, 0.170, 0.085), 6, Paint(Pal.hex(0xF3E3BE), .fabric), t) { d in 1 + 0.03 * sin(d.y * 14 + d.x * 4) }
            b.puff(Vec3(0.066, 0.068, 0.062), 5, Paint(Pal.hex(0xF2C6A0), .skin), t * .translation(Vec3(0, 0.150, -0.035)))
            for s in [Float(-1), 1] { b.limb([Vec3(0.014 * s, 0.150, -0.098), Vec3(0.026 * s, 0.144, -0.096), Vec3(0.038 * s, 0.150, -0.088)], [0.003], steps: 4, segments: 5, Paint(Pal.hex(0x4A2A24)), t) }
            b.spike(Vec3(0, 0.205, -0.03), Vec3(0.015, 0.245, -0.045), 0.012, bend: Vec3(0.01, 0, 0), rings: 2, Paint(Pal.hex(0x6B4426), .hair), t)
        case .ladle: rod(r + Vec3(0, -0.06, 0.01), r + Vec3(0, 0.26, -0.06), 0.009, steel); b.lathe([Vec2(0, -0.035), Vec2(0.045, -0.015), Vec2(0.054, 0.012), Vec2(0.040, -0.005), Vec2(0, -0.022)], segments: 18, steel, .translation(r + Vec3(0, 0.27, -0.10)))
        case .parcel: b.softBox(Vec3(0.23, 0.17, 0.17), round: 0.014, Paint(Pal.hex(0xC79A62), .leather), .translation(m + Vec3(0, 0.04, -0.075))); for a in [Vec3(0.236, 0.016, 0.176), Vec3(0.016, 0.176, 0.176)] { b.softBox(a, round: 0.005, trim, .translation(m + Vec3(0, 0.04, -0.075))) }; b.puff(Vec3(0.022, 0.014, 0.022), 3, Paint(Pal.coral), .translation(m + Vec3(0, 0.130, -0.075)))
        case .microphone: rod(m + Vec3(0, -0.10, 0), m + Vec3(0, 0.10, -0.02), 0.014, Paint(Pal.hex(0x2A2E3A), .leather)); b.puff(Vec3(0.050, 0.062, 0.050), 5, steel, .translation(m + Vec3(0, 0.155, -0.03))); b.ring(0.050, 0.007, segments: 18, sides: 5, Paint(Pal.magenta, .glow, emissive: 1.4), .translation(m + Vec3(0, 0.145, -0.03)))
        case .spanner: rod(m + Vec3(0.12, -0.06, -0.03), m + Vec3(-0.10, 0.08, -0.03), 0.015, steel); b.ring(0.036, 0.015, segments: 6, sides: 6, steel, .translation(m + Vec3(-0.128, 0.098, -0.03)) * .rotX(.pi / 2)); b.ring(0.024, 0.010, segments: 12, sides: 6, steel, .translation(m + Vec3(0.142, -0.074, -0.03)) * .rotX(.pi / 2))
        case .brush: rod(r + Vec3(0, -0.13, 0.03), r + Vec3(0, 0.12, -0.05), 0.010, wood); b.spike(r + Vec3(0, 0.12, -0.05), r + Vec3(0, 0.22, -0.082), 0.024, rings: 3, segments: 9, Paint(Pal.hex(0xE9D9B4), .hair), tip: Pal.amber); b.lathe([Vec2(0, -0.06), Vec2(0.055, -0.058), Vec2(0.060, 0.045), Vec2(0.050, 0.040), Vec2(0, 0.036)], segments: 18, steel, .translation(l + Vec3(0, -0.10, 0)))
        case .rope: for i in 0..<4 { b.ring(0.112 + 0.004 * Float(i % 2), 0.014, segments: 24, sides: 6, Paint(Pal.rope, .fabric), .translation(Vec3(0.225 * f.wide, 0.50, 0.02 + Float(i) * 0.012 - 0.02)) * .rotZ(.pi / 2 - 0.1 + Float(i) * 0.04)) }; b.ring(0.032, 0.008, segments: 16, sides: 6, brass, .translation(Vec3(0.10, 0.585, -0.17)) * .rotX(.pi / 2))
        case .jar: b.add(daylightJar().mesh, .translation(m + Vec3(0, -0.055, -0.055)) * .scale(0.62))
        case .satchel: b.softBox(Vec3(0.085, 0.19, 0.24), round: 0.03, leather, .translation(Vec3(0.245, 0.46, 0.03))); b.softBox(Vec3(0.095, 0.10, 0.25), round: 0.03, Paint(Pal.hex(0x8A5E3E), .leather), .translation(Vec3(0.247, 0.51, 0.03))); b.limb([Vec3(0.23, 0.54, 0.02), Vec3(0.09, 0.78, -0.165), Vec3(-0.105, 0.95, -0.06), Vec3(-0.08, 0.95, 0.09), Vec3(0.08, 0.76, 0.17), Vec3(0.24, 0.54, 0.05)], [0.015], steps: 20, segments: 6, leather); for i in 0..<2 { b.softBox(Vec3(0.012, 0.09, 0.12), round: 0.004, Paint(Pal.cream), .translation(Vec3(0.232 + 0.022 * Float(i), 0.57, 0.02 + 0.03 * Float(i))) * .rotX(0.2)) }
        case .spyglass: for (i, w) in [Float(0.030), 0.025, 0.020].enumerated() { b.cylinder(bottom: w, top: w, height: 0.105, segments: 16, i == 1 ? leather : brass, .translation(m + Vec3(-0.14 + 0.10 * Float(i), 0.02 + 0.012 * Float(i), -0.035)) * .rotZ(-1.45)) }
        case .loaf: b.puff(Vec3(0.17, 0.068, 0.082), 6, Paint(Pal.hex(0xD08A44)), .translation(m + Vec3(0, 0.055, -0.07))) { d in 1 + 0.05 * sin(d.x * 16) * max(d.y, 0) }
        case .spoon: rod(r + Vec3(0, -0.08, 0.02), r + Vec3(0, 0.22, -0.05), 0.010, wood); b.puff(Vec3(0.036, 0.050, 0.014), 4, wood, .translation(r + Vec3(0, 0.26, -0.062)))
        case .needle: let k = b.mark; b.softBox(Vec3(0.34, 0.24, 0.014), round: 0.006, cuts: 4, Paint(Pal.cream, .fabric), .translation(m + Vec3(0, -0.09, -0.04))); b.warp(from: k) { p in p + Vec3(0, 0, 0.016 * sin(p.x * 26)) }; rod(r + Vec3(-0.01, 0.0, -0.05), r + Vec3(0.05, 0.13, -0.07), 0.004, steel)
        case .knot: b.limb([l + Vec3(-0.02, -0.16, 0), l, m + Vec3(0.03, 0.04, -0.03), m + Vec3(0, 0.09, -0.05), m + Vec3(-0.035, 0.03, -0.045), m + Vec3(0.02, -0.01, -0.02), r, r + Vec3(0.02, -0.18, 0)], [0.013], steps: 26, segments: 7, Paint(Pal.rope, .fabric))
        case .oilcan: b.lathe([Vec2(0, -0.075), Vec2(0.066, -0.070), Vec2(0.060, 0.01), Vec2(0.022, 0.060), Vec2(0, 0.065)], segments: 20, brass, .translation(r + Vec3(0.03, -0.07, 0))); b.limb([r + Vec3(0.03, -0.02, 0), r + Vec3(0.06, 0.06, -0.08), r + Vec3(0.06, 0.07, -0.17)], [0.010, 0.005], steps: 6, segments: 6, brass)
        }
    }
}
