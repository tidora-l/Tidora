import Foundation

struct FishingChatMessagePayload: Codable, Equatable {
    var role: String
    var content: String
}

struct FishingChatRequestPayload: Encodable {
    var messages: [FishingChatMessagePayload]
    var context: FishingChatContextPayload?
}

struct FishingChatDTO: Decodable {
    var reply: String
    var provider: String?
    /// remote | disabled | empty | error
    var source: String?
    var reason: String?
}

final class FishingChatRemote {
    private let apiClient: APIClient
    private let encoder: JSONEncoder

    init(apiClient: APIClient, encoder: JSONEncoder = JSONEncoder()) {
        self.apiClient = apiClient
        self.encoder = encoder
    }

    func send(_ payload: FishingChatRequestPayload) async throws -> FishingChatDTO {
        let body = try encoder.encode(payload)
        let endpoint = APIEndpoint(path: "/api/fishing-chat", method: .post, body: body)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<FishingChatDTO>.self)
        return envelope.data
    }
}
