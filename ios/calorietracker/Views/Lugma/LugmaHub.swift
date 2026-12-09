import SwiftUI

/// Coach and Workouts open as large sheets from Summary (the tab bar is Summary, Meals,
/// Scan, Trends, Profile).
struct LugmaHubPresenter: ViewModifier {
    @Binding var presentedHub: LugmaHub?

    func body(content: Content) -> some View {
        content.sheet(item: $presentedHub) { hub in
            LugmaHubSheet(hub: hub) { presentedHub = nil }
        }
    }
}

private struct LugmaHubSheet: View {
    let hub: LugmaHub
    let onClose: () -> Void

    var body: some View {
        Group {
            switch hub {
            case .coach: ChatView(onClose: onClose)
            case .workouts: WorkoutsView(onClose: onClose)
            }
        }
        .presentationDragIndicator(.visible)
        .tint(LugmaUI.saffron)
    }
}

/// Branded navigation title for Coach and Workouts.
struct LugmaHubTitle: View {
    let title: String
    let systemName: String
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            LugmaIconTile(systemName: systemName, color: color, size: 24)
            Text(title)
                .font(.system(.headline, design: .rounded, weight: .heavy))
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Profile header: avatar, name and today's goals, above the Settings categories.
struct LugmaProfileHeader: View {
    @Environment(ProfileStore.self) private var profileStore
    @AppStorage(EnergyUnit.storageKey) private var energyUnit = EnergyUnit.defaultUnit

    private var name: String {
        let trimmed = profileStore.profile.name?.trimmingCharacters(in: .whitespaces) ?? ""
        return trimmed.isEmpty ? String(localized: "Your Profile") : trimmed
    }

    var body: some View {
        let profile = profileStore.profile
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(LugmaUI.accentGradient)
                LugmaMarkBadge(size: 50)
            }
            .frame(width: 64, height: 64)
            VStack(alignment: .leading, spacing: 4) {
                Text(name)
                    .font(.system(.title2, design: .rounded, weight: .heavy))
                Text("\(energyUnit.format(kcal: profile.effectiveCalories)) · \(profile.effectiveProtein) g \(String(localized: "Protein"))")
                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
    }
}
