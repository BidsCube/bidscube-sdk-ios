import UIKit
import bidscubeSdk

/// Fullscreen host that plays inline VAST through the rewarded IMA path (`onUserRewarded` after COMPLETE).
final class TestRewardedHostViewController: UIViewController {
    private let placementId: String
    private let vastXML: String
    private let callback: AdCallback?
    private let videoView = VideoAdView()

    init(placementId: String, vastXML: String, callback: AdCallback?) {
        self.placementId = placementId
        self.vastXML = vastXML
        self.callback = callback
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
        modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        videoView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(videoView)
        NSLayoutConstraint.activate([
            videoView.topAnchor.constraint(equalTo: view.topAnchor),
            videoView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            videoView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            videoView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        videoView.setPlacementInfo(placementId, callback: callback, videoAdFormat: .rewarded)
        videoView.setParentViewController(self)
        videoView.loadVASTContent(vastXML)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed {
            videoView.cleanup()
        }
    }
}
