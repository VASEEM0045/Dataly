import SwiftUI

struct UsageView: View {
    let range: UsageRange
    @Binding var filter: UsageFilter
    @Binding var selectedBarId: Int?
    let summary: RangeSummary
    let sinceBootCellularBytes: UInt64
    let sinceBootWifiBytes: UInt64

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            heroSection
            coverageBarSection
            chartSection
            footerStatus
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }

    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(usageSubtitle)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(DatalyTheme.secondaryText)

                Spacer()

                filterSwitcher
            }

            let formatted = DataUnits.format(summary.bytes(for: filter))
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(formatted.number)
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .foregroundColor(DatalyTheme.primaryText)
                Text(formatted.unit)
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .foregroundColor(DatalyTheme.primaryText)
            }
        }
    }

    private var usageSubtitle: String {
        switch filter {
        case .all: return "Usage"
        case .cellular: return "Mobile usage"
        case .wifi: return "Wi-Fi usage"
        }
    }

    private var filterSwitcher: some View {
        HStack(spacing: 2) {
            ForEach(UsageFilter.allCases, id: \.self) { option in
                Button {
                    selectedBarId = nil
                    filter = option
                } label: {
                    Text(option.title)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(filter == option ? DatalyTheme.primaryText : DatalyTheme.secondaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(filter == option ? DatalyTheme.background : Color.clear)
                        )
                }
            }
        }
        .padding(3)
        .background(
            Capsule()
                .fill(DatalyTheme.pillSurface)
        )
    }

    private var coverageBarSection: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let width = geo.size.width
                let wifiFraction = summary.totalBytes > 0 ? CGFloat(summary.wifiCoverageFraction) : 0
                let wifiWidth = width * wifiFraction

                ZStack(alignment: .leading) {
                    if summary.totalBytes == 0 {
                        Capsule()
                            .fill(DatalyTheme.trackBackground)
                            .frame(height: 12)
                    } else {
                        HStack(spacing: 0) {
                            if wifiWidth > 0 {
                                Rectangle()
                                    .fill(DatalyTheme.wifiBlue)
                                    .frame(width: wifiWidth, height: 12)
                            }
                            if width - wifiWidth > 0 {
                                Rectangle()
                                    .fill(DatalyTheme.cellularGreen)
                                    .frame(width: max(0, width - wifiWidth), height: 12)
                            }
                        }
                        .clipShape(Capsule())
                    }
                }
            }
            .frame(height: 12)

            HStack {
                Text("\(summary.wifiCoveragePercent)%")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(DatalyTheme.secondaryText)

                Spacer()

                Text("covered by Wi-Fi")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(DatalyTheme.secondaryText)
            }
        }
    }

    @ViewBuilder
    private var chartSection: some View {
        UsageBarChart(
            bars: summary.bars,
            filter: filter,
            selectedBarId: $selectedBarId
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 4)
    }

    private var footerStatus: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(DatalyTheme.cellularGreen)
                        .frame(width: 7, height: 7)
                    Text("Mobile \(DataUnits.format(summary.cellularBytes).combined)")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(DatalyTheme.secondaryText)
                }

                HStack(spacing: 5) {
                    Circle()
                        .fill(DatalyTheme.wifiBlue)
                        .frame(width: 7, height: 7)
                    Text("Wi-Fi \(DataUnits.format(summary.wifiBytes).combined)")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(DatalyTheme.secondaryText)
                }

                Spacer()
            }

            Text("Since reboot · Mobile \(DataUnits.format(sinceBootCellularBytes).combined) · Wi-Fi \(DataUnits.format(sinceBootWifiBytes).combined)")
                .font(.system(size: 11, weight: .regular, design: .rounded))
                .foregroundColor(DatalyTheme.secondaryText)

            if summary.hasCatchUpGaps {
                Text("Note: Some intervals include catch-up totals recorded when Dataly next woke.")
                    .font(.system(size: 11, weight: .regular, design: .rounded))
                    .foregroundColor(DatalyTheme.secondaryText)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(DatalyTheme.pillSurface)
        )
    }
}
