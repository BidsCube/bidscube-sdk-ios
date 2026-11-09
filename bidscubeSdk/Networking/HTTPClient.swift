import Foundation

protocol HTTPClient {
    func get(url: URL, completion: @escaping (Result<Data, NetworkError>) -> Void)
}

enum SDKServices {
    static var httpClient: HTTPClient = NetworkManager.shared

    static func reset() {
        httpClient = NetworkManager.shared
    }
}
