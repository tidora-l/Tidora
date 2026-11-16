import Foundation

struct MediaAsset: Codable, Equatable, Identifiable {
    var id: String
    var tripID: String
    var catchID: String?
    var kind: String
    var objectPath: String
    var publicURL: String
    var createdAt: Date?
    var updatedAt: Date?
}
