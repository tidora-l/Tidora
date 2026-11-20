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
            Task { await self?.requestAutoSync(reason: "trip-complete") }
        }

        apiClient.onUnauthorized = { [weak self] in
            Task { @MainActor in
                self?.logout()
            }
        }

        if !isAuthenticated {
            prepareAuthViewModel()
        }

        Task { await self.refreshPublicConfig() }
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
        try? sessionTokenStore.updateToken(nil)
        try? authProfileStore.save(nil)
        isAuthenticated = false
        prepareAuthViewModel()
    }

    private func prepareAuthViewModel() {
        authViewModel = AuthViewModel(
            authRemote: authRemote,
            sessionTokenStore: sessionTokenStore,
            authProfileStore: authProfileStore,
            cloudSync: cloudSync,
            onAuthenticated: { [weak self] in
                self?.isAuthenticated = true
                self?.authViewModel = nil
                self?.refreshAuthenticatedTabs()
            }
        )
    }

    func openChallengeInWorkbench(challengeID: String) {
        guard let challenge = challengesStore.cachedChallenge(id: challengeID)
            ?? challengesViewModel.challenges.first(where: { $0.id == challengeID }) else {
            return
        }
        challengesViewModel.bindWorkbenchChallengeIfNeeded(challengeID)
        workbenchViewModel.prepareChallengeFishing(makeChallengeBanner(from: challenge))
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

    private func refreshAuthenticatedTabs() {
        Task {
            await refreshPublicConfig()
            await challengesViewModel.refresh()
            syncWorkbenchChallengeGearRules()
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
            await requestAutoSync(reason: "foreground")
        }
    }

    func requestAutoSync(reason: String) async {
        guard isAuthenticated else { return }
        do {
            let didSync = try await cloudSync.syncNowIfNeeded(minInterval: 60)
            if didSync {
                AppLogger.debug("Auto sync completed (\(reason))")
                refreshAuthenticatedTabsAfterSync()
            }
        } catch {
            AppLogger.error("Auto sync failed (\(reason)): \(error.localizedDescription)")
        }
    }

    private func refreshAuthenticatedTabsAfterSync() {
        workbenchViewModel.reloadCatalog()
        workbenchViewModel.reloadChatHistory()
        spotsViewModel.refresh()
        debriefViewModel.refresh()
        anglerViewModel.refresh()
        Task {
            await challengesViewModel.refresh()
            syncWorkbenchChallengeGearRules()
        }
    }
}
