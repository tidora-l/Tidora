import Foundation

protocol FishingCatalogPort {
    func loadSpots() throws -> [FishingSpotRecord]
    func saveSpot(_ spot: FishingSpotRecord) throws
    func deleteSpot(id: String) throws
    func loadLures() throws -> [LureRecord]
    func rememberLureUsage(_ lure: LureRecord) throws
    func lastMethodName() -> String
    func saveLastMethodName(_ name: String)
}
