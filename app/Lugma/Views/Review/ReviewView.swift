import SwiftUI

/// Result of a scan: hero, calories, one-tap portion, log.
struct ReviewView: View {
    @Binding var item: FoodItem
    var image: UIImage?
    var onLog: () -> Void
    var onRetake: () -> Void
    @State private var appeared = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Palette.canvas.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    ReviewHero(image: image, emoji: item.emoji)
                    VStack(spacing: 16) {
                        ReviewHeader(item: item)
                        KcalBlock(item: item)
                        PortionPicker(item: $item)
                        MacroPills(nutrients: item.total)
                    }
                    .padding(20)
                    .background(
                        RoundedRectangle(cornerRadius: 32, style: .continuous)
                            .fill(Palette.canvas)
                            .shadow(color: .black.opacity(0.25), radius: 20, y: -6)
                    )
                    .offset(y: appeared ? -36 : 40)
                    .opacity(appeared ? 1 : 0)
                    .padding(.bottom, 120)
                }
            }
            .ignoresSafeArea(edges: .top)
            ReviewActions(item: item, onLog: onLog, onRetake: onRetake)
        }
        .onAppear { withAnimation(.spring(response: 0.6, dampingFraction: 0.82).delay(0.05)) { appeared = true } }
    }
}

struct ReviewHero: View {
    var image: UIImage?
    var emoji: String

    var body: some View {
        // Fixed-size frame first, image as an overlay: a fill image must never widen the layout.
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 330)
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    ZStack {
                        Palette.saffronGradient
                        Text(emoji).font(.system(size: 110)).shadow(color: .black.opacity(0.25), radius: 16, y: 10)
                    }
                }
            }
            .clipped()
        .overlay(LinearGradient(colors: [.black.opacity(0.35), .clear, .clear], startPoint: .top, endPoint: .bottom))
    }
}

struct ReviewHeader: View {
    var item: FoodItem

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text(item.name)
                    .font(LFont.display(26)).foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("review.name")
                Spacer()
                Text(item.emoji).font(.system(size: 34))
            }
            HStack(spacing: 8) {
                SourceTag(source: item.source)
                    .accessibilityIdentifier("review.source")
                if !item.servingDesc.isEmpty {
                    Text(item.servingDesc).font(LFont.caption(12)).foregroundStyle(Palette.inkSoft).lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct KcalBlock: View {
    var item: FoodItem

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(Fmt.int(item.total.kcal))
                .font(LFont.display(58)).foregroundStyle(Palette.ink).monospacedDigit()
                .contentTransition(.numericText(value: item.total.kcal))
                .accessibilityIdentifier("review.kcal")
            Text(tr("kcal")).font(LFont.title(18)).foregroundStyle(Palette.inkSoft)
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(item.portionText).font(LFont.title(16)).foregroundStyle(Palette.saffron)
                    .accessibilityIdentifier("review.portion")
                if item.isLiquid, item.totalMl > 0 {
                    Text(Units.ml(item.totalMl)).font(LFont.caption(12)).foregroundStyle(Palette.inkSoft)
                } else if item.totalGrams > 0 {
                    Text(Fmt.grams(item.totalGrams)).font(LFont.caption(12)).foregroundStyle(Palette.inkSoft)
                }
            }
        }
        .animation(.snappy, value: item.quantity)
    }
}

/// Portion chips (½ plate / plate / 2 plates, loaves, servings, whole container) + fine stepper.
struct PortionPicker: View {
    @Binding var item: FoodItem

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("How much?")).font(LFont.caption(14)).foregroundStyle(Palette.inkSoft)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(item.chips.enumerated()), id: \.offset) { index, chip in
                        ChoiceChip(title: chip.title, selected: abs(item.quantity - chip.quantity) < 0.01) {
                            withAnimation(.snappy) { item.quantity = chip.quantity }
                        }
                        .accessibilityIdentifier("portion.chip.\(index)")
                    }
                }
                .padding(.vertical, 2)
            }
            HStack(spacing: 14) {
                IconButton(symbol: "minus", size: 42) { change(-item.step) }
                    .accessibilityIdentifier("portion.minus")
                    .accessibilityLabel(tr("Less"))
                Text(item.portionText)
                    .font(LFont.title(18)).foregroundStyle(Palette.ink)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("portion.value")
                IconButton(symbol: "plus", size: 42, tint: Palette.saffron) { change(item.step) }
                    .accessibilityIdentifier("portion.plus")
                    .accessibilityLabel(tr("More"))
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Palette.chip.opacity(0.6)))
        }
    }

    private func change(_ delta: Double) {
        let minimum = item.step >= 1 ? 1.0 : 0.5
        withAnimation(.snappy) { item.quantity = max(minimum, min(50, item.quantity + delta)) }
    }
}

struct MacroPills: View {
    var nutrients: Nutrients

    var body: some View {
        HStack(spacing: 10) {
            pill(tr("Protein"), nutrients.protein, Palette.protein)
            pill(tr("Carbs"), nutrients.carbs, Palette.carbs)
            pill(tr("Fat"), nutrients.fat, Palette.fat)
        }
    }

    private func pill(_ title: String, _ grams: Double, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(Fmt.grams(grams))
                .font(LFont.title(19)).foregroundStyle(Palette.ink).monospacedDigit()
                .contentTransition(.numericText(value: grams))
            HStack(spacing: 4) {
                Circle().fill(color).frame(width: 7, height: 7)
                Text(title).font(LFont.caption(12)).foregroundStyle(Palette.inkSoft)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(color.opacity(0.12)))
    }
}

struct ReviewActions: View {
    var item: FoodItem
    var onLog: () -> Void
    var onRetake: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onRetake) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Palette.chip))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("review.retake")
            .accessibilityLabel(tr("Retake"))
            Button(action: onLog) {
                Label(tr("Log · %@ kcal", Fmt.int(item.total.kcal)), systemImage: "checkmark")
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("review.log")
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .background(
            LinearGradient(colors: [Palette.canvas.opacity(0), Palette.canvas, Palette.canvas], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
    }
}
