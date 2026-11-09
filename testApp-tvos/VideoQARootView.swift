import SwiftUI
import UIKit

struct VideoQARootView: View {
    @State private var selectedSample = QaBidrTestVideos.samples[0]
    @State private var lastEvent = "Interstitial: Skip after 15s. Rewarded: close asks to confirm — no reward if you leave."

    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 28) {
                Text("BidsCube TV QA")
                    .font(.largeTitle.weight(.bold))

                Text("Apple TV simulator · 4 publisher MP4s")
                    .font(.title3)
                    .foregroundStyle(.secondary)

                Text("Clip")
                    .font(.title2.weight(.semibold))

                ForEach(QaBidrTestVideos.samples) { sample in
                    Button(sample.label) {
                        selectedSample = sample
                    }
                    .foregroundStyle(selectedSample.id == sample.id ? Color.white : Color.secondary)
                }

                HStack(spacing: 24) {
                    Button("Interstitial · 15s skip") {
                        present(rewarded: false)
                    }

                    Button("Rewarded · close confirms no reward") {
                        present(rewarded: true)
                    }
                }

                Text(lastEvent)
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Spacer()
            }
            .padding(48)
        }
    }

    private func present(rewarded: Bool) {
        guard let url = URL(string: selectedSample.url) else {
            lastEvent = "Bad URL for \(selectedSample.label)"
            return
        }
        guard let host = topViewController() else {
            lastEvent = "No presenter"
            return
        }
        let format = rewarded ? "REWARDED" : "INTERSTITIAL"
        lastEvent = "Playing \(selectedSample.label) · \(format)"
        let player = QAVideoPlayerViewController(
            url: url,
            rewarded: rewarded,
            titleText: "\(selectedSample.label) · \(format)"
        ) { event in
            lastEvent = event
        }
        host.present(player, animated: true)
    }

    private func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let root = scenes
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController
        return root.map(walk)
    }

    private func walk(_ root: UIViewController) -> UIViewController {
        if let presented = root.presentedViewController {
            return walk(presented)
        }
        if let nav = root as? UINavigationController, let visible = nav.visibleViewController {
            return walk(visible)
        }
        return root
    }
}
