import Foundation

struct NativeAdParseResult: Equatable {
    var title: String?
    var price: String?
    var cta: String?
    var mainImageURL: String?
    var iconURL: String?
    var clickURL: String?
    var impressionTrackers: [String]
}

enum NativeAdParser {
    static func parse(_ jsonString: String) -> NativeAdParseResult? {
        guard let data = jsonString.data(using: .utf8) else { return nil }

        if let outerJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let admString = outerJson["adm"] as? String {
            return parseAdmField(admString)
        }

        return parseAdmField(jsonString)
    }

    static func parseAdmField(_ admString: String) -> NativeAdParseResult? {
        guard let admData = admString.data(using: .utf8),
              let admJson = try? JSONSerialization.jsonObject(with: admData) as? [String: Any],
              let nativeJson = admJson["native"] as? [String: Any] else {
            return nil
        }

        var result = NativeAdParseResult(impressionTrackers: [])

        if let assetsArray = nativeJson["assets"] as? [[String: Any]] {
            parseAssets(assetsArray, into: &result)
        }

        if let linkDict = nativeJson["link"] as? [String: Any] {
            if let url = linkDict["url"] as? String {
                result.clickURL = url
            }
        }

        if let imptrackers = nativeJson["imptrackers"] as? [String] {
            result.impressionTrackers = imptrackers.map(decodeEscapedString)
        }

        return result
    }

    static func decodeEscapedString(_ string: String) -> String {
        var decoded = string
        decoded = decoded.replacingOccurrences(of: "\\u0026", with: "&")
        decoded = decoded.replacingOccurrences(of: "\\/", with: "/")
        decoded = decoded.replacingOccurrences(of: "\\\"", with: "\"")
        decoded = decoded.replacingOccurrences(of: "\\\\", with: "\\")
        decoded = decoded.replacingOccurrences(of: "\\n", with: "\n")
        decoded = decoded.replacingOccurrences(of: "\\t", with: "\t")
        decoded = decoded.replacingOccurrences(of: "\\r", with: "\r")
        return decoded
    }

    private static func parseAssets(_ assetsArray: [[String: Any]], into result: inout NativeAdParseResult) {
        for assetDict in assetsArray {
            guard let assetId = assetDict["id"] as? Int else { continue }

            if let titleDict = assetDict["title"] as? [String: Any],
               let titleText = titleDict["text"] as? String,
               assetId == 2 {
                result.title = titleText
            }

            if let imgDict = assetDict["img"] as? [String: Any],
               let imageUrl = imgDict["url"] as? String {
                if assetId == 4 {
                    result.mainImageURL = imageUrl
                } else if assetId == 3 {
                    result.iconURL = imageUrl
                }
            }

            if let dataDict = assetDict["data"] as? [String: Any],
               let dataValue = dataDict["value"] as? String {
                if assetId == 6 {
                    result.price = dataValue
                } else if assetId == 1 {
                    result.cta = dataValue
                }
            }
        }
    }
}
