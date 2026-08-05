import UIKit

enum VideoInterstitialState {
    case idle
    case loading
    case playing
    case skippable
    case skipped
    case completed
    case showingEndCard
    case postVideoHolding
    case closed
    case failed
}

final class VideoInterstitialViewController: UIViewController {

    private let placementId: String
    private let metadata: VideoInterstitialMetadata
    private weak var callback: AdCallback?
    private let autoClose: Bool

    private let adTagUrl: String?
    private let adsResponse: String?
    private let vastXmlForSkipParsing: String?
    private let isEmbedded: Bool

    private var state: VideoInterstitialState = .idle
    private let callbackTracker = VideoInterstitialCallbackTracker()

    private let videoContainer = UIView()
    private var imaPlayer: IMAVideoInterstitialPlayer?
    private let skipOverlay = VideoInterstitialOverlayView()
    private var endCardView: VideoInterstitialEndCardView?
    private var hasStartedPlayback = false
    private var videoPhaseFinished = false
    private var displayedCallbackEmitted = false

    private var sessionPolicy: VideoInterstitialSessionPolicy {
        VideoInterstitialSessionPolicy(autoClose: autoClose, metadata: metadata)
    }

    private var hasCompanion: Bool {
        metadata.hasCompanion
    }

    init(
        placementId: String,
        metadata: VideoInterstitialMetadata,
        adTagUrl: String? = nil,
        adsResponse: String? = nil,
        vastXmlForSkipParsing: String? = nil,
        autoClose: Bool = false,
        isEmbedded: Bool = false,
        callback: AdCallback?
    ) {
        self.placementId = placementId
        self.metadata = metadata
        self.adTagUrl = adTagUrl
        self.adsResponse = adsResponse
        self.vastXmlForSkipParsing = vastXmlForSkipParsing ?? adsResponse
        self.autoClose = autoClose
        self.isEmbedded = isEmbedded
        self.callback = callback
        super.init(nibName: nil, bundle: nil)
        if !isEmbedded {
            modalPresentationStyle = .fullScreen
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        releasePlayer()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupVideoPhase()
        transition(to: .loading)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        emitDisplayedIfNeeded()
        startPlaybackIfNeeded()
    }

    private func setupVideoPhase() {
        videoContainer.translatesAutoresizingMaskIntoConstraints = false
        videoContainer.backgroundColor = .black
        view.addSubview(videoContainer)

        skipOverlay.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(skipOverlay)

        NSLayoutConstraint.activate([
            videoContainer.topAnchor.constraint(equalTo: view.topAnchor),
            videoContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            videoContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            videoContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            skipOverlay.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 14),
            skipOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14)
        ])

        skipOverlay.onSkipTapped = { [weak self] in
            self?.handleSkipTapped()
        }
        skipOverlay.onCloseTapped = { [weak self] in
            self?.handleManualCloseTapped()
        }
        skipOverlay.onSkipEnabled = { [weak self] in
            self?.handleSkipBecameActive()
        }
        skipOverlay.isHidden = true
    }

    private func startPlaybackIfNeeded() {
        guard !hasStartedPlayback else { return }
        hasStartedPlayback = true
        startPlayback()
    }

    private func startPlayback() {
        let player: IMAVideoInterstitialPlayer
        if let adsResponse {
            player = IMAVideoInterstitialPlayer(adsResponse: adsResponse, hostViewController: self)
        } else if let adTagUrl {
            player = IMAVideoInterstitialPlayer(adTagUrl: adTagUrl, hostViewController: self)
        } else {
            fail(code: Constants.ErrorCodes.invalidAdMarkup, message: Constants.ErrorMessages.invalidAdMarkup)
            return
        }

        player.delegate = self
        player.translatesAutoresizingMaskIntoConstraints = false
        videoContainer.addSubview(player)
        NSLayoutConstraint.activate([
            player.topAnchor.constraint(equalTo: videoContainer.topAnchor),
            player.leadingAnchor.constraint(equalTo: videoContainer.leadingAnchor),
            player.trailingAnchor.constraint(equalTo: videoContainer.trailingAnchor),
            player.bottomAnchor.constraint(equalTo: videoContainer.bottomAnchor)
        ])

        imaPlayer = player
        player.loadAd()
    }

    private func handleSkipBecameActive() {
        imaPlayer?.markSkipOffsetReached()
        callbackTracker.emitSkippableIfNeeded { [weak self] in
            guard let self else { return }
            transition(to: .skippable)
            callback?.onVideoAdSkippable(placementId)
        }
    }

    private func handleSkipTapped() {
        guard state == .playing || state == .skippable else { return }
        guard !videoPhaseFinished else { return }
        imaPlayer?.skip()
    }

    private func handleManualCloseTapped() {
        if !videoPhaseFinished, hasCompanion {
            finishVideoPhase(skipped: true)
            return
        }
        closeAdSession()
    }

    func openLandingPage() {
        callbackTracker.emitClickIfNeeded { [weak self] in
            guard let self, let url = metadata.clickUrl else { return }
            callback?.onAdClicked(placementId)
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }

    private func showEndCard() {
        guard sessionPolicy.shouldShowEndCardAfterVideoPhase() else { return }
        guard endCardView == nil else { return }
        transition(to: .showingEndCard)

        let endCard = VideoInterstitialEndCardView(metadata: metadata)
        endCard.translatesAutoresizingMaskIntoConstraints = false
        endCard.onPreviewTapped = { [weak self] in self?.openLandingPage() }
        endCard.onCTATapped = { [weak self] in self?.openLandingPage() }

        view.addSubview(endCard)
        NSLayoutConstraint.activate([
            endCard.topAnchor.constraint(equalTo: view.topAnchor),
            endCard.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            endCard.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            endCard.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        endCardView = endCard
        videoContainer.isHidden = true
        view.bringSubviewToFront(endCard)

        callbackTracker.emitEndCardShownIfNeeded { [weak self] in
            self?.callback?.onEndCardShown(self?.placementId ?? "")
        }
    }

    private func resolvedSkipOffsetSeconds() -> Int {
        let parsedSkip = vastXmlForSkipParsing.map { VastMetadataParser.extractSkipOffsetSeconds(from: $0) } ?? 0
        if parsedSkip > 0 { return parsedSkip }
        return metadata.skipOffsetSeconds
    }

    private func finishVideoPhase(skipped: Bool) {
        guard !videoPhaseFinished else { return }
        videoPhaseFinished = true

        if skipped {
            callbackTracker.emitVideoSkippedIfNeeded { [weak self] in
                self?.callback?.onVideoAdSkipped(self?.placementId ?? "")
            }
            transition(to: .skipped)
        } else {
            callbackTracker.emitVideoCompletedIfNeeded { [weak self] in
                self?.callback?.onVideoAdCompleted(self?.placementId ?? "")
            }
            transition(to: .completed)
        }

        skipOverlay.hideOverlay()

        let policy = sessionPolicy
        switch policy.postVideoAction {
        case .dismissImmediately:
            releasePlayer()
            closeAdSession()

        case .showEndCard:
            releasePlayer()
            showEndCard()

        case .retainPlayerShowManualClose:
            transition(to: .postVideoHolding)
            skipOverlay.showCloseOnly()
            skipOverlay.isHidden = false
        }
    }

    /// Centralized fullscreen session teardown.
    private func closeAdSession() {
        callbackTracker.emitCloseIfNeeded { [weak self] in
            guard let self else { return }
            transition(to: .closed)
            callback?.onAdClosed(placementId)
        }

        releasePlayer()
        endCardView?.removeFromSuperview()
        endCardView = nil
        skipOverlay.hideOverlay()
        dismissPresentationIfNeeded()
    }

    private func releasePlayer() {
        imaPlayer?.destroy()
        imaPlayer?.removeFromSuperview()
        imaPlayer = nil
    }

    private func dismissPresentationIfNeeded() {
        if isEmbedded {
            willMove(toParent: nil)
            view.removeFromSuperview()
            removeFromParent()
            return
        }

        if presentingViewController != nil {
            dismiss(animated: true)
        } else if let navigationController, navigationController.viewControllers.count > 1 {
            navigationController.popViewController(animated: true)
        }
    }

    private func emitDisplayedIfNeeded() {
        guard !displayedCallbackEmitted else { return }
        displayedCallbackEmitted = true
        callback?.onAdDisplayed(placementId)
    }

    private func fail(code: Int, message: String) {
        guard !videoPhaseFinished else { return }
        videoPhaseFinished = true
        transition(to: .failed)
        releasePlayer()
        callback?.onAdFailed(placementId, errorCode: code, errorMessage: message)
        closeAdSession()
    }

    private func transition(to newState: VideoInterstitialState) {
        state = newState
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard isBeingDismissed || isMovingFromParent else { return }

        if !videoPhaseFinished {
            callbackTracker.emitVideoSkippedIfNeeded { [weak self] in
                self?.callback?.onVideoAdSkipped(self?.placementId ?? "")
            }
        }

        if !callbackTracker.closeEmitted {
            closeAdSession()
        } else {
            releasePlayer()
        }
    }
}

extension VideoInterstitialViewController: IMAVideoInterstitialPlayerDelegate {
    func imaPlayerDidLoadAd() {
        // `onAdLoaded` is emitted before presentation by `VideoInterstitialPresenter` / inline loader.
    }

    func imaPlayerDidStart() {
        transition(to: .playing)
        callback?.onVideoAdStarted(placementId)

        skipOverlay.isHidden = false
        skipOverlay.startSkipCountdown(resolvedSkipOffsetSeconds())
    }

    func imaPlayerDidComplete() {
        finishVideoPhase(skipped: false)
    }

    func imaPlayerDidSkip() {
        finishVideoPhase(skipped: true)
    }

    func imaPlayerDidFail(code: Int, message: String) {
        fail(code: code, message: message)
    }
}

extension BidscubeSDK {
    static func resolvedAutoClose() -> Bool {
        getConfiguration()?.autoClose ?? false
    }
}
