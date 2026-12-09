import Foundation

/// Lugma feature switches. Weekly Challenge talks to the original Fud AI server,
/// so it stays off until Lugma runs its own leaderboard.
nonisolated enum LugmaFeatures {
    static let weeklyChallengeEnabled = false
    /// Fud AI's update intros (Home shortcuts, Bluetooth scale, Plus) are for its existing users.
    static let showLegacyUpdateIntros = false
    /// Meal shares always use the direct irqus.com/lugma/add-meal link (no short-link server).
    static let directMealLinksOnly = true
    /// Authored workout frames come from a CDN Lugma does not run; off = placeholders.
    static let workoutFrameDownloads = false
}
