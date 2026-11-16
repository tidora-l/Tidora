import Foundation

enum ChallengeJoinMode: String, Codable, CaseIterable, Identifiable, Equatable {
    case inviteOnly
    case openApplications

    var id: String { rawValue }

    var title: String {
        switch self {
        case .inviteOnly: return "Invite code"
        case .openApplications: return "Public"
        }
    }

    var subtitle: String {
        switch self {
        case .inviteOnly:
            return "Private matchup. Friends join with your invite code."
        case .openApplications:
            return "Listed publicly. Other anglers can request to join; you approve one."
        }
    }
}

enum ChallengeAreaMode: String, Codable, CaseIterable, Identifiable, Equatable {
    case sameArea
    case remoteOK

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sameArea: return "Same general area"
        case .remoteOK: return "Remote OK"
        }
    }
}

enum ChallengeWinRule: String, Codable, CaseIterable, Identifiable, Equatable {
    case mostCatches
    // Reserved for later: longestCatch

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mostCatches: return "Most catches"
        }
    }

    var shortTitle: String { title }
}

enum ChallengeSpeciesScope: String, Codable, CaseIterable, Identifiable, Equatable {
    case anySpecies
    case specified

    var id: String { rawValue }

    var title: String {
        switch self {
        case .anySpecies: return "Any species"
        case .specified: return "Specified species"
        }
    }
}

enum ChallengeLifecycleStatus: String, Codable, Equatable {
    case recruiting
    case upcoming
    case live
    case awaitingResults
    case completed
    case cancelled

    var title: String {
        switch self {
        case .recruiting: return "Recruiting"
        case .upcoming: return "Upcoming"
        case .live: return "Live"
        case .awaitingResults: return "Awaiting results"
        case .completed: return "Completed"
        case .cancelled: return "Cancelled"
        }
    }
}

enum ChallengeParticipantRole: String, Codable, Equatable {
    case host
    case challenger
}

enum ChallengeSubmissionState: String, Codable, Equatable {
    case notSubmitted
    case submittedEmpty
    case submitted
}

struct ChallengeParticipant: Codable, Equatable, Identifiable {
    var id: String
    var displayName: String
    var role: ChallengeParticipantRole
    var joinedAt: Date
    var rulesConfirmedAt: Date?
    var tripID: String?
    var submissionState: ChallengeSubmissionState
    var submittedAt: Date?
    /// Snapshot of recorded catches counted for this challenge (immutable after submit).
    var recordedCatchCount: Int?
    var longestCatchCm: Double?
    var effectiveFishingSeconds: TimeInterval?
    var catchesPerHour: Double?

    var hasConfirmedRules: Bool { rulesConfirmedAt != nil }

    var isSubmitted: Bool {
        submissionState == .submitted || submissionState == .submittedEmpty
    }

    /// True once a challenge trip is linked or a score was published.
    var hasStartedFishing: Bool {
        tripID != nil || isSubmitted
    }
}

struct ChallengeApplication: Codable, Equatable, Identifiable {
    var id: String
    var applicantID: String
    var displayName: String
    var message: String?
    var createdAt: Date
    var status: ChallengeApplicationStatus
}

enum ChallengeApplicationStatus: String, Codable, Equatable {
    case pending
    case accepted
    case declined
}

struct ChallengeResultSnapshot: Codable, Equatable {
    var decidedAt: Date
    var winnerParticipantID: String?
    var isDraw: Bool
    var hostRecordedCatches: Int
    var challengerRecordedCatches: Int
}

struct FishingChallenge: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var inviteCode: String
    var hostUserID: String
    var hostDisplayName: String
    var joinMode: ChallengeJoinMode
    var areaMode: ChallengeAreaMode
    var areaLabel: String
    var winRule: ChallengeWinRule
    var speciesScope: ChallengeSpeciesScope
    var speciesNames: [String]
    var requiresCatchPhoto: Bool
    var requiresMeasurePhoto: Bool
    var startsAt: Date
    var endsAt: Date
    /// Hours after endsAt allowed for result submission.
    var submitGraceHours: Int
    var participants: [ChallengeParticipant]
    var applications: [ChallengeApplication]
    var result: ChallengeResultSnapshot?
    var rulesVersion: Int
    var createdAt: Date
    var updatedAt: Date
    var isCancelled: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, inviteCode, hostUserID, hostDisplayName
        case joinMode, areaMode, areaLabel, winRule, speciesScope, speciesNames
        case requiresCatchPhoto, requiresMeasurePhoto, startsAt, endsAt
        case submitGraceHours, participants, applications, result
        case rulesVersion, createdAt, updatedAt, isCancelled
    }

    init(
        id: String,
        name: String,
        inviteCode: String,
        hostUserID: String,
        hostDisplayName: String,
        joinMode: ChallengeJoinMode,
        areaMode: ChallengeAreaMode,
        areaLabel: String,
        winRule: ChallengeWinRule,
        speciesScope: ChallengeSpeciesScope,
        speciesNames: [String],
        requiresCatchPhoto: Bool,
        requiresMeasurePhoto: Bool,
        startsAt: Date,
        endsAt: Date,
        submitGraceHours: Int,
        participants: [ChallengeParticipant],
        applications: [ChallengeApplication],
        result: ChallengeResultSnapshot?,
        rulesVersion: Int,
        createdAt: Date,
        updatedAt: Date,
        isCancelled: Bool
    ) {
        self.id = id
        self.name = name
        self.inviteCode = inviteCode
        self.hostUserID = hostUserID
        self.hostDisplayName = hostDisplayName
        self.joinMode = joinMode
        self.areaMode = areaMode
        self.areaLabel = areaLabel
        self.winRule = winRule
        self.speciesScope = speciesScope
        self.speciesNames = speciesNames
        self.requiresCatchPhoto = requiresCatchPhoto
        self.requiresMeasurePhoto = requiresMeasurePhoto
        self.startsAt = startsAt
        self.endsAt = endsAt
        self.submitGraceHours = submitGraceHours
        self.participants = participants
        self.applications = applications
        self.result = result
        self.rulesVersion = rulesVersion
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isCancelled = isCancelled
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        inviteCode = try container.decode(String.self, forKey: .inviteCode)
        hostUserID = try container.decode(String.self, forKey: .hostUserID)
        hostDisplayName = try container.decode(String.self, forKey: .hostDisplayName)
        joinMode = try container.decode(ChallengeJoinMode.self, forKey: .joinMode)
        areaMode = try container.decode(ChallengeAreaMode.self, forKey: .areaMode)
        areaLabel = try container.decode(String.self, forKey: .areaLabel)
        winRule = try container.decode(ChallengeWinRule.self, forKey: .winRule)
        speciesScope = try container.decode(ChallengeSpeciesScope.self, forKey: .speciesScope)
        // Server may historically emit `{}` for empty jsonb arrays.
        if let names = try? container.decode([String].self, forKey: .speciesNames) {
            speciesNames = names
        } else {
            speciesNames = []
        }
        requiresCatchPhoto = try container.decode(Bool.self, forKey: .requiresCatchPhoto)
        requiresMeasurePhoto = try container.decode(Bool.self, forKey: .requiresMeasurePhoto)
        startsAt = try container.decode(Date.self, forKey: .startsAt)
        endsAt = try container.decode(Date.self, forKey: .endsAt)
        submitGraceHours = try container.decode(Int.self, forKey: .submitGraceHours)
        participants = try container.decodeIfPresent([ChallengeParticipant].self, forKey: .participants) ?? []
        applications = try container.decodeIfPresent([ChallengeApplication].self, forKey: .applications) ?? []
        result = try container.decodeIfPresent(ChallengeResultSnapshot.self, forKey: .result)
        rulesVersion = try container.decode(Int.self, forKey: .rulesVersion)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        isCancelled = try container.decode(Bool.self, forKey: .isCancelled)
    }

    var capacity: Int { 2 }

    var openSlots: Int {
        max(0, capacity - participants.count)
    }

    var host: ChallengeParticipant? {
        participants.first { $0.role == .host }
    }

    var challenger: ChallengeParticipant? {
        participants.first { $0.role == .challenger }
    }

    var isFull: Bool { participants.count >= capacity }

    var submitDeadline: Date {
        Calendar.current.date(byAdding: .hour, value: submitGraceHours, to: endsAt) ?? endsAt
    }

    func lifecycleStatus(at now: Date = Date()) -> ChallengeLifecycleStatus {
        if isCancelled { return .cancelled }
        if let result, result.decidedAt <= now { return .completed }
        if now < startsAt {
            return isFull ? .upcoming : .recruiting
        }
        if now <= endsAt {
            return .live
        }
        if result != nil {
            return .completed
        }
        return .awaitingResults
    }

    func participant(userID: String) -> ChallengeParticipant? {
        participants.first { $0.id == userID }
    }

    func canHostCancel(userID: String) -> Bool {
        guard !isCancelled, result == nil else { return false }
        guard hostUserID == userID else { return false }
        return !participants.contains(where: \.hasStartedFishing)
    }

    func canChallengerLeave(userID: String) -> Bool {
        guard !isCancelled, result == nil else { return false }
        guard let me = participant(userID: userID), me.role == .challenger else { return false }
        return !me.hasStartedFishing
    }
}

enum ChallengeDraftDefaults {
    static let submitGraceHours = 24
}
