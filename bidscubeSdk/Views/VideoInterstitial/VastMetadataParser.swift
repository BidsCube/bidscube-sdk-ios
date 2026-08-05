import Foundation

enum VastMetadataParser {

    static func parse(_ vastXml: String) -> VideoInterstitialMetadata {
        let trimmed = vastXml.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return VideoInterstitialMetadata()
        }

        let companionBlock = extractCompanionBlock(from: trimmed)
        let companion = companionBlock.flatMap { extractCompanion(from: $0) }
        let companionClick = companionBlock.flatMap { extractCompanionClickThrough(from: $0) }
        let companionClickTracking = companionBlock.map { extractCompanionClickTracking(from: $0) } ?? []
        let companionViewTracking = companionBlock.map { extractCompanionViewTracking(from: $0) } ?? []
        let videoClick = extractVideoClickThrough(from: trimmed)
        let parsedSkip = extractSkipOffsetSeconds(from: trimmed)

        let resolvedClickString = firstNonEmpty(companionClick, videoClick)
        let resolvedClickUrl = resolvedClickString.flatMap { URL(string: $0) } ?? VideoInterstitialDefaults.clickUrl
        let resolvedSkip = parsedSkip > 0 ? parsedSkip : VideoInterstitialDefaults.skipOffsetSeconds

        return VideoInterstitialMetadata(
            previewImageUrl: companion?.staticImageURL,
            clickUrl: resolvedClickUrl,
            skipOffsetSeconds: resolvedSkip,
            companion: companion,
            companionClickTrackingUrls: companionClickTracking,
            companionViewTrackingUrls: companionViewTracking
        )
    }

    static func extractCompanionBlock(from vastXml: String) -> String? {
        firstMatch(in: vastXml, pattern: "<Companion[^>]*>[\\s\\S]*?</Companion>", options: [.caseInsensitive])
    }

    static func extractCompanion(from companionBlock: String) -> VideoInterstitialCompanion? {
        if let html = firstMatch(
            in: companionBlock,
            pattern: "<HTMLResource[^>]*>([\\s\\S]*?)</HTMLResource>",
            options: [.caseInsensitive]
        ).map(cleanText), !html.isEmpty {
            return .html(html)
        }

        if let iframeString = firstMatch(
            in: companionBlock,
            pattern: "<IFrameResource[^>]*>([\\s\\S]*?)</IFrameResource>",
            options: [.caseInsensitive]
        ).map(cleanText),
           let iframeURL = URL(string: iframeString), !iframeString.isEmpty {
            return .iframe(iframeURL)
        }

        if let staticString = firstMatch(
            in: companionBlock,
            pattern: "<StaticResource[^>]*>([\\s\\S]*?)</StaticResource>",
            options: [.caseInsensitive]
        ).map(cleanText),
           let staticURL = URL(string: staticString), !staticString.isEmpty {
            return .staticImage(staticURL)
        }

        return nil
    }

    static func extractCompanionImageUrl(from vastXml: String) -> String? {
        guard let companionBlock = extractCompanionBlock(from: vastXml) else { return nil }
        return firstMatch(in: companionBlock, pattern: "<StaticResource[^>]*>([\\s\\S]*?)</StaticResource>", options: [.caseInsensitive])
            .map(cleanText)
    }

    static func extractCompanionClickThrough(from companionBlock: String) -> String? {
        firstMatch(in: companionBlock, pattern: "<CompanionClickThrough[^>]*>([\\s\\S]*?)</CompanionClickThrough>", options: [.caseInsensitive])
            .map(cleanText)
    }

    static func extractCompanionClickTracking(from companionBlock: String) -> [URL] {
        extractAllMatches(
            in: companionBlock,
            pattern: "<CompanionClickTracking[^>]*>([\\s\\S]*?)</CompanionClickTracking>",
            options: [.caseInsensitive]
        )
        .compactMap { URL(string: $0) }
    }

    static func extractCompanionViewTracking(from companionBlock: String) -> [URL] {
        let creativeView = extractAllMatches(
            in: companionBlock,
            pattern: "<Tracking[^>]*event\\s*=\\s*\"creativeView\"[^>]*>([\\s\\S]*?)</Tracking>",
            options: [.caseInsensitive]
        )
        let impression = extractAllMatches(
            in: companionBlock,
            pattern: "<Tracking[^>]*event\\s*=\\s*\"impression\"[^>]*>([\\s\\S]*?)</Tracking>",
            options: [.caseInsensitive]
        )
        return (creativeView + impression).compactMap { URL(string: $0) }
    }

    static func extractVideoClickThrough(from vastXml: String) -> String? {
        if let videoClicksBlock = firstMatch(in: vastXml, pattern: "<VideoClicks[^>]*>[\\s\\S]*?</VideoClicks>", options: [.caseInsensitive]),
           let url = firstMatch(in: videoClicksBlock, pattern: "<ClickThrough[^>]*>([\\s\\S]*?)</ClickThrough>", options: [.caseInsensitive]) {
            return cleanText(url)
        }
        if let url = firstMatch(in: vastXml, pattern: "<ClickThrough[^>]*>([\\s\\S]*?)</ClickThrough>", options: [.caseInsensitive]) {
            return cleanText(url)
        }
        return nil
    }

    static func extractSkipOffsetSeconds(from vastXml: String) -> Int {
        guard let linearTag = firstMatch(in: vastXml, pattern: "<Linear[^>]*>", options: [.caseInsensitive]) else {
            return 0
        }
        guard let skipValue = firstMatch(in: linearTag, pattern: "skipoffset\\s*=\\s*\"([^\"]+)\"", options: [.caseInsensitive]) else {
            return 0
        }
        return parseVastDurationToSeconds(skipValue)
    }

    static func parseVastDurationToSeconds(_ value: String) -> Int {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }

        if trimmed.contains(":") {
            let parts = trimmed.split(separator: ":").map(String.init)
            if parts.count == 3,
               let hours = Int(parts[0]),
               let minutes = Int(parts[1]),
               let seconds = Double(parts[2]) {
                return hours * 3600 + minutes * 60 + Int(floor(seconds))
            }
            if parts.count == 2,
               let minutes = Int(parts[0]),
               let seconds = Double(parts[1]) {
                return minutes * 60 + Int(floor(seconds))
            }
            return 0
        }

        if let numeric = Double(trimmed) {
            return Int(floor(numeric))
        }
        return 0
    }

    private static func firstNonEmpty(_ primary: String?, _ fallback: String?) -> String? {
        if let primary, !primary.isEmpty { return primary }
        if let fallback, !fallback.isEmpty { return fallback }
        return nil
    }

    private static func firstMatch(in text: String, pattern: String, options: NSRegularExpression.Options = []) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range) else { return nil }

        if match.numberOfRanges > 1, let captureRange = Range(match.range(at: 1), in: text) {
            return String(text[captureRange])
        }
        if let fullRange = Range(match.range(at: 0), in: text) {
            return String(text[fullRange])
        }
        return nil
    }

    private static func extractAllMatches(in text: String, pattern: String, options: NSRegularExpression.Options = []) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return [] }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, options: [], range: range).compactMap { match in
            if match.numberOfRanges > 1, let captureRange = Range(match.range(at: 1), in: text) {
                return cleanText(String(text[captureRange]))
            }
            return nil
        }
    }

    private static func cleanText(_ raw: String) -> String {
        var value = raw
        if value.hasPrefix("<![CDATA[") && value.hasSuffix("]]>") {
            value = String(value.dropFirst(9).dropLast(3))
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
