import Charts
import SwiftData
import SwiftUI

struct ProgressTab: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \Meal.date) private var meals: [Meal]
    @Query(sort: \WeightEntry.date) private var weights: [WeightEntry]
    @State private var addWeight = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                HStack {
                    Text(tr("Progress")).font(LFont.display(32)).foregroundStyle(Palette.ink)
                        .accessibilityIdentifier("progress.title")
                    Spacer()
                }
                .padding(.top, 8)
                StreakCard(streak: ProgressMath.streak(meals: meals), daysLogged: ProgressMath.daysLogged(meals: meals, last: 7))
                WeekCard(days: ProgressMath.week(meals: meals), target: Double(model.profile.calorieTarget))
                WeightCard(weights: weights, profile: model.profile, add: { addWeight = true })
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 24)
        }
        .sheet(isPresented: $addWeight) {
            AddWeightSheet(start: weights.last?.kg ?? model.profile.weightKg)
        }
    }
}

struct DayTotal: Identifiable {
    var date: Date
    var kcal: Double
    var id: Date { date }
}

enum ProgressMath {
    static func week(meals: [Meal]) -> [DayTotal] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<7).reversed().map { back in
            let day = cal.date(byAdding: .day, value: -back, to: today) ?? today
            let end = cal.date(byAdding: .day, value: 1, to: day) ?? day
            let kcal = meals.filter { $0.date >= day && $0.date < end }.reduce(0) { $0 + $1.total.kcal }
            return DayTotal(date: day, kcal: kcal)
        }
    }

    /// Consecutive days with at least one meal, ending today (or yesterday if today is empty so far).
    static func streak(meals: [Meal]) -> Int {
        let cal = Calendar.current
        let days = Set(meals.map { cal.startOfDay(for: $0.date) })
        var day = cal.startOfDay(for: Date())
        if !days.contains(day) { day = cal.date(byAdding: .day, value: -1, to: day) ?? day }
        var count = 0
        while days.contains(day) {
            count += 1
            day = cal.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return count
    }

    static func daysLogged(meals: [Meal], last: Int) -> Int {
        week(meals: meals).filter { $0.kcal > 0 }.count
    }
}

struct StreakCard: View {
    var streak: Int
    var daysLogged: Int

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().fill(Palette.saffronGradient).frame(width: 64, height: 64)
                    .shadow(color: Palette.saffron.opacity(0.4), radius: 12, y: 6)
                Image(systemName: "flame.fill").font(.system(size: 28, weight: .bold)).foregroundStyle(.white)
                    .symbolEffect(.pulse, options: .repeating, isActive: streak > 0 && Motion.loops)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(tr("%@ day streak", String(streak)))
                    .font(LFont.title(22)).foregroundStyle(Palette.ink)
                    .accessibilityIdentifier("progress.streak")
                Text(tr("%@ of the last 7 days logged", String(daysLogged)))
                    .font(LFont.body(14)).foregroundStyle(Palette.inkSoft)
            }
            Spacer(minLength: 0)
        }
        .glassCard()
    }
}

struct WeekCard: View {
    var days: [DayTotal]
    var target: Double

    private var average: Double {
        let logged = days.filter { $0.kcal > 0 }
        return logged.isEmpty ? 0 : logged.reduce(0) { $0 + $1.kcal } / Double(logged.count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(tr("This week")).font(LFont.title(19)).foregroundStyle(Palette.ink)
                Spacer()
                Text(tr("Avg %@ kcal", Fmt.int(average))).font(LFont.caption()).foregroundStyle(Palette.inkSoft)
            }
            Chart {
                ForEach(days) { d in
                    BarMark(x: .value("Day", Fmt.shortDay(d.date)), y: .value("kcal", d.kcal))
                        .foregroundStyle(d.kcal > target * 1.05 ? AnyShapeStyle(Palette.fat) : AnyShapeStyle(Palette.saffronGradient))
                        .cornerRadius(8)
                }
                RuleMark(y: .value("Goal", target))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .foregroundStyle(Palette.inkSoft)
            }
            .chartYAxis { AxisMarks(position: .leading) }
            .frame(height: 170)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityIdentifier("progress.weekChart")
        }
        .glassCard()
    }
}

struct WeightCard: View {
    var weights: [WeightEntry]
    var profile: Profile
    var add: () -> Void

    private var current: Double { weights.last?.kg ?? profile.weightKg }
    private var change: Double { (weights.last?.kg ?? 0) - (weights.first?.kg ?? 0) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(tr("Weight")).font(LFont.title(19)).foregroundStyle(Palette.ink)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(String(format: "%.1f", current))
                            .font(LFont.display(34)).foregroundStyle(Palette.ink).monospacedDigit()
                            .accessibilityIdentifier("progress.weight")
                        Text(tr("kg")).font(LFont.caption()).foregroundStyle(Palette.inkSoft)
                    }
                    if weights.count > 1 {
                        Text(tr("%@ kg since you started", String(format: "%+.1f", change)))
                            .font(LFont.caption(13))
                            .foregroundStyle(change <= 0 ? Palette.protein : Palette.fat)
                    }
                }
                Spacer()
                Button(action: { Haptic.tap(); add() }) {
                    Label(tr("Log weight"), systemImage: "plus")
                }
                .buttonStyle(SoftButtonStyle())
                .accessibilityIdentifier("progress.addWeight")
            }
            if weights.count > 1 {
                Chart(weights) { w in
                    LineMark(x: .value("Date", w.date), y: .value("kg", w.kg))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(Palette.weight)
                        .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                    AreaMark(x: .value("Date", w.date), yStart: .value("min", (weights.map(\.kg).min() ?? 0) - 1), yEnd: .value("kg", w.kg))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(LinearGradient(colors: [Palette.weight.opacity(0.3), .clear], startPoint: .top, endPoint: .bottom))
                    PointMark(x: .value("Date", w.date), y: .value("kg", w.kg))
                        .foregroundStyle(Palette.weight)
                        .symbolSize(28)
                }
                .chartYScale(domain: ((weights.map(\.kg).min() ?? 0) - 1)...((weights.map(\.kg).max() ?? 100) + 1))
                .frame(height: 150)
                .environment(\.layoutDirection, .leftToRight)
            } else {
                Text(tr("Log your weight each week to see your trend."))
                    .font(LFont.body(14)).foregroundStyle(Palette.inkSoft)
            }
        }
        .glassCard(glow: Palette.weight)
    }
}

struct AddWeightSheet: View {
    var start: Double
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    @State private var kg: Double = 70

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                NumberField(title: tr("Weight"), value: $kg, range: 35...220, step: 0.1, unit: tr("kg"), id: "newWeight")
                Spacer()
                Button(tr("Save")) {
                    context.insert(WeightEntry(kg: (kg * 10).rounded() / 10))
                    try? context.save()
                    model.profile.weightKg = (kg * 10).rounded() / 10
                    Haptic.success()
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("weight.save")
            }
            .padding(22)
            .background(Palette.canvas.ignoresSafeArea())
            .navigationTitle(tr("Log weight"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Cancel")) { dismiss() }.accessibilityIdentifier("weight.cancel")
                }
            }
        }
        .presentationDetents([.medium])
        .onAppear { kg = start }
    }
}
