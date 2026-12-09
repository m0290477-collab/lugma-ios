import Foundation

/// Barcode → product via Open Food Facts (free, public database).
enum BarcodeLookup {
    static func lookup(_ code: String) async throws -> FoodItem {
        if Launch.mockAI { return try await MockAI.result(for: "label") }
        let digits = code.filter(\.isNumber)
        guard !digits.isEmpty,
              let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(digits).json?fields=product_name,product_name_ar,brands,nutriments,serving_size,serving_quantity,product_quantity,quantity") else {
            throw AIError.notFound
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("Lugma/1.0 (iOS; hello@irqus.com)", forHTTPHeaderField: "User-Agent")
        let data: Data
        do {
            (data, _) = try await URLSession.shared.data(for: request)
        } catch {
            throw AIError.offline
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (json["status"] as? NSNumber)?.intValue == 1,
              let product = json["product"] as? [String: Any],
              let n = product["nutriments"] as? [String: Any] else {
            throw AIError.notFound
        }
        let name = FoodParser.str(product["product_name"])
        let brand = FoodParser.str(product["brands"]).components(separatedBy: ",").first ?? ""
        let fullName = [brand, name].filter { !$0.isEmpty }.joined(separator: " ")
        let nameAr = FoodParser.str(product["product_name_ar"])
        let servingGrams = FoodParser.num(product["serving_quantity"])
        let packageGrams = FoodParser.num(product["product_quantity"])

        let perServingKcal = FoodParser.num(n["energy-kcal_serving"])
        let per100Kcal = FoodParser.num(n["energy-kcal_100g"])
        guard perServingKcal > 0 || per100Kcal > 0 else { throw AIError.notFound }

        var item = FoodItem(nameEn: fullName.isEmpty ? "Product" : fullName,
                            nameAr: nameAr.isEmpty ? (fullName.isEmpty ? "منتج" : fullName) : nameAr,
                            emoji: "🛒", kind: .packaged, unit: "serving", quantity: 1, source: .barcode)
        if perServingKcal > 0 {
            item.perUnit = Nutrients(kcal: perServingKcal,
                                     protein: FoodParser.num(n["proteins_serving"]),
                                     carbs: FoodParser.num(n["carbohydrates_serving"]),
                                     fat: FoodParser.num(n["fat_serving"]))
            item.gramsPerUnit = servingGrams
            let size = FoodParser.str(product["serving_size"])
            item.servingDescEn = size.isEmpty ? "1 serving" : "1 serving (\(size))"
            item.servingDescAr = size.isEmpty ? "حصة" : "حصة (\(size))"
        } else {
            // Only per-100 g data: log 100 g as one serving.
            item.perUnit = Nutrients(kcal: per100Kcal,
                                     protein: FoodParser.num(n["proteins_100g"]),
                                     carbs: FoodParser.num(n["carbohydrates_100g"]),
                                     fat: FoodParser.num(n["fat_100g"]))
            item.gramsPerUnit = 100
            item.servingDescEn = "100 g"
            item.servingDescAr = "100 غم"
        }
        if item.gramsPerUnit > 0, packageGrams > item.gramsPerUnit * 1.01 {
            item.servingsPerContainer = (packageGrams / item.gramsPerUnit * 10).rounded() / 10
            item.containerUnit = "packet"
        }
        return item
    }
}
