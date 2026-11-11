import Foundation
import Observation

@Observable
@MainActor
final class AppComposition {
    let sessionTokenStore: SessionTokenStore
    let apiClient: APIClient
    let tripStore: TripSessionPort
    let catalog: FishingCatalogPort
    let tripCoordinator: TripSessionCoordinator

    let workbenchViewModel: WorkbenchViewModel
    let tripsHomeViewModel: TripsHomeViewModel
    let spotsViewModel: SpotsViewModel
    let debriefViewModel: DebriefViewModel
    let anglerViewModel: AnglerViewModel

    init() {
        let secureStore = KeychainStore()
        let sessionTokenStore = SessionTokenStore(secureStore: secureStore)
        let apiClient = URLSessionAPIClient(tokenProvider: sessionTokenStore)
        let tripStore = LocalTripSessionStore()
        let catalog = LocalFishingCatalogStore()
        let tripCoordinator = TripSessionCoordinator(tripStore: tripStore, catalog: catalog)

        self.sessionTokenStore = sessionTokenStore
        self.apiClient = apiClient
        self.tripStore = tripStore
        self.catalog = catalog
        self.tripCoordinator = tripCoordinator

        self.workbenchViewModel = WorkbenchViewModel(
            coordinator: tripCoordinator,
            catalog: catalog
        )
        self.tripsHomeViewModel = TripsHomeViewModel(coordinator: tripCoordinator)
        self.spotsViewModel = SpotsViewModel(catalog: catalog, tripStore: tripStore)
        self.debriefViewModel = DebriefViewModel(tripStore: tripStore)
        self.anglerViewModel = AnglerViewModel(
            checkServicePulse: CheckServicePulseWorkflow(
                servicePulsePort: ServicePulseStore(
                    remote: ServicePulseRemote(apiClient: apiClient)
                )
            )
        )
    }

    func makePastTripViewModel() -> PastTripViewModel {
        PastTripViewModel(coordinator: tripCoordinator, catalog: catalog)
    }
}
