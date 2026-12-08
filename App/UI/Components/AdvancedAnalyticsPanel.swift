import SwiftUI

enum AnalyticsPerspective: String, CaseIterable {
    case overview = "Split"
    case timeOfDay = "Hours"
    case weekdays = "Weekdays"
}

struct AdvancedAnalyticsPanel: View {
    let analytics: AdvancedAnalyticsSummary
    let defaultFilter: UsageFilter
    @Environment(\.datalyPalette) private var palette

    @State private var selectedFilter: UsageFilter
    @State private var perspective: AnalyticsPerspective = .overview

    init(analytics: AdvancedAnalyticsSummary, defaultFilter: UsageFilter = .all) {
        self.analytics = analytics
        self.defaultFilter = defaultFilter
        _selectedFilter = State(initialValue: defaultFilter)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerRow
            perspectiveSwitcher
            contentSection
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(palette.pillSurface)
        )
    }

    private var headerRow: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Advanced Analytics")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(palette.primaryText)
                Text("Multi-mode perspective across recorded data")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(palette.secondaryText)
            }

            Spacer()

            HStack(spacing: 2) {
                ForEach(UsageFilter.allCases, id: \.self) { option in
                    Button {
                        selectedFilter = option
                    } label: {
                        Text(option.title)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(selectedFilter == option ? palette.primaryText : palette.secondaryText)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(selectedFilter == option ? palette.background : Color.clear)
                            )
                    }
                }
            }
            .padding(2)
            .background(Capsule().fill(palette.background.opacity(0.6)))
        }
    }

    private var perspectiveSwitcher: some View {
        HStack(spacing: 6) {
            ForEach(AnalyticsPerspective.allCases, id: \.self) { tab in
                Button {
                    perspective = tab
                } label: {
                    Text(tab.rawValue)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(perspective == tab ? palette.background : palette.primaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(perspective == tab ? accentForFilter : palette.background.opacity(0.65))
                        )
                }
            }
        }
    }

    @ViewBuilder
    private var contentSection: some View {
        switch perspective {
        case .overview:
            splitOverviewView
        case .timeOfDay:
            timeOfDayView
        case .weekdays:
            weekdayView
        }
    }

    private var splitOverviewView: some View {
        VStack(spacing: 12) {
            HStack(spacing: 16) {
                // Donut ring for All-Time Mobile vs Wi-Fi split
                ZStack {
                    let total = max(UInt64(1), analytics.allTimeTotalBytes)
                    let wifiRatio = analytics.allTimeTotalBytes > 0
                        ? CGFloat(Double(analytics.allTimeWifiBytes) / Double(total))
                        : 0

                    Circle()
                        .stroke(palette.trackBackground, lineWidth: 12)

                    if analytics.allTimeTotalBytes > 0 {
                        Circle()
                            .trim(from: 0, to: wifiRatio)
                            .stroke(palette.wifiAccent, style: StrokeStyle(lineWidth: 12, lineCap: .butt))
                            .rotationEffect(.degrees(-90))

                        Circle()
                            .trim(from: wifiRatio, to: 1.0)
                            .stroke(palette.cellularAccent, style: StrokeStyle(lineWidth: 12, lineCap: .butt))
                            .rotationEffect(.degrees(-90))
                    }

                    VStack(spacing: 1) {
                        Text("\(analytics.allTimeWifiSharePercent)%")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(palette.primaryText)
                        Text("Wi-Fi")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(palette.secondaryText)
                    }
                }
                .frame(width: 82, height: 82)

                VStack(alignment: .leading, spacing: 6) {
                    metricLine(title: "Today", cell: analytics.todayCellularBytes, wifi: analytics.todayWifiBytes)
                    metricLine(title: "Cycle", cell: analytics.cycleCellularBytes, wifi: analytics.cycleWifiBytes)
                    metricLine(title: "All-Time", cell: analytics.allTimeCellularBytes, wifi: analytics.allTimeWifiBytes)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 8) {
                statPill(
                    title: "7d Daily Avg",
                    value: DataUnits.format(valueForFilter(
                        cell: analytics.rolling7DayAvgCellularBytes,
                        wifi: analytics.rolling7DayAvgWifiBytes
                    )).combined
                )
                statPill(
                    title: "Peak Hour",
                    value: analytics.peakHourLabel ?? "--"
                )
                statPill(
                    title: "Peak Day",
                    value: analytics.peakDay.map {
                        DataUnits.format($0.bytes(for: selectedFilter)).combined
                    } ?? "0 MB"
                )
            }
        }
    }

    private var timeOfDayView: some View {
        let maxVal = max(UInt64(1), analytics.timeOfDayBuckets.map { $0.bytes(for: selectedFilter) }.max() ?? 1)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(analytics.timeOfDayBuckets) { bucket in
                    let val = bucket.bytes(for: selectedFilter)
                    let ratio = CGFloat(Double(val) / Double(maxVal))
                    VStack(spacing: 5) {
                        Text(DataUnits.format(val).combined)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundColor(palette.secondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(palette.background.opacity(0.6))
                                .frame(height: 68)

                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(accentForFilter)
                                .frame(height: val == 0 ? 4 : max(8, 68 * ratio))
                        }

                        VStack(spacing: 1) {
                            Text(bucket.title)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(palette.primaryText)
                            Text(bucket.subtitle)
                                .font(.system(size: 9, weight: .medium, design: .rounded))
                                .foregroundColor(palette.secondaryText)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var weekdayView: some View {
        let maxVal = max(UInt64(1), analytics.weekdayAverages.map { $0.bytes(for: selectedFilter) }.max() ?? 1)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(analytics.weekdayAverages) { item in
                    let val = item.bytes(for: selectedFilter)
                    let ratio = CGFloat(Double(val) / Double(maxVal))
                    VStack(spacing: 5) {
                        Text(val == 0 ? "0" : DataUnits.format(val).number + DataUnits.format(val).unit.prefix(1))
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundColor(palette.secondaryText)
                            .lineLimit(1)

                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(palette.background.opacity(0.6))
                                .frame(height: 68)

                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(accentForFilter)
                                .frame(height: val == 0 ? 4 : max(8, 68 * ratio))
                        }

                        Text(item.shortName)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(palette.primaryText)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text("Average daily usage per day of week across recorded history.")
                .font(.system(size: 10, weight: .regular, design: .rounded))
                .foregroundColor(palette.secondaryText)
        }
    }

    private func metricLine(title: String, cell: UInt64, wifi: UInt64) -> some View {
        let value = valueForFilter(cell: cell, wifi: wifi)
        return HStack {
            Text(title)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(palette.secondaryText)
            Spacer()
            Text(DataUnits.format(value).combined)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(palette.primaryText)
        }
    }

    private func statPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(palette.secondaryText)
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(palette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(palette.background.opacity(0.75))
        )
    }

    private func valueForFilter(cell: UInt64, wifi: UInt64) -> UInt64 {
        switch selectedFilter {
        case .all: return cell + wifi
        case .cellular: return cell
        case .wifi: return wifi
        }
    }

    private var accentForFilter: Color {
        switch selectedFilter {
        case .all: return palette.projectionAccent
        case .cellular: return palette.cellularAccent
        case .wifi: return palette.wifiAccent
        }
    }
}
