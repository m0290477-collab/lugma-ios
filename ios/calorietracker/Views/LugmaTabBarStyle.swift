import UIKit

/// Lugma's tab bar: rounded labels, a teal hairline on top and saffron badges.
/// The selected colour comes from the accent theme (`.tint` on the TabView).
enum LugmaTabBarStyle {
    @MainActor
    static func apply() {
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.shadowColor = UIColor(red: 0.055, green: 0.549, blue: 0.478, alpha: 0.28)
        let saffron = UIColor(red: 0.949, green: 0.663, blue: 0.231, alpha: 1)
        let normalFont = roundedFont(size: 10, weight: .medium)
        let selectedFont = roundedFont(size: 10, weight: .bold)
        for layout in [appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance, appearance.compactInlineLayoutAppearance] {
            layout.normal.iconColor = .secondaryLabel
            layout.normal.titleTextAttributes = [.foregroundColor: UIColor.secondaryLabel, .font: normalFont]
            layout.selected.titleTextAttributes = [.font: selectedFont]
            layout.normal.badgeBackgroundColor = saffron
            layout.selected.badgeBackgroundColor = saffron
        }
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }

    private static func roundedFont(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.rounded) else { return base }
        return UIFont(descriptor: descriptor, size: size)
    }
}
