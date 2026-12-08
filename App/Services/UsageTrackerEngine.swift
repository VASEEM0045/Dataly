import Foundation
import Combine
import BackgroundTasks
import WidgetKit

@MainActor
public final class UsageTrackerEngine: ObservableObject {
    public static let backgroundTaskIdentifier = "com.vntm.datatracker.refresh"

    @Published public private(set) var state: PersistedUsageState
    @Published public private(set) var planSummary: PlanSummary
    @Published public private(set) var todaySummary: RangeSummary
    @Published public private(set) var monthSummary: RangeSummary
    @Published public private(set) var projectionSummary: ProjectionSummary
    @Published public private(set) var advancedAnalytics: AdvancedAnalyticsSummary
    @Published public private(set) var lastUpdated: Date = Date()

    private let store: SharedUsageStore
    private var timerCancellable: AnyCancellable?

    public init(store: SharedUsageStore = .shared) {
        self.store = store
        let initial = store.loadState()
        let now = Date()
        self.state = initial
        self.planSummary = UsageAnalytics.planSummary(for: initial, referenceDate: now)
        self.todaySummary = UsageAnalytics.rangeSummary(for: initial, range: .today, referenceDate: now)
        self.monthSummary = UsageAnalytics.rangeSummary(for: initial, range: .thisMonth, referenceDate: now)
        self.projectionSummary = UsageAnalytics.projectionSummary(for: initial, referenceDate: now)
        self.advancedAnalytics = UsageAnalytics.advancedAnalytics(for: initial, referenceDate: now)
    }

    public func startForegroundPolling() {
        refreshNow(reloadWidgets: false)
        timerCancellable?.cancel()
        timerCancellable = Timer.publish(every: 15, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.refreshNow(reloadWidgets: false)
            }
    }

    public func stopForegroundPolling() {
        timerCancellable?.cancel()
        timerCancellable = nil
        WidgetCenter.shared.reloadAllTimelines()
    }

    public func refreshNow(reloadWidgets: Bool = true) {
        let now = Date()
        let updated = store.sampleAndUpdate(at: now)
        applyStateAndCheckNotifications(updated, at: now)
        if reloadWidgets {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    public func saveSettings(
        carrierName: String,
        planLimitGB: Double,
        resetDay: Int,
        manualCycleUsedGB: Double?
    ) {
        let now = Date()
        let bucketsSnapshot = state.hourlyBuckets
        let updated = store.updateSettings { settings in
            let trimmed = carrierName.trimmingCharacters(in: .whitespacesAndNewlines)
            settings.carrierName = trimmed.isEmpty ? "Mobile Plan" : trimmed
            settings.planLimitGB = max(0, planLimitGB)
            settings.resetDay = min(max(resetDay, 1), 31)

            if let manualTotalGB = manualCycleUsedGB {
                let cycle = BillingCycle.currentWindow(resetDay: settings.resetDay, referenceDate: now)
                let cycleStartTs = cycle.start.timeIntervalSince1970
                let cycleEndTs = cycle.end.timeIntervalSince1970
                let currentRecordedBytes = bucketsSnapshot
                    .filter { $0.hourStartTimestamp >= cycleStartTs && $0.hourStartTimestamp < cycleEndTs }
                    .reduce(UInt64(0)) { $0 + $1.cellularBytes }

                let desiredTotalBytes = UInt64(max(0, manualTotalGB) * DataUnits.bytesPerGB)
                settings.manualCellularOffsetBytes = desiredTotalBytes > currentRecordedBytes
                    ? (desiredTotalBytes - currentRecordedBytes)
                    : 0
                settings.manualOffsetCycleStartTimestamp = cycleStartTs
            }
        }
        applyStateAndCheckNotifications(updated, at: now)
        WidgetCenter.shared.reloadAllTimelines()
    }

    public func updateAppearance(_ mode: AppearanceMode) {
        let now = Date()
        let updated = store.updateSettings { settings in
            settings.appearanceMode = mode
        }
        applyState(updated, at: now)
    }

    public func updateTheme(_ theme: AppThemeStyle) {
        let now = Date()
        let updated = store.updateSettings { settings in
            settings.themeStyle = theme
        }
        applyState(updated, at: now)
    }

    public func updateNotifications(_ notifications: NotificationPreferences) {
        let now = Date()
        let updated = store.updateSettings { settings in
            settings.notifications = notifications
        }
        applyStateAndCheckNotifications(updated, at: now)
    }

    public func exportBackupJSON() throws -> Data {
        try BackupCodec.encodeJSON(state: state, at: Date())
    }

    public func exportUsageCSV() -> String {
        BackupCodec.exportCSV(state: state)
    }

    public func restoreBackup(from data: Data) throws {
        let decoded = try BackupCodec.decodeJSON(from: data)
        let now = Date()
        let restored = store.restoreState(decoded)
        applyState(restored, at: now)
        WidgetCenter.shared.reloadAllTimelines()
    }

    public func resetRecordedData() {
        let now = Date()
        let updated = store.resetRecordedHistory()
        applyState(updated, at: now)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func applyStateAndCheckNotifications(_ newState: PersistedUsageState, at date: Date) {
        var working = newState
        let plan = UsageAnalytics.planSummary(for: working, referenceDate: date)
        let today = UsageAnalytics.rangeSummary(for: working, range: .today, referenceDate: date)
        if LocalNotificationManager.evaluateAndNotifyIfNeeded(
            state: &working,
            planSummary: plan,
            todaySummary: today,
            referenceDate: date
        ) {
            let finalState = store.updateSettings { settings in
                settings.notifications = working.settings.notifications
            }
            applyState(finalState, at: date)
        } else {
            applyState(working, at: date)
        }
    }

    private func applyState(_ newState: PersistedUsageState, at date: Date) {
        self.state = newState
        self.planSummary = UsageAnalytics.planSummary(for: newState, referenceDate: date)
        self.todaySummary = UsageAnalytics.rangeSummary(for: newState, range: .today, referenceDate: date)
        self.monthSummary = UsageAnalytics.rangeSummary(for: newState, range: .thisMonth, referenceDate: date)
        self.projectionSummary = UsageAnalytics.projectionSummary(for: newState, referenceDate: date)
        self.advancedAnalytics = UsageAnalytics.advancedAnalytics(for: newState, referenceDate: date)
        self.lastUpdated = date
    }

    // MARK: - Background Refresh

    public static func registerBackgroundTask() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: backgroundTaskIdentifier, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handleBackgroundRefresh(task: refreshTask)
        }
    }

    public static func scheduleBackgroundRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: backgroundTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    private static func handleBackgroundRefresh(task: BGAppRefreshTask) {
        scheduleBackgroundRefresh()
        task.expirationHandler = {
            task.setTaskCompleted(success: false)
        }
        DispatchQueue.global(qos: .utility).async {
            let now = Date()
            var updated = SharedUsageStore.shared.sampleAndUpdate(at: now)
            let plan = UsageAnalytics.planSummary(for: updated, referenceDate: now)
            let today = UsageAnalytics.rangeSummary(for: updated, range: .today, referenceDate: now)
            if LocalNotificationManager.evaluateAndNotifyIfNeeded(
                state: &updated,
                planSummary: plan,
                todaySummary: today,
                referenceDate: now
            ) {
                SharedUsageStore.shared.updateSettings { settings in
                    settings.notifications = updated.settings.notifications
                }
            }
            WidgetCenter.shared.reloadAllTimelines()
            task.setTaskCompleted(success: true)
        }
    }
}
