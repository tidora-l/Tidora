import Foundation

struct RtcTokenRequest: Encodable {
    var mode: String
    var conversationId: String?
    var peerId: String?
}

struct RtcTokenPayload: Decodable, Equatable {
    var appId: String
    var channelName: String
    var uid: UInt
    var token: String
    var mode: String
    var expiresAt: String?
}

final class RtcRemote {
    private let apiClient: APIClient
    private let encoder: JSONEncoder

    init(apiClient: APIClient) {
        self.apiClient = apiClient
        encoder = JSONEncoder()
    }

    func fetchToken(
        mode: String,
        conversationId: String?,
        peerId: String?
    ) async throws -> RtcTokenPayload {
        let body = try encoder.encode(
            RtcTokenRequest(
                mode: mode,
                conversationId: conversationId,
                peerId: peerId
            )
        )
        let endpoint = APIEndpoint(path: "/api/rtc/token", method: .post, body: body)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<RtcTokenPayload>.self)
        return envelope.data
    }
}
