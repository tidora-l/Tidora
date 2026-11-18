import Foundation

protocol TripSessionPort {
    func loadActiveTrip() throws -> TripSession?
    func saveActiveTrip(_ trip: TripSession?) throws
    func loadCompletedTrips() throws -> [TripSession]
    func replaceAllCompletedTrips(_ trips: [TripSession]) throws
    func upsertCompletedTrip(_ trip: TripSession) throws
    func deleteCompletedTrip(id: String) throws
}
