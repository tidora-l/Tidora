import Foundation

final class LocalFishingCatalogStore: FishingCatalogPort {
    private let jsonStore: LocalJSONFileStore
    private let preferences: PreferencesStore
    private let spotsFile = "spots.json"
    private let luresFile = "lures.json"
    private let lastMethodKey = "tidora.last_method"

    init(
        jsonStore: LocalJSONFileStore = LocalJSONFileStore(),
        preferences: PreferencesStore = UserDefaultsPreferencesStore()
    ) {
        self.jsonStore = jsonStore
        self.preferences = preferences
        seedIfNeeded()
    }

    func loadSpots() throws -> [FishingSpotRecord] {
        try jsonStore.read([FishingSpotRecord].self, from: spotsFile) ?? []
    }

    func saveSpot(_ spot: FishingSpotRecord) throws {
        var spots = try loadSpots()
        if let index = spots.firstIndex(where: { $0.id == spot.id }) {
            spots[index] = spot
        } else {
            spots.insert(spot, at: 0)
        }
        try jsonStore.write(spots, to: spotsFile)
    }

    func loadLures() throws -> [LureRecord] {
        let lures = try jsonStore.read([LureRecord].self, from: luresFile) ?? []
        return lures.sorted { ($0.lastUsedAt ?? .distantPast) > ($1.lastUsedAt ?? .distantPast) }
    }

    func rememberLureUsage(_ lure: LureRecord) throws {
        var lures = try loadLures()
        if let index = lures.firstIndex(where: { $0.id == lure.id }) {
            lures[index].name = lure.name
            lures[index].lastUsedAt = lure.lastUsedAt
            lures[index].categoryID = lure.categoryID ?? lures[index].categoryID
        } else {
            lures.insert(lure, at: 0)
        }
        try jsonStore.write(lures, to: luresFile)
    }

    func lastMethodName() -> String {
        preferences.string(forKey: lastMethodKey) ?? FishingMethodOption.lure.rawValue
    }

    func saveLastMethodName(_ name: String) {
        preferences.setString(name, forKey: lastMethodKey)
    }

    private func seedIfNeeded() {
        do {
            if try loadSpots().isEmpty {
                let seeds = [
                    FishingSpotRecord(
                        id: "spot-willow-lake",
                        name: "Willow Lake",
                        waterType: "Shore",
                        region: "North Shore",
                        note: "Calm morning water along the reed line.",
                        lastVisitedAt: nil
                    ),
                    FishingSpotRecord(
                        id: "spot-east-pier",
                        name: "East Pier",
                        waterType: "Lake",
                        region: "North Shore",
                        note: "Morning bite near the rocks.",
                        lastVisitedAt: nil
                    ),
                    FishingSpotRecord(
                        id: "spot-willow-bend",
                        name: "Willow Bend",
                        waterType: "Creek",
                        region: "West Valley",
                        note: "Cast upstream of the fallen tree.",
                        lastVisitedAt: nil
                    )
                ]
                try jsonStore.write(seeds, to: spotsFile)
            }

            if try loadLures().isEmpty {
                // Recent baits stay empty until the angler uses bait groups on trips.
                try jsonStore.write([LureRecord](), to: luresFile)
            }
        } catch {
            AppLogger.error("Failed to seed fishing catalog: \(error.localizedDescription)")
        }
    }
}
