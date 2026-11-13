import Foundation

@MainActor
final class CloudSyncCoordinator {
    private let catalog: FishingCatalogPort
    private let tripStore: TripSessionPort
    private let storiesStore: StoriesPort
    private let weatherSnapshotStore: WeatherSnapshotPort
    private let aiChatStore: AIChatPort
    private let syncRemote: SyncRemote

    init(
        catalog: FishingCatalogPort,
        tripStore: TripSessionPort,
        storiesStore: StoriesPort,
        weatherSnapshotStore: WeatherSnapshotPort,
        aiChatStore: AIChatPort,
        syncRemote: SyncRemote
    ) {
        self.catalog = catalog
        self.tripStore = tripStore
        self.storiesStore = storiesStore
        self.weatherSnapshotStore = weatherSnapshotStore
        self.aiChatStore = aiChatStore
        self.syncRemote = syncRemote
    }

    func syncNow() async throws {
        let spots = try catalog.loadSpots()
        let lures = try catalog.loadLures()
        let trips = try tripStore.loadCompletedTrips().filter { $0.status == .completed }
        let weatherSnapshots = try weatherSnapshotStore.loadAllConfirmedSnapshots()
        let stories = try storiesStore.loadStories()
        let aiChatMessages = try aiChatStore.loadMessages()

        let snapshot = try await syncRemote.syncFull(
            SyncBundlePayload(
                spots: spots,
                lures: lures,
                trips: trips,
                weatherSnapshots: weatherSnapshots,
                stories: stories,
                aiChatMessages: aiChatMessages
            )
        )

        try catalog.replaceAllSpots(snapshot.spots)
        try catalog.replaceAllLures(snapshot.lures)
        try tripStore.replaceAllCompletedTrips(snapshot.trips.filter { $0.status == .completed })
        try storiesStore.replaceAllStories(snapshot.stories)
        try aiChatStore.replaceAllMessages(snapshot.aiChatMessages ?? [])

        for weather in snapshot.weatherSnapshots where weather.isDraft == false {
            var payload = weather
            if payload.updatedAt == nil {
                payload.updatedAt = payload.confirmedAt ?? payload.fetchedAt ?? Date()
            }
            try weatherSnapshotStore.upsertSnapshot(payload)
        }
    }
}
