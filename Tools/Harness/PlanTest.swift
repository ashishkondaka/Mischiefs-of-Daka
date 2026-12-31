import Foundation
import CoreGraphics
import CoreText
import ImageIO
import simd

/// `harness plan out.png [region] [scale]`: a map of one world from above: ground by height, big things, streets for riders, rails, the route and who stands where.
enum PlanTest {
    static func run(_ a: [String]) {
        let l = LevelData.build(), region = a.count > 1 ? Int(a[1]) ?? 1 : 1, k = CGFloat(a.count > 2 ? Double(a[2]) ?? 4 : 4), box = l.regions[region], w = Int(CGFloat(box.max.x - box.min.x) * k), h = Int(CGFloat(box.max.z - box.min.z) * k)
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.setFillColor(CGColor(red: 0.05, green: 0.06, blue: 0.10, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        func at(_ p: Vec3) -> CGPoint { CGPoint(x: CGFloat(p.x - box.min.x) * k, y: CGFloat(box.max.z - p.z) * k) }
        func line(_ p: [Vec3], _ r: Double, _ g: Double, _ b: Double, _ width: CGFloat, alpha: Double = 1) { c.setStrokeColor(CGColor(red: r, green: g, blue: b, alpha: alpha)); c.setLineWidth(width); c.setLineJoin(.round); c.addLines(between: p.map(at)); c.strokePath() }
        func dot(_ p: Vec3, _ r: Double, _ g: Double, _ b: Double, _ size: CGFloat) { c.setFillColor(CGColor(red: r, green: g, blue: b, alpha: 1)); let q = at(p); c.fillEllipse(in: CGRect(x: q.x - size, y: q.y - size, width: 2 * size, height: 2 * size)) }
        func text(_ s: String, _ p: Vec3) { let t = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Menlo" as CFString, 11, nil), NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 1, green: 1, blue: 1, alpha: 1)])); c.textPosition = CGPoint(x: at(p).x + 5, y: at(p).y - 4); CTLineDraw(t, c) }
        let m = l.collision; var tris: [(Float, [Vec3])] = []
        for t in stride(from: 0, to: m.indices.count, by: 3) {
            let p = (0..<3).map { m.vertices[Int(m.indices[t + $0])].position.xyz }, up = simd_cross(p[1] - p[0], p[2] - p[0]); guard abs(up.y) > 0.5 * up.length, p[0].z < box.max.z, p[0].z > box.min.z else { continue }
            tris.append((p.map(\.y).max()!, p))
        }
        for (y, p) in tris.sorted(by: { $0.0 < $1.0 }) { let v = Double(clamp((y + 4) / 36, 0, 1)); c.setFillColor(CGColor(red: 0.12 + 0.5 * v, green: 0.16 + 0.4 * v, blue: 0.24 + 0.22 * v, alpha: 1)); c.addLines(between: p.map(at)); c.closePath(); c.fillPath() }
        for r in l.rides.roads { line(r.line, 0.95, 0.7, 0.3, CGFloat(r.width) * k, alpha: 0.35) }
        for r in l.rides.rails { line(r.line, 0.4, 1, 0.9, 2) }
        for d in l.detours { line(d, 0.5, 0.7, 1, 1) }
        line(l.path.map(\.position), 1, 0.3, 0.3, 1.5)
        for g in l.rides.goals { dot(g.position, 1, 1, 0.2, 4) }; for g in l.rides.trials { g.gates.forEach { dot($0, 1, 0.5, 1, 4) } }; for g in l.rides.strips { dot(g.position, 0.2, 1, 0.4, 3) }
        for e in l.enemies { dot(e.position, 0.9, 0.2, 0.9, 3) }; for q in l.pickups { dot(q.position, 1, 0.9, 0.5, q.kind == .glimmer ? 1.2 : 3.5) }
        for q in QuestPlaces.census where box.min.z...box.max.z ~= q.hint.z { dot(q.hint, 0.3, 0.8, 1, 3); text("\(q.name)", q.hint) }
        for (i, q) in l.rides.stands.enumerated() { dot(q.position, 1, 1, 1, 4); text("stand \(i)", q.position) }; for q in l.checkpoints { dot(q.position, 0.2, 1, 0.2, 4); text("\(q.index)", q.position) }
        let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[0]) as CFURL, "public.png" as CFString, 1, nil)!; CGImageDestinationAddImage(d, c.makeImage()!, nil); CGImageDestinationFinalize(d)
        for (i, r) in l.rides.roads.enumerated() { print("road", i, String(format: "%.0f m, y %.1f...%.1f", r.length, r.line.map(\.y).min() ?? 0, r.line.map(\.y).max() ?? 0)) }
    }
}
