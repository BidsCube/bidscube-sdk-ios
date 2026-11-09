import Foundation
import Testing
@testable import bidscubeSdk

struct NativeAdParserTests {

    private let nativeJSON = """
    {"native":{"ver":"1.1","assets":[{"id":2,"title":{"text":"Wall Cutter"}},{"id":6,"data":{"value":"$795.00"}},{"id":1,"data":{"value":"Install"}},{"id":4,"img":{"url":"https://example.com/main.jpg","w":320,"h":180}},{"id":3,"img":{"url":"https://example.com/icon.png","w":50,"h":50}}],"link":{"url":"https://example.com/click","clicktrackers":[]},"imptrackers":["https://example.com/imp"]}}
    """

    @Test func parsesDirectNativeJSON() {
        let result = NativeAdParser.parse(nativeJSON)
        #expect(result?.title == "Wall Cutter")
        #expect(result?.price == "$795.00")
        #expect(result?.cta == "Install")
        #expect(result?.mainImageURL == "https://example.com/main.jpg")
        #expect(result?.iconURL == "https://example.com/icon.png")
        #expect(result?.clickURL == "https://example.com/click")
        #expect(result?.impressionTrackers == ["https://example.com/imp"])
    }

    @Test func parsesOuterAdmEnvelope() {
        let envelope = """
        {"adm":"{\\"native\\":{\\"ver\\":\\"1.1\\",\\"assets\\":[{\\"id\\":2,\\"title\\":{\\"text\\":\\"From ADM\\"}}],\\"link\\":{\\"url\\":\\"https://example.com/x\\"},\\"imptrackers\\":[]}}","position":0}
        """
        let result = NativeAdParser.parse(envelope)
        #expect(result?.title == "From ADM")
        #expect(result?.clickURL == "https://example.com/x")
    }

    @Test func missingAssetsStillParsesLink() {
        let json = """
        {"native":{"ver":"1.1","assets":[],"link":{"url":"https://example.com/only-link"},"imptrackers":[]}}
        """
        let result = NativeAdParser.parse(json)
        #expect(result?.title == nil)
        #expect(result?.clickURL == "https://example.com/only-link")
        #expect(result?.impressionTrackers.isEmpty == true)
    }

    @Test func decodesEscapedAmpersand() {
        #expect(NativeAdParser.decodeEscapedString("https://x.com?a=1\\u0026b=2") == "https://x.com?a=1&b=2")
    }

    @Test func rejectsInvalidJSON() {
        #expect(NativeAdParser.parse("not-json") == nil)
        #expect(NativeAdParser.parse("{\"foo\":1}") == nil)
    }
}
