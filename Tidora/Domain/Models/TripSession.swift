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

struct MethodSegment: Codable, Equatable, Identifiable {
    var id: String
    var methodName: String
    var startedAt: Date
    var endedAt: Date?

    init(
        id: String,
        methodName: String,
        startedAt: Date,
        endedAt: Date? = nil
    ) {
        self.id = id
        self.methodName = methodName
        self.startedAt = startedAt
        self.endedAt = endedAt
    }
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
    /// Supabase object path, e.g. `images/uuid.jpg`.
    var photoFileName: String?
    /// Public media URL persisted to Neon via trip sync.
    var photoURL: String?
    var caughtAt: Date
    var lureSegmentID: String
    var methodName: String?
    var baitName: String?
    var baitCategoryID: String?

    enum CodingKeys: String, CodingKey {
        case id, speciesID, speciesName, isUnknownSpecies, quantity
        case lengthCm, weightKg, photoAssetName, photoFileName, photoURL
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
        photoURL: String? = nil,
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
        self.photoAssetName = Self.normalizedPhotoAssetName(photoAssetName)
        self.photoFileName = Self.normalizedPhotoPath(photoFileName)
        self.photoURL = Self.normalizedPhotoPath(photoURL)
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
        photoAssetName = Self.normalizedPhotoAssetName(
            try container.decodeIfPresent(String.self, forKey: .photoAssetName)
        )
        photoFileName = Self.normalizedPhotoPath(
            try container.decodeIfPresent(String.self, forKey: .photoFileName)
        )
        photoURL = Self.normalizedPhotoPath(
            try container.decodeIfPresent(String.self, forKey: .photoURL)
        )
        caughtAt = try container.decode(Date.self, forKey: .caughtAt)
        lureSegmentID = try container.decode(String.self, forKey: .lureSegmentID)
        methodName = try container.decodeIfPresent(String.self, forKey: .methodName)
        baitName = try container.decodeIfPresent(String.self, forKey: .baitName)
        baitCategoryID = try container.decodeIfPresent(String.self, forKey: .baitCategoryID)
    }

    /// Real catch photo only — ignores the legacy "paper" placeholder asset.
    var hasRealPhoto: Bool {
        if let photoFileName, !photoFileName.isEmpty { return true }
        if let photoURL, !photoURL.isEmpty { return true }
        return false
    }

    /// Empty / whitespace / legacy "paper" become nil.
    static func normalizedPhotoAssetName(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty,
              trimmed != "paper"
        else {
            return nil
        }
        return trimmed
    }

    /// Empty / whitespace become nil.
    static func normalizedPhotoPath(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty
        else {
            return nil
        }
        return trimmed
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
    var methodSegments: [MethodSegment]
    var pauses: [PauseInterval]
    var catches: [CatchEntry]
    var weatherNote: String?
    var tideNote: String?
    var notes: String?
    var isPastTripEntry: Bool
    var hasUnknownLureTiming: Bool
    /// Optional link to a fishing challenge. V1: one trip maps to at most one challenge.
    var challengeID: String?
    /// Challenge window end used to auto-close the trip.
    var challengeEndsAt: Date?
    /// When true, every catch logged on this challenge trip must include a real photo.
    var challengeRequiresCatchPhoto: Bool
    /// PK effective-time clock. Nil while a challenge trip is waiting for method/bait setup.
    /// Non-challenge trips leave this nil and use `startedAt`.
    var challengeEffectiveStartedAt: Date?
    var updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id, status, spot, methodName, startedAt, endedAt
        case segments, methodSegments, pauses, catches
        case weatherNote, tideNote, notes, isPastTripEntry, hasUnknownLureTiming
        case challengeID, challengeEndsAt, challengeRequiresCatchPhoto
        case challengeEffectiveStartedAt, updatedAt
    }

    init(
        id: String,
        status: TripStatus,
        spot: SpotRef?,
        methodName: String,
        startedAt: Date,
        endedAt: Date?,
        segments: [LureSegment],
        methodSegments: [MethodSegment] = [],
        pauses: [PauseInterval],
        catches: [CatchEntry],
        weatherNote: String?,
        tideNote: String?,
        notes: String?,
        isPastTripEntry: Bool,
        hasUnknownLureTiming: Bool,
        challengeID: String? = nil,
        challengeEndsAt: Date? = nil,
        challengeRequiresCatchPhoto: Bool = false,
        challengeEffectiveStartedAt: Date? = nil,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.status = status
        self.spot = spot
        self.methodName = methodName
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.segments = segments
        self.methodSegments = methodSegments
        self.pauses = pauses
        self.catches = catches
        self.weatherNote = weatherNote
        self.tideNote = tideNote
        self.notes = notes
        self.isPastTripEntry = isPastTripEntry
        self.hasUnknownLureTiming = hasUnknownLureTiming
        self.challengeID = challengeID
        self.challengeEndsAt = challengeEndsAt
        self.challengeRequiresCatchPhoto = challengeRequiresCatchPhoto
        self.challengeEffectiveStartedAt = challengeEffectiveStartedAt
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        status = try container.decode(TripStatus.self, forKey: .status)
        spot = try container.decodeIfPresent(SpotRef.self, forKey: .spot)
        methodName = try container.decode(String.self, forKey: .methodName)
        startedAt = try container.decode(Date.self, forKey: .startedAt)
        endedAt = try container.decodeIfPresent(Date.self, forKey: .endedAt)
        segments = try container.decodeIfPresent([LureSegment].self, forKey: .segments) ?? []
        methodSegments = try container.decodeIfPresent([MethodSegment].self, forKey: .methodSegments) ?? []
        pauses = try container.decodeIfPresent([PauseInterval].self, forKey: .pauses) ?? []
        catches = try container.decodeIfPresent([CatchEntry].self, forKey: .catches) ?? []
        weatherNote = try container.decodeIfPresent(String.self, forKey: .weatherNote)
        tideNote = try container.decodeIfPresent(String.self, forKey: .tideNote)
        notes = try container.decodeIfPresent(String.self, forKey: .notes)
        isPastTripEntry = try container.decodeIfPresent(Bool.self, forKey: .isPastTripEntry) ?? false
        hasUnknownLureTiming = try container.decodeIfPresent(Bool.self, forKey: .hasUnknownLureTiming) ?? false
        challengeID = try container.decodeIfPresent(String.self, forKey: .challengeID)
        challengeEndsAt = try container.decodeIfPresent(Date.self, forKey: .challengeEndsAt)
        challengeRequiresCatchPhoto = try container.decodeIfPresent(Bool.self, forKey: .challengeRequiresCatchPhoto) ?? false
        challengeEffectiveStartedAt = try container.decodeIfPresent(
            Date.self,
            forKey: .challengeEffectiveStartedAt
        )
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
            ?? endedAt
            ?? startedAt
    }

    var currentSegment: LureSegment? {
        segments.last(where: { $0.endedAt == nil }) ?? segments.last
    }

    var currentMethodSegment: MethodSegment? {
        methodSegments.last(where: { $0.endedAt == nil }) ?? methodSegments.last
    }

    /// Method timeline used for usage charts; synthesizes a single segment for legacy trips.
    var resolvedMethodSegments: [MethodSegment] {
        if !methodSegments.isEmpty {
            return methodSegments
        }
        let name = methodName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return [] }
        return [
            MethodSegment(
                id: "method.legacy.\(id)",
                methodName: name,
                startedAt: startedAt,
                endedAt: endedAt
            )
        ]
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
