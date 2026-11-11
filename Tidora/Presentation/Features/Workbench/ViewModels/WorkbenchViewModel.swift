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
    case logCatch
    case tripSettings
    case moreDetails
    case pastTrip
    case fullTimeline

    var id: String {
        switch self {
        case .spotPicker: return "spot"
        case .switchLure: return "switch"
        case .logCatch: return "catch"
        case .tripSettings: return "settings"
        case .moreDetails: return "more"
        case .pastTrip: return "past"
        case .fullTimeline: return "timeline"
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
    private var lastLoggedCatchID: String?

    var switchSelectedLure: LureRef?
    var selectedBaitCategory: BaitCategory?
    var baitUsageNote = ""
    var newSpotName = ""

    var speciesName = ""
    var useUnknownSpecies = false
    var lengthText = ""
    var caughtAt = Date()

    var weatherNote = ""
    var tideNote = ""
    var notes = ""

    private let coordinator: TripSessionCoordinator
    private let catalog: FishingCatalogPort
    private var tickerTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    init(coordinator: TripSessionCoordinator, catalog: FishingCatalogPort) {
        self.coordinator = coordinator
        self.catalog = catalog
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
        if sheet == .switchLure {
            prepareBaitPicker(from: currentLure)
        }
        if sheet == .logCatch {
            speciesName = ""
            useUnknownSpecies = false
            lengthText = ""
            caughtAt = Date()
        }
        if sheet == .spotPicker {
            newSpotName = ""
        }
        activeSheet = sheet
    }

    func dismissSheet() {
        activeSheet = nil
    }

    func selectMethod(_ name: String) {
        methodName = name
        catalog.saveLastMethodName(name)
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
                    return SpotRef(id: selectedSpot.id, name: selectedSpot.name)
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
            let species: String
            let unknown: Bool
            if useUnknownSpecies {
                species = "Unknown Species"
                unknown = true
            } else {
                let trimmed = speciesName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else {
                    throw TripSessionError.invalidState("Enter a species or choose Unknown Species")
                }
                species = trimmed
                unknown = false
            }
            let length = Double(lengthText.trimmingCharacters(in: .whitespacesAndNewlines))
            let previousIDs = Set(trip?.catches.map(\.id) ?? [])
            trip = try coordinator.logCatch(
                LogCatchInput(
                    speciesName: species,
                    isUnknownSpecies: unknown,
                    lengthCm: length,
                    photoAssetName: "paper",
                    caughtAt: caughtAt
                )
            )
            lastLoggedCatchID = trip?.catches.first(where: { !previousIDs.contains($0.id) })?.id
            phase = trip?.status == .paused ? .paused : .fishing
            activeSheet = nil
            showToast("Catch saved", allowsUndo: true)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func undoLastCatch() {
        guard let catchID = lastLoggedCatchID else { return }
        do {
            trip = try coordinator.undoCatch(id: catchID)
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
        do {
            trip = try coordinator.beginEnding()
            phase = .review
            stopTicker()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func keepFishing() {
        do {
            trip = try coordinator.reopenForContinuedFishing()
            phase = .fishing
            startTicker()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveAndViewRecap() {
        do {
            let finished = try coordinator.saveAndComplete(
                weatherNote: weatherNote.nilIfBlank,
                tideNote: tideNote.nilIfBlank,
                notes: notes.nilIfBlank,
                spot: trip?.spot
            )
            completedTrip = finished
            trip = nil
            phase = .completed
            stopTicker()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func finishCompleted() {
        completedTrip = nil
        weatherNote = ""
        tideNote = ""
        notes = ""
        phase = .ready
        reloadCatalog()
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
