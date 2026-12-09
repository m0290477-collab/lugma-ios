import SwiftUI

/// Change goal, body and activity; the calorie target updates live.
struct PlanEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft = Profile()

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    targetBanner
                    section(tr("Goal")) {
                        ForEach(Goal.allCases) { g in
                            ChoiceCard(symbol: g.symbol, title: g.title, subtitle: g.subtitle, selected: draft.goal == g) { draft.goal = g }
                                .accessibilityIdentifier("plan.goal.\(g.rawValue)")
                        }
                    }
                    section(tr("About you")) {
                        HStack(spacing: 10) {
                            ForEach(Sex.allCases) { s in
                                ChoiceChip(title: s.title, selected: draft.sex == s) { draft.sex = s }
                            }
                            Spacer()
                        }
                        NumberField(title: tr("Age"), value: Binding(get: { Double(draft.age) }, set: { draft.age = Int($0) }),
                                    range: 13...90, step: 1, unit: tr("years"), id: "plan.age")
                        NumberField(title: tr("Height"), value: $draft.heightCm, range: 120...220, step: 1, unit: tr("cm"), id: "plan.height")
                        NumberField(title: tr("Weight"), value: $draft.weightKg, range: 35...220, step: 0.5, unit: tr("kg"), id: "plan.weight")
                    }
                    section(tr("Activity")) {
                        ForEach(Activity.allCases) { a in
                            ChoiceCard(symbol: a.symbol, title: a.title, subtitle: a.subtitle, selected: draft.activity == a) { draft.activity = a }
                        }
                    }
                }
                .padding(20)
            }
            .background(Palette.canvas.ignoresSafeArea())
            .navigationTitle(tr("Your plan"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Cancel")) { dismiss() }.accessibilityIdentifier("plan.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Save")) {
                        model.profile = draft
                        Haptic.success()
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .accessibilityIdentifier("plan.save")
                }
            }
        }
        .onAppear { draft = model.profile }
    }

    private var targetBanner: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Daily calories")).font(LFont.caption(13)).foregroundStyle(Palette.inkSoft)
                Text(verbatim: "\(draft.calorieTarget) " + tr("kcal"))
                    .font(LFont.display(30)).foregroundStyle(Palette.ink)
                    .contentTransition(.numericText(value: Double(draft.calorieTarget)))
                    .animation(.snappy, value: draft.calorieTarget)
                    .accessibilityIdentifier("plan.target")
            }
            Spacer()
            SamoonMark(size: 56)
        }
        .glassCard()
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(LFont.title(18)).foregroundStyle(Palette.ink).padding(.top, 8)
            content()
        }
    }
}
