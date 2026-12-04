import SwiftUI

@main
struct DatalyApp: App {
    @StateObject private var engine = UsageTrackerEngine()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        UsageTrackerEngine.registerBackgroundTask()
    }

    var body: some Scene {
        WindowGroup {
            MainDashboardView(engine: engine)
                .onChange(of: scenePhase) { newPhase in
                    switch newPhase {
                    case .active:
                        engine.startForegroundPolling()
                    case .background:
                        engine.stopForegroundPolling()
                        UsageTrackerEngine.scheduleBackgroundRefresh()
                    case .inactive:
                        break
                    @unknown default:
                        break
                    }
                }
        }
    }
}
