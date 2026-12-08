import Foundation

public enum ForecastStatus: Equatable {
    case noPlanConfigured
    case insufficientData
    case onTrack(estimatedRemainingAtResetBytes: UInt64)
    case overPace(estimatedOverageBytes: UInt64)

    public var isEstimated: Bool {
        switch self {
        case .onTrack, .overPace:
            return true
        case .noPlanConfigured, .insufficientData:
            return false
        }
    }
}

public struct RemainingChartPoint: Equatable {
    public let dayIndex: Int
    public let date: Date
    public let remainingGB: Double
    public let isEstimated: Bool

    public init(dayIndex: Int, date: Date, remainingGB: Double, isEstimated: Bool) {
        self.dayIndex = dayIndex
        self.date = date
        self.remainingGB = remainingGB
        self.isEstimated = isEstimated
    }
}

public struct UsageBarItem: Equatable, Identifiable {
    public let id: Int
    public let label: String
    public let shortLabel: String
    public let date: Date
    public let cellularBytes: UInt64
    public let wifiBytes: UInt64
    public let isFuture: Bool
    public let hasCatchUpGap: Bool

    public func bytes(for filter: UsageFilter) -> UInt64 {
        switch filter {
        case .all:
            return cellularBytes + wifiBytes
        case .cellular:
            return cellularBytes
        case .wifi:
            return wifiBytes
        }
    }

    public init(
        id: Int,
        label: String,
        shortLabel: String,
        date: Date,
        cellularBytes: UInt64,
        wifiBytes: UInt64,
        isFuture: Bool,
        hasCatchUpGap: Bool
    ) {
        self.id = id
        self.label = label
        self.shortLabel = shortLabel
        self.date = date
        self.cellularBytes = cellularBytes
        self.wifiBytes = wifiBytes
        self.isFuture = isFuture
        self.hasCatchUpGap = hasCatchUpGap
    }
}

public struct PlanSummary: Equatable {
    public let cycleWindow: BillingCycleWindow
    public let planLimitBytes: UInt64
    public let recordedCellularBytes: UInt64
    public let manualOffsetBytes: UInt64
    public let totalCellularBytes: UInt64
    public let remainingBytes: UInt64
    public let remainingFraction: Double
    public let expectedRemainingFraction: Double
    public let forecast: ForecastStatus
    public let recordedPoints: [RemainingChartPoint]
    public let estimatedEndPoint: RemainingChartPoint?
    public let consumedPoints: [RemainingChartPoint]
    public let cycleBars: [UsageBarItem]

    public var remainingPercent: Int {
        Int((remainingFraction * 100.0).rounded())
    }
}

public struct RangeSummary: Equatable {
    public let cellularBytes: UInt64
    public let wifiBytes: UInt64
    public let bars: [UsageBarItem]
    public let hasCatchUpGaps: Bool

    public var totalBytes: UInt64 {
        cellularBytes + wifiBytes
    }

    public func bytes(for filter: UsageFilter) -> UInt64 {
        switch filter {
        case .all: return totalBytes
        case .cellular: return cellularBytes
        case .wifi: return wifiBytes
        }
    }

    public var wifiCoverageFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(wifiBytes) / Double(totalBytes)
    }

    public var wifiCoveragePercent: Int {
        Int((wifiCoverageFraction * 100.0).rounded())
    }
}

public struct ProjectionPoint: Equatable, Identifiable {
    public let id: Int
    public let dayOffset: Int
    public let label: String
    public let cellularGB: Double
    public let wifiGB: Double
    public let totalGB: Double
    public let isEstimated: Bool

    public func valueGB(for filter: UsageFilter) -> Double {
        switch filter {
        case .all: return totalGB
        case .cellular: return cellularGB
        case .wifi: return wifiGB
        }
    }
}

public struct ProjectionHorizon: Equatable, Identifiable {
    public let id: Int
    public let title: String
    public let days: Int
    public let cellularBytes: UInt64
    public let wifiBytes: UInt64

    public var totalBytes: UInt64 {
        cellularBytes + wifiBytes
    }

    public func bytes(for filter: UsageFilter) -> UInt64 {
        switch filter {
        case .all: return totalBytes
        case .cellular: return cellularBytes
        case .wifi: return wifiBytes
        }
    }
}

public struct ProjectionSummary: Equatable {
    public let activeDaysCount: Int
    public let trackedHours: Double
    public let hasReliableBaseline: Bool
    public let avgDailyCellularBytes: UInt64
    public let avgDailyWifiBytes: UInt64
    public let avgDailyTotalBytes: UInt64
    public let cycleWindow: BillingCycleWindow
    public let projectedCycleEndCellularBytes: UInt64
    public let projectedCycleEndWifiBytes: UInt64
    public let projectedCycleEndTotalBytes: UInt64
    public let estimatedDaysUntilCapHit: Double?
    public let horizons: [ProjectionHorizon]
    public let trajectoryPoints: [ProjectionPoint]

    public func avgDailyBytes(for filter: UsageFilter) -> UInt64 {
        switch filter {
        case .all: return avgDailyTotalBytes
        case .cellular: return avgDailyCellularBytes
        case .wifi: return avgDailyWifiBytes
        }
    }

    public func projectedCycleEndBytes(for filter: UsageFilter) -> UInt64 {
        switch filter {
        case .all: return projectedCycleEndTotalBytes
        case .cellular: return projectedCycleEndCellularBytes
        case .wifi: return projectedCycleEndWifiBytes
        }
    }
}

public struct TimeOfDayBucket: Equatable, Identifiable {
    public let id: Int
    public let title: String
    public let subtitle: String
    public let cellularBytes: UInt64
    public let wifiBytes: UInt64

    public var totalBytes: UInt64 { cellularBytes + wifiBytes }

    public func bytes(for filter: UsageFilter) -> UInt64 {
        switch filter {
        case .all: return totalBytes
        case .cellular: return cellularBytes
        case .wifi: return wifiBytes
        }
    }
}

public struct WeekdayAverage: Equatable, Identifiable {
    public let id: Int // 1=Sun ... 7=Sat
    public let shortName: String
    public let avgCellularBytes: UInt64
    public let avgWifiBytes: UInt64

    public var avgTotalBytes: UInt64 { avgCellularBytes + avgWifiBytes }

    public func bytes(for filter: UsageFilter) -> UInt64 {
        switch filter {
        case .all: return avgTotalBytes
        case .cellular: return avgCellularBytes
        case .wifi: return avgWifiBytes
        }
    }
}

public struct DailyHistoryEntry: Equatable, Identifiable {
    public let id: TimeInterval
    public let date: Date
    public let cellularBytes: UInt64
    public let wifiBytes: UInt64
    public let hasCatchUpGap: Bool

    public var totalBytes: UInt64 { cellularBytes + wifiBytes }

    public func bytes(for filter: UsageFilter) -> UInt64 {
        switch filter {
        case .all: return totalBytes
        case .cellular: return cellularBytes
        case .wifi: return wifiBytes
        }
    }
}

public struct AdvancedAnalyticsSummary: Equatable {
    public let allTimeCellularBytes: UInt64
    public let allTimeWifiBytes: UInt64
    public let todayCellularBytes: UInt64
    public let todayWifiBytes: UInt64
    public let cycleCellularBytes: UInt64
    public let cycleWifiBytes: UInt64
    public let rolling7DayAvgCellularBytes: UInt64
    public let rolling7DayAvgWifiBytes: UInt64
    public let peakDay: DailyHistoryEntry?
    public let peakHourLabel: String?
    public let peakHourBytes: UInt64
    public let timeOfDayBuckets: [TimeOfDayBucket]
    public let weekdayAverages: [WeekdayAverage]
    public let dailyHistory: [DailyHistoryEntry]

    public var allTimeTotalBytes: UInt64 { allTimeCellularBytes + allTimeWifiBytes }

    public var allTimeWifiSharePercent: Int {
        guard allTimeTotalBytes > 0 else { return 0 }
        return Int((Double(allTimeWifiBytes) / Double(allTimeTotalBytes) * 100.0).rounded())
    }
}

public enum UsageAnalytics {
    /// Minimum hours of recorded tracking in the active cycle before projecting an estimated reset forecast.
    public static let minimumHoursForForecast: Double = 24.0

    public static func planSummary(
        for state: PersistedUsageState,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> PlanSummary {
        let cycle = BillingCycle.currentWindow(
            resetDay: state.settings.resetDay,
            referenceDate: referenceDate,
            calendar: calendar
        )

        let cycleStartTs = cycle.start.timeIntervalSince1970
        let cycleEndTs = cycle.end.timeIntervalSince1970

        let cycleBuckets = state.hourlyBuckets.filter {
            $0.hourStartTimestamp >= cycleStartTs && $0.hourStartTimestamp < cycleEndTs
        }

        let recordedCellular = cycleBuckets.reduce(UInt64(0)) { $0 + $1.cellularBytes }

        // Only apply manual offset if it belongs to this billing cycle.
        let manualOffset: UInt64
        if let offsetCycleTs = state.settings.manualOffsetCycleStartTimestamp {
            manualOffset = abs(offsetCycleTs - cycleStartTs) <= 60 ? state.settings.manualCellularOffsetBytes : 0
        } else {
            manualOffset = state.settings.manualCellularOffsetBytes
        }

        let totalUsed = recordedCellular + manualOffset
        let limitBytes = state.settings.planLimitBytes

        let remainingBytes: UInt64
        let remainingFraction: Double
        if limitBytes > 0 {
            remainingBytes = limitBytes > totalUsed ? (limitBytes - totalUsed) : 0
            remainingFraction = Double(remainingBytes) / Double(limitBytes)
        } else {
            remainingBytes = 0
            remainingFraction = 0
        }

        let expectedRemainingFraction = max(0, min(1, 1.0 - cycle.elapsedFraction))

        // Build daily burn-down & cumulative consumption curves from cycle start through today.
        let todayStart = calendar.startOfDay(for: referenceDate)
        let currentDayIndex = max(0, min(cycle.totalDays - 1, calendar.dateComponents([.day], from: cycle.start, to: todayStart).day ?? 0))

        var dailyCellular: [Int: UInt64] = [:]
        for bucket in cycleBuckets {
            let bucketDayStart = calendar.startOfDay(for: bucket.hourStart)
            let dayIdx = calendar.dateComponents([.day], from: cycle.start, to: bucketDayStart).day ?? 0
            if dayIdx >= 0 && dayIdx <= currentDayIndex {
                dailyCellular[dayIdx, default: 0] += bucket.cellularBytes
            }
        }

        var points: [RemainingChartPoint] = []
        var consumedPoints: [RemainingChartPoint] = []

        consumedPoints.append(
            RemainingChartPoint(
                dayIndex: 0,
                date: cycle.start,
                remainingGB: Double(manualOffset) / DataUnits.bytesPerGB,
                isEstimated: false
            )
        )

        var runningConsumed = manualOffset
        for idx in 0...currentDayIndex {
            runningConsumed += dailyCellular[idx] ?? 0
            let dayDate = calendar.date(byAdding: .day, value: idx + 1, to: cycle.start) ?? referenceDate
            let pointDate = min(dayDate, referenceDate)
            consumedPoints.append(
                RemainingChartPoint(
                    dayIndex: idx + 1,
                    date: pointDate,
                    remainingGB: Double(runningConsumed) / DataUnits.bytesPerGB,
                    isEstimated: false
                )
            )
        }

        if limitBytes > 0 {
            let startRemainingBytes = limitBytes > manualOffset ? (limitBytes - manualOffset) : 0
            points.append(
                RemainingChartPoint(
                    dayIndex: 0,
                    date: cycle.start,
                    remainingGB: Double(startRemainingBytes) / DataUnits.bytesPerGB,
                    isEstimated: false
                )
            )

            var runningUsed = manualOffset
            for idx in 0...currentDayIndex {
                runningUsed += dailyCellular[idx] ?? 0
                let rem = limitBytes > runningUsed ? (limitBytes - runningUsed) : 0
                let dayDate = calendar.date(byAdding: .day, value: idx + 1, to: cycle.start) ?? referenceDate
                let pointDate = min(dayDate, referenceDate)
                points.append(
                    RemainingChartPoint(
                        dayIndex: idx + 1,
                        date: pointDate,
                        remainingGB: Double(rem) / DataUnits.bytesPerGB,
                        isEstimated: false
                    )
                )
            }
        }

        // Forecast calculation (explicitly marked estimated).
        let forecast: ForecastStatus
        let estimatedEndPoint: RemainingChartPoint?

        if limitBytes == 0 {
            forecast = .noPlanConfigured
            estimatedEndPoint = nil
        } else {
            let trackingAnchor: Date
            if manualOffset > 0 {
                trackingAnchor = cycle.start
            } else if let firstTs = state.firstRecordedTimestamp {
                trackingAnchor = max(cycle.start, Date(timeIntervalSince1970: firstTs))
            } else {
                trackingAnchor = referenceDate
            }

            let trackedHours = max(0, referenceDate.timeIntervalSince(trackingAnchor) / 3600.0)
            if trackedHours < minimumHoursForForecast {
                forecast = .insufficientData
                estimatedEndPoint = nil
            } else {
                let trackedDays = trackedHours / 24.0
                let bytesPerDay = Double(totalUsed) / trackedDays
                let remainingCycleDays = max(0, cycle.end.timeIntervalSince(referenceDate) / 86_400.0)
                let projectedAdditional = bytesPerDay * remainingCycleDays
                let projectedRemaining = Double(remainingBytes) - projectedAdditional

                if projectedRemaining >= 0 {
                    let estRemBytes = UInt64(projectedRemaining.rounded())
                    forecast = .onTrack(estimatedRemainingAtResetBytes: estRemBytes)
                    estimatedEndPoint = RemainingChartPoint(
                        dayIndex: cycle.totalDays,
                        date: cycle.end,
                        remainingGB: Double(estRemBytes) / DataUnits.bytesPerGB,
                        isEstimated: true
                    )
                } else {
                    let estOverBytes = UInt64((-projectedRemaining).rounded())
                    forecast = .overPace(estimatedOverageBytes: estOverBytes)
                    estimatedEndPoint = RemainingChartPoint(
                        dayIndex: cycle.totalDays,
                        date: cycle.end,
                        remainingGB: 0,
                        isEstimated: true
                    )
                }
            }
        }

        let cycleSummary = monthSummary(for: state, referenceDate: referenceDate, calendar: calendar)

        return PlanSummary(
            cycleWindow: cycle,
            planLimitBytes: limitBytes,
            recordedCellularBytes: recordedCellular,
            manualOffsetBytes: manualOffset,
            totalCellularBytes: totalUsed,
            remainingBytes: remainingBytes,
            remainingFraction: remainingFraction,
            expectedRemainingFraction: expectedRemainingFraction,
            forecast: forecast,
            recordedPoints: points,
            estimatedEndPoint: estimatedEndPoint,
            consumedPoints: consumedPoints,
            cycleBars: cycleSummary.bars
        )
    }

    public static func rangeSummary(
        for state: PersistedUsageState,
        range: UsageRange,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> RangeSummary {
        switch range {
        case .today:
            return todaySummary(for: state, referenceDate: referenceDate, calendar: calendar)
        case .thisMonth:
            return monthSummary(for: state, referenceDate: referenceDate, calendar: calendar)
        }
    }

    public static func projectionSummary(
        for state: PersistedUsageState,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> ProjectionSummary {
        let cycle = BillingCycle.currentWindow(
            resetDay: state.settings.resetDay,
            referenceDate: referenceDate,
            calendar: calendar
        )
        let plan = planSummary(for: state, referenceDate: referenceDate, calendar: calendar)
        let history = dailyHistory(for: state, calendar: calendar)
        let activeDaysCount = history.count

        let firstAnchor: Date
        if let firstTs = state.firstRecordedTimestamp {
            firstAnchor = Date(timeIntervalSince1970: firstTs)
        } else {
            firstAnchor = referenceDate
        }
        let trackedHours = max(0, referenceDate.timeIntervalSince(firstAnchor) / 3600.0)

        let totalRecordedCellular = state.hourlyBuckets.reduce(UInt64(0)) { $0 + $1.cellularBytes }
        let totalRecordedWifi = state.hourlyBuckets.reduce(UInt64(0)) { $0 + $1.wifiBytes }

        // Average across recorded days (uses at least 1 day when active; requires >= 1h for reliable baseline)
        let effectiveDays: Double
        if activeDaysCount > 0 {
            effectiveDays = max(Double(activeDaysCount), trackedHours / 24.0)
        } else {
            effectiveDays = max(1.0, trackedHours / 24.0)
        }

        let avgCell = totalRecordedCellular > 0 ? UInt64((Double(totalRecordedCellular) / effectiveDays).rounded()) : 0
        let avgWifi = totalRecordedWifi > 0 ? UInt64((Double(totalRecordedWifi) / effectiveDays).rounded()) : 0
        let avgTotal = avgCell + avgWifi

        let remainingCycleDays = max(0, cycle.end.timeIntervalSince(referenceDate) / 86_400.0)
        let cycleRecordedWifi = state.hourlyBuckets
            .filter { $0.hourStartTimestamp >= cycle.start.timeIntervalSince1970 && $0.hourStartTimestamp < cycle.end.timeIntervalSince1970 }
            .reduce(UInt64(0)) { $0 + $1.wifiBytes }

        let projCycleEndCell = plan.totalCellularBytes + UInt64((Double(avgCell) * remainingCycleDays).rounded())
        let projCycleEndWifi = cycleRecordedWifi + UInt64((Double(avgWifi) * remainingCycleDays).rounded())
        let projCycleEndTotal = projCycleEndCell + projCycleEndWifi

        let estDaysUntilCap: Double?
        if plan.planLimitBytes > 0 && avgCell > 0 {
            if plan.remainingBytes == 0 {
                estDaysUntilCap = 0
            } else {
                estDaysUntilCap = Double(plan.remainingBytes) / Double(avgCell)
            }
        } else {
            estDaysUntilCap = nil
        }

        let horizonDefs: [(String, Int)] = [
            ("Next 7 Days", 7),
            ("Next 30 Days", 30),
            ("Next 90 Days", 90),
            ("1 Year (Est.)", 365)
        ]
        let horizons = horizonDefs.enumerated().map { idx, def in
            ProjectionHorizon(
                id: idx,
                title: def.0,
                days: def.1,
                cellularBytes: avgCell * UInt64(def.1),
                wifiBytes: avgWifi * UInt64(def.1)
            )
        }

        // Build a 30-day forward trajectory starting from 0 today (cumulative future projection)
        let sampleDays = [0, 5, 10, 15, 20, 25, 30]
        let trajectory: [ProjectionPoint] = sampleDays.enumerated().map { idx, d in
            let cellGB = (Double(avgCell) * Double(d)) / DataUnits.bytesPerGB
            let wifiGB = (Double(avgWifi) * Double(d)) / DataUnits.bytesPerGB
            return ProjectionPoint(
                id: idx,
                dayOffset: d,
                label: d == 0 ? "Now" : "+\(d)d",
                cellularGB: cellGB,
                wifiGB: wifiGB,
                totalGB: cellGB + wifiGB,
                isEstimated: d > 0
            )
        }

        return ProjectionSummary(
            activeDaysCount: activeDaysCount,
            trackedHours: trackedHours,
            hasReliableBaseline: trackedHours >= 1.0 && (totalRecordedCellular + totalRecordedWifi) > 0,
            avgDailyCellularBytes: avgCell,
            avgDailyWifiBytes: avgWifi,
            avgDailyTotalBytes: avgTotal,
            cycleWindow: cycle,
            projectedCycleEndCellularBytes: projCycleEndCell,
            projectedCycleEndWifiBytes: projCycleEndWifi,
            projectedCycleEndTotalBytes: projCycleEndTotal,
            estimatedDaysUntilCapHit: estDaysUntilCap,
            horizons: horizons,
            trajectoryPoints: trajectory
        )
    }

    public static func dailyHistory(
        for state: PersistedUsageState,
        calendar: Calendar = .current
    ) -> [DailyHistoryEntry] {
        var grouped: [Date: (cell: UInt64, wifi: UInt64, gap: Bool)] = [:]
        for bucket in state.hourlyBuckets {
            let dayStart = calendar.startOfDay(for: bucket.hourStart)
            var current = grouped[dayStart] ?? (0, 0, false)
            current.cell += bucket.cellularBytes
            current.wifi += bucket.wifiBytes
            if bucket.hasCatchUpGap {
                current.gap = true
            }
            grouped[dayStart] = current
        }
        return grouped.map { dayStart, vals in
            DailyHistoryEntry(
                id: dayStart.timeIntervalSince1970,
                date: dayStart,
                cellularBytes: vals.cell,
                wifiBytes: vals.wifi,
                hasCatchUpGap: vals.gap
            )
        }
        .sorted { $0.date > $1.date }
    }

    public static func advancedAnalytics(
        for state: PersistedUsageState,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> AdvancedAnalyticsSummary {
        let history = dailyHistory(for: state, calendar: calendar)
        let today = todaySummary(for: state, referenceDate: referenceDate, calendar: calendar)
        let cycle = monthSummary(for: state, referenceDate: referenceDate, calendar: calendar)

        let allCell = state.hourlyBuckets.reduce(UInt64(0)) { $0 + $1.cellularBytes }
        let allWifi = state.hourlyBuckets.reduce(UInt64(0)) { $0 + $1.wifiBytes }

        // Rolling 7-day average (last 7 calendar days including today)
        let todayStart = calendar.startOfDay(for: referenceDate)
        let sevenDaysAgo = calendar.date(byAdding: .day, value: -6, to: todayStart) ?? todayStart
        let recentDays = history.filter { $0.date >= sevenDaysAgo && $0.date <= todayStart }
        let recentCell = recentDays.reduce(UInt64(0)) { $0 + $1.cellularBytes }
        let recentWifi = recentDays.reduce(UInt64(0)) { $0 + $1.wifiBytes }
        let denom = UInt64(max(1, recentDays.count))

        let peakDay = history.max { $0.totalBytes < $1.totalBytes }

        // Time-of-day buckets & peak hour of day (aggregated across all history)
        var hourTotals = Array(repeating: (cell: UInt64(0), wifi: UInt64(0)), count: 24)
        var tod = Array(repeating: (cell: UInt64(0), wifi: UInt64(0)), count: 4)

        for bucket in state.hourlyBuckets {
            let hr = calendar.component(.hour, from: bucket.hourStart)
            if hr >= 0 && hr < 24 {
                hourTotals[hr].cell += bucket.cellularBytes
                hourTotals[hr].wifi += bucket.wifiBytes
                let slot = min(3, hr / 6)
                tod[slot].cell += bucket.cellularBytes
                tod[slot].wifi += bucket.wifiBytes
            }
        }

        let todMeta = [
            ("Night", "00–06"),
            ("Morning", "06–12"),
            ("Afternoon", "12–18"),
            ("Evening", "18–24")
        ]
        let timeOfDayBuckets = (0..<4).map { idx in
            TimeOfDayBucket(
                id: idx,
                title: todMeta[idx].0,
                subtitle: todMeta[idx].1,
                cellularBytes: tod[idx].cell,
                wifiBytes: tod[idx].wifi
            )
        }

        var bestHour: Int?
        var bestHourBytes: UInt64 = 0
        for hr in 0..<24 {
            let total = hourTotals[hr].cell + hourTotals[hr].wifi
            if total > bestHourBytes {
                bestHourBytes = total
                bestHour = hr
            }
        }
        let peakHourLabel = bestHour.map { String(format: "%02d:00", $0) }

        // Weekday averages (1=Sun .. 7=Sat)
        var weekdayAcc: [Int: (cell: UInt64, wifi: UInt64, count: UInt64)] = [:]
        for entry in history {
            let wd = calendar.component(.weekday, from: entry.date)
            var cur = weekdayAcc[wd] ?? (0, 0, 0)
            cur.cell += entry.cellularBytes
            cur.wifi += entry.wifiBytes
            cur.count += 1
            weekdayAcc[wd] = cur
        }
        let shortNames = ["", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        // Display Mon..Sun order
        let orderedWeekdays = [2, 3, 4, 5, 6, 7, 1]
        let weekdayAverages = orderedWeekdays.map { wd -> WeekdayAverage in
            let item = weekdayAcc[wd] ?? (0, 0, 0)
            let cnt = max(UInt64(1), item.count)
            return WeekdayAverage(
                id: wd,
                shortName: shortNames[wd],
                avgCellularBytes: item.count > 0 ? item.cell / cnt : 0,
                avgWifiBytes: item.count > 0 ? item.wifi / cnt : 0
            )
        }

        return AdvancedAnalyticsSummary(
            allTimeCellularBytes: allCell,
            allTimeWifiBytes: allWifi,
            todayCellularBytes: today.cellularBytes,
            todayWifiBytes: today.wifiBytes,
            cycleCellularBytes: cycle.cellularBytes,
            cycleWifiBytes: cycle.wifiBytes,
            rolling7DayAvgCellularBytes: recentDays.isEmpty ? 0 : recentCell / denom,
            rolling7DayAvgWifiBytes: recentDays.isEmpty ? 0 : recentWifi / denom,
            peakDay: peakDay,
            peakHourLabel: peakHourLabel,
            peakHourBytes: bestHourBytes,
            timeOfDayBuckets: timeOfDayBuckets,
            weekdayAverages: weekdayAverages,
            dailyHistory: history
        )
    }

    private static func todaySummary(
        for state: PersistedUsageState,
        referenceDate: Date,
        calendar: Calendar
    ) -> RangeSummary {
        let dayStart = calendar.startOfDay(for: referenceDate)
        let currentHour = calendar.component(.hour, from: referenceDate)

        var cellularByHour = Array(repeating: UInt64(0), count: 24)
        var wifiByHour = Array(repeating: UInt64(0), count: 24)
        var gapByHour = Array(repeating: false, count: 24)

        for bucket in state.hourlyBuckets {
            let bucketDate = bucket.hourStart
            if calendar.isDate(bucketDate, inSameDayAs: dayStart) {
                let hr = calendar.component(.hour, from: bucketDate)
                if hr >= 0 && hr < 24 {
                    cellularByHour[hr] += bucket.cellularBytes
                    wifiByHour[hr] += bucket.wifiBytes
                    if bucket.hasCatchUpGap {
                        gapByHour[hr] = true
                    }
                }
            }
        }

        var bars: [UsageBarItem] = []
        var totalCellular: UInt64 = 0
        var totalWifi: UInt64 = 0
        var anyGaps = false

        for hr in 0..<24 {
            let hourDate = calendar.date(byAdding: .hour, value: hr, to: dayStart) ?? dayStart
            let c = cellularByHour[hr]
            let w = wifiByHour[hr]
            totalCellular += c
            totalWifi += w
            if gapByHour[hr] { anyGaps = true }

            bars.append(
                UsageBarItem(
                    id: hr,
                    label: String(format: "%02d:00", hr),
                    shortLabel: hr % 6 == 0 ? String(format: "%02d", hr) : "",
                    date: hourDate,
                    cellularBytes: c,
                    wifiBytes: w,
                    isFuture: hr > currentHour,
                    hasCatchUpGap: gapByHour[hr]
                )
            )
        }

        return RangeSummary(
            cellularBytes: totalCellular,
            wifiBytes: totalWifi,
            bars: bars,
            hasCatchUpGaps: anyGaps
        )
    }

    private static func monthSummary(
        for state: PersistedUsageState,
        referenceDate: Date,
        calendar: Calendar
    ) -> RangeSummary {
        let cycle = BillingCycle.currentWindow(
            resetDay: state.settings.resetDay,
            referenceDate: referenceDate,
            calendar: calendar
        )
        let cycleStartTs = cycle.start.timeIntervalSince1970
        let cycleEndTs = cycle.end.timeIntervalSince1970
        let todayStart = calendar.startOfDay(for: referenceDate)

        var cellularByDay = Array(repeating: UInt64(0), count: cycle.totalDays)
        var wifiByDay = Array(repeating: UInt64(0), count: cycle.totalDays)
        var gapByDay = Array(repeating: false, count: cycle.totalDays)

        for bucket in state.hourlyBuckets {
            guard bucket.hourStartTimestamp >= cycleStartTs && bucket.hourStartTimestamp < cycleEndTs else {
                continue
            }
            let bucketDayStart = calendar.startOfDay(for: bucket.hourStart)
            let dayIdx = calendar.dateComponents([.day], from: cycle.start, to: bucketDayStart).day ?? -1
            if dayIdx >= 0 && dayIdx < cycle.totalDays {
                cellularByDay[dayIdx] += bucket.cellularBytes
                wifiByDay[dayIdx] += bucket.wifiBytes
                if bucket.hasCatchUpGap {
                    gapByDay[dayIdx] = true
                }
            }
        }

        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.dateFormat = "d/M"

        var bars: [UsageBarItem] = []
        var totalCellular: UInt64 = 0
        var totalWifi: UInt64 = 0
        var anyGaps = false

        for idx in 0..<cycle.totalDays {
            let dayDate = calendar.date(byAdding: .day, value: idx, to: cycle.start) ?? cycle.start
            let c = cellularByDay[idx]
            let w = wifiByDay[idx]
            totalCellular += c
            totalWifi += w
            if gapByDay[idx] { anyGaps = true }

            let dayNum = calendar.component(.day, from: dayDate)
            bars.append(
                UsageBarItem(
                    id: idx,
                    label: formatter.string(from: dayDate),
                    shortLabel: idx % 5 == 0 ? "\(dayNum)" : "",
                    date: dayDate,
                    cellularBytes: c,
                    wifiBytes: w,
                    isFuture: dayDate > todayStart,
                    hasCatchUpGap: gapByDay[idx]
                )
            )
        }

        return RangeSummary(
            cellularBytes: totalCellular,
            wifiBytes: totalWifi,
            bars: bars,
            hasCatchUpGaps: anyGaps
        )
    }
}
