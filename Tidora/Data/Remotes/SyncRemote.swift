import Foundation

struct SyncBundlePayload: Encodable {
    var spots: [FishingSpotRecord]
    var lures: [LureRecord]
    var trips: [TripSession]
    var weatherSnapshots: [WeatherSnapshotPayload]
    var stories: [FishingStory]
    var aiChatMessages: [FishingChatMessageItem]
}

struct SyncSnapshotDTO: Decodable {
    var spots: [FishingSpotRecord]
    var lures: [LureRecord]
    var trips: [TripSession]
    var weatherSnapshots: [WeatherSnapshotPayload]
    var stories: [FishingStory]
    var aiChatMessages: [FishingChatMessageItem]?
    var mediaAssets: [MediaAsset]?
}

final class SyncRemote {
    private let apiClient: APIClient
    private let encoder: JSONEncoder

    init(apiClient: APIClient) {
        self.apiClient = apiClient
        encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
    }

    func syncFull(_ bundle: SyncBundlePayload) async throws -> SyncSnapshotDTO {
        let body = try encoder.encode(bundle)
        let endpoint = APIEndpoint(path: "/api/sync/full", method: .post, body: body)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<SyncSnapshotDTO>.self)
        return envelope.data
    }
}
