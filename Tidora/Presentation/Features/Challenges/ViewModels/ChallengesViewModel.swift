import Foundation
import Observation
import UIKit

struct ChallengeCreateDraft: Equatable {
    var name: String = ""
    var joinMode: ChallengeJoinMode = .inviteOnly
    var startsAt: Date = Date().addingTimeInterval(3600)
    var endsAt: Date = Date().addingTimeInterval(3600 * 4)
    var winRule: ChallengeWinRule = .mostCatches
    var speciesScope: ChallengeSpeciesScope = .anySpecies
    var selectedSpeciesID: String? = nil
    var isOtherSpecies: Bool = false
    var customSpeciesName: String = ""
    var requiresCatchPhoto: Bool = false

    var selectedSpeciesDisplayName: String {
        if isOtherSpecies {
            let trimmed = customSpeciesName.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Other Species" : trimmed
        }
        if let id = selectedSpeciesID, let species = FishSpeciesCatalog.species(id: id) {
            return species.name
        }
        return "Choose from catalog"
    }

    var hasSpecifiedSpeciesSelection: Bool {
        if isOtherSpecies {
            return !customSpeciesName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return selectedSpeciesID != nil
    }
}

@Observable
@MainActor
final class ChallengesViewModel {
    private(set) var challenges: [FishingChallenge] = []
    private(set) var isBusy = false
    private(set) var localAvatarImage: UIImage?
    var errorMessage: String?
    var toastMessage: String?
    /// Long-form notice after a confirmed report (not a short toast).
    var reportAcceptedMessage: String?

    var createDraft = ChallengeCreateDraft()
    var joinCodeDraft: String = ""
    var selectedChallengeID: String?

    /// Bound challenge for Workbench trips.
    private(set) var activeWorkbenchChallengeID: String?

    var onOpenWorkbench: ((String) -> Void)?

    private let challengesStore: ChallengesPort
    private let tripStore: TripSessionPort
    private let authProfileStore: AuthProfileStore
    private let preferences: PreferencesStore
    private let socialRemote: SocialRemote?
    private let localAvatarFile = "angler_avatar.jpg"

    init(
        challengesStore: ChallengesPort,
        tripStore: TripSessionPort,
        authProfileStore: AuthProfileStore,
        preferences: PreferencesStore,
        socialRemote: SocialRemote? = nil
    ) {
        self.challengesStore = challengesStore
        self.tripStore = tripStore
        self.authProfileStore = authProfileStore
        self.preferences = preferences
        self.socialRemote = socialRemote
    }

    var isSignedIn: Bool {
        guard let id = authProfileStore.profile?.id else { return false }
        return !id.isEmpty
    }

    var currentUserID: String {
        authProfileStore.profile?.id ?? ""
    }

    var currentDisplayName: String {
        if let local = preferences.string(forKey: PreferenceKey.localAnglerDisplayName)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !local.isEmpty {
            return local
        }
        if let name = authProfileStore.profile?.displayName.trimmingCharacters(in: .whitespacesAndNewlines),
           !name.isEmpty {
            return name
        }
        return "You"
    }

    var myChallenges: [FishingChallenge] {
        let uid = currentUserID
        guard !uid.isEmpty else { return [] }
        return challenges
            .filter { challenge in
                challenge.participants.contains(where: { $0.id == uid })
                    || challenge.applications.contains(where: {
                        $0.applicantID == uid && $0.status == .pending
                    })
            }
            .sorted(by: challengeSort)
    }

    /// The single in-progress challenge for this user (create/join are blocked while present).
    var activeChallenge: FishingChallenge? {
        let now = Date()
        return myChallenges.first { challenge in
            let status = challenge.lifecycleStatus(at: now)
            return status != .completed && status != .cancelled
        }
    }

    var canStartNewChallenge: Bool {
        activeChallenge == nil
    }

    var discoverChallenges: [FishingChallenge] {
        let uid = currentUserID
        let now = Date()
        return challenges
            .filter { challenge in
                challenge.joinMode == .openApplications
                    && !challenge.isCancelled
                    && challenge.openSlots > 0
                    && challenge.lifecycleStatus(at: now) == .recruiting
                    && !challenge.participants.contains(where: { $0.id == uid })
            }
            .sorted { $0.startsAt < $1.startsAt }
    }

    var selectedChallenge: FishingChallenge? {
        guard let selectedChallengeID else { return nil }
        return challenges.first { $0.id == selectedChallengeID }
    }

    var liveBoundChallenge: FishingChallenge? {
        guard let activeWorkbenchChallengeID else { return nil }
        return challenges.first {
            $0.id == activeWorkbenchChallengeID && $0.lifecycleStatus() == .live
        }
    }

    func hydrateFromCacheIfNeeded() {
        guard challenges.isEmpty else { return }
        challenges = challengesStore.cachedList()
        reconcileWorkbenchBinding()
    }

    func onAppear() {
        refreshLocalAvatar()
        hydrateFromCacheIfNeeded()
        Task { await refresh() }
    }

    func refreshLocalAvatar() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let url = docs.appendingPathComponent(localAvatarFile)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let image = UIImage(data: data) else {
            localAvatarImage = nil
            return
        }
        localAvatarImage = image
    }

    func refresh() async {
        guard requireAuth() else { return }
        isBusy = true
        defer { isBusy = false }
        refreshLocalAvatar()
        do {
            challenges = try await challengesStore.refreshLists()
            errorMessage = nil
            reconcileWorkbenchBinding()
        } catch {
            if challenges.isEmpty {
                challenges = challengesStore.cachedList()
                reconcileWorkbenchBinding()
            }
            errorMessage = error.localizedDescription
        }
    }

    func resetCreateDraft() {
        createDraft = ChallengeCreateDraft()
    }

    @discardableResult
    func createChallenge() async -> FishingChallenge? {
        guard requireAuth() else { return nil }
        guard canStartNewChallenge else {
            errorMessage = "Finish or wait out your current challenge before creating another."
            return nil
        }
        let name = createDraft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            errorMessage = "Give your challenge a name."
            return nil
        }
        guard createDraft.endsAt > createDraft.startsAt else {
            errorMessage = "End time must be after start time."
            return nil
        }

        let speciesNames: [String]
        if createDraft.speciesScope == .specified {
            guard createDraft.hasSpecifiedSpeciesSelection else {
                errorMessage = "Choose a species from the catalog, or pick Any species."
                return nil
            }
            if createDraft.isOtherSpecies {
                speciesNames = [
                    createDraft.customSpeciesName.trimmingCharacters(in: .whitespacesAndNewlines)
                ]
            } else if let id = createDraft.selectedSpeciesID,
                      let species = FishSpeciesCatalog.species(id: id) {
                speciesNames = [species.name]
            } else {
                errorMessage = "Choose a species from the catalog, or pick Any species."
                return nil
            }
        } else {
            speciesNames = []
        }

        isBusy = true
        defer { isBusy = false }
        do {
            let challenge = try await challengesStore.createChallenge(
                ChallengeCreatePayload(
                    name: name,
                    hostDisplayName: currentDisplayName,
                    joinMode: createDraft.joinMode,
                    // Area is not user-configurable yet; keep API-compatible defaults.
                    areaMode: .remoteOK,
                    areaLabel: "",
                    startsAt: createDraft.startsAt,
                    endsAt: createDraft.endsAt,
                    speciesScope: createDraft.speciesScope,
                    speciesNames: speciesNames,
                    requiresCatchPhoto: createDraft.requiresCatchPhoto,
                    requiresMeasurePhoto: false,
                    submitGraceHours: ChallengeDraftDefaults.submitGraceHours
                )
            )
            await refresh()
            selectedChallengeID = challenge.id
            toastMessage = "Challenge created"
            return challenge
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    @discardableResult
    func joinWithInviteCode() async -> FishingChallenge? {
        guard requireAuth() else { return nil }
        guard canStartNewChallenge else {
            errorMessage = "Finish or wait out your current challenge before joining another."
            return nil
        }
        let code = joinCodeDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else {
            errorMessage = "Enter an invite code."
            return nil
        }

        isBusy = true
        defer { isBusy = false }
        do {
            let challenge = try await challengesStore.join(
                inviteCode: code,
                displayName: currentDisplayName
            )
            joinCodeDraft = ""
            await refresh()
            selectedChallengeID = challenge.id
            toastMessage = "Joined challenge"
            return challenge
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func applyToChallenge(_ challengeID: String, message: String?) async {
        guard requireAuth() else { return }
        guard canStartNewChallenge else {
            errorMessage = "Finish or wait out your current challenge before joining another."
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await challengesStore.apply(
                challengeID: challengeID,
                displayName: currentDisplayName,
                message: message?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            )
            await refresh()
            toastMessage = "Application sent"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func acceptApplication(challengeID: String, applicationID: String) async {
        guard requireAuth() else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await challengesStore.acceptApplication(
                challengeID: challengeID,
                applicationID: applicationID
            )
            await refresh()
            toastMessage = "Applicant accepted"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func declineApplication(challengeID: String, applicationID: String) async {
        guard requireAuth() else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await challengesStore.declineApplication(
                challengeID: challengeID,
                applicationID: applicationID
            )
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func confirmRules(challengeID: String) async {
        guard requireAuth() else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await challengesStore.confirmRules(challengeID: challengeID)
            await refresh()
            toastMessage = "Rules confirmed"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func cancelChallenge(challengeID: String) async {
        guard requireAuth() else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await challengesStore.cancelChallenge(id: challengeID)
            if activeWorkbenchChallengeID == challengeID {
                clearWorkbenchBinding()
            }
            await refresh()
            toastMessage = "Challenge cancelled"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func leaveChallenge(challengeID: String) async {
        guard requireAuth() else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await challengesStore.leaveChallenge(id: challengeID)
            if activeWorkbenchChallengeID == challengeID {
                clearWorkbenchBinding()
            }
            await refresh()
            toastMessage = "Left challenge"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func kickParticipant(challengeID: String, userID: String) async {
        guard requireAuth() else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await challengesStore.kickParticipant(challengeID: challengeID, userID: userID)
            await refresh()
            toastMessage = "Participant removed"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func blockUser(userID: String) async {
        guard requireAuth() else { return }
        guard let socialRemote else {
            errorMessage = "Social actions are unavailable."
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await socialRemote.block(userID: userID)
            toastMessage = "User blocked"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func reportUser(userID: String, reason: String) async {
        guard requireAuth() else { return }
        guard let socialRemote else {
            errorMessage = "Social actions are unavailable."
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            try await socialRemote.report(userID: userID, reason: reason, details: nil)
            reportAcceptedMessage = ReportFeedback.acceptedMessage
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func goToWorkbench(challengeID: String) {
        activeWorkbenchChallengeID = challengeID
        onOpenWorkbench?(challengeID)
    }

    func clearWorkbenchBinding() {
        activeWorkbenchChallengeID = nil
    }

    func bindWorkbenchChallengeIfNeeded(_ challengeID: String?) {
        activeWorkbenchChallengeID = challengeID
    }

    func submitResults(challengeID: String, confirmEmpty: Bool) async {
        guard requireAuth() else { return }
        guard let challenge = challenges.first(where: { $0.id == challengeID })
            ?? challengesStore.cachedChallenge(id: challengeID) else { return }

        let now = Date()
        guard now > challenge.endsAt else {
            errorMessage = "Scoring is still open. Submit after the challenge ends."
            return
        }
        guard now <= challenge.submitDeadline else {
            errorMessage = "Submission window has closed."
            return
        }

        let linkedTrip = try? tripStore.loadCompletedTrips()
            .filter { $0.challengeID == challengeID }
            .sorted { $0.startedAt > $1.startedAt }
            .first

        if linkedTrip == nil, !confirmEmpty {
            errorMessage = "No linked trip found. Confirm a zero score, or fish this challenge from Workbench first."
            return
        }

        let participant = challenge.participant(userID: currentUserID)
            ?? ChallengeParticipant(
                id: currentUserID,
                displayName: currentDisplayName,
                role: .challenger,
                joinedAt: Date(),
                rulesConfirmedAt: nil,
                tripID: nil,
                submissionState: .notSubmitted,
                submittedAt: nil,
                recordedCatchCount: nil,
                longestCatchCm: nil,
                effectiveFishingSeconds: nil,
                catchesPerHour: nil
            )

        let built = ChallengeScoring.buildSubmission(
            participant: participant,
            trip: linkedTrip,
            challenge: challenge,
            confirmEmpty: confirmEmpty
        )

        isBusy = true
        defer { isBusy = false }
        do {
            let updated = try await challengesStore.submit(
                challengeID: challengeID,
                payload: ChallengeSubmitPayload(
                    confirmEmpty: confirmEmpty,
                    tripID: built.tripID,
                    recordedCatchCount: built.recordedCatchCount,
                    longestCatchCm: built.longestCatchCm,
                    effectiveFishingSeconds: built.effectiveFishingSeconds,
                    catchesPerHour: built.catchesPerHour
                )
            )
            await refresh()
            toastMessage = updated.result == nil ? "Results submitted — waiting on opponent" : "Results are in"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func linkedTrip(for challengeID: String) -> TripSession? {
        (try? tripStore.loadCompletedTrips())?
            .filter { $0.challengeID == challengeID }
            .sorted { $0.startedAt > $1.startedAt }
            .first
    }

    func countdownText(until date: Date, now: Date = Date()) -> String {
        let remaining = max(0, Int(date.timeIntervalSince(now)))
        let hours = remaining / 3600
        let minutes = (remaining % 3600) / 60
        let seconds = remaining % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    private func requireAuth() -> Bool {
        guard isSignedIn else {
            errorMessage = "Sign in to create or join challenges."
            return false
        }
        return true
    }

    private func reconcileWorkbenchBinding() {
        guard let activeWorkbenchChallengeID else { return }
        if let challenge = challenges.first(where: { $0.id == activeWorkbenchChallengeID }),
           challenge.lifecycleStatus() == .live {
            return
        }
        if challenges.contains(where: { $0.id == activeWorkbenchChallengeID }) == false {
            self.activeWorkbenchChallengeID = nil
        }
    }

    private func challengeSort(_ lhs: FishingChallenge, _ rhs: FishingChallenge) -> Bool {
        let order: [ChallengeLifecycleStatus: Int] = [
            .live: 0,
            .awaitingResults: 1,
            .upcoming: 2,
            .recruiting: 3,
            .completed: 4,
            .cancelled: 5
        ]
        let l = order[lhs.lifecycleStatus()] ?? 99
        let r = order[rhs.lifecycleStatus()] ?? 99
        if l != r { return l < r }
        return lhs.startsAt > rhs.startsAt
    }
}

enum ChallengeFlowError: LocalizedError {
    case alreadyJoined
    case full
    case notJoinable

    var errorDescription: String? {
        switch self {
        case .alreadyJoined: return "You are already in this challenge."
        case .full: return "This challenge already has two anglers."
        case .notJoinable: return "This challenge is no longer open to join."
        }
    }
}

private extension String {
    var nilIfEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
