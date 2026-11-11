import Foundation

struct LoadSpotAtlasWorkflow {
    private let spotAtlasPort: SpotAtlasPort

    init(spotAtlasPort: SpotAtlasPort) {
        self.spotAtlasPort = spotAtlasPort
    }

    func run() async throws -> [FishingSpot] {
        try await spotAtlasPort.fetchSpots()
    }
}
