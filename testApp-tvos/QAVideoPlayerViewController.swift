import AVFoundation
import UIKit

final class QAVideoPlayerViewController: UIViewController {
    private static let interstitialSkipAfterSeconds: Double = 15

    private let url: URL
    private let rewarded: Bool
    private let titleText: String
    private let onEvent: (String) -> Void

    private var player: AVPlayer?
    private var playerLayer: AVPlayerLayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var skipArmed = false
    private var completed = false
    private var isLeavePromptVisible = false

    private let skipButton = UIButton(type: .system)
    private let closeButton = UIButton(type: .system)

    init(url: URL, rewarded: Bool, titleText: String, onEvent: @escaping (String) -> Void) {
        self.url = url
        self.rewarded = rewarded
        self.titleText = titleText
        self.onEvent = onEvent
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
        isModalInPresentation = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        let player = AVPlayer(url: url)
        self.player = player
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspect
        view.layer.insertSublayer(layer, at: 0)
        playerLayer = layer

        skipButton.setTitle(skipCountdownTitle(Int(Self.interstitialSkipAfterSeconds)), for: .normal)
        skipButton.titleLabel?.font = .preferredFont(forTextStyle: .title2)
        skipButton.addTarget(self, action: #selector(skipTapped), for: .primaryActionTriggered)
        skipButton.isHidden = rewarded
        skipButton.isEnabled = false
        skipButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(skipButton)

        closeButton.setTitle("Close", for: .normal)
        closeButton.titleLabel?.font = .preferredFont(forTextStyle: .title2)
        closeButton.addTarget(self, action: #selector(closeTapped), for: .primaryActionTriggered)
        closeButton.isHidden = !rewarded
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(closeButton)

        NSLayoutConstraint.activate([
            skipButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -40),
            skipButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            closeButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -40),
            closeButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24)
        ])

        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            self?.handleTime(seconds: time.seconds)
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { [weak self] _ in
            self?.handleComplete()
        }

        onEvent("started \(titleText)")
        player.play()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        playerLayer?.frame = view.bounds
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if presses.contains(where: { $0.type == .menu }) {
            handleCloseAttempt()
            return
        }
        super.pressesBegan(presses, with: event)
    }

    deinit {
        if let timeObserver {
            player?.removeTimeObserver(timeObserver)
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        player?.pause()
    }

    private func skipCountdownTitle(_ seconds: Int) -> String {
        "Skip in \(seconds)s"
    }

    private func handleTime(seconds: Double) {
        guard !completed, !rewarded else { return }

        let remaining = max(0, Int(ceil(Self.interstitialSkipAfterSeconds - seconds)))
        if remaining > 0 {
            skipButton.setTitle(skipCountdownTitle(remaining), for: .normal)
            return
        }
        guard !skipArmed else { return }
        skipArmed = true
        skipButton.isEnabled = true
        skipButton.setTitle("Skip", for: .normal)
        onEvent("skippable \(titleText)")
        setNeedsFocusUpdate()
        updateFocusIfNeeded()
    }

    private func handleComplete() {
        guard !completed else { return }
        completed = true
        skipButton.isHidden = true
        closeButton.isHidden = !rewarded
        if rewarded {
            onEvent("completed + onUserRewarded \(titleText)")
        } else {
            onEvent("completed \(titleText)")
            dismiss(animated: true)
            return
        }
        setNeedsFocusUpdate()
        updateFocusIfNeeded()
    }

    @objc private func skipTapped() {
        guard skipArmed, !rewarded else { return }
        onEvent("skipped \(titleText)")
        dismiss(animated: true)
    }

    @objc private func closeTapped() {
        handleCloseAttempt()
    }

    private func handleCloseAttempt() {
        if isLeavePromptVisible { return }
        if completed {
            onEvent("closed \(titleText)")
            dismiss(animated: true)
            return
        }
        if rewarded {
            presentRewardedLeavePrompt()
            return
        }
        if skipArmed {
            skipTapped()
        }
    }

    private func presentRewardedLeavePrompt() {
        guard !isLeavePromptVisible else { return }
        isLeavePromptVisible = true
        player?.pause()

        let alert = UIAlertController(
            title: "Leave video?",
            message: "If you leave now, you will not receive a reward.",
            preferredStyle: .alert
        )
        let stay = UIAlertAction(title: "Keep watching", style: .cancel) { [weak self] _ in
            self?.isLeavePromptVisible = false
            self?.player?.play()
            self?.onEvent("kept watching \(self?.titleText ?? "")")
        }
        let leave = UIAlertAction(title: "Leave", style: .destructive) { [weak self] _ in
            guard let self else { return }
            self.isLeavePromptVisible = false
            self.onEvent("left without reward \(self.titleText)")
            self.dismiss(animated: true)
        }
        alert.addAction(leave)
        alert.addAction(stay)
        alert.preferredAction = stay
        present(alert, animated: true)
    }

    override var preferredFocusEnvironments: [any UIFocusEnvironment] {
        if rewarded, !closeButton.isHidden {
            return [closeButton]
        }
        if skipArmed, !skipButton.isHidden {
            return [skipButton]
        }
        return []
    }
}
