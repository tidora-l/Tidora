import Foundation

final class LocalFishingCatalogStore: FishingCatalogPort {
    private let jsonStore: LocalJSONFileStore
    private let preferences: PreferencesStore
    private let spotsFile = "spots.json"
    private let luresFile = "lures.json"
    private let lastMethodKey = "tidora.last_method"

    init(
        jsonStore: LocalJSONFileStore? = nil,
        preferences: PreferencesStore? = nil
    ) {
        self.jsonStore = jsonStore ?? LocalJSONFileStore()
        self.preferences = preferences ?? UserDefaultsPreferencesStore()
        seedIfNeeded()
    }

    func loadSpots() throws -> [FishingSpotRecord] {
        try jsonStore.read([FishingSpotRecord].self, from: spotsFile) ?? []
    }

    func saveSpot(_ spot: FishingSpotRecord) throws {
        var spots = try loadSpots()
        var next = spot
        next.updatedAt = Date()
        if let index = spots.firstIndex(where: { $0.id == next.id }) {
            spots[index] = next
        } else {
            spots.insert(next, at: 0)
        }
        try jsonStore.write(spots, to: spotsFile)
    }

    func replaceAllSpots(_ spots: [FishingSpotRecord]) throws {
        try jsonStore.write(spots, to: spotsFile)
    }

    func deleteSpot(id: String) throws {
        var spots = try loadSpots()
        spots.removeAll { $0.id == id }
        try jsonStore.write(spots, to: spotsFile)
    }

    func loadLures() throws -> [LureRecord] {
        let lures = try jsonStore.read([LureRecord].self, from: luresFile) ?? []
        return lures.sorted { ($0.lastUsedAt ?? .distantPast) > ($1.lastUsedAt ?? .distantPast) }
    }

    func rememberLureUsage(_ lure: LureRecord) throws {
        var lures = try loadLures()
        var next = lure
        next.updatedAt = Date()
        if let index = lures.firstIndex(where: { $0.id == next.id }) {
            lures[index].name = next.name
            lures[index].lastUsedAt = next.lastUsedAt
            lures[index].categoryID = next.categoryID ?? lures[index].categoryID
            lures[index].updatedAt = next.updatedAt
        } else {
            lures.insert(next, at: 0)
        }
        try jsonStore.write(lures, to: luresFile)
    }

    func replaceAllLures(_ lures: [LureRecord]) throws {
        try jsonStore.write(lures, to: luresFile)
    }

    func lastMethodName() -> String {
        let stored = preferences.string(forKey: lastMethodKey)
            ?? FishingMethodOption.lureFishing.rawValue
        return FishingMethodOption.normalizedName(stored)
    }

    func saveLastMethodName(_ name: String) {
        preferences.setString(name, forKey: lastMethodKey)
    }

    private func seedIfNeeded() {
        do {
            if try loadSpots().isEmpty {
                try jsonStore.write([FishingSpotRecord](), to: spotsFile)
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
