//
//  RevenueCatManager.swift
//  Lugma
//
//  Lugma 1.0 is free: there are no purchases and no RevenueCat SDK. Lugma AI (the
//  hosted proxy at HostedAIConstants.hostedAIBaseURL) is open to every install with a
//  daily allowance the server enforces per install id. This type keeps the old name and
//  surface so the rest of the app reads "has hosted access" in one place; a future paid
//  tier can come back behind the same properties.
//

import Foundation
import Security

@MainActor
@Observable
final class RevenueCatManager: NSObject {
    static let shared = RevenueCatManager()

    /// Every install gets the free Lugma AI allowance.
    private(set) var activePlan: HostedPlan = .plus
    private(set) var hasLoadedCustomerInfo = true
    private(set) var isLoadingOfferings = false
    private(set) var lastError: String?
    private(set) var trialEndsAt: Date?
    private(set) var endingMonthlyPlanExpiry: Date?

    var hasHostedEntitlement: Bool { activePlan != .none }
    /// Nothing is for sale in Lugma 1.0.
    var hasPurchasableHostedPlans: Bool { false }
    var offeredPlans: [HostedPlan] { [] }

    nonisolated static func offeredPlans(activePlan: HostedPlan) -> [HostedPlan] { [] }

    private override init() {
        super.init()
    }

    func configure() {}

    @discardableResult
    func refreshCustomerInfo() async -> Bool { true }

    func loadOfferings() async {}

    func restorePurchases() async throws {}

    /// Stable random id for this install, kept in the Keychain so the server's daily
    /// allowance follows the device rather than the app's UserDefaults. It identifies
    /// nothing about the person.
    func appUserID() async -> String { Self.installID }

    nonisolated static var installID: String {
        let account = "lugma.install-id"
        let service = "com.irqus.lugma.install"
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
           let data = item as? Data, let value = String(data: data, encoding: .utf8), !value.isEmpty {
            return value
        }
        let value = "lg-" + UUID().uuidString.lowercased()
        query.removeValue(forKey: kSecReturnData as String)
        query.removeValue(forKey: kSecMatchLimit as String)
        query[kSecValueData as String] = Data(value.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(query as CFDictionary, nil)
        return value
    }
}
