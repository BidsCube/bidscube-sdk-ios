import UIKit
import bidscubeSdk

struct NativeAdData: Codable {
    let native: NativeAdContent
}

struct NativeAdContent: Codable {
    let ver: String
    let assets: [NativeAdAsset]
    let link: NativeAdLink
    let imptrackers: [String]
}

struct NativeAdAsset: Codable {
    let id: Int
    let title: NativeAdTitle?
    let data: NativeAdDataValue?
    let img: NativeAdImage?
}

struct NativeAdTitle: Codable {
    let text: String
}

struct NativeAdDataValue: Codable {
    let value: String
}

struct NativeAdImage: Codable {
    let url: String
    let w: Int
    let h: Int
}

struct NativeAdLink: Codable {
    let url: String
    let clicktrackers: [String]
}

/// Layout modes for NativeAdView to adapt to different banner positions and sizes
public enum NativeAdLayoutMode {
    /// Full layout with all elements (title, price, image, icon, button)
    case full
    /// Compact layout with title, price, image, and button (no icon)
    case compact
    /// Minimal layout with only title, image, and button (no price or icon)
    case minimal
    /// Banner layout - horizontal with very small image, title, and button
    case banner
}

public final class NativeAdView: UIView {
    private let titleLabel = UILabel()
    private let priceLabel = UILabel()
    private let ctaButton = UIButton(type: .system)
    private let adImageView = UIImageView()
    private let iconImageView = UIImageView()
    private let loadingLabel = UILabel()
    private var clickURL: String?
    private var placementId: String = ""
    private weak var callback: AdCallback?
    private var currentLayoutMode: NativeAdLayoutMode = .full
    private var activeConstraints: [NSLayoutConstraint] = []
    private var impressionTrackerURLs: [URL] = []
    private var isNativeContentLoaded = false
    private var hasFiredImpressionTrackers = false

    public override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        backgroundColor = .white
        layer.borderWidth = 1
        layer.borderColor = UIColor.lightGray.cgColor

        loadingLabel.text = "Loading Native Ad..."
        loadingLabel.textAlignment = .center
        loadingLabel.textColor = .white
        loadingLabel.backgroundColor = .black.withAlphaComponent(0.7)
        loadingLabel.layer.cornerRadius = 4
        loadingLabel.clipsToBounds = true
        loadingLabel.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.text = "Bidscube Native Ad"
        titleLabel.textAlignment = .left
        titleLabel.numberOfLines = 2
        titleLabel.font = UIFont.boldSystemFont(ofSize: 16)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        priceLabel.text = ""
        priceLabel.textAlignment = .left
        priceLabel.font = UIFont.systemFont(ofSize: 14)
        priceLabel.textColor = .systemGreen
        priceLabel.translatesAutoresizingMaskIntoConstraints = false

        adImageView.contentMode = .scaleAspectFill
        adImageView.clipsToBounds = true
        adImageView.backgroundColor = .lightGray
        adImageView.layer.cornerRadius = 4
        adImageView.translatesAutoresizingMaskIntoConstraints = false
        
        let placeholderImage = UIImage(systemName: "photo") ?? UIImage()
        adImageView.image = placeholderImage
        adImageView.tintColor = .gray
        
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.clipsToBounds = true
        iconImageView.backgroundColor = .clear
        iconImageView.layer.cornerRadius = 2
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.isHidden = true 

        ctaButton.setTitle("Install Now", for: .normal)
        ctaButton.backgroundColor = .systemBlue
        ctaButton.setTitleColor(.white, for: .normal)
        ctaButton.layer.cornerRadius = 6
        ctaButton.contentEdgeInsets = UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16)
        ctaButton.translatesAutoresizingMaskIntoConstraints = false
        ctaButton.addTarget(self, action: #selector(ctaButtonTapped), for: .touchUpInside)

        addSubview(adImageView)
        addSubview(iconImageView)
        addSubview(titleLabel)
        addSubview(priceLabel)
        addSubview(ctaButton)
        addSubview(loadingLabel)
        
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(adTapped))
        addGestureRecognizer(tapGesture)
        isUserInteractionEnabled = true

        setupLayoutForMode(.full)
    }

    public func setPlacementInfo(_ placementId: String, callback: AdCallback?) {
        self.placementId = placementId
        self.callback = callback
    }
    
    public func testWithExampleResponse() {
        let exampleResponse = """
        {
            "adm": "{\\"native\\":{\\"ver\\":\\"1.1\\",\\"assets\\":[{\\"id\\":2,\\"title\\":{\\"text\\":\\"High Performance Wall Cutter Concrete Cutter Semi-Automatic Wall Cutter\\"}},{\\"id\\":6,\\"data\\":{\\"value\\":\\"$795.00\\"}},{\\"id\\":1,\\"data\\":{\\"value\\":\\"source now\\"}},{\\"id\\":4,\\"img\\":{\\"url\\":\\"https:
            "position": 0
        }
        """
        
        Logger.info("NativeAdView: Testing with example response")
        loadNativeAdContent(exampleResponse)
    }
    
    public func testWithDirectAdm() {
        let directAdm = """
        {"native":{"ver":"1.1","assets":[{"id":2,"title":{"text":"High Performance Wall Cutter Concrete Cutter Semi-Automatic Wall Cutter"}},{"id":6,"data":{"value":"$795.00"}},{"id":1,"data":{"value":"source now"}},{"id":4,"img":{"url":"https:
        """
        
        Logger.info("NativeAdView: Testing with direct ADM (Android-style)")
        loadNativeAdContent(directAdm)
    }
    
    public func testWithDirectNativeAdJSON() {
        let directNativeAdJSON = """
        {"native":{"ver":"1.1","assets":[{"id":2,"title":{"text":"High Performance Wall Cutter Concrete Cutter Semi-Automatic Wall Cutter"}},{"id":6,"data":{"value":"$795.00"}},{"id":1,"data":{"value":"source now"}},{"id":4,"img":{"url":"https:
        """
        
        Logger.info("NativeAdView: Testing with direct native ad JSON")
        loadNativeAdContent(directNativeAdJSON)
    }
    
    public func loadNativeAdContent(_ jsonString: String) {
        Logger.info("NativeAdView: Loading native ad content from JSON string")
        loadingLabel.isHidden = false

        guard let parsed = NativeAdParser.parse(jsonString) else {
            failLoad(message: "Error loading ad", code: Constants.ErrorCodes.parsingError)
            return
        }

        applyParsedNativeAd(parsed)
    }

    private func applyParsedNativeAd(_ parsed: NativeAdParseResult) {
        if let title = parsed.title {
            titleLabel.text = title
        }
        if let price = parsed.price {
            priceLabel.text = price
        }
        if let cta = parsed.cta {
            ctaButton.setTitle(cta, for: .normal)
        }
        clickURL = parsed.clickURL
        impressionTrackerURLs = parsed.impressionTrackers.compactMap { URL(string: $0) }

        if let mainImageURL = parsed.mainImageURL {
            loadImage(from: mainImageURL, into: adImageView)
        }
        if let iconURL = parsed.iconURL {
            loadImage(from: iconURL, into: iconImageView)
            iconImageView.isHidden = false
        }

        isNativeContentLoaded = true
        fireImpressionTrackersIfNeeded()
        loadingLabel.isHidden = true
        callback?.onAdLoaded(placementId)
        callback?.onAdDisplayed(placementId)
    }

    private func failLoad(message: String, code: Int = Constants.ErrorCodes.networkError) {
        loadingLabel.text = message
        callback?.onAdFailed(placementId, errorCode: code, errorMessage: message)
    }

    private func resetImpressionTrackingState() {
        impressionTrackerURLs.removeAll()
        isNativeContentLoaded = false
        hasFiredImpressionTrackers = false
    }

    private func fireImpressionTrackersIfNeeded() {
        guard !hasFiredImpressionTrackers else { return }
        guard isNativeContentLoaded else { return }
        guard window != nil else { return }

        hasFiredImpressionTrackers = true

        guard !impressionTrackerURLs.isEmpty else {
            Logger.info("NativeAdView: No impression trackers to fire")
            return
        }

        Logger.info("NativeAdView: Firing \(impressionTrackerURLs.count) impression trackers")
        for trackerURL in impressionTrackerURLs {
            SDKServices.httpClient.get(url: trackerURL) { result in
                switch result {
                case .success:
                    Logger.info("NativeAdView: Impression tracker fired: \(trackerURL.absoluteString)")
                case .failure(let error):
                    Logger.error("NativeAdView: Impression tracker failed: \(trackerURL.absoluteString), error: \(error.localizedDescription)")
                }
            }
        }
    }

    public func loadNativeAdFromURL(_ url: URL) {
        resetImpressionTrackingState()
        loadingLabel.isHidden = false
        loadingLabel.text = "Loading Native Ad..."
        Logger.info("NativeAdView: Making HTTP request to: \(url.absoluteString)")

        SDKServices.httpClient.get(url: url) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let data):
                guard let envelope = AdResponseEnvelope.parse(data: data) else {
                    self.failLoad(message: "Error: Invalid response", code: Constants.ErrorCodes.invalidResponse)
                    return
                }
                envelope.applySideEffects()
                self.loadNativeAdContent(envelope.rawBody)
            case .failure(let error):
                self.failLoad(message: "Error: \(error.localizedDescription)")
            }
        }
    }

    private func loadImage(from urlString: String, into imageView: UIImageView) {
        let decodedUrlString = NativeAdParser.decodeEscapedString(urlString)
        Logger.info("NativeAdView: Loading image from URL: \(decodedUrlString)")

        guard let url = URL(string: decodedUrlString) else {
            Logger.error("NativeAdView: Invalid image URL after decoding: \(decodedUrlString)")
            imageView.backgroundColor = .systemRed
            return
        }

        URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
            DispatchQueue.main.async {
                guard self != nil else { return }

                if let error {
                    Logger.error("NativeAdView: Image download error: \(error.localizedDescription)")
                    imageView.backgroundColor = .systemRed
                    return
                }

                guard let data, !data.isEmpty, let image = UIImage(data: data) else {
                    Logger.error("NativeAdView: Failed to create UIImage from data")
                    imageView.backgroundColor = .systemRed
                    return
                }

                imageView.image = image
                imageView.backgroundColor = .clear
            }
        }.resume()
    }

    public func setCTAText(_ text: String) {
        ctaButton.setTitle(text, for: .normal)
    }

    public func setCustomStyle(_ background: UIColor, _ textColor: UIColor, _ accent: UIColor) {
        backgroundColor = background
        titleLabel.textColor = textColor
        ctaButton.backgroundColor = accent
    }

    public func setCTAButton(_ title: String, _ background: UIColor, _ textColor: UIColor) {
        ctaButton.setTitle(title, for: .normal)
        ctaButton.backgroundColor = background
        ctaButton.setTitleColor(textColor, for: .normal)
        ctaButton.layer.cornerRadius = 6
        ctaButton.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
    }
    
    public override func layoutSubviews() {
        super.layoutSubviews()
        
        // Ensure loading label is always on top when visible
        if !loadingLabel.isHidden {
            bringSubviewToFront(loadingLabel)
        }
        
        // Auto-adjust layout based on current size
        setLayoutModeForSize(bounds.size)
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        fireImpressionTrackersIfNeeded()
    }
    
    /// Sets the layout mode for the native ad view
    /// - Parameter mode: The layout mode to use (.full, .compact, .minimal, .banner)
    public func setLayoutMode(_ mode: NativeAdLayoutMode) {
        currentLayoutMode = mode
        setupLayoutForMode(mode)
    }
    
    /// Gets the current layout mode
    /// - Returns: The current layout mode
    public func getCurrentLayoutMode() -> NativeAdLayoutMode {
        return currentLayoutMode
    }
    
    private func setupLayoutForMode(_ mode: NativeAdLayoutMode) {
        // Deactivate current constraints
        NSLayoutConstraint.deactivate(activeConstraints)
        activeConstraints.removeAll()
        
        // Hide/show elements based on mode
        switch mode {
        case .full:
            setupFullLayout()
        case .compact:
            setupCompactLayout()
        case .minimal:
            setupMinimalLayout()
        case .banner:
            setupBannerLayout()
        }
    }
    
    private func setupFullLayout() {
        // Show all elements
        iconImageView.isHidden = false
        priceLabel.isHidden = false
        
        // Full layout with all elements
        activeConstraints = [
            // Ad image view constraints
            adImageView.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            adImageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            adImageView.widthAnchor.constraint(equalToConstant: 80),
            adImageView.heightAnchor.constraint(equalToConstant: 80),
            
            // Icon image view constraints
            iconImageView.topAnchor.constraint(equalTo: adImageView.bottomAnchor, constant: 4),
            iconImageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            iconImageView.widthAnchor.constraint(equalToConstant: 20),
            iconImageView.heightAnchor.constraint(equalToConstant: 20),

            // Title label constraints
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            titleLabel.leadingAnchor.constraint(equalTo: adImageView.trailingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),

            // Price label constraints
            priceLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            priceLabel.leadingAnchor.constraint(equalTo: adImageView.trailingAnchor, constant: 8),
            priceLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),

            // CTA button constraints
            ctaButton.topAnchor.constraint(equalTo: priceLabel.bottomAnchor, constant: 8),
            ctaButton.leadingAnchor.constraint(equalTo: adImageView.trailingAnchor, constant: 8),
            ctaButton.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -8),
            ctaButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 80),

            // Loading label constraints - overlay on top of everything
            loadingLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            loadingLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            loadingLabel.widthAnchor.constraint(equalToConstant: 150),
            loadingLabel.heightAnchor.constraint(equalToConstant: 30)
        ]
        
        // Set fonts
        titleLabel.font = UIFont.boldSystemFont(ofSize: 16)
        priceLabel.font = UIFont.systemFont(ofSize: 14)
        
        NSLayoutConstraint.activate(activeConstraints)
    }
    
    private func setupCompactLayout() {
        // Hide icon, keep price
        iconImageView.isHidden = true
        priceLabel.isHidden = false
        
        activeConstraints = [
            // Ad image view constraints - smaller
            adImageView.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            adImageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            adImageView.widthAnchor.constraint(equalToConstant: 60),
            adImageView.heightAnchor.constraint(equalToConstant: 60),

            // Title label constraints
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            titleLabel.leadingAnchor.constraint(equalTo: adImageView.trailingAnchor, constant: 6),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),

            // Price label constraints
            priceLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            priceLabel.leadingAnchor.constraint(equalTo: adImageView.trailingAnchor, constant: 6),
            priceLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),

            // CTA button constraints
            ctaButton.topAnchor.constraint(equalTo: priceLabel.bottomAnchor, constant: 4),
            ctaButton.leadingAnchor.constraint(equalTo: adImageView.trailingAnchor, constant: 6),
            ctaButton.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -6),
            ctaButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 60),

            // Loading label constraints
            loadingLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            loadingLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            loadingLabel.widthAnchor.constraint(equalToConstant: 120),
            loadingLabel.heightAnchor.constraint(equalToConstant: 25)
        ]
        
        // Set fonts
        titleLabel.font = UIFont.boldSystemFont(ofSize: 14)
        priceLabel.font = UIFont.systemFont(ofSize: 12)
        
        NSLayoutConstraint.activate(activeConstraints)
    }
    
    private func setupMinimalLayout() {
        // Hide icon and price, keep only title, image, and button
        iconImageView.isHidden = true
        priceLabel.isHidden = true
        
        activeConstraints = [
            // Ad image view constraints - smaller
            adImageView.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            adImageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            adImageView.widthAnchor.constraint(equalToConstant: 50),
            adImageView.heightAnchor.constraint(equalToConstant: 50),

            // Title label constraints
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            titleLabel.leadingAnchor.constraint(equalTo: adImageView.trailingAnchor, constant: 4),
            titleLabel.trailingAnchor.constraint(equalTo: ctaButton.leadingAnchor, constant: -4),

            // CTA button constraints
            ctaButton.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            ctaButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            ctaButton.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -4),
            ctaButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 50),

            // Loading label constraints
            loadingLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            loadingLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            loadingLabel.widthAnchor.constraint(equalToConstant: 100),
            loadingLabel.heightAnchor.constraint(equalToConstant: 20)
        ]
        
        // Set fonts
        titleLabel.font = UIFont.boldSystemFont(ofSize: 12)
        
        NSLayoutConstraint.activate(activeConstraints)
    }
    
    private func setupBannerLayout() {
        // Banner layout - horizontal with minimal elements
        iconImageView.isHidden = true
        priceLabel.isHidden = true
        
        activeConstraints = [
            // Ad image view constraints - very small
            adImageView.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            adImageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            adImageView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            adImageView.widthAnchor.constraint(equalToConstant: 40),

            // Title label constraints
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            titleLabel.leadingAnchor.constraint(equalTo: adImageView.trailingAnchor, constant: 4),
            titleLabel.trailingAnchor.constraint(equalTo: ctaButton.leadingAnchor, constant: -4),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),

            // CTA button constraints
            ctaButton.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            ctaButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            ctaButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            ctaButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 40),

            // Loading label constraints
            loadingLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            loadingLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            loadingLabel.widthAnchor.constraint(equalToConstant: 80),
            loadingLabel.heightAnchor.constraint(equalToConstant: 20)
        ]
        
        // Set fonts
        titleLabel.font = UIFont.boldSystemFont(ofSize: 10)
        
        NSLayoutConstraint.activate(activeConstraints)
    }
    
    public func updateLayoutForFullScreen() {
        setLayoutMode(.full)
    }
    
    /// Automatically sets the layout mode based on the ad position
    /// - Parameter position: The ad position (header/footer -> banner, sidebar -> minimal, etc.)
    public func setLayoutModeForPosition(_ position: AdPosition) {
        switch position {
        case .fullScreen:
            setLayoutMode(.full)
        case .header, .footer:
            setLayoutMode(.banner)
        case .sidebar:
            setLayoutMode(.minimal)
        case .aboveTheFold, .belowTheFold:
            setLayoutMode(.compact)
        case .dependOnScreenSize:
            // Use compact as default for dynamic sizing
            setLayoutMode(.compact)
        case .unknown:
            setLayoutMode(.full)
        }
    }
    
    /// Automatically sets the layout mode based on the available size
    /// - Parameter size: The available size for the ad view
    public func setLayoutModeForSize(_ size: CGSize) {
        let width = size.width
        let height = size.height
        
        // Determine layout based on size
        if height < 50 {
            // Very short height - banner mode
            setLayoutMode(.banner)
        } else if height < 80 {
            // Short height - minimal mode
            setLayoutMode(.minimal)
        } else if height < 120 {
            // Medium height - compact mode
            setLayoutMode(.compact)
        } else {
            // Tall enough - full mode
            setLayoutMode(.full)
        }
    }
    
    @objc private func ctaButtonTapped() {
        Logger.info("NativeAdView: CTA button tapped for placement: \(placementId)")
        handleAdClick()
    }

    @objc private func adTapped() {
        Logger.info("NativeAdView: Ad tapped for placement: \(placementId)")
        handleAdClick()
    }

    private func handleAdClick() {
        callback?.onAdClicked(placementId)

        if let clickURL = clickURL, let url = URL(string: clickURL) {
            Logger.info("NativeAdView: Opening URL in browser: \(clickURL)")
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        } else {
            Logger.info("NativeAdView: No click URL available")
        }
    }
}


