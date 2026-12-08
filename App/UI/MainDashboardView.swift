import SwiftUI

enum DashboardTab: String, CaseIterable {
    case remaining
    case cellular
    case wifi
    case projection

    var title: String {
        switch self {
        case .remaining: return "Remaining Data"
        case .cellular: return "Cellular"
        case .wifi: return "Wi-Fi"
        case .projection: return "Projection"
        }
    }

    var systemImage: String {
        switch self {
        case .remaining: return "gauge"
        case .cellular: return "antenna.radiowaves.left.and.right"
        case .wifi: return "wifi"
        case .projection: return "chart.line.uptrend.xyaxis"
        }
    }
}

struct MainDashboardView: View {
    @ObservedObject var engine: UsageTrackerEngine

    @State private var activeTab: DashboardTab = .remaining
    @State private var cellularRange: UsageRange = .today
    @State private var wifiRange: UsageRange = .today
    @State private var selectedBarId: Int? = nil
    @State private var showSettings = false
    @State private var showPlanSheet = false

    private var palette: DatalyPalette {
        DatalyPalette.forStyle(engine.state.settings.themeStyle)
    }

    private var preferredScheme: ColorScheme? {
        switch engine.state.settings.appearanceMode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            topHeaderBar
                .padding(.bottom, 10)

            Group {
                switch activeTab {
                case .remaining:
                    RemainingView(
                        summary: engine.planSummary,
                        settings: engine.state.settings,
                        analytics: engine.advancedAnalytics,
                        onOpenPlanSetup: { showPlanSheet = true }
                    )
                case .cellular:
                    UsageView(
                        fixedFilter: .cellular,
                        range: cellularRange,
                        selectedBarId: $selectedBarId,
                        summary: cellularRange == .today ? engine.todaySummary : engine.monthSummary,
                        analytics: engine.advancedAnalytics,
                        sinceBootCellularBytes: engine.state.latestSinceBootCellularBytes,
                        sinceBootWifiBytes: engine.state.latestSinceBootWifiBytes
                    )
                case .wifi:
                    UsageView(
                        fixedFilter: .wifi,
                        range: wifiRange,
                        selectedBarId: $selectedBarId,
                        summary: wifiRange == .today ? engine.todaySummary : engine.monthSummary,
                        analytics: engine.advancedAnalytics,
                        sinceBootCellularBytes: engine.state.latestSinceBootCellularBytes,
                        sinceBootWifiBytes: engine.state.latestSinceBootWifiBytes
                    )
                case .projection:
                    ProjectionView(
                        projection: engine.projectionSummary,
                        planSummary: engine.planSummary,
                        analytics: engine.advancedAnalytics
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            bottomTabBar
        }
        .background(palette.background.ignoresSafeArea())
        .environment(\.datalyPalette, palette)
        .preferredColorScheme(preferredScheme)
        .sheet(isPresented: $showSettings) {
            SettingsView(engine: engine)
                .environment(\.datalyPalette, palette)
                .preferredColorScheme(preferredScheme)
        }
        .sheet(isPresented: $showPlanSheet) {
            NavigationView {
                PlanSetupView(engine: engine)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") {
                                showPlanSheet = false
                            }
                        }
                    }
            }
            .navigationViewStyle(StackNavigationViewStyle())
            .environment(\.datalyPalette, palette)
            .preferredColorScheme(preferredScheme)
        }
    }

    private var topHeaderBar: some View {
        HStack(spacing: 10) {
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(palette.primaryText)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(palette.pillSurface))
            }
            .accessibilityLabel("Settings")

            Spacer()

            centerStatusPill

            Spacer()

            Button {
                engine.refreshNow(reloadWidgets: true)
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(palette.primaryText)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(palette.pillSurface))
            }
            .accessibilityLabel("Refresh Usage")
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }

    @ViewBuilder
    private var centerStatusPill: some View {
        switch activeTab {
        case .remaining:
            if engine.state.settings.planLimitGB > 0 {
                Button {
                    showPlanSheet = true
                } label: {
                    VStack(spacing: 1) {
                        Text(engine.state.settings.carrierName)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundColor(palette.primaryText)
                        Text("Plan \(DataUnits.formatGB(engine.state.settings.planLimitGB).combined)")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(palette.secondaryText)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(palette.pillSurface))
                }
            } else {
                Button {
                    showPlanSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Text("Unlimited")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundColor(palette.primaryText)
                        Text("·")
                            .foregroundColor(palette.secondaryText)
                        Text("Add Plan")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(palette.cellularAccent)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(palette.pillSurface))
                }
            }

        case .cellular:
            rangeSegmentedPill(selection: $cellularRange)

        case .wifi:
            rangeSegmentedPill(selection: $wifiRange)

        case .projection:
            HStack(spacing: 6) {
                Circle()
                    .fill(palette.projectionAccent)
                    .frame(width: 7, height: 7)
                Text("Future Projection")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(palette.primaryText)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Capsule().fill(palette.pillSurface))
        }
    }

    private func rangeSegmentedPill(selection: Binding<UsageRange>) -> some View {
        HStack(spacing: 2) {
            ForEach(UsageRange.allCases, id: \.self) { range in
                Button {
                    selectedBarId = nil
                    selection.wrappedValue = range
                } label: {
                    Text(range.title)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(selection.wrappedValue == range ? palette.primaryText : palette.secondaryText)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(selection.wrappedValue == range ? palette.background : Color.clear)
                        )
                }
            }
        }
        .padding(3)
        .background(Capsule().fill(palette.pillSurface))
    }

    private var bottomTabBar: some View {
        VStack(spacing: 0) {
            Divider()
                .background(palette.gridLine)

            HStack(spacing: 0) {
                ForEach(DashboardTab.allCases, id: \.self) { tab in
                    let isSelected = activeTab == tab
                    Button {
                        selectedBarId = nil
                        activeTab = tab
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: tab.systemImage)
                                .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                            Text(tab.title)
                                .font(.system(size: 10, weight: isSelected ? .bold : .medium, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        .foregroundColor(isSelected ? tabAccent(for: tab) : palette.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                        .padding(.bottom, 6)
                    }
                }
            }
            .padding(.horizontal, 6)
            .background(palette.background)
        }
    }

    private func tabAccent(for tab: DashboardTab) -> Color {
        switch tab {
        case .remaining: return palette.cellularAccent
        case .cellular: return palette.cellularAccent
        case .wifi: return palette.wifiAccent
        case .projection: return palette.projectionAccent
        }
    }
}
