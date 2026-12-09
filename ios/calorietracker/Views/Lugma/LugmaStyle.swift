import SwiftUI
import UIKit

// Lugma design system (build 5): warm cream / deep warm-black canvas, glassy cards with soft
// coloured shadows, saffron accent, bold rounded numbers, one colour per metric.
// Keep every view body in these files small (iOS 27.3 demangler stack-overflow lesson).

enum LugmaUI {
    static let saffron = Color(hex: 0xF2A93B)
    static let amber = Color(hex: 0xE07B1F)
    static let honey = Color(hex: 0xF7CD6B)
    static let teal = Color(hex: 0x2DBE9E)
    static let coral = Color(hex: 0xFF6F61)
    static let carbs = Color(hex: 0xE89A2C)
    static let fat = Color(hex: 0xD9603F)
    static let weight = Color(hex: 0x8A7CF0)
    static let cardRadius: CGFloat = 20
    /// One cup of water, the unit of the +/- buttons.
    static let cupMilliliters = 250

    static let accentGradient = LinearGradient(colors: [honey, saffron, amber], startPoint: .topLeading, endPoint: .bottomTrailing)

    /// Warm cream in light mode, deep warm black in dark mode.
    static var background: Color {
        if AppAppearancePalette.shared.usesGray { return Color(hex: 0x202124) }
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark
            ? UIColor(red: 0.055, green: 0.043, blue: 0.031, alpha: 1)
            : UIColor(red: 0.984, green: 0.965, blue: 0.933, alpha: 1) })
    }

    /// Card fill laid over a thin material: warm white / warm charcoal.
    static var cardFill: Color {
        if AppAppearancePalette.shared.usesGray { return Color(hex: 0x303136) }
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark
            ? UIColor(red: 0.12, green: 0.095, blue: 0.075, alpha: 0.92)
            : UIColor(red: 1, green: 0.995, blue: 0.985, alpha: 0.88) })
    }

    static var hairline: Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark
            ? UIColor(white: 1, alpha: 0.08)
            : UIColor(red: 0.95, green: 0.66, blue: 0.23, alpha: 0.18) })
    }

    static func number(_ value: Double, decimals: Int = 0) -> String {
        value.formatted(.number.precision(.fractionLength(decimals)))
    }

    static func haptic() {
        AppHaptics.impact(.medium)
    }
}

/// Glass card: material + warm fill + hairline + soft coloured shadow.
struct LugmaCardBackground: View {
    var glow: Color = LugmaUI.saffron
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: LugmaUI.cardRadius, style: .continuous)
        shape.fill(.ultraThinMaterial)
            .overlay(shape.fill(LugmaUI.cardFill))
            .overlay(shape.strokeBorder(LugmaUI.hairline, lineWidth: 1))
            .shadow(color: glow.opacity(scheme == .dark ? 0.22 : 0.16), radius: 14, y: 6)
    }
}

struct LugmaCardModifier: ViewModifier {
    var padding: CGFloat = 16
    var glow: Color = LugmaUI.saffron

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LugmaCardBackground(glow: glow))
    }
}

extension View {
    func lugmaCard(padding: CGFloat = 16, glow: Color = LugmaUI.saffron) -> some View {
        modifier(LugmaCardModifier(padding: padding, glow: glow))
    }

    /// The warm canvas behind every redesigned screen.
    func lugmaCanvas() -> some View {
        background(LugmaCanvas().ignoresSafeArea())
    }
}

/// Canvas with a faint saffron glow at the top.
struct LugmaCanvas: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        LugmaUI.background
            .overlay(alignment: .top) {
                RadialGradient(colors: [LugmaUI.saffron.opacity(scheme == .dark ? 0.16 : 0.14), .clear],
                               center: .top, startRadius: 0, endRadius: 420)
                    .frame(height: 420)
                    .allowsHitTesting(false)
            }
    }
}

/// Coloured icon in a rounded tinted square (metric rows, settings rows, tiles).
struct LugmaIconTile: View {
    let systemName: String
    let color: Color
    var size: CGFloat = 30

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.5, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                LinearGradient(colors: [color.opacity(0.85), color], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
            )
            .shadow(color: color.opacity(0.35), radius: 4, y: 2)
    }
}

/// The 3D samoon mark on a saffron disc; it floats gently (off with Reduce Motion).
struct LugmaMarkBadge: View {
    var size: CGFloat = 40
    @State private var float = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image("LugmaBread")
            .resizable()
            .scaledToFit()
            .padding(size * 0.1)
            .offset(y: float ? -size * 0.04 : size * 0.03)
            .rotationEffect(.degrees(float ? -5 : 4))
            .shadow(color: .black.opacity(0.3), radius: size * 0.06, y: size * 0.06)
            .frame(width: size, height: size)
            .background(LugmaUI.accentGradient, in: Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1))
            .shadow(color: LugmaUI.saffron.opacity(0.45), radius: 8, y: 3)
            .accessibilityHidden(true)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { float = true }
            }
    }
}

/// Section title ("Pinned", "Highlights") with an optional trailing button.
struct LugmaSectionHeader: View {
    let title: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(.title2, design: .rounded, weight: .heavy))
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.system(.body, design: .rounded, weight: .semibold))
                    .foregroundStyle(LugmaUI.amber)
            }
        }
        .padding(.top, 10)
    }
}

/// Friendly empty state with the samoon mark.
struct LugmaEmptyState: View {
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().fill(LugmaUI.saffron.opacity(0.14)).frame(width: 96, height: 96)
                Circle().strokeBorder(LugmaUI.saffron.opacity(0.3), style: StrokeStyle(lineWidth: 1.5, dash: [4, 5]))
                    .frame(width: 118, height: 118)
                LugmaMarkBadge(size: 62)
            }
            Text(title)
                .font(.system(.headline, design: .rounded, weight: .bold))
            Text(message)
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
    }
}

/// Gradient tab-bar icon for the centre Scan tab, drawn once as an original-colour image.
enum LugmaScanTabIcon {
    static let image: UIImage = {
        let size = CGSize(width: 44, height: 30)
        let renderer = UIGraphicsImageRenderer(size: size)
        let drawn = renderer.image { context in
            let rect = CGRect(origin: .zero, size: size)
            let path = UIBezierPath(roundedRect: rect, cornerRadius: 11)
            path.addClip()
            let colors = [UIColor(red: 0.97, green: 0.80, blue: 0.42, alpha: 1).cgColor,
                          UIColor(red: 0.95, green: 0.66, blue: 0.23, alpha: 1).cgColor,
                          UIColor(red: 0.88, green: 0.48, blue: 0.12, alpha: 1).cgColor]
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 0.5, 1]) {
                context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            }
            let config = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
            if let glyph = UIImage(systemName: "camera.viewfinder", withConfiguration: config)?
                .withTintColor(.white, renderingMode: .alwaysOriginal) {
                let origin = CGPoint(x: (size.width - glyph.size.width) / 2, y: (size.height - glyph.size.height) / 2)
                glyph.draw(at: origin)
            }
        }
        return drawn.withRenderingMode(.alwaysOriginal)
    }()
}

// MARK: - Metrics

enum LugmaMetric: String, CaseIterable, Identifiable, Hashable {
    case calories, protein, carbs, fat, water, weight

    var id: String { rawValue }

    var title: String {
        switch self {
        case .calories: String(localized: "Calories")
        case .protein: String(localized: "Protein")
        case .carbs: String(localized: "Carbs")
        case .fat: String(localized: "Fat")
        case .water: String(localized: "Water")
        case .weight: String(localized: "Weight")
        }
    }

    var icon: String {
        switch self {
        case .calories: "flame.fill"
        case .protein: "fish.fill"
        case .carbs: "laurel.leading"
        case .fat: "drop.halffull"
        case .water: "drop.fill"
        case .weight: "scalemass.fill"
        }
    }

    var color: Color {
        switch self {
        case .calories: LugmaUI.saffron
        case .protein: LugmaUI.teal
        case .carbs: LugmaUI.carbs
        case .fat: LugmaUI.fat
        case .water: LugmaUI.coral
        case .weight: LugmaUI.weight
        }
    }

    /// Daily amounts add up (food, water); weight is a reading.
    var isCumulative: Bool { self != .weight }
    var isNutrient: Bool { self == .calories || self == .protein || self == .carbs || self == .fat }
    var usesLineChart: Bool { self == .calories || self == .weight }
}

/// Which metrics are pinned on Summary, in order. Stored as "calories,protein,…".
enum LugmaPinnedMetrics {
    static let storageKey = "lugma.summary.pinned"
    static let defaults: [LugmaMetric] = LugmaMetric.allCases

    static func decode(_ raw: String) -> [LugmaMetric] {
        if raw.isEmpty { return defaults }
        if raw == "none" { return [] }
        var seen = Set<LugmaMetric>()
        return raw.split(separator: ",").compactMap { LugmaMetric(rawValue: String($0)) }.filter { seen.insert($0).inserted }
    }

    static func encode(_ metrics: [LugmaMetric]) -> String {
        metrics.isEmpty ? "none" : metrics.map(\.rawValue).joined(separator: ",")
    }
}

/// Units the user picked in Settings.
struct LugmaUnits {
    var energy: EnergyUnit
    var weightInKg: Bool

    func unit(for metric: LugmaMetric) -> String {
        switch metric {
        case .calories: energy.symbol
        case .protein, .carbs, .fat: String(localized: "g")
        case .water: String(localized: "cups")
        case .weight: weightInKg ? String(localized: "kg") : String(localized: "lbs")
        }
    }

    func display(_ value: Double, for metric: LugmaMetric) -> String {
        switch metric {
        case .weight: LugmaUI.number(value, decimals: 1)
        case .water: LugmaUI.number(value, decimals: value.rounded() == value ? 0 : 1)
        default: LugmaUI.number(value)
        }
    }
}
