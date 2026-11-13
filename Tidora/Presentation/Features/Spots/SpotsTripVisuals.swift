import Foundation

enum SpotsTripVisuals {
    /// Asset for the earliest catch on the trip; `nil` when empty-handed.
    static func firstCatchAssetName(for trip: TripSession) -> String? {
        guard let first = trip.catches.min(by: { $0.caughtAt < $1.caughtAt }) else {
            return nil
        }
        return FishSpeciesCatalog.illustrationAssetName(for: first)
    }
}
