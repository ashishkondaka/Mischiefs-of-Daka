import SwiftUI

@main enum Launcher {
    static func main() {
        #if os(macOS)
        if UIShot.runIfAsked(CommandLine.arguments) { return }
        #endif
        TumblewickApp.main()
    }
}

struct TumblewickApp: App {
    #if os(macOS)
    @State private var session = Rehearsal.makeSession()
    #else
    @State private var session = GameSession()
    #endif
    @Environment(\.scenePhase) private var phase
    #if os(macOS) || DEBUG
    private let demo = CommandLine.arguments.contains("-demo")
    #else
    private let demo = false
    #endif

    var body: some Scene {
        #if os(iOS)
        WindowGroup {
            RootView(session: session, startPlaying: demo)
                .statusBarHidden().persistentSystemOverlays(.hidden).defersSystemGestures(on: .all).preferredColorScheme(.dark)
                .onChange(of: phase) { _, now in
                    switch now {
                    case .active: session.enterForeground()
                    case .inactive: session.resignActive()
                    default: session.enterBackground()
                    }
                }
        }
        #else
        Window("Mischiefs of Daka", id: "game") {
            RootView(session: session, startPlaying: demo).frame(minWidth: 320, minHeight: 320).preferredColorScheme(.dark)
                .task { await Rehearsal.run(session) }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in session.enterBackground() }
                .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in session.input.releaseAll() }
        }
        .defaultSize(width: 1280, height: 720)
        #endif
    }
}
