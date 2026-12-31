import Foundation
import Metal
import os

/// Reads the GPU's own clock at the edges of every pass. Used only while `RenderSettings.measuresPasses` is on.
final class PassTimer {
    nonisolated private static let slots = 48, clocks = 3                          // per frame: passes, and clock readings of each
    private var buffers: [MTLCounterSampleBuffer] = []
    private var active = false, frame = 0, marks = Marks()
    private let latest = Latest()
    nonisolated private struct Mark { var pass: RenderPass, screen: Bool }
    nonisolated private final class Marks: Sendable { let list = OSAllocatedUnfairLock(initialState: [Mark]()) }
    nonisolated private final class Latest: Sendable { let values = OSAllocatedUnfairLock(initialState: [Float]()) }
    nonisolated private struct Reading: @unchecked Sendable { let buffer: MTLCounterSampleBuffer }       // only read after its frame has finished

    init(device: MTLDevice) {
        guard device.supportsCounterSampling(.atStageBoundary), let set = device.counterSets?.first(where: { $0.name == MTLCommonCounterSet.timestamp.rawValue }) else { return }
        let d = MTLCounterSampleBufferDescriptor(); d.counterSet = set; d.storageMode = .shared; d.sampleCount = Self.slots * Self.clocks; d.label = "pass times"
        buffers = (0..<3).compactMap { _ in try? device.makeCounterSampleBuffer(descriptor: d) }
    }
    var smoothed: [Float] { latest.values.withLock { $0 } }

    /// Readings are collected when the command buffer is done, including those of passes added to it after `encode`.
    func begin(_ wanted: Bool, frame: Int, _ cb: MTLCommandBuffer) {
        active = wanted && buffers.count == 3; self.frame = frame % 3
        guard active else { latest.values.withLock { $0 = [] }; return }
        marks = Marks(); let reading = Reading(buffer: buffers[self.frame]), box = marks, latest = latest
        cb.addCompletedHandler { @Sendable _ in
            let marks = box.list.withLock { $0 }; guard !marks.isEmpty else { return }
            guard let data = try? reading.buffer.resolveCounterRange(0..<(marks.count * Self.clocks)) else { return }
            var spent = [Float](repeating: 0, count: RenderPass.allCases.count)
            data.withUnsafeBytes { raw in
                let t = raw.bindMemory(to: MTLCounterResultTimestamp.self); var last: UInt64 = 0
                for (k, m) in marks.enumerated() {
                    // Passes overlap; each is charged only for the time after the one before it had finished. What no pass explains is MetalFX.
                    let start = t[k * 3 + (m.screen ? 1 : 0)].timestamp, end = t[k * 3 + 2].timestamp; guard start != MTLCounterErrorValue, end != MTLCounterErrorValue, end >= start else { continue }
                    if last > 0, start > last, m.pass.rawValue > RenderPass.upscale.rawValue { spent[(m.pass == .interpolation ? m.pass : .upscale).rawValue] += Float(start - last) / 1e6 }
                    spent[m.pass.rawValue] += Float(end > max(start, last) ? end - max(start, last) : 0) / 1e6; last = max(last, end)
                }
            }
            let times = spent
            latest.values.withLock { old in old = old.count == times.count ? zip(old, times).map { $0 + ($1 - $0) * 0.1 } : times }
        }
    }
    private func mark(_ pass: RenderPass) -> Int? { marks.list.withLock { l in guard l.count < Self.slots else { return nil }; l.append(Mark(pass: pass, screen: false)); return l.count - 1 } }
    func compute(_ cb: MTLCommandBuffer, _ pass: RenderPass) -> MTLComputeCommandEncoder? {
        let d = MTLComputePassDescriptor()
        if active, let a = d.sampleBufferAttachments[0], let k = mark(pass) { a.sampleBuffer = buffers[frame]; a.startOfEncoderSampleIndex = k * Self.clocks; a.endOfEncoderSampleIndex = k * Self.clocks + 2 }
        return cb.makeComputeCommandEncoder(descriptor: d)
    }
    func accelerate(_ cb: MTLCommandBuffer, _ pass: RenderPass) -> MTLAccelerationStructureCommandEncoder? {
        let d = MTLAccelerationStructurePassDescriptor()
        if active, let a = d.sampleBufferAttachments[0], let k = mark(pass) { a.sampleBuffer = buffers[frame]; a.startOfEncoderSampleIndex = k * Self.clocks; a.endOfEncoderSampleIndex = k * Self.clocks + 2 }
        return cb.makeAccelerationStructureCommandEncoder(descriptor: d)
    }
    func measure(_ d: MTLRenderPassDescriptor, _ pass: RenderPass, screen: Bool) {
        guard active, let a = d.sampleBufferAttachments[0], let k = marks.list.withLock({ l -> Int? in guard l.count < Self.slots else { return nil }; l.append(Mark(pass: pass, screen: screen)); return l.count - 1 }) else { return }
        let i = k * Self.clocks
        a.sampleBuffer = buffers[frame]; a.startOfVertexSampleIndex = i; a.startOfFragmentSampleIndex = i + 1; a.endOfFragmentSampleIndex = i + 2; a.endOfVertexSampleIndex = MTLCounterDontSample
    }
}
