import Foundation
import Testing
@testable import bidscubeSdk

struct RewardedClosePromptTests {
    @Test func copyMatchesProductPolicy() {
        #expect(RewardedClosePrompt.title == "Leave video?")
        #expect(RewardedClosePrompt.message.contains("will not receive a reward"))
        #expect(RewardedClosePrompt.leave == "Leave")
        #expect(RewardedClosePrompt.stay == "Keep watching")
    }
}
