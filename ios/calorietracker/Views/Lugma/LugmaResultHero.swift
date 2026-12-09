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
    var sourceTag: String? = nil
    var sourceIcon: String = "sparkles"

    var body: some View {
        VStack(spacing: 14) {
            if let sourceTag {
                Label(sourceTag, systemImage: sourceIcon)
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .foregroundStyle(sourceIcon == "sparkles" ? Color.secondary : LugmaUI.teal)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background((sourceIcon == "sparkles" ? Color.secondary : LugmaUI.teal).opacity(0.14), in: Capsule())
                    .accessibilityLabel(Text("Nutrition source: \(sourceTag)"))
            }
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
        .lugmaTilt()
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

/// Servings stepper + one-tap "whole container" for packaged products (build 6).
struct PackagedServingControls: View {
    let servings: Double
    let servingsPerContainer: Double
    let containerTitle: String
    let onChange: (Double) -> Void
    let onWholeContainer: () -> Void

    private var isWhole: Bool { abs(servings - servingsPerContainer) < 0.01 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Servings")
                Spacer()
                Button { onChange(max(0.5, servings - 1 < 0.5 ? 0.5 : servings - 1)) } label: {
                    Image(systemName: "minus.circle.fill").font(.title2)
                }
                .buttonStyle(.plain)
                .foregroundStyle(LugmaUI.saffron)
                .accessibilityLabel(Text("Fewer servings"))
                Text(ServingUnitEditor.formatQuantity(servings))
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                    .monospacedDigit()
                    .frame(minWidth: 40)
                Button { onChange(servings + 1) } label: {
                    Image(systemName: "plus.circle.fill").font(.title2)
                }
                .buttonStyle(.plain)
                .foregroundStyle(LugmaUI.saffron)
                .accessibilityLabel(Text("More servings"))
            }
            Button(action: onWholeContainer) {
                HStack {
                    Image(systemName: isWhole ? "checkmark.circle.fill" : "takeoutbag.and.cup.and.straw.fill")
                    Text("Whole \(containerTitle) · \(ServingUnitEditor.formatQuantity(servingsPerContainer)) servings")
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(isWhole ? Color.white : LugmaUI.amber)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background {
                    if isWhole {
                        Capsule().fill(LugmaUI.accentGradient)
                    } else {
                        Capsule().fill(LugmaUI.saffron.opacity(0.14))
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }
}
