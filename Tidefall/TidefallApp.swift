import SwiftUI
import Combine
import GameController

@main
struct TidefallApp: App {
    @StateObject private var session = Session()
    @Environment(\.scenePhase) private var phase
    private let frames = Timer.publish(every:1.0/60, on:.main, in:.common).autoconnect()

    var body: some Scene {
        #if os(macOS)
        Window("Tidefall", id: "game") {
            game.frame(minWidth:720,minHeight:360)
                .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
                    session.clearKeys()
                }
        }
        #else
        WindowGroup {
            game
                .onReceive(NotificationCenter.default.publisher(for: .GCKeyboardDidConnect)) { _ in
                    session.keyboard.connect(to: session)
                }
                .onReceive(NotificationCenter.default.publisher(for: .GCKeyboardDidDisconnect)) { _ in
                    session.keyboard.disconnect(from: session)
                }
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
        }
        #endif
    }

    private var game: some View {
        TidefallView(game:session, live:true)
            .onAppear {
                if CommandLine.arguments.contains("--ice") { session.select(.ice) }
                session.keyboard.connect(to: session)
                // Compile the Mac shader before the first launch. Textures follow the selected course.
                _ = Seascape.ocean
            }
            .onDisappear { session.keyboard.disconnect(from: session) }
            .onReceive(frames) { _ in session.advance(to:ProcessInfo.processInfo.systemUptime) }
            .onChange(of:phase) { _,p in session.active(p == .active) }
    }
}
