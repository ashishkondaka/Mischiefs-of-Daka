import Foundation
import simd

/// Moves recorded from people (Media/moves.bin, made by Tools/moves.py), laid onto Daka's own joints and lengths when they are read.
/// They only say how he looks: the game decides where he is and when. Without the file everything falls back on the poses made by code.
struct HeroMotion {
    enum Clip: String, CaseIterable { case idle, talk, walk, jog, sprint, land, interact, defeat }
    /// The joints in the file: the trunk, then `side` for his right and his left.
    enum Bone { static let hips = 0, spine = 1, ribs = 2, chest = 3, neck = 4, head = 5, collar = 0, arm = 1, fore = 2, hand = 3, finger = 4, thigh = 19, shin = 20, foot = 21, toes = 22, side = 23, count = 52 }

    /// One clip as poses. Hands and feet are goals, so whatever comes on top (slopes, looking round, the staff) works as it does with any pose.
    struct Track {
        var frames: [HeroPose], rate: Float, loops: Bool
        /// What he does on average: the rest is the life in it.
        var mean = HeroPose()
        var length: Float { Float(loops ? frames.count : frames.count - 1) / rate }
        func pose(at t: Float) -> HeroPose { let (i, j, u) = spot(t); return .mix(frames[i], frames[j], u) }
        fileprivate func spot(_ t: Float) -> (Int, Int, Float) {
            let n = frames.count, x = t * rate
            if loops { let y = x - (x / Float(n)).rounded(.down) * Float(n), i = min(Int(y), n - 1); return (i, (i + 1) % n, y - Float(i)) }
            let y = clamp(x, 0, Float(n - 1)), i = min(Int(y), max(n - 2, 0)); return (i, min(i + 1, n - 1), y - Float(i))
        }
    }
    /// A way of walking: one round is two steps and starts as the right foot lands.
    struct Gait {
        var track: Track
        /// Share of a round each foot carries him, metres from footfall to footfall, and the speed all that was made for.
        var stance: Float, step: Float; var speed: Float { step * 2 / track.length }
        /// Each foot (right, left) on the floor and through the air, evenly spaced. `at.z` runs from 1 where it lifts to 0 where it lands.
        fileprivate var down: [[HeroFoot]] = [], up: [[HeroFoot]] = []
        fileprivate var ends: [Vec2] = []                                  // how fast each foot swings forward as it lifts and as it lands
        fileprivate(set) var middle: Float = 0                             // where under him the feet work, along z
        fileprivate static let samples = 24
        /// `u` runs from landing to landing, `share` is how much of that he spends on the floor now.
        func foot(_ i: Int, _ u: Float, share: Float) -> HeroFoot {
            func read(_ a: [HeroFoot], _ t: Float) -> HeroFoot { let x = clamp(t, 0, 1) * Float(Self.samples), k = min(Int(x), Self.samples - 1); return .mix(a[k], a[k + 1], x - Float(k)) }
            if u < share { return read(down[i], u / share) }
            // In the air as recorded, but leaving and meeting the floor exactly as fast as the floor goes by.
            let x = (u - share) / (1 - share), pace = (1 - share) / share, miss = Vec2(pace, pace) - ends[i]; var f = read(up[i], x); f.at.z += (miss.x * x * (1 - x) - miss.y * x * x) * (1 - x); f.at.y += 0.012 * min(x * (1 - x) * 20, 1); return f
        }
    }

    private(set) var tracks: [Clip: Track] = [:], gaits: [Clip: Gait] = [:]
    static let name = "moves.bin"
    /// Read once, on first use.
    static let shipped: HeroMotion? = Media.url(name).flatMap { try? Data(contentsOf: $0) }.flatMap { HeroMotion($0) }
    subscript(_ c: Clip) -> Track? { tracks[c] }

    // MARK: Reading

    /// Nil when the data is cut short or not what we expect. Clips we do not know are passed over.
    init?(_ data: Data) {
        let n = Bone.count, head = 16 + n * 12, row = 40, frame = 6 + n * 6
        guard data.count > head, data.prefix(4).elementsEqual("MOVE".utf8) else { return nil }
        let read = data.withUnsafeBytes { p -> [Clip: (Track, Gait?)]? in
            func u32(_ at: Int) -> Int { Int(p.loadUnaligned(fromByteOffset: at, as: UInt32.self).littleEndian) }
            func f32(_ at: Int) -> Float { Float(bitPattern: p.loadUnaligned(fromByteOffset: at, as: UInt32.self).littleEndian) }
            func u16(_ at: Int) -> UInt16 { p.loadUnaligned(fromByteOffset: at, as: UInt16.self).littleEndian }
            let clips = u32(12); guard u32(4) == 1, u32(8) == n, (1...64).contains(clips), p.count >= head + clips * row else { return nil }
            let rest = (0..<n).map { j in Vec3(f32(16 + j * 12), f32(20 + j * 12), f32(24 + j * 12)) }
            guard rest.allSatisfy({ $0.length < 10 }), let fit = HeroFit(rest) else { return nil }
            var at = head + clips * row, all: [Clip: (Track, Gait?)] = [:]
            for c in 0..<clips {
                let r = head + c * row, count = u32(r + 16), loops = u32(r + 20) == 1, rate = f32(r + 24), stance = f32(r + 28), stride = f32(r + 32), reach = f32(r + 36)
                guard (2...4000).contains(count), rate > 1, rate < 240, stance.isFinite, stride.isFinite, reach.isFinite, p.count >= at + count * frame else { return nil }
                defer { at += count * frame }
                guard let clip = Clip(rawValue: String(decoding: p[(r)..<(r + 16)].prefix { $0 != 0 }, as: UTF8.self)) else { continue }
                var track = Track(frames: [], rate: rate, loops: loops); track.frames.reserveCapacity(count); var turns = [simd_quatf](repeating: simd_quatf(ix: 0, iy: 0, iz: 0, r: 1), count: n)
                for f in 0..<count {
                    let q = at + f * frame; func part(_ i: Int) -> Float { Float(Int16(bitPattern: u16(q + i * 2))) / 32767 * reach }
                    for j in 0..<n { let o = q + 6 + j * 6; turns[j] = Self.turn(u16(o), u16(o + 2), u16(o + 4)) }
                    track.frames.append(fit.pose(hips: Vec3(part(0), part(1), part(2)), turns))
                }
                track.mean = .average(track.frames)
                all[clip] = (track, stride > 0 ? fit.gait(track, stance: stance, stride: stride) : nil)
            }
            return all
        }
        guard let read else { return nil }
        tracks = read.mapValues(\.0); gaits = read.compactMapValues(\.1)
    }
    /// Three parts of 15 bits; the two bits on top say which of the four was left out.
    static func turn(_ a: UInt16, _ b: UInt16, _ c: UInt16) -> simd_quatf {
        let big = Int(a >> 15) | Int(b >> 15) << 1, v = Vec3(Float(a & 0x7fff), Float(b & 0x7fff), Float(c & 0x7fff)) / 32767 * 2 - 1, s = v / Float(2).squareRoot(), w = max(0, 1 - simd_length_squared(s)).squareRoot()
        var q = Vec4.zero, k = 0; for i in 0..<4 { if i == big { q[i] = w } else { q[i] = s[k]; k += 1 } }
        return simd_quatf(vector: q).normalized
    }

    // MARK: Going

    /// How far apart footfalls are at a given speed: what the recorded steps were made for.
    func stepLength(_ speed: Float) -> Float? {
        guard let walk = gaits[.walk], let jog = gaits[.jog], let sprint = gaits[.sprint] else { return nil }
        if speed < walk.speed { return walk.step * lerp(0.7, 1, max(speed, 0) / walk.speed) }
        return speed < jog.speed ? lerp(walk.step, jog.step, (speed - walk.speed) / (jog.speed - walk.speed)) : lerp(jog.step, sprint.step, min((speed - jog.speed) / (sprint.speed - jog.speed), 1.2))
    }
    /// The feet, the trunk and the free arm of a walk or run. `round` counts rounds from the right foot's landing, `speed` in m/s, `step` metres from footfall to footfall.
    func going(_ round: Float, speed: Float, step: Float) -> HeroPose? {
        guard let walk = gaits[.walk], let jog = gaits[.jog], let sprint = gaits[.sprint] else { return nil }
        let (a, b, w) = speed < jog.speed ? (walk, jog, smoothstep01((speed - walk.speed) / (jog.speed - walk.speed) * 1.15)) : (jog, sprint, clamp((speed - jog.speed) / (sprint.speed - jog.speed), 0, 1))
        let u = round - round.rounded(.down), reach = min(lerp(a.stance * a.step, b.stance * b.step, w), step * 0.62), share = reach / step
        func body(_ g: Gait) -> HeroPose { g.track.pose(at: u * g.track.length) }
        var p = HeroPose.mix(body(a), body(b), w)
        for i in 0..<2 {
            let own = i == 0 ? u : u < 0.5 ? u + 0.5 : u - 0.5, middle = lerp(a.middle, b.middle, w); var f = HeroFoot.mix(a.foot(i, own, share: share), b.foot(i, own, share: share), w)
            f.at.z = middle - reach + 2 * reach * f.at.z; if i == 0 { p.footR = f } else { p.footL = f }
        }
        return p
    }
}

/// Lays turned joints onto his bind pose. The recorded body stands with its arms straight out to the sides, his hang halfway, and his limbs have other lengths:
/// every limb takes the direction of the recorded one, and the hips travel in proportion to his legs.
private struct HeroFit {
    typealias Bone = HeroMotion.Bone
    let rest: [Vec3], size: Float
    init?(_ rest: [Vec3]) {
        guard rest.count == Bone.count else { return nil }; self.rest = rest
        let hip = rest[Self.right(Bone.thigh)].y; guard hip > 0.1 else { return nil }; size = HeroBind.hip.y / hip
    }
    static func right(_ b: Int) -> Int { 6 + b }

    func pose(hips: Vec3, _ own: [simd_quatf]) -> HeroPose {
        var p = HeroPose(); let turn = own[Bone.hips]
        // He turns about the middle between his hip joints, as the recorded body does.
        let old = (rest[Self.right(Bone.thigh)] + rest[Self.right(Bone.thigh) + Bone.side]) * 0.5 - rest[Bone.hips], new = Vec3(0, HeroBind.hip.y, HeroBind.hip.z) - HeroBind.hips
        p.hips = hips * HeroBind.hip.y + (turn.act(old) - old) * size - (turn.act(new) - new); p.turn = HeroSkeleton.angles(turn)
        let spine = HeroSkeleton.angles(own[Bone.spine]), ribs = HeroSkeleton.angles(own[Bone.ribs]), chest = HeroSkeleton.angles(own[Bone.chest]), neck = HeroSkeleton.angles(own[Bone.neck]), head = HeroSkeleton.angles(own[Bone.head])
        p.body = spine + ribs + chest; p.low = spine - p.body * HeroSkeleton.share.low; p.high = chest - p.body * HeroSkeleton.share.high
        p.head = neck + head; p.nod = neck - p.head * HeroSkeleton.share.neck
        let r = arm(1, own), l = arm(-1, own)
        p.handR = r.goal; p.staff = r.thumb; p.hook = r.along; p.elbowR = r.elbow; p.grip = 0
        p.handL = l.goal; p.thumbL = l.thumb; p.elbowL = l.elbow; p.bendL = l.bend; p.shrugL = l.shrug; p.curlL = l.curl; p.fingersL = l.fingers; p.shrugR = r.shrug
        p.footR = leg(1, own, p); p.footL = leg(-1, own, p); return p
    }

    private func arm(_ s: Float, _ own: [simd_quatf]) -> (goal: Vec3, thumb: Vec3, along: Vec3, elbow: Vec3, bend: Float, shrug: Vec2, curl: Float, fingers: Vec4) {
        let b = s > 0 ? 6 : 6 + Bone.side, q0 = own[b + Bone.collar], q1 = q0 * own[b + Bone.arm], q2 = q1 * own[b + Bone.fore], q3 = q2 * own[b + Bone.hand]
        func way(_ from: Int, _ to: Int) -> Vec3 { (rest[b + to] - rest[b + from]).unit }
        let pin = HeroBind.side(HeroBind.collar, s), shoulder = HeroBind.side(HeroBind.shoulder, s), carried = q0.act(shoulder - pin)
        let up = q1.act(way(Bone.arm, Bone.fore)), out = q2.act(way(Bone.fore, Bone.hand)), hand = q3.act(way(Bone.hand, Bone.finger + 3)), down = q3.act(Vec3(0, -1, 0)), palm = (down - hand * simd_dot(down, hand)).unit
        // Where the collar bone goes by itself for this reach is taken off, so that the two add up to what was recorded.
        func tilt(_ v: Vec3) -> Vec2 { Vec2(asinf(clamp(v.unit.y, -1, 1)), atan2(-v.z, v.x * s)) }
        let thumb = simd_cross(hand, palm) * s, lay = out - thumb * simd_dot(out, thumb), flat = lay.length > 0.15 ? lay.unit : hand, bend = clamp(atan2(simd_dot(hand, simd_cross(thumb, flat) * s), simd_dot(hand, flat)), -1.1, 1.1)
        let hold = HeroSkeleton.lay(out, thumb, bend, s), top = pin + carried, elbow = top + up * HeroBind.upper, wrist = elbow + out * HeroBind.fore, goal = wrist + hold.hand * HeroBind.hold.x + hold.palm * HeroBind.hold.y
        let auto = HeroSkeleton.shrug(goal, s), shrug = tilt(carried) - tilt(shoulder - pin) - auto
        let line = (wrist - top).unit, off = elbow - top, side = off - line * simd_dot(off, line)
        // How far each finger is closed, against a fist.
        let k = Vec4(0, 1, 2, 3).map4 { f in clamp((0..<3).reduce(0) { sum, j in let i = b + Bone.finger + Int(f) * 3 + j, q = own[i]; return sum + 2 * atan2(simd_dot(q.imag, Vec3(0, 0, -s)), abs(q.real)) * (q.real < 0 ? -1 : 1) } / 4.12, 0, 1) }
        let curl = clamp(k.sum() / 4, 0.03, 0.97)
        return (goal, thumb, hand, side.length > 0.01 ? side.unit : Vec3(s * 0.5, -0.5, 0.75), bend, shrug, curl, k - curl - (Vec4(0, 1, 2, 3) - 1.2) * 0.07)
    }

    private func leg(_ s: Float, _ own: [simd_quatf], _ p: HeroPose) -> HeroFoot {
        let b = s > 0 ? 6 : 6 + Bone.side, q1 = own[Bone.hips] * own[b + Bone.thigh], q2 = q1 * own[b + Bone.shin], q3 = q2 * own[b + Bone.foot]
        func way(_ from: Int, _ to: Int) -> Vec3 { (rest[b + to] - rest[b + from]).unit }
        let hip = HeroBind.hips + p.hips + own[Bone.hips].act(HeroBind.side(HeroBind.hip, s) - HeroBind.hips), knee = hip + q1.act(way(Bone.thigh, Bone.shin)) * HeroBind.thigh, ankle = knee + q2.act(way(Bone.shin, Bone.foot)) * HeroBind.shin
        let side = q3.act(Vec3(1, 0, 0)), heading = simd_cross(.up, side).flat.unit, ahead = q3.act(Vec3(0, 0, -1))
        var f = HeroFoot(at: .zero, toe: atan2(ahead.y, simd_dot(ahead, heading)), out: -s * yawOf(heading)); f.at = ankle - simd_float4x4.rotY(-s * f.out).direction(HeroSkeleton.ankle(f))
        // Which way the knee points, against where it would go by itself.
        let line = (ankle - hip).unit, off = knee - hip - line * simd_dot(knee - hip, line); var pole = HeroSkeleton.fore(s, f); pole -= line * simd_dot(pole, line)
        if off.length > 0.01, pole.length > 0.05 { f.bow = clamp(atan2(simd_dot(simd_cross(pole.unit, off.unit), line), simd_dot(pole.unit, off.unit)), -1.3, 1.3) * smoothstep01((off.length - 0.01) / 0.05) }
        return f
    }

    /// Splits the feet of a gait into the part on the floor, which the game's own speed takes over, and the part in the air.
    func gait(_ t: HeroMotion.Track, stance: Float, stride: Float) -> HeroMotion.Gait {
        var g = HeroMotion.Gait(track: t, stance: stance, step: stride * HeroBind.hip.y / 2); let n = HeroMotion.Gait.samples; var middle: Float = 0
        for (i, path) in [\HeroPose.footR, \.footL].enumerated() {
            func at(_ u: Float) -> HeroFoot { t.pose(at: (u + Float(i) * 0.5) * t.length)[keyPath: path] }
            // On the floor a foot neither drifts to the side nor twists.
            let land = at(0), lift = at(stance), way = lift.at.z - land.at.z, held = HeroFoot.mix(land, lift, 0.5); middle += (lift.at.z + land.at.z) * 0.25
            g.down.append((0...n).map { k in let x = Float(k) / Float(n); var f = at(x * stance); f.at = Vec3(held.at.x, 0, x); f.out = held.out; return f })
            g.up.append((0...n).map { k in let x = Float(k) / Float(n); var f = at(stance + x * (1 - stance)); f.at.y = max(f.at.y - lerp(lift.at.y, land.at.y, x), 0); f.at.x += lerp(held.at.x - lift.at.x, held.at.x - land.at.x, x); f.out += lerp(held.out - lift.out, held.out - land.out, x); f.at.z = abs(way) > 0.05 ? (f.at.z - land.at.z) / way : 1 - x; return f })
        }
        g.ends = g.up.map { a in Vec2(a[1].at.z - a[0].at.z, a[n].at.z - a[n - 1].at.z) * Float(n) }; g.middle = middle; return g
    }
}
private extension Vec4 { func map4(_ f: (Float) -> Float) -> Vec4 { Vec4(f(x), f(y), f(z), f(w)) } }
