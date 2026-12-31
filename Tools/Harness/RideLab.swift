import Foundation
import simd

/// Pictures of the rides and their rider in plain light: `harness rides out.png kind|things [cell width] [cell height]`.
enum RideLab {
    static func run(_ a: [String]) throws {
        let w = a.count > 2 ? Int(a[2])! : 620, h = a.count > 3 ? Int(a[3])! : 560
        var meshes: [MeshID: MeshData] = [:]
        for id in [MeshID.rideBike, .rideBikeBar, .rideWheel, .rideCrank, .ridePedal, .rideBoard, .rideVane, .rideSkiff, .rideSkiffWheel, .rideSailL, .rideSailR, .rideSled, .boostStrip, .rideStand, .stuntRing, .trialPost] { meshes[id] = MeshLibrary.make(id) }
        for (id, m) in meshes.sorted(by: { $0.value.indices.count > $1.value.indices.count }) { print("\(id): \(m.indices.count / 3) triangles") }
        let lab = try HeroLab(w, h, meshes: meshes); lab.r.replace(skinned: MeshLibrary.heroSkin(Outfit()))
        func view(_ eye: Vec3, _ at: Vec3, _ fov: Float) -> FrameScene { var s = HeroLab.bare(eye: eye, at: at, fov: fov); s.skinned = []; return s }
        if a[1] == "things" {
            for (m, far, up) in [(MeshID.boostStrip, Float(5), Float(0.1)), (.rideStand, 5, 0.9), (.stuntRing, 4, 0), (.trialPost, 5, 1.2)] {
                for yaw in [Float(0.5), 1.4] { lab.shoot { _ in var s = view(Vec3(sin(yaw) * far, up + 1.4, -cos(yaw) * far), Vec3(0, up, 0), 0.6); s.instances = [RenderInstance(mesh: m, transform: .identity, key: 5)]; return s } }
            }
            return lab.write(a[0], columns: 4)
        }
        let kind = RideKind.allCases.first { "\($0)" == a[1] } ?? .bike
        typealias Shot = (yaw: Float, rise: Float, far: Float, tune: (inout RideStance) -> Void)
        let shots: [Shot] = [
            (1.57, 0.3, 3.0, { $0.pace = 0.9; $0.pushing = true; $0.crank = 0.8 }), (0.6, 0.5, 3.0, { $0.pace = 0.9; $0.pushing = true; $0.crank = 2.4 }), (-2.75, 1.0, 3.2, { $0.pace = 0.9; $0.pushing = true; $0.crank = 4 }),
            (2.9, 1.2, 3.4, { $0.pace = 1; $0.turning = 1.7; $0.lean = 0.5; $0.steer = 0.35; $0.sail = -1 }), (-1.2, 0.4, 3.0, { $0.pace = 1.4; $0.boost = 1; $0.pushing = true; $0.crank = 1 }), (0.9, 0.2, 3.0, { $0.pace = 1; $0.air = 1; $0.charge = 0; $0.gliding = true }),
            (1.2, 0.4, 3.0, { $0.charge = 1; $0.pace = 0.4; $0.braking = true }), (-0.8, 0.8, 3.0, { $0.swing = 0.35; $0.pace = 1 })]
        for s in shots {
            let rig = HeroRig()
            lab.shoot(frames: 40) { i in
                var st = RideStance(kind, frame: .identity); s.tune(&st); st.time = Float(i) / 60; st.wheel = Float(i) * 0.5
                st.frame = .rotX(st.boost * 0.1 + st.air * 0.1) * .rotZ(st.lean)
                rig.update(.init(mode: .ride, feet: .zero, yaw: st.facing, velocity: Vec3(0, 0, -14.5 * st.pace), stride: 0, skidding: false, charge: 0, blowing: false, hovering: false, grounded: st.air == 0, ride: st), dt: 1 / 60)
                let tall: Float = kind == .skiff ? 1.05 : 0.62, far = s.far * (kind == .skiff ? 1.75 : 1)
                var f = view(Vec3(sin(s.yaw) * far, tall + s.rise, -cos(s.yaw) * far), Vec3(0, tall, 0), 0.52)
                f.time = Float(i) / 60; rig.emit(into: &f, opacity: 1); RideLook.emit(st, key: 100, into: &f); return f
            }
        }
        lab.write(a[0], columns: 4)
    }
}
