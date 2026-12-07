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
    var locksMethod: Bool = false
    var requiredMethodName: String? = nil
    var locksBait: Bool = false
    var requiredBaitCategoryID: String? = nil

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

    /// Completed match waiting for the success/fail confirmation sheet.
    var pendingOutcomeChallengeID: String?

    var onOpenWorkbench: ((String) -> Void)?
    /// Switch to Challenges tab when an outcome sheet should appear.
    var onPresentChallengeOutcome: ((String) -> Void)?

    private let challengesStore: ChallengesPort
    private let tripStore: TripSessionPort
    private let authProfileStore: AuthProfileStore
    private let preferences: PreferencesStore
    private let authRemote: AuthRemote?
    private let socialRemote: SocialRemote?
    private let localAvatarFile = "angler_avatar.jpg"
    private let shownOutcomeIDsKey = "challenge.shownOutcomeIDs"

    init(
        challengesStore: ChallengesPort,
        tripStore: TripSessionPort,
        authProfileStore: AuthProfileStore,
        preferences: PreferencesStore,
        authRemote: AuthRemote? = nil,
        socialRemote: SocialRemote? = nil
    ) {
        self.challengesStore = challengesStore
        self.tripStore = tripStore
        self.authProfileStore = authProfileStore
        self.preferences = preferences
        self.authRemote = authRemote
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
        if let local = preferences.string(forKey: AppPreferenceKey.localAnglerDisplayName)?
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

    /// Finished results plus early-exit “awaiting opponent” entries for the PK log.
    var completedChallengeRecords: [FishingChallenge] {
        let uid = currentUserID
        let now = Date()
        return myChallenges.filter { challenge in
            if challenge.result != nil, challenge.lifecycleStatus(at: now) == .completed {
                return true
            }
            return challenge.isAwaitingOpponentSettlement(for: uid, at: now)
        }
    }

    var pendingOutcomeChallenge: FishingChallenge? {
        guard let pendingOutcomeChallengeID else { return nil }
        return challenges.first { $0.id == pendingOutcomeChallengeID }
            ?? challengesStore.cachedChallenge(id: pendingOutcomeChallengeID)
    }

    /// The single in-progress matchup for this user (host/accepted challenger only).
    /// Pending join requests do not open the matchup surface until the host accepts.
    var activeChallenge: FishingChallenge? {
        let now = Date()
        let uid = currentUserID
        return myChallenges.first { challenge in
            guard challenge.participant(userID: uid) != nil else { return false }
            let status = challenge.lifecycleStatus(at: now)
            if status == .completed || status == .cancelled { return false }
            // After early exit the angler leaves the locked matchup surface.
            if let me = challenge.participant(userID: uid), me.isSubmitted, challenge.result == nil {
                return false
            }
            return true
        }
    }

    /// Live 1v1 matchup that should pin the user on Workbench for fishing.
    var liveFishableChallenge: FishingChallenge? {
        let now = Date()
        let uid = currentUserID
        guard !uid.isEmpty else { return nil }
        return myChallenges.first { challenge in
            challenge.shouldPinWorkbench(for: uid, at: now)
        }
    }

    var canStartNewChallenge: Bool {
        let now = Date()
        // Block create/join while any matchup is still open, including early-exit awaiting settlement.
        return !myChallenges.contains { challenge in
            let status = challenge.lifecycleStatus(at: now)
            return status != .completed && status != .cancelled
        }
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
                    // Hide only after the host accepts (viewer is seated). Pending requests stay visible with updated CTA.
                    && challenge.viewerJoinRelation(for: uid) != .joined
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
        // Tab switches re-enter onAppear; only hit the network when stale.
        Task {
            await refresh(showBusy: challenges.isEmpty, force: false)
        }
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

    /// Remote Supabase URL from the challenge payload. Local file is only a cache for the signed-in angler.
    func avatarPresentation(for participant: ChallengeParticipant?) -> (localImage: UIImage?, remoteURL: String?) {
        let isCurrentUser = participant?.id == currentUserID
        return (isCurrentUser ? localAvatarImage : nil, nonempty(participant?.avatarURL))
    }

    func avatarPresentation(for application: ChallengeApplication) -> (localImage: UIImage?, remoteURL: String?) {
        let isCurrentUser = application.applicantID == currentUserID
        return (isCurrentUser ? localAvatarImage : nil, nonempty(application.avatarURL))
    }

    private func nonempty(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Keeps a previously known avatar when a later payload omits it.
    private func preservingAvatarURLs(_ incoming: FishingChallenge) -> FishingChallenge {
        let previous = challenges.first(where: { $0.id == incoming.id })
            ?? challengesStore.cachedChallenge(id: incoming.id)
        guard let previous else { return incoming }
        var next = incoming
        for index in next.participants.indices {
            if nonempty(next.participants[index].avatarURL) != nil { continue }
            if let kept = previous.participants.first(where: { $0.id == next.participants[index].id }),
               let url = nonempty(kept.avatarURL) {
                next.participants[index].avatarURL = url
            }
        }
        for index in next.applications.indices {
            if nonempty(next.applications[index].avatarURL) != nil { continue }
            if let kept = previous.applications.first(where: { $0.applicantID == next.applications[index].applicantID }),
               let url = nonempty(kept.avatarURL) {
                next.applications[index].avatarURL = url
            }
        }
        return next
    }

    private func presentError(_ error: Error) {
        guard !NetworkError.isCancellation(error) else { return }
        errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }

    func refresh(showBusy: Bool = true, force: Bool = true) async {
        guard requireAuth() else { return }
        let gate = DataFreshnessGate.shared
        guard gate.begin(
            .challengesList,
            ttl: DataFreshnessGate.TTL.challengesList,
            force: force || challenges.isEmpty
        ) else {
            return
        }
        if showBusy { isBusy = true }
        defer { if showBusy { isBusy = false } }
        refreshLocalAvatar()
        do {
            let fetched = try await challengesStore.refreshLists()
            challenges = fetched.map { preservingAvatarURLs($0) }
            errorMessage = nil
            reconcileWorkbenchBinding()
            queueUnseenOutcomesIfNeeded()
            gate.end(.challengesList, success: true)
        } catch {
            if challenges.isEmpty {
                challenges = challengesStore.cachedList()
                reconcileWorkbenchBinding()
            }
            gate.end(.challengesList, success: false)
            presentError(error)
        }
    }

    func invalidateChallengeCache() {
        DataFreshnessGate.shared.invalidate(.challengesList)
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

        if createDraft.locksMethod {
            let method = createDraft.requiredMethodName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !method.isEmpty else {
                errorMessage = "Choose the required fishing method, or leave method unlocked."
                return nil
            }
        }
        if createDraft.locksBait {
            guard let baitID = createDraft.requiredBaitCategoryID,
                  BaitCategory(rawValue: baitID) != nil else {
                errorMessage = "Choose the required bait, or leave bait unlocked."
                return nil
            }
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
                    requiredMethodName: createDraft.locksMethod
                        ? createDraft.requiredMethodName?.trimmingCharacters(in: .whitespacesAndNewlines)
                        : nil,
                    requiredBaitCategoryID: createDraft.locksBait
                        ? createDraft.requiredBaitCategoryID
                        : nil,
                    submitGraceHours: ChallengeDraftDefaults.submitGraceHours
                )
            )
            // Keep the create spinner until this method finishes.
            await refresh(showBusy: false, force: true)
            selectedChallengeID = challenge.id
            toastMessage = "Challenge created"
            return challenge
        } catch {
            presentError(error)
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
            presentError(error)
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
            let messageText = message?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            var applied = try await challengesStore.apply(
                challengeID: challengeID,
                displayName: currentDisplayName,
                message: messageText
            )
            // Discover payloads often omit the caller's pending application — keep one locally
            // so this card leaves the join list and Challenges can open the matchup detail.
            if applied.viewerJoinRelation(for: currentUserID) == .available, !currentUserID.isEmpty {
                applied.applications.append(
                    ChallengeApplication(
                        id: "local-pending-\(challengeID)-\(currentUserID)",
                        applicantID: currentUserID,
                        displayName: currentDisplayName,
                        message: messageText,
                        createdAt: Date(),
                        status: .pending
                    )
                )
            }
            await refresh(showBusy: false, force: true)
            var merged = challenges.first(where: { $0.id == applied.id }) ?? applied
            if merged.viewerJoinRelation(for: currentUserID) == .available {
                merged.applications = applied.applications
            } else if applied.viewerJoinRelation(for: currentUserID) != .available {
                merged = applied
            }
            challengesStore.upsertCachedChallenge(merged)
            if let index = challenges.firstIndex(where: { $0.id == merged.id }) {
                challenges[index] = merged
            } else {
                challenges.append(merged)
            }
            toastMessage = "Application sent"
        } catch {
            presentError(error)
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
            presentError(error)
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
            presentError(error)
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
            presentError(error)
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
            presentError(error)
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
            presentError(error)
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
            presentError(error)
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
            presentError(error)
        }
    }

    /// Blocks an angler and, when allowed, removes them from the current matchup.
    @discardableResult
    func blockUserInMatchup(
        userID: String,
        challengeID: String,
        removeFromMatchup: Bool
    ) async -> Bool {
        guard requireAuth() else { return false }
        guard let socialRemote else {
            errorMessage = "Social actions are unavailable."
            return false
        }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await socialRemote.block(userID: userID)
            if removeFromMatchup {
                do {
                    _ = try await challengesStore.kickParticipant(
                        challengeID: challengeID,
                        userID: userID
                    )
                    await refresh()
                    toastMessage = "Blocked and removed from matchup"
                } catch {
                    await refresh()
                    toastMessage = "User blocked"
                }
            } else {
                toastMessage = "User blocked"
            }
            return true
        } catch {
            presentError(error)
            return false
        }
    }

    func reportUser(userID: String, reason: String, alsoBlock: Bool = true) async {
        guard requireAuth() else { return }
        guard let socialRemote else {
            errorMessage = "Social actions are unavailable."
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            try await socialRemote.report(
                userID: userID,
                reason: reason,
                details: nil,
                alsoBlock: alsoBlock
            )
            reportAcceptedMessage = ReportFeedback.acceptedMessage
        } catch {
            presentError(error)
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

    /// Immediately release Workbench pin after a challenge trip is saved, before settle API returns.
    /// Stops the 2s pin timer from restarting fishing / "Set your trip" while submit is in flight.
    func releaseWorkbenchAfterTripSaved(
        challengeID: String,
        trip: TripSession?,
        earlyExit: Bool
    ) {
        if activeWorkbenchChallengeID == challengeID {
            clearWorkbenchBinding()
        }
        guard var challenge = challenges.first(where: { $0.id == challengeID })
            ?? challengesStore.cachedChallenge(id: challengeID) else {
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

        var built = ChallengeScoring.buildSubmission(
            participant: participant,
            trip: trip,
            challenge: challenge,
            confirmEmpty: trip == nil
        )
        if earlyExit {
            built.exitedEarly = true
        }

        if let index = challenge.participants.firstIndex(where: { $0.id == currentUserID }) {
            challenge.participants[index] = built
        } else {
            challenge.participants.append(built)
        }
        challenge.viewerState = challenge.result == nil ? .awaitingOpponent : .completed
        upsertLocal(challenge)
        challengesStore.upsertCachedChallenge(challenge)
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

        let linkedTrip = linkedTrip(for: challengeID)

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
                    catchesPerHour: built.catchesPerHour,
                    methodSummary: built.methodSummary,
                    baitSummary: built.baitSummary,
                    weatherSummary: built.weatherSummary
                )
            )
            upsertLocal(updated)
            if updated.result != nil {
                queueOutcome(for: updated, present: true)
            } else {
                toastMessage = "Results submitted — waiting on opponent"
            }
        } catch {
            presentError(error)
        }
    }

    /// Settles a live match early from Workbench (either angler).
    @discardableResult
    func earlySettleFromTrip(challengeID: String, trip: TripSession?) async -> FishingChallenge? {
        guard requireAuth() else { return nil }
        guard let challenge = challenges.first(where: { $0.id == challengeID })
            ?? challengesStore.cachedChallenge(id: challengeID) else { return nil }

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
            trip: trip,
            challenge: challenge,
            confirmEmpty: trip == nil
        )

        isBusy = true
        defer { isBusy = false }
        do {
            let updated = try await challengesStore.earlySettle(
                challengeID: challengeID,
                payload: ChallengeSubmitPayload(
                    confirmEmpty: trip == nil,
                    tripID: built.tripID,
                    recordedCatchCount: built.recordedCatchCount,
                    longestCatchCm: built.longestCatchCm,
                    effectiveFishingSeconds: built.effectiveFishingSeconds,
                    catchesPerHour: built.catchesPerHour,
                    methodSummary: built.methodSummary,
                    baitSummary: built.baitSummary,
                    weatherSummary: built.weatherSummary
                )
            )
            if activeWorkbenchChallengeID == challengeID {
                clearWorkbenchBinding()
            }
            upsertLocal(updated)
            // Early exit: no interim “waiting” popup. Final win/lose shows once result exists.
            if updated.result != nil {
                queueOutcome(for: updated, present: true)
            }
            return updated
        } catch {
            presentError(error)
            return nil
        }
    }

    /// Called after a challenge-linked trip is saved when the window ended normally.
    func settleAfterTripCompleted(challengeID: String, trip: TripSession) async {
        guard requireAuth() else { return }
        if let cached = challengesStore.cachedChallenge(id: challengeID) ?? challenges.first(where: { $0.id == challengeID }),
           cached.result != nil {
            queueOutcome(for: cached, present: true)
            return
        }
        await submitResults(challengeID: challengeID, confirmEmpty: false)
        // If submit failed because window logic raced, try refresh + outcome.
        if pendingOutcomeChallengeID == nil {
            await refresh()
            if let finished = challenges.first(where: { $0.id == challengeID }), finished.result != nil {
                queueOutcome(for: finished, present: true)
            }
        }
    }

    func challengeFromCache(id: String) -> FishingChallenge? {
        challengesStore.cachedChallenge(id: id)
    }

    func fetchChallengeSnapshot(id: String) async -> FishingChallenge? {
        do {
            let challenge = try await challengesStore.fetchChallenge(id: id)
            upsertLocal(challenge)
            // Do not present the outcome sheet here — Workbench may still need to save the trip log.
            return challenge
        } catch {
            return challengesStore.cachedChallenge(id: id) ?? challenges.first { $0.id == id }
        }
    }

    func fetchCatches(challengeID: String, participantUserID: String) async -> ChallengeCatchesPayload? {
        do {
            return try await challengesStore.fetchCatches(
                challengeID: challengeID,
                participantUserID: participantUserID
            )
        } catch {
            presentError(error)
            return nil
        }
    }

    func acknowledgeOutcome() -> String? {
        guard let id = pendingOutcomeChallengeID else { return nil }
        markOutcomeShown(id)
        pendingOutcomeChallengeID = nil
        return id
    }

    func dismissOutcomeWithoutOpening() {
        if let id = pendingOutcomeChallengeID {
            markOutcomeShown(id)
        }
        pendingOutcomeChallengeID = nil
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

    private func upsertLocal(_ challenge: FishingChallenge) {
        let merged = preservingAvatarURLs(challenge)
        if let index = challenges.firstIndex(where: { $0.id == merged.id }) {
            challenges[index] = merged
        } else {
            challenges.insert(merged, at: 0)
        }
        // Mutation came from the server — treat the in-memory list as fresh.
        DataFreshnessGate.shared.markSuccess(.challengesList)
        reconcileWorkbenchBinding()
    }

    private func queueUnseenOutcomesIfNeeded() {
        let uid = currentUserID
        guard !uid.isEmpty else { return }

        // Only final settled results — never the interim early-exit waiting state.
        let unseen = completedChallengeRecords.filter {
            $0.result != nil && !hasShownOutcome($0.id)
        }
        // Several results may have piled up while the user was away: remind only the latest one
        // and mark the older ones as seen so they never pop up afterwards.
        guard let latest = unseen.max(by: { $0.endsAt < $1.endsAt }) else { return }
        for challenge in unseen where challenge.id != latest.id {
            markOutcomeShown(challenge.id)
        }
        queueOutcome(for: latest, present: pendingOutcomeChallengeID == nil)
    }

    private func queueOutcome(for challenge: FishingChallenge, present: Bool) {
        guard challenge.result != nil else { return }
        guard !hasShownOutcome(challenge.id) else { return }
        pendingOutcomeChallengeID = challenge.id
        if present {
            onPresentChallengeOutcome?(challenge.id)
        }
    }

    private func hasShownOutcome(_ challengeID: String) -> Bool {
        shownOutcomeIDs().contains(challengeID)
    }

    private func markOutcomeShown(_ challengeID: String) {
        var ids = shownOutcomeIDs()
        guard !ids.contains(challengeID) else { return }
        ids.append(challengeID)
        preferences.setString(ids.joined(separator: ","), forKey: shownOutcomeIDsKey)
    }

    private func shownOutcomeIDs() -> [String] {
        guard let raw = preferences.string(forKey: shownOutcomeIDsKey), !raw.isEmpty else {
            return []
        }
        return raw.split(separator: ",").map(String.init)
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
