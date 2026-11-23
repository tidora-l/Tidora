import Foundation

struct AuthUserProfile: Codable, Equatable {
    var id: String
    var email: String
    var displayName: String
    var signature: String?

    init(id: String, email: String, displayName: String, signature: String? = nil) {
        self.id = id
        self.email = email
        self.displayName = displayName
        self.signature = signature
    }
}

final class AuthProfileStore {
    private let secureStore: SecureStore
    private let profileKey = "tidora.auth_profile"

    private(set) var profile: AuthUserProfile?

    init(secureStore: SecureStore) {
        self.secureStore = secureStore
        if let raw = try? secureStore.read(forKey: profileKey),
           let data = raw.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(AuthUserProfile.self, from: data) {
            profile = decoded
        }
    }

    func save(_ profile: AuthUserProfile?) throws {
        if let profile {
            let data = try JSONEncoder().encode(profile)
            guard let raw = String(data: data, encoding: .utf8) else { return }
            try secureStore.save(value: raw, forKey: profileKey)
            self.profile = profile
        } else {
            try secureStore.delete(forKey: profileKey)
            self.profile = nil
        }
    }
}
