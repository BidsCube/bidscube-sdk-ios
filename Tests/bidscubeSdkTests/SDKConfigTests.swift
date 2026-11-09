import Foundation
import Testing
@testable import bidscubeSdk

struct SDKConfigTests {

    @Test func builderDefaults() {
        let config = SDKConfig.Builder().build()
        #expect(config.autoClose == false)
        #expect(config.defaultAdTimeoutMs == 30_000)
        #expect(config.userId == nil)
        #expect(config.enableLogging == true)
        #expect(config.baseURL == Constants.baseURL)
    }

    @Test func userIdTrimsAndRejectsEmpty() {
        #expect(SDKConfig.Builder().userId("  abc  ").build().userId == "abc")
        #expect(SDKConfig.Builder().userId("   ").build().userId == nil)
        #expect(SDKConfig.Builder().userId(nil).build().userId == nil)
    }
}
