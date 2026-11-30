import Foundation
import Testing
@testable import bidscubeSdk

private final class MockURLProtocol: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data?))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = MockURLProtocol.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            if let data {
                client?.urlProtocol(self, didLoad: data)
            }
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

struct NetworkManagerTests {
    private func makeManager() -> NetworkManager {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        config.timeoutIntervalForRequest = 5
        config.timeoutIntervalForResource = 5
        let session = URLSession(configuration: config)
        return NetworkManager(timeout: 5, session: session)
    }

    @Test func http200ReturnsBody() async throws {
        let url = URL(string: "https://ssp.example.test/ad")!
        MockURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, Data("{\"adm\":\"<div>ok</div>\"}".utf8))
        }

        let manager = makeManager()
        let data: Data = try await withCheckedThrowingContinuation { continuation in
            manager.get(url: url) { result in
                switch result {
                case .success(let data):
                    continuation.resume(returning: data)
                case .failure(let error):
                    continuation.resume(throwing: error)
                }
            }
        }
        #expect(String(data: data, encoding: .utf8)?.contains("adm") == true)
    }

    @Test func http204IsNoFill() async {
        let url = URL(string: "https://ssp.example.test/nofill")!
        MockURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 204,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, nil)
        }

        let manager = makeManager()
        let errorCode: Int? = await withCheckedContinuation { continuation in
            manager.get(url: url) { result in
                if case .failure(let error) = result {
                    continuation.resume(returning: error.errorCode)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
        #expect(errorCode == Constants.ErrorCodes.noFill)
    }

    @Test func malformedEmpty200IsNoFill() async {
        let url = URL(string: "https://ssp.example.test/empty")!
        MockURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, Data())
        }

        let manager = makeManager()
        let errorCode: Int? = await withCheckedContinuation { continuation in
            manager.get(url: url) { result in
                if case .failure(let error) = result {
                    continuation.resume(returning: error.errorCode)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
        #expect(errorCode == Constants.ErrorCodes.noFill)
    }
}