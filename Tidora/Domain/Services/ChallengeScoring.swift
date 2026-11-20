import Foundation

enum ChallengeScoring {
    static func makeInviteCode(length: Int = 6) -> String {
        let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return String((0..<length).map { _ in alphabet.randomElement()! })
    }

    static func recordedCatchCount(
        trip: TripSession,
        challenge: FishingChallenge
    ) -> Int {
        trip.catches.reduce(0) { partial, entry in
            guard isCatchInWindow(entry.caughtAt, challenge: challenge) else { return partial }
            if challenge.speciesScope == .specified, !challenge.speciesNames.isEmpty {
                let allowed = Set(challenge.speciesNames.map { $0.lowercased() })
                guard allowed.contains(entry.speciesName.lowercased()) else { return partial }
            }
            return partial + max(1, entry.quantity)
        }
    }

    static func longestCatchCm(trip: TripSession, challenge: FishingChallenge) -> Double? {
        let lengths = trip.catches.compactMap { entry -> Double? in
            guard isCatchInWindow(entry.caughtAt, challenge: challenge) else { return nil }
            return entry.lengthCm
        }
        return lengths.max()
    }

    static func isCatchInWindow(_ date: Date, challenge: FishingChallenge) -> Bool {
        date >= challenge.startsAt && date <= challenge.endsAt
    }

    static func buildSubmission(
        participant: ChallengeParticipant,
        trip: TripSession?,
        challenge: FishingChallenge,
        confirmEmpty: Bool,
        weatherSummary: String? = nil
    ) -> ChallengeParticipant {
        var next = participant
        next.submittedAt = Date()
        next.tripID = trip?.id

        guard let trip else {
            next.submissionState = confirmEmpty ? .submittedEmpty : .notSubmitted
            next.recordedCatchCount = confirmEmpty ? 0 : nil
            next.longestCatchCm = nil
            next.effectiveFishingSeconds = nil
            next.catchesPerHour = nil
            next.methodSummary = nil
            next.baitSummary = nil
            next.weatherSummary = nil
            return next
        }

        let count = recordedCatchCount(trip: trip, challenge: challenge)
        let effective = TripTimelineCalculator.effectiveFishingSeconds(trip: trip)
        next.recordedCatchCount = count
        next.longestCatchCm = longestCatchCm(trip: trip, challenge: challenge)
        next.effectiveFishingSeconds = effective
        if effective > 0 {
            next.catchesPerHour = Double(count) / (effective / 3600.0)
        } else {
            next.catchesPerHour = nil
        }
        next.submissionState = count == 0 ? .submittedEmpty : .submitted
        let context = tripContext(trip: trip, weatherSummary: weatherSummary)
        next.methodSummary = context.methodSummary
        next.baitSummary = context.baitSummary
        next.weatherSummary = context.weatherSummary
        return next
    }

    static func tripContext(
        trip: TripSession,
        weatherSummary: String? = nil
    ) -> (methodSummary: String?, baitSummary: String?, weatherSummary: String?) {
        var methods: [String] = []
        var seenMethods = Set<String>()
        let pushMethod: (String?) -> Void = { raw in
            guard let name = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return }
            let key = name.lowercased()
            guard !seenMethods.contains(key) else { return }
            seenMethods.insert(key)
            methods.append(name)
        }
        pushMethod(trip.methodName)
        for entry in trip.catches {
            pushMethod(entry.methodName)
        }

        var baits: [String] = []
        var seenBaits = Set<String>()
        let pushBait: (String?) -> Void = { raw in
            guard let name = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return }
            let key = name.lowercased()
            guard key != "not recorded", !seenBaits.contains(key) else { return }
            seenBaits.insert(key)
            baits.append(name)
        }
        for segment in trip.segments {
            guard !segment.lure.isUnrecorded else { continue }
            pushBait(segment.lure.name)
        }
        for entry in trip.catches {
            pushBait(entry.baitName)
        }

        let weather = weatherSummary?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            ?? trip.weatherNote?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty

        return (
            methods.isEmpty ? nil : methods.joined(separator: ", "),
            baits.isEmpty ? nil : baits.joined(separator: ", "),
            weather
        )
    }

    static func decideResult(challenge: FishingChallenge) -> ChallengeResultSnapshot? {
        guard let host = challenge.host, let challenger = challenge.challenger else { return nil }
        guard host.isSubmitted, challenger.isSubmitted else { return nil }

        let hostCount = host.recordedCatchCount ?? 0
        let challengerCount = challenger.recordedCatchCount ?? 0
        let isDraw = hostCount == challengerCount
        let winnerID: String?
        if isDraw {
            winnerID = nil
        } else if hostCount > challengerCount {
            winnerID = host.id
        } else {
            winnerID = challenger.id
        }

        return ChallengeResultSnapshot(
            decidedAt: Date(),
            winnerParticipantID: winnerID,
            isDraw: isDraw,
            hostRecordedCatches: hostCount,
            challengerRecordedCatches: challengerCount
        )
    }
}

private extension String {
    var nilIfEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
