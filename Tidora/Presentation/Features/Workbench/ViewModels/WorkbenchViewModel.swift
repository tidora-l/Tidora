import CoreLocation
import Foundation
import Observation

enum WorkbenchPhase: Equatable {
    case ready
    case fishing
    case paused
    case review
    case completed
}

enum WorkbenchSheet: Identifiable, Equatable {
    case spotPicker
    case switchLure
    case switchMethod
    case logCatch
    case tripSettings
    case moreDetails
    case pastTrip
    case fullTimeline
    case weatherLocation

    var id: String {
        switch self {
        case .spotPicker: return "spot"
        case .switchLure: return "switch"
        case .switchMethod: return "method"
        case .logCatch: return "catch"
        case .tripSettings: return "settings"
        case .moreDetails: return "more"
        case .pastTrip: return "past"
        case .fullTimeline: return "timeline"
        case .weatherLocation: return "weatherLocation"
        }
    }
}

enum TimelineEventKind: Equatable {
    case catchLogged
    case lureSwitch
    case pause
    case resume
}

struct TimelineEventItem: Identifiable, Equatable {
    let id: String
    let kind: TimelineEventKind
    let at: Date
    let title: String
    let detail: String
}

@Observable
@MainActor
final class WorkbenchViewModel {
    private(set) var phase: WorkbenchPhase = .ready
    private(set) var trip: TripSession?
    private(set) var now: Date = Date()
    private(set) var completedTrip: TripSession?
    private(set) var spots: [FishingSpotRecord] = []
    private(set) var lures: [LureRecord] = []

    var selectedSpot: FishingSpotRecord?
    var methodName: String
    var selectedLure: LureRef = .notRecorded
    var selectedBaitNote = ""
    var errorMessage: String?
    var toastMessage: String?
    var toastAllowsUndo = false
    var activeSheet: WorkbenchSheet?
    var showCollectCatch = false
    private var lastLoggedCatchID: String?

    var switchSelectedLure: LureRef?
    var selectedBaitCategory: BaitCategory?
    var baitUsageNote = ""
    var newSpotName = ""

    var selectedSpeciesID: String?
    var useUnknownSpecies = false
    var useOtherSpecies = false
    var customSpeciesName = ""
    var quantityText = "1"
    var lengthText = ""
    var weightText = ""
    var caughtAt = Date()
    var catchPhotoData: Data?
    var catchPhotoFileName: String?

    var weatherNote = ""
    var tideNote = ""
    var notes = ""

    let weatherEditor: TripWeatherEditorState
    private(set) var completedWeatherSnapshot: WeatherSnapshotPayload?

    private let coordinator: TripSessionCoordinator
    private let catalog: FishingCatalogPort
    private let weatherSnapshotStore: WeatherSnapshotPort
    private let locationProvider: DeviceLocationProvider
    private var tickerTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var isEndingTrip = false

    init(
        coordinator: TripSessionCoordinator,
        catalog: FishingCatalogPort,
        weatherEditor: TripWeatherEditorState,
        weatherSnapshotStore: WeatherSnapshotPort,
        locationProvider: DeviceLocationProvider
    ) {
        self.coordinator = coordinator
        self.catalog = catalog
        self.weatherEditor = weatherEditor
        self.weatherSnapshotStore = weatherSnapshotStore
        self.locationProvider = locationProvider
        self.methodName = catalog.lastMethodName()
        reloadCatalog()
        restoreSession()
    }

    var effectiveSeconds: TimeInterval {
        guard let trip else { return 0 }
        return TripTimelineCalculator.effectiveFishingSeconds(trip: trip, referenceDate: now)
    }

    var pausedSeconds: TimeInterval {
        guard let trip else { return 0 }
        let end = trip.endedAt ?? now
        let span = max(0, end.timeIntervalSince(trip.startedAt))
        return max(0, span - effectiveSeconds)
    }

    var currentLureSeconds: TimeInterval {
        guard let trip, let segment = trip.currentSegment else { return 0 }
        return TripTimelineCalculator.segmentEffectiveSeconds(
            segment: segment,
            pauses: trip.pauses,
            referenceDate: now
        )
    }

    var currentLureCatchCount: Int {
        guard let trip, let segment = trip.currentSegment else { return 0 }
        return TripTimelineCalculator.catchCount(for: segment.id, in: trip)
    }

    var activeTimeText: String {
        DurationText.format(effectiveSeconds)
    }

    var startedLabel: String {
        guard let trip else { return "" }
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        let paused = Int((pausedSeconds / 60).rounded())
        return "Started \(formatter.string(from: trip.startedAt)) · \(paused)m paused"
    }

    var headerDateText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d"
        return formatter.string(from: Date()).uppercased()
    }

    var spotTitle: String {
        trip?.spot?.name ?? selectedSpot?.name ?? "No spot selected"
    }

    var methodSubtitle: String {
        let method = trip?.methodName ?? methodName
        let waterText = selectedSpot?.waterType ?? "Shore"
        return "\(waterText) · \(method) Fishing"
    }

    var currentLure: LureRef {
        trip?.currentSegment?.lure ?? selectedLure
    }

    var currentBaitNote: String? {
        if let note = trip?.currentSegment?.note, !note.isEmpty {
            return note
        }
        if trip == nil {
            let trimmed = selectedBaitNote.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        return nil
    }

    /// Most recently used saved spot for Workbench quick pick.
    var latestSavedSpot: FishingSpotRecord? {
        spots.sorted { ($0.lastVisitedAt ?? .distantPast) > ($1.lastVisitedAt ?? .distantPast) }.first
    }

    /// Last 3 distinct baits the angler has used, newest first.
    var recentUniqueBaits: [LureRef] {
        var seen = Set<String>()
        var result: [LureRef] = []
        for record in lures {
            guard let categoryID = record.categoryID,
                  BaitCategory(rawValue: categoryID) != nil
            else { continue }
            guard seen.insert(categoryID).inserted else { continue }
            let ref = BaitCategory(rawValue: categoryID)?.makeRef() ?? record.asRef
            result.append(ref)
            if result.count == 3 { break }
        }
        return result
    }

    var recap: TripRecap? {
        guard let completedTrip else { return nil }
        return TripTimelineCalculator.makeRecap(trip: completedTrip)
    }

    var reviewRecap: TripRecap? {
        guard let trip else { return nil }
        return TripTimelineCalculator.makeRecap(trip: trip, referenceDate: trip.endedAt ?? now)
    }

    var timelineEvents: [TimelineEventItem] {
        guard let source = trip ?? completedTrip else { return [] }
        return Self.buildTimeline(from: source)
    }

    var recentTimelineEvents: [TimelineEventItem] {
        Array(timelineEvents.prefix(4))
    }

    func onAppear() {
        reloadCatalog()
        restoreSession()
        if phase == .fishing || phase == .paused {
            startTicker()
        }
    }

    func onDisappear() {
        stopTicker()
    }

    func reloadCatalog() {
        do {
            spots = try catalog.loadSpots()
            lures = try catalog.loadLures()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func restoreSession() {
        do {
            guard let active = try coordinator.currentTrip() else {
                if phase != .completed {
                    trip = nil
                    phase = .ready
                    stopTicker()
                }
                return
            }
            trip = active
            if active.needsCompletion {
                phase = .review
                stopTicker()
                weatherEditor.bindTripID(active.id)
                weatherEditor.prepare(for: active)
            } else if active.status == .paused {
                phase = .paused
                startTicker()
            } else if active.isLive {
                phase = .fishing
                startTicker()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func present(_ sheet: WorkbenchSheet) {
        if sheet == .logCatch {
            openCollectCatch()
            return
        }
        if sheet == .switchLure {
            prepareBaitPicker(from: currentLure)
        }
        if sheet == .spotPicker {
            newSpotName = ""
        }
        activeSheet = sheet
    }

    func dismissSheet() {
        activeSheet = nil
    }

    func openCollectCatch() {
        selectedSpeciesID = nil
        useUnknownSpecies = false
        useOtherSpecies = false
        customSpeciesName = ""
        quantityText = "1"
        lengthText = ""
        weightText = ""
        caughtAt = Date()
        catchPhotoData = nil
        catchPhotoFileName = nil
        errorMessage = nil
        showCollectCatch = true
    }

    var selectedCatalogSpecies: FishSpecies? {
        FishSpeciesCatalog.species(id: selectedSpeciesID)
    }

    var selectedCatchPrefersCount: Bool {
        useOtherSpecies || (selectedCatalogSpecies?.prefersCountOverLength ?? false)
    }

    func dismissCollectCatch() {
        showCollectCatch = false
        catchPhotoData = nil
        errorMessage = nil
    }

    func selectCatchSpecies(_ species: FishSpecies) {
        selectedSpeciesID = species.id
        useUnknownSpecies = false
        useOtherSpecies = false
        customSpeciesName = ""
    }

    func selectUnknownCatchSpecies() {
        selectedSpeciesID = nil
        useUnknownSpecies = true
        useOtherSpecies = false
        customSpeciesName = ""
    }

    func selectOtherCatchSpecies() {
        selectedSpeciesID = FishSpeciesCatalog.otherSpeciesID
        useUnknownSpecies = false
        useOtherSpecies = true
    }

    func setCatchPhotoData(_ data: Data?) {
        catchPhotoData = data
        catchPhotoFileName = nil
    }

    var collectCatchBaitLabel: String {
        guard let lure = trip?.currentSegment?.lure else { return "Not Recorded" }
        if lure.isUnrecorded { return "Not Recorded" }
        return lure.categoryTitle ?? lure.name
    }

    var collectCatchMethodLabel: String {
        trip?.methodName ?? methodName
    }

    var measurementSystem: MeasurementSystemPreference {
        MeasurementSystemPreference.resolved(from: UserDefaultsPreferencesStore())
    }

    func selectMethod(_ name: String) {
        methodName = name
        catalog.saveLastMethodName(name)
    }

    func switchMethod(_ name: String) {
        if phase == .fishing || phase == .paused {
            do {
                trip = try coordinator.updateActiveTripMethod(name)
                methodName = name
                errorMessage = nil
                dismissSheet()
            } catch {
                errorMessage = error.localizedDescription
            }
            return
        }
        selectMethod(name)
        dismissSheet()
    }

    func selectSpot(_ spot: FishingSpotRecord?) {
        selectedSpot = spot
        activeSheet = nil
    }

    func skipSpot() {
        selectedSpot = nil
        activeSheet = nil
    }

    func createSpotAndSelect() {
        let trimmed = newSpotName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let spot = FishingSpotRecord(
            id: UUID().uuidString,
            name: trimmed,
            waterType: "Shore",
            region: "Unspecified",
            note: nil,
            lastVisitedAt: Date()
        )
        persistSelectedSpot(spot)
    }

    func saveMapSelectedSpot(_ spot: FishingSpotRecord) {
        persistSelectedSpot(spot)
    }

    private func persistSelectedSpot(_ spot: FishingSpotRecord) {
        do {
            try catalog.saveSpot(spot)
            selectedSpot = spot
            reloadCatalog()
            activeSheet = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func startFishing() {
        do {
            let spotRef: SpotRef? = {
                if let selectedSpot {
                    return SpotRef(
                        id: selectedSpot.id,
                        name: selectedSpot.name,
                        latitude: selectedSpot.latitude,
                        longitude: selectedSpot.longitude
                    )
                }
                return nil
            }()
            let note = selectedBaitNote.trimmingCharacters(in: .whitespacesAndNewlines)
            let started = try coordinator.startTrip(
                StartTripInput(
                    spot: spotRef,
                    methodName: methodName,
                    lure: selectedLure,
                    baitNote: note.isEmpty ? nil : note
                )
            )
            trip = started
            phase = .fishing
            startTicker()
            reloadCatalog()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func selectNotRecordedBait() {
        switchSelectedLure = .notRecorded
        selectedBaitCategory = nil
        baitUsageNote = ""
    }

    func selectRecentBait(_ lure: LureRef) {
        switchSelectedLure = lure
        selectedBaitCategory = lure.category
        // Keep the usage note for this selection session; do not reuse old notes.
    }

    func selectBaitCategory(_ category: BaitCategory) {
        selectedBaitCategory = category
        switchSelectedLure = nil
    }

    func applySelectedBaitForReady() {
        do {
            selectedLure = try resolveSwitchLure()
            selectedBaitNote = resolvedBaitNote() ?? ""
            activeSheet = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func confirmSwitchLure() {
        do {
            let lure = try resolveSwitchLure()
            trip = try coordinator.switchLure(to: lure, note: resolvedBaitNote())
            phase = trip?.status == .paused ? .paused : .fishing
            activeSheet = nil
            reloadCatalog()
            showToast("Bait / lure updated")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveCatch() {
        do {
            let speciesID: String?
            let species: String
            let unknown: Bool
            if useUnknownSpecies {
                speciesID = nil
                species = "Unknown Species"
                unknown = true
            } else if useOtherSpecies || selectedSpeciesID == FishSpeciesCatalog.otherSpeciesID {
                let trimmed = customSpeciesName.trimmingCharacters(in: .whitespacesAndNewlines)
                speciesID = FishSpeciesCatalog.otherSpeciesID
                species = trimmed.isEmpty ? "Other Species" : trimmed
                unknown = false
            } else if let selected = FishSpeciesCatalog.species(id: selectedSpeciesID) {
                speciesID = selected.id
                species = selected.name
                unknown = false
            } else {
                throw TripSessionError.invalidState("Choose a species from the catalog")
            }

            let system = measurementSystem
            let prefersCount = useOtherSpecies
                || (FishSpeciesCatalog.species(id: speciesID)?.prefersCountOverLength ?? false)
            let quantity = max(1, Int(quantityText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 1)
            let lengthCm = CatchMeasurementConverter.lengthInputToCm(lengthText, system: system)
            let weightKg = CatchMeasurementConverter.weightInputToKg(weightText, system: system)

            var photoFileName: String?
            if let catchPhotoData {
                photoFileName = try CatchPhotoStore.saveJPEG(catchPhotoData)
            }

            let lure = trip?.currentSegment?.lure
            let baitName: String? = {
                guard let lure else { return nil }
                if lure.isUnrecorded { return "Not Recorded" }
                return lure.categoryTitle ?? lure.name
            }()

            let previousIDs = Set(trip?.catches.map(\.id) ?? [])
            trip = try coordinator.logCatch(
                LogCatchInput(
                    speciesID: speciesID,
                    speciesName: species,
                    isUnknownSpecies: unknown,
                    quantity: prefersCount ? quantity : 1,
                    lengthCm: lengthCm,
                    weightKg: weightKg,
                    photoAssetName: photoFileName == nil ? "paper" : nil,
                    photoFileName: photoFileName,
                    caughtAt: caughtAt,
                    methodName: trip?.methodName ?? methodName,
                    baitName: baitName,
                    baitCategoryID: lure?.categoryID
                )
            )
            lastLoggedCatchID = trip?.catches.first(where: { !previousIDs.contains($0.id) })?.id
            phase = trip?.status == .paused ? .paused : .fishing
            dismissCollectCatch()
            showToast("Catch saved", allowsUndo: true)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func undoLastCatch() {
        guard let catchID = lastLoggedCatchID else { return }
        let photoToDelete = trip?.catches.first(where: { $0.id == catchID })?.photoFileName
        do {
            trip = try coordinator.undoCatch(id: catchID)
            CatchPhotoStore.delete(fileName: photoToDelete)
            lastLoggedCatchID = nil
            showToast("Catch removed")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func pause() {
        do {
            trip = try coordinator.pause()
            phase = .paused
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func resume() {
        do {
            trip = try coordinator.resume()
            phase = .fishing
            startTicker()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func beginEnding() {
        guard phase == .fishing || phase == .paused else { return }
        guard !isEndingTrip else { return }
        isEndingTrip = true
        defer { isEndingTrip = false }

        do {
            errorMessage = nil
            trip = try coordinator.beginEnding()
            phase = .review
            stopTicker()
            weatherEditor.resetForNewReview()
            if let trip {
                weatherEditor.bindTripID(trip.id)
                weatherEditor.prepare(for: trip)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func keepFishing() {
        guard let tripID = trip?.id else { return }
        weatherEditor.cancelInFlightFetch()
        weatherEditor.clearDraft(tripID: tripID)
        weatherEditor.resetForNewReview()
        do {
            trip = try coordinator.reopenForContinuedFishing()
            phase = .fishing
            startTicker()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveAndViewRecap() {
        guard let activeTrip = trip else { return }
        weatherEditor.persistDraft(tripID: activeTrip.id)

        guard let weatherPayload = weatherEditor.buildConfirmedPayload(
            tripID: activeTrip.id,
            tripEndedAt: activeTrip.endedAt
        ) else {
            errorMessage = "Fix the highlighted weather fields before saving."
            return
        }

        // Keep the trip location snapshot. Do not replace it with a later catalog edit.
        let spotForSave = activeTrip.spot

        do {
            errorMessage = nil
            try weatherSnapshotStore.upsertSnapshot(weatherPayload)
            try weatherSnapshotStore.deleteDraft(tripID: activeTrip.id)

            let finished = try coordinator.saveAndComplete(
                weatherNote: weatherNote.nilIfBlank,
                tideNote: tideNote.nilIfBlank,
                notes: notes.nilIfBlank,
                spot: spotForSave
            )
            weatherEditor.cancelInFlightFetch()
            completedWeatherSnapshot = weatherPayload
            completedTrip = finished
            trip = nil
            phase = .completed
            stopTicker()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func chooseWeatherLocation() {
        present(.weatherLocation)
    }

    func applyWeatherLocationFromMap(_ spot: FishingSpotRecord) {
        guard let currentTrip = trip, let latitude = spot.latitude, let longitude = spot.longitude else {
            dismissSheet()
            return
        }

        let snapshot = SpotRef(
            id: currentTrip.spot?.id ?? spot.id,
            name: currentTrip.spot?.name ?? spot.name,
            latitude: latitude,
            longitude: longitude
        )

        do {
            let updated = try coordinator.updateActiveTripSpot(snapshot)
            trip = updated
            weatherEditor.applyChosenCoordinate(
                latitude: latitude,
                longitude: longitude,
                name: snapshot.name,
                source: .userChosen,
                tripID: updated.id,
                tripEndedAt: updated.endedAt
            )
            dismissSheet()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func useCurrentLocationForWeather() {
        guard let currentTrip = trip else { return }
        Task {
            do {
                let coordinate = try await locationProvider.requestCurrentCoordinate()
                let snapshot = SpotRef(
                    id: currentTrip.spot?.id ?? UUID().uuidString,
                    name: currentTrip.spot?.name ?? "Current Location",
                    latitude: coordinate.latitude,
                    longitude: coordinate.longitude
                )
                let updated = try coordinator.updateActiveTripSpot(snapshot)
                trip = updated
                weatherEditor.applyChosenCoordinate(
                    latitude: coordinate.latitude,
                    longitude: coordinate.longitude,
                    name: snapshot.name,
                    source: .currentLocation,
                    tripID: updated.id,
                    tripEndedAt: updated.endedAt
                )
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func finishCompleted() {
        completedTrip = nil
        completedWeatherSnapshot = nil
        weatherNote = ""
        tideNote = ""
        notes = ""
        weatherEditor.resetForNewReview()
        phase = .ready
        reloadCatalog()
    }

    func abandonReviewTrip() {
        guard let tripID = trip?.id else { return }
        do {
            weatherEditor.cancelInFlightFetch()
            weatherEditor.clearDraft(tripID: tripID)
            weatherEditor.resetForNewReview()
            try coordinator.discardActiveTrip()
            trip = nil
            completedTrip = nil
            completedWeatherSnapshot = nil
            weatherNote = ""
            tideNote = ""
            notes = ""
            phase = .ready
            stopTicker()
            reloadCatalog()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func prepareBaitPicker(from lure: LureRef) {
        baitUsageNote = ""
        if lure.isUnrecorded {
            selectNotRecordedBait()
            return
        }
        switchSelectedLure = lure
        selectedBaitCategory = lure.category
        if phase == .ready {
            baitUsageNote = selectedBaitNote
        }
    }

    private func resolvedBaitNote() -> String? {
        let trimmed = baitUsageNote.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func resolveSwitchLure() throws -> LureRef {
        if let switchSelectedLure, switchSelectedLure.isUnrecorded {
            return .notRecorded
        }
        if let category = selectedBaitCategory {
            return category.makeRef()
        }
        if let switchSelectedLure {
            if let category = switchSelectedLure.category {
                return category.makeRef()
            }
            return switchSelectedLure
        }
        throw TripSessionError.invalidState("Choose a bait / lure group or Not Recorded")
    }

    private func showToast(_ message: String, allowsUndo: Bool = false) {
        toastMessage = message
        toastAllowsUndo = allowsUndo
        toastTask?.cancel()
        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_200_000_000)
            if toastMessage == message {
                toastMessage = nil
                toastAllowsUndo = false
            }
        }
    }

    private func startTicker() {
        stopTicker()
        tickerTask = Task { @MainActor [weak self] in
            while let self, !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard self.phase == .fishing else { continue }
                self.now = Date()
            }
        }
    }

    private func stopTicker() {
        tickerTask?.cancel()
        tickerTask = nil
    }

    static func buildTimeline(from trip: TripSession) -> [TimelineEventItem] {
        var items: [TimelineEventItem] = []

        for (index, segment) in trip.segments.enumerated() where index > 0 {
            items.append(
                TimelineEventItem(
                    id: "seg-\(segment.id)",
                    kind: .lureSwitch,
                    at: segment.startedAt,
                    title: "Changed bait / lure",
                    detail: segment.lure.name
                )
            )
        }

        for pause in trip.pauses {
            items.append(
                TimelineEventItem(
                    id: "pause-\(pause.id)",
                    kind: .pause,
                    at: pause.startedAt,
                    title: "Paused",
                    detail: "Break time excluded"
                )
            )
            if let endedAt = pause.endedAt {
                items.append(
                    TimelineEventItem(
                        id: "resume-\(pause.id)",
                        kind: .resume,
                        at: endedAt,
                        title: "Resumed",
                        detail: trip.currentSegment?.lure.name ?? "Fishing"
                    )
                )
            }
        }

        for entry in trip.catches {
            items.append(
                TimelineEventItem(
                    id: "catch-\(entry.id)",
                    kind: .catchLogged,
                    at: entry.caughtAt,
                    title: "Logged catch",
                    detail: entry.speciesName
                )
            )
        }

        return items.sorted { $0.at > $1.at }
    }
}

private extension String {
    var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
