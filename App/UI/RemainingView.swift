import SwiftUI

struct RemainingView: View {
    let summary: PlanSummary
    let settings: PlanSettings
    let onOpenSettings: () -> Void

    private var accentColor: Color {
        switch summary.forecast {
        case .overPace:
            return DatalyTheme.warningAmber
        case .noPlanConfigured, .insufficientData, .onTrack:
            return DatalyTheme.cellularGreen
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            heroSection
            progressBarSection
            chartSection
            forecastBanner
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }

    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Remaining")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(DatalyTheme.secondaryText)

            HStack(alignment: .firstTextBaseline) {
                if summary.planLimitBytes > 0 {
                    let formatted = DataUnits.format(summary.remainingBytes)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(formatted.number)
                            .font(.system(size: 46, weight: .bold, design: .rounded))
                            .foregroundColor(DatalyTheme.primaryText)
                        Text(formatted.unit)
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundColor(DatalyTheme.primaryText)
                    }
                } else {
                    Button(action: onOpenSettings) {
                        Text("Set Plan Cap")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundColor(DatalyTheme.cellularGreen)
                    }
                }

                Spacer()

                Button(action: onOpenSettings) {
                    if summary.planLimitBytes > 0 {
                        Text("Plan \(DataUnits.formatGB(settings.planLimitGB).combined)")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundColor(DatalyTheme.secondaryText)
                    } else {
                        Text("Configure")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundColor(DatalyTheme.cellularGreen)
                    }
                }
            }
        }
    }

    private var progressBarSection: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let width = geo.size.width
                let fillWidth = max(0, min(width, width * CGFloat(summary.remainingFraction)))
                let paceX = max(2, min(width - 2, width * CGFloat(summary.expectedRemainingFraction)))

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(DatalyTheme.trackBackground)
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

                        // Vertical expected-pace marker
                        RoundedRectangle(cornerRadius: 1)
                            .fill(DatalyTheme.primaryText.opacity(0.45))
                            .frame(width: 2, height: 18)
                            .position(x: paceX, y: 6)
                    }
                }
            }
            .frame(height: 14)

            HStack {
                Text(summary.planLimitBytes > 0 ? "\(summary.remainingPercent)%" : "Unlimited")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(DatalyTheme.secondaryText)

                Spacer()

                Text(summary.cycleWindow.resetSummaryText)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(DatalyTheme.secondaryText)
            }
        }
    }

    @ViewBuilder
    private var chartSection: some View {
        if summary.planLimitBytes > 0 {
            RemainingAreaChart(summary: summary, accentColor: accentColor)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.top, 8)
        } else {
            VStack(spacing: 10) {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: 30, weight: .medium))
                    .foregroundColor(DatalyTheme.cellularGreen)
                Text("Add your monthly cellular cap in Settings to track remaining data and pace.")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(DatalyTheme.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                        .foregroundColor(DatalyTheme.primaryText)
                    Text(statusSubtitle)
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundColor(DatalyTheme.secondaryText)
                }

                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(DatalyTheme.pillSurface)
            )

            if summary.manualOffsetBytes > 0 {
                Text("Includes \(DataUnits.format(summary.manualOffsetBytes).combined) manual starting offset for this cycle.")
                    .font(.system(size: 11, weight: .regular, design: .rounded))
                    .foregroundColor(DatalyTheme.secondaryText)
                    .padding(.leading, 4)
            }
        }
    }

    private var statusDotColor: Color {
        switch summary.forecast {
        case .onTrack: return DatalyTheme.cellularGreen
        case .overPace: return DatalyTheme.warningAmber
        case .insufficientData, .noPlanConfigured: return DatalyTheme.neutralBarGray
        }
    }

    private var statusTitle: String {
        switch summary.forecast {
        case .onTrack: return "On track"
        case .overPace: return "Above pace"
        case .insufficientData: return "Collecting baseline"
        case .noPlanConfigured: return "No monthly limit"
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
            return "Recorded cellular this cycle: \(DataUnits.format(summary.totalCellularBytes).combined)"
        }
    }
}
