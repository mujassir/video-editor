import Testing
import Foundation
@testable import EditorKit

@Suite("WHN What's New")
struct WhatsNewTests {
    @Test func WHN1_newInstallNeverShows() {
        #expect(!WhatsNew.shouldShow(lastSeen: nil, current: "1.1.0", earlierUse: false, hasFeatures: true))
    }

    @Test func WHN2_updateFromVersionThatRecordedNothingShows() {
        #expect(WhatsNew.shouldShow(lastSeen: nil, current: "1.1.0", earlierUse: true, hasFeatures: true))
    }

    @Test func WHN2_updateFromRecordedVersionShows() {
        #expect(WhatsNew.shouldShow(lastSeen: "1.1.0", current: "1.2.0", earlierUse: false, hasFeatures: true))
    }

    @Test func WHN3_showsOncePerVersion() {
        #expect(!WhatsNew.shouldShow(lastSeen: "1.1.0", current: "1.1.0", earlierUse: true, hasFeatures: true))
    }

    @Test func WHN5_versionWithoutEntryShowsNothing() {
        #expect(!WhatsNew.shouldShow(lastSeen: "1.0.0", current: "1.0.1", earlierUse: true, hasFeatures: false))
    }

    @Test func WHN1_newInstallRecordsVersionQuietly() throws {
        let defaults = try #require(UserDefaults(suiteName: "WhatsNewTests.\(UUID().uuidString)"))
        #expect(!WhatsNew.shouldShow(current: "1.1.0", earlierUse: false, defaults: defaults))
        #expect(defaults.string(forKey: WhatsNew.lastSeenKey) == "1.1.0")
    }

    @Test func WHN3_markSeenStopsRepeat() throws {
        let defaults = try #require(UserDefaults(suiteName: "WhatsNewTests.\(UUID().uuidString)"))
        #expect(WhatsNew.shouldShow(current: "1.1.0", earlierUse: true, defaults: defaults))
        WhatsNew.markSeen("1.1.0", defaults: defaults)
        #expect(!WhatsNew.shouldShow(current: "1.1.0", earlierUse: true, defaults: defaults))
    }

    @Test func WHN5_currentReleaseHasFeatures() {
        #expect(!(WhatsNew.releases["1.1.0"] ?? []).isEmpty)
    }
}
