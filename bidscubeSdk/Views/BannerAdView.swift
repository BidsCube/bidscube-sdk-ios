import UIKit
import WebKit
import bidscubeSdk

public final class BannerAdView: UIView {
    private let webView = WKWebView()
    private let loadingLabel = UILabel()
    private var clickURL: String?
    private var placementId: String = ""
    private weak var callback: AdCallback?
    private var bannerPosition: AdPosition = .header
    private var bannerHeight: CGFloat = 50
    private var bannerWidth: CGFloat = 320
    private var cornerRadius: CGFloat = 0
    
    
    private var isAttachedToScreen = false
    private var parentViewController: UIViewController?
    
    public init(position: AdPosition = .header, cornerRadius: CGFloat = 0) {
        self.bannerPosition = position
        self.cornerRadius = cornerRadius
        super.init(frame: .zero)
        setupBannerView()
    }
    
    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupBannerView()
    }
    
    private func setupBannerView() {
        
        switch bannerPosition {
        case .header, .footer:
            bannerHeight = 50
            bannerWidth = DeviceInfo.screenWidthInPoints(fallbackView: self)
        case .sidebar:
            bannerHeight = 250
            bannerWidth = 120
        default:
            bannerHeight = 50
            bannerWidth = 320
        }
        
        backgroundColor = .lightGray
        layer.cornerRadius = cornerRadius
        clipsToBounds = cornerRadius > 0
        
        
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOffset = CGSize(width: 0, height: 2)
        layer.shadowRadius = 4
        layer.shadowOpacity = 0.1
        
        setupLoadingLabel()
        setupWebView()
        setupConstraints()
        
        isUserInteractionEnabled = true
        
        
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        tapGesture.delegate = self
        addGestureRecognizer(tapGesture)
    }
    
    private func setupLoadingLabel() {
        loadingLabel.text = "Loading Banner..."
        loadingLabel.textAlignment = .center
        loadingLabel.textColor = .white
        loadingLabel.backgroundColor = .black.withAlphaComponent(0.7)
        loadingLabel.layer.cornerRadius = 4
        loadingLabel.clipsToBounds = true
        loadingLabel.font = UIFont.systemFont(ofSize: 12)
    }
    
    private func setupWebView() {
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.navigationDelegate = self
        webView.isUserInteractionEnabled = true
    }
    
    private func setupConstraints() {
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
            loadingLabel.widthAnchor.constraint(equalToConstant: 100),
            loadingLabel.heightAnchor.constraint(equalToConstant: 24)
        ])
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
        loadingLabel.text = "Loading Banner..."
        Logger.info("BannerAdView: Making HTTP request to: \(url.absoluteString)")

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
    
    public func loadAdContent(_ htmlContent: String) {
        loadingLabel.isHidden = false
        if htmlContent.contains("document.write(") {
            clickURL = ClickURLExtractor.extract(from: htmlContent)
        }
        webView.loadHTMLString(AdmMarkupExtractor.htmlForWebView(htmlContent, style: .banner), baseURL: nil)
        loadingLabel.isHidden = true
        notifyLoaded()
    }

    private func failLoad(message: String) {
        failLoad(networkError: .unknown(NSError(domain: "BannerAdView", code: 0, userInfo: [NSLocalizedDescriptionKey: message])))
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
    
    
    
    public func attachToScreen(in viewController: UIViewController) {
        guard !isAttachedToScreen else { return }
        
        parentViewController = viewController
        isAttachedToScreen = true
        
        viewController.view.addSubview(self)
        translatesAutoresizingMaskIntoConstraints = false
        
        setupBannerConstraints(in: viewController.view)
        
        
        alpha = 0
        UIView.animate(withDuration: 0.3) {
            self.alpha = 1.0
        }
        
        Logger.info("BannerAdView: Attached to screen at \(bannerPosition)")
    }
    
    public func detachFromScreen() {
        guard isAttachedToScreen else { return }
        
        UIView.animate(withDuration: 0.3, animations: {
            self.alpha = 0
        }) { _ in
            self.removeFromSuperview()
            self.isAttachedToScreen = false
            self.parentViewController = nil
            
            
            BidscubeSDK.untrackBanner(self)
        }
        
        Logger.info("BannerAdView: Detached from screen")
    }
    
    private func setupBannerConstraints(in parentView: UIView) {
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: bannerWidth),
            heightAnchor.constraint(equalToConstant: bannerHeight)
        ])
        
        switch bannerPosition {
        case .header:
            NSLayoutConstraint.activate([
                topAnchor.constraint(equalTo: parentView.safeAreaLayoutGuide.topAnchor),
                centerXAnchor.constraint(equalTo: parentView.centerXAnchor)
            ])
        case .footer:
            NSLayoutConstraint.activate([
                bottomAnchor.constraint(equalTo: parentView.safeAreaLayoutGuide.bottomAnchor),
                centerXAnchor.constraint(equalTo: parentView.centerXAnchor)
            ])
        case .sidebar:
            NSLayoutConstraint.activate([
                trailingAnchor.constraint(equalTo: parentView.safeAreaLayoutGuide.trailingAnchor),
                centerYAnchor.constraint(equalTo: parentView.centerYAnchor)
            ])
        default:
            NSLayoutConstraint.activate([
                centerXAnchor.constraint(equalTo: parentView.centerXAnchor),
                centerYAnchor.constraint(equalTo: parentView.centerYAnchor)
            ])
        }
    }
    
    
    
    public func setBannerDimensions(width: CGFloat, height: CGFloat) {
        bannerWidth = width
        bannerHeight = height
        
        
        if isAttachedToScreen {
            removeFromSuperview()
            if let parentView = parentViewController?.view {
                attachToScreen(in: parentViewController!)
            }
        }
    }
    
    public func setBannerPosition(_ position: AdPosition) {
        bannerPosition = position
        
        
        if isAttachedToScreen {
            removeFromSuperview()
            if let parentView = parentViewController?.view {
                attachToScreen(in: parentViewController!)
            }
        }
    }
    
    public func setCornerRadius(_ radius: CGFloat) {
        cornerRadius = radius
        layer.cornerRadius = cornerRadius
    }

    @objc private func handleTap() {
        Logger.info("BannerAdView: Tap gesture detected")
        callback?.onAdClicked(placementId)
        if let clickURL = clickURL, let url = URL(string: clickURL) {
            Logger.info("BannerAdView: Opening extracted click URL: \(clickURL)")
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        } else {
            Logger.info("BannerAdView: No click URL available to open")
        }
    }
}



extension BannerAdView: WKNavigationDelegate {
    public func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        Logger.info("BannerAdView: Navigation request to: \(url.absoluteString)")
        Logger.debug("BannerAdView: Navigation type: \(navigationAction.navigationType.rawValue)")

        guard navigationAction.navigationType == .linkActivated else {
            Logger.debug("BannerAdView: Non-user navigation, allowing")
            decisionHandler(.allow)
            return
        }

        if url.absoluteString.contains("clck") || url.absoluteString.contains("click") {
            Logger.info("BannerAdView: Detected click tracking, triggering callback")
            callback?.onAdClicked(placementId)

            decisionHandler(.allow)
            return
        }

        if url.scheme?.hasPrefix("http") == true {
            Logger.info("BannerAdView: Opening external URL: \(url.absoluteString)")
            callback?.onAdClicked(placementId)
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
            return
        }

        decisionHandler(.allow)
    }
}



extension BannerAdView: UIGestureRecognizerDelegate {
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return true
    }
}
