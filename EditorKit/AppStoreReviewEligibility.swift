import Foundation

/// Pure rules for when to ask for an App Store rating (`ASK-*`).
public enum AppStoreReviewEligibility: Sendable {
    /// More than five distinct open days (`ASK-1`).
    public static let minimumOpenDays = 6
    /// More than three successful video exports (`ASK-1`).
    public static let minimumExports = 4

    public static func isEligible(openDayCount: Int, exportCount: Int) -> Bool {
        openDayCount >= minimumOpenDays && exportCount >= minimumExports
    }

    /// Whether a soft ask may be shown after this export (`ASK-1`…`ASK-4`).
    public static func shouldAsk(
        openDayCount: Int,
        exportCount: Int,
        feedbackProvided: Bool,
        lastAskedVersion: String?,
        currentVersion: String
    ) -> Bool {
        guard !feedbackProvided else { return false }
        if lastAskedVersion == currentVersion { return false }
        return isEligible(openDayCount: openDayCount, exportCount: exportCount)
    }
}
