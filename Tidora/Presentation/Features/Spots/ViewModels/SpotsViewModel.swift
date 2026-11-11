import Foundation
import Observation

@Observable
@MainActor
final class SpotsViewModel {
    private(set) var phase: ScreenPhase<[FishingSpotRecord]> = .idle
    private(set) var tripCounts: [String: Int] = [:]

    private let catalog: FishingCatalogPort
    private let tripStore: TripSessionPort

    init(catalog: FishingCatalogPort, tripStore: TripSessionPort) {
        self.catalog = catalog
        self.tripStore = tripStore
    }

    func onAppear() {
        refresh()
    }

    func refresh() {
        phase = .loading
        do {
            let spots = try catalog.loadSpots()
            let trips = try tripStore.loadCompletedTrips()
            var counts: [String: Int] = [:]
            for trip in trips {
                if let spotID = trip.spot?.id {
                    counts[spotID, default: 0] += 1
                }
            }
            tripCounts = counts
            phase = spots.isEmpty ? .empty : .ready(spots)
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}
