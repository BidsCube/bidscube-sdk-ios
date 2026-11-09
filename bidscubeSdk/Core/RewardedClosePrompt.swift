import UIKit

/// Rewarded early-exit copy and presentation. Leave forfeits `onUserRewarded`.
enum RewardedClosePrompt {
    static let title = "Leave video?"
    static let message = "If you leave now, you will not receive a reward."
    static let leave = "Leave"
    static let stay = "Keep watching"

    static func present(
        from viewController: UIViewController,
        onLeave: @escaping () -> Void,
        onStay: @escaping () -> Void
    ) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: leave, style: .destructive) { _ in
            onLeave()
        })
        let stayAction = UIAlertAction(title: stay, style: .cancel) { _ in
            onStay()
        }
        alert.addAction(stayAction)
        alert.preferredAction = stayAction
        viewController.present(alert, animated: true)
    }
}
