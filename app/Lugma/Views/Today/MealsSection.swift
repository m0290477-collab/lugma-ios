import SwiftData
import SwiftUI

struct MealsSection: View {
    var meals: [Meal]
    var highlight: UUID?
    var openScan: () -> Void
    var onSelect: (Meal) -> Void

    private struct SlotGroup: Identifiable {
        var slot: MealSlot
        var meals: [Meal]
        var id: MealSlot { slot }
    }

    private var groups: [SlotGroup] {
        MealSlot.allCases.compactMap { slot in
            let list = meals.filter { MealSlot.of($0.date) == slot }
            return list.isEmpty ? nil : SlotGroup(slot: slot, meals: list)
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            SectionHeader(title: tr("Meals"), trailing: meals.isEmpty ? nil : tr("%@ items", String(meals.count)))
            if meals.isEmpty {
                EmptyMeals(openScan: openScan)
            } else {
                ForEach(groups) { group in
                    MealGroup(slot: group.slot, meals: group.meals, highlight: highlight, onSelect: onSelect)
                }
            }
        }
    }
}

struct EmptyMeals: View {
    var openScan: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            SamoonMark(size: 84)
            Text(tr("Nothing logged yet")).font(LFont.title(18)).foregroundStyle(Palette.ink)
            Text(tr("Snap your first meal and Lugma does the rest."))
                .font(LFont.body(14)).foregroundStyle(Palette.inkSoft)
                .multilineTextAlignment(.center)
            Button(tr("Scan a meal"), action: openScan)
                .buttonStyle(SoftButtonStyle())
                .accessibilityIdentifier("today.emptyScan")
        }
        .frame(maxWidth: .infinity)
        .glassCard(padding: 22)
    }
}

struct MealGroup: View {
    var slot: MealSlot
    var meals: [Meal]
    var highlight: UUID?
    var onSelect: (Meal) -> Void

    private var kcal: Double { meals.reduce(0) { $0 + $1.total.kcal } }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label(slot.title, systemImage: slot.symbol)
                    .font(LFont.caption(14)).foregroundStyle(Palette.saffron)
                Spacer()
                Text(verbatim: Fmt.int(kcal) + " " + tr("kcal"))
                    .font(LFont.caption(13)).foregroundStyle(Palette.inkSoft)
            }
            .padding(.bottom, 8)
            ForEach(meals) { meal in
                MealRow(meal: meal, highlighted: meal.id == highlight)
                    .onTapGesture {
                        Haptic.tap()
                        onSelect(meal)
                    }
                if meal.id != meals.last?.id { Divider().padding(.leading, 64) }
            }
        }
        .glassCard(padding: 14)
    }
}

struct MealRow: View {
    var meal: Meal
    var highlighted: Bool
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 12) {
            FoodThumb(photo: meal.photo, emoji: meal.emoji, size: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(meal.name).font(LFont.body(16)).foregroundStyle(Palette.ink).lineLimit(1)
                Text(detail).font(LFont.caption(12)).foregroundStyle(Palette.inkSoft).lineLimit(1)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 0) {
                Text(Fmt.int(meal.total.kcal)).font(LFont.title(18)).foregroundStyle(Palette.ink).monospacedDigit()
                Text(tr("kcal")).font(LFont.caption(11)).foregroundStyle(Palette.inkSoft)
            }
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: 14).fill(Palette.saffron.opacity(pulse ? 0.16 : 0))
        )
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("meal.row")
        .accessibilityAddTraits(.isButton)
        .onAppear {
            guard highlighted else { return }
            withAnimation(.easeInOut(duration: 0.6).repeatCount(3, autoreverses: true)) { pulse = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { withAnimation { pulse = false } }
        }
    }

    private var detail: String {
        var parts = [meal.item.portionText]
        if meal.mlPerUnit > 0 { parts.append(Units.ml(meal.mlPerUnit * meal.quantity)) }
        parts.append(Fmt.time(meal.date))
        return parts.joined(separator: " · ")
    }
}
