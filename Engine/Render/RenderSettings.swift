import Foundation
import Metal
import simd

/// Off, the full effect in story scenes only, or that and a lighter one while playing (see RayTracing.swift).
enum RayTracing: String, CaseIterable, Codable { case off, scenes, full }

enum UpscalerMode: String, CaseIterable, Codable { case metalFXTemporal, metalFXSpatial, off }

struct RenderSettings: Equatable {
    var upscaler: UpscalerMode = .metalFXTemporal   // falls back automatically when unsupported (e.g. iOS Simulator)
    var renderScale: Float = 0.6                    // internal / output, per axis
    var dynamicResolution = true                    // nudges internal content size to hold the frame budget
    var targetFPS: Float = 60
    var shadows = true, bloom = true, godRays = true
    var grassDensity: Float = 1                     // 0...1
    var detail: Float = 1                           // procedural surface detail 0...1
    /// High contrast and rich colour. false = the softer, paler storybook look.
    var vivid = true

    // Effects, each 0 (off) ... 1 (finest). The defaults are the Balanced tier.
    var occlusion: Float = 0.5                      // shade in corners and crevices, contact shadows
    var softShadows: Float = 0.5                    // penumbra; 0 = one even filter
    var reflections: Float = 0.5                    // water mirrors the isles; 0 = only the sky
    var haze: Float = 0.5                           // sunbeams through leaves, halos round lamps
    var autoExposure = true                         // eyes adjust, gently
    var lens = true                                 // depth of field and motion blur when a scene asks for them

    /// Mirrors, shadows and bounced light by ray tracing, where the device has the hardware for it.
    var rayTracing = RayTracing.scenes

    /// Renderer.encodeBetween makes extra frames (see FrameInterpolation.swift). Costs memory and GPU time, so it is off unless asked for.
    var frameInterpolation = false
    /// Times every group of passes into `RenderStats.passes`. Costs next to nothing, but only useful for a test display.
    var measuresPasses = false
}

/// Ready-made picture settings. `apply` leaves the player's own switches (vivid, frame rate, upscaler) alone.
enum RenderTier: String, CaseIterable, Codable {
    case light, balanced, lush, cinematic
    func apply(to s: inout RenderSettings) {
        s.shadows = true; s.bloom = true; s.autoExposure = true; s.lens = true; s.godRays = self != .light
        s.dynamicResolution = self == .light || self == .balanced
        switch self {
        case .light: s.renderScale = 0.5; s.grassDensity = 0.4; s.detail = 0.5; s.occlusion = 0; s.softShadows = 0; s.reflections = 0; s.haze = 0
        case .balanced: s.renderScale = 0.6; s.grassDensity = 1; s.detail = 1; s.occlusion = 0.5; s.softShadows = 0.5; s.reflections = 0.5; s.haze = 0.5
        case .lush: s.renderScale = 0.67; s.grassDensity = 1; s.detail = 1; s.occlusion = 0.7; s.softShadows = 0.7; s.reflections = 0.7; s.haze = 0.7
        case .cinematic: s.renderScale = 0.77; s.grassDensity = 1; s.detail = 1; s.occlusion = 1; s.softShadows = 1; s.reflections = 1; s.haze = 1
        }
    }
}

/// What this frame spends on each effect: the settings, held back by the savings ladder.
struct EffectPlan {
    var occlusionSlices: Float = 0, occlusionSteps: Float = 0, contactSteps: Float = 0
    var shadowSamples: Float = 0, reflectionSteps: Float = 0, hazeSteps: Float = 0, picturePlanes: Float = 1
    var grass: Float = 1, bloomLevels: Float = 6, farShadowInterval = 2

    init(_ s: RenderSettings, savings: Int) {
        let step = min(savings, 3), share: Float = [1, 0.55, 0, 0][step]
        func pick(_ amount: Float, _ share: Float, _ low: Float, _ high: Float) -> Float { amount * share <= 0.01 ? 0 : lerp(low, high, clamp(amount * share, 0, 1)).rounded() }
        let ao: Float = [1, 0.6, 0.5, 0][step]
        occlusionSlices = pick(s.occlusion, ao, 1, 3); occlusionSteps = pick(s.occlusion, ao, 2, 5); contactSteps = s.shadows ? pick(s.occlusion, share, 6, 14) : 0
        shadowSamples = s.shadows ? pick(s.softShadows, share, 6, 18) : 0; reflectionSteps = pick(s.reflections, share, 6, 20)
        hazeSteps = pick(s.haze, share, 8, 28); picturePlanes = s.detail > 0.75 && step < 3 ? 2 : 1
        grass = [1, 0.85, 0.7, 0.45][step]; bloomLevels = [6, 6, 5, 4][step]; farShadowInterval = step == 0 ? 2 : 4
    }
    var usesOcclusion: Bool { occlusionSlices > 0 || contactSteps > 0 }
}

/// The parts of a frame that `RenderStats` times separately.
enum RenderPass: Int, CaseIterable {
    case shadows, rays, world, occlusion, haze, blended, upscale, lens, post, interpolation
    var title: String { ["Shadows", "Ray tracing", "World", "Occlusion", "Haze", "Water and sparks", "MetalFX", "Lens", "Glow and grade", "Extra frame"][rawValue] }
}

struct RenderStats {
    var activeUpscaler: UpscalerMode = .off; var internalSize = SIMD2<Int>(0, 0), outputSize = SIMD2<Int>(0, 0); var gpuMilliseconds: Float = 0; var drawCalls = 0, triangles = 0; var shadowTriangles = 0, grassTriangles = 0
    var savings = 0                                 // LoadShedder.step: 0 = everything on ... 4 = too slow for temporal upscaling
    var allocatedMegabytes: Float = 0               // all the app's Metal memory, MetalFX included
    var rays: Float = 0, rayMegabytes: Float = 0    // how much of ray tracing is on, 0...1, and its memory
    var hidden = 0                                  // things in view that were not drawn because others stand in front of them
    var latePieces = 0                              // things in view drawn simpler than wanted because their detail is still on its way
    /// Smoothed GPU milliseconds per `RenderPass`, in its order. Empty unless `measuresPasses` is on and the GPU can time passes.
    /// Where passes overlap on the GPU, each moment counts once, so these add up to about `gpuMilliseconds`. Timing itself costs a little.
    var passes: [Float] = []
    /// One line per pass that took any time, for a test display.
    var passReport: String {
        zip(RenderPass.allCases, passes).filter { $1 > 0.005 }.map { "\($0.title) " + String(format: "%.2f", $1) }.joined(separator: "  ")
    }
}

enum RendererError: Error { case noDevice, shader(String), resource(String) }
