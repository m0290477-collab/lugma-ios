import Charts
import SwiftUI

/// One metric in depth: D/W/M/6M/Y chart with goal line, highlights, macro tiles.
struct MetricDetailView: View {
    let metric: LugmaMetric
    let onScan: () -> Void

    @Environment(FoodStore.self) private var foodStore
    @Environment(WaterStore.self) private var waterStore
    @Environment(WeightStore.self) private var weightStore
    @Environment(ProfileStore.self) private var profileStore
    @AppStorage(EnergyUnit.storageKey) private var energyUnit = EnergyUnit.defaultUnit
    @AppStorage("weightUnit") private var weightUnitRaw = "lbs"
    @AppStorage(WaterSettings.dailyGoalKey) private var waterGoalMl = WaterSettings.defaultDailyGoalMl
    @State private var range: LugmaRange = .week
    @State private var showLogWeight = false

    private var source: LugmaDataSource {
        LugmaDataSource(
            food: foodStore.entries, water: waterStore.entries, weights: weightStore.entries,
            profile: profileStore.profile,
            units: LugmaUnits(energy: energyUnit, weightInKg: weightUnitRaw == "kg"),
            waterGoalMl: waterGoalMl
        )
    }

    var body: some View {
        let data = source
        let series = data.series(metric, range: range)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                MetricRangePicker(range: $range, color: metric.color)
                MetricChartCard(metric: metric, series: series, source: data)
                    .id(range)
                MetricHighlights(metric: metric, source: data)
                if metric.isNutrient {
                    LugmaSectionHeader(title: String(localized: "Macros"))
                    MacroTilesRow(values: [LugmaMetric.protein, .carbs, .fat].map {
                        LugmaMacroValue(metric: $0, value: data.series($0, range: range).summary)
                    }, source: data)
                }
                Color.clear.frame(height: 24)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .readableWidth()
        }
        .lugmaCanvas()
        .navigationTitle(Text(metric.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { addButton }
        }
        .sheet(isPresented: $showLogWeight) {
            LogWeightSheet(currentWeightKg: weightStore.latestEntry?.weightKg ?? profileStore.profile.weightKg) { kg, date in
                weightStore.addEntry(WeightEntry(date: date, weightKg: kg))
                LugmaUI.haptic()
            }
        }
    }

    @ViewBuilder
    private var addButton: some View {
        switch metric {
        case .water:
            Button {
                waterStore.add(milliliters: LugmaUI.cupMilliliters, on: .now)
                LugmaUI.haptic()
            } label: { Label("Add a cup", systemImage: "plus") }
        case .weight:
            Button { showLogWeight = true } label: { Label("Log Weight", systemImage: "plus") }
        default:
            Button(action: onScan) { Label("Add Meal", systemImage: "plus") }
        }
    }
}

private struct MetricRangePicker: View {
    @Binding var range: LugmaRange
    let color: Color
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 4) {
            ForEach(LugmaRange.allCases) { item in
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { range = item }
                    AppHaptics.selection()
                } label: {
                    Text(item.shortTitle)
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(range == item ? Color.white : Color.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            if range == item {
                                Capsule().fill(color.gradient).matchedGeometryEffect(id: "pill", in: pill)
                                    .shadow(color: color.opacity(0.4), radius: 6, y: 2)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(LugmaUI.cardFill, in: Capsule())
        .overlay(Capsule().strokeBorder(LugmaUI.hairline, lineWidth: 1))
    }
}

private struct MetricChartCard: View {
    let metric: LugmaMetric
    let series: LugmaSeries
    let source: LugmaDataSource

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(series.summaryLabel)
                .font(.system(.caption, design: .rounded, weight: .bold))
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let summary = series.summary {
                    LugmaCountUpText(value: summary, decimals: metric == .weight || metric == .water ? 1 : 0,
                                     font: .system(size: 40, weight: .heavy, design: .rounded))
                } else {
                    Text("—").font(.system(size: 40, weight: .heavy, design: .rounded)).foregroundStyle(.secondary)
                }
                Text(source.units.unit(for: metric))
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            Text(series.rangeText)
                .font(.system(.subheadline, design: .rounded, weight: .medium))
                .foregroundStyle(.secondary)
            LugmaBarChart(points: series.points, bucket: series.bucket, color: metric.color,
                          goal: source.goal(for: metric), line: metric == .weight, height: 250)
                .padding(.top, 8)
        }
        .lugmaCard(glow: metric.color)
    }
}

private struct MetricHighlights: View {
    let metric: LugmaMetric
    let source: LugmaDataSource

    var body: some View {
        let items = source.highlights(for: metric)
        LugmaSectionHeader(title: String(localized: "Highlights"))
        if items.isEmpty {
            LugmaEmptyState(title: String(localized: "Highlights are on the way"),
                            message: String(localized: "Keep logging and Lugma will spot your trends here."))
                .lugmaCard()
        } else {
            ForEach(items) { LugmaHighlightCard(highlight: $0) }
        }
    }
}

private struct LugmaMacroValue: Identifiable {
    let metric: LugmaMetric
    let value: Double?
    var id: String { metric.rawValue }
}

private struct MacroTilesRow: View {
    let values: [LugmaMacroValue]
    let source: LugmaDataSource

    var body: some View {
        HStack(spacing: 10) {
            ForEach(values) { item in
                MacroTile(metric: item.metric, value: item.value, goal: source.goal(for: item.metric))
            }
        }
    }
}

private struct MacroTile: View {
    let metric: LugmaMetric
    let value: Double?
    let goal: Double?
    @State private var filled = false

    private var progress: Double {
        guard let value, let goal, goal > 0 else { return 0 }
        return min(1, value / goal)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: metric.icon).font(.caption.weight(.bold))
                Text(metric.title).font(.system(.subheadline, design: .rounded, weight: .bold))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(metric.color)
            Text("\(LugmaUI.number(value ?? 0)) g")
                .font(.system(.title3, design: .rounded, weight: .heavy))
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(metric.color.opacity(0.18))
                    Capsule().fill(metric.color.gradient).frame(width: proxy.size.width * (filled ? progress : 0))
                }
            }
            .frame(height: 7)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(metric.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(metric.color.opacity(0.25), lineWidth: 1))
        .onAppear { withAnimation(.spring(response: 0.9, dampingFraction: 0.8).delay(0.2)) { filled = true } }
    }
}
