import Foundation

struct MediaAsset: Codable, Equatable, Identifiable {
    var id: String
    var tripID: String
    var catchID: String?
    var kind: String
    var objectPath: String
    /// Null when the object path exists but the remote public URL is not available yet.
    var publicURL: String?
    var createdAt: Date?
    var updatedAt: Date?
}
