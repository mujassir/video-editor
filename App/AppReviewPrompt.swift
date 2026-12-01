import Foundation
import Observation
import StoreKit
import UIKit
import EditorKit

/// Tracks open days and exports, then requests Apple's App Store rating prompt (`ASK-*`).
///
/// Uses the system prompt directly, with no custom alert before it (`ASK-2`,
/// App Review Guideline 5.6.1). Asked at most once per version.
@Observable
@MainActor
final class AppReviewPrompt {
    private enum Key {
        static let openDays = "appReview.openDays"
        static let exportCount = "appReview.exportCount"
        static let lastAskedVersion = "appReview.lastAskedVersion"
        /// Set by TestFlight 1.1.0 (6) when "Not really" was chosen on the old alert; still honoured (`ASK-4`).
        static let feedbackProvided = "appReview.feedbackProvided"
    }

    private let defaults: UserDefaults
    private let calendar: Calendar
    private let currentVersion: String
    private let requestReview: () -> Void

    private(set) var openDays: Set<String>
    private(set) var exportCount: Int
    private(set) var feedbackProvided: Bool
    private(set) var lastAskedVersion: String?

    /// Set when an ask is due but the share sheet is open; requested when that sheet closes.
    private(set) var pendingAsk = false

    var openDayCount: Int { openDays.count }

    init(
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current,
        currentVersion: String? = nil,
        requestReview: (() -> Void)? = nil
    ) {
        self.defaults = defaults
        self.calendar = calendar
        self.currentVersion = currentVersion
            ?? (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
            ?? "0"
        self.requestReview = requestReview ?? {
            let scenes = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
            guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else {
                return
            }
            AppStore.requestReview(in: scene)
        }
        openDays = Set(defaults.stringArray(forKey: Key.openDays) ?? [])
        exportCount = defaults.integer(forKey: Key.exportCount)
        feedbackProvided = defaults.bool(forKey: Key.feedbackProvided)
        lastAskedVersion = defaults.string(forKey: Key.lastAskedVersion)
    }

    /// Call when the app becomes active (`ASK-1` day count).
    func recordOpen(now: Date = .now) {
        let key = Self.dayKey(now, calendar: calendar)
        guard !openDays.contains(key) else { return }
        openDays.insert(key)
        defaults.set(Array(openDays).sorted(), forKey: Key.openDays)
    }

    /// Call after a successful video export finishes (`ASK-1`).
    func recordExport() {
        exportCount += 1
        defaults.set(exportCount, forKey: Key.exportCount)
    }

    /// After a successful export: bump the count, then request the system prompt when eligible.
    /// Pass `deferAsk: true` when the share sheet is about to open so the request waits for it.
    func considerAfterExport(deferAsk: Bool = false) {
        recordExport()
        guard isEligibleNow else { return }
        if deferAsk {
            pendingAsk = true
        } else {
            askNow()
        }
    }

    /// Requests a deferred prompt once the share sheet has closed.
    func presentDeferredAskIfNeeded() {
        guard pendingAsk else { return }
        pendingAsk = false
        guard isEligibleNow else { return }
        askNow()
    }

    private var isEligibleNow: Bool {
        AppStoreReviewEligibility.shouldAsk(
            openDayCount: openDayCount,
            exportCount: exportCount,
            feedbackProvided: feedbackProvided,
            lastAskedVersion: lastAskedVersion,
            currentVersion: currentVersion
        )
    }

    /// System prompt, then this version counts as asked (`ASK-2`, `ASK-3`).
    private func askNow() {
        lastAskedVersion = currentVersion
        defaults.set(currentVersion, forKey: Key.lastAskedVersion)
        requestReview()
    }

    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: calendar.startOfDay(for: date))
    }
}
