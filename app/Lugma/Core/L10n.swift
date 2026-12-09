import Foundation
import SwiftUI

/// App language. Lugma is Arabic-first and switches language in-app (Me → Language),
/// so strings come from our own table instead of the system bundle lookup.
enum AppLanguage: String, CaseIterable, Identifiable {
    case ar, en
    var id: String { rawValue }

    var isRTL: Bool { self == .ar }
    var nativeName: String { self == .ar ? "العربية" : "English" }
    /// Arabic with Latin digits: clearer for calorie numbers.
    var locale: Locale { Locale(identifier: self == .ar ? "ar-u-nu-latn" : "en_US") }
    var layoutDirection: LayoutDirection { isRTL ? .rightToLeft : .leftToRight }

    static var deviceDefault: AppLanguage {
        let preferred = Locale.preferredLanguages.first?.lowercased() ?? "ar"
        return preferred.hasPrefix("en") ? .en : .ar
    }
}

enum L10n {
    /// Current language; set by AppModel. Read by `tr`.
    static var language: AppLanguage = .ar
}

/// Translate an English key to the current app language.
func tr(_ key: String) -> String {
    guard L10n.language == .ar else { return key }
    return ArabicStrings.table[key] ?? key
}

/// Translate and fill %@ / %d placeholders in order.
func tr(_ key: String, _ args: CVarArg...) -> String {
    String(format: tr(key), locale: L10n.language.locale, arguments: args)
}

/// Pick the right one of two names.
func localized(en: String, ar: String) -> String {
    if L10n.language == .ar { return ar.isEmpty ? en : ar }
    return en.isEmpty ? ar : en
}

enum Fmt {
    static func int(_ value: Double) -> String { String(Int(value.rounded())) }

    /// Keeps "60/109" in reading order inside Arabic (right-to-left) text.
    static func ltr(_ text: String) -> String { "\u{2066}" + text + "\u{2069}" }

    static func grams(_ value: Double) -> String {
        tr("%@ g", int(value))
    }

    static func qty(_ value: Double) -> String {
        if abs(value - value.rounded()) < 0.01 { return String(Int(value.rounded())) }
        if abs(value * 2 - (value * 2).rounded()) < 0.01 {
            let whole = Int(value)
            return whole == 0 ? "½" : "\(whole)½"
        }
        var text = String(format: "%.2f", value)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    static func day(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = L10n.language.locale
        f.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
        return f.string(from: date)
    }

    static func shortDay(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = L10n.language.locale
        f.setLocalizedDateFormatFromTemplate("EEE")
        return f.string(from: date)
    }

    static func time(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = L10n.language.locale
        f.timeStyle = .short
        return f.string(from: date)
    }
}
