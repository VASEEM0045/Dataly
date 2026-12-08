import SwiftUI

struct ProjectionView: View {
    let projection: ProjectionSummary
    let planSummary: PlanSummary
    let analytics: AdvancedAnalyticsSummary

    @Environment(\.datalyPalette) private var palette
    @State private var filter: UsageFilter = .all
    @State private var chartStyle: ChartDisplayStyle = .graph

    private var activeAccent: Color {
        switch filter {
        case .all: return palette.projectionAccent
        case .cellular: return palette.cellularAccent
        case .wifi: return palette.wifiAccent
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                heroSection
                chartCard
                horizonGrid
                cycleProjectionCard
                AdvancedAnalyticsPanel(analytics: analytics, defaultFilter: filter)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
    }

    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                HStack(spacing: 6) {
                    Text("Daily Average")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundColor(palette.secondaryText)

                    Text("Estimated")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(activeAccent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(activeAccent.opacity(0.14)))
                }

                Spacer()

                filterSwitcher
            }

            let formatted = DataUnits.format(projection.avgDailyBytes(for: filter))
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(formatted.number)
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundColor(palette.primaryText)
                Text("\(formatted.unit)/day")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundColor(palette.primaryText)
            }

            Text(baselineCaption)
                .font(.system(size: 12, weight: .regular, design: .rounded))
                .foregroundColor(palette.secondaryText)
        }
    }

    private var baselineCaption: String {
        if projection.activeDaysCount == 0 {
            return "No usage recorded yet. Projections update automatically as you use data."
        }
        let dayWord = projection.activeDaysCount == 1 ? "day" : "days"
        return "Based on average across \(projection.activeDaysCount) recorded \(dayWord) (if current pattern continues)."
    }

    private var filterSwitcher: some View {
        HStack(spacing: 2) {
            ForEach(UsageFilter.allCases, id: \.self) { option in
                Button {
                    filter = option
                } label: {
                    Text(option.title)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(filter == option ? palette.primaryText : palette.secondaryText)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(filter == option ? palette.background : Color.clear)
                        )
                }
            }
        }
        .padding(2)
        .background(Capsule().fill(palette.pillSurface))
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(chartStyle == .graph ? "30-day projected growth (Estimated)" : "Future horizon breakdown (Estimated)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(palette.secondaryText)

                Spacer()

                HStack(spacing: 2) {
                    ForEach(ChartDisplayStyle.allCases, id: \.self) { style in
                        Button {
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
                if chartStyle == .graph {
                    projectionCurveChart
                } else {
                    horizonBarChart
                }
            }
            .frame(height: 220)
        }
    }

    private var projectionCurveChart: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let rightAxisWidth: CGFloat = 56
            let plotWidth = max(40, width - rightAxisWidth)
            let topPadding: CGFloat = 16
            let bottomPadding: CGFloat = 22
            let plotHeight = max(40, height - topPadding - bottomPadding)

            let pts = projection.trajectoryPoints
            let maxGB = max(1.0, pts.map { $0.valueGB(for: filter) }.max() ?? 1.0)
            let scale = DataUnits.niceGBScale(maxGB: maxGB, targetSteps: 3)
            let ceilingGB = max(1.0, scale.ceilingGB)
            let zeroY = topPadding + plotHeight

            ZStack(alignment: .topLeading) {
                ForEach(scale.ticksGB, id: \.self) { tick in
                    let y = topPadding + plotHeight * CGFloat(1.0 - min(1.0, tick / ceilingGB))
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: plotWidth, y: y))
                    }
                    .stroke(style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .foregroundColor(palette.gridLine)

                    Text(DataUnits.formatGB(tick).combined)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(palette.secondaryText)
                        .frame(width: rightAxisWidth - 6, alignment: .trailing)
                        .position(x: plotWidth + (rightAxisWidth / 2), y: y)
                }

                Path { path in
                    path.move(to: CGPoint(x: 0, y: zeroY))
                    path.addLine(to: CGPoint(x: plotWidth, y: zeroY))
                }
                .stroke(palette.gridLine, lineWidth: 1)

                if pts.count >= 2 {
                    let coords = pts.map { pt in
                        CGPoint(
                            x: plotWidth * CGFloat(Double(pt.dayOffset) / 30.0),
                            y: topPadding + plotHeight * CGFloat(1.0 - min(1.0, pt.valueGB(for: filter) / ceilingGB))
                        )
                    }

                    Path { path in
                        path.move(to: CGPoint(x: coords[0].x, y: zeroY))
                        for c in coords { path.addLine(to: c) }
                        path.addLine(to: CGPoint(x: coords.last!.x, y: zeroY))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                activeAccent.opacity(0.28),
                                activeAccent.opacity(0.03)
                            ]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    Path { path in
                        path.move(to: coords[0])
                        for c in coords.dropFirst() { path.addLine(to: c) }
                    }
                    .stroke(activeAccent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [5, 4]))

                    ForEach(Array(zip(pts, coords)), id: \.0.id) { item in
                        let pt = item.0
                        let coord = item.1
                        Circle()
                            .fill(palette.background)
                            .frame(width: 7, height: 7)
                            .overlay(Circle().stroke(activeAccent, lineWidth: 2))
                            .position(coord)

                        Text(pt.label)
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(palette.secondaryText)
                            .position(x: min(max(14, coord.x), plotWidth - 14), y: zeroY + 11)
                    }
                }
            }
        }
    }

    private var horizonBarChart: some View {
        let maxBytes = max(UInt64(1), projection.horizons.map { $0.bytes(for: filter) }.max() ?? 1)
        return GeometryReader { geo in
            let barMaxH = max(40, geo.size.height - 56)
            HStack(alignment: .bottom, spacing: 14) {
                ForEach(projection.horizons) { h in
                    let val = h.bytes(for: filter)
                    let ratio = CGFloat(Double(val) / Double(maxBytes))
                    VStack(spacing: 6) {
                        Text(DataUnits.format(val).combined)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(palette.primaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(palette.pillSurface)
                                .frame(height: barMaxH)

                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(activeAccent)
                                .frame(height: val == 0 ? 6 : max(10, barMaxH * ratio))
                        }

                        Text(h.title)
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundColor(palette.secondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
    }

    private var horizonGrid: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                horizonTile(projection.horizons[0])
                horizonTile(projection.horizons[1])
            }
            HStack(spacing: 8) {
                horizonTile(projection.horizons[2])
                horizonTile(projection.horizons[3])
            }
        }
    }

    private func horizonTile(_ horizon: ProjectionHorizon) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(horizon.title)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(palette.secondaryText)
            Text("~\(DataUnits.format(horizon.bytes(for: filter)).combined)")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(palette.primaryText)
            Text("Est. Mobile \(DataUnits.format(horizon.cellularBytes).combined)")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(palette.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(palette.pillSurface)
        )
    }

    private var cycleProjectionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Current Cycle Outlook (Estimated)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(palette.primaryText)
                Spacer()
                Text(projection.cycleWindow.resetSummaryText)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(palette.secondaryText)
            }

            HStack {
                Text("Projected Cycle End (\(filter.title))")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(palette.secondaryText)
                Spacer()
                Text("~\(DataUnits.format(projection.projectedCycleEndBytes(for: filter)).combined)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(palette.primaryText)
            }

            if planSummary.planLimitBytes > 0 {
                HStack {
                    Text("Estimated Cap Runway")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(palette.secondaryText)
                    Spacer()
                    if let days = projection.estimatedDaysUntilCapHit {
                        Text(days <= 0 ? "Cap reached" : String(format: "~%.1f days left", days))
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(days < Double(projection.cycleWindow.daysRemaining) ? palette.warningAccent : palette.cellularAccent)
                    } else {
                        Text("Collecting pace")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundColor(palette.secondaryText)
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(palette.pillSurface)
        )
    }
}
