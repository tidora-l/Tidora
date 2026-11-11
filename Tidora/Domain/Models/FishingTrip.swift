import Foundation

struct FishingTrip: Identifiable, Equatable, Hashable {
    let id: String
    let title: String
    let waterName: String
    let startedAt: Date
    let endedAt: Date?
    let catchCount: Int
    let moodNote: String?
    let coverImageName: String
}
