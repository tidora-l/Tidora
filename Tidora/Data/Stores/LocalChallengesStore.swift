import Foundation

/// Local JSON cache for challenges. Not used as the primary ChallengesPort after remote wiring.
final class LocalChallengesStore {
    private let jsonStore: LocalJSONFileStore
    private let fileName = "fishing_challenges.json"

    init(jsonStore: LocalJSONFileStore? = nil) {
        // Default args are nonisolated; construct MainActor store in the body.
        self.jsonStore = jsonStore ?? LocalJSONFileStore()
    }

    func loadChallenges() throws -> [FishingChallenge] {
        try jsonStore.read([FishingChallenge].self, from: fileName) ?? []
    }

    func upsertChallenge(_ challenge: FishingChallenge) throws {
        var challenges = try loadChallenges()
        var next = challenge
        next.updatedAt = Date()
        if let index = challenges.firstIndex(where: { $0.id == next.id }) {
            challenges[index] = next
        } else {
            challenges.insert(next, at: 0)
        }
        try jsonStore.write(challenges, to: fileName)
    }

    func replaceAllChallenges(_ challenges: [FishingChallenge]) throws {
        try jsonStore.write(challenges, to: fileName)
    }

    func deleteChallenge(id: String) throws {
        var challenges = try loadChallenges()
        challenges.removeAll { $0.id == id }
        try jsonStore.write(challenges, to: fileName)
    }

    func challenge(id: String) throws -> FishingChallenge? {
        try loadChallenges().first { $0.id == id }
    }

    func challenge(inviteCode: String) throws -> FishingChallenge? {
        let code = inviteCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !code.isEmpty else { return nil }
        return try loadChallenges().first { $0.inviteCode.uppercased() == code }
    }
}
