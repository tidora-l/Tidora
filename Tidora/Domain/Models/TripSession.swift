import Foundation

enum TripStatus: String, Codable, Equatable {
    case active
    case paused
    case completed
}

struct SpotRef: Codable, Equatable, Hashable, Identifiable {
    var id: String
    var name: String

    static let unspecified = SpotRef(id: "spot.unspecified", name: "Not Set")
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
    var speciesName: String
    var isUnknownSpecies: Bool
    var lengthCm: Double?
    var photoAssetName: String?
    var caughtAt: Date
    var lureSegmentID: String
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
