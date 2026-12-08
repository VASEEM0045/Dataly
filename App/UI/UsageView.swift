import SwiftUI

struct UsageView: View {
    let fixedFilter: UsageFilter // .cellular for Cellular tab, .wifi for Wi-Fi tab
    let range: UsageRange
    @Binding var selectedBarId: Int?
    let summary: RangeSummary
    let analytics: AdvancedAnalyticsSummary
    let sinceBootCellularBytes: UInt64
    let sinceBootWifiBytes: UInt64

    @Environment(\.datalyPalette) private var palette
    @State private var chartStyle: ChartDisplayStyle = .bars

    private var activeAccent: Color {
        switch fixedFilter {
        case .cellular: return palette.cellularAccent
        case .wifi: return palette.wifiAccent
        case .all: return palette.projectionAccent
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                heroSection
                coverageBarSection
                chartSection
                footerStatus
                AdvancedAnalyticsPanel(analytics: analytics, defaultFilter: fixedFilter)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
    }

    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(subtitleText)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(palette.secondaryText)

                Spacer()

                chartStyleSwitcher
            }

            let formatted = DataUnits.format(summary.bytes(for: fixedFilter))
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(formatted.number)
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .foregroundColor(palette.primaryText)
                Text(formatted.unit)
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .foregroundColor(palette.primaryText)
            }
        }
    }

    private var subtitleText: String {
        let period = range == .today ? "Today" : "This Month"
        switch fixedFilter {
        case .cellular: return "Cellular · \(period)"
        case .wifi: return "Wi-Fi · \(period)"
        case .all: return "Total Usage · \(period)"
        }
    }

    private var chartStyleSwitcher: some View {
        HStack(spacing: 2) {
            ForEach(ChartDisplayStyle.allCases, id: \.self) { style in
                Button {
                    selectedBarId = nil
                    chartStyle = style
                } label: {
                    Text(style.title)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(chartStyle == style ? palette.primaryText : palette.secondaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(chartStyle == style ? palette.background : Color.clear)
                        )
                }
            }
        }
        .padding(2)
        .background(Capsule().fill(palette.pillSurface))
    }

    private var coverageBarSection: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let width = geo.size.width
                let shareFraction: CGFloat = {
                    guard summary.totalBytes > 0 else { return 0 }
                    return CGFloat(Double(summary.bytes(for: fixedFilter)) / Double(summary.totalBytes))
                }()
                let activeW = width * shareFraction

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(palette.trackBackground)
                        .frame(height: 12)

                    if summary.totalBytes > 0 {
                        Capsule()
                            .fill(activeAccent)
                            .frame(width: max(activeW > 0 ? 12 : 0, activeW), height: 12)
                    }
                }
            }
            .frame(height: 12)

            HStack {
                let sharePct = summary.totalBytes > 0
                    ? Int((Double(summary.bytes(for: fixedFilter)) / Double(summary.totalBytes) * 100.0).rounded())
                    : 0
                Text("\(sharePct)% of total traffic")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(palette.secondaryText)

                Spacer()

                Text("\(summary.wifiCoveragePercent)% covered by Wi-Fi")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(palette.secondaryText)
            }
        }
    }

    private var chartSection: some View {
        Group {
            switch chartStyle {
            case .bars:
                UsageBarChart(
                    bars: summary.bars,
                    filter: fixedFilter,
                    selectedBarId: $selectedBarId
                )
            case .graph:
                UsageLineAreaChart(
                    bars: summary.bars,
                    filter: fixedFilter,
                    selectedBarId: $selectedBarId
                )
            }
        }
        .frame(height: 260)
        .padding(.top, 4)
    }

    private var footerStatus: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(palette.cellularAccent)
                        .frame(width: 7, height: 7)
                    Text("Mobile \(DataUnits.format(summary.cellularBytes).combined)")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(palette.secondaryText)
                }

                HStack(spacing: 5) {
                    Circle()
                        .fill(palette.wifiAccent)
                        .frame(width: 7, height: 7)
                    Text("Wi-Fi \(DataUnits.format(summary.wifiBytes).combined)")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(palette.secondaryText)
                }

                Spacer()
            }

            let bootBytes = fixedFilter == .cellular ? sinceBootCellularBytes : sinceBootWifiBytes
            let bootLabel = fixedFilter == .cellular ? "Mobile" : "Wi-Fi"
            Text("OS counter since reboot (\(bootLabel)): \(DataUnits.format(bootBytes).combined)")
                .font(.system(size: 11, weight: .regular, design: .rounded))
                .foregroundColor(palette.secondaryText)

            if summary.hasCatchUpGaps {
                Text("Note: Some intervals include catch-up totals recorded when Dataly next woke.")
                    .font(.system(size: 11, weight: .regular, design: .rounded))
                    .foregroundColor(palette.secondaryText)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(palette.pillSurface)
        )
    }
}
