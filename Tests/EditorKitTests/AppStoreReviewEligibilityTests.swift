import Testing
import Foundation
@testable import EditorKit

@Suite("ASK App Store review eligibility")
struct AppStoreReviewEligibilityTests {
    @Test func ASK1_requiresMoreThanFiveOpenDaysAndMoreThanThreeExports() {
        #expect(!AppStoreReviewEligibility.isEligible(openDayCount: 5, exportCount: 4))
        #expect(!AppStoreReviewEligibility.isEligible(openDayCount: 6, exportCount: 3))
        #expect(AppStoreReviewEligibility.isEligible(openDayCount: 6, exportCount: 4))
    }

    @Test func ASK3_skipsWhenAlreadyAskedThisVersion() {
        #expect(!AppStoreReviewEligibility.shouldAsk(
            openDayCount: 6,
            exportCount: 4,
            feedbackProvided: false,
            lastAskedVersion: "1.1.0",
            currentVersion: "1.1.0"
        ))
        #expect(AppStoreReviewEligibility.shouldAsk(
            openDayCount: 6,
            exportCount: 4,
            feedbackProvided: false,
            lastAskedVersion: "1.0.0",
            currentVersion: "1.1.0"
        ))
    }

    @Test func ASK4_neverAsksAfterFeedback() {
        #expect(!AppStoreReviewEligibility.shouldAsk(
            openDayCount: 20,
            exportCount: 20,
            feedbackProvided: true,
            lastAskedVersion: nil,
            currentVersion: "9.9.9"
        ))
    }

    @Test func ASK1_thresholdsMatchSpec() {
        #expect(AppStoreReviewEligibility.minimumOpenDays == 6)
        #expect(AppStoreReviewEligibility.minimumExports == 4)
    }
}
