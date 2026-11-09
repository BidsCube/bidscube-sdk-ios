import Foundation

enum ClickURLExtractor {
    static func extract(from htmlContent: String) -> String? {
        let patterns = [
            #"https?://[^\s"']+"#,
            #"curl=([^&\s"']+)"#
        ]

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { continue }
            let range = NSRange(location: 0, length: htmlContent.utf16.count)
            guard let match = regex.firstMatch(in: htmlContent, options: [], range: range) else { continue }

            let matchRange = match.numberOfRanges > 1 && match.range(at: 1).location != NSNotFound
                ? match.range(at: 1)
                : match.range
            guard let swiftRange = Range(matchRange, in: htmlContent) else { continue }
            let extractedURL = String(htmlContent[swiftRange])
            if let decodedURL = extractedURL.removingPercentEncoding {
                return decodedURL
            }
        }

        return nil
    }
}
