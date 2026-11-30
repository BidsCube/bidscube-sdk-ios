import UIKit
import Testing
@testable import bidscubeSdk

@MainActor
struct WebViewLifecycleTests {
    @Test func bannerAdViewReleasesAfterTeardown() async {
        weak var weakBanner: BannerAdView?
        autoreleasepool {
            let banner = BannerAdView(position: .header)
            weakBanner = banner
            banner.setPlacementInfo("test", callback: nil)
        }
        #expect(weakBanner == nil)
    }

    @Test func imageAdViewReleasesAfterTeardown() async {
        weak var weakImage: ImageAdView?
        autoreleasepool {
            let image = ImageAdView()
            weakImage = image
            image.setPlacementInfo("test", callback: nil)
        }
        #expect(weakImage == nil)
    }
}