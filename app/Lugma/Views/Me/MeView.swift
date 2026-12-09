import SwiftData
import SwiftUI

/// Everything about you and the app on one page.
struct MeView: View {
    var openPaywall: () -> Void
    @Environment(AppModel.self) private var model
    @State private var editPlan = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                HStack {
                    Text(tr("Me")).font(LFont.display(32)).foregroundStyle(Palette.ink)
                        .accessibilityIdentifier("me.title")
                    Spacer()
                }
                .padding(.top, 8)
                PlanCard(profile: model.profile, edit: { editPlan = true })
                if Features.paywall {
                    ProRow(open: openPaywall)
                }
                PreferencesCard()
                AboutCard()
                DangerCard()
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 24)
        }
        .sheet(isPresented: $editPlan) { PlanEditor() }
    }
}

struct PlanCard: View {
    var profile: Profile
    var edit: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                SamoonMark(size: 62, floating: false)
                VStack(alignment: .leading, spacing: 3) {
                    Text(profile.goal.title).font(LFont.title(20)).foregroundStyle(Palette.ink)
                    Text(tr("%@ kcal a day", String(profile.calorieTarget)))
                        .font(LFont.body(15)).foregroundStyle(Palette.saffron)
                        .accessibilityIdentifier("me.target")
                }
                Spacer()
                Button(tr("Edit"), action: { Haptic.tap(); edit() })
                    .buttonStyle(SoftButtonStyle())
                    .accessibilityIdentifier("me.editPlan")
            }
            HStack(spacing: 8) {
                fact(String(format: "%.1f", profile.weightKg), tr("kg"))
                fact(Fmt.int(profile.heightCm), tr("cm"))
                fact(String(profile.age), tr("years"))
                fact(String(format: "%.1f", profile.bmi), tr("BMI"))
            }
        }
        .glassCard()
    }

    private func fact(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(LFont.title(17)).foregroundStyle(Palette.ink).monospacedDigit()
            Text(label).font(LFont.caption(11)).foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14).fill(Palette.chip))
    }
}

struct ProRow: View {
    var open: () -> Void

    var body: some View {
        Button(action: { Haptic.tap(); open() }) {
            HStack(spacing: 14) {
                Image(systemName: "crown.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color(hex: 0x2A1704))
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(Palette.saffronGradient))
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Lugma Pro")).font(LFont.title(18)).foregroundStyle(Palette.ink)
                    Text(tr("Unlimited scans and smarter insights")).font(LFont.body(13)).foregroundStyle(Palette.inkSoft)
                }
                Spacer()
                Image(systemName: "chevron.forward").foregroundStyle(Palette.inkSoft).flipsForRightToLeftLayoutDirection(true)
            }
            .glassCard(padding: 14)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("me.pro")
    }
}

struct PreferencesCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(tr("Preferences")).font(LFont.title(19)).foregroundStyle(Palette.ink)
            row(tr("Language"), "globe") {
                HStack(spacing: 8) {
                    ForEach(AppLanguage.allCases) { lang in
                        ChoiceChip(title: lang.nativeName, selected: model.language == lang) { model.language = lang }
                            .accessibilityIdentifier("me.lang.\(lang.rawValue)")
                    }
                }
            }
            row(tr("Appearance"), "circle.lefthalf.filled") {
                HStack(spacing: 8) {
                    ForEach(Appearance.allCases) { a in
                        ChoiceChip(title: a.title, selected: model.appearance == a) { model.appearance = a }
                            .accessibilityIdentifier("me.appearance.\(a.rawValue)")
                    }
                }
            }
            row(tr("Daily water"), "drop.fill") {
                HStack(spacing: 12) {
                    IconButton(symbol: "minus", size: 36) { model.profile.waterGoalCups = max(4, model.profile.waterGoalCups - 1) }
                        .accessibilityIdentifier("me.water.minus")
                    Text(tr("%@ cups", String(model.profile.waterGoalCups)))
                        .font(LFont.title(17)).foregroundStyle(Palette.ink)
                        .accessibilityIdentifier("me.water.value")
                    IconButton(symbol: "plus", size: 36, tint: Palette.water) { model.profile.waterGoalCups = min(16, model.profile.waterGoalCups + 1) }
                        .accessibilityIdentifier("me.water.plus")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func row<Content: View>(_ title: String, _ symbol: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol).font(LFont.caption(14)).foregroundStyle(Palette.inkSoft)
            content()
        }
    }
}

struct AboutCard: View {
    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        VStack(spacing: 0) {
            link(tr("Help & support"), "questionmark.circle", "https://irqus.com/lugma/support", id: "me.support")
            Divider()
            link(tr("Privacy"), "hand.raised", "https://irqus.com/lugma/privacy", id: "me.privacy")
            Divider()
            link(tr("Terms"), "doc.text", "https://irqus.com/lugma/terms", id: "me.terms")
            Divider()
            HStack {
                Label(tr("Version"), systemImage: "info.circle").font(LFont.body(16)).foregroundStyle(Palette.ink)
                Spacer()
                Text(version).font(LFont.caption()).foregroundStyle(Palette.inkSoft)
            }
            .padding(.vertical, 12)
            Text(tr("Calorie values are AI estimates. Check labels when it matters."))
                .font(LFont.caption(12)).foregroundStyle(Palette.inkSoft)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
        }
        .glassCard(padding: 16)
    }

    private func link(_ title: String, _ symbol: String, _ url: String, id: String) -> some View {
        Link(destination: URL(string: url)!) {
            HStack {
                Label(title, systemImage: symbol).font(LFont.body(16)).foregroundStyle(Palette.ink)
                Spacer()
                Image(systemName: "arrow.up.forward").font(.system(size: 13, weight: .bold)).foregroundStyle(Palette.inkSoft)
            }
            .padding(.vertical, 12)
        }
        .accessibilityIdentifier(id)
    }
}

struct DangerCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @State private var confirm = false

    var body: some View {
        Button(role: .destructive) {
            Haptic.warning()
            confirm = true
        } label: {
            Label(tr("Delete all my data"), systemImage: "trash")
                .font(LFont.body(16))
                .foregroundStyle(Palette.danger)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(RoundedRectangle(cornerRadius: 18).fill(Palette.danger.opacity(0.1)))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("me.deleteAll")
        .confirmationDialog(tr("Delete all meals, weights and settings?"), isPresented: $confirm, titleVisibility: .visible) {
            Button(tr("Delete everything"), role: .destructive, action: wipe)
            Button(tr("Cancel"), role: .cancel) {}
        }
    }

    private func wipe() {
        try? context.delete(model: Meal.self)
        try? context.delete(model: WeightEntry.self)
        try? context.delete(model: WaterDay.self)
        try? context.save()
        model.resetAll()
    }
}
