import UIKit
import WebKit
import bidscubeSdk

public final class ImageAdView: UIView {
    private let webView = WKWebView()
    private let loadingLabel = UILabel()
    private var clickURL: String?
    private var placementId: String = ""
    private weak var callback: AdCallback?
    
    public init() {
        super.init(frame: .zero)
        setupView()
    }
    
    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
    }
    
    private func setupView() {
        backgroundColor = .lightGray
        
        loadingLabel.text = "Loading Ad..."
        loadingLabel.textAlignment = .center
        loadingLabel.textColor = .white
        loadingLabel.backgroundColor = .black.withAlphaComponent(0.7)
        loadingLabel.layer.cornerRadius = 4
        loadingLabel.clipsToBounds = true
        
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.navigationDelegate = self
        webView.isUserInteractionEnabled = true
        
        addSubview(webView)
        addSubview(loadingLabel)
        
        webView.translatesAutoresizingMaskIntoConstraints = false
        loadingLabel.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: topAnchor),
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomAnchor),
            
            loadingLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            loadingLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            loadingLabel.widthAnchor.constraint(equalToConstant: 120),
            loadingLabel.heightAnchor.constraint(equalToConstant: 30)
        ])
        
        isUserInteractionEnabled = true
        
        
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        tapGesture.delegate = self
        addGestureRecognizer(tapGesture)
    }
    
    public func loadAdContent(_ htmlContent: String) {
        loadingLabel.isHidden = false
        clickURL = ClickURLExtractor.extract(from: htmlContent)
        webView.loadHTMLString(AdmMarkupExtractor.htmlForWebView(htmlContent, style: .image), baseURL: nil)
        loadingLabel.isHidden = true
        notifyLoaded()
    }

    public func setPlacementInfo(_ placementId: String, callback: AdCallback?) {
        self.placementId = placementId
        self.callback = callback
    }

    deinit {
        tearDownWebView()
    }

    private func tearDownWebView() {
        webView.navigationDelegate = nil
        webView.stopLoading()
        webView.loadHTMLString("", baseURL: nil)
    }

    public func loadAdFromURL(_ url: URL) {
        loadingLabel.isHidden = false
        loadingLabel.text = "Loading Ad..."
        Logger.info("ImageAdView: Making HTTP request to: \(url.absoluteString)")

        SDKServices.httpClient.get(url: url) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let data):
                guard let envelope = AdResponseEnvelope.parse(data: data) else {
                    self.failLoad(message: "Invalid response")
                    return
                }
                envelope.applySideEffects()
                self.loadAdContent(envelope.renderPayload)
            case .failure(let error):
                self.failLoad(networkError: error)
            }
        }
    }

    private func failLoad(message: String) {
        failLoad(networkError: .unknown(NSError(domain: "ImageAdView", code: 0, userInfo: [NSLocalizedDescriptionKey: message])))
    }

    private func failLoad(networkError: NetworkError) {
        let message = networkError.localizedDescription ?? Constants.ErrorMessages.networkError
        loadingLabel.text = "Error: \(message)"
        callback?.onAdFailed(placementId, errorCode: networkError.errorCode, errorMessage: message)
    }

    private func notifyLoaded() {
        callback?.onAdLoaded(placementId)
        callback?.onAdDisplayed(placementId)
    }
    
    @objc private func handleTap() {
        Logger.info("ImageAdView: Tap gesture detected")
        callback?.onAdClicked(placementId)
        if let clickURL = clickURL, let url = URL(string: clickURL) {
            Logger.info("ImageAdView: Opening extracted click URL: \(clickURL)")
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        } else {
            Logger.info("ImageAdView: No click URL available to open")
        }
    }
    
}

extension ImageAdView: WKNavigationDelegate {
    public func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        Logger.info("ImageAdView: Navigation request to: \(url.absoluteString)")
        Logger.debug("ImageAdView: Navigation type: \(navigationAction.navigationType.rawValue)")

        guard navigationAction.navigationType == .linkActivated else {
            Logger.debug("ImageAdView: Non-user navigation, allowing")
            decisionHandler(.allow)
            return
        }

        if url.absoluteString.contains("clck") || url.absoluteString.contains("click") {
            Logger.info("ImageAdView: Detected click tracking, triggering callback")
            callback?.onAdClicked(placementId)

            decisionHandler(.allow)
            return
        }

        if url.scheme?.hasPrefix("http") == true {
            Logger.info("ImageAdView: Opening external URL: \(url.absoluteString)")
            callback?.onAdClicked(placementId)
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
            return
        }

        decisionHandler(.allow)
    }
}

extension ImageAdView: UIGestureRecognizerDelegate {
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return true
    }
}
