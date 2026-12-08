import SwiftUI

struct RemainingAreaChart: View {
    let summary: PlanSummary
    let accentColor: Color
    @Environment(\.datalyPalette) private var palette

    private var activePoints: [RemainingChartPoint] {
        summary.planLimitBytes > 0 ? summary.recordedPoints : summary.consumedPoints
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let rightAxisWidth: CGFloat = 52
            let plotWidth = max(40, width - rightAxisWidth)
            let topPadding: CGFloat = 14
            let bottomPadding: CGFloat = 18
            let plotHeight = max(40, height - topPadding - bottomPadding)

            let points = activePoints
            let maxGBInData = max(
                summary.planLimitBytes > 0 ? Double(summary.planLimitBytes) / DataUnits.bytesPerGB : 1.0,
                points.map(\.remainingGB).max() ?? 0
            )
            let scale = DataUnits.niceGBScale(maxGB: maxGBInData, targetSteps: 3)
            let ceilingGB = max(1, scale.ceilingGB)
            let totalDays = max(1, summary.cycleWindow.totalDays)

            ZStack(alignment: .topLeading) {
                ForEach(scale.ticksGB, id: \.self) { tick in
                    let y = yPosition(gb: tick, ceilingGB: ceilingGB, topPadding: topPadding, plotHeight: plotHeight)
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

                let zeroY = topPadding + plotHeight
                Path { path in
                    path.move(to: CGPoint(x: 0, y: zeroY))
                    path.addLine(to: CGPoint(x: plotWidth, y: zeroY))
                }
                .stroke(palette.gridLine, lineWidth: 1)

                if points.count >= 1 {
                    let coords = points.map { point in
                        CGPoint(
                            x: xPosition(dayIndex: point.dayIndex, totalDays: totalDays, plotWidth: plotWidth),
                            y: yPosition(gb: point.remainingGB, ceilingGB: ceilingGB, topPadding: topPadding, plotHeight: plotHeight)
                        )
                    }

                    if coords.count >= 2 {
                        Path { path in
                            path.move(to: CGPoint(x: coords[0].x, y: zeroY))
                            for pt in coords {
                                path.addLine(to: pt)
                            }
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
                            for pt in coords.dropFirst() {
                                path.addLine(to: pt)
                            }
                        }
                        .stroke(accentColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    }

                    if summary.planLimitBytes > 0, let lastRecorded = coords.last, let estEnd = summary.estimatedEndPoint {
                        let endPt = CGPoint(
                            x: plotWidth,
                            y: yPosition(gb: estEnd.remainingGB, ceilingGB: ceilingGB, topPadding: topPadding, plotHeight: plotHeight)
                        )

                        Path { path in
                            path.move(to: lastRecorded)
                            path.addLine(to: endPt)
                        }
                        .stroke(accentColor.opacity(0.85), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 4]))

                        Circle()
                            .fill(palette.background)
                            .frame(width: 8, height: 8)
                            .overlay(
                                Circle()
                                    .stroke(accentColor, lineWidth: 2)
                            )
                            .position(endPt)
                    }

                    if let currentPt = coords.last {
                        Circle()
                            .fill(accentColor)
                            .frame(width: 9, height: 9)
                            .overlay(
                                Circle()
                                    .stroke(palette.background, lineWidth: 2)
                            )
                            .position(currentPt)
                    }
                }
            }
        }
    }

    private func xPosition(dayIndex: Int, totalDays: Int, plotWidth: CGFloat) -> CGFloat {
        let ratio = min(1.0, max(0.0, CGFloat(dayIndex) / CGFloat(totalDays)))
        return ratio * plotWidth
    }

    private func yPosition(gb: Double, ceilingGB: Double, topPadding: CGFloat, plotHeight: CGFloat) -> CGFloat {
        let clamped = min(ceilingGB, max(0, gb))
        let ratio = CGFloat(clamped / ceilingGB)
        return topPadding + plotHeight * (1.0 - ratio)
    }
}
