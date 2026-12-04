import SwiftUI

struct UsageBarChart: View {
    let bars: [UsageBarItem]
    let filter: UsageFilter
    @Binding var selectedBarId: Int?

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let rightAxisWidth: CGFloat = 56
            let plotWidth = max(40, width - rightAxisWidth)
            let topPadding: CGFloat = 58 // room for floating callout badge
            let bottomPadding: CGFloat = 22
            let plotHeight = max(40, height - topPadding - bottomPadding)

            let maxBytes = bars.map { $0.bytes(for: filter) }.max() ?? 0
            let scale = DataUnits.niceByteScale(maxBytes: maxBytes, targetSteps: 3)
            let ceiling = max(UInt64(1), scale.ceilingBytes)

            let activeBar = resolvedSelectedBar()
            let count = max(1, bars.count)
            let slotWidth = plotWidth / CGFloat(count)
            let barWidth = max(3, min(14, slotWidth * 0.62))

            ZStack(alignment: .topLeading) {
                // Horizontal dashed gridlines & right-aligned scale labels
                ForEach(scale.ticks, id: \.self) { tick in
                    let y = yPos(bytes: tick, ceiling: ceiling, topPadding: topPadding, plotHeight: plotHeight)
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: plotWidth, y: y))
                    }
                    .stroke(style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .foregroundColor(DatalyTheme.gridLine)

                    Text(DataUnits.format(tick).combined)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(DatalyTheme.secondaryText)
                        .frame(width: rightAxisWidth - 6, alignment: .trailing)
                        .position(x: plotWidth + (rightAxisWidth / 2), y: y)
                }

                // Baseline 0 line
                let zeroY = topPadding + plotHeight
                Path { path in
                    path.move(to: CGPoint(x: 0, y: zeroY))
                    path.addLine(to: CGPoint(x: plotWidth, y: zeroY))
                }
                .stroke(DatalyTheme.gridLine, lineWidth: 1)

                // Vertical dotted crosshair & floating callout card for selected bar
                if let active = activeBar, let idx = bars.firstIndex(where: { $0.id == active.id }) {
                    let centerX = (CGFloat(idx) + 0.5) * slotWidth
                    let barTopY = yPos(
                        bytes: active.bytes(for: filter),
                        ceiling: ceiling,
                        topPadding: topPadding,
                        plotHeight: plotHeight
                    )

                    Path { path in
                        path.move(to: CGPoint(x: centerX, y: 42))
                        path.addLine(to: CGPoint(x: centerX, y: barTopY))
                    }
                    .stroke(style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    .foregroundColor(DatalyTheme.secondaryText.opacity(0.6))

                    calloutBadge(for: active)
                        .position(
                            x: min(max(52, centerX), max(52, plotWidth - 52)),
                            y: 22
                        )
                }

                // Bars
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(bars) { bar in
                        let isSelected = activeBar?.id == bar.id
                        let hasAnySelection = activeBar != nil
                        let opacity: Double = {
                            if bar.isFuture { return 0.2 }
                            if hasAnySelection && !isSelected { return 0.72 }
                            return 1.0
                        }()

                        VStack(spacing: 0) {
                            Spacer(minLength: 0)
                            barView(for: bar, ceiling: ceiling, plotHeight: plotHeight, barWidth: barWidth)
                                .opacity(opacity)
                        }
                        .frame(width: slotWidth, height: topPadding + plotHeight, alignment: .bottom)
                        .overlay(
                            Group {
                                if !bar.shortLabel.isEmpty {
                                    Text(bar.shortLabel)
                                        .font(.system(size: 10, weight: .medium, design: .rounded))
                                        .foregroundColor(DatalyTheme.secondaryText)
                                        .fixedSize()
                                        .offset(y: 16)
                                }
                            },
                            alignment: .bottom
                        )
                    }
                }
                .frame(width: plotWidth, height: topPadding + plotHeight, alignment: .bottomLeading)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard !bars.isEmpty else { return }
                            let clampedX = min(max(0, value.location.x), plotWidth - 1)
                            let idx = min(bars.count - 1, max(0, Int(clampedX / slotWidth)))
                            let target = bars[idx]
                            if !target.isFuture {
                                selectedBarId = target.id
                            }
                        }
                )
            }
        }
    }

    @ViewBuilder
    private func barView(for bar: UsageBarItem, ceiling: UInt64, plotHeight: CGFloat, barWidth: CGFloat) -> some View {
        let total = bar.bytes(for: filter)
        if total == 0 {
            RoundedRectangle(cornerRadius: 2)
                .fill(DatalyTheme.trackBackground)
                .frame(width: barWidth, height: 3)
        } else {
            let totalH = max(4, CGFloat(Double(total) / Double(ceiling)) * plotHeight)
            switch filter {
            case .wifi:
                RoundedRectangle(cornerRadius: min(4, barWidth / 2))
                    .fill(DatalyTheme.wifiBlue)
                    .frame(width: barWidth, height: totalH)
            case .cellular:
                RoundedRectangle(cornerRadius: min(4, barWidth / 2))
                    .fill(DatalyTheme.cellularGreen)
                    .frame(width: barWidth, height: totalH)
            case .all:
                let cellH = bar.cellularBytes > 0
                    ? max(2, totalH * CGFloat(Double(bar.cellularBytes) / Double(total)))
                    : 0
                let wifiH = max(0, totalH - cellH)
                VStack(spacing: 0) {
                    if wifiH > 0 {
                        Rectangle()
                            .fill(DatalyTheme.wifiBlue)
                            .frame(width: barWidth, height: wifiH)
                    }
                    if cellH > 0 {
                        Rectangle()
                            .fill(DatalyTheme.cellularGreen)
                            .frame(width: barWidth, height: cellH)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: min(4, barWidth / 2)))
            }
        }
    }

    @ViewBuilder
    private func calloutBadge(for bar: UsageBarItem) -> some View {
        let formatted = DataUnits.format(bar.bytes(for: filter))
        VStack(spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(formatted.number)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(DatalyTheme.primaryText)
                Text(formatted.unit)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(DatalyTheme.primaryText)
            }
            Text(bar.label + (bar.hasCatchUpGap ? " · gap" : ""))
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(DatalyTheme.secondaryText)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(DatalyTheme.background)
                .shadow(color: Color.black.opacity(0.08), radius: 6, x: 0, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(DatalyTheme.gridLine, lineWidth: 1)
        )
    }

    private func resolvedSelectedBar() -> UsageBarItem? {
        if let id = selectedBarId, let match = bars.first(where: { $0.id == id }) {
            return match
        }
        return bars.last(where: { !$0.isFuture && $0.bytes(for: filter) > 0 })
    }

    private func yPos(bytes: UInt64, ceiling: UInt64, topPadding: CGFloat, plotHeight: CGFloat) -> CGFloat {
        let ratio = min(1.0, max(0.0, Double(bytes) / Double(ceiling)))
        return topPadding + plotHeight * CGFloat(1.0 - ratio)
    }
}
