import Foundation

struct ChallengeListDTO: Decodable {
    var challenges: [FishingChallenge]
}

struct ChallengeSingleDTO: Decodable {
    var challenge: FishingChallenge
}

struct ChallengeCatchesDTO: Decodable {
    var participantID: String
    var displayName: String
    var tripID: String?
    var catches: [ChallengeCatchItem]
}

struct ChallengeCreateBody: Encodable {
    var name: String
    var hostDisplayName: String
    var joinMode: String
    var areaMode: String
    var areaLabel: String
    var startsAt: Date
    var endsAt: Date
    var speciesScope: String
    var speciesNames: [String]
    var requiresCatchPhoto: Bool
    var requiresMeasurePhoto: Bool
    var requiredMethodName: String?
    var requiredBaitCategoryID: String?
    var submitGraceHours: Int
    var winRule: String
}

struct ChallengeJoinBody: Encodable {
    var inviteCode: String
    var displayName: String
}

struct ChallengeKickBody: Encodable {
    var userID: String
}

struct ChallengeApplyBody: Encodable {
    var displayName: String
    var message: String?
}

struct ChallengeSubmitBody: Encodable {
    var confirmEmpty: Bool
    var tripID: String?
    var recordedCatchCount: Int?
    var longestCatchCm: Double?
    var effectiveFishingSeconds: Double?
    var catchesPerHour: Double?
    var methodSummary: String?
    var baitSummary: String?
    var weatherSummary: String?
}

final class ChallengesRemote {
    private let apiClient: APIClient
    private let encoder: JSONEncoder

    init(apiClient: APIClient) {
        self.apiClient = apiClient
        encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
    }

    func fetchMine() async throws -> [FishingChallenge] {
        let endpoint = APIEndpoint(path: "/api/challenges/mine", method: .get)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeListDTO>.self)
        return envelope.data.challenges
    }

    func fetchDiscover() async throws -> [FishingChallenge] {
        let endpoint = APIEndpoint(path: "/api/challenges/discover", method: .get)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeListDTO>.self)
        return envelope.data.challenges
    }

    func fetchChallenge(id: String) async throws -> FishingChallenge {
        let endpoint = APIEndpoint(path: "/api/challenges/\(id)", method: .get)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeSingleDTO>.self)
        return envelope.data.challenge
    }

    func fetchCatches(challengeID: String, participantUserID: String) async throws -> ChallengeCatchesPayload {
        let endpoint = APIEndpoint(
            path: "/api/challenges/\(challengeID)/participants/\(participantUserID)/catches",
            method: .get
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeCatchesDTO>.self)
        let data = envelope.data
        return ChallengeCatchesPayload(
            participantID: data.participantID,
            displayName: data.displayName,
            tripID: data.tripID,
            catches: data.catches
        )
    }

    func create(_ payload: ChallengeCreatePayload) async throws -> FishingChallenge {
        let body = try encoder.encode(
            ChallengeCreateBody(
                name: payload.name,
                hostDisplayName: payload.hostDisplayName,
                joinMode: payload.joinMode.rawValue,
                areaMode: payload.areaMode.rawValue,
                areaLabel: payload.areaLabel,
                startsAt: payload.startsAt,
                endsAt: payload.endsAt,
                speciesScope: payload.speciesScope.rawValue,
                speciesNames: payload.speciesNames,
                requiresCatchPhoto: payload.requiresCatchPhoto,
                requiresMeasurePhoto: payload.requiresMeasurePhoto,
                requiredMethodName: payload.requiredMethodName,
                requiredBaitCategoryID: payload.requiredBaitCategoryID,
                submitGraceHours: payload.submitGraceHours,
                winRule: ChallengeWinRule.mostCatches.rawValue
            )
        )
        let endpoint = APIEndpoint(path: "/api/challenges", method: .post, body: body)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeSingleDTO>.self)
        return envelope.data.challenge
    }

    func join(inviteCode: String, displayName: String) async throws -> FishingChallenge {
        let body = try encoder.encode(
            ChallengeJoinBody(inviteCode: inviteCode, displayName: displayName)
        )
        let endpoint = APIEndpoint(path: "/api/challenges/join", method: .post, body: body)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeSingleDTO>.self)
        return envelope.data.challenge
    }

    func apply(challengeID: String, displayName: String, message: String?) async throws -> FishingChallenge {
        let body = try encoder.encode(
            ChallengeApplyBody(displayName: displayName, message: message)
        )
        let endpoint = APIEndpoint(
            path: "/api/challenges/\(challengeID)/applications",
            method: .post,
            body: body
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeSingleDTO>.self)
        return envelope.data.challenge
    }

    func acceptApplication(challengeID: String, applicationID: String) async throws -> FishingChallenge {
        let endpoint = APIEndpoint(
            path: "/api/challenges/\(challengeID)/applications/\(applicationID)/accept",
            method: .post
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeSingleDTO>.self)
        return envelope.data.challenge
    }

    func declineApplication(challengeID: String, applicationID: String) async throws -> FishingChallenge {
        let endpoint = APIEndpoint(
            path: "/api/challenges/\(challengeID)/applications/\(applicationID)/decline",
            method: .post
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeSingleDTO>.self)
        return envelope.data.challenge
    }

    func confirmRules(challengeID: String) async throws -> FishingChallenge {
        let endpoint = APIEndpoint(
            path: "/api/challenges/\(challengeID)/confirm-rules",
            method: .post
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeSingleDTO>.self)
        return envelope.data.challenge
    }

    func submit(challengeID: String, payload: ChallengeSubmitPayload) async throws -> FishingChallenge {
        let body = try encoder.encode(
            ChallengeSubmitBody(
                confirmEmpty: payload.confirmEmpty,
                tripID: payload.tripID,
                recordedCatchCount: payload.recordedCatchCount,
                longestCatchCm: payload.longestCatchCm,
                effectiveFishingSeconds: payload.effectiveFishingSeconds,
                catchesPerHour: payload.catchesPerHour,
                methodSummary: payload.methodSummary,
                baitSummary: payload.baitSummary,
                weatherSummary: payload.weatherSummary
            )
        )
        let endpoint = APIEndpoint(
            path: "/api/challenges/\(challengeID)/submit",
            method: .post,
            body: body
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeSingleDTO>.self)
        return envelope.data.challenge
    }

    func earlySettle(challengeID: String, payload: ChallengeSubmitPayload) async throws -> FishingChallenge {
        let body = try encoder.encode(
            ChallengeSubmitBody(
                confirmEmpty: payload.confirmEmpty,
                tripID: payload.tripID,
                recordedCatchCount: payload.recordedCatchCount,
                longestCatchCm: payload.longestCatchCm,
                effectiveFishingSeconds: payload.effectiveFishingSeconds,
                catchesPerHour: payload.catchesPerHour,
                methodSummary: payload.methodSummary,
                baitSummary: payload.baitSummary,
                weatherSummary: payload.weatherSummary
            )
        )
        let endpoint = APIEndpoint(
            path: "/api/challenges/\(challengeID)/early-settle",
            method: .post,
            body: body
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeSingleDTO>.self)
        return envelope.data.challenge
    }

    func cancel(challengeID: String) async throws -> FishingChallenge {
        let endpoint = APIEndpoint(
            path: "/api/challenges/\(challengeID)/cancel",
            method: .post
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeSingleDTO>.self)
        return envelope.data.challenge
    }

    func leave(challengeID: String) async throws -> FishingChallenge {
        let endpoint = APIEndpoint(
            path: "/api/challenges/\(challengeID)/leave",
            method: .post
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeSingleDTO>.self)
        return envelope.data.challenge
    }

    func kick(challengeID: String, userID: String) async throws -> FishingChallenge {
        let body = try encoder.encode(ChallengeKickBody(userID: userID))
        let endpoint = APIEndpoint(
            path: "/api/challenges/\(challengeID)/kick",
            method: .post,
            body: body
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<ChallengeSingleDTO>.self)
        return envelope.data.challenge
    }
}
