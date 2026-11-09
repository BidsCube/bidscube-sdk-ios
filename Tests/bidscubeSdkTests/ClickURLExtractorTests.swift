import Foundation
import Testing
@testable import bidscubeSdk

struct ClickURLExtractorTests {

    @Test func extractsHttpsURL() {
        let html = #"<a href="https://example.com/land?x=1">click</a>"#
        #expect(ClickURLExtractor.extract(from: html) == "https://example.com/land?x=1")
    }

    @Test func extractsCurlQueryValue() {
        let html = "track?curl=https://advertiser.example/offer"
        #expect(ClickURLExtractor.extract(from: html) == "https://advertiser.example/offer")
    }

    @Test func returnsNilWhenNoURL() {
        #expect(ClickURLExtractor.extract(from: "<div>no link</div>") == nil)
    }
}
