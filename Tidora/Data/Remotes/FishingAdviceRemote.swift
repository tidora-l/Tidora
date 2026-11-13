import Foundation

struct FishingAdviceRequestPayload: Encodable {
    var condition: String
    var temperatureC: Double?
    var windSpeedMps: Double?
    var humidity: Double?
    var locationName: String?
}

struct FishingAdviceDTO: Decodable {
    var tip: String
    var provider: String?
    /// remote | disabled | empty | error
    var source: String?
    var reason: String?
}

final class FishingAdviceRemote {
    private let apiClient: APIClient
    private let encoder: JSONEncoder

    init(apiClient: APIClient, encoder: JSONEncoder = JSONEncoder()) {
        self.apiClient = apiClient
        self.encoder = encoder
    }

    func fetchAdvice(_ payload: FishingAdviceRequestPayload) async throws -> FishingAdviceDTO {
        let body = try encoder.encode(payload)
        let endpoint = APIEndpoint(path: "/api/fishing-advice", method: .post, body: body)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<FishingAdviceDTO>.self)
        return envelope.data
    }
}
