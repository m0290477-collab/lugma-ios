import Foundation

/// Nutrition of one unit.
struct Nutrients: Equatable {
    var kcal: Double = 0
    var protein: Double = 0
    var carbs: Double = 0
    var fat: Double = 0

    static func * (lhs: Nutrients, rhs: Double) -> Nutrients {
        Nutrients(kcal: lhs.kcal * rhs, protein: lhs.protein * rhs, carbs: lhs.carbs * rhs, fat: lhs.fat * rhs)
    }

    static func + (lhs: Nutrients, rhs: Nutrients) -> Nutrients {
        Nutrients(kcal: lhs.kcal + rhs.kcal, protein: lhs.protein + rhs.protein,
                  carbs: lhs.carbs + rhs.carbs, fat: lhs.fat + rhs.fat)
    }
}

enum FoodKind: String {
    case dish, item, packaged, drink
}

enum FoodSource: String {
    case label, brand, estimated, barcode

    var title: String {
        switch self {
        case .label: tr("From label")
        case .brand: tr("Brand data")
        case .estimated: tr("Estimated")
        case .barcode: tr("Barcode")
        }
    }

    var symbol: String {
        switch self {
        case .label: "doc.text.magnifyingglass"
        case .brand, .barcode: "checkmark.seal.fill"
        case .estimated: "sparkles"
        }
    }
}

/// One portion choice shown as a chip.
struct PortionChip: Identifiable, Equatable {
    var id: String { "\(quantity)-\(title)" }
    var title: String
    var quantity: Double
}

/// A recognised food, before or after logging. Totals = perUnit × quantity.
struct FoodItem: Equatable {
    var nameEn: String
    var nameAr: String
    var emoji: String = "🍽️"
    var kind: FoodKind = .dish
    var unit: String = "plate"
    var quantity: Double = 1
    var perUnit = Nutrients()
    var gramsPerUnit: Double = 0
    var mlPerUnit: Double = 0
    var servingDescEn: String = ""
    var servingDescAr: String = ""
    var servingsPerContainer: Double? = nil
    var containerUnit: String? = nil
    var source: FoodSource = .estimated
    var confidence: Double = 0.8

    var name: String { localized(en: nameEn, ar: nameAr) }
    var servingDesc: String { localized(en: servingDescEn, ar: servingDescAr) }
    var total: Nutrients { perUnit * quantity }
    var totalGrams: Double { gramsPerUnit * quantity }
    var totalMl: Double { mlPerUnit * quantity }
    var isPackaged: Bool { servingsPerContainer != nil || kind == .packaged }
    var isLiquid: Bool { mlPerUnit > 0 || kind == .drink }

    /// "1 plate", "2 loaves", "½ plate".
    var portionText: String { Units.describe(quantity: quantity, unit: unit) }

    /// Chips under the review hero, chosen by the kind of food.
    var chips: [PortionChip] {
        switch unit {
        case "plate", "bowl":
            return [
                PortionChip(title: Units.describe(quantity: 0.5, unit: unit), quantity: 0.5),
                PortionChip(title: Units.describe(quantity: 1, unit: unit), quantity: 1),
                PortionChip(title: Units.describe(quantity: 2, unit: unit), quantity: 2),
            ]
        case "serving":
            var list = [
                PortionChip(title: tr("1 serving"), quantity: 1),
                PortionChip(title: tr("2 servings"), quantity: 2),
            ]
            if let whole = servingsPerContainer, whole > 1 {
                let name = Units.containerName(containerUnit)
                list.append(PortionChip(title: tr("Whole %@", name), quantity: whole))
            }
            return list
        default:
            return [1.0, 2, 3, 4].map { PortionChip(title: Units.describe(quantity: $0, unit: unit), quantity: $0) }
        }
    }

    /// Step for the fine stepper.
    var step: Double {
        switch unit {
        case "plate", "bowl", "serving", "cup", "glass": 0.5
        default: 1
        }
    }
}

enum Units {
    static func describe(quantity: Double, unit: String) -> String {
        let q = Fmt.qty(quantity)
        let ar = L10n.language == .ar
        switch unit {
        case "plate":
            if ar {
                if abs(quantity - 0.5) < 0.01 { return "نص صحن" }
                if abs(quantity - 1) < 0.01 { return "صحن" }
                if abs(quantity - 2) < 0.01 { return "صحنين" }
                return "\(q) صحون"
            }
            if abs(quantity - 0.5) < 0.01 { return "½ plate" }
            return quantity <= 1 ? "\(q) plate" : "\(q) plates"
        case "bowl":
            if ar {
                if abs(quantity - 0.5) < 0.01 { return "نص طاسة" }
                if abs(quantity - 1) < 0.01 { return "طاسة" }
                if abs(quantity - 2) < 0.01 { return "طاستين" }
                return "\(q) طاسات"
            }
            if abs(quantity - 0.5) < 0.01 { return "½ bowl" }
            return quantity <= 1 ? "\(q) bowl" : "\(q) bowls"
        default:
            let (one, two, many, enOne, enMany) = words(unit)
            if ar {
                if abs(quantity - 1) < 0.01 { return one }
                if abs(quantity - 2) < 0.01 { return two }
                return "\(q) \(many)"
            }
            return "\(q) \(quantity <= 1 ? enOne : enMany)"
        }
    }

    private static func words(_ unit: String) -> (String, String, String, String, String) {
        switch unit {
        case "loaf": ("صمونة", "صمونتين", "صمونات", "loaf", "loaves")
        case "piece": ("قطعة", "قطعتين", "قطع", "piece", "pieces")
        case "slice": ("شريحة", "شريحتين", "شرائح", "slice", "slices")
        case "spoon": ("ملعقة", "ملعقتين", "ملاعق", "spoon", "spoons")
        case "cup": ("كوب", "كوبين", "أكواب", "cup", "cups")
        case "glass": ("كلاص", "كلاصين", "كلاصات", "glass", "glasses")
        case "bottle": ("قنينة", "قنينتين", "قناني", "bottle", "bottles")
        case "can": ("علبة", "علبتين", "علب", "can", "cans")
        case "serving": ("حصة", "حصتين", "حصص", "serving", "servings")
        default: ("حصة", "حصتين", "حصص", "serving", "servings")
        }
    }

    static func containerName(_ unit: String?) -> String {
        let ar = L10n.language == .ar
        switch unit ?? "" {
        case "bottle": return ar ? "القنينة" : "bottle"
        case "can": return ar ? "العلبة" : "can"
        case "carton": return ar ? "الكرتونة" : "carton"
        case "bag": return ar ? "الكيس" : "bag"
        case "box": return ar ? "العلبة" : "box"
        case "packet": return ar ? "الباكيت" : "packet"
        case "bar": return ar ? "القطعة" : "bar"
        default: return ar ? "العبوة" : "pack"
        }
    }

    static func ml(_ value: Double) -> String {
        let flOz = value / 29.5735
        return tr("%@ ml · %@ fl oz", Fmt.int(value), String(format: "%.1f", flOz))
    }
}
