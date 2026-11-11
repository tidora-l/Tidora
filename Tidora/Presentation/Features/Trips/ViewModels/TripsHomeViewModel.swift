import Foundation
import Observation

@Observable
@MainActor
final class TripsHomeViewModel {
    private(set) var activeTrip: TripSession?
    private(set) var completedTrips: [TripSession] = []
    var errorMessage: String?

    private let coordinator: TripSessionCoordinator

    init(coordinator: TripSessionCoordinator) {
        self.coordinator = coordinator
        refresh()
    }

    func refresh() {
        do {
            activeTrip = try coordinator.currentTrip()
            completedTrips = try coordinator.completedTrips()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
