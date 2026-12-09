import SwiftUI

/// Top of the Trends tab: title + one tile per metric, each opening its detail page.
struct TrendsMetricsSection: View {
    @Environment(FoodStore.self) private var foodStore
    @Environment(WaterStore.self) private var waterStore
    @Environment(WeightStore.self) private var weightStore
    @Environment(ProfileStore.self) private var profileStore
    @AppStorage(EnergyUnit.storageKey) private var energyUnit = EnergyUnit.defaultUnit
    @AppStorage("weightUnit") private var weightUnitRaw = "lbs"
    @AppStorage(WaterSettings.dailyGoalKey) private var waterGoalMl = WaterSettings.defaultDailyGoalMl

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        let data = LugmaDataSource(
            food: foodStore.entries, water: waterStore.entries, weights: weightStore.entries,
            profile: profileStore.profile,
            units: LugmaUnits(energy: energyUnit, weightInKg: weightUnitRaw == "kg"),
            waterGoalMl: waterGoalMl
        )
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                LugmaMarkBadge(size: 40)
                VStack(alignment: .leading, spacing: 0) {
                    Text("LAST 7 DAYS")
                        .font(.system(.caption, design: .rounded, weight: .bold))
                        .foregroundStyle(LugmaUI.amber)
                    Text("Trends")
                        .font(.system(size: 34, weight: .heavy, design: .rounded))
                }
            }
            .padding(.top, 8)
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(LugmaMetric.allCases) { metric in
                    NavigationLink(value: metric) {
                        TrendTile(metric: metric, data: data)
                    }
                    .buttonStyle(LugmaPressStyle())
                }
            }
            LugmaSectionHeader(title: String(localized: "Body & Activity"))
        }
    }
}

private struct TrendTile: View {
    let metric: LugmaMetric
    let data: LugmaDataSource

    var body: some View {
        let points = data.lastDays(metric, count: 7)
        let average = data.averageOfLogged(points)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                LugmaIconTile(systemName: metric.icon, color: metric.color, size: 24)
                Text(metric.title)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(metric.color)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.caption2.weight(.bold)).foregroundStyle(.tertiary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(average.map { data.units.display($0, for: metric) } ?? "—")
                    .font(.system(.title2, design: .rounded, weight: .heavy))
                Text(data.units.unit(for: metric))
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            LugmaMiniChart(values: points.map(\.value), color: metric.color, line: metric.usesLineChart)
                .frame(height: 36)
        }
        .foregroundStyle(.primary)
        .lugmaCard(padding: 14, glow: metric.color)
    }
}
