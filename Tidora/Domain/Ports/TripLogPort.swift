import Foundation

protocol TripLogPort {
    func fetchRecentTrips() async throws -> [FishingTrip]
}
