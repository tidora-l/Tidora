import Foundation

struct FishingStory: Codable, Equatable, Identifiable, Hashable {
    var id: String
    var title: String
    var body: String
    var speciesHint: String?
    var locationHint: String?
    var createdAt: Date
    var authorName: String
    var updatedAt: Date

    init(
        id: String = UUID().uuidString,
        title: String,
        body: String,
        speciesHint: String? = nil,
        locationHint: String? = nil,
        createdAt: Date = Date(),
        authorName: String = "You",
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.speciesHint = speciesHint
        self.locationHint = locationHint
        self.createdAt = createdAt
        self.authorName = authorName
        self.updatedAt = updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case id, title, body, speciesHint, locationHint, createdAt, authorName, updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        body = try container.decode(String.self, forKey: .body)
        speciesHint = try container.decodeIfPresent(String.self, forKey: .speciesHint)
        locationHint = try container.decodeIfPresent(String.self, forKey: .locationHint)
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        authorName = try container.decodeIfPresent(String.self, forKey: .authorName) ?? "You"
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? createdAt
    }
}
