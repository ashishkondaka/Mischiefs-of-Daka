import Foundation
import simd

/// Low-poly stand-ins for the interactive meshes. Origin and yaw match the visual mesh; scale is baked in because dynamic colliders are rigid.
enum ObjectCollider {
    private static let paint = MeshBuilder.Paint(Vec3(1, 1, 1))
    private static let wood = box(Vec3(3, 0.4, 3), top: 0, .wood), stone = box(Vec3(3, 0.6, 3), top: 0, .stone), leaf = post(radius: 1.6, height: 0.25, top: 0, segments: 16)

    static func box(_ size: Vec3, top: Float, _ surface: Surface = .matte) -> MeshData {
        var b = MeshBuilder(); b.box(size, bevel: 0, .init(paint.color, surface), .translation(Vec3(0, top - size.y / 2, 0))); return b.mesh
    }
    static func post(radius: Float, height: Float, top: Float, segments: Int = 10) -> MeshData {
        var b = MeshBuilder(); b.cylinder(bottom: radius, top: radius, height: height, segments: segments, paint, .translation(Vec3(0, top - height, 0))); return b.mesh
    }
    static func platform(_ mesh: MeshID) -> MeshData { mesh == .platformLeaf ? leaf : mesh == .platformStone ? stone : wood }

    /// Nil for things you can walk through. `s` is the spawn scale.
    static func object(_ kind: ObjectKind, scale s: Float) -> MeshData? {
        switch kind {
        case .springcap: return post(radius: 1.0 * s, height: 0.86 * s, top: 0.86 * s, segments: 14)
        case .greatLantern:
            var m = post(radius: 1.3 * s, height: 0.6 * s, top: 0.6 * s, segments: 16)
            m.append(post(radius: 0.7 * s, height: 4 * s, top: 4.6 * s)); return m
        case .checkpoint: return post(radius: 0.16 * s, height: 1.9 * s, top: 1.9 * s, segments: 8)
        case .chest: return box(Vec3(1.1, 0.8, 0.75) * s, top: 0.8 * s)
        case .crackedRock:
            var b = MeshBuilder()
            b.lathe([Vec2(1.25, 0), Vec2(1.3, 0.8), Vec2(0.95, 1.7), Vec2(0, 2.1)].map { $0 * s }, segments: 12, paint); return b.mesh
        case .gate: return box(Vec3(4, 4.5, 0.5) * s, top: 4.5 * s)
        case .pinwheel: return post(radius: 0.18 * s, height: 2.2 * s, top: 2.2 * s, segments: 8)
        case .brazier: return post(radius: 0.5 * s, height: 1.1 * s, top: 1.1 * s)
        case .sign: return post(radius: 0.14 * s, height: 1.3 * s, top: 1.3 * s, segments: 8)
        case .villager: return post(radius: 0.36 * s, height: 1.0 * s, top: 1.0 * s)
        case .tinker: return post(radius: 0.4 * s, height: 1.1 * s, top: 1.1 * s)
        case .windmill, .keyItem: return nil
        }
    }
}
