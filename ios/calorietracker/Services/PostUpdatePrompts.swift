import SwiftUI

/// Public community links shared by the About section and the one-time
/// "Meet the developer" prompt so the URLs live in exactly one place.
enum LugmaLinks {
    static let website = URL(string: "https://irqus.com/lugma/support")!
    static let support = URL(string: "https://irqus.com/lugma/support")!
    static let privacy = URL(string: "https://irqus.com/lugma/privacy")!
    static let terms = URL(string: "https://irqus.com/lugma/terms")!
    static let source = URL(string: "https://github.com/m0290477-collab/lugma-ios")!
    static let upstream = URL(string: "https://github.com/apoorvdarshan/fud-ai")!
    static let email = URL(string: "mailto:hello@irqus.com?subject=Lugma")!
    static let appStoreID = "6844824288"
    static let appStore = URL(string: "https://apps.apple.com/app/id6844824288")!
    // Old community links of the original app all point to Lugma's support page.
    static let socialHandle = "IRQUS"
    static let x = support
    static let instagram = support
    static let discord = support
    static let productHunt = support
}

typealias FudAILinks = LugmaLinks

/// The Hosted Plans invitation is for existing users only. Legacy markers are
/// kept for onboarding/storage compatibility, not to gate the 9.0 invitation.
enum PostUpdatePrompts {
    /// Versioned so the Hosted AI upsell is deliberately re-armed once for users who already
    /// dismissed it (the previous unversioned key was consumed the moment the alert was shown).
    /// Bump the suffix only when the upsell should fire again.
    static let hostedUpsellSeenKey = "hasSeenHostedUpsellPrompt.9.0"
    /// Named "completed" (not "seen") so only Done counts — opening Instagram must not consume it.
    static let meetDeveloperSeenKey = "hasCompletedMeetDeveloperPrompt"
    /// Separate from Meet the developer so people who already tapped Done still get the launch-day sheet.
    static let productHuntLaunchPromptSeenKey = "hasSeenProductHuntLaunchPrompt.2026-09-29"
    /// The Live Voice "What's new" pop-up. Set only when it is finished, so a swipe,
    /// a system tear-down or a killed app shows it again on the next launch.
    static let shortcutIntroStepKey = "updateIntro.homeShortcuts.step"
    static let whatsNewSeenKey = "hasSeenWhatsNew.liveVoice"
    /// The Bluetooth scale introduction. Set only by its own buttons, so a killed
    /// app shows it again on the next launch.
    static let bluetoothScaleIntroSeenKey = "updateIntro.bluetoothScale.seen"

    /// The Plus introduction (free scans, support, follow). Set only when it is
    /// finished, so a killed app shows it again on the next launch.
    static let plusIntroSeenKey = "updateIntro.plus.seen"
    /// The expiry of the monthly plan the "switch to yearly" note was last shown for.
    static let renewalOfferShownForKey = "renewalOffer.shownForExpiry"

    /// The Plus introduction comes after the Bluetooth scale one: one sheet per launch.
    static func shouldIntroducePlus(seen: Bool, bluetoothScaleIntroSeen: Bool, shortcutIntroStep: Int) -> Bool {
        !seen && bluetoothScaleIntroSeen && shortcutIntroStep >= 2
    }

    /// Someone who turned off a monthly plan's renewal is told about yearly once per plan period.
    static func shouldOfferYearly(endingExpiry: Date?, shownFor: Double) -> Bool {
        guard let endingExpiry else { return false }
        return abs(endingExpiry.timeIntervalSince1970 - shownFor) > 1
    }

    static var hasSeenHostedUpsell: Bool {
        get { UserDefaults.standard.bool(forKey: hostedUpsellSeenKey) }
        set { UserDefaults.standard.set(newValue, forKey: hostedUpsellSeenKey) }
    }

    static var hasSeenMeetDeveloper: Bool {
        get { UserDefaults.standard.bool(forKey: meetDeveloperSeenKey) }
        set { UserDefaults.standard.set(newValue, forKey: meetDeveloperSeenKey) }
    }

    static var hasSeenProductHuntLaunchPrompt: Bool {
        get { UserDefaults.standard.bool(forKey: productHuntLaunchPromptSeenKey) }
        set { UserDefaults.standard.set(newValue, forKey: productHuntLaunchPromptSeenKey) }
    }

    static var hasSeenWhatsNew: Bool {
        get { UserDefaults.standard.bool(forKey: whatsNewSeenKey) }
        set { UserDefaults.standard.set(newValue, forKey: whatsNewSeenKey) }
    }

    /// Called when onboarding completes so a brand-new user is never treated as
    /// an "existing user who just updated".
    static func markAllSeenForFreshInstall() {
        UserDefaults.standard.set(2, forKey: shortcutIntroStepKey)
        UserDefaults.standard.set(true, forKey: bluetoothScaleIntroSeenKey)
        UserDefaults.standard.set(true, forKey: plusIntroSeenKey)
        hasSeenHostedUpsell = true
        hasSeenMeetDeveloper = true
        hasSeenWhatsNew = true
    }

    /// An active Plus/Pro entitlement suppresses the invite, regardless of AI mode.
    /// A saved Hosted selection can outlive a subscription and does not suppress it.
    ///
    /// Also gated on RevenueCat actually resolving purchasable Plus/Pro packages: while the
    /// IAPs are not live the offerings come back empty, and showing the alert would only
    /// dead-end on "Plans are unavailable right now." In that case the prompt is left
    /// unconsumed so it appears once the plans go live.
    @MainActor
    static var isHostedUpsellEligible: Bool {
        shouldOfferHostedUpgrade(
            hasEntitlement: RevenueCatManager.shared.hasHostedEntitlement,
            hasPurchasablePlans: RevenueCatManager.shared.hasPurchasableHostedPlans
        )
    }

    static func shouldOfferHostedUpgrade(hasEntitlement: Bool, hasPurchasablePlans: Bool) -> Bool {
        !hasEntitlement && hasPurchasablePlans
    }

    /// The Bluetooth scale introduction is shown once, on a launch that has no
    /// earlier introduction left to show: one sheet per launch.
    static func shouldIntroduceBluetoothScale(seen: Bool, shortcutIntroStep: Int) -> Bool {
        !seen && shortcutIntroStep >= 2
    }
}

