import Foundation

enum TripTimelineCalculator {
    /// Wall-clock start used for effective fishing / PK active time.
    /// Challenge trips waiting for method/bait setup return nil (0 effective seconds).
    static func effectiveFishingStart(for trip: TripSession) -> Date? {
        if trip.challengeID != nil {
            return trip.challengeEffectiveStartedAt
        }
        return trip.startedAt
    }

    static func effectiveFishingSeconds(
        trip: TripSession,
        referenceDate: Date = Date()
    ) -> TimeInterval {
        guard let start = effectiveFishingStart(for: trip) else { return 0 }
        let end = trip.endedAt ?? referenceDate
        guard end > start else { return 0 }
        let span = max(0, end.timeIntervalSince(start))
        let paused = pausedSeconds(in: trip.pauses, from: start, to: end)
        return max(0, span - paused)
    }

    static func totalSpanSeconds(
        trip: TripSession,
        referenceDate: Date = Date()
    ) -> TimeInterval {
        let end = trip.endedAt ?? referenceDate
        return max(0, end.timeIntervalSince(trip.startedAt))
    }

    static func segmentEffectiveSeconds(
        segment: LureSegment,
        pauses: [PauseInterval],
        referenceDate: Date = Date()
    ) -> TimeInterval {
        let end = segment.endedAt ?? referenceDate
        let span = max(0, end.timeIntervalSince(segment.startedAt))
        let paused = pausedSeconds(in: pauses, from: segment.startedAt, to: end)
        return max(0, span - paused)
    }

    static func methodSegmentEffectiveSeconds(
        segment: MethodSegment,
        pauses: [PauseInterval],
        referenceDate: Date = Date()
    ) -> TimeInterval {
        let end = segment.endedAt ?? referenceDate
        let span = max(0, end.timeIntervalSince(segment.startedAt))
        let paused = pausedSeconds(in: pauses, from: segment.startedAt, to: end)
        return max(0, span - paused)
    }

    static func catchCount(for segmentID: String, in trip: TripSession) -> Int {
        trip.catches
            .filter { $0.lureSegmentID == segmentID }
            .reduce(0) { $0 + max(1, $1.quantity) }
    }

    static func catchCount(forMethodSegment segment: MethodSegment, in trip: TripSession, referenceDate: Date = Date()) -> Int {
        let end = segment.endedAt ?? referenceDate
        return trip.catches
            .filter { $0.caughtAt >= segment.startedAt && $0.caughtAt <= end }
            .reduce(0) { $0 + max(1, $1.quantity) }
    }

    static func segmentID(for catchTime: Date, in trip: TripSession) -> String? {
        trip.segments.first { segment in
            let end = segment.endedAt ?? .distantFuture
            return catchTime >= segment.startedAt && catchTime <= end
        }?.id
    }

    static func makeRecap(trip: TripSession, referenceDate: Date = Date()) -> TripRecap {
        let effective = effectiveFishingSeconds(trip: trip, referenceDate: referenceDate)
        let span = totalSpanSeconds(trip: trip, referenceDate: referenceDate)
        let totalCatchCount = trip.catches.count
        let rate = effective > 0 ? Double(totalCatchCount) / (effective / 3600.0) : 0

        var statsByLure: [String: LureEffectiveness] = [:]
        for segment in trip.segments {
            let seconds = segmentEffectiveSeconds(
                segment: segment,
                pauses: trip.pauses,
                referenceDate: referenceDate
            )
            let segmentCatchCount = Self.catchCount(for: segment.id, in: trip)
            var current = statsByLure[segment.lure.id] ?? LureEffectiveness(
                lure: segment.lure,
                effectiveSeconds: 0,
                catchCount: 0
            )
            current.effectiveSeconds += seconds
            current.catchCount += segmentCatchCount
            statsByLure[segment.lure.id] = current
        }

        let timeline = trip.segments.map { segment in
            let seconds = segmentEffectiveSeconds(
                segment: segment,
                pauses: trip.pauses,
                referenceDate: referenceDate
            )
            let segmentCatchCount = Self.catchCount(for: segment.id, in: trip)
            return "\(segment.lure.name): \(formatDuration(seconds)), \(segmentCatchCount) catch(es)"
        }

        return TripRecap(
            tripID: trip.id,
            totalSpanSeconds: span,
            effectiveFishingSeconds: effective,
            catchCount: totalCatchCount,
            catchesPerHour: rate,
            lureStats: Array(statsByLure.values).sorted { $0.effectiveSeconds > $1.effectiveSeconds },
            timelineNotes: timeline
        )
    }

    static func formatDuration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    /// Active fishing intervals between effective start and end, excluding pauses.
    static func activeIntervals(
        trip: TripSession,
        referenceDate: Date = Date()
    ) -> [(start: Date, end: Date)] {
        guard let fishingStart = effectiveFishingStart(for: trip) else { return [] }
        let tripEnd = trip.endedAt ?? referenceDate
        guard tripEnd > fishingStart else { return [] }

        var cursor = fishingStart
        var intervals: [(start: Date, end: Date)] = []
        let pauses = trip.pauses.sorted { $0.startedAt < $1.startedAt }

        for pause in pauses {
            let pauseStart = min(max(pause.startedAt, fishingStart), tripEnd)
            let pauseEnd = min(max(pause.endedAt ?? tripEnd, fishingStart), tripEnd)
            if pauseStart > cursor {
                intervals.append((cursor, pauseStart))
            }
            cursor = max(cursor, pauseEnd)
        }

        if cursor < tripEnd {
            intervals.append((cursor, tripEnd))
        }
        return intervals.filter { $0.end > $0.start }
    }

    static func pauseIntervals(
        trip: TripSession,
        referenceDate: Date = Date()
    ) -> [(start: Date, end: Date)] {
        let tripEnd = trip.endedAt ?? referenceDate
        return trip.pauses
            .map { pause in
                (
                    start: min(max(pause.startedAt, trip.startedAt), tripEnd),
                    end: min(max(pause.endedAt ?? tripEnd, trip.startedAt), tripEnd)
                )
            }
            .filter { $0.end > $0.start }
            .sorted { $0.start < $1.start }
    }

    private static func pausedSeconds(
        in pauses: [PauseInterval],
        from start: Date,
        to end: Date
    ) -> TimeInterval {
        pauses.reduce(0) { partial, pause in
            let pauseEnd = pause.endedAt ?? end
            let overlapStart = max(start, pause.startedAt)
            let overlapEnd = min(end, pauseEnd)
            guard overlapEnd > overlapStart else { return partial }
            return partial + overlapEnd.timeIntervalSince(overlapStart)
        }
    }
}
