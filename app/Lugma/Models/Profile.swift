import Foundation

enum Sex: String, Codable, CaseIterable, Identifiable {
    case male, female
    var id: String { rawValue }
    var title: String { self == .male ? tr("Male") : tr("Female") }
}

enum Goal: String, Codable, CaseIterable, Identifiable {
    case lose, maintain, gain
    var id: String { rawValue }
    var title: String {
        switch self {
        case .lose: tr("Lose weight")
        case .maintain: tr("Stay healthy")
        case .gain: tr("Build muscle")
        }
    }
    var subtitle: String {
        switch self {
        case .lose: tr("A gentle deficit, about 0.5 kg a week")
        case .maintain: tr("Eat well and keep your weight")
        case .gain: tr("A small surplus with more protein")
        }
    }
    var symbol: String {
        switch self {
        case .lose: "arrow.down.right.circle.fill"
        case .maintain: "heart.circle.fill"
        case .gain: "bolt.circle.fill"
        }
    }
}

enum Activity: String, Codable, CaseIterable, Identifiable {
    case low, light, active, veryActive
    var id: String { rawValue }
    var factor: Double {
        switch self {
        case .low: 1.2
        case .light: 1.375
        case .active: 1.55
        case .veryActive: 1.725
        }
    }
    var title: String {
        switch self {
        case .low: tr("Mostly sitting")
        case .light: tr("Lightly active")
        case .active: tr("Active")
        case .veryActive: tr("Very active")
        }
    }
    var subtitle: String {
        switch self {
        case .low: tr("Desk work, little walking")
        case .light: tr("Walking or exercise 1-3 days a week")
        case .active: tr("Exercise 3-5 days a week")
        case .veryActive: tr("Hard training or physical work")
        }
    }
    var symbol: String {
        switch self {
        case .low: "sofa.fill"
        case .light: "figure.walk"
        case .active: "figure.run"
        case .veryActive: "flame.fill"
        }
    }
}

struct Profile: Codable, Equatable {
    var sex: Sex = .male
    var age: Int = 30
    var heightCm: Double = 172
    var weightKg: Double = 78
    var goal: Goal = .maintain
    var activity: Activity = .light
    var waterGoalCups: Int = 8

    /// Mifflin-St Jeor resting energy.
    var bmr: Double {
        let base = 10 * weightKg + 6.25 * heightCm - 5 * Double(age)
        return sex == .male ? base + 5 : base - 161
    }

    var maintenance: Double { bmr * activity.factor }

    var calorieTarget: Int {
        var target = maintenance
        switch goal {
        case .lose: target -= 500
        case .maintain: break
        case .gain: target += 300
        }
        let floor: Double = sex == .male ? 1500 : 1200
        return Int((max(target, floor) / 10).rounded() * 10)
    }

    var proteinTarget: Int {
        let perKg: Double = goal == .maintain ? 1.4 : 1.8
        return Int((weightKg * perKg).rounded())
    }

    var fatTarget: Int { Int((Double(calorieTarget) * 0.28 / 9).rounded()) }

    var carbsTarget: Int {
        let rest = Double(calorieTarget) - Double(proteinTarget * 4) - Double(fatTarget * 9)
        return max(50, Int((rest / 4).rounded()))
    }

    var bmi: Double { weightKg / pow(heightCm / 100, 2) }
}
