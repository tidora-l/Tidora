import Foundation

/// Remote-backed Challenges store with a local JSON cache for offline reads.
@MainActor
final class RemoteChallengesStore: ChallengesPort {
    private let remote: ChallengesRemote
    private let localCache: LocalChallengesStore
    private var memory: [String: FishingChallenge] = [:]

    init(remote: ChallengesRemote, localCache: LocalChallengesStore? = nil) {
        self.remote = remote
        let cache = localCache ?? LocalChallengesStore()
        self.localCache = cache
        if let cached = try? cache.loadChallenges() {
            for item in cached {
                memory[item.id] = item
            }
        }
    }

    func refreshLists() async throws -> [FishingChallenge] {
        async let mineTask = remote.fetchMine()
        async let discoverTask = remote.fetchDiscover()
        let mine = try await mineTask
        let discover = try await discoverTask

        // Discover first, then mine wins — mine carries the signed-in angler's
        // participation / pending applications that public discover often strips.
        var merged: [String: FishingChallenge] = [:]
        for item in discover {
            merged[item.id] = item
        }
        for item in mine {
            merged[item.id] = item
        }
        // Keep richer local application lists if a refresh payload omitted them.
        for (id, previous) in memory {
            guard var current = merged[id] else { continue }
            if current.applications.isEmpty, !previous.applications.isEmpty {
                current.applications = previous.applications
                merged[id] = current
            }
        }
        let list = Array(merged.values)
        memory = merged
        try? localCache.replaceAllChallenges(list)
        return list
    }

    func createChallenge(_ payload: ChallengeCreatePayload) async throws -> FishingChallenge {
        let challenge = try await remote.create(payload)
        remember(challenge)
        return challenge
    }

    func join(inviteCode: String, displayName: String) async throws -> FishingChallenge {
        let challenge = try await remote.join(inviteCode: inviteCode, displayName: displayName)
        remember(challenge)
        return challenge
    }

    func apply(challengeID: String, displayName: String, message: String?) async throws -> FishingChallenge {
        let challenge = try await remote.apply(
            challengeID: challengeID,
            displayName: displayName,
            message: message
        )
        remember(challenge)
        return challenge
    }

    func acceptApplication(challengeID: String, applicationID: String) async throws -> FishingChallenge {
        let challenge = try await remote.acceptApplication(
            challengeID: challengeID,
            applicationID: applicationID
        )
        remember(challenge)
        return challenge
    }

    func declineApplication(challengeID: String, applicationID: String) async throws -> FishingChallenge {
        let challenge = try await remote.declineApplication(
            challengeID: challengeID,
            applicationID: applicationID
        )
        remember(challenge)
        return challenge
    }

    func confirmRules(challengeID: String) async throws -> FishingChallenge {
        let challenge = try await remote.confirmRules(challengeID: challengeID)
        remember(challenge)
        return challenge
    }

    func submit(challengeID: String, payload: ChallengeSubmitPayload) async throws -> FishingChallenge {
        let challenge = try await remote.submit(challengeID: challengeID, payload: payload)
        remember(challenge)
        return challenge
    }

    func earlySettle(challengeID: String, payload: ChallengeSubmitPayload) async throws -> FishingChallenge {
        let challenge = try await remote.earlySettle(challengeID: challengeID, payload: payload)
        remember(challenge)
        return challenge
    }

    func cancelChallenge(id: String) async throws -> FishingChallenge {
        let challenge = try await remote.cancel(challengeID: id)
        remember(challenge)
        return challenge
    }

    func leaveChallenge(id: String) async throws -> FishingChallenge {
        let challenge = try await remote.leave(challengeID: id)
        // Leaver is no longer a participant; drop local copy so matchup UI clears.
        forget(id: id)
        // Keep host-side snapshot in memory only if somehow same device — refresh will reconcile.
        _ = challenge
        return challenge
    }

    func kickParticipant(challengeID: String, userID: String) async throws -> FishingChallenge {
        let challenge = try await remote.kick(challengeID: challengeID, userID: userID)
        remember(challenge)
        return challenge
    }

    func fetchChallenge(id: String) async throws -> FishingChallenge {
        let challenge = try await remote.fetchChallenge(id: id)
        remember(challenge)
        return challenge
    }

    func fetchCatches(challengeID: String, participantUserID: String) async throws -> ChallengeCatchesPayload {
        try await remote.fetchCatches(challengeID: challengeID, participantUserID: participantUserID)
    }

    func cachedChallenge(id: String) -> FishingChallenge? {
        if let memory = memory[id] {
            return memory
        }
        return try? localCache.challenge(id: id)
    }

    func cachedList() -> [FishingChallenge] {
        if !memory.isEmpty {
            return Array(memory.values)
        }
        return (try? localCache.loadChallenges()) ?? []
    }

    func upsertCachedChallenge(_ challenge: FishingChallenge) {
        remember(challenge)
    }

    private func remember(_ challenge: FishingChallenge) {
        memory[challenge.id] = challenge
        try? localCache.upsertChallenge(challenge)
    }

    private func forget(id: String) {
        memory.removeValue(forKey: id)
        try? localCache.deleteChallenge(id: id)
    }
}
