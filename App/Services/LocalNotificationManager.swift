import Foundation
import UserNotifications

/// Evaluates local usage milestones and posts on-device `UNUserNotificationCenter` alerts.
public enum LocalNotificationManager {
    public static func requestAuthorization(completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                completion(granted)
            }
        }
    }

    public static func evaluateAndNotifyIfNeeded(
        state: inout PersistedUsageState,
        planSummary: PlanSummary,
        todaySummary: RangeSummary,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        var prefs = state.settings.notifications
        guard prefs.enabled else { return false }

        let cycleStartTs = planSummary.cycleWindow.start.timeIntervalSince1970
        if let lastCycleTs = prefs.lastNotifiedCycleStartTimestamp, abs(lastCycleTs - cycleStartTs) > 60 {
            // New billing cycle: clear cycle-level milestones
            prefs.notifiedMilestones.removeAll { !$0.hasPrefix("daily:") }
        }
        prefs.lastNotifiedCycleStartTimestamp = cycleStartTs

        var didMutate = false

        // Plan percentage milestones
        if planSummary.planLimitBytes > 0 {
            let usedPercent = Double(planSummary.totalCellularBytes) / Double(planSummary.planLimitBytes) * 100.0
            let checks: [(enabled: Bool, threshold: Double, key: String, title: String, body: String)] = [
                (
                    prefs.threshold100Enabled,
                    100.0,
                    "100",
                    "Mobile Data Limit Reached",
                    "You have used 100% of your \(DataUnits.format(planSummary.planLimitBytes).combined) monthly mobile plan."
                ),
                (
                    prefs.threshold90Enabled,
                    90.0,
                    "90",
                    "90% of Mobile Plan Used",
                    "\(DataUnits.format(planSummary.remainingBytes).combined) remaining until reset."
                ),
                (
                    prefs.threshold80Enabled,
                    80.0,
                    "80",
                    "80% of Mobile Plan Used",
                    "\(DataUnits.format(planSummary.remainingBytes).combined) remaining in your current cycle."
                )
            ]

            for item in checks {
                if item.enabled && usedPercent >= item.threshold && !prefs.notifiedMilestones.contains(item.key) {
                    scheduleLocalNotification(id: "dataly.milestone.\(item.key)", title: item.title, body: item.body)
                    prefs.notifiedMilestones.append(item.key)
                    didMutate = true
                    break // notify highest crossed milestone at once
                }
            }
        }

        // Pace / forecast alert
        if prefs.paceAlertEnabled,
           case .overPace(let estOver) = planSummary.forecast,
           !prefs.notifiedMilestones.contains("pace") {
            scheduleLocalNotification(
                id: "dataly.milestone.pace",
                title: "Above Monthly Data Pace",
                body: "At your current rate, estimated usage may exceed your plan by ~\(DataUnits.format(estOver).combined) before reset."
            )
            prefs.notifiedMilestones.append("pace")
            didMutate = true
        }

        // Daily cellular spike alert
        if prefs.dailyCellularLimitGB > 0 {
            let dailyLimitBytes = UInt64(prefs.dailyCellularLimitGB * DataUnits.bytesPerGB)
            if todaySummary.cellularBytes >= dailyLimitBytes {
                let dayKey = dayIdentifier(for: referenceDate, calendar: calendar)
                let milestoneKey = "daily:\(dayKey)"
                if !prefs.notifiedMilestones.contains(milestoneKey) {
                    scheduleLocalNotification(
                        id: "dataly.daily.\(dayKey)",
                        title: "Daily Mobile Data Alert",
                        body: "Today's cellular usage reached \(DataUnits.format(todaySummary.cellularBytes).combined)."
                    )
                    prefs.notifiedMilestones.removeAll { $0.hasPrefix("daily:") }
                    prefs.notifiedMilestones.append(milestoneKey)
                    didMutate = true
                }
            }
        }

        if didMutate {
            state.settings.notifications = prefs
        }
        return didMutate
    }

    private static func dayIdentifier(for date: Date, calendar: Calendar) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(comps.year ?? 0)-\(comps.month ?? 0)-\(comps.day ?? 0)"
    }

    private static func scheduleLocalNotification(id: String, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
