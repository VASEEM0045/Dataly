import WidgetKit
import SwiftUI
import UIKit

struct RemainingWidgetEntry: TimelineEntry {
    let date: Date
    let planSummary: PlanSummary
    let todayCellularBytes: UInt64
    let planLimitGB: Double
}

struct RemainingWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> RemainingWidgetEntry {
        let state = PersistedUsageState.empty
        return RemainingWidgetEntry(
            date: Date(),
            planSummary: UsageAnalytics.planSummary(for: state),
            todayCellularBytes: 0,
            planLimitGB: state.settings.planLimitGB
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (RemainingWidgetEntry) -> Void) {
        let state = context.isPreview ? SharedUsageStore.shared.loadState() : SharedUsageStore.shared.sampleAndUpdate()
        let now = Date()
        let plan = UsageAnalytics.planSummary(for: state, referenceDate: now)
        let today = UsageAnalytics.rangeSummary(for: state, range: .today, referenceDate: now)
        completion(
            RemainingWidgetEntry(
                date: now,
                planSummary: plan,
                todayCellularBytes: today.cellularBytes,
                planLimitGB: state.settings.planLimitGB
            )
        )
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RemainingWidgetEntry>) -> Void) {
        let now = Date()
        let state = SharedUsageStore.shared.sampleAndUpdate(at: now)
        let plan = UsageAnalytics.planSummary(for: state, referenceDate: now)
        let today = UsageAnalytics.rangeSummary(for: state, range: .today, referenceDate: now)
        let entry = RemainingWidgetEntry(
            date: now,
            planSummary: plan,
            todayCellularBytes: today.cellularBytes,
            planLimitGB: state.settings.planLimitGB
        )
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct RemainingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: RemainingWidgetEntry

    private let green = Color(red: 0.13, green: 0.77, blue: 0.37)

    var body: some View {
        switch family {
        case .systemMedium:
            mediumView
        default:
            smallView
        }
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.planSummary.planLimitBytes > 0 ? "Remains" : "Consumed")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.secondary)

            let heroBytes = entry.planSummary.planLimitBytes > 0
                ? entry.planSummary.remainingBytes
                : entry.planSummary.totalCellularBytes
            let formatted = DataUnits.format(heroBytes)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(formatted.number)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                Text(formatted.unit)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
            }

            HStack(spacing: 6) {
                Text(entry.planSummary.planLimitBytes > 0 ? "\(entry.planSummary.remainingPercent)%" : "Unl.")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)

                GeometryReader { geo in
                    let w = geo.size.width
                    let fill = entry.planSummary.planLimitBytes > 0 ? w * CGFloat(entry.planSummary.remainingFraction) : w
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color(.systemGray5))
                        Capsule().fill(green).frame(width: max(fill > 0 ? 6 : 0, fill))
                    }
                }
                .frame(height: 6)
            }

            Spacer(minLength: 2)

            VStack(alignment: .leading, spacing: 1) {
                Text("Today")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)
                Text("\(DataUnits.format(entry.todayCellularBytes).combined) used")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(.systemBackground))
    }

    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.planSummary.planLimitBytes > 0 ? "Remains" : "Consumed")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        if entry.planSummary.planLimitBytes > 0 {
                            let rem = DataUnits.format(entry.planSummary.remainingBytes)
                            Text(rem.number)
                                .font(.system(size: 26, weight: .bold, design: .rounded))
                            Text(rem.unit)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                            Text("/ \(DataUnits.formatGB(entry.planLimitGB).combined)")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(.secondary)
                        } else {
                            let used = DataUnits.format(entry.planSummary.totalCellularBytes)
                            Text(used.number)
                                .font(.system(size: 26, weight: .bold, design: .rounded))
                            Text(used.unit)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                            Text("Unlimited")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("Today used")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                    Text(DataUnits.format(entry.todayCellularBytes).combined)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
            }

            miniCurve
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack {
                Circle()
                    .fill(statusColor)
                    .frame(width: 6, height: 6)
                Text(statusLabel)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)
                Spacer()
                Text(entry.planSummary.cycleWindow.resetSummaryText)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }

    private var miniCurve: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let points = entry.planSummary.recordedPoints
            let maxGB = max(1.0, entry.planLimitGB)
            let totalDays = max(1, entry.planSummary.cycleWindow.totalDays)

            ZStack {
                if points.count >= 2 {
                    let coords = points.map { pt in
                        CGPoint(
                            x: w * CGFloat(min(1.0, Double(pt.dayIndex) / Double(totalDays))),
                            y: h * CGFloat(1.0 - min(1.0, max(0.0, pt.remainingGB / maxGB)))
                        )
                    }
                    Path { path in
                        path.move(to: CGPoint(x: coords[0].x, y: h))
                        for c in coords { path.addLine(to: c) }
                        path.addLine(to: CGPoint(x: coords.last!.x, y: h))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [green.opacity(0.32), green.opacity(0.04)]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    Path { path in
                        path.move(to: coords[0])
                        for c in coords.dropFirst() { path.addLine(to: c) }
                    }
                    .stroke(green, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                } else {
                    Capsule()
                        .fill(Color(.systemGray5))
                        .frame(height: 6)
                }
            }
        }
    }

    private var statusColor: Color {
        switch entry.planSummary.forecast {
        case .onTrack: return green
        case .overPace: return Color(red: 0.95, green: 0.60, blue: 0.08)
        case .insufficientData, .noPlanConfigured: return Color(.systemGray3)
        }
    }

    private var statusLabel: String {
        switch entry.planSummary.forecast {
        case .onTrack: return "On track (Est.)"
        case .overPace: return "Above pace (Est.)"
        case .insufficientData: return "Collecting baseline"
        case .noPlanConfigured: return "No limit set"
        }
    }
}

struct RemainingWidget: Widget {
    let kind = "com.vntm.datatracker.widget.remaining"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: RemainingWidgetProvider()) { entry in
            RemainingWidgetView(entry: entry)
        }
        .configurationDisplayName("Data Remaining")
        .description("See remaining mobile data, today's usage, and reset countdown.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
