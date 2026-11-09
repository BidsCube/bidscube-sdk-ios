import Foundation
import UIKit
import WebKit
import bidscubeSdk

/// QA matrix for banner WKWebView JS context (parity with Android `WebViewJsProbeQaActivity`).
final class WebViewJsProbeEngine: NSObject {

    enum LoadMode: String, CaseIterable, Identifiable {
        case sdkBannerView = "sdk_banner_view"
        case baseAdContent = "base_adcontent"
        case baseNil = "base_nil"
        case baseAboutBlank = "base_about_blank"
        case basePublisher = "base_publisher"
        case baseGoogle = "base_google"
        case dataURI = "data_uri"
        case navReferrer = "nav_referrer"

        var id: String { rawValue }

        var label: String {
            switch self {
            case .sdkBannerView:
                return "1) SDK BannerAdView (loadHTMLString baseURL: nil)"
            case .baseAdContent:
                return "2) Raw loadHTMLString base https://adcontent.local/"
            case .baseNil:
                return "3) Raw loadHTMLString baseURL: nil"
            case .baseAboutBlank:
                return "4) Raw loadHTMLString base about:blank"
            case .basePublisher:
                return "5) Raw base https://publisher.example/"
            case .baseGoogle:
                return "6) Raw base https://www.google.com/"
            case .dataURI:
                return "7) load(data:text/html;base64,...)"
            case .navReferrer:
                return "8) Navigation: referrer seed → banner HTML"
            }
        }
    }

    var onLog: ((String) -> Void)?

    private var activeWebView: WKWebView?
    private var activeBannerView: BannerAdView?
    private var webViewOwnsConsoleBridge = false
    private var matrixToken = 0
    private var navReferrerStep = 0
    private var pendingCreative: WebViewJsProbeFixtures.Case?
    private var pendingModeTag = "RAW"
    private var pendingOnProbed: (() -> Void)?
    private var pageProbeScheduled = false

    func clearBanner() {
        activeWebView?.stopLoading()
        activeWebView?.navigationDelegate = nil
        if webViewOwnsConsoleBridge {
            activeWebView?.configuration.userContentController.removeScriptMessageHandler(forName: "bidscubeProbeConsole")
        }
        activeWebView?.removeFromSuperview()
        activeWebView = nil
        webViewOwnsConsoleBridge = false
        activeBannerView?.removeFromSuperview()
        activeBannerView = nil
        navReferrerStep = 0
        pendingCreative = nil
        pendingOnProbed = nil
        pageProbeScheduled = false
    }

    func runProbe(
        creative: WebViewJsProbeFixtures.Case,
        mode: LoadMode,
        hostView: UIView,
        onProbed: (() -> Void)? = nil
    ) {
        clearBanner()
        log("———")
        log("TEST creative=\(creative.id)")
        log("MODE \(mode.label)")
        log("ADM length=\(creative.html.count)")

        switch mode {
        case .sdkBannerView:
            loadViaBannerAdView(creative: creative, hostView: hostView, onProbed: onProbed)
        case .baseAdContent:
            loadRaw(creative: creative, baseURL: URL(string: "https://adcontent.local/"), hostView: hostView, onProbed: onProbed)
        case .baseNil:
            loadRaw(creative: creative, baseURL: nil, hostView: hostView, onProbed: onProbed)
        case .baseAboutBlank:
            loadRaw(creative: creative, baseURL: URL(string: "about:blank"), hostView: hostView, onProbed: onProbed)
        case .basePublisher:
            loadRaw(creative: creative, baseURL: URL(string: "https://publisher.example/"), hostView: hostView, onProbed: onProbed)
        case .baseGoogle:
            loadRaw(creative: creative, baseURL: URL(string: "https://www.google.com/"), hostView: hostView, onProbed: onProbed)
        case .dataURI:
            loadDataURI(creative: creative, hostView: hostView, onProbed: onProbed)
        case .navReferrer:
            loadWithReferrerNavigation(creative: creative, hostView: hostView, onProbed: onProbed)
        }
    }

    func runMatrix(creatives: [WebViewJsProbeFixtures.Case], hostView: UIView) {
        matrixToken += 1
        let token = matrixToken
        var queue: [(WebViewJsProbeFixtures.Case, LoadMode)] = []
        creatives.forEach { creative in
            LoadMode.allCases.forEach { mode in
                queue.append((creative, mode))
            }
        }
        log("═══ MATRIX START (\(queue.count) runs) ═══")

        func next() {
            guard token == matrixToken else { return }
            guard !queue.isEmpty else {
                log("═══ MATRIX DONE ═══")
                return
            }
            let item = queue.removeFirst()
            runProbe(creative: item.0, mode: item.1, hostView: hostView) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                    next()
                }
            }
        }
        next()
    }

    func cancelMatrix() {
        matrixToken += 1
        clearBanner()
    }

    // MARK: - Load paths

    private func loadViaBannerAdView(
        creative: WebViewJsProbeFixtures.Case,
        hostView: UIView,
        onProbed: (() -> Void)?
    ) {
        let banner = BannerAdView(position: .unknown)
        banner.setBannerDimensions(width: max(hostView.bounds.width, 320), height: 180)
        banner.translatesAutoresizingMaskIntoConstraints = false
        hostView.addSubview(banner)
        NSLayoutConstraint.activate([
            banner.topAnchor.constraint(equalTo: hostView.topAnchor),
            banner.leadingAnchor.constraint(equalTo: hostView.leadingAnchor),
            banner.trailingAnchor.constraint(equalTo: hostView.trailingAnchor),
            banner.bottomAnchor.constraint(equalTo: hostView.bottomAnchor)
        ])
        activeBannerView = banner
        banner.loadAdContent(creative.html)

        let delays: [TimeInterval] = [0.2, 0.9, 1.8]
        for (index, delay) in delays.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, self.activeBannerView === banner else { return }
                guard let webView = self.findWebView(in: banner) else {
                    self.log("PROBE#\(index + 1) [SDK/\(creative.id)] WKWebView not found yet")
                    if index == delays.count - 1 { onProbed?() }
                    return
                }
                self.activeWebView = webView
                self.probeJS(webView: webView, caseId: creative.id, modeTag: "SDK", attempt: index + 1)
                if index == delays.count - 1 {
                    onProbed?()
                }
            }
        }
    }

    private func findWebView(in view: UIView) -> WKWebView? {
        if let webView = view as? WKWebView { return webView }
        for subview in view.subviews {
            if let webView = findWebView(in: subview) { return webView }
        }
        return nil
    }

    private func loadRaw(
        creative: WebViewJsProbeFixtures.Case,
        baseURL: URL?,
        hostView: UIView,
        onProbed: (() -> Void)?
    ) {
        pendingCreative = creative
        pendingModeTag = "RAW"
        pendingOnProbed = onProbed
        pageProbeScheduled = false
        navReferrerStep = -1

        let webView = makeWebView(hostView: hostView)
        webView.navigationDelegate = self
        webView.loadHTMLString(creative.html, baseURL: baseURL)
    }

    private func loadDataURI(
        creative: WebViewJsProbeFixtures.Case,
        hostView: UIView,
        onProbed: (() -> Void)?
    ) {
        pendingCreative = creative
        pendingModeTag = "DATA_URI"
        pendingOnProbed = onProbed
        pageProbeScheduled = false
        navReferrerStep = -1

        let webView = makeWebView(hostView: hostView)
        webView.navigationDelegate = self
        let encoded = Data(creative.html.utf8).base64EncodedString()
        if let url = URL(string: "data:text/html;charset=utf-8;base64,\(encoded)") {
            webView.load(URLRequest(url: url))
        } else {
            log("ERROR: failed to build data URI")
            onProbed?()
        }
    }

    private func loadWithReferrerNavigation(
        creative: WebViewJsProbeFixtures.Case,
        hostView: UIView,
        onProbed: (() -> Void)?
    ) {
        pendingCreative = creative
        pendingModeTag = "NAV_REFERRER"
        pendingOnProbed = onProbed
        pageProbeScheduled = false
        navReferrerStep = 0

        let webView = makeWebView(hostView: hostView)
        webView.navigationDelegate = self

        let seed = """
        <html><body>
        <p>referrer seed page</p>
        <script>console.log('[BidscubeProbe] seed href='+location.href+' referrer='+document.referrer);</script>
        </body></html>
        """
        webView.loadHTMLString(seed, baseURL: URL(string: "https://referrer.example/"))
    }

    private func makeWebView(hostView: UIView) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        attachConsoleBridge(to: configuration)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = true
        webView.translatesAutoresizingMaskIntoConstraints = false
        hostView.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: hostView.topAnchor),
            webView.leadingAnchor.constraint(equalTo: hostView.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: hostView.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: hostView.bottomAnchor)
        ])
        activeWebView = webView
        webViewOwnsConsoleBridge = true
        return webView
    }

    private func scheduleProbe(
        webView: WKWebView,
        creative: WebViewJsProbeFixtures.Case,
        modeTag: String,
        onProbed: (() -> Void)?
    ) {
        let delays: [TimeInterval] = [0.2, 0.9, 1.8]
        for (index, delay) in delays.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, self.activeWebView === webView else { return }
                self.probeJS(webView: webView, caseId: creative.id, modeTag: modeTag, attempt: index + 1)
                if index == delays.count - 1 {
                    onProbed?()
                }
            }
        }
    }

    private func probeJS(webView: WKWebView, caseId: String, modeTag: String, attempt: Int) {
        let script = """
        (function() {
          try {
            var href = String(window.location.href);
            var referrer = String(document.referrer);
            var hostname = String(window.location.hostname);
            var checkPixel = 'https://da-dsp.com/?t=check&u=' + encodeURIComponent(hostname);
            var imgs = document.images || [];
            var first = imgs.length ? imgs[0] : null;
            var imgInfo = first ? {
              src: String(first.currentSrc || first.src || ''),
              complete: !!first.complete,
              naturalWidth: first.naturalWidth|0,
              naturalHeight: first.naturalHeight|0
            } : null;
            console.log('[BidscubeProbe] document.referrer=' + referrer);
            console.log('[BidscubeProbe] window.location.href=' + href);
            console.log('[BidscubeProbe] hostname=' + hostname);
            console.log('[BidscubeProbe] checkPixel=' + checkPixel);
            return JSON.stringify({
              href: href,
              referrer: referrer,
              hostname: hostname,
              protocol: String(window.location.protocol),
              origin: String(window.location.origin),
              pathname: String(window.location.pathname),
              documentURL: String(document.URL),
              checkPixel: checkPixel,
              imgCount: imgs.length,
              firstImg: imgInfo
            });
          } catch (e) {
            return JSON.stringify({ error: String(e) });
          }
        })();
        """

        webView.evaluateJavaScript(script) { [weak self] result, error in
            if let error {
                self?.log("PROBE#\(attempt) [\(modeTag)/\(caseId)] ERROR \(error.localizedDescription)")
                return
            }
            let decoded: String
            if let json = result as? String {
                decoded = json
            } else {
                decoded = String(describing: result ?? "null")
            }
            self?.log("PROBE#\(attempt) [\(modeTag)/\(caseId)] \(decoded)")
        }
    }

    private func attachConsoleBridge(to configuration: WKWebViewConfiguration) {
        let controller = configuration.userContentController
        controller.add(self, name: "bidscubeProbeConsole")
        let bridge = """
        (function(){
          if (window.__bidscubeProbeConsole) return;
          window.__bidscubeProbeConsole = true;
          function relay(level, args){
            try {
              var msg = Array.prototype.slice.call(args).map(function(v){
                return typeof v === 'object' ? JSON.stringify(v) : String(v);
              }).join(' ');
              window.webkit.messageHandlers.bidscubeProbeConsole.postMessage(level + ': ' + msg);
            } catch (e) {}
          }
          ['log','warn','error'].forEach(function(level){
            var orig = console[level];
            console[level] = function(){
              relay(level, arguments);
              if (orig) orig.apply(console, arguments);
            };
          });
        })();
        """
        controller.addUserScript(WKUserScript(source: bridge, injectionTime: .atDocumentStart, forMainFrameOnly: true))
    }

    private func log(_ message: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        let line = "\(formatter.string(from: Date()))  \(message)"
        print("[WebViewJsProbeQa] \(message)")
        onLog?(line)
    }
}

extension WebViewJsProbeEngine: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        log("onPageFinished url=\(webView.url?.absoluteString ?? "(nil)")")

        if navReferrerStep == 0, let creative = pendingCreative {
            navReferrerStep = 1
            log("NAV step1 finished — loading banner HTML with base=publisher")
            webView.loadHTMLString(
                creative.html,
                baseURL: URL(string: "https://publisher.example/app/")
            )
            return
        }

        guard let creative = pendingCreative, !pageProbeScheduled else { return }
        pageProbeScheduled = true
        scheduleProbe(
            webView: webView,
            creative: creative,
            modeTag: pendingModeTag,
            onProbed: pendingOnProbed
        )
        pendingOnProbed = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        log("onFail url=\(webView.url?.absoluteString ?? "(nil)") error=\(error.localizedDescription)")
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        log("onFailProvisional url=\(webView.url?.absoluteString ?? "(nil)") error=\(error.localizedDescription)")
    }
}

extension WebViewJsProbeEngine: WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "bidscubeProbeConsole" else { return }
        let body = String(describing: message.body)
        if body.contains("BidscubeProbe") || body.contains("referrer") || body.contains("location") {
            log("console: \(body)")
        }
    }
}
