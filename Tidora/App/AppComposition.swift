import Foundation
import Observation
import SwiftData

@Observable
@MainActor
final class AppComposition {
    let sessionTokenStore: SessionTokenStore
    let authProfileStore: AuthProfileStore
    let apiClient: URLSessionAPIClient
    let tripStore: TripSessionPort
    let catalog: FishingCatalogPort
    let storiesStore: StoriesPort
    let challengesStore: ChallengesPort
    let weatherSnapshotStore: WeatherSnapshotPort
    let weatherService: WeatherPort
    let preferences: PreferencesStore
    let tripCoordinator: TripSessionCoordinator
    let cloudSync: CloudSyncCoordinator
    let authRemote: AuthRemote

    let runtimeConfig: RuntimeConfigStore
    let configRemote: ConfigRemote
    let workbenchViewModel: WorkbenchViewModel
    let challengesViewModel: ChallengesViewModel
    let spotsViewModel: SpotsViewModel
    let debriefViewModel: DebriefViewModel
    let anglerViewModel: AnglerViewModel

    private(set) var isAuthenticated: Bool
    private(set) var authViewModel: AuthViewModel?
    /// True while cold-start / post-login routing decides home vs live fishing / PK.
    private(set) var isResolvingLaunchDestination = false
    private var hasCompletedLaunchRouting = false
    private var launchBootstrapTask: Task<Void, Never>?

    init(modelContext: ModelContext) {
        let secureStore = KeychainStore()
        let sessionTokenStore = SessionTokenStore(secureStore: secureStore)
        let authProfileStore = AuthProfileStore(secureStore: secureStore)
        let apiClient = URLSessionAPIClient(tokenProvider: sessionTokenStore)
        let tripStore = LocalTripSessionStore()
        let catalog = LocalFishingCatalogStore()
        let storiesStore = LocalStoriesStore()
        let challengesRemote = ChallengesRemote(apiClient: apiClient)
        let challengesStore = RemoteChallengesStore(remote: challengesRemote)
        let aiChatStore = LocalAIChatStore()
        let preferences = UserDefaultsPreferencesStore()
        let weatherSnapshotStore = SwiftDataWeatherSnapshotStore(modelContext: modelContext)
        let weatherService = WeatherKitService()
        let tripCoordinator = TripSessionCoordinator(tripStore: tripStore, catalog: catalog)
        let weatherEditor = TripWeatherEditorState(
            weatherService: weatherService,
            snapshotStore: weatherSnapshotStore,
            preferences: preferences
        )
        let authRemote = AuthRemote(apiClient: apiClient)
        let syncRemote = SyncRemote(apiClient: apiClient)
        let cloudSync = CloudSyncCoordinator(
            catalog: catalog,
            tripStore: tripStore,
            storiesStore: storiesStore,
            weatherSnapshotStore: weatherSnapshotStore,
            aiChatStore: aiChatStore,
            syncRemote: syncRemote
        )

        self.sessionTokenStore = sessionTokenStore
        self.authProfileStore = authProfileStore
        self.apiClient = apiClient
        self.tripStore = tripStore
        self.catalog = catalog
        self.storiesStore = storiesStore
        self.challengesStore = challengesStore
        self.weatherSnapshotStore = weatherSnapshotStore
        self.weatherService = weatherService
        self.preferences = preferences
        self.tripCoordinator = tripCoordinator
        self.cloudSync = cloudSync
        self.authRemote = authRemote
        self.isAuthenticated = !(sessionTokenStore.accessToken ?? "").isEmpty
        self.runtimeConfig = RuntimeConfigStore()
        self.configRemote = ConfigRemote(apiClient: apiClient)
        SupabaseStorageClient.shared.configureAPIClient(apiClient)

        self.workbenchViewModel = WorkbenchViewModel(
            coordinator: tripCoordinator,
            catalog: catalog,
            weatherEditor: weatherEditor,
            weatherSnapshotStore: weatherSnapshotStore,
            weatherService: weatherService,
            fishingAdviceRemote: FishingAdviceRemote(apiClient: apiClient),
            fishingChatRemote: FishingChatRemote(apiClient: apiClient),
            aiChatStore: aiChatStore,
            locationProvider: DeviceLocationProvider()
        )
        self.challengesViewModel = ChallengesViewModel(
            challengesStore: challengesStore,
            tripStore: tripStore,
            authProfileStore: authProfileStore,
            preferences: preferences,
            authRemote: authRemote,
            socialRemote: SocialRemote(apiClient: apiClient)
        )
        self.spotsViewModel = SpotsViewModel(
            catalog: catalog,
            tripStore: tripStore,
            weatherSnapshotStore: weatherSnapshotStore,
            cloudSync: cloudSync
        )
        self.debriefViewModel = DebriefViewModel(
            tripStore: tripStore,
            weatherSnapshotStore: weatherSnapshotStore,
            cloudSync: cloudSync
        )
        self.anglerViewModel = AnglerViewModel(
            preferences: preferences,
            authProfileStore: authProfileStore,
            authRemote: authRemote,
            cloudSync: cloudSync,
            tripStore: tripStore,
            weatherSnapshotStore: weatherSnapshotStore,
            socialRemote: SocialRemote(apiClient: apiClient)
        )
        self.anglerViewModel.onLogout = { [weak self] in
            self?.logout()
        }
        self.anglerViewModel.onSyncCompleted = { [weak self] in
            self?.refreshAuthenticatedTabs()
        }
        self.workbenchViewModel.onTripCompleted = { [weak self] in
            Task { await self?.requestAutoSync(reason: "trip-complete", force: true) }
        }
        cloudSync.onDidSync = { [weak self] in
            self?.reloadLocalTabsAfterSync()
        }

        apiClient.onUnauthorized = { [weak self] in
            Task { @MainActor in
                self?.logout()
            }
        }

        if isAuthenticated {
            isResolvingLaunchDestination = true
            Task { await self.bootstrapAuthenticatedSession(isLaunch: true) }
        } else {
            prepareAuthViewModel()
            Task { await self.refreshPublicConfig() }
        }
    }

    func refreshPublicConfig() async {
        do {
            let dto = try await configRemote.fetchPublicConfig()
            runtimeConfig.apply(dto)
            await CatchPhotoStore.flushPendingUploads(
                isStorageConfigured: runtimeConfig.isStorageConfigured
            )
        } catch {
            runtimeConfig.markFailed(error.localizedDescription)
            AppLogger.error("Public config load failed: \(error.localizedDescription)")
        }
    }

    func makePastTripViewModel() -> PastTripViewModel {
        PastTripViewModel(coordinator: tripCoordinator, catalog: catalog)
    }

    func weatherSnapshot(for tripID: String) -> WeatherSnapshotPayload? {
        try? weatherSnapshotStore.loadSnapshot(tripID: tripID)
    }

    func logout() {
        launchBootstrapTask?.cancel()
        launchBootstrapTask = nil
        try? sessionTokenStore.updateToken(nil)
        try? authProfileStore.save(nil)
        DataFreshnessGate.shared.invalidateAll()
        cloudSync.reset()
        isAuthenticated = false
        isResolvingLaunchDestination = false
        hasCompletedLaunchRouting = false
        prepareAuthViewModel()
    }

    private func prepareAuthViewModel() {
        authViewModel = AuthViewModel(
            authRemote: authRemote,
            sessionTokenStore: sessionTokenStore,
            authProfileStore: authProfileStore,
            preferences: preferences,
            cloudSync: cloudSync,
            onAuthenticated: { [weak self] in
                guard let self else { return }
                self.isAuthenticated = true
                self.authViewModel = nil
                self.hasCompletedLaunchRouting = false
                self.isResolvingLaunchDestination = true
                Task { await self.bootstrapAuthenticatedSession(isLaunch: true) }
            }
        )
    }

    /// Restores local trip state and refreshes challenges before revealing tabs,
    /// so anglers in normal / PK fishing land on Workbench without a home flash.
    private func bootstrapAuthenticatedSession(isLaunch: Bool) async {
        if isLaunch {
            if let launchBootstrapTask {
                await launchBootstrapTask.value
                return
            }
            isResolvingLaunchDestination = true
            let task = Task { @MainActor in
                await self.performAuthenticatedBootstrapWork(forceChallengeRefresh: true)
            }
            launchBootstrapTask = task
            await task.value
            if !Task.isCancelled {
                hasCompletedLaunchRouting = true
            }
            isResolvingLaunchDestination = false
            launchBootstrapTask = nil
            // Home renders from the local cache first; the cloud copy catches up behind it.
            if hasCompletedLaunchRouting {
                Task { await self.requestAutoSync(reason: "launch") }
            }
            return
        }

        await performAuthenticatedBootstrapWork(forceChallengeRefresh: false)
    }

    private func performAuthenticatedBootstrapWork(forceChallengeRefresh: Bool) async {
        await refreshPublicConfig()
        guard !Task.isCancelled else { return }
        workbenchViewModel.restoreSession()
        workbenchViewModel.reloadCatalog()
        workbenchViewModel.reloadChatHistory()
        spotsViewModel.refresh()
        debriefViewModel.refresh()
        anglerViewModel.refresh()
        await challengesViewModel.refresh(showBusy: false, force: forceChallengeRefresh)
        guard !Task.isCancelled else { return }
        syncWorkbenchChallengeGearRules()
        _ = enforceLiveChallengeWorkbenchRouting()
    }

    func openChallengeInWorkbench(challengeID: String) {
        guard let challenge = challengesStore.cachedChallenge(id: challengeID)
            ?? challengesViewModel.challenges.first(where: { $0.id == challengeID }) else {
            return
        }
        challengesViewModel.bindWorkbenchChallengeIfNeeded(challengeID)
        workbenchViewModel.prepareChallengeFishing(makeChallengeBanner(from: challenge))
        ensureChallengeRulesConfirmed(challenge)
    }

    private func makeChallengeBanner(from challenge: FishingChallenge) -> ChallengeWorkbenchBanner {
        ChallengeWorkbenchBanner(
            challengeID: challenge.id,
            name: challenge.name,
            endsAt: challenge.endsAt,
            winRuleTitle: challenge.winRule.shortTitle,
            requiresCatchPhoto: challenge.requiresCatchPhoto,
            requiredMethodName: challenge.requiredMethodName,
            requiredBaitCategoryID: challenge.requiredBaitCategoryID
        )
    }

    /// Keep Workbench lock rules in sync after challenge list refresh / restore.
    func syncWorkbenchChallengeGearRules() {
        let challengeID = workbenchViewModel.challengeBanner?.challengeID
            ?? workbenchViewModel.trip?.challengeID
        guard let challengeID,
              let challenge = challengesStore.cachedChallenge(id: challengeID)
                ?? challengesViewModel.challenges.first(where: { $0.id == challengeID }) else {
            return
        }
        workbenchViewModel.bindChallengeBanner(makeChallengeBanner(from: challenge))
    }

    /// True while a live PK (or its in-progress challenge trip) should keep the user on Workbench.
    var isPinnedToChallengeWorkbench: Bool {
        if challengesViewModel.liveFishableChallenge != nil {
            return true
        }
        guard workbenchViewModel.isChallengeLinkedTrip else { return false }
        switch workbenchViewModel.phase {
        case .fishing, .paused, .review:
            return true
        case .ready, .completed:
            return false
        }
    }

    /// Opens / restores Workbench for a live matchup. Returns whether Workbench should stay selected.
    @discardableResult
    func enforceLiveChallengeWorkbenchRouting() -> Bool {
        workbenchViewModel.restoreSession()
        discardOrphanChallengeTripIfNeeded()

        if workbenchViewModel.isChallengeLinkedTrip {
            switch workbenchViewModel.phase {
            case .fishing, .paused, .review:
                // Review hold must stay pinned even if remote pin already released.
                if workbenchViewModel.isReviewHoldActive || workbenchViewModel.phase == .review {
                    syncWorkbenchChallengeGearRules()
                    return true
                }
                if challengesViewModel.liveFishableChallenge?.id
                    == (workbenchViewModel.challengeBanner?.challengeID
                        ?? workbenchViewModel.trip?.challengeID) {
                    syncWorkbenchChallengeGearRules()
                    return true
                }
                // Challenge no longer fishable — drop orphan local trip below.
                break
            case .ready, .completed:
                break
            }
        }

        guard let challenge = challengesViewModel.liveFishableChallenge else {
            clearStaleChallengeWorkbenchPinIfNeeded()
            return false
        }

        if workbenchViewModel.challengeBanner?.challengeID == challenge.id {
            // Only auto-start when Workbench is ready and not mid save/review.
            if workbenchViewModel.trip == nil,
               workbenchViewModel.phase == .ready,
               !workbenchViewModel.isReviewHoldActive {
                workbenchViewModel.startChallengeFishing()
            }
            return true
        }

        // Do not reopen / restart a match while the angler is on the save dashboard.
        if workbenchViewModel.isReviewHoldActive || workbenchViewModel.phase == .review {
            return true
        }

        openChallengeInWorkbench(challengeID: challenge.id)
        return true
    }

    private func clearStaleChallengeWorkbenchPinIfNeeded() {
        guard workbenchViewModel.trip == nil else { return }
        guard workbenchViewModel.phase == .ready || workbenchViewModel.phase == .completed else { return }
        guard workbenchViewModel.challengeBanner != nil
            || challengesViewModel.activeWorkbenchChallengeID != nil else { return }
        workbenchViewModel.clearChallengeBanner()
        challengesViewModel.clearWorkbenchBinding()
    }

    /// Drops a local challenge-linked active trip when that match is no longer fishable
    /// (cancelled / already submitted). Clears dirty state left by settle races.
    private func discardOrphanChallengeTripIfNeeded() {
        guard !workbenchViewModel.isReviewHoldActive else { return }
        guard workbenchViewModel.phase != .review else { return }
        guard let challengeID = workbenchViewModel.trip?.challengeID
            ?? workbenchViewModel.challengeBanner?.challengeID else { return }

        if let live = challengesViewModel.liveFishableChallenge, live.id == challengeID {
            return
        }

        let stillFishable = challengesViewModel.myChallenges.contains {
            $0.id == challengeID && $0.shouldPinWorkbench(for: challengesViewModel.currentUserID)
        }
        guard !stillFishable else { return }

        if workbenchViewModel.trip?.challengeID == challengeID {
            try? tripStore.saveActiveTrip(nil)
            workbenchViewModel.restoreSession()
        }
        workbenchViewModel.clearChallengeBanner()
        workbenchViewModel.dismissChallengeTripSetupPrompt()
        if challengesViewModel.activeWorkbenchChallengeID == challengeID {
            challengesViewModel.clearWorkbenchBinding()
        }
    }

    private func ensureChallengeRulesConfirmed(_ challenge: FishingChallenge) {
        let uid = challengesViewModel.currentUserID
        guard let me = challenge.participant(userID: uid), me.rulesConfirmedAt == nil else { return }
        Task {
            await challengesViewModel.confirmRules(challengeID: challenge.id)
        }
    }

    private func refreshAuthenticatedTabs() {
        Task {
            if !hasCompletedLaunchRouting {
                await bootstrapAuthenticatedSession(isLaunch: true)
                return
            }
            await refreshPublicConfig()
            await challengesViewModel.refresh(showBusy: false, force: false)
            syncWorkbenchChallengeGearRules()
            _ = enforceLiveChallengeWorkbenchRouting()
        }
        workbenchViewModel.reloadCatalog()
        workbenchViewModel.reloadChatHistory()
        spotsViewModel.refresh()
        debriefViewModel.refresh()
        anglerViewModel.refresh()
    }

    func handleSceneBecameActive() {
        Task {
            await refreshPublicConfig()
            guard isAuthenticated else { return }
            if !hasCompletedLaunchRouting {
                await bootstrapAuthenticatedSession(isLaunch: true)
                return
            }
            await requestAutoSync(reason: "foreground")
            await challengesViewModel.refresh(showBusy: false, force: false)
            syncWorkbenchChallengeGearRules()
            _ = enforceLiveChallengeWorkbenchRouting()
        }
    }

    /// Tab entry: screens already show cached data; refresh the cloud copy only when stale.
    func revalidateOnTabEntry() {
        guard isAuthenticated, hasCompletedLaunchRouting else { return }
        Task { await requestAutoSync(reason: "tab") }
    }

    func requestAutoSync(reason: String, force: Bool = false) async {
        guard isAuthenticated else { return }
        do {
            let didSync: Bool
            if force {
                try await cloudSync.syncNow()
                didSync = true
            } else {
                didSync = try await cloudSync.syncNowIfNeeded(
                    minInterval: DataFreshnessGate.TTL.cloudBundle,
                    failureBackoff: DataFreshnessGate.TTL.cloudBundleFailureBackoff
                )
            }
            if didSync {
                AppLogger.debug("Auto sync completed (\(reason))")
            }
        } catch {
            guard !NetworkError.isCancellation(error) else { return }
            AppLogger.error("Auto sync failed (\(reason)): \(error.localizedDescription)")
        }
    }

    /// Local stores were just replaced by the cloud bundle; re-read them everywhere.
    private func reloadLocalTabsAfterSync() {
        guard isAuthenticated else { return }
        DataFreshnessGate.shared.invalidate(
            .spotsTrips,
            .insightsTrips,
            .stories,
            .workbenchCatalog
        )
        workbenchViewModel.reloadCatalog()
        workbenchViewModel.reloadChatHistory()
        spotsViewModel.refresh()
        debriefViewModel.refresh()
        anglerViewModel.refresh()
    }
}
