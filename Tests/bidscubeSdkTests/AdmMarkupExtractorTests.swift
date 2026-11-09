import Foundation
import Testing
@testable import bidscubeSdk

struct AdmMarkupExtractorTests {

    @Test func stripsDocumentWrite() {
        let raw = "document.write(<img src='x'>);"
        #expect(AdmMarkupExtractor.stripDocumentWrite(raw) == "<img src='x'>")
    }

    @Test func bannerWrapsOnlyWhenDocumentWritePresent() {
        let plain = "<html><body>hi</body></html>"
        #expect(AdmMarkupExtractor.htmlForWebView(plain, style: .banner) == plain)

        let wrapped = AdmMarkupExtractor.htmlForWebView("document.write(<div>ad</div>);", style: .banner)
        #expect(wrapped.contains("<!DOCTYPE html>"))
        #expect(wrapped.contains("<div>ad</div>"))
        #expect(!wrapped.contains("document.write"))
    }

    @Test func imageAlwaysWraps() {
        let html = AdmMarkupExtractor.htmlForWebView("<img src='x'>", style: .image)
        #expect(html.contains("<!DOCTYPE html>"))
        #expect(html.contains("<img src='x'>"))
    }

    @Test func envelopeExtractsAdmAndPosition() {
        let body = """
        {"adm":"<div>creative</div>","position":4}
        """
        let envelope = AdResponseEnvelope.parse(body: body)
        #expect(envelope.adm == "<div>creative</div>")
        #expect(envelope.position == .header)
        #expect(envelope.renderPayload == "<div>creative</div>")
    }

    @Test func envelopeFallsBackToRawBody() {
        let body = "<html>raw</html>"
        let envelope = AdResponseEnvelope.parse(body: body)
        #expect(envelope.adm == nil)
        #expect(envelope.renderPayload == body)
    }
}
