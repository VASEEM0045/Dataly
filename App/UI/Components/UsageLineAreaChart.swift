import SwiftUI

/// Interactive smooth area/line graph for Cellular and Wi-Fi hourly/daily usage.
struct UsageLineAreaChart: View {
    let bars: [UsageBarItem]
    let filter: UsageFilter
    @Binding var selectedBarId: Int?
    @Environment(\.datalyPalette) private var palette

    private var accentColor: Color {
        switch filter {
        case .cellular: return palette.cellularAccent
        case .wifi: return palette.wifiAccent
        case .all: return palette.projectionAccent
        }
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let rightAxisWidth: CGFloat = 56
            let plotWidth = max(40, width - rightAxisWidth)
            let topPadding: CGFloat = 58
            let bottomPadding: CGFloat = 22
            let plotHeight = max(40, height - topPadding - bottomPadding)

            let nonFuture = bars.filter { !$0.isFuture }
            let activeSource = nonFuture.isEmpty ? bars : nonFuture
            let maxBytes = bars.map { $0.bytes(for: filter) }.max() ?? 0
            let scale = DataUnits.niceByteScale(maxBytes: maxBytes, targetSteps: 3)
            let ceiling = max(UInt64(1), scale.ceilingBytes)

            let count = max(1, bars.count)
            let slotWidth = plotWidth / CGFloat(count)
            let zeroY = topPadding + plotHeight

            let activeBar = resolvedSelectedBar()

            ZStack(alignment: .topLeading) {
                ForEach(scale.ticks, id: \.self) { tick in
                    let y = yPos(bytes: tick, ceiling: ceiling, topPadding: topPadding, plotHeight: plotHeight)
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: plotWidth, y: y))
                    }
                    .stroke(style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .foregroundColor(palette.gridLine)

                    Text(DataUnits.format(tick).combined)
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

                if activeSource.count >= 2 {
                    let coords = activeSource.enumerated().map { _, bar -> CGPoint in
                        let idx = bars.firstIndex(where: { $0.id == bar.id }) ?? 0
                        return CGPoint(
                            x: (CGFloat(idx) + 0.5) * slotWidth,
                            y: yPos(bytes: bar.bytes(for: filter), ceiling: ceiling, topPadding: topPadding, plotHeight: plotHeight)
                        )
                    }

                    Path { path in
                        path.move(to: CGPoint(x: coords[0].x, y: zeroY))
                        for pt in coords { path.addLine(to: pt) }
                        path.addLine(to: CGPoint(x: coords.last!.x, y: zeroY))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                accentColor.opacity(0.32),
                                accentColor.opacity(0.03)
                            ]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    Path { path in
                        path.move(to: coords[0])
                        for pt in coords.dropFirst() { path.addLine(to: pt) }
                    }
                    .stroke(accentColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                }

                if let active = activeBar, let idx = bars.firstIndex(where: { $0.id == active.id }) {
                    let centerX = (CGFloat(idx) + 0.5) * slotWidth
                    let ptY = yPos(bytes: active.bytes(for: filter), ceiling: ceiling, topPadding: topPadding, plotHeight: plotHeight)

                    Path { path in
                        path.move(to: CGPoint(x: centerX, y: 42))
                        path.addLine(to: CGPoint(x: centerX, y: ptY))
                    }
                    .stroke(style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    .foregroundColor(palette.secondaryText.opacity(0.6))

                    Circle()
                        .fill(accentColor)
                        .frame(width: 9, height: 9)
                        .overlay(Circle().stroke(palette.background, lineWidth: 2))
                        .position(x: centerX, y: ptY)

                    calloutBadge(for: active)
                        .position(x: min(max(52, centerX), max(52, plotWidth - 52)), y: 22)
                }

                // Bottom X-axis labels
                HStack(spacing: 0) {
                    ForEach(bars) { bar in
                        ZStack {
                            if !bar.shortLabel.isEmpty {
                                Text(bar.shortLabel)
                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                    .foregroundColor(palette.secondaryText)
                                    .fixedSize()
                            }
                        }
                        .frame(width: slotWidth, height: 18)
                    }
                }
                .position(x: plotWidth / 2, y: zeroY + 11)

                Color.clear
                    .frame(width: plotWidth, height: topPadding + plotHeight)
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
    private func calloutBadge(for bar: UsageBarItem) -> some View {
        let formatted = DataUnits.format(bar.bytes(for: filter))
        VStack(spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(formatted.number)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(palette.primaryText)
                Text(formatted.unit)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(palette.primaryText)
            }
            Text(bar.label + (bar.hasCatchUpGap ? " · gap" : ""))
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(palette.secondaryText)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(palette.background)
                .shadow(color: Color.black.opacity(0.08), radius: 6, x: 0, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(palette.gridLine, lineWidth: 1)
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
