import Foundation

struct FishingStory: Codable, Equatable, Identifiable, Hashable {
    var id: String
    var title: String
    var body: String
    var speciesHint: String?
    var locationHint: String?
    var createdAt: Date
    var authorName: String

    init(
        id: String = UUID().uuidString,
        title: String,
        body: String,
        speciesHint: String? = nil,
        locationHint: String? = nil,
        createdAt: Date = Date(),
        authorName: String = "You"
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.speciesHint = speciesHint
        self.locationHint = locationHint
        self.createdAt = createdAt
        self.authorName = authorName
    }
}
