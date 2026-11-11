import Foundation

enum TripTimelineCalculator {
    static func effectiveFishingSeconds(
        trip: TripSession,
        referenceDate: Date = Date()
    ) -> TimeInterval {
        let end = trip.endedAt ?? referenceDate
        let span = max(0, end.timeIntervalSince(trip.startedAt))
        let paused = pausedSeconds(in: trip.pauses, from: trip.startedAt, to: end)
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

    static func catchCount(for segmentID: String, in trip: TripSession) -> Int {
        trip.catches.filter { $0.lureSegmentID == segmentID }.count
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
