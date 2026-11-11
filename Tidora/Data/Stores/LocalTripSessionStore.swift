import Foundation

final class LocalTripSessionStore: TripSessionPort {
    private let jsonStore: LocalJSONFileStore
    private let activeFile = "active_trip.json"
    private let historyFile = "completed_trips.json"

    init(jsonStore: LocalJSONFileStore = LocalJSONFileStore()) {
        self.jsonStore = jsonStore
    }

    func loadActiveTrip() throws -> TripSession? {
        try jsonStore.read(TripSession.self, from: activeFile)
    }

    func saveActiveTrip(_ trip: TripSession?) throws {
        if let trip {
            try jsonStore.write(trip, to: activeFile)
        } else {
            try jsonStore.delete(fileName: activeFile)
        }
    }

    func loadCompletedTrips() throws -> [TripSession] {
        try jsonStore.read([TripSession].self, from: historyFile) ?? []
    }

    func upsertCompletedTrip(_ trip: TripSession) throws {
        var trips = try loadCompletedTrips()
        if let index = trips.firstIndex(where: { $0.id == trip.id }) {
            trips[index] = trip
        } else {
            trips.insert(trip, at: 0)
        }
        try jsonStore.write(trips, to: historyFile)
    }
}
