import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }

    /// Light / dark pair.
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { trait in
            let hex = trait.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255,
                           alpha: 1)
        })
    }
}

/// Lugma palette: saffron on warm cream (light) and warm near-black (dark).
enum Palette {
    static let saffron = Color(hex: 0xE8941F)
    static let saffronLight = Color(hex: 0xF7C35B)
    static let saffronDeep = Color(hex: 0xC06A12)
    static let protein = Color(hex: 0x2DBE9E)
    static let carbs = Color(hex: 0xF2A93B)
    static let fat = Color(hex: 0xD9603F)
    static let water = Color(hex: 0x4DA8F0)
    static let weight = Color(hex: 0x8A7CF0)
    static let danger = Color(hex: 0xE5484D)

    static let canvas = Color.dynamic(light: 0xFBF5EA, dark: 0x120E0A)
    static let canvasTop = Color.dynamic(light: 0xFFF1D6, dark: 0x2A1C0E)
    static let card = Color.dynamic(light: 0xFFFFFF, dark: 0x1E1813)
    static let cardStroke = Color.dynamic(light: 0xF0E3CC, dark: 0x3A2E22)
    static let ink = Color.dynamic(light: 0x24180C, dark: 0xFBF1E1)
    static let inkSoft = Color.dynamic(light: 0x7A6650, dark: 0xB8A68E)
    static let chip = Color.dynamic(light: 0xF6EBD8, dark: 0x2C231A)

    static let saffronGradient = LinearGradient(colors: [saffronLight, saffron, saffronDeep],
                                                startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// Warm canvas with a soft saffron glow at the top.
struct CanvasBackground: View {
    var body: some View {
        ZStack(alignment: .top) {
            Palette.canvas
            RadialGradient(colors: [Palette.canvasTop, Palette.canvas.opacity(0)],
                           center: .top, startRadius: 10, endRadius: 420)
                .frame(height: 520)
        }
        .ignoresSafeArea()
    }
}

/// Glass card used across the app.
struct GlassCard: ViewModifier {
    var padding: CGFloat = 18
    var glow: Color = Palette.saffron

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Palette.card.opacity(0.92))
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(Palette.cardStroke, lineWidth: 1)
            )
            .shadow(color: glow.opacity(0.12), radius: 18, x: 0, y: 10)
    }
}

extension View {
    func glassCard(padding: CGFloat = 18, glow: Color = Palette.saffron) -> some View {
        modifier(GlassCard(padding: padding, glow: glow))
    }
}

enum LFont {
    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
    static func title(_ size: CGFloat = 22) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static func body(_ size: CGFloat = 16) -> Font { .system(size: size, weight: .medium, design: .rounded) }
    static func caption(_ size: CGFloat = 13) -> Font { .system(size: size, weight: .semibold, design: .rounded) }
}

/// Big saffron call-to-action.
struct PrimaryButtonStyle: ButtonStyle {
    var enabled = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(LFont.title(18))
            .foregroundStyle(Color(hex: 0x2A1704))
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Capsule().fill(Palette.saffronGradient))
            .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1))
            .shadow(color: Palette.saffron.opacity(0.35), radius: 14, x: 0, y: 8)
            .opacity(enabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct SoftButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(LFont.body(15))
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(Capsule().fill(Palette.chip))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

enum Haptic {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func soft() { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    static func heavy() { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
    static func select() { UISelectionFeedbackGenerator().selectionChanged() }
}
