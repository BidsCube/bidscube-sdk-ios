import Foundation

enum CompanionTrackingService {
    static func fire(urls: [URL]) {
        for url in urls {
            URLSession.shared.dataTask(with: url).resume()
        }
    }
}
