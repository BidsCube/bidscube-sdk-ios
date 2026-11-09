import Foundation
import Testing
@testable import bidscubeSdk

struct VideoInterstitialSessionPolicyTests {

    private func metadata(companion: VideoInterstitialCompanion? = nil) -> VideoInterstitialMetadata {
        VideoInterstitialMetadata(companion: companion)
    }

    @Test func defaultAutoCloseIsFalse() {
        let policy = VideoInterstitialSessionPolicy(autoClose: false, metadata: metadata())
        #expect(policy.postVideoAction == .retainPlayerShowManualClose)
        #expect(!policy.shouldReleasePlayerAfterVideoPhase())
        #expect(!policy.shouldCallCloseCallbackAfterVideoPhase())
    }

    @Test func explicitAutoCloseTrueDismissesImmediately() {
        let policy = VideoInterstitialSessionPolicy(
            autoClose: true,
            metadata: metadata(companion: .staticImage(URL(string: "https://example.com/end.jpg")!))
        )
        #expect(policy.postVideoAction == .dismissImmediately)
        #expect(policy.shouldReleasePlayerAfterVideoPhase())
        #expect(policy.shouldCallCloseCallbackAfterVideoPhase())
        #expect(!policy.shouldShowEndCardAfterVideoPhase())
    }

    @Test func explicitAutoCloseFalseWithStaticCompanionShowsEndCard() {
        let policy = VideoInterstitialSessionPolicy(
            autoClose: false,
            metadata: metadata(companion: .staticImage(URL(string: "https://example.com/end.jpg")!))
        )
        #expect(policy.postVideoAction == .showEndCard)
        #expect(policy.shouldShowEndCardAfterVideoPhase())
        #expect(policy.shouldReleasePlayerAfterVideoPhase())
        #expect(!policy.shouldCallCloseCallbackAfterVideoPhase())
    }

    @Test func autoCloseTrueIgnoresCompanionEndCard() {
        let policy = VideoInterstitialSessionPolicy(
            autoClose: true,
            metadata: metadata(companion: .html("<html><body>Mini</body></html>"))
        )
        #expect(policy.postVideoAction == .dismissImmediately)
        #expect(!policy.shouldShowEndCardAfterVideoPhase())
    }

    @Test func autoCloseFalseWithHTMLCompanionShowsEndCard() {
        let policy = VideoInterstitialSessionPolicy(
            autoClose: false,
            metadata: metadata(companion: .html("<html><body>Mini game</body></html>"))
        )
        #expect(policy.postVideoAction == .showEndCard)
        #expect(metadata(companion: .html("<html></html>")).companion?.isInteractive == true)
    }

    @Test func autoCloseFalseWithIFrameCompanionShowsEndCard() {
        let policy = VideoInterstitialSessionPolicy(
            autoClose: false,
            metadata: metadata(companion: .iframe(URL(string: "https://example.com/frame")!))
        )
        #expect(policy.postVideoAction == .showEndCard)
    }

    @Test func autoCloseFalseWithoutCompanionRetainsPlayer() {
        let policy = VideoInterstitialSessionPolicy(autoClose: false, metadata: metadata())
        #expect(policy.postVideoAction == .retainPlayerShowManualClose)
        #expect(!policy.shouldReleasePlayerAfterVideoPhase())
    }
}

struct VideoInterstitialCallbackTrackerTests {

    @Test func closeCallbackFiresOnce() {
        let tracker = VideoInterstitialCallbackTracker()
        var count = 0
        #expect(tracker.emitCloseIfNeeded { count += 1 })
        #expect(!tracker.emitCloseIfNeeded { count += 1 })
        #expect(count == 1)
    }

    @Test func videoCompletedAndSkippedAreMutuallyExclusive() {
        let tracker = VideoInterstitialCallbackTracker()
        var completed = 0
        var skipped = 0
        #expect(tracker.emitVideoCompletedIfNeeded { completed += 1 })
        #expect(!tracker.emitVideoSkippedIfNeeded { skipped += 1 })
        #expect(completed == 1)
        #expect(skipped == 0)
    }

    @Test func skipDoesNotEmitReward() {
        let tracker = VideoInterstitialCallbackTracker()
        var rewards = 0
        #expect(tracker.emitVideoSkippedIfNeeded { })
        #expect(tracker.emitRewardIfNeeded { rewards += 1 })
        #expect(rewards == 0)
    }

    @Test func naturalCompletionCanEmitRewardOnce() {
        let tracker = VideoInterstitialCallbackTracker()
        var rewards = 0
        #expect(tracker.emitVideoCompletedIfNeeded { })
        #expect(tracker.emitRewardIfNeeded { rewards += 1 })
        #expect(!tracker.emitRewardIfNeeded { rewards += 1 })
        #expect(rewards == 1)
    }

    @Test func endCardAndCloseDoNotDuplicate() {
        let tracker = VideoInterstitialCallbackTracker()
        var endCards = 0
        var closes = 0
        #expect(tracker.emitEndCardShownIfNeeded { endCards += 1 })
        #expect(!tracker.emitEndCardShownIfNeeded { endCards += 1 })
        #expect(tracker.emitCloseIfNeeded { closes += 1 })
        #expect(!tracker.emitCloseIfNeeded { closes += 1 })
        #expect(endCards == 1)
        #expect(closes == 1)
    }
}

struct VastCompanionParserTests {

    @Test func staticCompanionIsParsed() {
        let metadata = VastMetadataParser.parse(VideoInterstitialTestVAST.withCompanionAndSkip)
        #expect(metadata.companion == .staticImage(URL(string: VideoInterstitialTestVAST.sampleCompanionImage)!))
        #expect(metadata.previewImageUrl?.absoluteString == VideoInterstitialTestVAST.sampleCompanionImage)
    }

    @Test func htmlCompanionHasPriorityOverStatic() {
        let metadata = VastMetadataParser.parse(VideoInterstitialTestVAST.withHTMLCompanion)
        if case .html(let html) = metadata.companion {
            #expect(html.contains("mini-game"))
        } else {
            Issue.record("Expected HTML companion")
        }
    }

    @Test func iframeCompanionIsParsedWhenNoHtml() {
        let metadata = VastMetadataParser.parse(VideoInterstitialTestVAST.withIFrameCompanion)
        #expect(metadata.companion == .iframe(URL(string: "https://example.com/companion-frame")!))
    }

    @Test func companionTrackingUrlsAreParsed() {
        let metadata = VastMetadataParser.parse(VideoInterstitialTestVAST.withCompanionTracking)
        #expect(metadata.companionClickTrackingUrls.contains(URL(string: "https://example.com/companion-click-track")!))
        #expect(metadata.companionViewTrackingUrls.contains(URL(string: "https://example.com/companion-view-track")!))
    }
}
