import Foundation

/// One-time "What's New" after an update (`WHN-*`). New installs never see it.
public enum WhatsNew {
    public struct Feature: Identifiable, Sendable, Equatable {
        public var id: String { title }
        public let symbol: String
        public let title: String
        public let detail: String

        public init(symbol: String, title: String, detail: String) {
            self.symbol = symbol
            self.title = title
            self.detail = detail
        }
    }

    /// Features per marketing version. A version with no entry shows nothing (`WHN-5`).
    public static let releases: [String: [Feature]] = [
        "1.1.0": [
            Feature(
                symbol: "sparkles",
                title: "Animate, all in one row",
                detail: "In, Out, Combo and Motion sit in one scrolling row, with live previews of your clip."
            ),
            Feature(
                symbol: "play.rectangle.on.rectangle",
                title: "See Motion before you pick",
                detail: "Motion options loop a preview on the selected photo. Each clip takes one animation at a time."
            ),
            Feature(
                symbol: "arrow.down.app",
                title: "Update notices",
                detail: "Cut & Weld can tell you when a newer version is on the App Store."
            )
        ]
    ]

    public static let lastSeenKey = "whatsNew.lastSeenVersion"

    /// Pure rule (`WHN-1`, `WHN-2`) so tests can cover it without UserDefaults.
    public static func shouldShow(lastSeen: String?, current: String, earlierUse: Bool, hasFeatures: Bool) -> Bool {
        guard lastSeen != current, hasFeatures else { return false }
        return lastSeen != nil || earlierUse
    }

    /// Decides once per launch. When nothing will be shown, records the version quietly.
    public static func shouldShow(current: String, earlierUse: Bool, defaults: UserDefaults = .standard) -> Bool {
        let lastSeen = defaults.string(forKey: lastSeenKey)
        let show = shouldShow(lastSeen: lastSeen, current: current, earlierUse: earlierUse,
                              hasFeatures: !(releases[current] ?? []).isEmpty)
        if !show, lastSeen != current {
            defaults.set(current, forKey: lastSeenKey)
        }
        return show
    }

    /// Records that the sheet for `current` was closed (`WHN-3`).
    public static func markSeen(_ current: String, defaults: UserDefaults = .standard) {
        defaults.set(current, forKey: lastSeenKey)
    }
}
