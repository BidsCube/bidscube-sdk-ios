import Foundation

/// Pure decision logic for post-video fullscreen interstitial behavior.
struct VideoInterstitialSessionPolicy: Equatable {
    let autoClose: Bool
    let hasCompanion: Bool

    init(autoClose: Bool, metadata: VideoInterstitialMetadata) {
        self.autoClose = autoClose
        self.hasCompanion = metadata.hasCompanion
    }

    enum PostVideoAction: Equatable {
        case dismissImmediately
        case showEndCard
        case retainPlayerShowManualClose
    }

    var postVideoAction: PostVideoAction {
        if autoClose {
            return .dismissImmediately
        }
        if hasCompanion {
            return .showEndCard
        }
        return .retainPlayerShowManualClose
    }

    func shouldReleasePlayerAfterVideoPhase() -> Bool {
        switch postVideoAction {
        case .dismissImmediately, .showEndCard:
            return true
        case .retainPlayerShowManualClose:
            return false
        }
    }

    func shouldShowEndCardAfterVideoPhase() -> Bool {
        postVideoAction == .showEndCard
    }

    func shouldCallCloseCallbackAfterVideoPhase() -> Bool {
        postVideoAction == .dismissImmediately
    }
}

/// Tracks video-session callbacks and prevents duplicate emissions.
final class VideoInterstitialCallbackTracker {
    private(set) var videoCompletedEmitted = false
    private(set) var videoSkippedEmitted = false
    private(set) var videoSkippableEmitted = false
    private(set) var endCardShownEmitted = false
    private(set) var closeEmitted = false
    private(set) var clickEmitted = false
    private(set) var rewardEmitted = false

    @discardableResult
    func emitVideoCompletedIfNeeded(_ action: () -> Void) -> Bool {
        guard !videoCompletedEmitted, !videoSkippedEmitted else { return false }
        videoCompletedEmitted = true
        action()
        return true
    }

    @discardableResult
    func emitVideoSkippedIfNeeded(_ action: () -> Void) -> Bool {
        guard !videoSkippedEmitted, !videoCompletedEmitted else { return false }
        videoSkippedEmitted = true
        action()
        return true
    }

    @discardableResult
    func emitSkippableIfNeeded(_ action: () -> Void) -> Bool {
        guard !videoSkippableEmitted else { return false }
        videoSkippableEmitted = true
        action()
        return true
    }

    @discardableResult
    func emitEndCardShownIfNeeded(_ action: () -> Void) -> Bool {
        guard !endCardShownEmitted else { return false }
        endCardShownEmitted = true
        action()
        return true
    }

    @discardableResult
    func emitCloseIfNeeded(_ action: () -> Void) -> Bool {
        guard !closeEmitted else { return false }
        closeEmitted = true
        action()
        return true
    }

    @discardableResult
    func emitClickIfNeeded(_ action: () -> Void) -> Bool {
        guard !clickEmitted else { return false }
        clickEmitted = true
        action()
        return true
    }

    @discardableResult
    func emitRewardIfNeeded(_ action: () -> Void) -> Bool {
        guard !rewardEmitted else { return false }
        rewardEmitted = true
        action()
        return true
    }
}
