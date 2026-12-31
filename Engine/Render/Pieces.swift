import Foundation
import Metal
import os
import simd

/// One level of detail of one mesh or one stretch of ground that is in memory only while the player is near it.
nonisolated struct Piece: Sendable {
    enum State { case away, coming, here }
    enum Owner: Hashable, Sendable { case mesh(MeshID), ground(Int) }                           // ground: index into `StaticScene.chunks`
    let owner: Owner, level: Int, slice: Int, head: Int                               // slice: its place in `StaticScene.slices`; head: the slice of level 0, which carries the chain
    let bytes: Int, vertexBytes: Int
    fileprivate(set) var state = State.away
}

/// The two finest levels of everything large come and go with the player; the coarser ones never leave, so a late piece looks simpler for a moment but nothing is ever missing.
/// It goes by distance and by where the player is heading, not by where the camera looks: the camera turns round in a fraction of a second, and shadows and reflections need what is behind it.
///
/// Other code (ray tracing) reads `changes` once per frame after `Renderer.encode`, or sets `onChange`. `StaticScene.geometry(of:)` gives a slice's buffer, offsets and counts.
final class Pieces {
    struct Change { var piece: Int, arrived: Bool }
    private(set) var all: [Piece] = [], changes: [Change] = []
    var onChange: ((Change, Piece) -> Void)?
    /// Everything has to be there before the frame is drawn: for pictures and films, never while playing.
    static var waits = false

    private(set) var bytes = 0, peakBytes = 0, late = 0                                // memory in use; things drawn coarser than wanted in the last frame
    private(set) var arrivals = 0, departures = 0, slowest = 0.0                        // totals, and the longest time the main actor ever spent here, in ms
    private let device: MTLDevice, shelf = PieceShelf()
    private var ofHead: [Int: [Int]] = [:], cursor = 0
    private var want: [Float] = [], keep: [Float] = [], wantNow: [Float] = [], keepNow: [Float] = []      // per slice (heads only): the finest error anything near asks for

    /// Metres within which things count as near although nobody walks towards them, extra metres before they leave, and seconds of travel to look ahead.
    static let margin: Float = 30, slack: Float = 40, ahead: Float = 2.5
    private static let turns = 8                                                       // a full round takes this many frames

    init(device: MTLDevice) { self.device = device }

    func add(_ m: PackedMesh, owner: Piece.Owner, level: Int, slice: Int, head: Int) {
        ofHead[head, default: []].append(all.count); shelf.put(m)
        all.append(Piece(owner: owner, level: level, slice: slice, head: head, bytes: m.bytes, vertexBytes: m.vertices.count * MemoryLayout<GPUVertex>.stride))
    }
    /// Moves the reserve from memory to a scratch file, in the background, and then hands back what loading used, once. (Newer systems ignore the call and take freed memory themselves when it gets tight.)
    func tidy() { let shelf = shelf; DispatchQueue.global(qos: .utility).async { shelf.moveToFile(); malloc_zone_pressure_relief(nil, 0) } }

    /// Something that moves uses the mesh whose chain starts at `head`.
    func touch(_ head: Int, distance: Float, scale: Float) {
        guard ofHead[head] != nil else { return }
        want[head] = min(want[head], max(distance - Self.margin, 0) / scale); keep[head] = min(keep[head], max(distance - Self.margin - Self.slack, 0) / scale)
    }
    func noteLate(_ n: Int) { late = n }

    /// Called once per frame. Looks at an eighth of the world each time, or at all of it after a cut.
    func update(_ world: StaticScene, eye: Vec3, hero: Vec3, velocity: Vec3, everything: Bool, moving: [RenderInstance] = []) {
        let began = ContinuousClock.now; changes.removeAll(keepingCapacity: true)
        if want.count != world.slices.count { want = Array(repeating: .infinity, count: world.slices.count); keep = want; cursor = 0 }
        receive(world, shelf.collect())
        let to = hero + velocity * Self.ahead, whole = everything || Self.waits
        if whole {
            cursor = 0
            for r in moving { if let slot = world.slice(of: r.mesh) { let s = world.slices[slot].bounds, b = s.transformed(by: r.transform); touch(slot, distance: 0.4 * max(simd_distance(b.center, eye) - b.radius * 0.5, 0), scale: max(b.radius / max(s.radius, 1e-4), 1e-4)) } }
        }
        repeat {
            survey(world, eye, hero, to); cursor += 1
            if cursor == Self.turns { cursor = 0; decide(world, now: whole && Self.waits); for i in want.indices { want[i] = .infinity; keep[i] = .infinity } }
        } while whole && cursor != 0
        slowest = max(slowest, (ContinuousClock.now - began) / .milliseconds(1))
    }

    /// Loads what is needed around a place at once, before the first frame.
    func fetch(_ world: StaticScene, around p: Vec3) { let before = Self.waits; Self.waits = true; update(world, eye: p, hero: p, velocity: .zero, everything: true); Self.waits = before; slowest = 0 }

    /// The smallest distance (less the mesh's own size, at its own scale) at which each chain is seen from anywhere the player may soon be.
    private func survey(_ world: StaticScene, _ eye: Vec3, _ hero: Vec3, _ to: Vec3) {
        let path = to - hero, length = max(simd_length_squared(path), 1e-6)
        func note(_ head: Int, _ distance: Float, _ scale: Float) {
            let near = distance - Self.margin; want[head] = min(want[head], max(near, 0) / scale); keep[head] = min(keep[head], max(near - Self.slack, 0) / scale)
        }
        for n in stride(from: cursor, to: world.chunks.count, by: Self.turns) {
            let head = world.chunks[n], s = world.slices[head]; if ofHead[head] == nil { continue }
            let middle = (s.boxMin + s.boxMax) * 0.5, closest = hero + path * clamp(simd_dot(middle - hero, path) / length, 0, 1)
            func off(_ p: Vec3) -> Float { simd_distance(simd_clamp(p, s.boxMin, s.boxMax), p) }
            note(head, min(off(eye), off(hero), off(to), off(closest)), 1)
        }
        for k in stride(from: cursor, to: world.propGroups.count, by: Self.turns) {
            let g = world.propGroups[k]; if ofHead[g.slice] == nil { continue }
            for i in g.range {
                let p = world.propItems[i], c = p.bounds.center, closest = hero + path * clamp(simd_dot(c - hero, path) / length, 0, 1)
                note(g.slice, min(simd_distance_squared(c, eye), simd_distance_squared(c, closest)).squareRoot() - p.bounds.radius * 0.5, p.scale)
            }
        }
    }

    private func decide(_ world: StaticScene, now: Bool) {
        var wanted: [(piece: Int, urgency: Float)] = [], gone: [Int] = []
        for (head, pieces) in ofHead {
            let chain = world.slices[head].chain, a = want[head] * DrawListBuilder.tolerance * chain.softness, b = keep[head] * DrawListBuilder.tolerance * chain.softness
            for i in pieces {
                let next = chain.errors[all[i].level + 1]
                switch all[i].state {
                case .away: if a < next { wanted.append((i, want[head] + Float(1 - all[i].level) * 20)) }       // the coarser of the two first
                case .here: if b >= next { gone.append(i) }
                case .coming: break
                }
            }
        }
        for i in gone {
            all[i].state = .away; world.place(i, all[i], nil); bytes -= all[i].bytes; departures += 1; note(Change(piece: i, arrived: false))
        }
        wanted.sort { ($0.urgency, $0.piece) < ($1.urgency, $1.piece) }
        for w in wanted { all[w.piece].state = .coming }
        let orders = wanted.map { PieceShelf.Order(piece: $0.piece, bytes: all[$0.piece].bytes) }; if orders.isEmpty { return }
        if now { receive(world, shelf.fetch(orders, device)) } else { shelf.request(orders, device) }
    }

    private func receive(_ world: StaticScene, _ arrived: [PieceShelf.Arrival]) {
        for x in arrived {
            guard let buffer = x.buffer else { all[x.piece].state = .away; continue }            // no memory just now: asked for again on the next round
            all[x.piece].state = .here; world.place(x.piece, all[x.piece], GeometryStore(buffer: buffer, indexStart: all[x.piece].vertexBytes, wide: false))
            bytes += all[x.piece].bytes; peakBytes = max(peakBytes, bytes); arrivals += 1; note(Change(piece: x.piece, arrived: true))
        }
    }
    private func note(_ c: Change) { changes.append(c); onChange?(c, all[c.piece]) }
    var pending: Int { all.count { $0.state == .coming } }
}

/// Where pieces wait while they are not on the GPU: packed in memory for the first moments, then in a scratch file without a name that vanishes with the game.
nonisolated final class PieceShelf: Sendable {
    struct Order: Sendable { var piece, bytes: Int }
    struct Arrival: @unchecked Sendable { var piece: Int; var buffer: MTLBuffer? }          // handed over once, before the first draw uses it
    private enum Place { case memory(PackedMesh), file(Int) }
    private struct Contents { var places: [Place] = [], arrived: [Arrival] = [], file: Int32 = -1 }
    private let contents = OSAllocatedUnfairLock(initialState: Contents())
    private let queue = DispatchQueue(label: "pieces", qos: .userInitiated)

    deinit { let f = contents.withLock { $0.file }; if f >= 0 { close(f) } }
    func put(_ m: PackedMesh) { contents.withLock { $0.places.append(.memory(m)) } }
    func collect() -> [Arrival] { contents.withLock { let a = $0.arrived; $0.arrived.removeAll(); return a } }

    /// One at a time and in order, so the disk and the memory bus never see a burst.
    func request(_ orders: [Order], _ device: MTLDevice) {
        for o in orders { queue.async { [self] in let a = Arrival(piece: o.piece, buffer: load(o, device)); contents.withLock { $0.arrived.append(a) } } }
    }
    func fetch(_ orders: [Order], _ device: MTLDevice) -> [Arrival] {
        let all = Cores.map(orders.count, Arrival(piece: 0, buffer: nil)) { [self] in Arrival(piece: orders[$0].piece, buffer: load(orders[$0], device)) }; return all
    }

    private func load(_ o: Order, _ device: MTLDevice) -> MTLBuffer? {
        guard let b = device.makeBuffer(length: o.bytes, options: .storageModeShared) else { return nil }
        let (place, file) = contents.withLock { ($0.places[o.piece], $0.file) }
        switch place {
        case .memory(let m): Self.write(m, to: b.contents())
        case .file(let start):
            var done = 0
            while done < o.bytes { let n = pread(file, b.contents() + done, o.bytes - done, off_t(start + done)); if n <= 0 { return nil }; done += n }
        }
        b.label = "piece \(o.piece)"; return b
    }
    private static func write(_ m: PackedMesh, to p: UnsafeMutableRawPointer) {
        let split = m.vertices.count * MemoryLayout<GPUVertex>.stride; m.vertices.withUnsafeBytes { if let from = $0.baseAddress { memcpy(p, from, split) } }
        let out = (p + split).bindMemory(to: UInt16.self, capacity: m.indices.count); for (k, i) in m.indices.enumerated() { out[k] = UInt16(truncatingIfNeeded: i) }
    }

    /// A full disk only means that the pieces stay in memory.
    func moveToFile() {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("pieces-\(UUID().uuidString)").path, file = open(path, O_RDWR | O_CREAT | O_EXCL, 0o600); guard file >= 0 else { return }
        unlink(path); contents.withLock { $0.file = file }
        let count = contents.withLock { $0.places.count }; var end = 0, raw: [UInt8] = []                 // one sheet of paper for all of them
        for i in 0..<count {
            guard case .memory(let m) = contents.withLock({ $0.places[i] }) else { continue }
            let size = m.bytes; var done = 0; if raw.count < size { raw = Array(repeating: 0, count: max(size, raw.count * 2)) }; raw.withUnsafeMutableBytes { if let p = $0.baseAddress { Self.write(m, to: p) } }
            while done < size { let n = raw.withUnsafeBytes { pwrite(file, $0.baseAddress! + done, size - done, off_t(end + done)) }; if n <= 0 { return }; done += n }
            let start = end; contents.withLock { $0.places[i] = .file(start) }; end += (size + 63) & ~63
        }
    }
}
