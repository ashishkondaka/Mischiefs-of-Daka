import Foundation

/// One line of numbers a second, for judging the game on a real phone: `performance.csv` in the app's Documents folder. It is started again at every launch,
/// the one before is kept as `performance-before.csv`, and nothing ever leaves the device.
final class PerformanceLog {
    struct Line { var region: Int, fps, slowest, cpu, gpu: Double, stats: RenderStats }
    private var file: FileHandle?, began = Date(), lines = 0
    private static let limit = 4 * 3600                     // seconds; about a megabyte

    static var folder: URL? {
        #if os(iOS)
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        #else
        FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first?.appending(path: "Logs/Mischiefs of Daka")
        #endif
    }

    func add(_ l: Line) {
        if file == nil { open() }
        guard let file, lines < Self.limit else { return }
        let s = l.stats; lines += 1
        write(String(format: "%.0f,%d,%.1f,%.1f,%.2f,%.2f,%@,%.0f,%.0f,%d,%d,%dx%d,%d\n", Date().timeIntervalSince(began), l.region + 1, l.fps, l.slowest, l.cpu, l.gpu, Platform.heat, Platform.footprint(), s.allocatedMegabytes,
                     s.drawCalls, s.triangles, s.internalSize.x, s.internalSize.y, s.savings), to: file)
    }
    func close() { try? file?.close(); file = nil }

    private func open() {
        guard let folder = Self.folder else { return }
        let now = folder.appending(path: "performance.csv")
        if lines > 0 { file = try? FileHandle(forWritingTo: now); _ = try? file?.seekToEnd(); return }      // back from the background
        let old = folder.appending(path: "performance-before.csv"), files = FileManager.default
        try? files.createDirectory(at: folder, withIntermediateDirectories: true)
        try? files.removeItem(at: old); try? files.moveItem(at: now, to: old)
        guard files.createFile(atPath: now.path, contents: nil), let made = try? FileHandle(forWritingTo: now) else { return }
        file = made; began = Date()
        write("seconds,world,fps,slowest frame ms,cpu ms,gpu ms,heat,memory MB,graphics memory MB,draws,triangles,drawn at,saving step\n", to: made)
    }
    private func write(_ text: String, to file: FileHandle) { try? file.write(contentsOf: Data(text.utf8)) }
}
