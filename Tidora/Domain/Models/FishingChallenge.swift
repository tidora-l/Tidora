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

/// Server-owned, viewer-relative match state from `/api/challenges/*`.
enum ChallengeViewerState: String, Codable, Equatable {
    case none
    case recruiting
    case upcoming
    case fishing
    case awaitingOpponent
    case awaitingResults
    case completed
    case cancelled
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
    var avatarURL: String? = nil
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
    var methodSummary: String? = nil
    var baitSummary: String? = nil
    var weatherSummary: String? = nil
    /// True when this angler locked their score by exiting before the shared window ended.
    var exitedEarly: Bool = false

    var hasConfirmedRules: Bool { rulesConfirmedAt != nil }

    var isSubmitted: Bool {
        submissionState == .submitted || submissionState == .submittedEmpty
    }

    /// True once a challenge trip is linked or a score was published.
    var hasStartedFishing: Bool {
        tripID != nil || isSubmitted
    }

    enum CodingKeys: String, CodingKey {
        case id, displayName, avatarURL, role, joinedAt, rulesConfirmedAt, tripID
        case submissionState, submittedAt, recordedCatchCount, longestCatchCm
        case effectiveFishingSeconds, catchesPerHour
        case methodSummary, baitSummary, weatherSummary, exitedEarly
    }

    init(
        id: String,
        displayName: String,
        avatarURL: String? = nil,
        role: ChallengeParticipantRole,
        joinedAt: Date,
        rulesConfirmedAt: Date?,
        tripID: String?,
        submissionState: ChallengeSubmissionState,
        submittedAt: Date?,
        recordedCatchCount: Int?,
        longestCatchCm: Double?,
        effectiveFishingSeconds: TimeInterval?,
        catchesPerHour: Double?,
        methodSummary: String? = nil,
        baitSummary: String? = nil,
        weatherSummary: String? = nil,
        exitedEarly: Bool = false
    ) {
        self.id = id
        self.displayName = displayName
        self.avatarURL = avatarURL
        self.role = role
        self.joinedAt = joinedAt
        self.rulesConfirmedAt = rulesConfirmedAt
        self.tripID = tripID
        self.submissionState = submissionState
        self.submittedAt = submittedAt
        self.recordedCatchCount = recordedCatchCount
        self.longestCatchCm = longestCatchCm
        self.effectiveFishingSeconds = effectiveFishingSeconds
        self.catchesPerHour = catchesPerHour
        self.methodSummary = methodSummary
        self.baitSummary = baitSummary
        self.weatherSummary = weatherSummary
        self.exitedEarly = exitedEarly
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        displayName = try container.decode(String.self, forKey: .displayName)
        avatarURL = try container.decodeIfPresent(String.self, forKey: .avatarURL)
        role = try container.decode(ChallengeParticipantRole.self, forKey: .role)
        joinedAt = try container.decode(Date.self, forKey: .joinedAt)
        rulesConfirmedAt = try container.decodeIfPresent(Date.self, forKey: .rulesConfirmedAt)
        tripID = try container.decodeIfPresent(String.self, forKey: .tripID)
        submissionState = try container.decode(ChallengeSubmissionState.self, forKey: .submissionState)
        submittedAt = try container.decodeIfPresent(Date.self, forKey: .submittedAt)
        recordedCatchCount = try container.decodeIfPresent(Int.self, forKey: .recordedCatchCount)
        longestCatchCm = try container.decodeIfPresent(Double.self, forKey: .longestCatchCm)
        effectiveFishingSeconds = try container.decodeIfPresent(TimeInterval.self, forKey: .effectiveFishingSeconds)
        catchesPerHour = try container.decodeIfPresent(Double.self, forKey: .catchesPerHour)
        methodSummary = try container.decodeIfPresent(String.self, forKey: .methodSummary)
        baitSummary = try container.decodeIfPresent(String.self, forKey: .baitSummary)
        weatherSummary = try container.decodeIfPresent(String.self, forKey: .weatherSummary)
        exitedEarly = try container.decodeIfPresent(Bool.self, forKey: .exitedEarly) ?? false
    }
}

struct ChallengeApplication: Codable, Equatable, Identifiable {
    var id: String
    var applicantID: String
    var displayName: String
    var avatarURL: String? = nil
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
    var endedEarly: Bool
    var settledByUserID: String?

    enum CodingKeys: String, CodingKey {
        case decidedAt, winnerParticipantID, isDraw
        case hostRecordedCatches, challengerRecordedCatches
        case endedEarly, settledByUserID
    }

    init(
        decidedAt: Date,
        winnerParticipantID: String?,
        isDraw: Bool,
        hostRecordedCatches: Int,
        challengerRecordedCatches: Int,
        endedEarly: Bool = false,
        settledByUserID: String? = nil
    ) {
        self.decidedAt = decidedAt
        self.winnerParticipantID = winnerParticipantID
        self.isDraw = isDraw
        self.hostRecordedCatches = hostRecordedCatches
        self.challengerRecordedCatches = challengerRecordedCatches
        self.endedEarly = endedEarly
        self.settledByUserID = settledByUserID
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        decidedAt = try container.decode(Date.self, forKey: .decidedAt)
        winnerParticipantID = try container.decodeIfPresent(String.self, forKey: .winnerParticipantID)
        isDraw = try container.decode(Bool.self, forKey: .isDraw)
        hostRecordedCatches = try container.decode(Int.self, forKey: .hostRecordedCatches)
        challengerRecordedCatches = try container.decode(Int.self, forKey: .challengerRecordedCatches)
        endedEarly = try container.decodeIfPresent(Bool.self, forKey: .endedEarly) ?? false
        settledByUserID = try container.decodeIfPresent(String.self, forKey: .settledByUserID)
    }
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
    /// When set, both anglers must fish this method and cannot switch mid-match.
    var requiredMethodName: String?
    /// When set, both anglers must start with this bait category and cannot switch mid-match.
    var requiredBaitCategoryID: String?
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
    /// Present when loaded from API — authoritative match window/result state.
    var lifecycleStatusValue: ChallengeLifecycleStatus? = nil
    /// Present when loaded from API — authoritative viewer-relative state.
    var viewerState: ChallengeViewerState? = nil

    var locksMethod: Bool {
        !(requiredMethodName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    var locksBait: Bool {
        !(requiredBaitCategoryID?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    enum CodingKeys: String, CodingKey {
        case id, name, inviteCode, hostUserID, hostDisplayName
        case joinMode, areaMode, areaLabel, winRule, speciesScope, speciesNames
        case requiresCatchPhoto, requiresMeasurePhoto
        case requiredMethodName, requiredBaitCategoryID
        case startsAt, endsAt
        case submitGraceHours, participants, applications, result
        case rulesVersion, createdAt, updatedAt, isCancelled
        case lifecycleStatusValue = "lifecycleStatus"
        case viewerState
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
        requiredMethodName: String? = nil,
        requiredBaitCategoryID: String? = nil,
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
        self.requiredMethodName = requiredMethodName
        self.requiredBaitCategoryID = requiredBaitCategoryID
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
        requiredMethodName = try container.decodeIfPresent(String.self, forKey: .requiredMethodName)
        requiredBaitCategoryID = try container.decodeIfPresent(String.self, forKey: .requiredBaitCategoryID)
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
        lifecycleStatusValue = try container.decodeIfPresent(
            ChallengeLifecycleStatus.self,
            forKey: .lifecycleStatusValue
        )
        viewerState = try container.decodeIfPresent(ChallengeViewerState.self, forKey: .viewerState)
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
        if let lifecycleStatusValue {
            // Advance locally between refreshes when the shared clock crosses a boundary.
            if lifecycleStatusValue == .live, now > endsAt, result == nil {
                return .awaitingResults
            }
            if (lifecycleStatusValue == .upcoming || lifecycleStatusValue == .recruiting),
               now >= startsAt, now <= endsAt, result == nil, !isCancelled {
                return .live
            }
            return lifecycleStatusValue
        }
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

    /// How the signed-in angler relates to this public challenge join flow.
    func viewerJoinRelation(for userID: String) -> ChallengeViewerJoinRelation {
        guard !userID.isEmpty else { return .available }
        if participants.contains(where: { $0.id == userID }) {
            return .joined
        }
        if applications.contains(where: { $0.applicantID == userID && $0.status == .pending }) {
            return .requestPending
        }
        return .available
    }

    func canHostCancel(userID: String) -> Bool {
        guard !isCancelled, result == nil else { return false }
        guard hostUserID == userID else { return false }
        // No challenger seated — host may cancel even after the window starts.
        if !isFull { return true }
        return !participants.contains(where: \.hasStartedFishing)
    }

    func canChallengerLeave(userID: String) -> Bool {
        guard !isCancelled, result == nil else { return false }
        guard let me = participant(userID: userID), me.role == .challenger else { return false }
        return !me.hasStartedFishing
    }

    /// Current user locked a score (often via early exit) while the match has no final result yet.
    func isAwaitingOpponentSettlement(for userID: String, at now: Date = Date()) -> Bool {
        if let viewerState {
            return viewerState == .awaitingOpponent
        }
        guard result == nil, !isCancelled else { return false }
        guard let me = participant(userID: userID), me.isSubmitted else { return false }
        let status = lifecycleStatus(at: now)
        return status == .live || status == .awaitingResults || status == .upcoming
    }

    /// True when this angler should still be pinned on Workbench for a live matchup.
    func shouldPinWorkbench(for userID: String, at now: Date = Date()) -> Bool {
        // Local/server submit always wins — prevents restarting fishing while settle API is in flight.
        if let me = participant(userID: userID), me.isSubmitted {
            return false
        }
        if let viewerState {
            return viewerState == .fishing
        }
        guard lifecycleStatus(at: now) == .live, isFull else { return false }
        guard participant(userID: userID) != nil else { return false }
        return true
    }
}

enum ChallengeViewerJoinRelation: Equatable {
    case available
    case requestPending
    case joined
}

enum ChallengeDraftDefaults {
    static let submitGraceHours = 24
}
