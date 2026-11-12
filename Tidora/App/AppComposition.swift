import Foundation
import Observation
import SwiftData

@Observable
@MainActor
final class AppComposition {
    let sessionTokenStore: SessionTokenStore
    let apiClient: APIClient
    let tripStore: TripSessionPort
    let catalog: FishingCatalogPort
    let storiesStore: StoriesPort
    let weatherSnapshotStore: WeatherSnapshotPort
    let weatherService: WeatherPort
    let preferences: PreferencesStore
    let tripCoordinator: TripSessionCoordinator

    let workbenchViewModel: WorkbenchViewModel
    let storiesViewModel: StoriesViewModel
    let spotsViewModel: SpotsViewModel
    let debriefViewModel: DebriefViewModel
    let anglerViewModel: AnglerViewModel

    init(modelContext: ModelContext) {
        let secureStore = KeychainStore()
        let sessionTokenStore = SessionTokenStore(secureStore: secureStore)
        let apiClient = URLSessionAPIClient(tokenProvider: sessionTokenStore)
        let tripStore = LocalTripSessionStore()
        let catalog = LocalFishingCatalogStore()
        let storiesStore = LocalStoriesStore()
        let preferences = UserDefaultsPreferencesStore()
        let weatherSnapshotStore = SwiftDataWeatherSnapshotStore(modelContext: modelContext)
        let weatherService = WeatherKitService()
        let tripCoordinator = TripSessionCoordinator(tripStore: tripStore, catalog: catalog)
        let weatherEditor = TripWeatherEditorState(
            weatherService: weatherService,
            snapshotStore: weatherSnapshotStore,
            preferences: preferences
        )

        self.sessionTokenStore = sessionTokenStore
        self.apiClient = apiClient
        self.tripStore = tripStore
        self.catalog = catalog
        self.storiesStore = storiesStore
        self.weatherSnapshotStore = weatherSnapshotStore
        self.weatherService = weatherService
        self.preferences = preferences
        self.tripCoordinator = tripCoordinator

        self.workbenchViewModel = WorkbenchViewModel(
            coordinator: tripCoordinator,
            catalog: catalog,
            weatherEditor: weatherEditor,
            weatherSnapshotStore: weatherSnapshotStore,
            locationProvider: DeviceLocationProvider()
        )
        self.storiesViewModel = StoriesViewModel(storiesStore: storiesStore)
        self.spotsViewModel = SpotsViewModel(
            catalog: catalog,
            tripStore: tripStore,
            weatherSnapshotStore: weatherSnapshotStore
        )
        self.debriefViewModel = DebriefViewModel(tripStore: tripStore)
        self.anglerViewModel = AnglerViewModel(
            checkServicePulse: CheckServicePulseWorkflow(
                servicePulsePort: ServicePulseStore(
                    remote: ServicePulseRemote(apiClient: apiClient)
                )
            ),
            preferences: preferences
        )
    }

    func makePastTripViewModel() -> PastTripViewModel {
        PastTripViewModel(coordinator: tripCoordinator, catalog: catalog)
    }

    func weatherSnapshot(for tripID: String) -> WeatherSnapshotPayload? {
        try? weatherSnapshotStore.loadSnapshot(tripID: tripID)
    }
}
