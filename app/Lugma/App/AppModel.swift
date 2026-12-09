import Foundation
import Observation
import SwiftUI

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: tr("Automatic")
        case .light: tr("Light")
        case .dark: tr("Dark")
        }
    }
    var scheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Launch options used by UI tests and screenshot runs.
enum Launch {
    static let args = ProcessInfo.processInfo.arguments
    static var uiTesting: Bool { args.contains("--ui-testing") }
    static var reset: Bool { args.contains("--reset") }
    static var onboarded: Bool { args.contains("--onboarded") }
    static var mockAI: Bool { args.contains("--mock-ai") }
    static var demo: Bool { args.contains("--demo") }
    static var paywall: Bool { args.contains("--paywall") }

    static func value(_ key: String) -> String? {
        guard let i = args.firstIndex(of: key), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    static var scene: String? { value("-scene") }
    static var language: AppLanguage? { value("-lang").flatMap(AppLanguage.init(rawValue:)) }
}

/// Endless decorative animations (floating samoon, scan sweep, streak pulse). Off under UI tests:
/// XCTest waits for the app to go idle, and a forever-animation never does.
enum Motion {
    static var loops: Bool { !Launch.uiTesting || Launch.args.contains("--screens") }
}

/// Feature switches. Anything unfinished stays OFF in shipped builds.
enum Features {
    /// Lugma Pro paywall UI. No StoreKit products exist yet, so it is OFF.
    static var paywall: Bool { Launch.paywall }
}

@Observable
final class AppModel {
    private let defaults = UserDefaults.standard
    private enum Key {
        static let language = "lugma2.language"
        static let appearance = "lugma2.appearance"
        static let onboarded = "lugma2.onboarded"
        static let profile = "lugma2.profile"
        static let install = "lugma2.install"
    }

    var language: AppLanguage {
        didSet {
            L10n.language = language
            defaults.set(language.rawValue, forKey: Key.language)
        }
    }

    var appearance: Appearance {
        didSet { defaults.set(appearance.rawValue, forKey: Key.appearance) }
    }

    var onboarded: Bool {
        didSet { defaults.set(onboarded, forKey: Key.onboarded) }
    }

    /// Selected tab (kept across a language switch, which rebuilds the view tree).
    var tab: AppTab = .today

    var profile: Profile {
        didSet {
            if let data = try? JSONEncoder().encode(profile) { defaults.set(data, forKey: Key.profile) }
        }
    }

    init() {
        if Launch.reset {
            for key in [Key.language, Key.appearance, Key.onboarded, Key.profile] { UserDefaults.standard.removeObject(forKey: key) }
        }
        let d = UserDefaults.standard
        let lang = Launch.language ?? d.string(forKey: Key.language).flatMap(AppLanguage.init(rawValue:)) ?? .deviceDefault
        language = lang
        L10n.language = lang
        appearance = d.string(forKey: Key.appearance).flatMap(Appearance.init(rawValue:)) ?? .system
        onboarded = Launch.onboarded || d.bool(forKey: Key.onboarded)
        if let data = d.data(forKey: Key.profile), let p = try? JSONDecoder().decode(Profile.self, from: data) {
            profile = p
        } else {
            profile = Profile()
        }
    }

    /// Random per-install id the AI proxy meters by.
    static var installID: String {
        let d = UserDefaults.standard
        if let id = d.string(forKey: Key.install) { return id }
        let id = "lg2-" + UUID().uuidString.lowercased()
        d.set(id, forKey: Key.install)
        return id
    }

    func resetAll() {
        onboarded = false
        profile = Profile()
        tab = .today
    }
}
