import SwiftUI

enum DashboardMode {
    case remaining
    case usage
}

struct MainDashboardView: View {
    @ObservedObject var engine: UsageTrackerEngine

    @State private var mode: DashboardMode = .remaining
    @State private var usageRange: UsageRange = .today
    @State private var usageFilter: UsageFilter = .all
    @State private var selectedBarId: Int? = nil
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 16) {
            topHeaderBar

            Group {
                switch mode {
                case .remaining:
                    RemainingView(
                        summary: engine.planSummary,
                        settings: engine.state.settings,
                        onOpenSettings: { showSettings = true }
                    )
                case .usage:
                    UsageView(
                        range: usageRange,
                        filter: $usageFilter,
                        selectedBarId: $selectedBarId,
                        summary: usageRange == .today ? engine.todaySummary : engine.monthSummary,
                        sinceBootCellularBytes: engine.state.latestSinceBootCellularBytes,
                        sinceBootWifiBytes: engine.state.latestSinceBootWifiBytes
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(DatalyTheme.background.ignoresSafeArea())
        .sheet(isPresented: $showSettings) {
            SettingsView(engine: engine)
        }
    }

    private var topHeaderBar: some View {
        HStack(spacing: 10) {
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(DatalyTheme.primaryText)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(DatalyTheme.pillSurface))
            }
            .accessibilityLabel("Settings")

            Spacer()

            centerPill

            Spacer()

            modeToggleButton
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }

    @ViewBuilder
    private var centerPill: some View {
        switch mode {
        case .remaining:
            Button {
                showSettings = true
            } label: {
                VStack(spacing: 1) {
                    Text(engine.state.settings.carrierName)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(DatalyTheme.primaryText)
                    Text(engine.state.settings.planLimitGB > 0
                         ? "Plan \(DataUnits.formatGB(engine.state.settings.planLimitGB).combined)"
                         : "Tap to set plan")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(DatalyTheme.secondaryText)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(Capsule().fill(DatalyTheme.pillSurface))
            }

        case .usage:
            HStack(spacing: 2) {
                ForEach(UsageRange.allCases, id: \.self) { range in
                    Button {
                        selectedBarId = nil
                        usageRange = range
                    } label: {
                        Text(range.title)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundColor(usageRange == range ? DatalyTheme.primaryText : DatalyTheme.secondaryText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(usageRange == range ? DatalyTheme.background : Color.clear)
                            )
                    }
                }
            }
            .padding(3)
            .background(Capsule().fill(DatalyTheme.pillSurface))
        }
    }

    private var modeToggleButton: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedBarId = nil
                mode = (mode == .remaining) ? .usage : .remaining
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(mode == .remaining ? DatalyTheme.wifiBlue : DatalyTheme.cellularGreen)
                    .frame(width: 7, height: 7)
                Image(systemName: mode == .remaining ? "chart.bar.fill" : "gauge")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(DatalyTheme.primaryText)
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(Capsule().fill(DatalyTheme.pillSurface))
        }
        .accessibilityLabel(mode == .remaining ? "Switch to Usage Charts" : "Switch to Plan Remaining")
    }
}
