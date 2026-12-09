import Charts
import SwiftUI

struct LugmaIndexedValue: Identifiable {
    let id: Int
    let value: Double
}

/// 7-point sparkline (line+area) or mini bars for a pinned card. Grows on appear.
struct LugmaMiniChart: View {
    let values: [Double]
    let color: Color
    let line: Bool
    @State private var grown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var indexed: [LugmaIndexedValue] {
        values.enumerated().map { LugmaIndexedValue(id: $0.offset, value: $0.element) }
    }

    var body: some View {
        Chart {
            ForEach(indexed) { item in
                if line {
                    AreaMark(x: .value("Day", item.id), y: .value("Value", grown ? item.value : 0))
                        .foregroundStyle(LinearGradient(colors: [color.opacity(0.35), color.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.catmullRom)
                    LineMark(x: .value("Day", item.id), y: .value("Value", grown ? item.value : 0))
                        .foregroundStyle(color)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .interpolationMethod(.catmullRom)
                } else {
                    BarMark(x: .value("Day", item.id), y: .value("Value", grown ? item.value : 0), width: .ratio(0.62))
                        .foregroundStyle(item.id == values.count - 1 ? color : color.opacity(0.45))
                        .cornerRadius(3)
                }
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartYScale(domain: 0...max(1, (values.max() ?? 1) * 1.1))
        .onAppear {
            if reduceMotion { grown = true; return }
            withAnimation(.spring(response: 0.8, dampingFraction: 0.8).delay(0.15)) { grown = true }
        }
        .accessibilityHidden(true)
    }
}

/// Main bar chart of the metric detail page and the Summary week card.
struct LugmaBarChart: View {
    let points: [LugmaPoint]
    let bucket: Calendar.Component
    let color: Color
    let goal: Double?
    var line = false
    var height: CGFloat = 240
    @State private var grown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var maxY: Double {
        max(1, max(points.map(\.value).max() ?? 0, goal ?? 0) * 1.12)
    }

    private var minY: Double {
        guard line, let low = points.map(\.value).min() else { return 0 }
        let floor = min(low, goal ?? low)
        return max(0, floor - (maxY - floor) * 0.15)
    }

    var body: some View {
        Chart {
            ForEach(points) { point in
                if line {
                    LineMark(x: .value("Date", point.date, unit: bucket), y: .value("Value", grown ? point.value : minY))
                        .foregroundStyle(color)
                        .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                        .interpolationMethod(.catmullRom)
                    PointMark(x: .value("Date", point.date, unit: bucket), y: .value("Value", grown ? point.value : minY))
                        .foregroundStyle(color)
                        .symbolSize(30)
                } else {
                    BarMark(x: .value("Date", point.date, unit: bucket), y: .value("Value", grown ? point.value : 0))
                        .foregroundStyle(LinearGradient(colors: [color, color.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                        .cornerRadius(5)
                }
            }
            if let goal {
                RuleMark(y: .value("Goal", goal))
                    .foregroundStyle(Color.secondary.opacity(0.8))
                    .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                    .annotation(position: .top, alignment: .trailing) {
                        Text("Goal")
                            .font(.system(.caption2, design: .rounded, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .chartYScale(domain: minY...maxY)
        .chartYAxis {
            AxisMarks(position: .trailing) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                AxisValueLabel()
            }
        }
        .frame(height: height)
        .onAppear { grow() }
        .onChange(of: points.count) { _, _ in
            grown = false
            grow()
        }
    }

    private func grow() {
        if reduceMotion { grown = true; return }
        withAnimation(.spring(response: 0.8, dampingFraction: 0.82).delay(0.05)) { grown = true }
    }
}
