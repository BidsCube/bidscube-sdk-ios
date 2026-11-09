import Foundation
import Testing
@testable import bidscubeSdk

struct URLBuilderTests {

    @Test func customBaseAndPlacement() {
        let url = URLBuilder.buildAdRequestURL(
            base: "https://example.test/sdk",
            placementId: "20212",
            adType: .image,
            position: .unknown,
            timeoutMs: 1000,
            debug: false,
            includeSKAdNetworks: false
        )
        #expect(url?.host == "example.test")
        #expect(url?.path == "/sdk")
        let items = queryItems(url)
        #expect(items["placementId"] == "20212")
        #expect(items["c"] == Constants.AdTypes.image)
        #expect(items["user_id"] == nil)
    }

    @Test func includesUserId() {
        let url = URLBuilder.buildAdRequestURL(
            base: "https://example.test/sdk",
            placementId: "20214",
            adType: .native,
            position: .unknown,
            timeoutMs: 1000,
            debug: false,
            includeSKAdNetworks: false,
            userId: "user-99"
        )
        let items = queryItems(url)
        #expect(items["user_id"] == "user-99")
        #expect(items["c"] == Constants.AdTypes.native)
    }

    @Test func omitsBlankUserId() {
        let url = URLBuilder.buildAdRequestURL(
            base: "https://example.test/sdk",
            placementId: "p1",
            adType: .native,
            position: .unknown,
            timeoutMs: 1000,
            debug: false,
            includeSKAdNetworks: false,
            userId: "   "
        )
        #expect(queryItems(url)["user_id"] == nil)
    }

    private func queryItems(_ url: URL?) -> [String: String] {
        guard let url,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = components.queryItems else {
            return [:]
        }
        var map: [String: String] = [:]
        for item in items {
            map[item.name] = item.value
        }
        return map
    }
}

struct NetworkErrorTests {

    @Test func mapsURLErrorCodes() {
        let timeout = NetworkError.from(error: URLError(.timedOut))
        #expect(timeout.errorCode == Constants.ErrorCodes.timeoutError)

        let offline = NetworkError.from(error: URLError(.notConnectedToInternet))
        #expect(offline.errorCode == Constants.ErrorCodes.networkError)

        let unknown = NetworkError.from(error: URLError(.badURL))
        #expect(unknown.errorCode == Constants.ErrorCodes.networkError)
    }
}
