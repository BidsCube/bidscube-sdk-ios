import Foundation
import UIKit
import WebKit
import bidscubeSdk

/// Measures `location` / `referrer` on current SDK load paths (BannerAdView, video end-card HTML, NativeAdView).
final class SdkLocationProbeRunner: NSObject {

    struct ProbeValues: Equatable {
        let href: String
        let origin: String
        let hostname: String
        let referrer: String
        let protocolValue: String
        let localStorage: String
        let sessionStorage: String
        let cookieWritable: String
        let checkPixel: String
    }

    enum Format: String {
        case banner
        case videoCompanion
        case native
    }

    var onLog: ((String) -> Void)?

    private var hostView: UIView?
    private var activeBanner: BannerAdView?
    private var activeWebView: WKWebView?
    private var loadingObservation: NSKeyValueObservation?
    private var pendingCompletion: ((ProbeValues?) -> Void)?
    private var probeFinished = false
    private var runToken = 0

    static let probeScript = """
    (function(){
      function storageProbe(kind){
        try{
          var s=window[kind];
          if(!s) return 'unavailable';
          var k='__bc_probe_'+kind;
          s.setItem(k,'1');
          var ok=s.getItem(k)==='1';
          s.removeItem(k);
          return ok?'writable':'unavailable';
        }catch(e){ return 'blocked:'+String(e&&e.name?e.name:e); }
      }
      function cookieProbe(){
        try{
          var k='__bc_probe_cookie';
          document.cookie=k+'=1; path=/';
          var ok=document.cookie.indexOf(k+'=')!==-1;
          document.cookie=k+'=; expires=Thu, 01 Jan 1970 00:00:00 GMT; path=/';
          return ok?'true':'false';
        }catch(e){ return 'blocked:'+String(e&&e.name?e.name:e); }
      }
      var originVal='';
      try{ originVal=String(location.origin); }catch(e){ originVal='error:'+String(e&&e.name?e.name:e); }
      return JSON.stringify({
        href: String(location.href),
        origin: originVal,
        hostname: String(location.hostname),
        protocol: String(location.protocol),
        referrer: String(document.referrer),
        localStorage: storageProbe('localStorage'),
        sessionStorage: storageProbe('sessionStorage'),
        cookieWritable: cookieProbe(),
        checkPixel: 'https://da-dsp.com/?t=check&u=' + encodeURIComponent(location.hostname)
      });
    })();
    """

    func runSdkPathReport(hostView: UIView, completion: @escaping (String) -> Void) {
        runToken += 1
        let token = runToken
        cleanup()

        log("═══ SDK PATH LOCATION PROBE START ═══")

        probeBanner(hostView: hostView) { [weak self] banner in
            guard let self, token == self.runToken else { return }
            self.probeVideoCompanion(hostView: hostView) { [weak self] video in
                guard let self, token == self.runToken else { return }
                let nativeNote = self.probeNative(hostView: hostView)
                let report = self.formatReport(banner: banner, video: video, nativeNote: nativeNote)
                self.log(report)
                self.log("═══ SDK PATH LOCATION PROBE DONE ═══")
                self.writeReportToDocuments(report)
                self.cleanup()
                completion(report)
            }
        }
    }

    func cancel() {
        runToken += 1
        cleanup()
    }

    // MARK: - Banner (BannerAdView → loadHTMLString baseURL: nil)

    private func probeBanner(hostView: UIView, completion: @escaping (ProbeValues?) -> Void) {
        log("——— BANNER (BannerAdView, baseURL: nil) ———")
        let banner = BannerAdView(position: .unknown)
        banner.setBannerDimensions(width: max(hostView.bounds.width, 320), height: 50)
        banner.translatesAutoresizingMaskIntoConstraints = false
        hostView.addSubview(banner)
        NSLayoutConstraint.activate([
            banner.topAnchor.constraint(equalTo: hostView.topAnchor),
            banner.leadingAnchor.constraint(equalTo: hostView.leadingAnchor),
            banner.trailingAnchor.constraint(equalTo: hostView.trailingAnchor),
            banner.heightAnchor.constraint(equalToConstant: 50)
        ])
        activeBanner = banner

        banner.loadAdContent(WebViewJsProbeFixtures.dspWrapperWithLocationCheck.html)

        waitForWebView(in: banner, hostView: hostView, label: "BANNER", completion: completion)
    }

    // MARK: - Video companion (VideoInterstitialEndCardView path)

    private func probeVideoCompanion(hostView: UIView, completion: @escaping (ProbeValues?) -> Void) {
        log("——— VIDEO COMPANION (loadHTMLString html, baseURL: nil) ———")
        let configuration = WKWebViewConfiguration()
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.isUserInteractionEnabled = true
        webView.navigationDelegate = self
        hostView.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: hostView.topAnchor, constant: 60),
            webView.leadingAnchor.constraint(equalTo: hostView.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: hostView.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: hostView.bottomAnchor)
        ])
        activeWebView = webView
        pendingCompletion = completion
        webView.loadHTMLString(SdkLocationProbeFixtures.videoCompanionHTML, baseURL: nil)
    }

    // MARK: - Native (UIKit — no WKWebView)

    private func probeNative(hostView: UIView) -> String {
        log("——— NATIVE (NativeAdView, UIKit) ———")
        let native = NativeAdView()
        native.translatesAutoresizingMaskIntoConstraints = false
        hostView.addSubview(native)
        NSLayoutConstraint.activate([
            native.topAnchor.constraint(equalTo: hostView.topAnchor),
            native.leadingAnchor.constraint(equalTo: hostView.leadingAnchor),
            native.trailingAnchor.constraint(equalTo: hostView.trailingAnchor),
            native.heightAnchor.constraint(equalToConstant: 120)
        ])
        native.loadNativeAdContent(SdkLocationProbeFixtures.nativeAdJSON)

        let webViews = findAllWebViews(in: native)
        log("NATIVE WKWebView count=\(webViews.count)")
        if webViews.isEmpty {
            return "немає WebView — window.location / document.referrer недоступні"
        }
        return "UNEXPECTED: знайдено WKWebView (\(webViews.count)) — потрібна перевірка"
    }

    // MARK: - Helpers

    private func waitForWebView(
        in root: UIView,
        hostView: UIView,
        label: String,
        completion: @escaping (ProbeValues?) -> Void
    ) {
        func attempt(_ tryIndex: Int) {
            if let webView = findWebView(in: root) {
                observeLoadFinish(webView: webView, label: label, completion: completion)
                return
            }
            guard tryIndex < 20 else {
                log("\(label): WKWebView not found")
                completion(nil)
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                attempt(tryIndex + 1)
            }
        }
        attempt(0)
    }

    private func observeLoadFinish(
        webView: WKWebView,
        label: String,
        completion: @escaping (ProbeValues?) -> Void
    ) {
        activeWebView = webView
        probeFinished = false

        func finish(_ values: ProbeValues?) {
            guard !probeFinished else { return }
            probeFinished = true
            loadingObservation?.invalidate()
            loadingObservation = nil
            completion(values)
        }

        func runProbe() {
            evaluateProbe(webView: webView, label: label, completion: finish)
        }

        if !webView.isLoading {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                runProbe()
            }
            return
        }

        loadingObservation = webView.observe(\.isLoading, options: [.new]) { wv, _ in
            guard !wv.isLoading else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                runProbe()
            }
        }
    }

    private func evaluateProbe(
        webView: WKWebView,
        label: String,
        completion: @escaping (ProbeValues?) -> Void
    ) {
        webView.evaluateJavaScript(Self.probeScript) { [weak self] result, error in
            if let error {
                self?.log("\(label) PROBE ERROR: \(error.localizedDescription)")
                completion(nil)
                return
            }
            guard let json = result as? String,
                  let values = Self.parseProbeJSON(json) else {
                self?.log("\(label) PROBE invalid: \(String(describing: result))")
                completion(nil)
                return
            }
            self?.log("\(label) href=\(values.href) origin=\(values.origin) hostname=\(values.hostname) referrer=\(values.referrer)")
            self?.log("\(label) localStorage=\(values.localStorage) sessionStorage=\(values.sessionStorage) cookieWritable=\(values.cookieWritable)")
            self?.log("\(label) checkPixel=\(values.checkPixel)")
            completion(values)
        }
    }

    private static func parseProbeJSON(_ json: String) -> ProbeValues? {
        guard let data = json.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let href = object["href"] as? String,
              let origin = object["origin"] as? String,
              let hostname = object["hostname"] as? String,
              let referrer = object["referrer"] as? String,
              let protocolValue = object["protocol"] as? String,
              let localStorage = object["localStorage"] as? String,
              let sessionStorage = object["sessionStorage"] as? String,
              let cookieWritable = object["cookieWritable"] as? String,
              let checkPixel = object["checkPixel"] as? String else {
            return nil
        }
        return ProbeValues(
            href: href,
            origin: origin,
            hostname: hostname,
            referrer: referrer,
            protocolValue: protocolValue,
            localStorage: localStorage,
            sessionStorage: sessionStorage,
            cookieWritable: cookieWritable,
            checkPixel: checkPixel
        )
    }

    private func formatReport(banner: ProbeValues?, video: ProbeValues?, nativeNote: String) -> String {
        func q(_ s: String) -> String { s.isEmpty ? "\"\"" : s }
        func block(_ title: String, values: ProbeValues?) -> String {
            guard let values else {
                return """
                \(title):
                (probe failed)
                """
            }
            return """
            \(title):
            window.location.href = \(values.href)
            window.location.origin = \(q(values.origin))
            hostname = \(q(values.hostname))
            document.referrer = \(q(values.referrer))
            localStorage = \(values.localStorage)
            sessionStorage = \(values.sessionStorage)
            cookieWritable = \(values.cookieWritable)
            """
        }

        return """
        \(block("Баннер", values: banner))

        \(block("Video companion", values: video))

        Native:
        \(nativeNote)
        """
    }

    private func findWebView(in view: UIView) -> WKWebView? {
        if let webView = view as? WKWebView { return webView }
        for subview in view.subviews {
            if let webView = findWebView(in: subview) { return webView }
        }
        return nil
    }

    private func findAllWebViews(in view: UIView) -> [WKWebView] {
        var result: [WKWebView] = []
        if let webView = view as? WKWebView { result.append(webView) }
        for subview in view.subviews {
            result.append(contentsOf: findAllWebViews(in: subview))
        }
        return result
    }

    private func cleanup() {
        loadingObservation?.invalidate()
        loadingObservation = nil
        probeFinished = false
        pendingCompletion = nil
        activeWebView?.navigationDelegate = nil
        activeWebView?.removeFromSuperview()
        activeWebView = nil
        activeBanner?.removeFromSuperview()
        activeBanner = nil
    }

    private func log(_ message: String) {
        print("[SdkLocationProbe] \(message)")
        onLog?(message)
    }

    private func writeReportToDocuments(_ report: String) {
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return
        }
        let file = docs.appendingPathComponent("sdk_location_probe_report.txt")
        try? report.write(to: file, atomically: true, encoding: .utf8)
        print("[SdkLocationProbe] report written to \(file.path)")
    }
}

extension SdkLocationProbeRunner: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        log("VIDEO onPageFinished url=\(webView.url?.absoluteString ?? "(nil)")")
        guard activeWebView === webView, let completion = pendingCompletion else { return }
        pendingCompletion = nil
        evaluateProbe(webView: webView, label: "VIDEO") { values in
            completion(values)
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        log("VIDEO onFail: \(error.localizedDescription)")
        pendingCompletion?(nil)
        pendingCompletion = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        log("VIDEO onFailProvisional: \(error.localizedDescription)")
        pendingCompletion?(nil)
        pendingCompletion = nil
    }
}

enum SdkLocationProbeFixtures {

    private static let offlineImg =
        "data:image/svg+xml;charset=utf-8," +
        "%3Csvg%20xmlns%3D%27http%3A//www.w3.org/2000/svg%27%20width%3D%27320%27%20height%3D%27180%27%3E" +
        "%3Crect%20width%3D%27100%25%27%20height%3D%27100%25%27%20fill%3D%27%235C4B8A%27/%3E" +
        "%3Ctext%20x%3D%27160%27%20y%3D%2796%27%20fill%3D%27%23fff%27%20font-size%3D%2716%27%20" +
        "text-anchor%3D%27middle%27%20font-family%3D%27sans-serif%27%3EHTML%20Companion%3C/text%3E" +
        "%3C/svg%3E"

    /// VAST HTMLResource-style companion (offline assets only).
    static let videoCompanionHTML = """
    <html>
    <head><meta name="viewport" content="width=device-width, initial-scale=1.0"></head>
    <body style="margin:0;padding:0;background:#222;">
      <img src="\(offlineImg)" width="320" height="180" style="display:block;width:100%;height:auto;" alt="">
      <script>
      (function(){
        var hostname = window.location.hostname;
        console.log('[BidscubeProbe] companion hostname=' + hostname);
      })();
      </script>
    </body>
    </html>
    """

    static let nativeAdJSON = """
    {
      "native": {
        "ver": "1.1",
        "assets": [
          { "id": 2, "title": { "text": "SDK Path Native Probe" } },
          { "id": 6, "data": { "value": "FREE" } },
          { "id": 1, "data": { "value": "Install" } },
          {
            "id": 4,
            "img": {
              "url": "\(offlineImg)",
              "w": 320,
              "h": 180
            }
          }
        ],
        "link": { "url": "https://example.com/click", "clicktrackers": [] },
        "imptrackers": []
      }
    }
    """
}
