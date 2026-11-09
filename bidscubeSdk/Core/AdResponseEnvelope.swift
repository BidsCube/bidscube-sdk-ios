import Foundation

struct AdResponseEnvelope {
    let rawBody: String
    let json: [String: Any]?
    let adm: String?
    let position: AdPosition?
    let skadnetwork: [String: Any]?

    /// Markup to render: JSON `adm` when present, otherwise the raw body.
    var renderPayload: String {
        adm ?? rawBody
    }

    static func parse(data: Data) -> AdResponseEnvelope? {
        guard let rawBody = String(data: data, encoding: .utf8) else { return nil }
        return parse(body: rawBody)
    }

    static func parse(body: String) -> AdResponseEnvelope {
        guard let jsonData = body.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            return AdResponseEnvelope(rawBody: body, json: nil, adm: nil, position: nil, skadnetwork: nil)
        }

        let adm = json["adm"] as? String
        let position: AdPosition?
        if let positionValue = json["position"] as? Int {
            position = AdPosition(rawValue: positionValue)
        } else {
            position = nil
        }
        let skad = json["skadnetwork"] as? [String: Any]

        return AdResponseEnvelope(
            rawBody: body,
            json: json,
            adm: adm,
            position: position,
            skadnetwork: skad
        )
    }

    func applySideEffects() {
        if let position {
            BidscubeSDK.setResponseAdPosition(position)
        }
        if let skadnetwork {
            if let parsed = SKAdNetworkManager.parseSKAdNetworkResponse(from: skadnetwork) {
                SKAdNetworkManager.processSKAdNetworkResponse(parsed)
            }
        }
    }
}
