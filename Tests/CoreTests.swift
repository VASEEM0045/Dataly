import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

private var failureCount = 0

private func check(_ condition: @autoclosure () -> Bool, _ message: String, file: StaticString = #file, line: UInt = #line) {
    if !condition() {
        fputs("FAIL [\(file):\(line)] \(message)\n", stderr)
        failureCount += 1
    }
}

private func checkEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String, file: StaticString = #file, line: UInt = #line) {
    if actual != expected {
        fputs("FAIL [\(file):\(line)] \(message) — expected \(expected), got \(actual)\n", stderr)
        failureCount += 1
    }
}

private func utcCalendar() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(secondsFromGMT: 0)!
    return cal
}

private func makeDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
    var comps = DateComponents()
    comps.year = year
    comps.month = month
    comps.day = day
    comps.hour = hour
    comps.minute = minute
    comps.timeZone = TimeZone(secondsFromGMT: 0)
    return utcCalendar().date(from: comps)!
}

private func testDataUnits() {
    checkEqual(DataUnits.format(0).combined, "0 MB", "Zero bytes should format as 0 MB")
    checkEqual(DataUnits.format(512_000).combined, "512 KB", "Kilobytes formatting")
    checkEqual(DataUnits.format(982_000_000).combined, "982 MB", "Megabytes formatting")
    checkEqual(DataUnits.format(11_100_000_000).combined, "11.1 GB", "Gigabytes formatting")
    checkEqual(DataUnits.format(23_000_000_000).combined, "23 GB", "Whole gigabytes formatting")

    let scale = DataUnits.niceByteScale(maxBytes: 540_000_000, targetSteps: 3)
    check(scale.ceilingBytes >= 540_000_000, "Nice scale ceiling covers maxBytes")
    checkEqual(scale.ticks.count, 3, "Nice scale returns requested tick count")
}

private func testBillingCycle() {
    let cal = utcCalendar()
    // Reset day 31 in February 2026 (non-leap year -> Feb 28)
    let feb20 = makeDate(2026, 2, 20, 14, 0)
    let win = BillingCycle.currentWindow(resetDay: 31, referenceDate: feb20, calendar: cal)
    checkEqual(win.start, makeDate(2026, 1, 31, 0, 0), "Cycle starts Jan 31")
    checkEqual(win.end, makeDate(2026, 2, 28, 0, 0), "Cycle ends Feb 28 when resetDay is 31")
    checkEqual(win.totalDays, 28, "Jan 31 to Feb 28 is 28 days")
    checkEqual(win.daysRemaining, 8, "Feb 20 to Feb 28 is 8 days remaining")

    // Reference date on reset day starts the new cycle
    let mar1 = makeDate(2026, 3, 1, 9, 0)
    let win2 = BillingCycle.currentWindow(resetDay: 1, referenceDate: mar1, calendar: cal)
    checkEqual(win2.start, makeDate(2026, 3, 1, 0, 0), "Cycle starts on reset day")
    checkEqual(win2.end, makeDate(2026, 4, 1, 0, 0), "Cycle ends Apr 1")
    checkEqual(win2.daysRemaining, 31, "31 days remaining on Mar 1")
}

private func testDeltaAccumulatorBaselineWrapRebootAndGap() {
    let cal = utcCalendar()
    var state = PersistedUsageState.empty
    let boot1: TimeInterval = 1_700_000_000

    // 1. Initial baseline should NOT attribute pre-install bytes into buckets
    let t1 = makeDate(2026, 3, 10, 10, 0)
    let s1 = InterfaceSample(
        timestamp: t1,
        bootTimestamp: boot1,
        interfaces: [
            InterfaceCounterReading(name: "pdp_ip0", kind: .cellular, rxBytes: 100_000_000, txBytes: 20_000_000),
            InterfaceCounterReading(name: "en0", kind: .wifi, rxBytes: 4_294_967_000, txBytes: 10_000)
        ]
    )
    let r1 = DeltaAccumulator.apply(sample: s1, to: &state, calendar: cal)
    check(r1.isInitialBaseline, "First sample is baseline")
    checkEqual(r1.cellularDeltaBytes, 0, "Baseline cellular delta is 0")
    checkEqual(r1.wifiDeltaBytes, 0, "Baseline wifi delta is 0")
    checkEqual(state.hourlyBuckets.count, 0, "No hourly buckets created on baseline")

    // 2. Normal delta + 32-bit wrap-around on en0 rxBytes
    // Previous en0 rx = 4_294_967_000; UInt32.max = 4_294_967_295; diff to wrap = 296 + new(1_000) = 1_296
    let t2 = makeDate(2026, 3, 10, 10, 30)
    let s2 = InterfaceSample(
        timestamp: t2,
        bootTimestamp: boot1,
        interfaces: [
            InterfaceCounterReading(name: "pdp_ip0", kind: .cellular, rxBytes: 105_000_000, txBytes: 21_000_000),
            InterfaceCounterReading(name: "en0", kind: .wifi, rxBytes: 1_000, txBytes: 15_000)
        ]
    )
    let r2 = DeltaAccumulator.apply(sample: s2, to: &state, calendar: cal)
    check(!r2.isInitialBaseline && !r2.didDetectReboot, "Normal sample in same boot")
    checkEqual(r2.cellularDeltaBytes, 6_000_000, "Cellular increased by 6 MB")
    checkEqual(r2.wifiDeltaBytes, 1_296 + 5_000, "Wi-Fi handled 32-bit UInt32 wrap-around accurately")
    checkEqual(state.hourlyBuckets.count, 1, "Single bucket for 10:00 hour")
    check(!state.hourlyBuckets[0].hasCatchUpGap, "30 min gap is not catch-up")

    // 3. Device reboot + > 90 min gap
    let boot2: TimeInterval = 1_700_010_000
    let t3 = makeDate(2026, 3, 10, 14, 0)
    let s3 = InterfaceSample(
        timestamp: t3,
        bootTimestamp: boot2,
        interfaces: [
            InterfaceCounterReading(name: "pdp_ip0", kind: .cellular, rxBytes: 2_000_000, txBytes: 500_000),
            InterfaceCounterReading(name: "en0", kind: .wifi, rxBytes: 8_000_000, txBytes: 1_000_000)
        ]
    )
    let r3 = DeltaAccumulator.apply(sample: s3, to: &state, calendar: cal)
    check(r3.didDetectReboot, "Reboot detected via bootTimestamp shift")
    checkEqual(r3.cellularDeltaBytes, 2_500_000, "After reboot takes full counter as new delta")
    checkEqual(r3.wifiDeltaBytes, 9_000_000, "After reboot takes full wifi counter as new delta")
    checkEqual(state.hourlyBuckets.count, 2, "Second bucket for 14:00 hour")
    check(state.hourlyBuckets[1].hasCatchUpGap, "3.5 hour gap flagged as catch-up")
}

private func testUsageAnalyticsAndForecast() {
    let cal = utcCalendar()
    var state = PersistedUsageState.empty
    state.settings = PlanSettings(
        carrierName: "Mint Mobile",
        planLimitGB: 20.0,
        resetDay: 1,
        manualCellularOffsetBytes: 0,
        manualOffsetCycleStartTimestamp: nil
    )

    let cycleStart = makeDate(2026, 3, 1, 0, 0)
    state.firstRecordedTimestamp = cycleStart.timeIntervalSince1970

    // Add 10 days of usage: 500 MB cellular + 1.5 GB wifi per day
    for dayOffset in 0..<10 {
        let hourDate = cal.date(byAdding: .day, value: dayOffset, to: cycleStart)!
        let noon = cal.date(byAdding: .hour, value: 12, to: hourDate)!
        state.hourlyBuckets.append(
            HourlyBucket(
                hourStartTimestamp: noon.timeIntervalSince1970,
                cellularBytes: 500_000_000,
                wifiBytes: 1_500_000_000,
                hasCatchUpGap: false
            )
        )
    }

    let refDate = makeDate(2026, 3, 11, 0, 0) // 10 full days elapsed of 31-day month
    let plan = UsageAnalytics.planSummary(for: state, referenceDate: refDate, calendar: cal)

    checkEqual(plan.totalCellularBytes, 5_000_000_000, "10 days * 500 MB = 5 GB cellular used")
    checkEqual(plan.remainingBytes, 15_000_000_000, "20 GB - 5 GB = 15 GB remaining")
    checkEqual(plan.remainingPercent, 75, "75% remaining")

    switch plan.forecast {
    case .onTrack(let estRemaining):
        // Burn rate = 500 MB/day, remaining = 21 days -> 10.5 GB more -> ~4.5 GB left
        check(estRemaining > 4_400_000_000 && estRemaining < 4_600_000_000, "Estimated remaining ~4.5 GB")
        check(plan.forecast.isEstimated, "Forecast must report isEstimated = true")
    default:
        check(false, "Expected onTrack forecast")
    }

    let monthSummary = UsageAnalytics.rangeSummary(for: state, range: .thisMonth, referenceDate: refDate, calendar: cal)
    checkEqual(monthSummary.cellularBytes, 5_000_000_000, "Month cellular 5 GB")
    checkEqual(monthSummary.wifiBytes, 15_000_000_000, "Month wifi 15 GB")
    checkEqual(monthSummary.wifiCoveragePercent, 75, "75% covered by Wi-Fi")
    checkEqual(monthSummary.bars.count, 31, "31 days in March")

    // Insufficient data check (< 24h tracked)
    var freshState = PersistedUsageState.empty
    freshState.settings.planLimitGB = 20.0
    freshState.firstRecordedTimestamp = makeDate(2026, 3, 11, 8, 0).timeIntervalSince1970
    let freshPlan = UsageAnalytics.planSummary(for: freshState, referenceDate: makeDate(2026, 3, 11, 10, 0), calendar: cal)
    checkEqual(freshPlan.forecast, .insufficientData, "Forecast waits for 24h of data")
}

@main
struct CoreTestRunner {
    static func main() {
        testDataUnits()
        testBillingCycle()
        testDeltaAccumulatorBaselineWrapRebootAndGap()
        testUsageAnalyticsAndForecast()

        if failureCount > 0 {
            fputs("FAILED: \(failureCount) assertion(s)\n", stderr)
            exit(1)
        } else {
            print("ALL CORE TESTS PASSED")
        }
    }
}
