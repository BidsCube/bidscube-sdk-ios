import SwiftUI
import bidscubeSdk

struct TestAppRootView: View {
    private let delegate = TestAdDelegate()
    @State private var selectedTab = {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-WebViewProbeAutoMatrix") || args.contains("-SdkLocationProbeReport") {
            return 1
        }
        return 0
    }()

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationView {
                VideoInterstitialTestView()
            }
            .tabItem {
                Label("Video Interstitial", systemImage: "play.rectangle.fill")
            }
            .tag(0)

            NavigationView {
                WebViewJsProbeTestView()
            }
            .tabItem {
                Label("WebView Probe", systemImage: "globe")
            }
            .tag(1)

            #if canImport(AppLovinSDK)
            NavigationView {
                MAXMediationTestView()
            }
            .tabItem {
                Label("MAX", systemImage: "square.grid.2x2")
            }
            .tag(2)
            #endif
        }
        .onAppear {
            if !BidscubeSDK.isInitialized() {
                let config = SDKConfig.Builder()
                    .enableLogging(true)
                    .enableDebugMode(true)
                    .userId("test-app-user-001")
                    .build()
                BidscubeSDK.initialize(config: config)
            }
            BidscubeSDK.requestConsentInfoUpdate(callback: delegate)
        }
    }
}
