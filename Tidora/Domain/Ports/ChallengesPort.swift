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
    var requiredMethodName: String?
    var requiredBaitCategoryID: String?
    var submitGraceHours: Int
}

struct ChallengeSubmitPayload: Equatable {
    var confirmEmpty: Bool
    var tripID: String?
    var recordedCatchCount: Int?
    var longestCatchCm: Double?
    var effectiveFishingSeconds: TimeInterval?
    var catchesPerHour: Double?
    var methodSummary: String?
    var baitSummary: String?
    var weatherSummary: String?
}

struct ChallengeCatchItem: Decodable, Equatable, Identifiable {
    var id: String
    var speciesID: String?
    var speciesName: String
    var isUnknownSpecies: Bool
    var quantity: Int
    var lengthCm: Double?
    var weightKg: Double?
    var photoFileName: String?
    var photoURL: String?
    var caughtAt: Date?
    var methodName: String?
    var baitName: String?

    var hasRealPhoto: Bool {
        if let photoFileName, !photoFileName.isEmpty { return true }
        if let photoURL, !photoURL.isEmpty { return true }
        return false
    }

    enum CodingKeys: String, CodingKey {
        case id, speciesID, speciesName, isUnknownSpecies, quantity
        case lengthCm, weightKg, photoFileName, photoURL, caughtAt, methodName, baitName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawID = try container.decodeIfPresent(String.self, forKey: .id)
        id = (rawID?.isEmpty == false) ? rawID! : UUID().uuidString
        speciesID = try container.decodeIfPresent(String.self, forKey: .speciesID)
        speciesName = try container.decodeIfPresent(String.self, forKey: .speciesName) ?? "Unknown"
        isUnknownSpecies = try container.decodeIfPresent(Bool.self, forKey: .isUnknownSpecies) ?? false
        quantity = max(1, try container.decodeIfPresent(Int.self, forKey: .quantity) ?? 1)
        lengthCm = try container.decodeIfPresent(Double.self, forKey: .lengthCm)
        weightKg = try container.decodeIfPresent(Double.self, forKey: .weightKg)
        photoFileName = try container.decodeIfPresent(String.self, forKey: .photoFileName)
        photoURL = try container.decodeIfPresent(String.self, forKey: .photoURL)
        caughtAt = try container.decodeIfPresent(Date.self, forKey: .caughtAt)
        methodName = try container.decodeIfPresent(String.self, forKey: .methodName)
        baitName = try container.decodeIfPresent(String.self, forKey: .baitName)
    }

    init(
        id: String,
        speciesID: String? = nil,
        speciesName: String,
        isUnknownSpecies: Bool = false,
        quantity: Int = 1,
        lengthCm: Double? = nil,
        weightKg: Double? = nil,
        photoFileName: String? = nil,
        photoURL: String? = nil,
        caughtAt: Date? = nil,
        methodName: String? = nil,
        baitName: String? = nil
    ) {
        self.id = id
        self.speciesID = speciesID
        self.speciesName = speciesName
        self.isUnknownSpecies = isUnknownSpecies
        self.quantity = max(1, quantity)
        self.lengthCm = lengthCm
        self.weightKg = weightKg
        self.photoFileName = photoFileName
        self.photoURL = photoURL
        self.caughtAt = caughtAt
        self.methodName = methodName
        self.baitName = baitName
    }
}

struct ChallengeCatchesPayload: Decodable, Equatable {
    var participantID: String
    var displayName: String
    var tripID: String?
    var catches: [ChallengeCatchItem]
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
    func earlySettle(challengeID: String, payload: ChallengeSubmitPayload) async throws -> FishingChallenge
    func cancelChallenge(id: String) async throws -> FishingChallenge
    func leaveChallenge(id: String) async throws -> FishingChallenge
    func kickParticipant(challengeID: String, userID: String) async throws -> FishingChallenge
    func fetchChallenge(id: String) async throws -> FishingChallenge
    func fetchCatches(challengeID: String, participantUserID: String) async throws -> ChallengeCatchesPayload
    /// In-memory / local cache lookup (no network).
    func cachedChallenge(id: String) -> FishingChallenge?
    /// Cached list for instant UI before / without a network refresh.
    func cachedList() -> [FishingChallenge]
    /// Upsert one challenge into the local cache (e.g. keep a pending application).
    func upsertCachedChallenge(_ challenge: FishingChallenge)
}
