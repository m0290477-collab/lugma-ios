import SwiftUI

/// Lugma Pro paywall — UI only. Hidden behind Features.paywall (OFF): no StoreKit products
/// exist yet, so nothing here can charge money. The buttons only close the sheet.
struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var yearly = true

    private let perks: [(String, String)] = [
        ("camera.viewfinder", "Unlimited meal scans"),
        ("fork.knife", "Iraqi and Arab dishes in home portions"),
        ("barcode.viewfinder", "Labels and barcodes, exact servings"),
        ("chart.line.uptrend.xyaxis", "Weekly insights and trends"),
    ]

    var body: some View {
        ZStack {
            OnboardingBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    HStack {
                        Spacer()
                        IconButton(symbol: "xmark", size: 36) { dismiss() }
                            .accessibilityIdentifier("paywall.close")
                    }
                    SamoonMark(size: 130)
                    Text(tr("Lugma Pro")).font(LFont.display(36)).foregroundStyle(Palette.ink)
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(perks.indices, id: \.self) { i in
                            HStack(spacing: 12) {
                                Image(systemName: perks[i].0)
                                    .font(.system(size: 17, weight: .bold))
                                    .foregroundStyle(Palette.saffron)
                                    .frame(width: 36, height: 36)
                                    .background(Circle().fill(Palette.chip))
                                Text(tr(perks[i].1)).font(LFont.body(16)).foregroundStyle(Palette.ink)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard()
                    planOption(title: tr("Yearly"), detail: tr("Best value"), selected: yearly) { yearly = true }
                    planOption(title: tr("Monthly"), detail: tr("Cancel anytime"), selected: !yearly) { yearly = false }
                    Button(tr("Coming soon")) { dismiss() }
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityIdentifier("paywall.cta")
                    Text(tr("Prices will appear here when Pro launches."))
                        .font(LFont.caption(12)).foregroundStyle(Palette.inkSoft)
                }
                .padding(22)
            }
        }
    }

    private func planOption(title: String, detail: String, selected: Bool, action: @escaping () -> Void) -> some View {
        ChoiceCard(symbol: selected ? "crown.fill" : "crown", title: title, subtitle: detail, selected: selected, action: action)
    }
}
