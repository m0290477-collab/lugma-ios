import Foundation
import UIKit

enum ScanMode: String, CaseIterable, Identifiable {
    case food, label, barcode
    var id: String { rawValue }
    var title: String {
        switch self {
        case .food: tr("Meal")
        case .label: tr("Label")
        case .barcode: tr("Barcode")
        }
    }
    var symbol: String {
        switch self {
        case .food: "fork.knife"
        case .label: "doc.text.viewfinder"
        case .barcode: "barcode.viewfinder"
        }
    }
}

enum AIError: LocalizedError, Equatable {
    case offline
    case quota
    case busy
    case notFood
    case unreadable
    case notFound
    case stalled

    var errorDescription: String? {
        switch self {
        case .offline: tr("No connection. Check the internet and try again.")
        case .quota: tr("You've used today's free scans. They renew tomorrow.")
        case .busy: tr("Lugma is busy right now. Try again in a moment.")
        case .notFood: tr("That doesn't look like food. Try another photo.")
        case .unreadable: tr("Couldn't read that clearly. Try again or type it.")
        case .notFound: tr("Product not found. Snap its nutrition label instead.")
        case .stalled: tr("Lugma is busy right now. Try again in a moment.")
        }
    }
}

/// Talks to the Lugma hosted proxy (Gemini behind it; the key lives only on the server).
enum AIClient {
    static let baseURL = URL(string: "https://irqus.com/lugma/api/v1")!

    static func analyze(image: UIImage, mode: ScanMode) async throws -> FoodItem {
        if Launch.mockAI { return try await MockAI.result(for: mode == .label ? "label" : "food") }
        guard let jpeg = ImageTools.jpegForUpload(image) else { throw AIError.unreadable }
        return try await generate(prompt: Prompts.photo(mode: mode), images: [jpeg.base64EncodedString()])
    }

    static func analyze(text: String) async throws -> FoodItem {
        if Launch.mockAI { return try await MockAI.result(for: text) }
        return try await generate(prompt: Prompts.text(text), images: [])
    }

    /// One automatic retry when the proxy or Gemini is momentarily busy or a request stalls.
    private static func generate(prompt: String, images: [String]) async throws -> FoodItem {
        do {
            return try await generateOnce(prompt: prompt, images: images)
        } catch AIError.busy {
            try await Task.sleep(nanoseconds: 1_500_000_000)
            return try await generateOnce(prompt: prompt, images: images)
        } catch AIError.stalled {
            return try await generateOnce(prompt: prompt, images: images)
        }
    }

    private static func generateOnce(prompt: String, images: [String]) async throws -> FoodItem {
        var request = URLRequest(url: baseURL.appendingPathComponent("generate"))
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(AppModel.installID, forHTTPHeaderField: "X-Lugma-User-Id")
        let body: [String: Any] = [
            "prompt": prompt,
            "images": images,
            "systemInstruction": Prompts.system,
            "responseMimeType": "application/json",
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let result: (Data, URLResponse)
        do {
            result = try await URLSession.shared.data(for: request)
        } catch let error as URLError where error.code == .timedOut {
            throw AIError.stalled
        } catch {
            throw AIError.offline
        }
        let data = result.0
        let response = result.1
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200: break
        case 402: throw AIError.quota
        case 429, 502, 503, 504: throw AIError.busy
        default: throw AIError.unreadable
        }
        guard let outer = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let text = outer["text"] as? String else { throw AIError.unreadable }
        return try FoodParser.parse(text)
    }
}

enum FoodParser {
    static func parse(_ text: String) throws -> FoodItem {
        var raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = raw.firstIndex(of: "{"), let end = raw.lastIndex(of: "}") {
            raw = String(raw[start...end])
        }
        guard let data = raw.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw AIError.unreadable
        }
        if let isFood = json["is_food"] as? Bool, !isFood { throw AIError.notFood }
        let per = json["per_unit"] as? [String: Any] ?? [:]
        let nutrients = Nutrients(kcal: num(per["kcal"]), protein: num(per["protein"]),
                                  carbs: num(per["carbs"]), fat: num(per["fat"]))
        guard nutrients.kcal > 0 || nutrients.protein + nutrients.carbs + nutrients.fat > 0 else {
            throw AIError.unreadable
        }
        let allowedUnits = ["plate", "bowl", "piece", "loaf", "slice", "spoon", "cup", "glass", "serving", "bottle", "can"]
        var unit = (json["unit"] as? String ?? "serving").lowercased()
        if !allowedUnits.contains(unit) { unit = "serving" }
        var quantity = num(json["quantity"])
        if quantity <= 0 || quantity > 50 { quantity = 1 }
        let spc = num(json["servings_per_container"])
        let kind = FoodKind(rawValue: (json["kind"] as? String ?? "dish").lowercased()) ?? .dish
        let source = FoodSource(rawValue: (json["source"] as? String ?? "estimated").lowercased()) ?? .estimated
        let container = (json["container_unit"] as? String)?.lowercased()
        return FoodItem(
            nameEn: str(json["name_en"]).isEmpty ? "Meal" : str(json["name_en"]),
            nameAr: str(json["name_ar"]).isEmpty ? "وجبة" : str(json["name_ar"]),
            emoji: str(json["emoji"]).isEmpty ? "🍽️" : String(str(json["emoji"]).prefix(2)),
            kind: kind,
            unit: unit,
            quantity: quantity,
            perUnit: nutrients,
            gramsPerUnit: num(per["grams"]),
            mlPerUnit: num(per["ml"]),
            servingDescEn: str(json["serving_desc_en"]),
            servingDescAr: str(json["serving_desc_ar"]),
            servingsPerContainer: spc > 1.01 && spc < 200 ? spc : nil,
            containerUnit: (container?.isEmpty ?? true) ? nil : container,
            source: source,
            confidence: num(json["confidence"])
        )
    }

    static func num(_ value: Any?) -> Double {
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String { return Double(s.trimmingCharacters(in: .whitespaces)) ?? 0 }
        return 0
    }

    static func str(_ value: Any?) -> String {
        (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}

/// Deterministic results for UI tests (`--mock-ai`).
enum MockAI {
    static func result(for input: String) async throws -> FoodItem {
        try await Task.sleep(nanoseconds: 600_000_000)
        let text = input.lowercased()
        if text.contains("label") || text.contains("lemonade") {
            return FoodItem(nameEn: "Old Fashioned Lemonade", nameAr: "عصير ليمون", emoji: "🍋", kind: .drink,
                            unit: "serving", quantity: 1, perUnit: Nutrients(kcal: 110, protein: 0, carbs: 28, fat: 0),
                            gramsPerUnit: 250, mlPerUnit: 240, servingDescEn: "1 cup (240 ml)", servingDescAr: "كوب (240 مل)",
                            servingsPerContainer: 6.5, containerUnit: "bottle", source: .label, confidence: 1)
        }
        if text.contains("samoon") || text.contains("صمون") {
            return FoodItem(nameEn: "Samoon", nameAr: "صمون", emoji: "🥖", kind: .item, unit: "loaf", quantity: 2,
                            perUnit: Nutrients(kcal: 270, protein: 9, carbs: 54, fat: 2),
                            gramsPerUnit: 100, servingDescEn: "1 loaf (~100 g)", servingDescAr: "صمونة (~100 غم)")
        }
        return FoodItem(nameEn: "Chicken tikka with rice and hummus", nameAr: "تكة دجاج مع تمن وحمص", emoji: "🍢",
                        kind: .dish, unit: "plate", quantity: 1,
                        perUnit: Nutrients(kcal: 780, protein: 45, carbs: 65, fat: 38),
                        gramsPerUnit: 550, servingDescEn: "1 plate (~550 g)", servingDescAr: "صحن (~550 غم)")
    }
}
