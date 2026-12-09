//
//  HostedAISettingsView.swift
//  Lugma
//
//  Lugma AI: the free hosted AI that works with no setup (a daily allowance per install,
//  enforced by the Lugma server), with the user's own key or on-device models as
//  alternatives. Lugma 1.0 sells nothing, so the old plan/credit screens are replaced by
//  short explanations that keep the same type names and call sites.
//

import SwiftUI

struct HostedAISettingsView: View {
    @State private var quotaManager = HostedAIQuotaManager.shared
    @State private var aiMode = AIModeSettings.mode

    private var quota: HostedAIQuotaSnapshot {
        quotaManager.snapshot(plan: .plus)
    }

    var body: some View {
        List {
            Section {
                Picker("AI Mode", selection: $aiMode) {
                    ForEach(AIMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .onChange(of: aiMode) { _, newValue in
                    AIModeSettings.mode = newValue
                    if newValue == .hosted {
                        Task { await quotaManager.refresh() }
                    }
                }
            } footer: {
                Text("Lugma AI works with nothing to set up and is free, with a daily limit. Your own key (Gemini, OpenAI, Groq and more) or an on-device model has no Lugma limit.")
            }

            if aiMode == .hosted {
                Section {
                    LabeledContent("Today", value: "\(quota.dailyUsed)/\(quota.dailyLimit)")
                    LabeledContent("Resets", value: String(localized: "Every day at midnight UTC"))
                } header: {
                    Text("Lugma AI")
                } footer: {
                    Text("Food photos and meal descriptions you send for analysis go to Google Gemini through Lugma's server. Lugma's server keeps only a daily counter for this install, not your photos or meals. Google's free service may use requests to improve its products.")
                }

                Section {
                    Link(destination: LugmaLinks.privacy) {
                        Label("Privacy Policy", systemImage: "lock.shield")
                    }
                }
            }
        }
        .navigationTitle("AI Access")
        .listRowBackground(AppColors.appCard)
        .task {
            if aiMode == .hosted {
                await quotaManager.refresh()
            }
        }
    }
}

/// Shown where the original app offered paid plans: explains Lugma AI and lets the
/// person start using it (or go to their own key).
struct HostedPaywallView: View {
    @Environment(\.dismiss) private var dismiss
    var onSubscribed: (() -> Void)? = nil
    var showsOwnKeyLink = true

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    ZStack {
                        Circle()
                            .fill(AppColors.calorie.opacity(0.14))
                            .frame(width: 96, height: 96)
                        Image(systemName: "sparkles")
                            .font(.system(size: 40, weight: .semibold))
                            .foregroundStyle(AppColors.calorie)
                    }
                    .accessibilityHidden(true)
                    .padding(.top, 12)

                    VStack(spacing: 8) {
                        Text("Lugma AI is free")
                            .font(.system(.title2, design: .rounded, weight: .bold))
                            .multilineTextAlignment(.center)
                        Text("Snap, say or type a meal and Lugma estimates it. No account and no key needed, with a fair daily limit.")
                            .font(.system(.callout, design: .rounded))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        HostedFeatureRow(icon: "camera.fill", text: String(localized: "Food photos, voice and text logging"))
                        HostedFeatureRow(icon: "fork.knife", text: String(localized: "Knows Iraqi and Arab dishes by name"))
                        HostedFeatureRow(icon: "bubble.left.and.bubble.right.fill", text: String(localized: "Coach answers about your own log"))
                        HostedFeatureRow(icon: "clock.arrow.circlepath", text: String(format: String(localized: "%lld AI actions a day, renewed daily"), HostedAIConstants.plusDailyLimit))
                    }
                    .padding(16)
                    .background(AppColors.appCard, in: RoundedRectangle(cornerRadius: 16))

                    Button {
                        AIModeSettings.mode = .hosted
                        onSubscribed?()
                        dismiss()
                    } label: {
                        Text("Use Lugma AI")
                            .font(.system(.body, design: .rounded, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(
                                LinearGradient(colors: AppColors.calorieGradient, startPoint: .leading, endPoint: .trailing),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)

                    if showsOwnKeyLink {
                        Button {
                            AIModeSettings.mode = .byok
                            dismiss()
                        } label: {
                            Text("Use my own AI key instead")
                                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                .foregroundStyle(AppColors.calorie)
                        }
                        .buttonStyle(.plain)
                    }

                    Text("Photos and meal text are analysed by Google Gemini through Lugma's server.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .background(AppColors.appBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel(Text("Close"))
                }
            }
        }
    }
}

struct HostedFeatureRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppColors.calorie)
                .frame(width: 28, height: 28)
                .background(AppColors.calorie.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            Text(text)
                .font(.system(.subheadline, design: .rounded))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

/// The original app sold credit packs here. Lugma 1.0 has none, so this explains the
/// daily allowance instead.
struct HostedCreditsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HostedQuotaSoftPaywall(onBuyCreditsOrUpgrade: {}, onSwitchBYOK: {})
    }
}

struct HostedQuotaSoftPaywall: View {
    @Environment(\.dismiss) private var dismiss
    let onBuyCreditsOrUpgrade: () -> Void
    let onSwitchBYOK: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer(minLength: 0)

                ZStack {
                    Circle()
                        .fill(AppColors.calorie.opacity(0.12))
                        .frame(width: 88, height: 88)
                    Image(systemName: "hourglass")
                        .font(.system(size: 36, weight: .semibold))
                        .foregroundStyle(AppColors.calorie)
                }
                .accessibilityHidden(true)

                VStack(spacing: 8) {
                    Text("Today's Lugma AI limit is used")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .multilineTextAlignment(.center)
                    Text("It renews at midnight UTC. You can keep logging by hand, or add your own AI key for unlimited use.")
                        .font(.system(.callout, design: .rounded))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                VStack(spacing: 12) {
                    Button {
                        AIModeSettings.mode = .byok
                        onSwitchBYOK()
                        dismiss()
                    } label: {
                        Text("Use my own AI key")
                            .font(.system(.body, design: .rounded, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(
                                LinearGradient(colors: AppColors.calorieGradient, startPoint: .leading, endPoint: .trailing),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)

                    Button {
                        dismiss()
                    } label: {
                        Text("OK")
                            .font(.system(.body, design: .rounded, weight: .semibold))
                            .foregroundStyle(AppColors.calorie)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(AppColors.calorie.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .background(AppColors.appBackground.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}
