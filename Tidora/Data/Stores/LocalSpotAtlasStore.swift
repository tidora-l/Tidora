import Foundation

/// Temporary local stub until spot APIs are available.
final class LocalSpotAtlasStore: SpotAtlasPort {
    func fetchSpots() async throws -> [FishingSpot] {
        [
            FishingSpot(
                id: "spot-001",
                name: "East Pier",
                waterType: "Lake",
                region: "North Shore",
                lastVisitedAt: Date().addingTimeInterval(-86_400),
                note: "Good morning bite near the rocks."
            ),
            FishingSpot(
                id: "spot-002",
                name: "Willow Bend",
                waterType: "Creek",
                region: "West Valley",
                lastVisitedAt: Date().addingTimeInterval(-172_800),
                note: "Cast upstream of the fallen tree."
            )
        ]
    }
}
