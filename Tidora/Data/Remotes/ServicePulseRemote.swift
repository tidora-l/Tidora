import Foundation

final class ServicePulseRemote {
    private let apiClient: APIClient

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    func fetchPulse() async throws -> ServicePulseDTO {
        let endpoint = APIEndpoint(path: "/api/health", method: .get)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ServicePulseDTO>.self)
        return envelope.data
    }
}
