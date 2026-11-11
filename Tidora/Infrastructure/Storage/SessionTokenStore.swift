import Foundation

final class SessionTokenStore: AccessTokenProviding {
    private let secureStore: SecureStore
    private let tokenKey = "tidora.access_token"

    private(set) var accessToken: String?

    init(secureStore: SecureStore) {
        self.secureStore = secureStore
        self.accessToken = try? secureStore.read(forKey: tokenKey)
    }

    func updateToken(_ token: String?) throws {
        if let token, !token.isEmpty {
            try secureStore.save(value: token, forKey: tokenKey)
            accessToken = token
        } else {
            try secureStore.delete(forKey: tokenKey)
            accessToken = nil
        }
    }
}
