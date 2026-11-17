import Foundation

struct ChallengeCreatePayload: Equatable {
    var name: String
    var hostDisplayName: String
    var joinMode: ChallengeJoinMode
    var areaMode: ChallengeAreaMode
    var areaLabel: String
    var startsAt: Date
    var endsAt: Date
    var speciesScope: ChallengeSpeciesScope
    var speciesNames: [String]
    var requiresCatchPhoto: Bool
    var requiresMeasurePhoto: Bool
    var submitGraceHours: Int
}

struct ChallengeSubmitPayload: Equatable {
    var confirmEmpty: Bool
    var tripID: String?
    var recordedCatchCount: Int?
    var longestCatchCm: Double?
    var effectiveFishingSeconds: TimeInterval?
    var catchesPerHour: Double?
}

protocol ChallengesPort {
    /// Merged mine + discover list used by the Challenges UI.
    func refreshLists() async throws -> [FishingChallenge]
    func createChallenge(_ payload: ChallengeCreatePayload) async throws -> FishingChallenge
    func join(inviteCode: String, displayName: String) async throws -> FishingChallenge
    func apply(challengeID: String, displayName: String, message: String?) async throws -> FishingChallenge
    func acceptApplication(challengeID: String, applicationID: String) async throws -> FishingChallenge
    func declineApplication(challengeID: String, applicationID: String) async throws -> FishingChallenge
    func confirmRules(challengeID: String) async throws -> FishingChallenge
    func submit(challengeID: String, payload: ChallengeSubmitPayload) async throws -> FishingChallenge
    func cancelChallenge(id: String) async throws -> FishingChallenge
    func leaveChallenge(id: String) async throws -> FishingChallenge
    func kickParticipant(challengeID: String, userID: String) async throws -> FishingChallenge
    func fetchChallenge(id: String) async throws -> FishingChallenge
    /// In-memory / local cache lookup (no network).
    func cachedChallenge(id: String) -> FishingChallenge?
    /// Cached list for instant UI before / without a network refresh.
    func cachedList() -> [FishingChallenge]
}
