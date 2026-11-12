import CoreLocation
import Foundation

enum TripStatus: String, Codable, Equatable {
    case active
    case paused
    case completed
}

struct SpotRef: Codable, Equatable, Hashable, Identifiable {
    var id: String
    var name: String
    var latitude: Double?
    var longitude: Double?

    static let unspecified = SpotRef(id: "spot.unspecified", name: "Not Set")

    init(id: String, name: String, latitude: Double? = nil, longitude: Double? = nil) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
    }

    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var hasCoordinate: Bool { coordinate != nil }
}

struct LureRef: Codable, Equatable, Hashable, Identifiable {
    var id: String
    var name: String
    var isUnrecorded: Bool
    var categoryID: String?

    static let notRecorded = LureRef(
        id: "lure.not_recorded",
        name: "Not Recorded",
        isUnrecorded: true,
        categoryID: nil
    )

    init(id: String, name: String, isUnrecorded: Bool, categoryID: String? = nil) {
        self.id = id
        self.name = name
        self.isUnrecorded = isUnrecorded
        self.categoryID = categoryID
    }

    var category: BaitCategory? {
        guard let categoryID else { return nil }
        return BaitCategory(rawValue: categoryID)
    }

    var categoryTitle: String? {
        category?.title
    }
}

struct LureSegment: Codable, Equatable, Identifiable {
    var id: String
    var lure: LureRef
    var startedAt: Date
    var endedAt: Date?
    var note: String?

    init(
        id: String,
        lure: LureRef,
        startedAt: Date,
        endedAt: Date? = nil,
        note: String? = nil
    ) {
        self.id = id
        self.lure = lure
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.note = note
    }
}

struct PauseInterval: Codable, Equatable, Identifiable {
    var id: String
    var startedAt: Date
    var endedAt: Date?
}

struct CatchEntry: Codable, Equatable, Identifiable {
    var id: String
    var speciesID: String?
    var speciesName: String
    var isUnknownSpecies: Bool
    var quantity: Int
    var lengthCm: Double?
    var weightKg: Double?
    var photoAssetName: String?
    var photoFileName: String?
    var caughtAt: Date
    var lureSegmentID: String
    var methodName: String?
    var baitName: String?
    var baitCategoryID: String?

    enum CodingKeys: String, CodingKey {
        case id, speciesID, speciesName, isUnknownSpecies, quantity
        case lengthCm, weightKg, photoAssetName, photoFileName
        case caughtAt, lureSegmentID, methodName, baitName, baitCategoryID
    }

    init(
        id: String,
        speciesID: String? = nil,
        speciesName: String,
        isUnknownSpecies: Bool,
        quantity: Int = 1,
        lengthCm: Double? = nil,
        weightKg: Double? = nil,
        photoAssetName: String? = nil,
        photoFileName: String? = nil,
        caughtAt: Date,
        lureSegmentID: String,
        methodName: String? = nil,
        baitName: String? = nil,
        baitCategoryID: String? = nil
    ) {
        self.id = id
        self.speciesID = speciesID
        self.speciesName = speciesName
        self.isUnknownSpecies = isUnknownSpecies
        self.quantity = max(1, quantity)
        self.lengthCm = lengthCm
        self.weightKg = weightKg
        self.photoAssetName = photoAssetName
        self.photoFileName = photoFileName
        self.caughtAt = caughtAt
        self.lureSegmentID = lureSegmentID
        self.methodName = methodName
        self.baitName = baitName
        self.baitCategoryID = baitCategoryID
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        speciesID = try container.decodeIfPresent(String.self, forKey: .speciesID)
        speciesName = try container.decode(String.self, forKey: .speciesName)
        isUnknownSpecies = try container.decode(Bool.self, forKey: .isUnknownSpecies)
        quantity = max(1, try container.decodeIfPresent(Int.self, forKey: .quantity) ?? 1)
        lengthCm = try container.decodeIfPresent(Double.self, forKey: .lengthCm)
        weightKg = try container.decodeIfPresent(Double.self, forKey: .weightKg)
        photoAssetName = try container.decodeIfPresent(String.self, forKey: .photoAssetName)
        photoFileName = try container.decodeIfPresent(String.self, forKey: .photoFileName)
        caughtAt = try container.decode(Date.self, forKey: .caughtAt)
        lureSegmentID = try container.decode(String.self, forKey: .lureSegmentID)
        methodName = try container.decodeIfPresent(String.self, forKey: .methodName)
        baitName = try container.decodeIfPresent(String.self, forKey: .baitName)
        baitCategoryID = try container.decodeIfPresent(String.self, forKey: .baitCategoryID)
    }
}

struct TripSession: Codable, Equatable, Identifiable {
    var id: String
    var status: TripStatus
    var spot: SpotRef?
    var methodName: String
    var startedAt: Date
    var endedAt: Date?
    var segments: [LureSegment]
    var pauses: [PauseInterval]
    var catches: [CatchEntry]
    var weatherNote: String?
    var tideNote: String?
    var notes: String?
    var isPastTripEntry: Bool
    var hasUnknownLureTiming: Bool

    var currentSegment: LureSegment? {
        segments.last(where: { $0.endedAt == nil }) ?? segments.last
    }

    var isLive: Bool {
        status == .active || status == .paused
    }

    var needsCompletion: Bool {
        endedAt != nil && status != .completed
    }
}

struct LureEffectiveness: Equatable, Identifiable {
    var id: String { lure.id }
    var lure: LureRef
    var effectiveSeconds: TimeInterval
    var catchCount: Int

    var catchesPerHour: Double {
        guard effectiveSeconds > 0 else { return 0 }
        return Double(catchCount) / (effectiveSeconds / 3600.0)
    }
}

struct TripRecap: Equatable {
    var tripID: String
    var totalSpanSeconds: TimeInterval
    var effectiveFishingSeconds: TimeInterval
    var catchCount: Int
    var catchesPerHour: Double
    var lureStats: [LureEffectiveness]
    var timelineNotes: [String]
}
