import Foundation
import simd

/// Daka's joints. In the bind pose every joint is upright and unturned, so a bone is `move to here * turn * move back from the bind position`.
/// R is his right hand side, +X in the bind pose; he faces -Z. Shoulder, elbow, seat and knee are halfway joints: they turn half as far as the joint they sit on, so sleeves and trousers keep their girth in a deep bend.
nonisolated enum HeroJoint: Int, CaseIterable {
    case hips, spine, ribs, chest, neck, head, jaw, eyeR, eyeL
    case collarR, shoulderR, armR, elbowR, foreR, twistR, handR, fingersR                    // then 14 more: index, middle, ring, little finger, thumb, three joints each
    case collarL = 31, shoulderL, armL, elbowL, foreL, twistL, handL, fingersL
    case seatR = 53, thighR, kneeR, shinR, footR, toesR
    case seatL, thighL, kneeL, shinL, footL, toesL
    case staff, lantern, hatMid, hatTip, hairBack, hairR, hairL, hairFront, satchel
    case skirt                                                 // 8 directions, then the 8 below them
    static let skirtSides = 8, scarfLinks = 12, fingerJoints = 15
    static let scarfStart = skirt.rawValue + 2 * skirtSides
    static let count = scarfStart + scarfLinks
    /// The arm of one side: 0 collar bone, 1 shoulder, 2 upper arm, 3 elbow, 4 forearm, 5 its lower half, 6 hand, 7... fingers.
    static func arm(_ s: Float, _ part: Int) -> Int { (s > 0 ? collarR : collarL).rawValue + part }
    static func finger(_ s: Float, _ finger: Int, _ joint: Int) -> Int { arm(s, 7 + finger * 3 + joint) }
    /// The leg of one side: 0 seat, 1 thigh, 2 knee, 3 shin, 4 foot, 5 toes.
    static func leg(_ s: Float, _ part: Int) -> Int { (s > 0 ? seatR : seatL).rawValue + part }
}

/// Where everything is before he moves. Metres; he is 1.60 m tall without hair and hat.
nonisolated enum HeroBind {
    static let hips = Vec3(0, 0.845, 0.004), spine = Vec3(0, 0.925, 0.004), ribs = Vec3(0, 1.015, 0.006), chest = Vec3(0, 1.105, 0.010), neck = Vec3(0, 1.272, 0.018), head = Vec3(0, 1.352, 0.012)
    static let skull = Vec3(0, 1.460, 0), jaw = Vec3(0, 1.418, 0.004)
    static let collar = Vec3(0.022, 1.228, -0.030), shoulder = Vec3(0.146, 1.218, 0.008), armLine = Vec3(0.72, -0.694, 0).unit, upper: Float = 0.268, fore: Float = 0.236
    /// From the wrist to the middle of what the closed hand holds: along the hand, and out of the palm.
    static let hold = Vec2(0.074, 0.031)
    static let hip = Vec3(0.078, 0.815, 0.004), knee = Vec3(0.083, 0.450, -0.006), ankle = Vec3(0.086, 0.088, 0.012), toes = Vec3(0.091, 0.030, -0.092)
    static let thigh = simd_distance(hip, knee), shin = simd_distance(knee, ankle)
    /// The Lantern Key: its grip, the end of its bow and the middle of its flame, both measured from the grip.
    static let staff = Vec3(0.75, 1.12, 0), staffFoot: Float = -0.80, flame = Vec3(0, 0.455, 0)
    /// Which way its teeth point, turned towards his right so that they show from the front and from behind, and the way across them.
    static let bitTurn: Float = 0.85, bitOut = Vec3(sin(bitTurn), 0, -cos(bitTurn)), bitSide = Vec3(cos(bitTurn), 0, sin(bitTurn))
    static let satchel = Vec3(-0.165, 0.86, 0.055)
    static let eye = skull + Vec3(0.0345, -0.0070, -0.0650), eyeRadius: Float = 0.0222
    static let hatMid = Vec3(0, 1.72, 0.045), hatTip = Vec3(0, 1.85, 0.085)
    static let hairBack = skull + Vec3(0, -0.01, 0.095), hairR = skull + Vec3(0.085, 0, 0.01), hairFront = skull + Vec3(0, 0.105, -0.070)
    static let scarf = Vec3(-0.040, 1.262, 0.088), scarfLink: Float = 0.082
    static func side(_ p: Vec3, _ s: Float) -> Vec3 { Vec3(p.x * s, p.y, p.z) }
    static func elbow(_ s: Float) -> Vec3 { side(shoulder + armLine * upper, s) }
    static func wrist(_ s: Float) -> Vec3 { side(shoulder + armLine * (upper + fore), s) }
    /// Directions of an arm: along it, and out of the palm.
    static func arm(_ s: Float) -> (along: Vec3, palm: Vec3) { (side(armLine, s), Vec3(armLine.y * s, -armLine.x, 0)) }
    static func grip(_ s: Float) -> Vec3 { let a = arm(s); return wrist(s) + a.along * hold.x + a.palm * hold.y }

    /// Fingers: where the knuckle sits (along the hand, towards the little finger, out of the palm), which way it points, the length of its three parts and how thick it is.
    struct Finger { var root: Vec3, way: Vec3, long: Vec3, thick: Vec3 }
    static let fingers = [
        Finger(root: Vec3(0.0860, -0.0285, 0.001), way: Vec3(1, -0.09, 0.03), long: Vec3(0.0400, 0.0245, 0.0205), thick: Vec3(0.0094, 0.0082, 0.0068)),
        Finger(root: Vec3(0.0900, -0.0093, 0.000), way: Vec3(1, -0.02, 0.03), long: Vec3(0.0440, 0.0270, 0.0215), thick: Vec3(0.0097, 0.0084, 0.0070)),
        Finger(root: Vec3(0.0855, 0.0100, 0.001), way: Vec3(1, 0.05, 0.03), long: Vec3(0.0410, 0.0250, 0.0205), thick: Vec3(0.0092, 0.0080, 0.0067)),
        Finger(root: Vec3(0.0770, 0.0275, 0.003), way: Vec3(1, 0.13, 0.04), long: Vec3(0.0325, 0.0195, 0.0185), thick: Vec3(0.0083, 0.0072, 0.0061)),
        Finger(root: Vec3(0.0220, -0.0230, 0.008), way: Vec3(0.66, -0.68, 0.34), long: Vec3(0.0400, 0.0310, 0.0250), thick: Vec3(0.0125, 0.0104, 0.0086))]
    /// A point or direction of the hand's own space (along, across, out of the palm) in the bind pose.
    static func inHand(_ v: Vec3, _ s: Float) -> Vec3 { let a = arm(s); return a.along * v.x + Vec3(0, 0, v.y) + a.palm * v.z }
    static func fingerJoint(_ s: Float, _ f: Int, _ j: Int) -> Vec3 {
        let q = fingers[f], w = q.way.unit; return wrist(s) + inHand(q.root + w * (j == 0 ? 0 : j == 1 ? q.long.x : j == 2 ? q.long.x + q.long.y : q.long.x + q.long.y + q.long.z), s)
    }

    /// The hanging cloth: for each of the 8 directions where it starts, where it bends and where it ends.
    static func skirt(_ cut: Cut) -> [[Vec3]] {
        (0..<HeroJoint.skirtSides).map { i in
            let a = Float(i) / Float(HeroJoint.skirtSides)
            return cut == .poncho ? [Drape.cape(a, 0.30), Drape.cape(a, 0.64), Drape.cape(a, 1)] : [Drape.skirt(cut, a, 0), Drape.skirt(cut, a, 0.48), Drape.skirt(cut, a, 1)]
        }
    }
    static func positions(_ cut: Cut) -> [Vec3] {
        var p = [Vec3](repeating: .zero, count: HeroJoint.count)
        func set(_ j: HeroJoint, _ v: Vec3) { p[j.rawValue] = v }
        set(.hips, hips); set(.spine, spine); set(.ribs, ribs); set(.chest, chest); set(.neck, neck); set(.head, head); set(.jaw, jaw); set(.eyeR, eye); set(.eyeL, side(eye, -1))
        for s in [Float(1), -1] {
            for (i, q) in [side(collar, s), side(shoulder, s), side(shoulder, s), elbow(s), elbow(s), (elbow(s) + wrist(s)) * 0.5, wrist(s)].enumerated() { p[HeroJoint.arm(s, i)] = q }
            for f in 0..<5 { for j in 0..<3 { p[HeroJoint.finger(s, f, j)] = fingerJoint(s, f, j) } }
            for (i, q) in [hip, hip, knee, knee, ankle, toes].enumerated() { p[HeroJoint.leg(s, i)] = side(q, s) }
        }
        set(.staff, staff); set(.lantern, staff + flame); set(.hatMid, hatMid); set(.hatTip, hatTip); set(.satchel, satchel)
        set(.hairBack, hairBack); set(.hairR, hairR); set(.hairL, side(hairR, -1)); set(.hairFront, hairFront)
        for (i, d) in skirt(cut).enumerated() { p[HeroJoint.skirt.rawValue + i] = d[0]; p[HeroJoint.skirt.rawValue + i + HeroJoint.skirtSides] = d[1] }
        for i in 0..<HeroJoint.scarfLinks { p[HeroJoint.scarfStart + i] = scarf + Vec3(0, 0, Float(i) * scarfLink) }
        return p
    }
}

/// A smooth curve through a few points, for outlines.
nonisolated struct HeroCurve {
    private let x, y, m: [Float]
    init(_ rows: [(Float, Float)]) {
        x = rows.map(\.0); y = rows.map(\.1); let n = rows.count, a = x, b = y
        m = (0..<n).map { i in
            guard i > 0, i < n - 1 else { let j = i == 0 ? 0 : n - 2; return (b[j + 1] - b[j]) / (a[j + 1] - a[j]) }
            let p = (b[i] - b[i - 1]) / (a[i] - a[i - 1]), q = (b[i + 1] - b[i]) / (a[i + 1] - a[i]); return p * q <= 0 ? 0 : 2 * p * q / (p + q) * 0.5 + (p + q) * 0.25
        }
    }
    func callAsFunction(_ t: Float) -> Float {
        let n = x.count; if t <= x[0] { return y[0] }; if t >= x[n - 1] { return y[n - 1] }
        var i = 0; while x[i + 1] < t { i += 1 }
        let h = x[i + 1] - x[i], u = (t - x[i]) / h, u2 = u * u, u3 = u2 * u
        return y[i] * (2 * u3 - 3 * u2 + 1) + m[i] * h * (u3 - 2 * u2 + u) + y[i + 1] * (3 * u2 - 2 * u3) + m[i + 1] * h * (u3 - u2)
    }
}

/// The curves of his figure and the clothes that hang on it. `a` runs once around him, 0 at the front, 0.25 at his right; `v` from top to hem.
nonisolated enum Drape {
    static func around(_ a: Float) -> Vec2 { Vec2(sin(a * 2 * .pi), -cos(a * 2 * .pi)) }
    /// Distance round the circle, 0...0.5.
    static func apart(_ a: Float, _ b: Float) -> Float { let d = abs(a - b).truncatingRemainder(dividingBy: 1); return min(d, 1 - d) }
    static func bump(_ x: Float, _ size: Float) -> Float { let q = x / size; return q * q > 12 ? 0 : exp(-q * q) }

    // His trunk: half width, depth to the front and to the back, at a height.
    static let wide = HeroCurve([(0.74, 0.134), (0.80, 0.143), (0.84, 0.145), (0.88, 0.137), (0.92, 0.125), (0.96, 0.117), (1.00, 0.119), (1.05, 0.128), (1.10, 0.138), (1.15, 0.145), (1.185, 0.147), (1.210, 0.144), (1.230, 0.123), (1.246, 0.094), (1.260, 0.070), (1.275, 0.057), (1.30, 0.050), (1.36, 0.048)])
    static let front = HeroCurve([(0.74, 0.088), (0.80, 0.094), (0.84, 0.093), (0.88, 0.090), (0.92, 0.087), (0.96, 0.085), (1.00, 0.086), (1.05, 0.094), (1.10, 0.101), (1.14, 0.102), (1.18, 0.092), (1.212, 0.076), (1.235, 0.062), (1.255, 0.052), (1.275, 0.046), (1.30, 0.044), (1.36, 0.044)])
    static let rear = HeroCurve([(0.74, 0.094), (0.79, 0.112), (0.83, 0.114), (0.87, 0.102), (0.92, 0.084), (0.96, 0.077), (1.00, 0.081), (1.05, 0.092), (1.10, 0.101), (1.15, 0.106), (1.185, 0.103), (1.212, 0.094), (1.235, 0.082), (1.255, 0.070), (1.275, 0.062), (1.30, 0.056), (1.36, 0.052)])
    static func trunk(_ a: Float, _ y: Float, _ out: Float) -> Vec3 {
        let d = around(a), w = wide(y) + out, z = (d.y < 0 ? front(y) : rear(y)) + out, n: Float = y > 1.23 ? 2 : lerp(2.4, 2, smoothstep01((y - 1.18) / 0.05))
        var r = powf(powf(abs(d.x) / w, n) + powf(abs(d.y) / z, n), -1 / n)
        r += 0.006 * bump(apart(a, 0.40), 0.05) * bump(y - 1.13, 0.05) + 0.006 * bump(apart(a, 0.60), 0.05) * bump(y - 1.13, 0.05)                    // shoulder blades
        r += 0.005 * (bump(apart(a, 0.09), 0.055) + bump(apart(a, 0.91), 0.055)) * bump(y - 1.12, 0.035) - 0.004 * bump(apart(a, 0.5), 0.022) * bump(y - 1.04, 0.10)      // breast and spine
        return Vec3(d.x * r, y, d.y * r + 0.004)
    }
    /// How high the neckline of a garment is round the neck: lower in front.
    static func neckline(_ a: Float, front: Float, back: Float) -> Float { lerp(back, front, 0.5 + 0.5 * cos(a * 2 * .pi)) }

    /// The short travelling cape: over the shoulders, open in front, down to the small of the back.
    static func cape(_ a: Float, _ v: Float) -> Vec3 {
        let d = around(a), side = d.x * d.x, u = clamp(v, 0, 1), ahead = smoothstep01(-d.y * 1.5 - 0.1)
        let r = lerp(lerp(capeBack(u), capeFront(u), ahead), capeSide(u), side), y = lerp(lerp(capeBackY(u), capeFrontY(u), ahead), capeSideY(u), side)
        return Vec3(d.x * r, y, d.y * r * 0.96 + 0.010)
    }
    private static let capeSide = HeroCurve([(0, 0.066), (0.16, 0.112), (0.32, 0.168), (0.46, 0.206), (0.64, 0.224), (1, 0.238)]), capeSideY = HeroCurve([(0, 1.290), (0.16, 1.284), (0.32, 1.264), (0.46, 1.228), (0.64, 1.160), (1, 1.030)])
    private static let capeBack = HeroCurve([(0, 0.072), (0.16, 0.102), (0.32, 0.122), (0.46, 0.133), (0.64, 0.144), (1, 0.164)]), capeBackY = HeroCurve([(0, 1.276), (0.16, 1.244), (0.32, 1.196), (0.46, 1.140), (0.64, 1.060), (1, 0.895)])
    private static let capeFront = HeroCurve([(0, 0.058), (0.16, 0.086), (0.32, 0.108), (0.46, 0.120), (0.64, 0.128), (1, 0.138)]), capeFrontY = HeroCurve([(0, 1.262), (0.16, 1.232), (0.32, 1.194), (0.46, 1.152), (0.64, 1.094), (1, 0.985)])

    /// Coat tails and tunic skirt, from the waist down.
    static func waist(_ cut: Cut) -> Float { 0.905 }
    static func long(_ cut: Cut) -> Float { cut == .coat ? 0.400 : 0.195 }
    static func skirt(_ cut: Cut, _ a: Float, _ v: Float) -> Vec3 {
        let d = around(a), y = waist(cut) - long(cut) * v - (cut == .coat ? 0.030 : 0.012) * v * (0.5 + 0.5 * d.y), k = min(v * long(cut) / 0.10, 1)
        let hip = trunk(a, lerp(0.905, 0.835, k), 0.010), flare = (cut == .coat ? 0.050 : 0.030) * powf(v, 1.1), q = Vec2(hip.x, hip.z - 0.004); let r = simd_length(q)
        return Vec3(q.x / r * (r + flare), y, q.y / r * (r + flare) + 0.004)
    }
}

/// A growing skinned mesh. Everything on Daka is made of `sheet`s: grids bent by a function, painted and bound as they are laid down.
nonisolated struct HeroSculpt {
    typealias Paint = MeshBuilder.Paint
    var out = SkinnedMesh()
    /// 1 close up, less further away: scales every grid.
    let detail: Float
    var fine: Bool { detail > 0.8 }
    var close: Bool { detail > 0.45 }
    /// Only the face keeps how far each `FaceMove` carries its points.
    let faced: Bool
    init(detail: Float, faced: Bool = false) {
        self.detail = detail; self.faced = faced; out.mesh.vertices.reserveCapacity(40_000); out.skin.reserveCapacity(40_000); out.mesh.indices.reserveCapacity(180_000); if faced { out.moves = .init(repeating: [], count: FaceMove.count) }
    }

    static func on(_ j: HeroJoint) -> SkinVertex { SkinVertex(joints: SIMD4(UInt8(j.rawValue), 0, 0, 0), weights: Vec4(1, 0, 0, 0)) }
    static func on(_ a: Int, _ b: Int, _ t: Float) -> SkinVertex { SkinVertex(joints: SIMD4(UInt8(a), UInt8(b), 0, 0), weights: Vec4(1 - t, t, 0, 0)) }
    static func on(_ a: HeroJoint, _ b: HeroJoint, _ t: Float) -> SkinVertex { on(a.rawValue, b.rawValue, clamp(t, 0, 1)) }
    /// Along a chain of joints: each stop is a place and the joint that owns it.
    static func chain(_ stops: [(Float, Int)], _ x: Float) -> SkinVertex {
        guard let i = stops.firstIndex(where: { $0.0 > x }) else { let j = stops[stops.count - 1].1; return on(j, j, 0) }
        return i == 0 ? on(stops[0].1, stops[0].1, 0) : on(stops[i - 1].1, stops[i].1, smoothstep01((x - stops[i - 1].0) / (stops[i].0 - stops[i - 1].0)))
    }
    /// Two bindings blended; the four strongest joints stay.
    static func mix(_ a: SkinVertex, _ b: SkinVertex, _ t: Float) -> SkinVertex {
        if t <= 0 { return a }; if t >= 1 { return b }
        var all: [(UInt8, Float)] = []; all.reserveCapacity(8)
        for (k, w) in [(a, 1 - t), (b, t)] { for i in 0..<4 where k.weights[i] > 0 { if let j = all.firstIndex(where: { $0.0 == k.joints[i] }) { all[j].1 += k.weights[i] * w } else { all.append((k.joints[i], k.weights[i] * w)) } } }
        all.sort { $0.1 > $1.1 }; var r = SkinVertex(joints: SIMD4(repeating: all[0].0), weights: .zero); for i in 0..<min(4, all.count) { r.joints[i] = all[i].0; r.weights[i] = all[i].1 }
        r.weights /= r.weights.sum(); return r
    }
    private static let spine: [(Float, Int)] = [(0.855, .hips), (0.925, .spine), (1.005, .ribs), (1.085, .chest), (1.240, .chest), (1.290, .neck), (1.335, .neck), (1.372, .head)].map { (a: Float, b: HeroJoint) in (a, b.rawValue) }
    /// The trunk, softly from hips to head; the tops of the shoulders go with the collar bones and a little with the arms.
    static func trunk(_ p: Vec3) -> SkinVertex {
        var k = chain(spine, p.y); let x = abs(p.x), c = smoothstep01((x - 0.045) / 0.085) * smoothstep01((p.y - 1.085) / 0.09) * (1 - smoothstep01((p.y - 1.262) / 0.02)), s: Float = p.x < 0 ? -1 : 1
        guard c > 0.002 else { return k }
        let h = smoothstep01((x - 0.100) / 0.070) * smoothstep01((p.y - 1.10) / 0.07) * 0.62
        k.joints.z = UInt8(HeroJoint.arm(s, 0)); k.joints.w = UInt8(HeroJoint.arm(s, 1)); k.weights = Vec4(k.weights.x * (1 - c), k.weights.y * (1 - c), c * (1 - h), c * h); return k
    }
    private static let armR = armStops(1), armL = armStops(-1)
    private static func armStops(_ s: Float) -> [(Float, Int)] {
        let e = HeroBind.upper, w = e + HeroBind.fore
        return [(-0.045, 0), (0.004, 1), (0.058, 2), (e - 0.042, 2), (e, 3), (e + 0.042, 4), (e + 0.085, 4), (e + 0.150, 5), (w - 0.030, 5), (w + 0.010, 6)].map { (a: Float, b: Int) in (a, HeroJoint.arm(s, b)) }
    }
    /// An arm, `t` metres from the shoulder towards the hand.
    static func bindArm(_ s: Float, _ t: Float) -> SkinVertex { chain(s > 0 ? armR : armL, t) }
    private static let legR = legStops(1), legL = legStops(-1)
    private static func legStops(_ s: Float) -> [(Float, Int)] { [(0.066, 4), (0.132, 3), (0.402, 3), (0.450, 2), (0.498, 1), (0.735, 1), (0.812, 0)].map { (a: Float, b: Int) in (a, HeroJoint.leg(s, b)) } + [(0.885, HeroJoint.hips.rawValue)] }
    /// A leg, by height.
    static func bindLeg(_ s: Float, _ y: Float) -> SkinVertex { chain(s > 0 ? legR : legL, y) }

    /// `u` runs across the columns and `v` along the rows, both 0...1. With `loop` the last column meets the first. Two rows at the same place make a hard edge.
    /// Outward is away from the middle of each row, or along `facing`; `inside` turns it round.
    mutating func sheet(_ columns: Int, _ rows: Int, loop: Bool = true, facing: Vec3? = nil, inside: Bool = false, exact: Bool = false, keep: ((Vec3) -> Bool)? = nil, normal: ((_ p: Vec3, _ v: Float, _ own: Vec3) -> Vec3)? = nil,
                        paint: (Float, Float, Vec3) -> Paint, bind: (Vec3, Float, Float) -> SkinVertex, morph: ((Vec3, Float, Float, FaceMove) -> Vec3)? = nil, shape: (Float, Float) -> Vec3) {
        let nc = exact ? columns : max(loop ? 4 : 1, Int((Float(columns) * detail).rounded())), nr = exact ? rows : max(1, Int((Float(rows) * detail).rounded())), w = nc + 1, base = out.mesh.vertices.count
        var p = [Vec3](); p.reserveCapacity(w * (nr + 1))
        for r in 0...nr { for c in 0...nc { p.append(loop && c == nc ? p[r * w] : shape(Float(c) / Float(nc), Float(r) / Float(nr))) } }
        var n = [Vec3](repeating: .zero, count: p.count), sense: Float = 0
        for r in 0..<nr {
            var middle = Vec3.zero; if facing == nil { for c in 0..<nc { middle += p[r * w + c] + p[(r + 1) * w + c] }; middle /= Float(nc * 2) }
            for c in 0..<nc {
                let a = r * w + c, b = a + 1, d = a + w, e = d + 1
                let f = simd_cross(p[e] - p[a], p[d] - p[b])
                n[a] += f; n[b] += f; n[d] += f; n[e] += f
                sense += simd_dot(f, facing ?? (p[a] + p[e]) * 0.5 - middle)
            }
        }
        for r in 0...nr {
            if loop { let s = n[r * w] + n[r * w + nc]; n[r * w] = s; n[r * w + nc] = s }
            if simd_distance_squared(p[r * w], p[r * w + nc / 2]) < 1e-10, simd_distance_squared(p[r * w], p[r * w + nc / 3]) < 1e-10 {        // a pole
                var s = Vec3.zero; for c in 0..<nc { s += n[r * w + c] }; for c in 0...nc { n[r * w + c] = s }
            }
        }
        let turn: Float = (sense < 0) != inside ? -1 : 1
        for r in 0...nr { for c in 0...nc {
            let i = r * w + c, u = Float(c) / Float(nc), v = Float(r) / Float(nr), look = paint(u, v, p[i]), own = simd_length(n[i]) < 1e-16 ? Vec3.up : simd_normalize(n[i] * 1e6) * turn
            out.mesh.vertices.append(MeshBuilder.vertex(p[i], normal?(p[i], v, own) ?? own, look)); out.skin.append(bind(p[i], u, v))
            if faced { for m in FaceMove.allCases { out.moves[m.rawValue].append(morph?(p[i], u, v, m) ?? .zero) } }
        } }
        for r in 0..<nr { for c in 0..<nc {
            let a = r * w + c, b = a + 1, d = a + w, e = d + 1
            for t in [(a, d, b), (b, d, e)] {
                let x = p[t.0], y = p[t.1], z = p[t.2]
                if simd_length_squared(simd_cross(y - x, z - x)) < 1e-14 { continue }
                if let keep, !keep((x + y + z) / 3) { continue }
                out.mesh.indices += [UInt32(base + t.0), UInt32(base + t.1), UInt32(base + t.2)]
            }
        } }
    }

    // MARK: Shorthands

    /// A round or flattened bar along a curve; `flat` squeezes it along the direction nearest to `side`.
    mutating func bar(_ points: [Vec3], _ radii: [Float], sides: Int = 8, steps: Int = 8, flat: Float = 1, side: Vec3 = Vec3(0, 0, 1), exact: Bool = false, _ paint: (Float, Float, Vec3) -> Paint, _ bind: (Vec3, Float, Float) -> SkinVertex,
                      morph: ((Vec3, Float, Float, FaceMove) -> Vec3)? = nil) {
        let last = Float(points.count - 1)
        func at(_ v: Float) -> Vec3 { HeroSculpt.spline(points, v) }
        sheet(sides, steps, exact: exact, paint: paint, bind: bind, morph: morph) { u, v in
            let d = (at(min(v + 0.02, 1)) - at(max(v - 0.02, 0))).unit, k = (side - d * simd_dot(side, d)).unit, x = simd_cross(d, k), a = u * 2 * .pi
            let f = v * Float(radii.count - 1), i = min(Int(f), radii.count - 2), r = lerp(radii[i], radii[i + 1], smoothstep01(f - Float(i)))
            return at(v) + (x * cos(a) + k * sin(a) * flat) * r * (last > 0 ? 1 : 0)
        }
    }
    mutating func bar(_ points: [Vec3], _ radii: [Float], sides: Int = 8, steps: Int = 8, flat: Float = 1, side: Vec3 = Vec3(0, 0, 1), exact: Bool = false, _ paint: Paint, _ bind: SkinVertex) {
        bar(points, radii, sides: sides, steps: steps, flat: flat, side: side, exact: exact, { _, _, _ in paint }, { _, _, _ in bind })
    }
    /// An egg, or anything near it: `pull` moves its points.
    mutating func ball(_ c: Vec3, _ r: Vec3, _ t: simd_float4x4 = .identity, columns: Int = 12, rows: Int = 8, _ paint: Paint, _ bind: SkinVertex, pull: ((Vec3) -> Vec3)? = nil) {
        sheet(columns, rows, paint: { _, _, _ in paint }, bind: { _, _, _ in bind }) { u, v in
            let a = u * 2 * .pi, b = (v - 0.5) * .pi; var q = Vec3(cos(b) * cos(a), sin(b), cos(b) * sin(a)); if let pull { q = pull(q) }
            return c + t.direction(q * r)
        }
    }
    /// Turned on a lathe round the +Y axis of `t`: (radius, height) from one end to the other.
    mutating func turned(_ profile: [Vec2], _ t: simd_float4x4, columns: Int = 14, _ paint: (Float, Float, Vec3) -> Paint, _ bind: SkinVertex, wave: ((Float, Float) -> Float)? = nil) {
        sheet(max(5, Int(Float(columns) * detail)), profile.count - 1, exact: true, paint: paint, bind: { _, _, _ in bind }) { u, v in
            let q = profile[Int((v * Float(profile.count - 1)).rounded())], a = u * 2 * .pi, r = q.x * (wave?(u, v) ?? 1)
            return t.point(Vec3(cos(a) * r, q.y, sin(a) * r))
        }
    }
    mutating func turned(_ profile: [Vec2], _ t: simd_float4x4, columns: Int = 14, _ paint: Paint, _ bind: SkinVertex) { turned(profile, t, columns: columns, { _, _, _ in paint }, bind) }
    /// A closed band: `path` gives its middle line, once around.
    mutating func band(_ radius: Float, flat: Float = 1, columns: Int = 28, sides: Int = 6, _ paint: (Float, Float, Vec3) -> Paint, _ bind: (Vec3, Float, Float) -> SkinVertex, path: (Float) -> Vec3) {
        sheet(columns, sides, inside: false, paint: paint, bind: bind) { u, v in
            let p = path(u), d = (path(u + 0.01) - path(u - 0.01)).unit, y = (Vec3.up - d * d.y).unit, x = simd_cross(d, y), a = v * 2 * .pi
            return p + (x * cos(a) * flat + y * sin(a)) * radius
        }
    }
    /// A piece of cloth or leather with thickness: its open edges are turned in. `shape` gets how far a point lies below the outside.
    mutating func panel(_ columns: Int, _ rows: Int, loop: Bool = false, sides: Bool = true, top: Bool = true, hem: Bool = true, thick: Float = 0.0045, tuck: Vec2 = Vec2(0.03, 0.03), facing: Vec3? = nil, paint: (Float, Float, Vec3) -> Paint, bind: (Vec3, Float, Float) -> SkinVertex, shape: (Float, Float, Float) -> Vec3) {
        func edge(_ n: Int, _ lo: Bool, _ hi: Bool, _ t: Float) -> [Vec2] {                     // place, depth
            let inner = max(1, Int((Float(n) * detail).rounded())), fold: [Vec2] = close ? [Vec2(t, thick * 1.1), Vec2(0, thick), Vec2(0, thick * 0.35)] : [Vec2(0, thick)]
            return (lo ? fold : []) + (0...inner).map { Vec2(lerp(lo ? min(t * 0.16, 0.01) : 0, hi ? 1 - min(t * 0.16, 0.01) : 1, Float($0) / Float(inner)), 0) } + (hi ? fold.reversed().map { Vec2(1 - $0.x, $0.y) } : [])
        }
        let c = loop ? edge(columns, false, false, 0) : edge(columns, sides, sides, tuck.x), r = edge(rows, top, hem, tuck.y), nc = c.count - 1, nr = r.count - 1
        func at(_ u: Float, _ v: Float) -> (Vec2, Vec2) { (c[Int((u * Float(nc)).rounded())], r[Int((v * Float(nr)).rounded())]) }
        sheet(nc, nr, loop: loop, facing: facing, exact: true, paint: { u, v, p in let (a, b) = at(u, v); return paint(a.x, b.x, p) }, bind: { p, u, v in let (a, b) = at(u, v); return bind(p, a.x, b.x) }) { u, v in let (a, b) = at(u, v); return shape(a.x, b.x, max(a.y, b.y)) }
    }
    /// A small button, bead or stud facing along `n`.
    mutating func stud(_ p: Vec3, _ n: Vec3, _ r: Float, height: Float = 0.5, _ paint: Paint, _ bind: SkinVertex, columns: Int = 10) {
        turned([Vec2(r, -r * 0.3), Vec2(r, r * height * 0.4), Vec2(r * 0.72, r * height), Vec2(0, r * height * 1.15)], .translation(p) * .alignUp(n.unit), columns: columns, paint, bind)
    }
    /// Little raised stitches along a line.
    mutating func stitches(_ points: [Vec3], count: Int, out n: Vec3, size: Float = 0.0055, _ paint: Paint, _ bind: (Vec3) -> SkinVertex) {
        guard fine else { return }
        for i in 0..<count {
            let a = Self.spline(points, (Float(i) + 0.22) / Float(count)), b = Self.spline(points, (Float(i) + 0.78) / Float(count)), k = bind(a)
            bar([a, (a + b) * 0.5 + n * size * 0.35, b], [size * 0.16, size * 0.3, size * 0.16], sides: 4, steps: 2, exact: true, paint, k)
        }
    }

    static func spline(_ p: [Vec3], _ t: Float) -> Vec3 {
        guard p.count > 1 else { return p.first ?? .zero }
        let f = clamp(t, 0, 1) * Float(p.count - 1), i = min(Int(f), p.count - 2), u = f - Float(i), a = p[max(i - 1, 0)], b = p[i], c = p[i + 1], d = p[min(i + 2, p.count - 1)]
        let q = (c - a) * u + (a * 2 - b * 5 + c * 4 - d) * (u * u)
        return b + (q + (b * 3 - a - c * 3 + d) * (u * u * u)) * 0.5
    }
}

/// What the outfit means in paint.
nonisolated struct HeroPalette {
    typealias Paint = MeshBuilder.Paint
    let cloth, clothDark, trim, lining, shirt, trousers: Vec3
    let skin, blush, lip, iris, irisDeep, hair, hairDeep, hairLight: Vec3
    let scarf, scarfDeep, scarfLight, flame: Vec3
    let boot = Pal.hex(0x6E4A32), bootDark = Pal.hex(0x3F2A1E), glove = Pal.hex(0x7C583C), strap = Pal.hex(0x553827), patch = Pal.hex(0x80603F), wrap = Pal.hex(0xC4B391), brass = Pal.hex(0xC79C52), brassDark = Pal.hex(0x86622F), thread = Pal.hex(0xDCCCA8), sole = Pal.hex(0x4C3B2E)

    init(_ o: Outfit) {
        let h = Pal.hex
        (cloth, clothDark, trim, lining, shirt, trousers) = switch o.dye {
        case .lagoon: (h(0x46707A), h(0x2A4853), h(0xD8C8A2), h(0xA4654C), h(0xE3D8C1), h(0x6E5C49))
        case .berry: (h(0x84414F), h(0x4F2634), h(0xD9C3A6), h(0x5A7A74), h(0xE4D6C4), h(0x4C4853))
        case .moss: (h(0x6A784B), h(0x404C31), h(0xD5C48F), h(0x9E6243), h(0xE1D7BE), h(0x5C4B3B))
        case .dusk: (h(0x5A5880), h(0x373553), h(0xC4B9D3), h(0xA6705E), h(0xDAD3DE), h(0x40404F))
        case .marigold: (h(0xBC8A42), h(0x82592C), h(0xE8DBB9), h(0x406D72), h(0xE6DBC4), h(0x554B58))
        case .frost: (h(0xB2C4CE), h(0x7990A0), h(0xE8ECED), h(0x55798F), h(0xE6E9EA), h(0x586178))
        case .ember: (h(0x9F4834), h(0x622A24), h(0xD9AE6C), h(0x46363F), h(0xE2D2BC), h(0x44363B))
        }
        (skin, blush, lip) = switch o.skin {
        case .porcelain: (h(0xF7DDCD), h(0xEE9A8E), h(0xD9807A))
        case .peach: (h(0xE8B893), h(0xD67C64), h(0xBC6A5C))
        case .honey: (h(0xDDA273), h(0xCC6F4C), h(0xB05A46))
        case .bronze: (h(0xB87B4F), h(0xA3512F), h(0x8E4636))
        case .umber: (h(0x8C5A3A), h(0x84402A), h(0x74382E))
        case .ebony: (h(0x623E2C), h(0x6A3024), h(0x5C2C28))
        }
        (iris, irisDeep) = switch o.eyes {
        case .walnut: (h(0x9A5B2C), h(0x3E1F10)); case .sea: (h(0x3FA6C4), h(0x12405E)); case .fern: (h(0x63A83E), h(0x1F4A22))
        case .violet: (h(0x9468D8), h(0x35206A)); case .amber: (h(0xE8A02A), h(0x7A3A0A))
        }
        (hair, hairDeep, hairLight) = switch o.hairColour {
        case .copper: (h(0x9A4A26), h(0x522212), h(0xC87A44)); case .chestnut: (h(0x5E3A26), h(0x2E1A12), h(0x8C5E40)); case .raven: (h(0x3C3A44), h(0x1E1D25), h(0x7C7888))
        case .straw: (h(0xC8A35C), h(0x80602E), h(0xE6CC8E)); case .silver: (h(0xBFC4D2), h(0x787E94), h(0xF0F2F8)); case .rose: (h(0xBC7088), h(0x743A54), h(0xE0A2B0))
        }
        (scarf, scarfDeep, scarfLight) = switch o.scarfColour {
        case .amber: (h(0xD8A23C), h(0xA2662C), h(0xEFD596)); case .rose: (h(0xC96C84), h(0x8C3E58), h(0xEEC2C8)); case .mint: (h(0x74B498), h(0x3A7666), h(0xCDE6D4))
        case .sky: (h(0x6FA3C8), h(0x3A6390), h(0xCCE0EC)); case .violet: (h(0x8C72BC), h(0x564282), h(0xD8CCEA)); case .starlight: (h(0xDCDEEA), h(0x7E86B4), h(0xF8F8FC))
        }
        flame = Self.flame(o.flame)
    }
    /// Paint colour of the flame.
    static func flame(_ f: FlameColour) -> Vec3 {
        switch f { case .amber: Pal.hex(0xFFB347); case .rose: Pal.hex(0xFF6F96); case .jade: Pal.hex(0x5CF0A0); case .azure: Pal.hex(0x5CB8FF); case .violet: Pal.hex(0xB07CFF) }
    }
    /// The light it throws, linear.
    static func light(_ f: FlameColour) -> Vec3 {
        switch f { case .amber: Vec3(2.3, 1.35, 0.55); case .rose: Vec3(2.4, 0.75, 0.95); case .jade: Vec3(0.55, 2.1, 1.05); case .azure: Vec3(0.5, 1.25, 2.6); case .violet: Vec3(1.35, 0.75, 2.6) }
    }
}
