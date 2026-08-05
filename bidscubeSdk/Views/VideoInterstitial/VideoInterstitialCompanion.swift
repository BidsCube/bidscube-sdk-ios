import Foundation

public enum VideoInterstitialCompanion: Equatable {
    case html(String)
    case iframe(URL)
    case staticImage(URL)

    public var isInteractive: Bool {
        switch self {
        case .html, .iframe:
            return true
        case .staticImage:
            return false
        }
    }

    public var staticImageURL: URL? {
        if case .staticImage(let url) = self { return url }
        return nil
    }
}
