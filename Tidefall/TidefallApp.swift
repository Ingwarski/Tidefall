import SwiftUI
import Combine

@main
struct TidefallApp: App {
    @StateObject private var session = Session()
    @Environment(\.scenePhase) private var phase
    private let frames = Timer.publish(every:1.0/60, on:.main, in:.common).autoconnect()
    var body: some Scene {
        WindowGroup {
            TidefallView(game:session)
                .onReceive(frames) { _ in session.advance(to:ProcessInfo.processInfo.systemUptime) }
                .onChange(of:phase) { _,p in session.active(p == .active) }
                #if os(iOS)
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
                #else
                .frame(minWidth:720,minHeight:360)
                #endif
        }
    }
}
