import Foundation

@MainActor
final class CloudSyncCoordinator {
    private let catalog: FishingCatalogPort
    private let tripStore: TripSessionPort
    private let storiesStore: StoriesPort
    private let weatherSnapshotStore: WeatherSnapshotPort
    private let aiChatStore: AIChatPort
    private let syncRemote: SyncRemote
    private let mediaAssetIndex: LocalMediaAssetIndexStore
    private var lastSyncAt: Date?
    private var lastFailureAt: Date?
    private var inFlightSync: Task<Void, Error>?

    /// Fired once per successful bundle sync so every screen can re-read local stores.
    var onDidSync: (() -> Void)?

    var isSyncing: Bool { inFlightSync != nil }

    init(
        catalog: FishingCatalogPort,
        tripStore: TripSessionPort,
        storiesStore: StoriesPort,
        weatherSnapshotStore: WeatherSnapshotPort,
        aiChatStore: AIChatPort,
        syncRemote: SyncRemote,
        mediaAssetIndex: LocalMediaAssetIndexStore? = nil
    ) {
        self.catalog = catalog
        self.tripStore = tripStore
        self.storiesStore = storiesStore
        self.weatherSnapshotStore = weatherSnapshotStore
        self.aiChatStore = aiChatStore
        self.syncRemote = syncRemote
        self.mediaAssetIndex = mediaAssetIndex ?? LocalMediaAssetIndexStore()
    }

    /// Returns `true` when a sync ran (or an in-flight one was joined), `false` when the
    /// local copy is still fresh or a recent failure is backing off.
    @discardableResult
    func syncNowIfNeeded(
        minInterval: TimeInterval = 60,
        failureBackoff: TimeInterval = 30
    ) async throws -> Bool {
        if inFlightSync == nil {
            let now = Date()
            if let lastSyncAt, now.timeIntervalSince(lastSyncAt) < minInterval {
                return false
            }
            if let lastFailureAt, now.timeIntervalSince(lastFailureAt) < failureBackoff {
                return false
            }
        }
        try await syncNow()
        return true
    }

    /// Concurrent callers share a single network round-trip.
    func syncNow() async throws {
        if let inFlightSync {
            try await inFlightSync.value
            return
        }
        let task = Task { @MainActor in
            try await self.performSync()
        }
        inFlightSync = task
        defer { inFlightSync = nil }
        do {
            try await task.value
            lastSyncAt = Date()
            lastFailureAt = nil
            onDidSync?()
        } catch {
            lastFailureAt = Date()
            throw error
        }
    }

    /// Clears throttle state so the next account always pulls fresh data.
    func reset() {
        inFlightSync?.cancel()
        inFlightSync = nil
        lastSyncAt = nil
        lastFailureAt = nil
    }

    private func performSync() async throws {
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

        let hydratedTrips = applyMediaAssets(
            to: snapshot.trips.filter { $0.status == .completed },
            mediaAssets: snapshot.mediaAssets ?? []
        )
        try tripStore.replaceAllCompletedTrips(hydratedTrips)
        try storiesStore.replaceAllStories(snapshot.stories)
        try aiChatStore.replaceAllMessages(snapshot.aiChatMessages ?? [])
        try mediaAssetIndex.replaceAll(snapshot.mediaAssets ?? [])

        for weather in snapshot.weatherSnapshots where weather.isDraft == false {
            var payload = weather
            if payload.updatedAt == nil {
                payload.updatedAt = payload.confirmedAt ?? payload.fetchedAt ?? Date()
            }
            try weatherSnapshotStore.upsertSnapshot(payload)
        }
    }

    /// Deletes a completed trip locally and best-effort removes it from the cloud.
    func deleteTrip(id: String) async throws {
        let trips = try tripStore.loadCompletedTrips()
        if let trip = trips.first(where: { $0.id == id }) {
            for entry in trip.catches {
                CatchPhotoStore.delete(fileName: entry.photoFileName)
            }
        }
        try tripStore.deleteCompletedTrip(id: id)
        try? weatherSnapshotStore.deleteSnapshots(tripID: id)
        do {
            try await syncRemote.deleteTrip(id: id)
        } catch {
            AppLogger.error("Remote trip delete failed: \(error.localizedDescription)")
        }
    }

    /// Fills missing catch `photoURL` from server media_assets when present.
    private func applyMediaAssets(
        to trips: [TripSession],
        mediaAssets: [MediaAsset]
    ) -> [TripSession] {
        guard !mediaAssets.isEmpty else { return trips }

        let byCatchID: [String: MediaAsset] = Dictionary(
            mediaAssets.compactMap { asset -> (String, MediaAsset)? in
                guard let catchID = asset.catchID, !catchID.isEmpty else { return nil }
                return (catchID, asset)
            },
            uniquingKeysWith: { _, latest in latest }
        )
        let byTripPath: [String: MediaAsset] = Dictionary(
            mediaAssets.map { ("\($0.tripID)|\($0.objectPath)", $0) },
            uniquingKeysWith: { _, latest in latest }
        )

        return trips.map { trip in
            var next = trip
            next.catches = trip.catches.map { entry in
                var catchEntry = entry
                if let url = catchEntry.photoURL, !url.isEmpty {
                    return catchEntry
                }
                if let asset = byCatchID[entry.id],
                   let url = CatchEntry.normalizedPhotoPath(asset.publicURL) {
                    catchEntry.photoURL = url
                    if catchEntry.photoFileName == nil {
                        catchEntry.photoFileName = CatchEntry.normalizedPhotoPath(asset.objectPath)
                    }
                    return catchEntry
                }
                if let path = entry.photoFileName,
                   let asset = byTripPath["\(trip.id)|\(path)"],
                   let url = CatchEntry.normalizedPhotoPath(asset.publicURL) {
                    catchEntry.photoURL = url
                }
                return catchEntry
            }
            return next
        }
    }
}
