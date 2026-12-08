import SwiftUI

struct RemainingView: View {
    let summary: PlanSummary
    let settings: PlanSettings
    let analytics: AdvancedAnalyticsSummary
    let onOpenPlanSetup: () -> Void

    @Environment(\.datalyPalette) private var palette
    @State private var chartStyle: ChartDisplayStyle = .graph
    @State private var selectedBarId: Int? = nil

    private var accentColor: Color {
        switch summary.forecast {
        case .overPace:
            return palette.warningAccent
        case .noPlanConfigured, .insufficientData, .onTrack:
            return palette.cellularAccent
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                heroSection
                progressBarSection
                chartCard
                forecastBanner
                AdvancedAnalyticsPanel(analytics: analytics, defaultFilter: .cellular)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
    }

    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(summary.planLimitBytes > 0 ? "Remaining Data" : "Consumed (Unlimited)")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(palette.secondaryText)

            HStack(alignment: .firstTextBaseline) {
                let heroBytes = summary.planLimitBytes > 0 ? summary.remainingBytes : summary.totalCellularBytes
                let formatted = DataUnits.format(heroBytes)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(formatted.number)
                        .font(.system(size: 46, weight: .bold, design: .rounded))
                        .foregroundColor(palette.primaryText)
                    Text(formatted.unit)
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .foregroundColor(palette.primaryText)
                }

                Spacer()

                Button(action: onOpenPlanSetup) {
                    if summary.planLimitBytes > 0 {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Plan \(DataUnits.formatGB(settings.planLimitGB).combined)")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(palette.secondaryText)
                            Text("Used \(DataUnits.format(summary.totalCellularBytes).combined)")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundColor(palette.secondaryText)
                        }
                    } else {
                        HStack(spacing: 4) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Add Data Plan")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                        }
                        .foregroundColor(palette.cellularAccent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(palette.pillSurface))
                    }
                }
            }
        }
    }

    private var progressBarSection: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let width = geo.size.width
                let fillFraction = summary.planLimitBytes > 0 ? summary.remainingFraction : 1.0
                let fillWidth = max(0, min(width, width * CGFloat(fillFraction)))
                let paceX = max(2, min(width - 2, width * CGFloat(summary.expectedRemainingFraction)))

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(palette.trackBackground)
                        .frame(height: 12)

                    if summary.planLimitBytes > 0 {
                        Capsule()
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        accentColor.opacity(0.85),
                                        accentColor
                                    ]),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(fillWidth > 0 ? 12 : 0, fillWidth), height: 12)

                        RoundedRectangle(cornerRadius: 1)
                            .fill(palette.primaryText.opacity(0.45))
                            .frame(width: 2, height: 18)
                            .position(x: paceX, y: 6)
                    } else {
                        Capsule()
                            .fill(palette.cellularAccent.opacity(0.45))
                            .frame(width: width, height: 12)
                    }
                }
            }
            .frame(height: 14)

            HStack {
                Text(summary.planLimitBytes > 0 ? "\(summary.remainingPercent)% left" : "Unlimited")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(palette.secondaryText)

                Spacer()

                Text(summary.cycleWindow.resetSummaryText)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(palette.secondaryText)
            }
        }
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(chartTitle)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(palette.secondaryText)

                Spacer()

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

            Group {
                switch chartStyle {
                case .graph:
                    RemainingAreaChart(summary: summary, accentColor: accentColor)
                case .bars:
                    UsageBarChart(
                        bars: summary.cycleBars,
                        filter: .cellular,
                        selectedBarId: $selectedBarId
                    )
                }
            }
            .frame(height: 250)
        }
    }

    private var chartTitle: String {
        switch chartStyle {
        case .graph:
            return summary.planLimitBytes > 0 ? "Remaining balance curve" : "Cumulative mobile usage"
        case .bars:
            return "Daily mobile bars"
        }
    }

    private var forecastBanner: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Circle()
                    .fill(statusDotColor)
                    .frame(width: 8, height: 8)

                VStack(alignment: .leading, spacing: 1) {
                    Text(statusTitle)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(palette.primaryText)
                    Text(statusSubtitle)
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundColor(palette.secondaryText)
                }

                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(palette.pillSurface)
            )

            if summary.manualOffsetBytes > 0 {
                Text("Includes \(DataUnits.format(summary.manualOffsetBytes).combined) manual starting offset for this cycle.")
                    .font(.system(size: 11, weight: .regular, design: .rounded))
                    .foregroundColor(palette.secondaryText)
                    .padding(.leading, 4)
            }
        }
    }

    private var statusDotColor: Color {
        switch summary.forecast {
        case .onTrack: return palette.cellularAccent
        case .overPace: return palette.warningAccent
        case .insufficientData, .noPlanConfigured: return palette.neutralBarGray
        }
    }

    private var statusTitle: String {
        switch summary.forecast {
        case .onTrack: return "On track"
        case .overPace: return "Above pace"
        case .insufficientData: return "Collecting baseline"
        case .noPlanConfigured: return "Unlimited (No cap set)"
        }
    }

    private var statusSubtitle: String {
        switch summary.forecast {
        case .onTrack(let estRemaining):
            return "~\(DataUnits.format(estRemaining).combined) left at reset · Estimated forecast"
        case .overPace(let estOver):
            return "~\(DataUnits.format(estOver).combined) projected overage · Estimated forecast"
        case .insufficientData:
            return "Estimated forecast unlocks after 24h of tracking"
        case .noPlanConfigured:
            return "Recorded mobile data this cycle: \(DataUnits.format(summary.totalCellularBytes).combined)"
        }
    }
}
