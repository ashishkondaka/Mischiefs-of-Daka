import Foundation

/// Sculpts meshes on every core, away from the main actor. A sculpt only depends on its id, so the order does not matter.
nonisolated enum MeshFactory {
    static func build(_ ids: [MeshID] = MeshID.allCases) -> [MeshID: MeshData] {
        var out = [MeshData](repeating: MeshData(), count: ids.count)
        out.withUnsafeMutableBufferPointer { p in
            nonisolated(unsafe) let slots = p
            DispatchQueue.concurrentPerform(iterations: ids.count) { slots[$0] = MeshLibrary.make(ids[$0]) }
        }
        return Dictionary(uniqueKeysWithValues: zip(ids, out))
    }
    /// The same without holding up the caller: menus and loading art stay alive meanwhile.
    @concurrent static func buildAhead(_ ids: [MeshID] = MeshID.allCases) async -> [MeshID: MeshData] { build(ids) }
}
