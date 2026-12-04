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

        // Build daily burn-down curve from cycle start through today.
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
            estimatedEndPoint: estimatedEndPoint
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
