import Foundation
import Observation

@Observable
@MainActor
final class DebriefViewModel {
    private(set) var allTrips: [TripSession] = []
    private(set) var weatherByTripID: [String: WeatherSnapshotPayload] = [:]
    private(set) var report: InsightsReport?
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    var period: InsightsPeriod = .last30Days {
        didSet { rebuildReport() }
    }

    var spotFilter: InsightsSpotFilter = .all {
        didSet { rebuildReport() }
    }

    var chartWindow: InsightsChartWindow = .trips5 {
        didSet { pruneSelectedTripBarIfNeeded() }
    }

    var choiceKind: InsightsChoiceKind = .baits
    var selectedTripBarID: String?
    var selectedChoice: InsightsChoiceStat?
    var openedTrip: TripSession?

    private let tripStore: TripSessionPort
    private let weatherSnapshotStore: WeatherSnapshotPort
    private let cloudSync: CloudSyncCoordinator?

    init(
        tripStore: TripSessionPort,
        weatherSnapshotStore: WeatherSnapshotPort,
        cloudSync: CloudSyncCoordinator? = nil
    ) {
        self.tripStore = tripStore
        self.weatherSnapshotStore = weatherSnapshotStore
        self.cloudSync = cloudSync
    }

    var availableSpots: [InsightsSpotFilter] {
        report?.availableSpots ?? [.all]
    }

    var chartTripBars: [InsightsTripBar] {
        guard let report else { return [] }
        let all = report.tripBars
        guard all.count > chartWindow.rawValue else { return all }
        return Array(all.suffix(chartWindow.rawValue))
    }

    var selectedTripBar: InsightsTripBar? {
        guard let selectedTripBarID else { return nil }
        return chartTripBars.first { $0.id == selectedTripBarID }
    }

    var activeChoiceStats: [InsightsChoiceStat] {
        guard let report else { return [] }
        switch choiceKind {
        case .baits: return report.baitStats
        case .methods: return report.methodStats
        }
    }

    var maxChoiceRate: Double {
        activeChoiceStats.compactMap(\.catchRatePerHour).max() ?? 0
    }

    func onAppear() {
        refresh(force: false)
    }

    /// Pull-to-refresh: sync cloud trips first, then rebuild insights from local store.
    func refreshFromPull() async {
        if let cloudSync {
            do {
                try await cloudSync.syncNow()
            } catch {
                if !NetworkError.isCancellation(error) {
                    errorMessage = error.localizedDescription
                }
            }
        }
        refresh(force: true)
    }

    func refresh(force: Bool = true) {
        let gate = DataFreshnessGate.shared
        guard gate.begin(
            .insightsTrips,
            ttl: DataFreshnessGate.TTL.localTrips,
            force: force || allTrips.isEmpty
        ) else {
            return
        }
        isLoading = true
        errorMessage = nil
        do {
            allTrips = try tripStore.loadCompletedTrips()
                .filter { $0.status == .completed }
                .sorted { $0.startedAt < $1.startedAt }

            let snapshots = try weatherSnapshotStore.loadAllConfirmedSnapshots()
            weatherByTripID = Dictionary(
                uniqueKeysWithValues: snapshots.map { ($0.tripID, $0) }
            )
            rebuildReport()
            isLoading = false
            gate.end(.insightsTrips, success: true)
        } catch {
            isLoading = false
            gate.end(.insightsTrips, success: false)
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
            report = nil
        }
    }

    func selectTripBar(_ bar: InsightsTripBar) {
        if selectedTripBarID == bar.id {
            selectedTripBarID = nil
        } else {
            selectedTripBarID = bar.id
        }
    }

    func openSelectedTrip() {
        guard let selectedTripBarID else { return }
        openedTrip = allTrips.first { $0.id == selectedTripBarID }
    }

    func openTrip(id: String) {
        openedTrip = allTrips.first { $0.id == id }
    }

    func contributingTrips(for choice: InsightsChoiceStat) -> [TripSession] {
        let idSet = Set(choice.contributingTripIDs)
        return allTrips.filter { idSet.contains($0.id) }.sorted { $0.startedAt > $1.startedAt }
    }

    func weatherSnapshot(for tripID: String) -> WeatherSnapshotPayload? {
        weatherByTripID[tripID]
    }

    func deleteTripRecord(id: String) async {
        do {
            if let cloudSync {
                try await cloudSync.deleteTrip(id: id)
            } else {
                try tripStore.deleteCompletedTrip(id: id)
                try? weatherSnapshotStore.deleteSnapshots(tripID: id)
            }
            if openedTrip?.id == id {
                openedTrip = nil
            }
            if selectedTripBarID == id {
                selectedTripBarID = nil
            }
            DataFreshnessGate.shared.invalidate(.insightsTrips, .spotsTrips)
            refresh(force: true)
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    private func rebuildReport() {
        let next = InsightsStatsEngine.build(
            trips: allTrips,
            weatherByTripID: weatherByTripID,
            period: period,
            spotFilter: spotFilter
        )
        report = next

        if spotFilter.id != InsightsSpotFilter.all.id,
           !next.availableSpots.contains(where: { $0.id == spotFilter.id }) {
            spotFilter = .all
            return
        }
        pruneSelectedTripBarIfNeeded()
    }

    private func pruneSelectedTripBarIfNeeded() {
        guard let selectedTripBarID else { return }
        if !chartTripBars.contains(where: { $0.id == selectedTripBarID }) {
            self.selectedTripBarID = nil
        }
    }
}
