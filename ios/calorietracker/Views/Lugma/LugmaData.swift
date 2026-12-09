import Foundation
import SwiftUI

/// D / W / M / 6M / Y.
enum LugmaRange: String, CaseIterable, Identifiable {
    case day, week, month, sixMonths, year
    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .day: String(localized: "D", comment: "Chart range: day")
        case .week: String(localized: "W", comment: "Chart range: week")
        case .month: String(localized: "M", comment: "Chart range: month")
        case .sixMonths: String(localized: "6M", comment: "Chart range: six months")
        case .year: String(localized: "Y", comment: "Chart range: year")
        }
    }

    var bucket: Calendar.Component {
        switch self {
        case .day: .hour
        case .week, .month: .day
        case .sixMonths: .weekOfYear
        case .year: .month
        }
    }
}

struct LugmaPoint: Identifiable {
    let date: Date
    let value: Double
    var id: Date { date }
}

struct LugmaSeries {
    var points: [LugmaPoint]
    var summary: Double?
    var summaryLabel: String
    var rangeText: String
    var bucket: Calendar.Component
}

struct LugmaHighlight: Identifiable {
    let id: String
    let metric: LugmaMetric
    let text: String
    let bars: [Double]
}

/// Read-only snapshot of the user's logs, bucketed once per view update.
struct LugmaDataSource {
    let food: [FoodEntry]
    let water: [WaterEntry]
    let weights: [WeightEntry]
    let profile: UserProfile
    let units: LugmaUnits
    let waterGoalMl: Int
    var calendar = Calendar.current

    // MARK: Goals and today

    func goal(for metric: LugmaMetric) -> Double? {
        switch metric {
        case .calories: units.energy.displayAmount(kcal: Double(profile.effectiveCalories))
        case .protein: Double(profile.effectiveProtein)
        case .carbs: Double(profile.effectiveCarbs)
        case .fat: Double(profile.effectiveFat)
        case .water: Double(waterGoalMl) / Double(LugmaUI.cupMilliliters)
        case .weight: profile.goalWeightKg.map(weightValue)
        }
    }

    func weightValue(_ kg: Double) -> Double {
        units.weightInKg ? kg : kg * 2.20462
    }

    func value(of entry: FoodEntry, _ metric: LugmaMetric) -> Double {
        switch metric {
        case .calories: units.energy.displayAmount(kcal: Double(entry.calories))
        case .protein: entry.protein
        case .carbs: entry.carbs
        case .fat: entry.fat
        default: 0
        }
    }

    /// Today's total (food, water) or latest reading (weight).
    func today(_ metric: LugmaMetric, now: Date = .now) -> Double? {
        if metric == .weight {
            return weights.max(by: { $0.date < $1.date }).map { weightValue($0.weightKg) }
        }
        return dailyTotals(metric)[calendar.startOfDay(for: now)] ?? 0
    }

    func lastLogged(_ metric: LugmaMetric) -> Date? {
        switch metric {
        case .water: water.map(\.date).max()
        case .weight: weights.map(\.date).max()
        default: food.map(\.timestamp).max()
        }
    }

    // MARK: Buckets

    func dailyTotals(_ metric: LugmaMetric) -> [Date: Double] {
        var totals: [Date: Double] = [:]
        switch metric {
        case .water:
            for entry in water {
                totals[calendar.startOfDay(for: entry.date), default: 0] += Double(entry.milliliters) / Double(LugmaUI.cupMilliliters)
            }
        case .weight:
            var counts: [Date: Double] = [:]
            for entry in weights {
                let day = calendar.startOfDay(for: entry.date)
                totals[day, default: 0] += weightValue(entry.weightKg)
                counts[day, default: 0] += 1
            }
            for (day, count) in counts { totals[day] = (totals[day] ?? 0) / count }
        default:
            for entry in food {
                totals[calendar.startOfDay(for: entry.timestamp), default: 0] += value(of: entry, metric)
            }
        }
        return totals
    }

    private func hourlyTotals(_ metric: LugmaMetric, day: Date) -> [Date: Double] {
        var totals: [Date: Double] = [:]
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return totals }
        func hour(_ date: Date) -> Date { calendar.dateInterval(of: .hour, for: date)?.start ?? date }
        switch metric {
        case .water:
            for e in water where e.date >= start && e.date < end {
                totals[hour(e.date), default: 0] += Double(e.milliliters) / Double(LugmaUI.cupMilliliters)
            }
        case .weight:
            for e in weights where e.date >= start && e.date < end { totals[hour(e.date)] = weightValue(e.weightKg) }
        default:
            for e in food where e.timestamp >= start && e.timestamp < end {
                totals[hour(e.timestamp), default: 0] += value(of: e, metric)
            }
        }
        return totals
    }

    /// Last `count` days ending today, zero for days without logs (weight: skipped).
    func lastDays(_ metric: LugmaMetric, count: Int, endingDaysAgo: Int = 0, now: Date = .now) -> [LugmaPoint] {
        let totals = dailyTotals(metric)
        let today = calendar.startOfDay(for: now)
        return (0..<count).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -(offset + endingDaysAgo), to: today) else { return nil }
            if metric == .weight {
                return totals[day].map { LugmaPoint(date: day, value: $0) }
            }
            return LugmaPoint(date: day, value: totals[day] ?? 0)
        }
    }

    // MARK: Series for the detail chart

    func series(_ metric: LugmaMetric, range: LugmaRange, now: Date = .now) -> LugmaSeries {
        let average = String(localized: "Average").uppercased()
        switch range {
        case .day:
            let start = calendar.startOfDay(for: now)
            let hours = hourlyTotals(metric, day: now)
            let points = (0..<24).compactMap { h -> LugmaPoint? in
                guard let date = calendar.date(byAdding: .hour, value: h, to: start) else { return nil }
                if metric == .weight { return hours[date].map { LugmaPoint(date: date, value: $0) } }
                return LugmaPoint(date: date, value: hours[date] ?? 0)
            }
            let summary: Double? = metric == .weight ? points.last?.value : points.reduce(0) { $0 + $1.value }
            return LugmaSeries(points: points,
                               summary: summary,
                               summaryLabel: metric == .weight ? String(localized: "Latest").uppercased() : String(localized: "Total").uppercased(),
                               rangeText: now.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()),
                               bucket: .hour)
        case .week, .month:
            let points = lastDays(metric, count: range == .week ? 7 : 30, now: now)
            return LugmaSeries(points: points, summary: averageOfLogged(points), summaryLabel: average,
                               rangeText: rangeText(points), bucket: .day)
        case .sixMonths, .year:
            let points = grouped(metric, component: range == .year ? .month : .weekOfYear,
                                 count: range == .year ? 12 : 26, now: now)
            let days = lastDays(metric, count: range == .year ? 365 : 182, now: now)
            return LugmaSeries(points: points, summary: averageOfLogged(days), summaryLabel: average,
                               rangeText: rangeText(points), bucket: range.bucket)
        }
    }

    /// Average daily value per week or month (days with logs only).
    private func grouped(_ metric: LugmaMetric, component: Calendar.Component, count: Int, now: Date) -> [LugmaPoint] {
        let totals = dailyTotals(metric)
        guard let current = calendar.dateInterval(of: component, for: now)?.start else { return [] }
        return (0..<count).reversed().compactMap { offset in
            guard let start = calendar.date(byAdding: component, value: -offset, to: current),
                  let interval = calendar.dateInterval(of: component, for: start) else { return nil }
            let values = totals.filter { interval.contains($0.key) && $0.value > 0 }.map(\.value)
            if values.isEmpty { return metric == .weight ? nil : LugmaPoint(date: start, value: 0) }
            return LugmaPoint(date: start, value: values.reduce(0, +) / Double(values.count))
        }
    }

    func averageOfLogged(_ points: [LugmaPoint]) -> Double? {
        let logged = points.map(\.value).filter { $0 > 0 }
        guard !logged.isEmpty else { return nil }
        return logged.reduce(0, +) / Double(logged.count)
    }

    private func rangeText(_ points: [LugmaPoint]) -> String {
        guard let first = points.first?.date, let last = points.last?.date else { return "" }
        let start = first.formatted(.dateTime.month(.abbreviated).day())
        let end = last.formatted(.dateTime.month(.abbreviated).day().year())
        return "\(start) – \(end)"
    }

    // MARK: Highlights

    func highlights(now: Date = .now) -> [LugmaHighlight] {
        [proteinTrend(now), calorieGoalDays(now), waterAverage(now), weightChange(now), streak(now)].compactMap { $0 }
    }

    func highlights(for metric: LugmaMetric) -> [LugmaHighlight] {
        highlights().filter { $0.metric == metric }
    }

    private func bars(_ metric: LugmaMetric, _ now: Date) -> [Double] {
        lastDays(metric, count: 7, now: now).map(\.value)
    }

    private func proteinTrend(_ now: Date) -> LugmaHighlight? {
        guard let this = averageOfLogged(lastDays(.protein, count: 7, now: now)),
              let last = averageOfLogged(lastDays(.protein, count: 7, endingDaysAgo: 7, now: now)), last > 0 else { return nil }
        let change = (this - last) / last
        guard abs(change) >= 0.03 else { return nil }
        let pct = (abs(change)).formatted(.percent.precision(.fractionLength(0)))
        let text = change > 0
            ? String(localized: "You ate \(pct) more protein this week than last week.")
            : String(localized: "You ate \(pct) less protein this week than last week.")
        return LugmaHighlight(id: "protein", metric: .protein, text: text, bars: bars(.protein, now))
    }

    private func calorieGoalDays(_ now: Date) -> LugmaHighlight? {
        guard let goal = goal(for: .calories) else { return nil }
        let logged = lastDays(.calories, count: 7, now: now).filter { $0.value > 0 }
        guard logged.count >= 2 else { return nil }
        let under = logged.filter { $0.value <= goal }.count
        let text = String(localized: "Your calories were at or under goal on \(under.formatted()) of \(logged.count.formatted()) logged days this week.")
        return LugmaHighlight(id: "calories", metric: .calories, text: text, bars: bars(.calories, now))
    }

    private func waterAverage(_ now: Date) -> LugmaHighlight? {
        guard let avg = averageOfLogged(lastDays(.water, count: 7, now: now)) else { return nil }
        let text = String(localized: "You're drinking \(LugmaUI.number(avg, decimals: 1)) cups of water a day on average this week.")
        return LugmaHighlight(id: "water", metric: .water, text: text, bars: bars(.water, now))
    }

    private func weightChange(_ now: Date) -> LugmaHighlight? {
        guard let start = calendar.date(byAdding: .day, value: -30, to: now) else { return nil }
        let recent = weights.filter { $0.date >= start }.sorted { $0.date < $1.date }
        guard let first = recent.first, let last = recent.last, recent.count >= 2 else { return nil }
        let delta = weightValue(last.weightKg) - weightValue(first.weightKg)
        let amount = "\(LugmaUI.number(abs(delta), decimals: 1)) \(units.unit(for: .weight))"
        let text = delta < 0
            ? String(localized: "You're down \(amount) in the last 30 days.")
            : String(localized: "You're up \(amount) in the last 30 days.")
        return LugmaHighlight(id: "weight", metric: .weight, text: text, bars: recent.suffix(7).map { weightValue($0.weightKg) })
    }

    private func streak(_ now: Date) -> LugmaHighlight? {
        let days = Set(food.map { calendar.startOfDay(for: $0.timestamp) })
        var count = 0
        var day = calendar.startOfDay(for: now)
        if !days.contains(day), let yesterday = calendar.date(byAdding: .day, value: -1, to: day) { day = yesterday }
        while days.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        guard count >= 2 else { return nil }
        let text = String(localized: "You've logged your meals \(count.formatted()) days in a row. Keep it going!")
        return LugmaHighlight(id: "streak", metric: .calories, text: text, bars: bars(.calories, now))
    }
}
