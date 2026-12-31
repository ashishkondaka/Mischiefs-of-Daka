import Foundation
import simd

nonisolated extension MeshLibrary {
    /// Daka dressed in an outfit, close up (`hero`), at playing distance (`heroMid`) and far off (`heroFar`). His face is a mesh of its own, so only that one carries expressions.
    /// Pass the result to `Renderer.replace(skinned:)`.
    static func heroSkin(_ outfit: Outfit) -> [SkinnedMeshID: SkinnedMesh] {
        let near = heroSkin(outfit, detail: 0.84), play = heroSkin(outfit, detail: 0.6), far = heroSkin(outfit, detail: 0.34)
        return [.hero: near.body, .heroFace: near.face, .heroMid: play.body, .heroFaceMid: play.face, .heroFar: far.body]
    }
    static func heroSkin(_ o: Outfit, detail: Float) -> (body: SkinnedMesh, face: SkinnedMesh) {
        let c = HeroPalette(o); var s = HeroSculpt(detail: detail), f = HeroSculpt(detail: detail, faced: true)
        if s.close { f.head(o, c) } else { s.head(o, c) }
        s.hair(o, c); s.headwear(o, c); s.body(o, c); s.scarf(o, c); s.staff(o, c)
        return (s.out, f.out)
    }
}
