import Foundation

enum InsightsPeriod: String, CaseIterable, Identifiable, Equatable {
    case last30Days
    case last90Days
    case allTime

    var id: String { rawValue }

    var title: String {
        switch self {
        case .last30Days: return "Last 30 days"
        case .last90Days: return "Last 90 days"
        case .allTime: return "All time"
        }
    }

    func startDate(relativeTo now: Date = Date()) -> Date? {
        // Avoid Calendar.current (main-actor) inside nonisolated stats helpers.
        let calendar = Calendar(identifier: .gregorian)
        switch self {
        case .last30Days:
            return calendar.date(byAdding: .day, value: -30, to: now)
        case .last90Days:
            return calendar.date(byAdding: .day, value: -90, to: now)
        case .allTime:
            return nil
        }
    }
}

enum InsightsChartWindow: Int, CaseIterable, Identifiable, Equatable {
    case trips5 = 5
    case trips10 = 10
    case trips15 = 15

    var id: Int { rawValue }

    var title: String {
        "\(rawValue)"
    }

    var detailTitle: String {
        "\(rawValue) trips"
    }
}

struct InsightsSpotFilter: Identifiable, Hashable, Equatable {
    var id: String
    var name: String

    static let all = InsightsSpotFilter(id: "spot.all", name: "All spots")
}

struct InsightsOverview: Equatable {
    var completedTrips: Int
    var catchQuantity: Int
    var catchEventCount: Int
    var catchRatePerHour: Double?
    var noCatchTripCount: Int
    var noCatchRate: Double
    var effectiveFishingSeconds: TimeInterval
}

struct InsightsTripBar: Identifiable, Equatable {
    var id: String { tripID }
    var tripID: String
    var startedAt: Date
    var spotName: String
    var catchQuantity: Int
    var effectiveFishingSeconds: TimeInterval
    var catchRatePerHour: Double?
}

enum InsightsChoiceKind: String, CaseIterable, Identifiable, Equatable {
    case baits
    case methods

    var id: String { rawValue }

    var title: String {
        switch self {
        case .baits: return "Baits"
        case .methods: return "Methods"
        }
    }
}

struct InsightsChoiceStat: Identifiable, Equatable {
    var id: String
    var kind: InsightsChoiceKind
    var title: String
    var isNotRecorded: Bool
    var catchQuantity: Int
    var effectiveFishingSeconds: TimeInterval
    var tripCount: Int
    var catchRatePerHour: Double?
    var contributingTripIDs: [String]
}

struct InsightsSpotStat: Identifiable, Equatable {
    var id: String
    var name: String
    var tripCount: Int
    var noCatchTripCount: Int
    var noCatchRate: Double
    var catchQuantity: Int
    var effectiveFishingSeconds: TimeInterval
    var catchRatePerHour: Double?
}

struct InsightsCatchPhotoRef: Identifiable, Equatable {
    var id: String
    var photoFileName: String?
    var photoURL: String?
    var photoAssetName: String?
    /// Spot / place label for the catch photo strip.
    var caption: String?

    /// True only for real catch photos (local file or remote URL). Ignores the "paper" placeholder asset.
    var hasDisplayablePhoto: Bool {
        if let photoFileName, !photoFileName.isEmpty { return true }
        if let photoURL, !photoURL.isEmpty { return true }
        return false
    }
}

struct InsightsPreferredBait: Identifiable, Equatable {
    var id: String
    var title: String
    var category: BaitCategory?
}

struct InsightsSpeciesStat: Identifiable, Equatable {
    var id: String
    var speciesID: String?
    var name: String
    var assetName: String
    var group: FishHabitatGroup?
    var catalogNumber: Int?
    /// True when the angler logged at least one catch of this species in range.
    var isUnlocked: Bool
    var catchQuantity: Int
    var eventCount: Int
    var tripCount: Int
    var lengthsCm: [Double]
    var weightsKg: [Double]
    /// Catch photos logged for this species (newest first when available).
    var photos: [InsightsCatchPhotoRef] = []
    var firstCaughtAt: Date?
    var lastCaughtAt: Date?
    /// Top baits used when catching this species (most frequent first), using app bait categories.
    var preferredBaits: [InsightsPreferredBait] = []

    var maxLengthCm: Double? {
        lengthsCm.max()
    }
}

struct InsightsConditionBucket: Identifiable, Equatable {
    var id: String
    var title: String
    var subtitle: String
    var tripCount: Int
    var catchQuantity: Int
    var effectiveFishingSeconds: TimeInterval
    var catchRatePerHour: Double?
    var weatherCoverageCount: Int
}

struct InsightsReport: Equatable {
    var overview: InsightsOverview
    var tripBars: [InsightsTripBar]
    var baitStats: [InsightsChoiceStat]
    var methodStats: [InsightsChoiceStat]
    var spotStats: [InsightsSpotStat]
    var speciesStats: [InsightsSpeciesStat]
    var conditionBuckets: [InsightsConditionBucket]
    var availableSpots: [InsightsSpotFilter]
    var weatherCoverageTripCount: Int
    var filteredTripCount: Int
}

enum InsightsStatsEngine {
    static func catchQuantity(in trip: TripSession) -> Int {
        trip.catches.reduce(0) { $0 + max(1, $1.quantity) }
    }

    static func catchEventCount(in trip: TripSession) -> Int {
        trip.catches.count
    }

    static func ratePerHour(quantity: Int, effectiveSeconds: TimeInterval) -> Double? {
        guard effectiveSeconds > 0 else { return nil }
        return Double(quantity) / (effectiveSeconds / 3600.0)
    }

    static func build(
        trips: [TripSession],
        weatherByTripID: [String: WeatherSnapshotPayload],
        period: InsightsPeriod,
        spotFilter: InsightsSpotFilter,
        now: Date = Date()
    ) -> InsightsReport {
        let completed = trips
            .filter { $0.status == .completed }
            .sorted { $0.startedAt < $1.startedAt }

        let availableSpots = makeAvailableSpots(from: completed)
        let periodFiltered = filter(trips: completed, period: period, now: now)
        let filtered = filter(trips: periodFiltered, spot: spotFilter)

        let overview = makeOverview(trips: filtered)
        let tripBars = filtered.map(makeTripBar(from:))
        let baitStats = makeBaitStats(trips: filtered)
        let methodStats = makeMethodStats(trips: filtered)
        let spotStats = makeSpotStats(trips: filtered)
        let speciesStats = makeSpeciesStats(trips: filtered)
        let weatherCoverage = filtered.reduce(0) { count, trip in
            count + (weatherByTripID[trip.id] != nil ? 1 : 0)
        }
        let conditions = makeConditionBuckets(trips: filtered, weatherByTripID: weatherByTripID)

        return InsightsReport(
            overview: overview,
            tripBars: tripBars,
            baitStats: baitStats,
            methodStats: methodStats,
            spotStats: spotStats,
            speciesStats: speciesStats,
            conditionBuckets: conditions,
            availableSpots: availableSpots,
            weatherCoverageTripCount: weatherCoverage,
            filteredTripCount: filtered.count
        )
    }

    // MARK: - Filters

    private static func filter(trips: [TripSession], period: InsightsPeriod, now: Date) -> [TripSession] {
        guard let start = period.startDate(relativeTo: now) else { return trips }
        return trips.filter { $0.startedAt >= start }
    }

    private static func filter(trips: [TripSession], spot: InsightsSpotFilter) -> [TripSession] {
        guard spot.id != InsightsSpotFilter.all.id else { return trips }
        return trips.filter { spotKey(for: $0) == spot.id }
    }

    private static func makeAvailableSpots(from trips: [TripSession]) -> [InsightsSpotFilter] {
        var seen: [String: InsightsSpotFilter] = [:]
        for trip in trips {
            let key = spotKey(for: trip)
            if seen[key] == nil {
                seen[key] = InsightsSpotFilter(
                    id: key,
                    name: trip.spot?.name.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
                        ?? "Unspecified spot"
                )
            }
        }
        return [InsightsSpotFilter.all] + seen.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func spotKey(for trip: TripSession) -> String {
        if let id = trip.spot?.id, !id.isEmpty, id != SpotRef.unspecified.id {
            return id
        }
        if let name = trip.spot?.name.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return "name.\(name.lowercased())"
        }
        return "spot.unspecified"
    }

    // MARK: - Overview / trips

    private static func makeOverview(trips: [TripSession]) -> InsightsOverview {
        let completedTrips = trips.count
        let totalCatchQuantity = trips.reduce(0) { $0 + catchQuantity(in: $1) }
        let catchEvents = trips.reduce(0) { $0 + catchEventCount(in: $1) }
        let effective = trips.reduce(0.0) {
            $0 + TripTimelineCalculator.effectiveFishingSeconds(trip: $1)
        }
        let noCatch = trips.filter { catchQuantity(in: $0) == 0 }.count
        let noCatchRate = completedTrips > 0 ? Double(noCatch) / Double(completedTrips) : 0
        return InsightsOverview(
            completedTrips: completedTrips,
            catchQuantity: totalCatchQuantity,
            catchEventCount: catchEvents,
            catchRatePerHour: ratePerHour(quantity: totalCatchQuantity, effectiveSeconds: effective),
            noCatchTripCount: noCatch,
            noCatchRate: noCatchRate,
            effectiveFishingSeconds: effective
        )
    }

    private static func makeTripBar(from trip: TripSession) -> InsightsTripBar {
        let quantity = catchQuantity(in: trip)
        let effective = TripTimelineCalculator.effectiveFishingSeconds(trip: trip)
        return InsightsTripBar(
            tripID: trip.id,
            startedAt: trip.startedAt,
            spotName: trip.spot?.name.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
                ?? "Unspecified spot",
            catchQuantity: quantity,
            effectiveFishingSeconds: effective,
            catchRatePerHour: ratePerHour(quantity: quantity, effectiveSeconds: effective)
        )
    }

    // MARK: - Choices

    private static func makeBaitStats(trips: [TripSession]) -> [InsightsChoiceStat] {
        struct Acc {
            var title: String
            var isNotRecorded: Bool
            var quantity: Int = 0
            var seconds: TimeInterval = 0
            var tripIDs: Set<String> = []
        }
        var map: [String: Acc] = [:]

        for trip in trips {
            var tripTouched = Set<String>()
            for segment in trip.segments {
                let key = segment.lure.id
                var acc = map[key] ?? Acc(
                    title: segment.lure.isUnrecorded ? "Not recorded" : segment.lure.name,
                    isNotRecorded: segment.lure.isUnrecorded
                )
                acc.seconds += TripTimelineCalculator.segmentEffectiveSeconds(
                    segment: segment,
                    pauses: trip.pauses
                )
                acc.quantity += TripTimelineCalculator.catchCount(for: segment.id, in: trip)
                map[key] = acc
                tripTouched.insert(key)
            }

            // Catches whose segment is missing still count under Not recorded.
            let knownSegmentIDs = Set(trip.segments.map(\.id))
            let orphanQuantity = trip.catches
                .filter { !knownSegmentIDs.contains($0.lureSegmentID) }
                .reduce(0) { $0 + max(1, $1.quantity) }
            if orphanQuantity > 0 {
                let key = LureRef.notRecorded.id
                var acc = map[key] ?? Acc(title: "Not recorded", isNotRecorded: true)
                acc.quantity += orphanQuantity
                map[key] = acc
                tripTouched.insert(key)
            }

            for key in tripTouched {
                map[key]?.tripIDs.insert(trip.id)
            }
        }

        return map.map { key, acc in
            InsightsChoiceStat(
                id: "bait.\(key)",
                kind: .baits,
                title: acc.title,
                isNotRecorded: acc.isNotRecorded,
                catchQuantity: acc.quantity,
                effectiveFishingSeconds: acc.seconds,
                tripCount: acc.tripIDs.count,
                catchRatePerHour: ratePerHour(quantity: acc.quantity, effectiveSeconds: acc.seconds),
                contributingTripIDs: Array(acc.tripIDs)
            )
        }
        .sorted(by: choiceSort)
    }

    private static func makeMethodStats(trips: [TripSession]) -> [InsightsChoiceStat] {
        struct Acc {
            var title: String
            var isNotRecorded: Bool
            var quantity: Int = 0
            var seconds: TimeInterval = 0
            var tripIDs: Set<String> = []
        }
        var map: [String: Acc] = [:]

        for trip in trips {
            let segments = trip.resolvedMethodSegments
            if segments.isEmpty {
                let key = "method.not_recorded"
                var acc = map[key] ?? Acc(title: "Not recorded", isNotRecorded: true)
                acc.seconds += TripTimelineCalculator.effectiveFishingSeconds(trip: trip)
                acc.quantity += catchQuantity(in: trip)
                acc.tripIDs.insert(trip.id)
                map[key] = acc
                continue
            }

            for segment in segments {
                let trimmed = segment.methodName.trimmingCharacters(in: .whitespacesAndNewlines)
                let isMissing = trimmed.isEmpty
                let key = isMissing ? "method.not_recorded" : "method.\(trimmed.lowercased())"
                var acc = map[key] ?? Acc(
                    title: isMissing ? "Not recorded" : trimmed,
                    isNotRecorded: isMissing
                )
                acc.seconds += TripTimelineCalculator.methodSegmentEffectiveSeconds(
                    segment: segment,
                    pauses: trip.pauses
                )
                acc.quantity += TripTimelineCalculator.catchCount(forMethodSegment: segment, in: trip)
                acc.tripIDs.insert(trip.id)
                map[key] = acc
            }
        }

        return map.map { key, acc in
            InsightsChoiceStat(
                id: key,
                kind: .methods,
                title: acc.title,
                isNotRecorded: acc.isNotRecorded,
                catchQuantity: acc.quantity,
                effectiveFishingSeconds: acc.seconds,
                tripCount: acc.tripIDs.count,
                catchRatePerHour: ratePerHour(quantity: acc.quantity, effectiveSeconds: acc.seconds),
                contributingTripIDs: Array(acc.tripIDs)
            )
        }
        .sorted(by: choiceSort)
    }

    private static func choiceSort(_ lhs: InsightsChoiceStat, _ rhs: InsightsChoiceStat) -> Bool {
        let left = lhs.catchRatePerHour ?? -1
        let right = rhs.catchRatePerHour ?? -1
        if left != right { return left > right }
        if lhs.catchQuantity != rhs.catchQuantity { return lhs.catchQuantity > rhs.catchQuantity }
        return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
    }

    // MARK: - Spots / species / conditions

    private static func makeSpotStats(trips: [TripSession]) -> [InsightsSpotStat] {
        struct Acc {
            var name: String
            var trips: Int = 0
            var noCatch: Int = 0
            var quantity: Int = 0
            var seconds: TimeInterval = 0
        }
        var map: [String: Acc] = [:]
        for trip in trips {
            let key = spotKey(for: trip)
            var acc = map[key] ?? Acc(
                name: trip.spot?.name.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
                    ?? "Unspecified spot"
            )
            let quantity = catchQuantity(in: trip)
            acc.trips += 1
            if quantity == 0 { acc.noCatch += 1 }
            acc.quantity += quantity
            acc.seconds += TripTimelineCalculator.effectiveFishingSeconds(trip: trip)
            map[key] = acc
        }
        return map.map { key, acc in
            InsightsSpotStat(
                id: key,
                name: acc.name,
                tripCount: acc.trips,
                noCatchTripCount: acc.noCatch,
                noCatchRate: acc.trips > 0 ? Double(acc.noCatch) / Double(acc.trips) : 0,
                catchQuantity: acc.quantity,
                effectiveFishingSeconds: acc.seconds,
                catchRatePerHour: ratePerHour(quantity: acc.quantity, effectiveSeconds: acc.seconds)
            )
        }
        .sorted {
            ($0.catchRatePerHour ?? -1) > ($1.catchRatePerHour ?? -1)
        }
    }

    private static func makeSpeciesStats(trips: [TripSession]) -> [InsightsSpeciesStat] {
        struct Acc {
            var quantity: Int = 0
            var events: Int = 0
            var tripIDs: Set<String> = []
            var lengths: [Double] = []
            var weights: [Double] = []
            var photos: [InsightsCatchPhotoRef] = []
            var baitCounts: [String: (count: Int, bait: InsightsPreferredBait)] = [:]
            var firstCaughtAt: Date?
            var lastCaughtAt: Date?
            var fallbackName: String?
            var fallbackAsset: String?
        }
        var map: [String: Acc] = [:]
        for trip in trips {
            let lureBySegment = Dictionary(uniqueKeysWithValues: trip.segments.map { ($0.id, $0.lure) })
            for entry in trip.catches {
                let key: String
                if entry.isUnknownSpecies || entry.speciesID == FishSpeciesCatalog.otherSpeciesID {
                    key = "species.unknown"
                } else if let id = entry.speciesID, FishSpeciesCatalog.species(id: id) != nil {
                    key = "species.\(id)"
                } else if let id = entry.speciesID, !id.isEmpty {
                    key = "species.\(id)"
                } else {
                    key = "species.name.\(entry.speciesName.lowercased())"
                }
                var acc = map[key] ?? Acc()
                acc.quantity += max(1, entry.quantity)
                acc.events += 1
                acc.tripIDs.insert(trip.id)
                if let length = entry.lengthCm { acc.lengths.append(length) }
                if let weight = entry.weightKg { acc.weights.append(weight) }
                if acc.firstCaughtAt == nil || entry.caughtAt < (acc.firstCaughtAt ?? entry.caughtAt) {
                    acc.firstCaughtAt = entry.caughtAt
                }
                if acc.lastCaughtAt == nil || entry.caughtAt > (acc.lastCaughtAt ?? entry.caughtAt) {
                    acc.lastCaughtAt = entry.caughtAt
                }
                if let preferred = preferredBait(for: entry, lureBySegment: lureBySegment) {
                    var bucket = acc.baitCounts[preferred.id] ?? (0, preferred)
                    bucket.count += max(1, entry.quantity)
                    bucket.bait = preferred
                    acc.baitCounts[preferred.id] = bucket
                }
                let caption = trip.spot?.name.trimmingCharacters(in: .whitespacesAndNewlines)
                let photo = InsightsCatchPhotoRef(
                    id: entry.id,
                    photoFileName: entry.photoFileName,
                    photoURL: entry.photoURL,
                    photoAssetName: entry.photoAssetName,
                    caption: (caption?.isEmpty == false) ? caption : nil
                )
                if photo.hasDisplayablePhoto {
                    acc.photos.append(photo)
                }
                acc.fallbackName = entry.speciesName
                acc.fallbackAsset = FishSpeciesCatalog.illustrationAssetName(for: entry)
                map[key] = acc
            }
        }

        func preferredBaits(from acc: Acc?) -> [InsightsPreferredBait] {
            guard let acc else { return [] }
            return acc.baitCounts.values
                .sorted { lhs, rhs in
                    if lhs.count != rhs.count { return lhs.count > rhs.count }
                    return lhs.bait.title < rhs.bait.title
                }
                .prefix(3)
                .map(\.bait)
        }

        var atlas: [InsightsSpeciesStat] = FishSpeciesCatalog.all.map { species in
            let key = "species.\(species.id)"
            let acc = map[key]
            let quantity = acc?.quantity ?? 0
            return InsightsSpeciesStat(
                id: key,
                speciesID: species.id,
                name: species.name,
                assetName: species.assetName,
                group: species.group,
                catalogNumber: species.catalogNumber,
                isUnlocked: quantity > 0,
                catchQuantity: quantity,
                eventCount: acc?.events ?? 0,
                tripCount: acc?.tripIDs.count ?? 0,
                lengthsCm: acc?.lengths ?? [],
                weightsKg: acc?.weights ?? [],
                photos: acc?.photos.reversed() ?? [],
                firstCaughtAt: acc?.firstCaughtAt,
                lastCaughtAt: acc?.lastCaughtAt,
                preferredBaits: preferredBaits(from: acc)
            )
        }

        // Extra logged entries that are not in the catalog (unknown / custom).
        let catalogKeys = Set(FishSpeciesCatalog.all.map { "species.\($0.id)" })
        let extras = map.keys
            .filter { !catalogKeys.contains($0) }
            .compactMap { key -> InsightsSpeciesStat? in
                guard let acc = map[key], acc.quantity > 0 else { return nil }
                return InsightsSpeciesStat(
                    id: key,
                    speciesID: nil,
                    name: acc.fallbackName ?? "Unknown",
                    assetName: acc.fallbackAsset ?? FishSpeciesCatalog.unknownIllustrationAsset,
                    group: .otherCatches,
                    catalogNumber: nil,
                    isUnlocked: true,
                    catchQuantity: acc.quantity,
                    eventCount: acc.events,
                    tripCount: acc.tripIDs.count,
                    lengthsCm: acc.lengths,
                    weightsKg: acc.weights,
                    photos: acc.photos.reversed(),
                    firstCaughtAt: acc.firstCaughtAt,
                    lastCaughtAt: acc.lastCaughtAt,
                    preferredBaits: preferredBaits(from: acc)
                )
            }
            .sorted { $0.catchQuantity > $1.catchQuantity }

        return atlas + extras
    }

    private static func preferredBait(
        for entry: CatchEntry,
        lureBySegment: [String: LureRef]
    ) -> InsightsPreferredBait? {
        if let categoryID = entry.baitCategoryID,
           let category = BaitCategory(rawValue: categoryID) {
            return InsightsPreferredBait(
                id: category.rawValue,
                title: category.title,
                category: category
            )
        }
        if let lure = lureBySegment[entry.lureSegmentID], !lure.isUnrecorded {
            if let category = lure.category {
                return InsightsPreferredBait(
                    id: category.rawValue,
                    title: category.title,
                    category: category
                )
            }
            let name = lure.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty {
                return InsightsPreferredBait(
                    id: "custom.\(name.lowercased())",
                    title: name,
                    category: .other
                )
            }
        }
        if let baitName = entry.baitName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !baitName.isEmpty {
            return InsightsPreferredBait(
                id: "custom.\(baitName.lowercased())",
                title: baitName,
                category: .other
            )
        }
        return nil
    }

    private static func makeConditionBuckets(
        trips: [TripSession],
        weatherByTripID: [String: WeatherSnapshotPayload]
    ) -> [InsightsConditionBucket] {
        struct Acc {
            var title: String
            var subtitle: String
            var trips: Int = 0
            var quantity: Int = 0
            var seconds: TimeInterval = 0
            var covered: Int = 0
        }

        var map: [String: Acc] = [:]
        for trip in trips {
            let snapshot = weatherByTripID[trip.id]
            let values = snapshot?.confirmedData ?? snapshot?.rawData
            let key: String
            let title: String
            let subtitle: String
            if let condition = values?.condition?.trimmingCharacters(in: .whitespacesAndNewlines),
               !condition.isEmpty {
                key = "condition.\(condition.lowercased())"
                title = condition
                if let fetchedAt = snapshot?.fetchedAt {
                    subtitle = "Sampled \(shortDate(fetchedAt))"
                } else {
                    subtitle = snapshot?.dataOriginLabel ?? "Weather linked"
                }
            } else {
                key = "condition.uncovered"
                title = "No weather linked"
                subtitle = "Trip ended without a confirmed snapshot"
            }

            var acc = map[key] ?? Acc(title: title, subtitle: subtitle)
            acc.trips += 1
            acc.quantity += catchQuantity(in: trip)
            acc.seconds += TripTimelineCalculator.effectiveFishingSeconds(trip: trip)
            if snapshot != nil { acc.covered += 1 }
            map[key] = acc
        }

        return map.map { key, acc in
            InsightsConditionBucket(
                id: key,
                title: acc.title,
                subtitle: acc.subtitle,
                tripCount: acc.trips,
                catchQuantity: acc.quantity,
                effectiveFishingSeconds: acc.seconds,
                catchRatePerHour: ratePerHour(quantity: acc.quantity, effectiveSeconds: acc.seconds),
                weatherCoverageCount: acc.covered
            )
        }
        .sorted { $0.tripCount > $1.tripCount }
    }

    private static func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "MMM d · h:mm a"
        return formatter.string(from: date)
    }
}

private extension String {
    var nilIfEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
