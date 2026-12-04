import Foundation

/// Computes billing cycle windows and remaining days for a monthly data plan.
public struct BillingCycleWindow: Equatable {
    public let start: Date
    public let end: Date
    public let totalDays: Int
    public let daysElapsed: Int
    public let daysRemaining: Int
    public let elapsedFraction: Double

    public var resetSummaryText: String {
        if daysRemaining == 0 {
            return "Resets today"
        } else if daysRemaining == 1 {
            return "Resets in 1 day"
        } else {
            return "Resets in \(daysRemaining) days"
        }
    }
}

public enum BillingCycle {
    /// Calculates the active billing cycle window containing `referenceDate` for a configured reset day (1...31).
    public static func currentWindow(
        resetDay: Int,
        referenceDate: Date,
        calendar: Calendar = .current
    ) -> BillingCycleWindow {
        let clampedDay = min(max(resetDay, 1), 31)
        let refStart = calendar.startOfDay(for: referenceDate)
        let refComponents = calendar.dateComponents([.year, .month, .day], from: refStart)
        let year = refComponents.year ?? 2026
        let month = refComponents.month ?? 1
        let day = refComponents.day ?? 1

        let thisMonthReset = clampedDate(year: year, month: month, desiredDay: clampedDay, calendar: calendar)

        let cycleStart: Date
        let cycleEnd: Date

        if refStart >= thisMonthReset {
            cycleStart = thisMonthReset
            let nextMonthDate = calendar.date(byAdding: .month, value: 1, to: monthAnchor(year: year, month: month, calendar: calendar)) ?? refStart
            let nextComps = calendar.dateComponents([.year, .month], from: nextMonthDate)
            cycleEnd = clampedDate(year: nextComps.year ?? year, month: nextComps.month ?? month, desiredDay: clampedDay, calendar: calendar)
        } else {
            cycleEnd = thisMonthReset
            let prevMonthDate = calendar.date(byAdding: .month, value: -1, to: monthAnchor(year: year, month: month, calendar: calendar)) ?? refStart
            let prevComps = calendar.dateComponents([.year, .month], from: prevMonthDate)
            cycleStart = clampedDate(year: prevComps.year ?? year, month: prevComps.month ?? month, desiredDay: clampedDay, calendar: calendar)
        }

        let totalDays = max(1, calendar.dateComponents([.day], from: cycleStart, to: cycleEnd).day ?? 30)
        let daysElapsed = max(0, min(totalDays, calendar.dateComponents([.day], from: cycleStart, to: refStart).day ?? 0))
        let daysRemaining = max(0, calendar.dateComponents([.day], from: refStart, to: cycleEnd).day ?? 0)

        let totalSeconds = max(1, cycleEnd.timeIntervalSince(cycleStart))
        let elapsedSeconds = max(0, min(totalSeconds, referenceDate.timeIntervalSince(cycleStart)))
        let elapsedFraction = elapsedSeconds / totalSeconds

        return BillingCycleWindow(
            start: cycleStart,
            end: cycleEnd,
            totalDays: totalDays,
            daysElapsed: daysElapsed,
            daysRemaining: daysRemaining,
            elapsedFraction: elapsedFraction
        )
    }

    private static func monthAnchor(year: Int, month: Int, calendar: Calendar) -> Date {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = 1
        return calendar.date(from: comps) ?? Date()
    }

    private static func clampedDate(year: Int, month: Int, desiredDay: Int, calendar: Calendar) -> Date {
        let anchor = monthAnchor(year: year, month: month, calendar: calendar)
        let dayCount = calendar.range(of: .day, in: .month, for: anchor)?.count ?? 28
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = min(desiredDay, dayCount)
        return calendar.startOfDay(for: calendar.date(from: comps) ?? anchor)
    }
}
