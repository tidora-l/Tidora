import Foundation

struct LoadRecentTripsWorkflow {
    private let tripLogPort: TripLogPort

    init(tripLogPort: TripLogPort) {
        self.tripLogPort = tripLogPort
    }

    func run() async throws -> [FishingTrip] {
        try await tripLogPort.fetchRecentTrips()
    }
}
