import Foundation

enum TripSessionError: LocalizedError {
    case noActiveTrip
    case tripAlreadyActive
    case invalidState(String)

    var errorDescription: String? {
        switch self {
        case .noActiveTrip:
            return "No active trip"
        case .tripAlreadyActive:
            return "A trip is already in progress"
        case .invalidState(let message):
            return message
        }
    }
}

struct StartTripInput {
    var spot: SpotRef?
    var methodName: String
    var lure: LureRef
    var baitNote: String? = nil
    var startedAt: Date = Date()
    var challengeID: String? = nil
    var challengeEndsAt: Date? = nil
    var challengeRequiresCatchPhoto: Bool = false
    /// When set, PK effective time starts here. Omit while challenge setup is still open.
    var challengeEffectiveStartedAt: Date? = nil
}

struct LogCatchInput {
    var speciesID: String?
    var speciesName: String
    var isUnknownSpecies: Bool
    var quantity: Int = 1
    var lengthCm: Double?
    var weightKg: Double?
    var photoAssetName: String?
    var photoFileName: String?
    var photoURL: String?
    var caughtAt: Date
    var methodName: String?
    var baitName: String?
    var baitCategoryID: String?
}

final class TripSessionCoordinator {
    private let tripStore: TripSessionPort
    private let catalog: FishingCatalogPort

    init(tripStore: TripSessionPort, catalog: FishingCatalogPort) {
        self.tripStore = tripStore
        self.catalog = catalog
    }

    func currentTrip() throws -> TripSession? {
        try tripStore.loadActiveTrip()
    }

    func persistActiveTrip(_ trip: TripSession) throws {
        try tripStore.saveActiveTrip(trip)
    }

    func completedTrips() throws -> [TripSession] {
        try tripStore.loadCompletedTrips().sorted { $0.startedAt > $1.startedAt }
    }

    func startTrip(_ input: StartTripInput) throws -> TripSession {
        if let existing = try tripStore.loadActiveTrip(), existing.isLive {
            throw TripSessionError.tripAlreadyActive
        }

        let segment = LureSegment(
            id: UUID().uuidString,
            lure: input.lure,
            startedAt: input.startedAt,
            endedAt: nil,
            note: input.baitNote
        )
        let methodSegment = MethodSegment(
            id: UUID().uuidString,
            methodName: input.methodName,
            startedAt: input.startedAt,
            endedAt: nil
        )

        let trip = TripSession(
            id: UUID().uuidString,
            status: .active,
            spot: input.spot,
            methodName: input.methodName,
            startedAt: input.startedAt,
            endedAt: nil,
            segments: [segment],
            methodSegments: [methodSegment],
            pauses: [],
            catches: [],
            weatherNote: nil,
            tideNote: nil,
            notes: nil,
            isPastTripEntry: false,
            hasUnknownLureTiming: false,
            challengeID: input.challengeID,
            challengeEndsAt: input.challengeEndsAt,
            challengeRequiresCatchPhoto: input.challengeRequiresCatchPhoto,
            challengeEffectiveStartedAt: input.challengeEffectiveStartedAt
        )

        let trimmedMethod = input.methodName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedMethod.isEmpty {
            catalog.saveLastMethodName(trimmedMethod)
        }
        if !input.lure.isUnrecorded {
            try catalog.rememberLureUsage(
                LureRecord(
                    id: input.lure.id,
                    name: input.lure.name,
                    lastUsedAt: input.startedAt,
                    categoryID: input.lure.categoryID
                )
            )
        }
        if let spot = input.spot, spot.id != SpotRef.unspecified.id {
            var record = FishingSpotRecord(
                id: spot.id,
                name: spot.name,
                waterType: "Unknown",
                region: "Unspecified",
                note: nil,
                lastVisitedAt: input.startedAt,
                latitude: spot.latitude,
                longitude: spot.longitude
            )
            if let existing = try catalog.loadSpots().first(where: { $0.id == spot.id }) {
                record = existing
                record.lastVisitedAt = input.startedAt
                record.name = spot.name
                if let latitude = spot.latitude { record.latitude = latitude }
                if let longitude = spot.longitude { record.longitude = longitude }
            }
            try catalog.saveSpot(record)
        }

        try tripStore.saveActiveTrip(trip)
        return trip
    }

    func switchLure(to lure: LureRef, note: String? = nil, at date: Date = Date()) throws -> TripSession {
        var trip = try requireActiveTrip()
        guard trip.status == .active || trip.status == .paused else {
            throw TripSessionError.invalidState("Trip is not live")
        }

        if let index = trip.segments.lastIndex(where: { $0.endedAt == nil }) {
            trip.segments[index].endedAt = date
        }

        trip.segments.append(
            LureSegment(
                id: UUID().uuidString,
                lure: lure,
                startedAt: date,
                endedAt: nil,
                note: note
            )
        )

        if !lure.isUnrecorded {
            try catalog.rememberLureUsage(
                LureRecord(
                    id: lure.id,
                    name: lure.name,
                    lastUsedAt: date,
                    categoryID: lure.categoryID
                )
            )
        }

        try tripStore.saveActiveTrip(trip)
        return trip
    }

    func logCatch(_ input: LogCatchInput) throws -> TripSession {
        var trip = try requireActiveTrip()

        guard let segmentID = TripTimelineCalculator.segmentID(for: input.caughtAt, in: trip)
            ?? trip.currentSegment?.id
        else {
            throw TripSessionError.invalidState("No lure segment available for this catch")
        }

        let entry = CatchEntry(
            id: UUID().uuidString,
            speciesID: input.speciesID,
            speciesName: input.speciesName,
            isUnknownSpecies: input.isUnknownSpecies,
            quantity: max(1, input.quantity),
            lengthCm: input.lengthCm,
            weightKg: input.weightKg,
            photoAssetName: input.photoAssetName,
            photoFileName: input.photoFileName,
            photoURL: input.photoURL,
            caughtAt: input.caughtAt,
            lureSegmentID: segmentID,
            methodName: input.methodName,
            baitName: input.baitName,
            baitCategoryID: input.baitCategoryID
        )
        trip.catches.append(entry)
        trip.catches.sort { $0.caughtAt < $1.caughtAt }

        try tripStore.saveActiveTrip(trip)
        return trip
    }

    func undoCatch(id: String) throws -> TripSession {
        var trip = try requireActiveTrip()
        guard trip.catches.contains(where: { $0.id == id }) else {
            throw TripSessionError.invalidState("No catch to undo")
        }
        trip.catches.removeAll { $0.id == id }
        try tripStore.saveActiveTrip(trip)
        return trip
    }

    func pause(at date: Date = Date()) throws -> TripSession {
        var trip = try requireActiveTrip()
        guard trip.status == .active else {
            throw TripSessionError.invalidState("Trip is not fishing")
        }

        trip.status = .paused
        trip.pauses.append(
            PauseInterval(id: UUID().uuidString, startedAt: date, endedAt: nil)
        )
        try tripStore.saveActiveTrip(trip)
        return trip
    }

    func resume(at date: Date = Date()) throws -> TripSession {
        var trip = try requireActiveTrip()
        guard trip.status == .paused else {
            throw TripSessionError.invalidState("Trip is not paused")
        }

        if let index = trip.pauses.lastIndex(where: { $0.endedAt == nil }) {
            trip.pauses[index].endedAt = date
        }
        trip.status = .active
        try tripStore.saveActiveTrip(trip)
        return trip
    }

    func beginEnding(at date: Date = Date()) throws -> TripSession {
        var trip = try requireActiveTrip()
        if trip.status == .paused, let index = trip.pauses.lastIndex(where: { $0.endedAt == nil }) {
            trip.pauses[index].endedAt = date
            trip.status = .active
        }
        trip.endedAt = date
        if let index = trip.segments.lastIndex(where: { $0.endedAt == nil }) {
            trip.segments[index].endedAt = date
        }
        if let index = trip.methodSegments.lastIndex(where: { $0.endedAt == nil }) {
            trip.methodSegments[index].endedAt = date
        }
        try tripStore.saveActiveTrip(trip)
        return trip
    }

    /// Enter the save/review dashboard without ending the trip: pause if fishing,
    /// or keep the current open break so review time stays inside that pause.
    @discardableResult
    func enterReviewHold(at date: Date = Date()) throws -> (trip: TripSession, wasAlreadyPaused: Bool) {
        var trip = try requireActiveTrip()
        guard trip.endedAt == nil else {
            throw TripSessionError.invalidState("Trip already ended")
        }
        let wasAlreadyPaused = trip.status == .paused
        if trip.status == .active {
            trip.status = .paused
            trip.pauses.append(
                PauseInterval(id: UUID().uuidString, startedAt: date, endedAt: nil)
            )
            try tripStore.saveActiveTrip(trip)
        }
        return (trip, wasAlreadyPaused)
    }

    /// Closes an open review-hold pause and sets `endedAt` so the trip can be saved.
    func finalizeEnding(at date: Date = Date()) throws -> TripSession {
        var trip = try requireActiveTrip()
        if trip.endedAt != nil {
            return trip
        }
        if trip.status == .paused, let index = trip.pauses.lastIndex(where: { $0.endedAt == nil }) {
            trip.pauses[index].endedAt = date
        }
        trip.status = .active
        trip.endedAt = date
        if let index = trip.segments.lastIndex(where: { $0.endedAt == nil }) {
            trip.segments[index].endedAt = date
        }
        if let index = trip.methodSegments.lastIndex(where: { $0.endedAt == nil }) {
            trip.methodSegments[index].endedAt = date
        }
        try tripStore.saveActiveTrip(trip)
        return trip
    }

    func saveAndComplete(
        weatherNote: String?,
        tideNote: String?,
        notes: String?,
        spot: SpotRef?
    ) throws -> TripSession {
        var trip = try requireActiveTrip()
        if trip.endedAt == nil {
            trip = try finalizeEnding()
        }

        trip.weatherNote = weatherNote
        trip.tideNote = tideNote
        trip.notes = notes
        if let spot {
            trip.spot = spot
        }
        trip.status = .completed

        try tripStore.upsertCompletedTrip(trip)
        try tripStore.saveActiveTrip(nil)
        return trip
    }

    func addPastTrip(_ trip: TripSession) throws {
        var completed = trip
        completed.status = .completed
        completed.isPastTripEntry = true
        try tripStore.upsertCompletedTrip(completed)
    }

    /// Leave the review dashboard and continue the live trip.
    /// - Parameter resumeFishing: when true, end the open pause; when false, stay on break.
    func reopenForContinuedFishing(
        resumeFishing: Bool = true,
        at date: Date = Date()
    ) throws -> TripSession {
        var trip = try requireActiveTrip()

        // New path: review hold keeps the trip live (paused) without endedAt.
        if trip.endedAt == nil {
            guard trip.status == .paused else { return trip }
            if resumeFishing {
                return try resume(at: date)
            }
            return trip
        }

        let reviewStartedAt = trip.endedAt!

        // Legacy path: hard-ended review — treat confirmation time as a pause.
        trip.pauses.append(
            PauseInterval(id: UUID().uuidString, startedAt: reviewStartedAt, endedAt: date)
        )
        trip.endedAt = nil
        if let index = trip.segments.indices.last {
            let lure = trip.segments[index].lure
            if trip.segments[index].endedAt != nil {
                trip.segments.append(
                    LureSegment(id: UUID().uuidString, lure: lure, startedAt: date, endedAt: nil)
                )
            } else {
                trip.segments[index].endedAt = nil
            }
        }
        if trip.methodSegments.isEmpty {
            trip.methodSegments = [
                MethodSegment(
                    id: UUID().uuidString,
                    methodName: trip.methodName,
                    startedAt: date,
                    endedAt: nil
                )
            ]
        } else if let index = trip.methodSegments.indices.last {
            let methodName = trip.methodSegments[index].methodName
            if trip.methodSegments[index].endedAt != nil {
                trip.methodSegments.append(
                    MethodSegment(
                        id: UUID().uuidString,
                        methodName: methodName,
                        startedAt: date,
                        endedAt: nil
                    )
                )
            } else {
                trip.methodSegments[index].endedAt = nil
            }
        }
        trip.status = .active
        try tripStore.saveActiveTrip(trip)
        return trip
    }

    func updateActiveTripSpot(_ spot: SpotRef) throws -> TripSession {
        var trip = try requireActiveTrip()
        trip.spot = spot
        try tripStore.saveActiveTrip(trip)
        return trip
    }

    /// Starts the PK effective-time clock after method/bait setup (or immediately when gear is locked).
    func markChallengeEffectiveStart(at date: Date = Date()) throws -> TripSession {
        var trip = try requireActiveTrip()
        guard trip.challengeID != nil else {
            throw TripSessionError.invalidState("Trip is not linked to a challenge")
        }
        guard trip.challengeEffectiveStartedAt == nil else { return trip }

        trip.challengeEffectiveStartedAt = date
        // Drop gear segments that only existed during the pre-effective setup window.
        trip.segments.removeAll { segment in
            guard let ended = segment.endedAt else { return false }
            return ended <= date
        }
        trip.methodSegments.removeAll { segment in
            guard let ended = segment.endedAt else { return false }
            return ended <= date
        }
        // Align open gear segments so bait/method stats match the effective window.
        if let index = trip.segments.lastIndex(where: { $0.endedAt == nil }),
           trip.segments[index].startedAt < date {
            trip.segments[index].startedAt = date
        }
        if let index = trip.methodSegments.lastIndex(where: { $0.endedAt == nil }),
           trip.methodSegments[index].startedAt < date {
            trip.methodSegments[index].startedAt = date
        }
        trip.updatedAt = date
        try tripStore.saveActiveTrip(trip)
        return trip
    }

    func updateActiveTripMethod(_ methodName: String, at date: Date = Date()) throws -> TripSession {
        var trip = try requireActiveTrip()
        guard trip.status == .active || trip.status == .paused else {
            throw TripSessionError.invalidState("Trip is not live")
        }
        let trimmed = methodName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw TripSessionError.invalidState("Method is required")
        }

        // Ensure legacy trips gain a timed method timeline before switching.
        if trip.methodSegments.isEmpty {
            trip.methodSegments = [
                MethodSegment(
                    id: UUID().uuidString,
                    methodName: trip.methodName,
                    startedAt: trip.startedAt,
                    endedAt: nil
                )
            ]
        }

        if let index = trip.methodSegments.lastIndex(where: { $0.endedAt == nil }) {
            let current = trip.methodSegments[index].methodName
                .trimmingCharacters(in: .whitespacesAndNewlines)
            // Same method, or first fill after challenge auto-start with empty method.
            if current.isEmpty || current == trimmed {
                trip.methodSegments[index].methodName = trimmed
                trip.methodName = trimmed
                catalog.saveLastMethodName(trimmed)
                try tripStore.saveActiveTrip(trip)
                return trip
            }
            trip.methodSegments[index].endedAt = date
        }

        trip.methodSegments.append(
            MethodSegment(
                id: UUID().uuidString,
                methodName: trimmed,
                startedAt: date,
                endedAt: nil
            )
        )
        trip.methodName = trimmed
        catalog.saveLastMethodName(trimmed)
        try tripStore.saveActiveTrip(trip)
        return trip
    }

    func discardActiveTrip() throws {
        try tripStore.saveActiveTrip(nil)
    }

    private func requireActiveTrip() throws -> TripSession {
        guard let trip = try tripStore.loadActiveTrip(), trip.isLive || trip.endedAt != nil else {
            throw TripSessionError.noActiveTrip
        }
        return trip
    }
}
