import Foundation

struct FishingSpot: Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let waterType: String
    let region: String
    let lastVisitedAt: Date?
    let note: String?
}
