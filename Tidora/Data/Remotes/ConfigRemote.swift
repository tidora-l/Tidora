import Foundation

struct PublicConfigDTO: Decodable, Equatable {
    var aiEnabled: Bool?
    var storageConfigured: Bool?
    var storagePublicBaseUrl: String?
    var storageBucket: String?
    var supabaseUrl: String?
    var supabaseAnonKey: String?
    var supabaseBucket: String?
}

final class ConfigRemote {
    private let apiClient: APIClient

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    func fetchPublicConfig() async throws -> PublicConfigDTO {
        let endpoint = APIEndpoint(path: "/api/config", method: .get)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<PublicConfigDTO>.self)
        return envelope.data
    }
}
