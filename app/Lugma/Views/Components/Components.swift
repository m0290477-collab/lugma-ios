import SwiftUI

/// Animated progress ring with a soft glow.
struct RingView: View {
    var progress: Double
    var lineWidth: CGFloat = 18
    var colors: [Color] = [Palette.saffronLight, Palette.saffron, Palette.saffronDeep, Palette.saffronLight]
    @State private var shown: Double = 0

    var body: some View {
        ZStack {
            Circle().stroke(Palette.chip, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(shown, 1)))
                .stroke(AngularGradient(colors: colors, center: .center),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: (colors.dropFirst().first ?? Palette.saffron).opacity(0.45), radius: 8)
            if progress > 1 {
                Circle()
                    .trim(from: 0, to: min(progress - 1, 1))
                    .stroke(Palette.fat.opacity(0.9), style: StrokeStyle(lineWidth: lineWidth * 0.45, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .onAppear { withAnimation(.spring(response: 1.1, dampingFraction: 0.82).delay(0.1)) { shown = progress } }
        .onChange(of: progress) { _, value in
            withAnimation(.spring(response: 0.7, dampingFraction: 0.8)) { shown = value }
        }
    }
}

/// The 3D samoon brand mark, gently floating.
struct SamoonMark: View {
    var size: CGFloat = 120
    var floating = true
    @State private var up = false

    var body: some View {
        Image("LugmaMark")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .shadow(color: Palette.saffronDeep.opacity(0.45), radius: size * 0.12, x: 0, y: size * 0.1)
            .offset(y: floating && up ? -size * 0.05 : 0)
            .rotationEffect(.degrees(floating && up ? -3 : 2))
            .onAppear {
                guard floating, Motion.loops else { return }
                withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { up = true }
            }
            .accessibilityHidden(true)
    }
}

/// Selectable capsule chip.
struct ChoiceChip: View {
    var title: String
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button {
            Haptic.select()
            action()
        } label: {
            Text(title)
                .font(LFont.body(15))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 16)
                .frame(minHeight: 42)
                .foregroundStyle(selected ? Color(hex: 0x2A1704) : Palette.ink)
                .background(
                    Capsule().fill(selected ? AnyShapeStyle(Palette.saffronGradient) : AnyShapeStyle(Palette.chip))
                )
                .overlay(Capsule().strokeBorder(selected ? Color.white.opacity(0.3) : Palette.cardStroke, lineWidth: 1))
                .shadow(color: selected ? Palette.saffron.opacity(0.3) : .clear, radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.3, dampingFraction: 0.75), value: selected)
    }
}

/// One macro: label, grams and a small bar.
struct MacroBar: View {
    var title: String
    var value: Double
    var target: Double
    var color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Circle().fill(color).frame(width: 7, height: 7)
                Text(title).font(LFont.caption(12)).foregroundStyle(Palette.inkSoft)
            }
            Text(verbatim: Fmt.ltr("\(Fmt.int(value))/\(Fmt.int(target))") + " " + tr("g"))
                .font(LFont.body(14))
                .foregroundStyle(Palette.ink)
                .monospacedDigit()
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.chip)
                    Capsule().fill(color)
                        .frame(width: geo.size.width * min(1, target > 0 ? value / target : 0))
                }
            }
            .frame(height: 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Section title row.
struct SectionHeader: View {
    var title: String
    var trailing: String? = nil

    var body: some View {
        HStack {
            Text(title).font(LFont.title(20)).foregroundStyle(Palette.ink)
            Spacer()
            if let trailing {
                Text(trailing).font(LFont.caption()).foregroundStyle(Palette.inkSoft)
            }
        }
        .padding(.horizontal, 4)
    }
}

/// Round icon button.
struct IconButton: View {
    var symbol: String
    var size: CGFloat = 40
    var tint: Color = Palette.ink
    var action: () -> Void

    var body: some View {
        Button {
            Haptic.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: size * 0.4, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: size, height: size)
                .background(Circle().fill(Palette.chip))
        }
        .buttonStyle(.plain)
    }
}

/// Small source tag (From label / Estimated).
struct SourceTag: View {
    var source: FoodSource

    var body: some View {
        Label(source.title, systemImage: source.symbol)
            .font(LFont.caption(12))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(source == .estimated ? Palette.inkSoft : Palette.protein)
            .background(Capsule().fill(Palette.chip))
    }
}

/// Meal thumbnail or emoji tile.
struct FoodThumb: View {
    var photo: Data?
    var emoji: String
    var size: CGFloat = 52

    var body: some View {
        Group {
            if let photo, let image = UIImage(data: photo) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Text(emoji).font(.system(size: size * 0.5))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Palette.chip)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
    }
}

/// A photo that fills the space it is given without ever widening the layout
/// (a bare scaledToFill image reports its own size and pushes siblings off-screen).
struct FillImage: View {
    var image: UIImage

    var body: some View {
        Color.clear
            .overlay {
                Image(uiImage: image).resizable().scaledToFill()
            }
            .clipped()
    }
}
