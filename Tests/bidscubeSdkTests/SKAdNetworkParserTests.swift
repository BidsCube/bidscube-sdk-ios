import Foundation
import Testing
@testable import bidscubeSdk

struct SKAdNetworkParserTests {

    @Test func parsesV2_15() {
        let json: [String: Any] = [
            "version": "2.15",
            "network": "example.skadnetwork",
            "campaign": 42,
            "itunesitem": Int64(123456),
            "nonce": "abc-nonce",
            "sourceapp": Int64(999),
            "timestamp": Int64(1_700_000_000),
            "signature": "sig"
        ]
        let parsed = SKAdNetworkManager.parseSKAdNetworkResponse(from: json)
        guard case .version2_15(let response) = parsed else {
            Issue.record("expected v2.15")
            return
        }
        #expect(response.network == "example.skadnetwork")
        #expect(response.campaign == 42)
    }

    @Test func parsesV2_16() {
        let json: [String: Any] = [
            "version": "2.16",
            "network": "example.skadnetwork",
            "campaign": 7,
            "itunesitem": Int64(1),
            "sourceapp": Int64(2),
            "fidelities": [
                [
                    "fidelity": 0,
                    "nonce": "n1",
                    "signature": "s1",
                    "timestamp": Int64(1)
                ]
            ]
        ]
        let parsed = SKAdNetworkManager.parseSKAdNetworkResponse(from: json)
        guard case .version2_16(let response) = parsed else {
            Issue.record("expected v2.16")
            return
        }
        #expect(response.fidelities.count == 1)
        #expect(response.network == "example.skadnetwork")
    }

    @Test func rejectsGarbage() {
        #expect(SKAdNetworkManager.parseSKAdNetworkResponse(from: ["foo": "bar"]) == nil)
        #expect(SKAdNetworkManager.parseSKAdNetworkResponse(from: [:]) == nil)
    }
}
