import Charts
import SwiftUI

/// Where Summary's shortcut cards lead.
enum LugmaHub: String, Identifiable {
    case coach, workouts
    var id: String { rawValue }
}

/// Summary tab: hero rings, week chart, pinned metric cards, highlights, Coach/Workouts.
struct SummaryView: View {
    let onOpenProfile: () -> Void
    let onScan: () -> Void
    let onOpenHub: (LugmaHub) -> Void
    let showsCoach: Bool
    let showsWorkouts: Bool

    @Environment(FoodStore.self) private var foodStore
    @Environment(WaterStore.self) private var waterStore
    @Environment(WeightStore.self) private var weightStore
    @Environment(ProfileStore.self) private var profileStore
    @AppStorage(EnergyUnit.storageKey) private var energyUnit = EnergyUnit.defaultUnit
    @AppStorage("weightUnit") private var weightUnitRaw = "lbs"
    @AppStorage(WaterSettings.dailyGoalKey) private var waterGoalMl = WaterSettings.defaultDailyGoalMl
    @AppStorage(LugmaPinnedMetrics.storageKey) private var pinnedRaw = ""
    @State private var path: [LugmaMetric] = []
    @State private var showEditPinned = false
    @Namespace private var zoom

    private var source: LugmaDataSource {
        LugmaDataSource(
            food: foodStore.entries, water: waterStore.entries, weights: weightStore.entries,
            profile: profileStore.profile,
            units: LugmaUnits(energy: energyUnit, weightInKg: weightUnitRaw == "kg"),
            waterGoalMl: waterGoalMl
        )
    }

    var body: some View {
        NavigationStack(path: $path) {
            SummaryContent(source: source, pinned: LugmaPinnedMetrics.decode(pinnedRaw), zoom: zoom,
                           showsCoach: showsCoach, showsWorkouts: showsWorkouts,
                           onOpenProfile: onOpenProfile, onScan: onScan, onOpenHub: onOpenHub,
                           onEditPinned: { showEditPinned = true })
                .navigationDestination(for: LugmaMetric.self) { metric in
                    MetricDetailView(metric: metric, onScan: onScan)
                        .modifier(LugmaZoomDestination(id: metric.rawValue, namespace: zoom))
                }
        }
        .tint(LugmaUI.saffron)
        .task {
            #if DEBUG && targetEnvironment(simulator)
            if ScreenshotMode.scene == .detail {
                try? await Task.sleep(for: .milliseconds(1200))
                path = [.calories]
            }
            #endif
        }
        .sheet(isPresented: $showEditPinned) {
            PinnedEditorSheet(pinnedRaw: $pinnedRaw)
        }
    }
}

private struct SummaryContent: View {
    let source: LugmaDataSource
    let pinned: [LugmaMetric]
    let zoom: Namespace.ID
    let showsCoach: Bool
    let showsWorkouts: Bool
    let onOpenProfile: () -> Void
    let onScan: () -> Void
    let onOpenHub: (LugmaHub) -> Void
    let onEditPinned: () -> Void

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                SummaryHeader(name: source.profile.name, onOpenProfile: onOpenProfile)
                SummaryRingsCard(source: source)
                if source.food.isEmpty {
                    SummaryFirstMealCard(onScan: onScan)
                }
                SummaryWeekCard(source: source)
                LugmaSectionHeader(title: String(localized: "Pinned"), actionTitle: String(localized: "Edit"), action: onEditPinned)
                ForEach(pinned) { metric in
                    NavigationLink(value: metric) {
                        PinnedMetricCard(metric: metric, source: source)
                    }
                    .buttonStyle(LugmaPressStyle())
                    .modifier(LugmaZoomSource(id: metric.rawValue, namespace: zoom))
                }
                SummaryHighlightsSection(highlights: source.highlights())
                if showsCoach || showsWorkouts {
                    LugmaSectionHeader(title: String(localized: "Coach & Workouts"))
                    SummaryHubRow(showsCoach: showsCoach, showsWorkouts: showsWorkouts, onOpenHub: onOpenHub)
                }
                Color.clear.frame(height: 24)
            }
            .padding(.horizontal, 16)
            .readableWidth()
        }
        .lugmaCanvas()
        .toolbar(.hidden, for: .navigationBar)
    }
}

// MARK: - Header

private struct SummaryHeader: View {
    let name: String?
    let onOpenProfile: () -> Void

    private var initial: String {
        guard let first = name?.trimmingCharacters(in: .whitespaces).first else { return "" }
        return String(first).uppercased()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            LugmaMarkBadge(size: 46)
            VStack(alignment: .leading, spacing: 0) {
                Text(Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day()).uppercased())
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .foregroundStyle(LugmaUI.amber)
                Text("Summary")
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
            }
            Spacer()
            Button(action: onOpenProfile) {
                ZStack {
                    Circle().fill(LugmaUI.accentGradient)
                    if initial.isEmpty {
                        Image(systemName: "person.fill").foregroundStyle(.white)
                    } else {
                        Text(initial).font(.system(.title3, design: .rounded, weight: .bold)).foregroundStyle(.white)
                    }
                }
                .frame(width: 40, height: 40)
                .shadow(color: LugmaUI.saffron.opacity(0.4), radius: 6, y: 2)
            }
            .accessibilityLabel(Text("Profile"))
        }
        .padding(.top, 8)
    }
}

// MARK: - Rings hero card

private struct SummaryRingsCard: View {
    let source: LugmaDataSource
    @State private var tilt = LugmaTilt()

    private func progress(_ metric: LugmaMetric) -> Double {
        guard let goal = source.goal(for: metric), goal > 0 else { return 0 }
        return (source.today(metric) ?? 0) / goal
    }

    var body: some View {
        HStack(spacing: 18) {
            LugmaRings(rings: [
                LugmaRingSpec(id: "calories", progress: progress(.calories), color: LugmaUI.saffron),
                LugmaRingSpec(id: "protein", progress: progress(.protein), color: LugmaUI.teal),
                LugmaRingSpec(id: "water", progress: progress(.water), color: LugmaUI.coral)
            ], lineWidth: 15, gap: 3)
            .frame(width: 132, height: 132)
            VStack(alignment: .leading, spacing: 10) {
                RingValueRow(metric: .calories, source: source)
                RingValueRow(metric: .protein, source: source)
                WaterCupsRow(source: source)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SummaryHeroBackground())
        .lugmaTilt(tilt)
    }
}

private struct SummaryHeroBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        shape.fill(.ultraThinMaterial)
            .overlay(shape.fill(LugmaUI.cardFill))
            .overlay(shape.fill(LinearGradient(colors: [LugmaUI.saffron.opacity(scheme == .dark ? 0.22 : 0.16), .clear, LugmaUI.amber.opacity(0.08)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [LugmaUI.honey.opacity(0.9), LugmaUI.amber.opacity(0.4)],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.2))
            .shadow(color: LugmaUI.saffron.opacity(scheme == .dark ? 0.35 : 0.25), radius: 18, y: 8)
    }
}

private struct RingValueRow: View {
    let metric: LugmaMetric
    let source: LugmaDataSource

    var body: some View {
        let value = source.today(metric) ?? 0
        let goal = source.goal(for: metric) ?? 0
        VStack(alignment: .leading, spacing: 0) {
            Text(metric.title)
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                LugmaCountUpText(value: value, font: .system(size: 24, weight: .heavy, design: .rounded), color: metric.color)
                Text("/\(LugmaUI.number(goal)) \(source.units.unit(for: metric))")
                    .font(.system(.caption, design: .rounded, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }
}

/// Water in cups with − / + (one cup = 250 ml), stored in the local water log.
private struct WaterCupsRow: View {
    let source: LugmaDataSource
    @Environment(WaterStore.self) private var waterStore

    var body: some View {
        let cups = source.today(.water) ?? 0
        let goal = source.goal(for: .water) ?? 8
        VStack(alignment: .leading, spacing: 2) {
            Text("Water")
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
            HStack(spacing: 8) {
                CupButton(systemName: "minus", label: String(localized: "Remove a cup")) { removeCup() }
                    .disabled(cups <= 0)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    LugmaCountUpText(value: cups, decimals: cups.rounded() == cups ? 0 : 1,
                                     font: .system(size: 22, weight: .heavy, design: .rounded), color: LugmaUI.coral)
                    Text("/\(LugmaUI.number(goal))")
                        .font(.system(.caption, design: .rounded, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                CupButton(systemName: "plus", label: String(localized: "Add a cup")) { addCup() }
            }
        }
    }

    private func addCup() {
        waterStore.add(milliliters: LugmaUI.cupMilliliters, on: .now)
        LugmaUI.haptic()
    }

    private func removeCup() {
        guard let latest = waterStore.entries(on: .now).first else { return }
        waterStore.delete(id: latest.id)
        AppHaptics.impact(.light)
    }
}

private struct CupButton: View {
    let systemName: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(LugmaUI.coral.gradient, in: Circle())
                .shadow(color: LugmaUI.coral.opacity(0.4), radius: 4, y: 2)
        }
        .buttonStyle(LugmaPressStyle())
        .accessibilityLabel(label)
    }
}

// MARK: - First meal + week chart

private struct SummaryFirstMealCard: View {
    let onScan: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            LugmaEmptyState(title: String(localized: "Your day starts with one bite"),
                            message: String(localized: "Scan your first meal and Lugma fills in calories and macros for you."))
            Button(action: onScan) {
                Label("Scan a meal", systemImage: "camera.viewfinder")
                    .font(.system(.body, design: .rounded, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .foregroundStyle(.white)
                    .background(LugmaUI.accentGradient, in: Capsule())
            }
            .buttonStyle(LugmaPressStyle())
        }
        .lugmaCard()
    }
}

private struct SummaryWeekCard: View {
    let source: LugmaDataSource

    var body: some View {
        let points = source.lastDays(.calories, count: 7)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                LugmaIconTile(systemName: "chart.bar.fill", color: LugmaUI.saffron, size: 26)
                Text("Calories this week")
                    .font(.system(.headline, design: .rounded, weight: .bold))
                Spacer()
                if let avg = source.averageOfLogged(points) {
                    Text("Avg \(LugmaUI.number(avg))")
                        .font(.system(.caption, design: .rounded, weight: .bold))
                        .foregroundStyle(LugmaUI.amber)
                }
            }
            LugmaBarChart(points: points, bucket: .day, color: LugmaUI.saffron,
                          goal: source.goal(for: .calories), height: 150)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.weekday(.abbreviated))
                    }
                }
        }
        .lugmaCard()
    }
}

// MARK: - Pinned card

private struct PinnedMetricCard: View {
    let metric: LugmaMetric
    let source: LugmaDataSource

    private var stamp: String {
        guard let date = source.lastLogged(metric) else { return String(localized: "No data") }
        if Calendar.current.isDateInToday(date) { return date.formatted(date: .omitted, time: .shortened) }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                LugmaIconTile(systemName: metric.icon, color: metric.color, size: 26)
                Text(metric.title)
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(metric.color)
                Spacer()
                Text(stamp)
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.forward")
                    .font(.system(.caption, weight: .bold))
                    .foregroundStyle(.tertiary)
            }
            HStack(alignment: .bottom) {
                PinnedValue(metric: metric, source: source)
                Spacer(minLength: 12)
                LugmaMiniChart(values: source.lastDays(metric, count: 7).map(\.value), color: metric.color, line: metric.usesLineChart)
                    .frame(width: 118, height: 46)
            }
        }
        .foregroundStyle(.primary)
        .lugmaCard(glow: metric.color)
    }
}

private struct PinnedValue: View {
    let metric: LugmaMetric
    let source: LugmaDataSource

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            if let value = source.today(metric) {
                LugmaCountUpText(value: value, decimals: metric == .weight ? 1 : 0,
                                 font: .system(size: 32, weight: .heavy, design: .rounded))
                Text(source.units.unit(for: metric))
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)
            } else {
                Text("—")
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Highlights

struct SummaryHighlightsSection: View {
    let highlights: [LugmaHighlight]

    var body: some View {
        LugmaSectionHeader(title: String(localized: "Highlights"))
        if highlights.isEmpty {
            LugmaEmptyState(title: String(localized: "Highlights are on the way"),
                            message: String(localized: "Log meals for a few days and Lugma will spot your trends here."))
                .lugmaCard()
        } else {
            ForEach(highlights) { highlight in
                LugmaHighlightCard(highlight: highlight)
            }
        }
    }
}

struct LugmaHighlightCard: View {
    let highlight: LugmaHighlight

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    LugmaIconTile(systemName: highlight.metric.icon, color: highlight.metric.color, size: 22)
                    Text(highlight.metric.title)
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(highlight.metric.color)
                }
                Text(highlight.text)
                    .font(.system(.body, design: .rounded, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            LugmaMiniChart(values: highlight.bars, color: highlight.metric.color, line: false)
                .frame(width: 70, height: 44)
        }
        .lugmaCard(glow: highlight.metric.color)
    }
}

// MARK: - Coach & Workouts

private struct SummaryHubRow: View {
    let showsCoach: Bool
    let showsWorkouts: Bool
    let onOpenHub: (LugmaHub) -> Void

    var body: some View {
        HStack(spacing: 12) {
            if showsCoach {
                HubCard(title: String(localized: "Coach"), subtitle: String(localized: "Ask Lugma anything"),
                        systemName: "sparkles", color: LugmaUI.teal) { onOpenHub(.coach) }
            }
            if showsWorkouts {
                HubCard(title: String(localized: "Workouts"), subtitle: String(localized: "Log training"),
                        systemName: "dumbbell.fill", color: LugmaUI.weight) { onOpenHub(.workouts) }
            }
        }
    }
}

private struct HubCard: View {
    let title: String
    let subtitle: String
    let systemName: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                LugmaIconTile(systemName: systemName, color: color, size: 34)
                Text(title)
                    .font(.system(.headline, design: .rounded, weight: .bold))
                Text(subtitle)
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(.primary)
            .lugmaCard(glow: color)
        }
        .buttonStyle(LugmaPressStyle())
    }
}

// MARK: - Edit pinned

struct PinnedEditorSheet: View {
    @Binding var pinnedRaw: String
    @Environment(\.dismiss) private var dismiss
    @State private var pinned: [LugmaMetric] = []

    private var unpinned: [LugmaMetric] { LugmaMetric.allCases.filter { !pinned.contains($0) } }

    var body: some View {
        NavigationStack {
            List {
                Section(String(localized: "Pinned")) {
                    ForEach(pinned) { metric in
                        PinnedEditorRow(metric: metric, pinned: true) { pinned.removeAll { $0 == metric } }
                    }
                    .onMove { pinned.move(fromOffsets: $0, toOffset: $1) }
                }
                Section(String(localized: "More metrics")) {
                    ForEach(unpinned) { metric in
                        PinnedEditorRow(metric: metric, pinned: false) { pinned.append(metric) }
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .scrollContentBackground(.hidden)
            .lugmaCanvas()
            .navigationTitle(Text("Edit Pinned"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        pinnedRaw = LugmaPinnedMetrics.encode(pinned)
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .tint(LugmaUI.saffron)
        .onAppear { pinned = LugmaPinnedMetrics.decode(pinnedRaw) }
    }
}

private struct PinnedEditorRow: View {
    let metric: LugmaMetric
    let pinned: Bool
    let toggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: toggle) {
                Image(systemName: pinned ? "minus.circle.fill" : "plus.circle.fill")
                    .foregroundStyle(pinned ? Color.red : LugmaUI.teal)
                    .font(.title3)
            }
            .buttonStyle(.plain)
            LugmaIconTile(systemName: metric.icon, color: metric.color, size: 28)
            Text(metric.title)
                .font(.system(.body, design: .rounded, weight: .semibold))
        }
        .listRowBackground(LugmaUI.cardFill)
    }
}
