import SwiftData
import SwiftUI

struct TodayView: View {
    var highlight: UUID?
    var openScan: () -> Void
    @Environment(AppModel.self) private var model
    @Query(sort: \Meal.date) private var allMeals: [Meal]
    @State private var day = Calendar.current.startOfDay(for: Date())
    @State private var editing: Meal?

    private var meals: [Meal] {
        let end = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? day
        return allMeals.filter { $0.date >= day && $0.date < end }
    }

    private var totals: Nutrients {
        meals.reduce(Nutrients()) { $0 + $1.total }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                TodayHeader(day: $day)
                CalorieCard(totals: totals, profile: model.profile)
                WaterCard(day: day, goal: model.profile.waterGoalCups)
                MealsSection(meals: meals, highlight: highlight, openScan: openScan) { editing = $0 }
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .padding(.bottom, 24)
        }
        .sheet(item: $editing) { meal in
            EditMealSheet(meal: meal)
        }
    }
}

struct TodayHeader: View {
    @Binding var day: Date
    private var isToday: Bool { Calendar.current.isDateInToday(day) }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(isToday ? tr("Today") : Fmt.day(day))
                    .font(LFont.display(32)).foregroundStyle(Palette.ink)
                    .accessibilityIdentifier("today.title")
                Text(isToday ? Fmt.day(day) : tr("Past day"))
                    .font(LFont.caption(14)).foregroundStyle(Palette.inkSoft)
            }
            Spacer()
            IconButton(symbol: "chevron.backward", size: 38) { shift(-1) }
                .accessibilityIdentifier("today.prevDay")
                .accessibilityLabel(tr("Previous day"))
            if !isToday {
                IconButton(symbol: "chevron.forward", size: 38) { shift(1) }
                    .accessibilityIdentifier("today.nextDay")
                    .accessibilityLabel(tr("Next day"))
            }
        }
        .padding(.top, 8)
    }

    private func shift(_ days: Int) {
        withAnimation(.snappy) {
            day = Calendar.current.date(byAdding: .day, value: days, to: day) ?? day
        }
    }
}

struct CalorieCard: View {
    var totals: Nutrients
    var profile: Profile

    private var target: Double { Double(profile.calorieTarget) }
    private var remaining: Double { target - totals.kcal }

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 20) {
                ZStack {
                    RingView(progress: target > 0 ? totals.kcal / target : 0, lineWidth: 16)
                    VStack(spacing: 0) {
                        Text(Fmt.int(abs(remaining)))
                            .font(LFont.display(34)).foregroundStyle(Palette.ink)
                            .monospacedDigit()
                            .contentTransition(.numericText(value: remaining))
                            .accessibilityIdentifier("today.remaining")
                        Text(remaining >= 0 ? tr("kcal left") : tr("kcal over"))
                            .font(LFont.caption(12)).foregroundStyle(remaining >= 0 ? Palette.inkSoft : Palette.fat)
                    }
                }
                .frame(width: 150, height: 150)
                VStack(alignment: .leading, spacing: 14) {
                    stat(tr("Eaten"), Fmt.int(totals.kcal), "fork.knife", id: "today.eaten")
                    stat(tr("Goal"), Fmt.int(target), "flag.checkered", id: "today.goal")
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 14) {
                MacroBar(title: tr("Protein"), value: totals.protein, target: Double(profile.proteinTarget), color: Palette.protein)
                MacroBar(title: tr("Carbs"), value: totals.carbs, target: Double(profile.carbsTarget), color: Palette.carbs)
                MacroBar(title: tr("Fat"), value: totals.fat, target: Double(profile.fatTarget), color: Palette.fat)
            }
        }
        .glassCard()
    }

    private func stat(_ title: String, _ value: String, _ symbol: String, id: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Palette.saffron)
                .frame(width: 32, height: 32)
                .background(Circle().fill(Palette.chip))
            VStack(alignment: .leading, spacing: 0) {
                Text(value).font(LFont.title(20)).foregroundStyle(Palette.ink).monospacedDigit()
                    .accessibilityIdentifier(id)
                Text(title).font(LFont.caption(12)).foregroundStyle(Palette.inkSoft)
            }
        }
    }
}

struct WaterCard: View {
    var day: Date
    var goal: Int
    @Environment(\.modelContext) private var context
    @Query private var waterDays: [WaterDay]

    private var key: String { DayKey.of(day) }
    private var cups: Int { waterDays.first { $0.dayKey == key }?.cups ?? 0 }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "drop.fill")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Palette.water)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Palette.water.opacity(0.15)))
                .symbolEffect(.bounce, value: cups)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Text(tr("Water")).font(LFont.title(17)).foregroundStyle(Palette.ink)
                    Text(verbatim: "· \(cups * 250) " + tr("ml")).font(LFont.caption()).foregroundStyle(Palette.inkSoft)
                }
                HStack(spacing: 4) {
                    ForEach(0..<goal, id: \.self) { i in
                        Capsule()
                            .fill(i < cups ? Palette.water : Palette.chip)
                            .frame(height: 8)
                    }
                }
                .animation(.spring(response: 0.35, dampingFraction: 0.75), value: cups)
                Text(verbatim: Fmt.ltr("\(cups)/\(goal)") + " " + tr("cups"))
                    .font(LFont.caption(12)).foregroundStyle(Palette.inkSoft)
                    .accessibilityIdentifier("water.count")
            }
            Spacer(minLength: 0)
            IconButton(symbol: "minus", size: 36) { set(cups - 1) }
                .accessibilityIdentifier("water.minus")
                .accessibilityLabel(tr("Remove a cup"))
                .opacity(cups > 0 ? 1 : 0.4)
            IconButton(symbol: "plus", size: 36, tint: Palette.water) { set(cups + 1) }
                .accessibilityIdentifier("water.plus")
                .accessibilityLabel(tr("Add a cup"))
        }
        .glassCard(padding: 16, glow: Palette.water)
    }

    private func set(_ value: Int) {
        let v = max(0, min(20, value))
        if let existing = waterDays.first(where: { $0.dayKey == key }) {
            existing.cups = v
        } else {
            context.insert(WaterDay(dayKey: key, cups: v))
        }
        try? context.save()
    }
}
