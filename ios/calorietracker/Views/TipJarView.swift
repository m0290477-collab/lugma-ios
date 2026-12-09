//
//  TipJarView.swift
//  Lugma
//
//  The original app sold tips through in-app purchases. Lugma 1.0 sells nothing, so the
//  tip jar is empty and its views draw nothing. The types stay so older screens compile.
//

import SwiftUI

struct StoreProduct {
    let productIdentifier: String
    let localizedPriceString: String
}

@Observable
final class TipJarStore {
    struct Tier: Identifiable {
        let productID: String
        let icon: String
        let name: String
        var id: String { productID }
    }

    static let tiers: [Tier] = []

    var products: [String: StoreProduct] = [:]
    var isLoading = false
    var purchasingID: String?
    var didTip = false

    func loadIfNeeded() async {}

    func purchase(_ product: StoreProduct) async {}
}

struct TipJarSettingsSection: View {
    var body: some View {
        EmptyView()
    }
}
