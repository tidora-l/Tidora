import CoreLocation
import Foundation

struct FishingSpotRecord: Codable, Equatable, Identifiable, Hashable {
    var id: String
    var name: String
    var waterType: String
    var region: String
    var note: String?
    var lastVisitedAt: Date?
    var latitude: Double?
    var longitude: Double?
    var address: String?
    var updatedAt: Date

    init(
        id: String,
        name: String,
        waterType: String,
        region: String,
        note: String? = nil,
        lastVisitedAt: Date? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        address: String? = nil,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.waterType = waterType
        self.region = region
        self.note = note
        self.lastVisitedAt = lastVisitedAt
        self.latitude = latitude
        self.longitude = longitude
        self.address = address
        self.updatedAt = updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case id, name, waterType, region, note, lastVisitedAt
        case latitude, longitude, address, updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        waterType = try container.decode(String.self, forKey: .waterType)
        region = try container.decode(String.self, forKey: .region)
        note = try container.decodeIfPresent(String.self, forKey: .note)
        lastVisitedAt = try container.decodeIfPresent(Date.self, forKey: .lastVisitedAt)
        latitude = try container.decodeIfPresent(Double.self, forKey: .latitude)
        longitude = try container.decodeIfPresent(Double.self, forKey: .longitude)
        address = try container.decodeIfPresent(String.self, forKey: .address)
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
            ?? lastVisitedAt
            ?? Date()
    }

    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var hasCoordinate: Bool {
        coordinate != nil
    }
}

struct LureRecord: Codable, Equatable, Identifiable, Hashable {
    var id: String
    var name: String
    var lastUsedAt: Date?
    var categoryID: String?
    var updatedAt: Date

    init(
        id: String,
        name: String,
        lastUsedAt: Date? = nil,
        categoryID: String? = nil,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.lastUsedAt = lastUsedAt
        self.categoryID = categoryID
        self.updatedAt = updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case id, name, lastUsedAt, categoryID, updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        lastUsedAt = try container.decodeIfPresent(Date.self, forKey: .lastUsedAt)
        categoryID = try container.decodeIfPresent(String.self, forKey: .categoryID)
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
            ?? lastUsedAt
            ?? Date()
    }

    var asRef: LureRef {
        LureRef(id: id, name: name, isUnrecorded: false, categoryID: categoryID)
    }
}

enum FishingMethodOption: String, CaseIterable, Identifiable {
    case lureFishing = "Lure Fishing"
    case floatFishing = "Float Fishing"
    case bottomFishing = "Bottom Fishing"
    case feederFishing = "Feeder Fishing"
    case flyFishing = "Fly Fishing"
    case trolling = "Trolling"
    case other = "Other"

    var id: String { rawValue }

    /// Asset catalog imageset name (must match Assets.xcassets exactly).
    var assetName: String {
        switch self {
        case .lureFishing: return "Lure_Fishing"
        case .floatFishing: return "Float_Fishing"
        case .bottomFishing: return "Bottom_Fishing"
        case .feederFishing: return "Feeder_Fishing"
        case .flyFishing: return "Fly_Fishing"
        case .trolling: return "Trolling"
        case .other: return "Other"
        }
    }

    /// Short English hint shown under the method name.
    var subtitle: String {
        switch self {
        case .lureFishing:
            return "Cast and retrieve artificial lures (includes jigging)"
        case .floatFishing:
            return "Watch a float for bites"
        case .bottomFishing:
            return "Bait on or near the bottom (no feeder cage)"
        case .feederFishing:
            return "Use a feeder cage to deliver groundbait"
        case .flyFishing:
            return "Fly tackle and artificial flies"
        case .trolling:
            return "Tow bait or lure while the boat moves"
        case .other:
            return "Any other technique"
        }
    }

    static func option(named raw: String?) -> FishingMethodOption? {
        guard let raw else { return nil }
        let normalized = normalizedName(raw)
        return FishingMethodOption(rawValue: normalized)
    }

    /// Maps legacy stored labels from earlier builds into the v1 method set.
    static func normalizedName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let match = FishingMethodOption(rawValue: trimmed) {
            return match.rawValue
        }
        switch trimmed.lowercased() {
        case "lure":
            return FishingMethodOption.lureFishing.rawValue
        case "fly":
            return FishingMethodOption.flyFishing.rawValue
        case "bait":
            return FishingMethodOption.bottomFishing.rawValue
        case "other":
            return FishingMethodOption.other.rawValue
        default:
            return trimmed
        }
    }
}
