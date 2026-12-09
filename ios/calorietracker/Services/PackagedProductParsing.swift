import Foundation

/// Lugma build 6: packaged products (label serving by default, whole-container option,
/// liquids in ml / fl oz, source tag). Prompt: GeminiService.packagedProductInstruction.
extension GeminiService.FoodAnalysis {
    func withPackagedProductFields(from json: [String: Any]) -> Self {
        var next = self
        if let source = (json["nutrition_source"] as? String)?.lowercased(), ["label", "brand", "estimated"].contains(source) {
            next.nutritionSource = source
        }
        if let servings = (json["servings_per_container"] as? NSNumber)?.doubleValue, servings > 1.01, servings < 200 {
            next.servingsPerContainer = servings
        }
        if let unit = (json["container_unit"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !unit.isEmpty {
            next.containerUnit = unit.lowercased()
        }
        next.isLiquid = (json["is_liquid"] as? Bool) ?? ((json["is_liquid"] as? NSNumber)?.boolValue ?? false)
        next.servingUnitOptions = Self.packagedOptions(for: next)
        // One serving first: the first option is the label serving with quantity 1.
        if next.servingsPerContainer != nil, let first = next.servingUnitOptions.first {
            next.selectedServingUnit = first.unit
            next.selectedServingQuantity = first.quantity(for: next.servingSizeGrams)
        }
        return next
    }

    /// Makes sure a packaged product has its container unit and a liquid has ml / fl oz,
    /// keeping the model's order (serving unit first) and the 4-option limit of the editor.
    static func packagedOptions(for analysis: Self) -> [ServingUnitOption] {
        let grams = analysis.servingSizeGrams
        guard grams > 0, analysis.servingSizeIsKnown else { return analysis.servingUnitOptions }
        var options = analysis.servingUnitOptions.filter { $0.isValid && !$0.isGramUnit }
        func has(_ unit: String) -> Bool { options.contains { $0.normalizedUnit == unit } }

        if let servings = analysis.servingsPerContainer {
            let unit = analysis.containerUnit ?? "container"
            if !has(unit) {
                let container = ServingUnitOption(unit: unit, gramsPerUnit: grams * servings, quantity: 1 / servings)
                options.insert(container, at: min(1, options.count))
            }
            // The label serving (quantity 1) goes first so it is what gets logged by default.
            if let index = options.firstIndex(where: { abs(($0.quantity ?? 0) - 1) < 0.01 }), index > 0 {
                let serving = options.remove(at: index)
                options.insert(serving, at: 0)
            }
        }
        if analysis.isLiquid {
            let density = options.first { $0.normalizedUnit == "ml" }?.gramsPerUnit ?? 1.0
            if !has("ml") {
                options.append(ServingUnitOption(unit: "ml", gramsPerUnit: density, quantity: grams / density))
            }
            if !has("fl oz") {
                options.append(ServingUnitOption(unit: "fl oz", gramsPerUnit: density * 29.5735, quantity: grams / (density * 29.5735)))
            }
        }
        return Array(options.prefix(4))
    }
}

/// Small helpers for the review sheet.
enum PackagedProductDisplay {
    /// "Label" / "Brand data" / "Estimated".
    static func sourceTitle(_ source: String?) -> String? {
        switch source {
        case "label": String(localized: "Label")
        case "brand": String(localized: "Brand data")
        case "estimated": String(localized: "Estimated")
        default: nil
        }
    }

    static func sourceIcon(_ source: String?) -> String {
        switch source {
        case "label": "doc.text.magnifyingglass"
        case "brand": "checkmark.seal.fill"
        default: "sparkles"
        }
    }
}
