//
//  HostedAIConstants.swift
//  calorietracker
//
//  Product IDs, entitlements, and hosted AI limits for Lugma v7.
//

import Foundation

enum HostedAIConstants {
    // MARK: - Entitlements (RevenueCat)

    static let plusEntitlementID = "plus"
    static let proEntitlementID = "pro"

    // MARK: - Subscriptions

    static let plusMonthlyProductID = "com.irqus.lugma.plus.monthly"
    static let plusYearlyProductID = "com.irqus.lugma.plus.yearly"
    static let proMonthlyProductID = "com.irqus.lugma.pro.monthly"
    static let proYearlyProductID = "com.irqus.lugma.pro.yearly"

    static let subscriptionProductIDs: [String] = [
        plusMonthlyProductID,
        plusYearlyProductID,
        proMonthlyProductID,
        proYearlyProductID,
    ]

    // MARK: - Credit packs (consumables)

    static let credits50ProductID = "com.irqus.lugma.credits.50"
    static let credits150ProductID = "com.irqus.lugma.credits.150"
    static let credits400ProductID = "com.irqus.lugma.credits.400"

    static let creditProductIDs: [String] = [
        credits50ProductID,
        credits150ProductID,
        credits400ProductID,
    ]

    static func creditAmount(for productID: String) -> Int? {
        switch productID {
        case credits50ProductID: 50
        case credits150ProductID: 150
        case credits400ProductID: 400
        default: nil
        }
    }

    // MARK: - Tips (iOS — unchanged; see TipJarView.swift)

    static let tipProductIDs: [String] = [
        "com.irqus.lugma.tip.snack",
        "com.irqus.lugma.tip.proteinshake",
        "com.irqus.lugma.tip.lunch",
        "com.irqus.lugma.tip.feast",
        "com.irqus.lugma.tip.supporter",
    ]

    // MARK: - Free actions

    /// Hosted actions someone without a plan gets, once. Matches the Worker's
    /// `HOSTED_AI_FREE_ACTIONS`; the Worker is what enforces it.
    static let freeActions = 3
    /// The "day" the Worker counts free actions under. It is not a date and never rolls over.
    static let freeUsageDay = "free-scans"

    // MARK: - Daily limits

    static let plusDailyLimit = 30 // matches LUGMA_DAILY_LIMIT on the proxy
    static let proDailyLimit = 60

    static func dailyLimit(for plan: HostedPlan) -> Int {
        switch plan {
        case .pro: proDailyLimit
        case .plus: plusDailyLimit
        case .none: 0
        }
    }

    // MARK: - Hosted proxy

    /// Lugma AI proxy (IRQUS server). This is the ONE place the hosted AI address lives:
    /// point it at another proxy and every hosted call follows. The proxy holds the
    /// provider key server-side and enforces a daily allowance per install.
    static let hostedAIBaseURL = "https://irqus.com/lugma/api/v1"

    /// The app ships no proxy secret. Requests identify the subscriber with the
    /// RevenueCat app user id (`X-Lugma-User-Id`); the Worker verifies the plan
    /// with RevenueCat server-side and meters usage in its own ledger.
    static let hostedUserIDHeader = "X-Lugma-User-Id"

    static let maxHostedImages = 3
}

enum HostedPlan: String, Codable, CaseIterable {
    case none
    case plus
    case pro

    var displayName: String {
        switch self {
        case .none: String(localized: "None")
        case .plus: String(localized: "Lugma AI (free)")
        case .pro: String(localized: "Pro")
        }
    }
}

enum AIMode: String, CaseIterable, Identifiable {
    case byok
    case hosted

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .byok: String(localized: "My own key / on-device")
        case .hosted: String(localized: "Lugma AI (free)")
        }
    }
}

enum HostedAIAction: Equatable {
    case photoFood
    case textFood
    case voiceFood
    case ingredientAI
    case reprocessMeal
    case whatIf
    case allergensLab
    case siriFood
    case coachMessage
    case workoutAI
    case manualRecalculateGoals(llmCalls: Int)
    case hostedSTT

    /// Expected number of hosted round-trips for this action, for UI copy only.
    /// The Worker is the source of truth and meters every upstream call as 1
    /// (so a coach message that needs several tool rounds costs several actions).
    var estimatedCost: Int {
        switch self {
        case .voiceFood: 2
        case .manualRecalculateGoals(let llmCalls): max(1, llmCalls)
        default: 1
        }
    }

    /// Adaptive Goals and onboarding first calc are never metered.
    var isMetered: Bool { true }
}

enum HostedAIQuotaError: LocalizedError, Equatable {
    case notHostedMode
    case noActiveSubscription
    case quotaExceeded(remainingDaily: Int, creditBank: Int)
    case rateLimited

    var errorDescription: String? {
        switch self {
        case .notHostedMode:
            return nil
        case .noActiveSubscription:
            return String(localized: "Lugma AI isn't available right now. Try again later, or add your own key in Settings → AI Access.")
        case .quotaExceeded:
            return String(localized: "You've used today's free Lugma AI actions. They renew at midnight UTC, or add your own key in Settings → AI Access.")
        case .rateLimited:
            return String(localized: "Lugma AI is busy. Please wait a moment and try again.")
        }
    }
}
