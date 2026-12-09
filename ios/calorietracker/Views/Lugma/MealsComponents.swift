import SwiftUI

/// Meals tab title row.
struct MealsHeader: View {
    let isToday: Bool
    let dateTitle: String

    var body: some View {
        HStack(spacing: 12) {
            LugmaMarkBadge(size: 42)
            VStack(alignment: .leading, spacing: 0) {
                Text(isToday ? String(localized: "Today").uppercased() : dateTitle.uppercased())
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .foregroundStyle(LugmaUI.amber)
                Text("Meals")
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
            }
            Spacer()
        }
        .padding(.top, 4)
    }
}

/// The day's calories and macros for the Meals diary; tap for full nutrition.
struct MealsDayTotalsCard: View {
    let eaten: Int
    let goal: Int
    let protein: Double
    let carbs: Double
    let fat: Double
    let onViewMore: () -> Void
    @AppStorage(EnergyUnit.storageKey) private var energyUnit = EnergyUnit.defaultUnit
    @State private var filled = false

    private var progress: Double { goal > 0 ? Double(eaten) / Double(goal) : 0 }
    private var left: Int { goal - eaten }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                LugmaCountUpText(value: energyUnit.displayAmount(kcal: Double(eaten)),
                                 font: .system(size: 36, weight: .heavy, design: .rounded))
                Text(energyUnit.symbol)
                    .font(.system(.headline, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(left >= 0
                     ? String(localized: "\(energyUnit.format(kcal: left)) left")
                     : String(localized: "\(energyUnit.format(kcal: -left)) over"))
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(left >= 0 ? LugmaUI.amber : LugmaUI.fat)
            }
            MealsProgressBar(progress: filled ? progress : 0)
            HStack(spacing: 8) {
                MacroChip(metric: .protein, short: String(localized: "P", comment: "Abbreviation for protein."), grams: protein)
                MacroChip(metric: .carbs, short: String(localized: "C", comment: "Abbreviation for carbs."), grams: carbs)
                MacroChip(metric: .fat, short: String(localized: "F", comment: "Abbreviation for fat."), grams: fat)
                Spacer(minLength: 0)
                Button(action: onViewMore) {
                    Image(systemName: "chart.pie.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(LugmaUI.accentGradient, in: Circle())
                }
                .buttonStyle(LugmaPressStyle())
                .accessibilityLabel(Text("View More"))
            }
        }
        .padding(16)
        .background(LugmaCardBackground())
        .lugmaTilt()
        .onAppear { withAnimation(.spring(response: 0.9, dampingFraction: 0.8).delay(0.1)) { filled = true } }
    }
}

private struct MealsProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(LugmaUI.saffron.opacity(0.16))
                Capsule()
                    .fill(progress > 1 ? AnyShapeStyle(LugmaUI.fat.gradient) : AnyShapeStyle(LugmaUI.accentGradient))
                    .frame(width: proxy.size.width * min(progress, 1))
                    .shadow(color: LugmaUI.saffron.opacity(0.5), radius: 6)
            }
        }
        .frame(height: 12)
    }
}

private struct MacroChip: View {
    let metric: LugmaMetric
    let short: String
    let grams: Double

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(metric.color).frame(width: 8, height: 8)
            Text(verbatim: "\(short) \(LugmaUI.number(grams))g")
                .font(.system(.caption, design: .rounded, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(metric.color.opacity(0.14), in: Capsule())
        .fixedSize()
        .accessibilityLabel(Text(verbatim: "\(metric.title) \(LugmaUI.number(grams))g"))
    }
}
