import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        content
            .environment(\.locale, model.language.locale)
            .environment(\.layoutDirection, model.language.layoutDirection)
            .preferredColorScheme(model.appearance.scheme)
            .tint(Palette.saffron)
            .id(model.language)
    }

    @ViewBuilder private var content: some View {
        if model.onboarded {
            MainTabView()
                .transition(.opacity)
        } else {
            OnboardingFlow()
                .transition(.opacity)
        }
    }
}

enum AppTab: Hashable {
    case today, progress, me
}

struct MainTabView: View {
    @Environment(AppModel.self) private var model
    @State private var scanOpen = false
    @State private var paywallOpen = false
    @State private var lastLogged: UUID?

    var body: some View {
        ZStack(alignment: .bottom) {
            CanvasBackground()
            tabContent
                .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 78) }
            LugmaTabBar(tab: Binding(get: { model.tab }, set: { model.tab = $0 })) { scanOpen = true }
        }
        .ignoresSafeArea(.keyboard)
        .fullScreenCover(isPresented: $scanOpen) {
            ScanScreen { id in
                lastLogged = id
                model.tab = .today
            }
        }
        .sheet(isPresented: $paywallOpen) { PaywallView() }
        .onAppear(perform: applyLaunchScene)
    }

    @ViewBuilder private var tabContent: some View {
        switch model.tab {
        case .today: TodayView(highlight: lastLogged, openScan: { scanOpen = true })
        case .progress: ProgressTab()
        case .me: MeView(openPaywall: { paywallOpen = true })
        }
    }

    private func applyLaunchScene() {
        switch Launch.scene {
        case "progress": model.tab = .progress
        case "me": model.tab = .me
        case "scan", "review": scanOpen = true
        case "paywall": if Features.paywall { paywallOpen = true }
        default: break
        }
    }
}

/// Four tabs: Today · Scan (raised) · Progress · Me.
struct LugmaTabBar: View {
    @Binding var tab: AppTab
    var onScan: () -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            item(.today, symbol: "sun.max.fill", title: tr("Today"), id: "tab.today")
            scanButton
            item(.progress, symbol: "chart.line.uptrend.xyaxis", title: tr("Progress"), id: "tab.progress")
            item(.me, symbol: "person.crop.circle.fill", title: tr("Me"), id: "tab.me")
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Palette.card.opacity(0.55)))
                .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Palette.cardStroke, lineWidth: 1))
                .shadow(color: .black.opacity(0.12), radius: 20, y: 8)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }

    private func item(_ value: AppTab, symbol: String, title: String, id: String) -> some View {
        let selected = tab == value
        return Button {
            Haptic.select()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { tab = value }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 21, weight: .semibold))
                    .symbolEffect(.bounce, value: selected)
                Text(title).font(LFont.caption(11))
            }
            .foregroundStyle(selected ? Palette.saffron : Palette.inkSoft)
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var scanButton: some View {
        Button {
            Haptic.heavy()
            onScan()
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    Circle().fill(Palette.saffronGradient)
                        .frame(width: 62, height: 62)
                        .shadow(color: Palette.saffron.opacity(0.5), radius: 14, y: 6)
                    Circle().strokeBorder(.white.opacity(0.4), lineWidth: 1.5).frame(width: 62, height: 62)
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(Color(hex: 0x2A1704))
                }
                .offset(y: -14)
                .padding(.bottom, -14)
                Text(tr("Scan")).font(LFont.caption(11)).foregroundStyle(Palette.saffron)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tab.scan")
        .accessibilityLabel(tr("Scan"))
    }
}
