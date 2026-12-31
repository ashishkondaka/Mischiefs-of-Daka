import Metal

extension Renderer {
    /// Replaces meshes while the game runs, for a change of outfit; an empty mesh hides the part. Call between frames.
    /// Frames still on the GPU keep the old buffers alive, and motion carries on without a jump.
    func replace(meshes: [MeshID: MeshData]) {
        guard let world, !meshes.isEmpty, (try? world.patch(meshes, device: device)) != nil else { return }
        draws.resize(for: world); tracer?.structures?.replace(meshes)
    }
    /// Adds or replaces skinned characters under the same rules. A mesh whose skin does not match its vertices is ignored.
    func replace(skinned: [SkinnedMeshID: SkinnedMesh]) {
        for (id, m) in skinned { if m.mesh.isEmpty { characters.models[id] = nil } else if let model = SkinnedModel(device: device, m) { characters.models[id] = model } }
    }
}
