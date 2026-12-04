import WidgetKit
import SwiftUI
import UIKit

struct UsageWidgetEntry: TimelineEntry {
    let date: Date
    let todaySummary: RangeSummary
}

struct UsageWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> UsageWidgetEntry {
        UsageWidgetEntry(
            date: Date(),
            todaySummary: UsageAnalytics.rangeSummary(for: .empty, range: .today)
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (UsageWidgetEntry) -> Void) {
        let now = Date()
        let state = context.isPreview ? SharedUsageStore.shared.loadState() : SharedUsageStore.shared.sampleAndUpdate(at: now)
        let summary = UsageAnalytics.rangeSummary(for: state, range: .today, referenceDate: now)
        completion(UsageWidgetEntry(date: now, todaySummary: summary))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UsageWidgetEntry>) -> Void) {
        let now = Date()
        let state = SharedUsageStore.shared.sampleAndUpdate(at: now)
        let summary = UsageAnalytics.rangeSummary(for: state, range: .today, referenceDate: now)
        let entry = UsageWidgetEntry(date: now, todaySummary: summary)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct SmallUsageWidgetView: View {
    let title: String
    let filter: UsageFilter
    let accentColor: Color
    let entry: UsageWidgetEntry

    var body: some View {
        let totalBytes = entry.todaySummary.bytes(for: filter)
        let formatted = DataUnits.format(totalBytes)
        let slicedBars = Array(entry.todaySummary.bars.prefix(24))
        let grouped = groupIntoSixBuckets(slicedBars)
        let maxVal = max(UInt64(1), grouped.max() ?? 1)

        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(.primary)
                Spacer()
                Text("Today")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(formatted.number)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                Text(formatted.unit)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
            }

            Spacer(minLength: 2)

            GeometryReader { geo in
                let h = geo.size.height
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(0..<grouped.count, id: \.self) { idx in
                        let val = grouped[idx]
                        let barH = val == 0 ? 4 : max(6, h * CGFloat(Double(val) / Double(maxVal)))
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(val == 0 ? Color(.systemGray5) : accentColor)
                            .frame(maxWidth: .infinity)
                            .frame(height: barH)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
            .frame(height: 44)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(.systemBackground))
    }

    private func groupIntoSixBuckets(_ bars: [UsageBarItem]) -> [UInt64] {
        var result = Array(repeating: UInt64(0), count: 6)
        for (idx, bar) in bars.enumerated() {
            let bucketIdx = min(5, idx / 4)
            result[bucketIdx] += bar.bytes(for: filter)
        }
        return result
    }
}

struct MobileTodayWidget: Widget {
    let kind = "com.vntm.datatracker.widget.mobile"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: UsageWidgetProvider()) { entry in
            SmallUsageWidgetView(
                title: "Mobile",
                filter: .cellular,
                accentColor: Color(red: 0.13, green: 0.77, blue: 0.37),
                entry: entry
            )
        }
        .configurationDisplayName("Mobile Today")
        .description("Today's recorded cellular usage.")
        .supportedFamilies([.systemSmall])
    }
}

struct WifiTodayWidget: Widget {
    let kind = "com.vntm.datatracker.widget.wifi"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: UsageWidgetProvider()) { entry in
            SmallUsageWidgetView(
                title: "Wi-Fi",
                filter: .wifi,
                accentColor: Color(red: 0.14, green: 0.50, blue: 0.96),
                entry: entry
            )
        }
        .configurationDisplayName("Wi-Fi Today")
        .description("Today's recorded Wi-Fi usage.")
        .supportedFamilies([.systemSmall])
    }
}
