import Foundation

/// Pure-Foundation stateful accumulator that converts OS interface byte counters
/// into hourly Cellular and Wi-Fi usage buckets, handling 32-bit counter wrap-around
/// and device reboots without inventing or interpolating missing intervals.
public enum DeltaAccumulator {
    /// Maximum age of hourly buckets retained on disk (90 days).
    public static let retentionInterval: TimeInterval = 90 * 24 * 3600

    /// Threshold beyond which a gap between samples is marked as a catch-up bucket.
    public static let catchUpGapThreshold: TimeInterval = 5400 // 90 minutes

    public struct ApplyResult: Equatable {
        public let cellularDeltaBytes: UInt64
        public let wifiDeltaBytes: UInt64
        public let didDetectReboot: Bool
        public let isInitialBaseline: Bool
    }

    @discardableResult
    public static func apply(
        sample: InterfaceSample,
        to state: inout PersistedUsageState,
        calendar: Calendar = .current
    ) -> ApplyResult {
        // Clear any manual cycle offset if we crossed into a new billing cycle.
        let cycle = BillingCycle.currentWindow(
            resetDay: state.settings.resetDay,
            referenceDate: sample.timestamp,
            calendar: calendar
        )
        let cycleStartTs = cycle.start.timeIntervalSince1970
        if let offsetCycleTs = state.settings.manualOffsetCycleStartTimestamp {
            if abs(offsetCycleTs - cycleStartTs) > 60 {
                state.settings.manualCellularOffsetBytes = 0
                state.settings.manualOffsetCycleStartTimestamp = cycleStartTs
            }
        } else if state.settings.manualCellularOffsetBytes > 0 {
            state.settings.manualOffsetCycleStartTimestamp = cycleStartTs
        }

        // Update informational "since last reboot" totals from the latest reading.
        var sinceBootCellular: UInt64 = 0
        var sinceBootWifi: UInt64 = 0
        for reading in sample.interfaces {
            switch reading.kind {
            case .cellular:
                sinceBootCellular += reading.totalBytes32
            case .wifi:
                sinceBootWifi += reading.totalBytes32
            }
        }
        state.latestSinceBootCellularBytes = sinceBootCellular
        state.latestSinceBootWifiBytes = sinceBootWifi

        // First baseline sample after install or reset: record counters without creating a pre-install spike.
        if state.lastBootTimestamp == nil && state.lastInterfaceCounters.isEmpty {
            state.lastBootTimestamp = sample.bootTimestamp
            state.lastSampleTimestamp = sample.timestamp.timeIntervalSince1970
            if state.firstRecordedTimestamp == nil {
                state.firstRecordedTimestamp = sample.timestamp.timeIntervalSince1970
            }
            var initialMap: [String: StoredCounter] = [:]
            for reading in sample.interfaces {
                initialMap[reading.name] = StoredCounter(
                    kind: reading.kind,
                    rxBytes: reading.rxBytes,
                    txBytes: reading.txBytes
                )
            }
            state.lastInterfaceCounters = initialMap
            return ApplyResult(
                cellularDeltaBytes: 0,
                wifiDeltaBytes: 0,
                didDetectReboot: false,
                isInitialBaseline: true
            )
        }

        let didReboot: Bool
        if let prevBoot = state.lastBootTimestamp {
            didReboot = abs(sample.bootTimestamp - prevBoot) > 5.0
        } else {
            didReboot = false
        }

        var cellularDelta: UInt64 = 0
        var wifiDelta: UInt64 = 0

        // Preserve counters for interfaces temporarily absent unless a reboot occurred.
        var updatedCounters = didReboot ? [String: StoredCounter]() : state.lastInterfaceCounters

        for reading in sample.interfaces {
            let deltaRx: UInt64
            let deltaTx: UInt64

            if didReboot {
                deltaRx = UInt64(reading.rxBytes)
                deltaTx = UInt64(reading.txBytes)
            } else if let prev = state.lastInterfaceCounters[reading.name] {
                deltaRx = counterDelta(previous: prev.rxBytes, current: reading.rxBytes)
                deltaTx = counterDelta(previous: prev.txBytes, current: reading.txBytes)
            } else {
                // Interface became active after initial baseline within the same boot session.
                deltaRx = UInt64(reading.rxBytes)
                deltaTx = UInt64(reading.txBytes)
            }

            let totalDelta = deltaRx + deltaTx
            switch reading.kind {
            case .cellular:
                cellularDelta += totalDelta
            case .wifi:
                wifiDelta += totalDelta
            }

            updatedCounters[reading.name] = StoredCounter(
                kind: reading.kind,
                rxBytes: reading.rxBytes,
                txBytes: reading.txBytes
            )
        }

        let isCatchUpGap: Bool
        if let prevSampleTs = state.lastSampleTimestamp {
            isCatchUpGap = (sample.timestamp.timeIntervalSince1970 - prevSampleTs) > catchUpGapThreshold
        } else {
            isCatchUpGap = false
        }

        if cellularDelta > 0 || wifiDelta > 0 {
            let hourStart = floorHourTimestamp(for: sample.timestamp)
            if let index = state.hourlyBuckets.firstIndex(where: { abs($0.hourStartTimestamp - hourStart) < 1 }) {
                state.hourlyBuckets[index].cellularBytes += cellularDelta
                state.hourlyBuckets[index].wifiBytes += wifiDelta
                if isCatchUpGap {
                    state.hourlyBuckets[index].hasCatchUpGap = true
                }
            } else {
                state.hourlyBuckets.append(
                    HourlyBucket(
                        hourStartTimestamp: hourStart,
                        cellularBytes: cellularDelta,
                        wifiBytes: wifiDelta,
                        hasCatchUpGap: isCatchUpGap
                    )
                )
            }
        }

        // Prune old buckets and keep chronologically sorted.
        let cutoff = sample.timestamp.timeIntervalSince1970 - retentionInterval
        state.hourlyBuckets = state.hourlyBuckets
            .filter { $0.hourStartTimestamp >= cutoff }
            .sorted { $0.hourStartTimestamp < $1.hourStartTimestamp }

        state.lastBootTimestamp = sample.bootTimestamp
        state.lastInterfaceCounters = updatedCounters
        state.lastSampleTimestamp = sample.timestamp.timeIntervalSince1970
        if state.firstRecordedTimestamp == nil {
            state.firstRecordedTimestamp = sample.timestamp.timeIntervalSince1970
        }

        return ApplyResult(
            cellularDeltaBytes: cellularDelta,
            wifiDeltaBytes: wifiDelta,
            didDetectReboot: didReboot,
            isInitialBaseline: false
        )
    }

    /// Computes delta between two 32-bit interface byte counters in the same boot session,
    /// handling UInt32 wrap-around at 2^32 (4.29 GB).
    public static func counterDelta(previous: UInt32, current: UInt32) -> UInt64 {
        if current >= previous {
            return UInt64(current - previous)
        } else {
            return (UInt64(UInt32.max) - UInt64(previous)) + 1 + UInt64(current)
        }
    }

    public static func floorHourTimestamp(for date: Date) -> TimeInterval {
        floor(date.timeIntervalSince1970 / 3600.0) * 3600.0
    }
}
