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

    init(
        id: String,
        name: String,
        waterType: String,
        region: String,
        note: String? = nil,
        lastVisitedAt: Date? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        address: String? = nil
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

    init(id: String, name: String, lastUsedAt: Date? = nil, categoryID: String? = nil) {
        self.id = id
        self.name = name
        self.lastUsedAt = lastUsedAt
        self.categoryID = categoryID
    }

    var asRef: LureRef {
        LureRef(id: id, name: name, isUnrecorded: false, categoryID: categoryID)
    }
}

enum FishingMethodOption: String, CaseIterable, Identifiable {
    case lure = "Lure"
    case bait = "Bait"
    case fly = "Fly"
    case other = "Other"

    var id: String { rawValue }
}
