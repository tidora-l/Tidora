import Foundation

struct DebriefInsight: Identifiable, Equatable, Hashable {
    let id: String
    let tripID: String
    let headline: String
    let summary: String
    let createdAt: Date
}
