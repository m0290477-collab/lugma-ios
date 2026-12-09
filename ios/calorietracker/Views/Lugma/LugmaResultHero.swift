import SwiftUI

/// Top of the food review sheet: name, calories rolling up, three macro rings.
struct LugmaResultHero: View {
    let name: String
    let calories: Double
    let energySymbol: String
    let protein: Double
    let carbs: Double
    let fat: Double
    let profile: UserProfile

    var body: some View {
        VStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                LugmaCountUpText(value: calories, font: .system(size: 52, weight: .heavy, design: .rounded), color: LugmaUI.amber)
                Text(energySymbol)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            if !name.isEmpty {
                Text(name)
                    .font(.system(.headline, design: .rounded, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            HStack(spacing: 18) {
                LugmaMacroRing(metric: .protein, grams: protein, goal: Double(profile.effectiveProtein))
                LugmaMacroRing(metric: .carbs, grams: carbs, goal: Double(profile.effectiveCarbs))
                LugmaMacroRing(metric: .fat, grams: fat, goal: Double(profile.effectiveFat))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .padding(.horizontal, 12)
        .background(LugmaCardBackground())
    }
}

private struct LugmaMacroRing: View {
    let metric: LugmaMetric
    let grams: Double
    let goal: Double

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                LugmaRings(rings: [LugmaRingSpec(id: metric.rawValue, progress: goal > 0 ? grams / goal : 0, color: metric.color)],
                           lineWidth: 8, gap: 0)
                    .frame(width: 64, height: 64)
                Text("\(LugmaUI.number(grams))g")
                    .font(.system(.caption, design: .rounded, weight: .heavy))
            }
            Text(metric.title)
                .font(.system(.caption, design: .rounded, weight: .bold))
                .foregroundStyle(metric.color)
        }
    }
}
