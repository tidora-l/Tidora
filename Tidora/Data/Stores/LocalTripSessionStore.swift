import Foundation

final class LocalTripSessionStore: TripSessionPort {
    private let jsonStore: LocalJSONFileStore
    private let activeFile = "active_trip.json"
    private let historyFile = "completed_trips.json"

    init(jsonStore: LocalJSONFileStore? = nil) {
        self.jsonStore = jsonStore ?? LocalJSONFileStore()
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

    func replaceAllCompletedTrips(_ trips: [TripSession]) throws {
        try jsonStore.write(trips, to: historyFile)
    }

    func upsertCompletedTrip(_ trip: TripSession) throws {
        var trips = try loadCompletedTrips()
        var next = trip
        next.updatedAt = Date()
        if let index = trips.firstIndex(where: { $0.id == next.id }) {
            trips[index] = next
        } else {
            trips.insert(next, at: 0)
        }
        try jsonStore.write(trips, to: historyFile)
    }

    func deleteCompletedTrip(id: String) throws {
        var trips = try loadCompletedTrips()
        trips.removeAll { $0.id == id }
        try jsonStore.write(trips, to: historyFile)
    }
}
