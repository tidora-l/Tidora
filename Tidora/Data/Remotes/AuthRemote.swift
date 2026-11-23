import Foundation

struct AuthCredentialsPayload: Encodable {
    var email: String
    var password: String
}

struct ChangePasswordPayload: Encodable {
    var currentPassword: String
    var newPassword: String
}

struct AuthUserDTO: Decodable, Equatable {
    var id: String
    var email: String
    var displayName: String
    var signature: String?
    var coverObjectPath: String?
    var coverPublicURL: String?
    var avatarObjectPath: String?
    var avatarPublicURL: String?
}

struct UpdateProfilePayload: Encodable {
    var displayName: String?
    var signature: String?
}

struct UpdateCoverPayload: Encodable {
    var coverObjectPath: String?
    var coverPublicURL: String?
}

struct UpdateAvatarPayload: Encodable {
    var avatarObjectPath: String?
    var avatarPublicURL: String?
}

struct AuthSessionDTO: Decodable {
    var accessToken: String
    var user: AuthUserDTO
}

struct AuthMeDTO: Decodable {
    var user: AuthUserDTO
}

final class AuthRemote {
    private let apiClient: APIClient
    private let encoder: JSONEncoder

    init(apiClient: APIClient, encoder: JSONEncoder = JSONEncoder()) {
        self.apiClient = apiClient
        self.encoder = encoder
    }

    func register(email: String, password: String) async throws -> AuthSessionDTO {
        let body = try encoder.encode(
            AuthCredentialsPayload(email: email, password: password)
        )
        let endpoint = APIEndpoint(path: "/api/auth/register", method: .post, body: body)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<AuthSessionDTO>.self)
        return envelope.data
    }

    func login(email: String, password: String) async throws -> AuthSessionDTO {
        let body = try encoder.encode(
            AuthCredentialsPayload(email: email, password: password)
        )
        let endpoint = APIEndpoint(path: "/api/auth/login", method: .post, body: body)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<AuthSessionDTO>.self)
        return envelope.data
    }

    func me() async throws -> AuthUserDTO {
        let endpoint = APIEndpoint(path: "/api/auth/me", method: .get)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<AuthMeDTO>.self)
        return envelope.data.user
    }

    func updateProfile(displayName: String?, signature: String?) async throws -> AuthUserDTO {
        let body = try encoder.encode(
            UpdateProfilePayload(displayName: displayName, signature: signature)
        )
        let endpoint = APIEndpoint(path: "/api/auth/me/profile", method: .put, body: body)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<AuthMeDTO>.self)
        return envelope.data.user
    }

    func logout() async throws {
        let endpoint = APIEndpoint(path: "/api/auth/logout", method: .post)
        _ = try await apiClient.send(endpoint, as: APIEnvelope<AuthActionDTO>.self)
    }

    func deleteAccount() async throws {
        let endpoint = APIEndpoint(path: "/api/auth/account", method: .delete)
        _ = try await apiClient.send(endpoint, as: APIEnvelope<AuthActionDTO>.self)
    }

    func changePassword(currentPassword: String, newPassword: String) async throws {
        let body = try encoder.encode(
            ChangePasswordPayload(currentPassword: currentPassword, newPassword: newPassword)
        )
        let endpoint = APIEndpoint(path: "/api/auth/password", method: .post, body: body)
        _ = try await apiClient.send(endpoint, as: APIEnvelope<AuthActionDTO>.self)
    }

    func updateCover(objectPath: String?, publicURL: String?) async throws -> AuthUserDTO {
        let body = try encoder.encode(
            UpdateCoverPayload(coverObjectPath: objectPath, coverPublicURL: publicURL)
        )
        let endpoint = APIEndpoint(path: "/api/auth/me/cover", method: .put, body: body)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<AuthMeDTO>.self)
        return envelope.data.user
    }

    func updateAvatar(objectPath: String?, publicURL: String?) async throws -> AuthUserDTO {
        let body = try encoder.encode(
            UpdateAvatarPayload(avatarObjectPath: objectPath, avatarPublicURL: publicURL)
        )
        let endpoint = APIEndpoint(path: "/api/auth/me/avatar", method: .put, body: body)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<AuthMeDTO>.self)
        return envelope.data.user
    }
}

struct AuthActionDTO: Decodable {
    var ok: Bool?
}
