import Foundation

/// Temporary local stub until trip APIs are available.
final class LocalTripLogStore: TripLogPort {
    func fetchRecentTrips() async throws -> [FishingTrip] {
        [
            FishingTrip(
                id: "trip-001",
                title: "Dawn session at East Pier",
                waterName: "Clearwater Lake",
                startedAt: Date().addingTimeInterval(-86_400),
                endedAt: Date().addingTimeInterval(-79_200),
                catchCount: 3,
                moodNote: "Light wind, steady bites after sunrise.",
                coverImageName: "paper"
            ),
            FishingTrip(
                id: "trip-002",
                title: "Evening bank casting",
                waterName: "Willow Creek",
                startedAt: Date().addingTimeInterval(-172_800),
                endedAt: Date().addingTimeInterval(-169_200),
                catchCount: 1,
                moodNote: "Need to review lure color choice.",
                coverImageName: "paper"
            )
        ]
    }
}
