import Foundation
import Observation

struct InsightSummary: Equatable {
    var tripCount: Int
    var blankTripCount: Int
    var blankRate: Double
    var totalCatches: Int
    var topLures: [LureEffectiveness]
}

@Observable
@MainActor
final class DebriefViewModel {
    private(set) var phase: ScreenPhase<InsightSummary> = .idle

    private let tripStore: TripSessionPort

    init(tripStore: TripSessionPort) {
        self.tripStore = tripStore
    }

    func onAppear() {
        refresh()
    }

    func refresh() {
        phase = .loading
        do {
            let trips = try tripStore.loadCompletedTrips()
            guard !trips.isEmpty else {
                phase = .empty
                return
            }

            let blank = trips.filter { $0.catches.isEmpty }.count
            let totalCatches = trips.reduce(0) { $0 + $1.catches.count }
            var lureMap: [String: LureEffectiveness] = [:]
            for trip in trips {
                let recap = TripTimelineCalculator.makeRecap(trip: trip)
                for stat in recap.lureStats where !stat.lure.isUnrecorded {
                    var current = lureMap[stat.lure.id] ?? LureEffectiveness(
                        lure: stat.lure,
                        effectiveSeconds: 0,
                        catchCount: 0
                    )
                    current.effectiveSeconds += stat.effectiveSeconds
                    current.catchCount += stat.catchCount
                    lureMap[stat.lure.id] = current
                }
            }

            let summary = InsightSummary(
                tripCount: trips.count,
                blankTripCount: blank,
                blankRate: Double(blank) / Double(trips.count),
                totalCatches: totalCatches,
                topLures: Array(lureMap.values).sorted { $0.catchesPerHour > $1.catchesPerHour }
            )
            phase = .ready(summary)
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}
