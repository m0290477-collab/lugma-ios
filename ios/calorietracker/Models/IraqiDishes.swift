import Foundation

/// Lugma's home-cooking shortcuts: common Iraqi / Arab dishes with a typical single portion,
/// so a tap fills the text box with something the AI can price accurately.
nonisolated struct IraqiDish: Identifiable, Hashable {
    let arabic: String
    let english: String
    /// What the chip writes into the description (English portion + Arabic name for the model).
    let portionEN: String
    let portionAR: String
    var id: String { english }
}

nonisolated enum IraqiDishes {
    static let all: [IraqiDish] = [
        IraqiDish(arabic: "تمن", english: "Timman", portionEN: "1 plate Iraqi white rice (timman), about 250 g", portionAR: "صحن تمن عراقي ٢٥٠ غم تقريباً"),
        IraqiDish(arabic: "مرق", english: "Marag", portionEN: "1 bowl Iraqi marag (tomato stew with meat and vegetables), about 300 g", portionAR: "ماعون مرق عراقي باللحم والخضار ٣٠٠ غم تقريباً"),
        IraqiDish(arabic: "تمن ومرق", english: "Timman & marag", portionEN: "Iraqi timman with bamia marag, 1 plate rice + 1 bowl stew", portionAR: "تمن ومرق بامية، صحن تمن وماعون مرق"),
        IraqiDish(arabic: "دولمة", english: "Dolma", portionEN: "Iraqi dolma (stuffed vine leaves, onions and vegetables with rice and meat), 6 pieces", portionAR: "دولمة عراقية ٦ قطع"),
        IraqiDish(arabic: "كبة", english: "Kubba", portionEN: "2 pieces fried Iraqi kubba (bulgur shell, minced meat filling)", portionAR: "٢ كبة عراقية مقلية"),
        IraqiDish(arabic: "مسكوف", english: "Masgouf", portionEN: "Masgouf grilled carp, half a fish about 350 g", portionAR: "سمك مسكوف نص سمكة ٣٥٠ غم تقريباً"),
        IraqiDish(arabic: "باقلاء بالدهن", english: "Bagilla bil dihin", portionEN: "Iraqi bagilla bil dihin (broad beans with bread, egg and ghee), 1 bowl", portionAR: "باقلاء بالدهن ماعون واحد ويا خبز وبيضة"),
        IraqiDish(arabic: "كباب", english: "Kebab", portionEN: "Iraqi lamb kebab, 2 skewers with bread", portionAR: "كباب عراقي شيشين ويا خبز"),
        IraqiDish(arabic: "تكة", english: "Tikka", portionEN: "Iraqi lamb tikka, 2 skewers", portionAR: "تكة لحم شيشين"),
        IraqiDish(arabic: "خبز", english: "Khubz", portionEN: "1 round Iraqi khubz (tannour bread)", portionAR: "خبزة عراقية وحدة (خبز تنور)"),
        IraqiDish(arabic: "كاهي وقيمر", english: "Kahi & geymar", portionEN: "1 kahi pastry with geymar (clotted buffalo cream) and date syrup", portionAR: "كاهي وقيمر ودبس، قطعة وحدة"),
        IraqiDish(arabic: "لفة فلافل", english: "Falafel wrap", portionEN: "1 Iraqi falafel wrap in samoon with amba and salad", portionAR: "لفة فلافل بالصمون ويا عمبة وسلطة"),
        IraqiDish(arabic: "شاورما", english: "Shawarma", portionEN: "1 chicken shawarma sandwich", portionAR: "لفة شاورما دجاج وحدة"),
        IraqiDish(arabic: "برياني", english: "Biryani", portionEN: "1 plate Iraqi biryani with chicken, about 350 g", portionAR: "صحن برياني عراقي بالدجاج ٣٥٠ غم تقريباً"),
        IraqiDish(arabic: "تشريب", english: "Tashreeb", portionEN: "1 bowl Iraqi tashreeb (bread soaked in lamb or chicken broth)", portionAR: "ماعون تشريب لحم"),
        IraqiDish(arabic: "باچة", english: "Pacha", portionEN: "1 bowl Iraqi pacha (head and trotters with bread)", portionAR: "ماعون باچة ويا خبز"),
    ]

    static var prefersArabic: Bool {
        Locale.preferredLanguages.first?.hasPrefix("ar") == true
    }

    static func chipTitle(_ dish: IraqiDish) -> String {
        prefersArabic ? dish.arabic : "\(dish.english) · \(dish.arabic)"
    }

    static func entryText(_ dish: IraqiDish) -> String {
        prefersArabic ? dish.portionAR : dish.portionEN
    }

    static var placeholders: [String] {
        prefersArabic
            ? ["صحن تمن ومرق بامية", "٦ قطع دولمة ولبن", "كاهي وقيمر وچاي", "لفة فلافل بالصمون"]
            : ["Timman and bamia marag, 1 plate", "6 pieces of dolma and a laban", "Kahi with geymar and tea", "Falafel wrap in samoon"]
    }

    /// Appended to Lugma's food prompts so Iraqi and Arab dishes are recognised and portioned
    /// the way they are actually served.
    static let promptHint = """
    Lugma users are often in Iraq or the Arab world and may write in Arabic (including Iraqi dialect) or English. Recognise Iraqi and Arab home dishes by name or by sight, for example: تمن timman (white rice, often cooked with oil or ghee), مرق marag (tomato stew: bamia/okra, fasolia, sabzi, potato, with lamb or chicken), دولمة dolma, كبة kubba (kubbat halab, kubbat burghul, kubbat mosul), مسكوف masgouf (grilled carp), باقلاء بالدهن bagilla bil dihin, كباب kebab, تكة tikka, خبز khubz / صمون samoon, قيمر geymar with كاهي kahi or دبس date syrup, فلافل falafel with amba, شاورما shawarma, برياني Iraqi biryani, تشريب tashreeb, باچة pacha, قوزي quzi, كليجة kleicha. Use typical Iraqi portion sizes and cooking fats (Iraqi home cooking usually uses generous oil or ghee). Keep the dish name in the language the user wrote; when the user wrote in Arabic, the "name" field may be in Arabic.
    """
}
