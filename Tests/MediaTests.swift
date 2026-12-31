import AVFoundation
import Metal
import Testing

/// The photographed materials and recorded sounds the app ships, and what happens without them.
struct MediaTests {
    private static let recorded = SoundRecipe.allCases.filter { $0.recording != nil }

    private func scratch(_ d: Data) throws -> URL {
        let u = FileManager.default.temporaryDirectory.appending(path: "media-\(UUID().uuidString)"); try d.write(to: u); return u
    }

    @Test func everyRecordingIsThereAndLoads() throws {
        #expect(Self.recorded.count == 21)
        for s in Self.recorded {
            let r = try #require(s.recording)
            for f in r.files {
                let x = try #require(Media.url(f).flatMap { Recording.samples($0) }, "\(f) does not load")
                let top = x.reduce(0) { max($0, abs($1)) }
                #expect(top > 0.1 && top < 0.95, "\(f) peaks at \(top)")
                #expect(abs(x[0]) < 0.01 && abs(x[x.count - 1]) < 0.01, "\(f) starts or ends with a click")
                #expect(x.prefix(1_800).contains { abs($0) > top * 0.05 }, "\(f) starts late")
            }
            let all = try #require(r.perform(over: s))
            #expect(all.count == r.takes && all.allSatisfy { $0.allSatisfy { abs($0) <= 0.901 } })
        }
    }

    @Test func withoutFilesTheGameMakesItsOwnSounds() throws {
        let junk = try scratch(Data(repeating: 7, count: 9_000)); defer { try? FileManager.default.removeItem(at: junk) }
        for s in Self.recorded {
            #expect(s.takes(find: { _ in nil }).count == s.traits.variants, "\(s)")
            #expect(s.takes(find: { _ in junk }).count == s.traits.variants, "\(s)")
        }
        #expect(SoundRecipe.stepSnow.render(variant: 1) == SoundRecipe.footstep.render(variant: 1))
    }

    @Test func aBentSoundKeepsItsShape() {
        let x = (0..<4_410).map { sin(Float($0) * 0.05) * 0.5 }, up = Recording.bent(x, by: 12)
        #expect(up.count == 2_204 && abs(up[100] - x[200]) < 0.001 && Recording.bent(x, by: 0) == x)
    }

    @Test func photographsLoadAndBrokenOnesDoNot() throws {
        let url = try #require(Media.url(PhotoFile.name)), whole = try Data(contentsOf: url)
        let file = try #require(PhotoFile(url)); #expect(file.size == 1024 && file.layers == PhotoTextures.Layer.allCases.count && whole.count < 12_000_000)
        #expect(PhotoFile(URL(filePath: "/nowhere/photographs.astc")) == nil)
        for bad in [Data(), whole.prefix(40), whole.prefix(whole.count - 1), Data(repeating: 1, count: whole.count)] {
            let u = try scratch(Data(bad)); defer { try? FileManager.default.removeItem(at: u) }
            #expect(PhotoFile(u) == nil)
        }
    }

    /// The arrays always exist: photographs when the file is good, painted pictures when it is not.
    @Test(.enabled(if: MTLCreateSystemDefaultDevice() != nil)) func theBarkIsNeverMissing() throws {
        let gpu = try #require(MTLCreateSystemDefaultDevice()), queue = try #require(gpu.makeCommandQueue())
        for file in [PhotoFile.shipped, nil] {
            let commands = try #require(queue.makeCommandBuffer()), blit = try #require(commands.makeBlitCommandEncoder())
            let t = try PhotoTextures(device: gpu, file: file, blit: blit); blit.endEncoding(); commands.commit(); commands.waitUntilCompleted()
            #expect(commands.status == .completed && t.isPhotographed == (file != nil) && t.tint.width == (file == nil ? 512 : 1024))
            #expect(t.tint.arrayLength == PhotoTextures.Layer.allCases.count && t.tint.mipmapLevelCount > 7 && t.detail.allocatedSize + t.tint.allocatedSize < 15_000_000)
        }
    }

    @Test func theHeroHearsWhatHeWalksOn() {
        #expect(!LevelData.build().paved.isEmpty)
        #expect(Footing.stone.step == .stepStone && Footing.earth.step == .footstep && Footing.grass.landing == .land)
    }
}
