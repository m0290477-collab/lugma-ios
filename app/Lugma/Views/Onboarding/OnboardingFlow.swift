import SwiftData
import SwiftUI

/// Short onboarding: language → goal → body → activity → your plan.
struct OnboardingFlow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @State private var step = 0
    @State private var draft = Profile()
    private let steps = 5

    var body: some View {
        ZStack {
            OnboardingBackground()
            VStack(spacing: 0) {
                if step > 0 { topBar }
                stepView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .id(step)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .move(edge: .leading).combined(with: .opacity)))
                bottomButton
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 12)
        }
        .onAppear { draft = model.profile }
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            IconButton(symbol: "chevron.backward") { go(step - 1) }
                .accessibilityIdentifier("onboarding.back")
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.chip)
                    Capsule().fill(Palette.saffronGradient)
                        .frame(width: geo.size.width * Double(step) / Double(steps - 1))
                }
            }
            .frame(height: 8)
        }
        .padding(.top, 8)
        .environment(\.layoutDirection, model.language.layoutDirection)
    }

    @ViewBuilder private var stepView: some View {
        switch step {
        case 0: WelcomeStep()
        case 1: GoalStep(goal: $draft.goal)
        case 2: BodyStep(profile: $draft)
        case 3: ActivityStep(activity: $draft.activity)
        default: PlanStep(profile: draft)
        }
    }

    private var bottomButton: some View {
        Button {
            Haptic.tap()
            if step < steps - 1 { go(step + 1) } else { finish() }
        } label: {
            Text(step == 0 ? tr("Get started") : (step == steps - 1 ? tr("Start with Lugma") : tr("Continue")))
        }
        .buttonStyle(PrimaryButtonStyle())
        .accessibilityIdentifier("onboarding.next")
    }

    private func go(_ next: Int) {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { step = max(0, min(steps - 1, next)) }
    }

    private func finish() {
        Haptic.success()
        model.profile = draft
        context.insert(WeightEntry(kg: draft.weightKg))
        try? context.save()
        withAnimation(.easeInOut(duration: 0.4)) { model.onboarded = true }
    }
}

struct OnboardingBackground: View {
    var body: some View {
        ZStack {
            Palette.canvas
            RadialGradient(colors: [Palette.saffron.opacity(0.35), .clear], center: .topTrailing, startRadius: 10, endRadius: 380)
            RadialGradient(colors: [Palette.saffronDeep.opacity(0.18), .clear], center: .bottomLeading, startRadius: 10, endRadius: 360)
        }
        .ignoresSafeArea()
    }
}

/// Step 0: brand, promise and language.
struct WelcomeStep: View {
    @Environment(AppModel.self) private var model
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            SamoonMark(size: 170)
                .scaleEffect(appeared ? 1 : 0.6)
                .opacity(appeared ? 1 : 0)
            VStack(spacing: 10) {
                Text(tr("Lugma")).font(LFont.display(44)).foregroundStyle(Palette.ink)
                Text(tr("Snap your plate. Know your calories."))
                    .font(LFont.title(22))
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                Text(tr("The calorie tracker that knows dolma, tashreeb and samoon, in real home portions."))
                    .font(LFont.body(16))
                    .foregroundStyle(Palette.inkSoft)
                    .multilineTextAlignment(.center)
            }
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 20)
            Spacer()
            languagePicker
        }
        .padding(.bottom, 16)
        .onAppear {
            withAnimation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.1)) { appeared = true }
        }
    }

    private var languagePicker: some View {
        HStack(spacing: 10) {
            ForEach(AppLanguage.allCases) { lang in
                ChoiceChip(title: lang.nativeName, selected: model.language == lang) {
                    model.language = lang
                }
                .accessibilityIdentifier("lang.\(lang.rawValue)")
            }
        }
    }
}

/// Reusable big choice card.
struct ChoiceCard: View {
    var symbol: String
    var title: String
    var subtitle: String
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button {
            Haptic.select()
            action()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(selected ? Color(hex: 0x2A1704) : Palette.saffron)
                    .frame(width: 50, height: 50)
                    .background(Circle().fill(selected ? AnyShapeStyle(Palette.saffronGradient) : AnyShapeStyle(Palette.chip)))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(LFont.title(18)).foregroundStyle(Palette.ink)
                    Text(subtitle).font(LFont.body(14)).foregroundStyle(Palette.inkSoft)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(selected ? Palette.saffron : Palette.cardStroke)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Palette.card.opacity(0.9))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(selected ? Palette.saffron : Palette.cardStroke, lineWidth: selected ? 2 : 1)
            )
            .shadow(color: selected ? Palette.saffron.opacity(0.25) : .clear, radius: 12, y: 6)
            .scaleEffect(selected ? 1.0 : 0.985)
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.3, dampingFraction: 0.75), value: selected)
    }
}

struct StepTitle: View {
    var title: String
    var subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(LFont.display(30)).foregroundStyle(Palette.ink)
            Text(subtitle).font(LFont.body(16)).foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 26)
        .padding(.bottom, 18)
    }
}

struct GoalStep: View {
    @Binding var goal: Goal

    var body: some View {
        VStack(spacing: 12) {
            StepTitle(title: tr("What's your goal?"), subtitle: tr("Lugma sets your daily calories from it."))
            ForEach(Goal.allCases) { g in
                ChoiceCard(symbol: g.symbol, title: g.title, subtitle: g.subtitle, selected: goal == g) { goal = g }
                    .accessibilityIdentifier("goal.\(g.rawValue)")
            }
            Spacer()
        }
    }
}

struct ActivityStep: View {
    @Binding var activity: Activity

    var body: some View {
        VStack(spacing: 12) {
            StepTitle(title: tr("How active are you?"), subtitle: tr("Be honest, you can change it later."))
            ForEach(Activity.allCases) { a in
                ChoiceCard(symbol: a.symbol, title: a.title, subtitle: a.subtitle, selected: activity == a) { activity = a }
                    .accessibilityIdentifier("activity.\(a.rawValue)")
            }
            Spacer()
        }
    }
}
