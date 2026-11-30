import Foundation
import Observation
import StoreKit
import UIKit
import EditorKit

/// Tracks open days and exports, then offers an App Store rating ask (`ASK-*`).
@Observable
@MainActor
final class AppReviewPrompt {
    static let supportURL = URL(string: "https://mujassir.com/cutnweld/support")!

    private enum Key {
        static let openDays = "appReview.openDays"
        static let exportCount = "appReview.exportCount"
        static let lastAskedVersion = "appReview.lastAskedVersion"
        static let feedbackProvided = "appReview.feedbackProvided"
    }

    private let defaults: UserDefaults
    private let calendar: Calendar
    private let currentVersion: String
    private let requestReview: (UIWindowScene) -> Void
    private let openURL: (URL) -> Void

    private(set) var openDays: Set<String>
    private(set) var exportCount: Int
    private(set) var feedbackProvided: Bool
    private(set) var lastAskedVersion: String?

    /// Soft ask alert (`ASK-2`).
    var showsAsk = false
    /// Set when an ask is due but the share sheet is open; shown when that sheet closes.
    private var pendingAsk = false

    var openDayCount: Int { openDays.count }

    init(
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current,
        currentVersion: String? = nil,
        requestReview: @escaping (UIWindowScene) -> Void = { scene in
            AppStore.requestReview(in: scene)
        },
        openURL: @escaping (URL) -> Void = { url in
            UIApplication.shared.open(url)
        }
    ) {
        self.defaults = defaults
        self.calendar = calendar
        self.currentVersion = currentVersion
            ?? (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
            ?? "0"
        self.requestReview = requestReview
        self.openURL = openURL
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

    /// After a successful export: bump the count, then show the soft ask when eligible.
    /// Pass `deferAsk: true` when the share sheet is about to open so the alert waits.
    func considerAfterExport(deferAsk: Bool = false) {
        recordExport()
        guard AppStoreReviewEligibility.shouldAsk(
            openDayCount: openDayCount,
            exportCount: exportCount,
            feedbackProvided: feedbackProvided,
            lastAskedVersion: lastAskedVersion,
            currentVersion: currentVersion
        ) else { return }
        if deferAsk {
            pendingAsk = true
        } else {
            showsAsk = true
        }
    }

    /// Shows a deferred soft ask once the share sheet has closed.
    func presentDeferredAskIfNeeded() {
        guard pendingAsk else { return }
        pendingAsk = false
        guard AppStoreReviewEligibility.shouldAsk(
            openDayCount: openDayCount,
            exportCount: exportCount,
            feedbackProvided: feedbackProvided,
            lastAskedVersion: lastAskedVersion,
            currentVersion: currentVersion
        ) else { return }
        showsAsk = true
    }

    /// Rate → system prompt, once this version (`ASK-2`, `ASK-3`).
    func chooseRate() {
        showsAsk = false
        presentSystemReview()
        lastAskedVersion = currentVersion
        defaults.set(currentVersion, forKey: Key.lastAskedVersion)
    }

    /// Not really → support page, never ask again (`ASK-2`, `ASK-4`).
    func chooseNotReally() {
        showsAsk = false
        feedbackProvided = true
        defaults.set(true, forKey: Key.feedbackProvided)
        openURL(Self.supportURL)
    }

    private func presentSystemReview() {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else {
            return
        }
        requestReview(scene)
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
