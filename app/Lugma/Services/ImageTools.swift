import ImageIO
import SwiftData
import UIKit

enum ImageTools {
    /// Long side ≤ maxSide, JPEG. Used for the AI upload (keeps requests small and fast).
    static func jpegForUpload(_ image: UIImage, maxSide: CGFloat = 1280) -> Data? {
        resized(image, maxSide: maxSide).jpegData(compressionQuality: 0.72)
    }

    /// Small thumbnail stored with a logged meal.
    static func thumbnail(_ image: UIImage) -> Data? {
        resized(image, maxSide: 480).jpegData(compressionQuality: 0.7)
    }

    static func resized(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxSide, longest > 0 else { return image }
        let scale = maxSide / longest
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    static func downscaled(data: Data, maxSide: Int = 1600) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }

    static func sample(_ name: String) -> UIImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "jpg"),
              let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }
}

/// Demo content for screenshots (`--demo`). Never used in normal launches.
enum DemoData {
    static func seed(into context: ModelContext) {
        let cal = Calendar.current
        let now = Date()
        func at(_ hour: Int, daysAgo: Int = 0) -> Date {
            let day = cal.date(byAdding: .day, value: -daysAgo, to: now) ?? now
            return cal.date(bySettingHour: hour, minute: 15, second: 0, of: day) ?? day
        }
        let food = ImageTools.sample("sample_food").flatMap(ImageTools.thumbnail)
        let breakfast = FoodItem(nameEn: "Geymar with honey", nameAr: "قيمر وعسل", emoji: "🍯", kind: .dish, unit: "plate",
                                 quantity: 1, perUnit: Nutrients(kcal: 450, protein: 6, carbs: 22, fat: 38), gramsPerUnit: 120)
        let samoon = FoodItem(nameEn: "Samoon", nameAr: "صمون", emoji: "🥖", kind: .item, unit: "loaf", quantity: 1,
                              perUnit: Nutrients(kcal: 270, protein: 9, carbs: 54, fat: 2), gramsPerUnit: 100)
        let lunch = FoodItem(nameEn: "Chicken tikka with rice and hummus", nameAr: "تكة دجاج مع تمن وحمص", emoji: "🍢",
                             kind: .dish, unit: "plate", quantity: 1, perUnit: Nutrients(kcal: 780, protein: 45, carbs: 65, fat: 38),
                             gramsPerUnit: 550)
        let tea = FoodItem(nameEn: "Iraqi tea", nameAr: "شاي عراقي", emoji: "🫖", kind: .drink, unit: "glass", quantity: 2,
                           perUnit: Nutrients(kcal: 35, protein: 0, carbs: 9, fat: 0), gramsPerUnit: 100, mlPerUnit: 100)
        context.insert(Meal(item: breakfast, date: at(8)))
        context.insert(Meal(item: samoon, date: at(8)))
        context.insert(Meal(item: lunch, date: at(13), photo: food))
        context.insert(Meal(item: tea, date: at(17)))
        for d in 1...6 {
            let kcal = [1850.0, 2120, 1760, 1990, 2240, 1680][d - 1]
            let item = FoodItem(nameEn: "Dolma", nameAr: "دولمة", emoji: "🫑", kind: .dish, unit: "plate", quantity: 1,
                                perUnit: Nutrients(kcal: kcal, protein: 80, carbs: 220, fat: 70), gramsPerUnit: 350)
            context.insert(Meal(item: item, date: at(14, daysAgo: d)))
        }
        let weights = [81.2, 80.9, 80.7, 80.8, 80.3, 80.1, 79.8, 79.6]
        for (i, kg) in weights.enumerated() {
            context.insert(WeightEntry(kg: kg, date: at(7, daysAgo: (weights.count - 1 - i) * 4)))
        }
        context.insert(WaterDay(dayKey: DayKey.of(now), cups: 5))
        try? context.save()
    }
}
