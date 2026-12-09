import SwiftUI

struct BodyStep: View {
    @Binding var profile: Profile

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                StepTitle(title: tr("About you"), subtitle: tr("Used only to work out your calories."))
                HStack(spacing: 10) {
                    ForEach(Sex.allCases) { s in
                        ChoiceChip(title: s.title, selected: profile.sex == s) { profile.sex = s }
                            .accessibilityIdentifier("sex.\(s.rawValue)")
                    }
                    Spacer()
                }
                NumberField(title: tr("Age"), value: Binding(get: { Double(profile.age) }, set: { profile.age = Int($0) }),
                            range: 13...90, step: 1, unit: tr("years"), id: "age")
                NumberField(title: tr("Height"), value: $profile.heightCm, range: 120...220, step: 1, unit: tr("cm"), id: "height")
                NumberField(title: tr("Weight"), value: $profile.weightKg, range: 35...220, step: 0.5, unit: tr("kg"), id: "weight")
            }
            .padding(.bottom, 20)
        }
    }
}

/// Big value with − / + buttons and a slider.
struct NumberField: View {
    var title: String
    @Binding var value: Double
    var range: ClosedRange<Double>
    var step: Double
    var unit: String
    var id: String

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(title).font(LFont.title(17)).foregroundStyle(Palette.ink)
                Spacer()
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(display).font(LFont.display(28)).foregroundStyle(Palette.ink).monospacedDigit()
                        .contentTransition(.numericText(value: value))
                        .accessibilityIdentifier("\(id).value")
                    Text(unit).font(LFont.caption()).foregroundStyle(Palette.inkSoft)
                }
            }
            HStack(spacing: 12) {
                IconButton(symbol: "minus", size: 38) { change(-step) }
                    .accessibilityIdentifier("\(id).minus")
                Slider(value: $value, in: range, step: step)
                    .tint(Palette.saffron)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier("\(id).slider")
                IconButton(symbol: "plus", size: 38) { change(step) }
                    .accessibilityIdentifier("\(id).plus")
            }
        }
        .glassCard(padding: 16)
    }

    private var display: String {
        step < 1 ? String(format: "%.1f", value) : Fmt.int(value)
    }

    private func change(_ delta: Double) {
        withAnimation(.snappy) { value = min(range.upperBound, max(range.lowerBound, value + delta)) }
    }
}

/// Final step: the calculated plan.
struct PlanStep: View {
    var profile: Profile
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 18) {
            StepTitle(title: tr("Your daily plan"), subtitle: tr("Built from your goal, body and activity."))
            ZStack {
                RingView(progress: appeared ? 0.78 : 0, lineWidth: 20)
                    .frame(width: 210, height: 210)
                VStack(spacing: 2) {
                    Text(verbatim: "\(profile.calorieTarget)")
                        .font(LFont.display(46)).foregroundStyle(Palette.ink)
                        .accessibilityIdentifier("plan.kcal")
                    Text(tr("kcal a day")).font(LFont.caption()).foregroundStyle(Palette.inkSoft)
                }
            }
            HStack(spacing: 10) {
                planPill(tr("Protein"), profile.proteinTarget, Palette.protein)
                planPill(tr("Carbs"), profile.carbsTarget, Palette.carbs)
                planPill(tr("Fat"), profile.fatTarget, Palette.fat)
            }
            Text(tr("Snap every meal. Lugma does the counting."))
                .font(LFont.body(15)).foregroundStyle(Palette.inkSoft)
            Spacer()
        }
        .onAppear { withAnimation(.spring(response: 1, dampingFraction: 0.8).delay(0.15)) { appeared = true } }
    }

    private func planPill(_ title: String, _ grams: Int, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(verbatim: "\(grams)" + tr("g")).font(LFont.title(20)).foregroundStyle(Palette.ink)
            Text(title).font(LFont.caption(12)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
        .glassCard(padding: 12, glow: color)
    }
}
