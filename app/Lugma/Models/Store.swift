import Foundation
import SwiftData

@Model
final class Meal {
    var id: UUID = UUID()
    var date: Date = Date()
    var nameEn: String = ""
    var nameAr: String = ""
    var emoji: String = "🍽️"
    var kind: String = "dish"
    var unit: String = "plate"
    var quantity: Double = 1
    var kcalPerUnit: Double = 0
    var proteinPerUnit: Double = 0
    var carbsPerUnit: Double = 0
    var fatPerUnit: Double = 0
    var gramsPerUnit: Double = 0
    var mlPerUnit: Double = 0
    var servingDescEn: String = ""
    var servingDescAr: String = ""
    var servingsPerContainer: Double = 0
    var containerUnit: String = ""
    var source: String = "estimated"
    @Attribute(.externalStorage) var photo: Data?

    init(item: FoodItem, date: Date = Date(), photo: Data? = nil) {
        self.date = date
        self.photo = photo
        apply(item)
    }

    func apply(_ item: FoodItem) {
        nameEn = item.nameEn
        nameAr = item.nameAr
        emoji = item.emoji
        kind = item.kind.rawValue
        unit = item.unit
        quantity = item.quantity
        kcalPerUnit = item.perUnit.kcal
        proteinPerUnit = item.perUnit.protein
        carbsPerUnit = item.perUnit.carbs
        fatPerUnit = item.perUnit.fat
        gramsPerUnit = item.gramsPerUnit
        mlPerUnit = item.mlPerUnit
        servingDescEn = item.servingDescEn
        servingDescAr = item.servingDescAr
        servingsPerContainer = item.servingsPerContainer ?? 0
        containerUnit = item.containerUnit ?? ""
        source = item.source.rawValue
    }

    var item: FoodItem {
        FoodItem(nameEn: nameEn, nameAr: nameAr, emoji: emoji,
                 kind: FoodKind(rawValue: kind) ?? .dish, unit: unit, quantity: quantity,
                 perUnit: Nutrients(kcal: kcalPerUnit, protein: proteinPerUnit, carbs: carbsPerUnit, fat: fatPerUnit),
                 gramsPerUnit: gramsPerUnit, mlPerUnit: mlPerUnit,
                 servingDescEn: servingDescEn, servingDescAr: servingDescAr,
                 servingsPerContainer: servingsPerContainer > 0 ? servingsPerContainer : nil,
                 containerUnit: containerUnit.isEmpty ? nil : containerUnit,
                 source: FoodSource(rawValue: source) ?? .estimated)
    }

    var name: String { localized(en: nameEn, ar: nameAr) }
    var total: Nutrients { item.total }
}

@Model
final class WeightEntry {
    var id: UUID = UUID()
    var date: Date = Date()
    var kg: Double = 0

    init(kg: Double, date: Date = Date()) {
        self.kg = kg
        self.date = date
    }
}

@Model
final class WaterDay {
    var dayKey: String = ""
    var cups: Int = 0

    init(dayKey: String, cups: Int = 0) {
        self.dayKey = dayKey
        self.cups = cups
    }
}

enum DayKey {
    static func of(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

enum MealSlot: CaseIterable {
    case breakfast, lunch, dinner, snack

    static func of(_ date: Date) -> MealSlot {
        let h = Calendar.current.component(.hour, from: date)
        switch h {
        case 4..<11: return .breakfast
        case 11..<16: return .lunch
        case 16..<18: return .snack
        case 18..<23: return .dinner
        default: return .snack
        }
    }

    var title: String {
        switch self {
        case .breakfast: tr("Breakfast")
        case .lunch: tr("Lunch")
        case .dinner: tr("Dinner")
        case .snack: tr("Snacks")
        }
    }

    var symbol: String {
        switch self {
        case .breakfast: "sunrise.fill"
        case .lunch: "sun.max.fill"
        case .dinner: "moon.stars.fill"
        case .snack: "cup.and.saucer.fill"
        }
    }
}
