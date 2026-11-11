import Foundation

protocol SpotAtlasPort {
    func fetchSpots() async throws -> [FishingSpot]
}
