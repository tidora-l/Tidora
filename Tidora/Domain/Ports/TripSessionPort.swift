import Foundation

protocol TripSessionPort {
    func loadActiveTrip() throws -> TripSession?
    func saveActiveTrip(_ trip: TripSession?) throws
    func loadCompletedTrips() throws -> [TripSession]
    func upsertCompletedTrip(_ trip: TripSession) throws
}
