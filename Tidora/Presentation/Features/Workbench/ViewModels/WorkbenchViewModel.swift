import CoreLocation
import Foundation
import Observation
import UIKit

struct HomepageWeatherSummary: Equatable {
    var condition: String
    var temperatureText: String
    var windText: String?
    var humidityText: String?
    var locationLabel: String?
    var temperatureC: Double?
    var windSpeedMps: Double?
    var humidity: Double?
}

enum FishingChatRole: String, Codable, Equatable {
    case user
    case assistant
}

enum FishingChatMessageKind: String, Codable, Equatable {
    case tip
    case message
}

struct FishingChatMessageItem: Identifiable, Equatable, Codable {
    let id: String
    let role: FishingChatRole
    let content: String
    let createdAt: Date
    var updatedAt: Date
    var kind: FishingChatMessageKind
    /// Past trip suggested alongside an assistant recommendation.
    var tripID: String?

    init(
        id: String = UUID().uuidString,
        role: FishingChatRole,
        content: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        kind: FishingChatMessageKind = .message,
        tripID: String? = nil
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.kind = kind
        self.tripID = tripID
    }

    enum CodingKeys: String, CodingKey {
        case id, role, content, createdAt, updatedAt, kind, tripID
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        role = try container.decode(FishingChatRole.self, forKey: .role)
        content = try container.decode(String.self, forKey: .content)
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? createdAt
        kind = try container.decodeIfPresent(FishingChatMessageKind.self, forKey: .kind) ?? .message
        tripID = try container.decodeIfPresent(String.self, forKey: .tripID)
    }
}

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
    case methodSwitch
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

struct ChallengeWorkbenchBanner: Equatable {
    var challengeID: String
    var name: String
    var endsAt: Date
    var winRuleTitle: String
    var requiresCatchPhoto: Bool = false
    var requiredMethodName: String? = nil
    var requiredBaitCategoryID: String? = nil

    var locksMethod: Bool {
        !(requiredMethodName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    var locksBait: Bool {
        !(requiredBaitCategoryID?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }
}

enum ChallengeSettlementMode: Equatable {
    case earlySettle
    case normalSubmit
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
    private(set) var challengeBanner: ChallengeWorkbenchBanner?

    var selectedSpot: FishingSpotRecord?
    var methodName: String
    var selectedLure: LureRef = .notRecorded
    var selectedBaitNote = ""
    var errorMessage: String?
    var toastMessage: String?
    var toastAllowsUndo = false
    var activeSheet: WorkbenchSheet?
    var showCollectCatch = false
    var isSavingCatch = false
    /// Prompt on the live fishing UI for challenge trips that skipped Workbench pre-fill.
    var showChallengeTripSetupPrompt = false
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
    var isAnalyzingCatchPhoto = false
    var catchPhotoSuggestion: CatchPhotoAnalysisResult?
    var catchPhotoSuggestionSummary: String?

    var weatherNote = ""
    var tideNote = ""
    var notes = ""

    let weatherEditor: TripWeatherEditorState
    private(set) var completedWeatherSnapshot: WeatherSnapshotPayload?
    private(set) var homepageWeather: HomepageWeatherSummary?
    private(set) var isLoadingHomepageWeather = false
    private(set) var homepageFishingTip: String?
    private(set) var isLoadingHomepageTip = false
    private(set) var isHomepageTipVisible = false
    var showFishingChat = false
    var showStartCountdown = false
    /// In-memory only: every app launch starts a fresh AI conversation.
    private(set) var chatMessages: [FishingChatMessageItem] = []
    var chatDraft = ""
    private(set) var isSendingChat = false
    private(set) var chatErrorMessage: String?
    /// Trips referenced by recommendation cards in the current conversation.
    private var chatTripsByID: [String: TripSession] = [:]

    static let spotRecommendationChipTitle = "Recommend where to fish today based on the current weather"
    private static let spotRecommendationPrompt =
        "Based on today's current weather, recommend where I should go fishing today. "
        + "Use my past fishing records to explain the choice."

    private let coordinator: TripSessionCoordinator
    private let catalog: FishingCatalogPort
    private let weatherSnapshotStore: WeatherSnapshotPort
    private let weatherService: WeatherPort
    private let fishingAdviceRemote: FishingAdviceRemote
    private let fishingChatRemote: FishingChatRemote
    private let aiChatStore: AIChatPort
    private let locationProvider: DeviceLocationProvider
    private var tickerTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var homepageWeatherTask: Task<Void, Never>?
    private var homepageTipTask: Task<Void, Never>?
    private var chatSendTask: Task<Void, Never>?
    private var didRequestHomepageTipThisLaunch = false
    private var didSeedHomepageTipInChat = false
    /// True while the robot row shows the "weather unavailable" notice instead of an AI tip.
    private var isShowingWeatherNotice = false
    private var didDismissWeatherNotice = false
    private var isEndingTrip = false
    /// True when the angler was already on break before opening the review dashboard.
    private(set) var reviewHoldStartedWhilePaused = false
    /// Review dashboard opened via pause-hold (trip still live until Save).
    private(set) var isReviewHoldActive = false

    /// Fired after a trip is saved as completed (for background cloud sync).
    var onTripCompleted: (() -> Void)?

    /// Fired after a challenge-linked trip is saved so Challenges can settle / show outcome.
    var onChallengeTripSettled: ((String, TripSession, ChallengeSettlementMode) -> Void)?

    /// Poll remote challenge while fishing so a finalized result (or endsAt) can close the trip.
    var onPollLiveChallenge: ((String) async -> FishingChallenge?)?

    private(set) var pendingChallengeSettlement: ChallengeSettlementMode?
    private var lastChallengePollAt: Date?

    init(
        coordinator: TripSessionCoordinator,
        catalog: FishingCatalogPort,
        weatherEditor: TripWeatherEditorState,
        weatherSnapshotStore: WeatherSnapshotPort,
        weatherService: WeatherPort,
        fishingAdviceRemote: FishingAdviceRemote,
        fishingChatRemote: FishingChatRemote,
        aiChatStore: AIChatPort,
        locationProvider: DeviceLocationProvider
    ) {
        self.coordinator = coordinator
        self.catalog = catalog
        self.weatherEditor = weatherEditor
        self.weatherSnapshotStore = weatherSnapshotStore
        self.weatherService = weatherService
        self.fishingAdviceRemote = fishingAdviceRemote
        self.fishingChatRemote = fishingChatRemote
        self.aiChatStore = aiChatStore
        self.locationProvider = locationProvider
        // Require an explicit method choice before each new trip.
        self.methodName = ""
        reloadCatalog()
        restoreSession()
        reloadChatHistory()
    }

    var hasChosenStartMethod: Bool {
        !methodName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasChosenStartBait: Bool {
        !selectedLure.isUnrecorded
    }

    var canStartFishing: Bool {
        hasChosenStartMethod && hasChosenStartBait
    }

    var startFishingRequirementHint: String? {
        switch (hasChosenStartMethod, hasChosenStartBait) {
        case (false, false):
            return "Choose a method and bait before starting."
        case (false, true):
            return "Choose a fishing method before starting."
        case (true, false):
            return "Choose a bait or lure before starting."
        case (true, true):
            return nil
        }
    }

    /// True only for a brand-new PK fishing session that still lacks method/bait.
    /// Once effective fishing time has started, this popup must not return.
    var needsChallengeTripSetup: Bool {
        guard isChallengeLinkedTrip, phase == .fishing || phase == .paused else { return false }
        guard trip?.challengeEffectiveStartedAt == nil else { return false }
        return !challengeSetupMethodReady || !challengeSetupBaitReady
    }

    var challengeSetupMethodReady: Bool {
        let name = (trip?.methodName ?? methodName)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return !name.isEmpty
    }

    var challengeSetupBaitReady: Bool {
        let lure = trip?.currentSegment?.lure ?? selectedLure
        return !lure.isUnrecorded
    }

    var challengeSetupSpotLabel: String {
        trip?.spot?.name ?? selectedSpot?.name ?? "Optional"
    }

    var challengeSetupMethodLabel: String {
        challengeSetupMethodReady
            ? (trip?.methodName ?? methodName)
            : "Select method"
    }

    var challengeSetupBaitLabel: String {
        guard challengeSetupBaitReady else { return "Select bait" }
        let lure = trip?.currentSegment?.lure ?? selectedLure
        return lure.categoryTitle ?? lure.name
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
        reloadCatalog(force: false)
        restoreSession()
        reloadChatHistory()
        if phase == .fishing || phase == .paused {
            startTicker()
        }
        if phase == .ready {
            // Weather is TTL-gated; tip still fires at most once per launch.
            refreshHomepageWeather(requestTip: true, force: false)
        }
    }

    /// Chat is session-only; persisted history is intentionally not restored.
    func reloadChatHistory() {}

    func onDisappear() {
        stopTicker()
        // Keep weather/tip tasks alive so the once-per-launch tip can finish
        // even if the user briefly leaves Workbench.
        chatSendTask?.cancel()
    }

    func refreshHomepageWeather(requestTip: Bool = false, force: Bool = true) {
        homepageWeatherTask?.cancel()
        homepageWeatherTask = Task { @MainActor [weak self] in
            await self?.loadHomepageWeather(requestTip: requestTip, force: force)
        }
    }

    /// Pull-to-refresh: update board weather only; never request a new AI tip.
    func refreshHomepageWeatherFromPull() async {
        homepageWeatherTask?.cancel()
        await loadHomepageWeather(requestTip: false, force: true)
    }

    func dismissHomepageTip() {
        if isShowingWeatherNotice {
            isShowingWeatherNotice = false
            didDismissWeatherNotice = true
        }
        homepageTipTask?.cancel()
        homepageTipTask = nil
        isHomepageTipVisible = false
        homepageFishingTip = nil
        isLoadingHomepageTip = false
    }

    func openFishingChat() {
        seedChatWithHomepageTipIfNeeded()
        chatErrorMessage = nil
        showFishingChat = true
    }

    func closeFishingChat() {
        showFishingChat = false
        chatErrorMessage = nil
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    func sendChatMessage() {
        let trimmed = chatDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSendingChat else { return }
        chatDraft = ""
        sendChat(trimmed, recommendTrip: false)
    }

    /// Quick prompt above the composer: weather-based spot advice plus a matching past trip card.
    func sendSpotRecommendation() {
        guard !isSendingChat else { return }
        sendChat(Self.spotRecommendationPrompt, recommendTrip: true)
    }

    func chatTrip(for id: String?) -> TripSession? {
        guard let id else { return nil }
        return chatTripsByID[id]
    }

    func chatWeatherSnapshot(for tripID: String) -> WeatherSnapshotPayload? {
        try? weatherSnapshotStore.loadSnapshot(tripID: tripID)
    }

    private func sendChat(_ trimmed: String, recommendTrip: Bool) {
        seedChatWithHomepageTipIfNeeded()
        chatErrorMessage = nil
        appendChatMessage(
            FishingChatMessageItem(role: .user, content: trimmed, kind: .message)
        )
        isSendingChat = true

        let outbound = chatMessages.map {
            FishingChatMessagePayload(role: $0.role.rawValue, content: $0.content)
        }
        let context = makeFishingChatContext()
        let completed = recommendTrip ? ((try? coordinator.completedTrips()) ?? []) : []

        chatSendTask?.cancel()
        chatSendTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let dto = try await fishingChatRemote.send(
                    FishingChatRequestPayload(messages: outbound, context: context)
                )
                guard !Task.isCancelled else { return }
                var reply = dto.reply.trimmingCharacters(in: .whitespacesAndNewlines)
                if reply.isEmpty {
                    AppLogger.error(
                        "AI chat empty from server. source=\(dto.source ?? "nil") reason=\(dto.reason ?? "nil")"
                    )
                    reply = Self.localChatReply(for: trimmed, weather: homepageWeather)
                }
                appendAssistantReply(reply, recommendTrip: recommendTrip, trips: completed)
                isSendingChat = false
            } catch {
                guard !Task.isCancelled else { return }
                AppLogger.error("AI chat request failed: \(error.localizedDescription)")
                appendAssistantReply(
                    Self.localChatReply(for: trimmed, weather: homepageWeather),
                    recommendTrip: recommendTrip,
                    trips: completed
                )
                isSendingChat = false
            }
        }
    }

    private func appendAssistantReply(_ reply: String, recommendTrip: Bool, trips: [TripSession]) {
        var tripID: String?
        if recommendTrip, let trip = recommendedTrip(for: reply, from: trips) {
            chatTripsByID[trip.id] = trip
            tripID = trip.id
        }
        appendChatMessage(
            FishingChatMessageItem(role: .assistant, content: reply, kind: .message, tripID: tripID)
        )
    }

    /// Prefers a trip whose spot the reply names; otherwise the trip that best matches today's weather and catches.
    private func recommendedTrip(for reply: String, from trips: [TripSession]) -> TripSession? {
        let candidates = trips.filter { $0.endedAt != nil || !$0.catches.isEmpty }
        guard !candidates.isEmpty else { return nil }

        let lowerReply = reply.lowercased()
        let mentioned = candidates.filter { trip in
            guard let name = trip.spot?.name.trimmingCharacters(in: .whitespacesAndNewlines),
                  name.count >= 3 else { return false }
            return lowerReply.contains(name.lowercased())
        }
        let pool = mentioned.isEmpty ? candidates : mentioned

        return pool.max { lhs, rhs in
            let left = recommendationScore(lhs)
            let right = recommendationScore(rhs)
            if left != right { return left < right }
            return lhs.startedAt < rhs.startedAt
        }
    }

    private func recommendationScore(_ trip: TripSession) -> Double {
        let catchCount = trip.catches.reduce(0) { $0 + $1.quantity }
        var score = Double(min(catchCount, 20))
        if trip.spot != nil { score += 2 }

        guard let today = homepageWeather, today.condition != "Unavailable",
              let values = chatWeatherSnapshot(for: trip.id)?.confirmedData else {
            return score
        }
        if let condition = values.condition?.lowercased(), !condition.isEmpty {
            let todayCondition = today.condition.lowercased()
            if todayCondition.contains(condition) || condition.contains(todayCondition) {
                score += 4
            }
        }
        if let past = values.airTemperatureC, let now = today.temperatureC, abs(past - now) <= 5 {
            score += 2
        }
        if let past = values.windSpeedMps, let now = today.windSpeedMps, abs(past - now) <= 3 {
            score += 1
        }
        return score
    }

    private func seedChatWithHomepageTipIfNeeded() {
        guard !didSeedHomepageTipInChat, !isShowingWeatherNotice else { return }
        let tip = homepageFishingTip?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !tip.isEmpty else { return }
        didSeedHomepageTipInChat = true
        appendChatMessage(
            FishingChatMessageItem(role: .assistant, content: tip, kind: .tip)
        )
    }

    private func appendChatMessage(_ message: FishingChatMessageItem) {
        chatMessages.append(message)
    }

    private func makeFishingChatContext() -> FishingChatContextPayload {
        let trips = (try? coordinator.completedTrips()) ?? []
        return FishingChatContextBuilder.build(
            todayWeather: homepageWeather,
            spots: spots,
            trips: trips,
            weatherSnapshot: { [weatherSnapshotStore] tripID in
                try? weatherSnapshotStore.loadSnapshot(tripID: tripID)
            }
        )
    }

    func reloadCatalog(force: Bool = true) {
        let gate = DataFreshnessGate.shared
        guard gate.begin(
            .workbenchCatalog,
            ttl: DataFreshnessGate.TTL.workbenchCatalog,
            force: force || spots.isEmpty
        ) else {
            return
        }
        do {
            spots = try catalog.loadSpots()
            lures = try catalog.loadLures()
            gate.end(.workbenchCatalog, success: true)
        } catch {
            gate.end(.workbenchCatalog, success: false)
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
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
            if challengeBanner == nil,
               let challengeID = active.challengeID,
               let endsAt = active.challengeEndsAt {
                challengeBanner = ChallengeWorkbenchBanner(
                    challengeID: challengeID,
                    name: "Challenge",
                    endsAt: endsAt,
                    winRuleTitle: "Most catches",
                    requiresCatchPhoto: active.challengeRequiresCatchPhoto
                )
            }
            if active.needsCompletion {
                phase = .review
                isReviewHoldActive = false
                stopTicker()
                weatherEditor.bindTripID(active.id)
                weatherEditor.prepare(for: active)
            } else if isReviewHoldActive,
                      active.status == .paused,
                      active.endedAt == nil {
                // Exit/End opened the save dashboard under a pause hold — do not bounce back to live UI.
                phase = .review
                startTicker()
            } else if active.status == .paused {
                phase = .paused
                startTicker()
                checkChallengeAutoEnd()
            } else if active.isLive {
                phase = .fishing
                startTicker()
                checkChallengeAutoEnd()
            }
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    func present(_ sheet: WorkbenchSheet) {
        if sheet == .logCatch {
            openCollectCatch()
            return
        }
        if sheet == .switchLure, !allowsSwitchBait {
            showToast("Bait is locked by this challenge")
            return
        }
        if (sheet == .switchMethod || sheet == .tripSettings), !allowsSwitchMethod {
            showToast("Method is locked by this challenge")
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
        isAnalyzingCatchPhoto = false
        catchPhotoSuggestion = nil
        catchPhotoSuggestionSummary = nil
        errorMessage = nil
        isSavingCatch = false
        showCollectCatch = true
    }

    var selectedCatalogSpecies: FishSpecies? {
        FishSpeciesCatalog.species(id: selectedSpeciesID)
    }

    var selectedCatchPrefersCount: Bool {
        useOtherSpecies || (selectedCatalogSpecies?.prefersCountOverLength ?? false)
    }

    func dismissCollectCatch() {
        guard !isSavingCatch else { return }
        showCollectCatch = false
        catchPhotoData = nil
        isAnalyzingCatchPhoto = false
        catchPhotoSuggestion = nil
        catchPhotoSuggestionSummary = nil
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
        if data == nil {
            isAnalyzingCatchPhoto = false
            catchPhotoSuggestion = nil
            catchPhotoSuggestionSummary = nil
        }
    }

    func analyzeCatchPhoto(_ image: UIImage, measuredLengthCm: Double?) async {
        isAnalyzingCatchPhoto = true
        catchPhotoSuggestion = nil
        catchPhotoSuggestionSummary = "Analyzing photo with Vision…"
        errorMessage = nil

        let result = await CatchPhotoVisionAnalyzer.analyze(
            image: image,
            measuredLengthCm: measuredLengthCm
        )

        isAnalyzingCatchPhoto = false
        catchPhotoSuggestion = result
        catchPhotoSuggestionSummary = result.summary

        guard result.hasSuggestion else { return }

        if let speciesID = result.speciesID,
           let species = FishSpeciesCatalog.species(id: speciesID) {
            selectCatchSpecies(species)
        }

        if let lengthCm = result.lengthCm {
            lengthText = CatchMeasurementConverter.lengthInputText(
                cm: lengthCm,
                system: measurementSystem
            )
        }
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
        let normalized = FishingMethodOption.normalizedName(name)
        methodName = normalized
        catalog.saveLastMethodName(normalized)
        if canStartFishing {
            errorMessage = nil
        }
    }

    func switchMethod(_ name: String) {
        guard allowsSwitchMethod else {
            showToast("Method is locked by this challenge")
            dismissSheet()
            return
        }
        let normalized = FishingMethodOption.normalizedName(name)
        if phase == .fishing || phase == .paused {
            do {
                trip = try coordinator.updateActiveTripMethod(normalized)
                methodName = normalized
                errorMessage = nil
                dismissSheet()
                refreshChallengeTripSetupPromptAfterEdit()
            } catch {
                if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
            }
            return
        }
        selectMethod(normalized)
        dismissSheet()
    }

    func selectSpot(_ spot: FishingSpotRecord?) {
        selectedSpot = spot
        if phase == .fishing || phase == .paused, let spot {
            do {
                trip = try coordinator.updateActiveTripSpot(
                    SpotRef(
                        id: spot.id,
                        name: spot.name,
                        latitude: spot.latitude,
                        longitude: spot.longitude
                    )
                )
                errorMessage = nil
            } catch {
                if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
            }
        }
        activeSheet = nil
        if phase == .ready {
            refreshHomepageWeather()
        } else if phase == .fishing || phase == .paused {
            refreshChallengeTripSetupPromptAfterEdit()
        }
    }

    func skipSpot() {
        selectedSpot = nil
        activeSheet = nil
        if phase == .ready {
            refreshHomepageWeather()
        }
    }

    private func loadHomepageWeather(requestTip: Bool, force: Bool = true) async {
        let gate = DataFreshnessGate.shared
        let shouldFetch = gate.begin(
            .workbenchWeather,
            ttl: DataFreshnessGate.TTL.workbenchWeather,
            force: force || homepageWeather == nil
        )
        if !shouldFetch {
            if requestTip, let homepageWeather {
                requestHomepageTipIfNeeded(for: homepageWeather)
            }
            return
        }

        isLoadingHomepageWeather = true
        defer { isLoadingHomepageWeather = false }

        do {
            let coordinate: CLLocationCoordinate2D
            let locationLabel: String?
            // Prefer the current fishing spot only (active trip or ready selection).
            // Never fall back to a past/saved spot — default to the device location.
            if let tripSpot = trip?.spot,
               let latitude = tripSpot.latitude,
               let longitude = tripSpot.longitude {
                coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
                locationLabel = tripSpot.name
            } else if let spot = selectedSpot, let spotCoordinate = spot.coordinate {
                coordinate = spotCoordinate
                locationLabel = spot.name
            } else {
                coordinate = try await locationProvider.requestCurrentCoordinate()
                locationLabel = "Near you"
            }

            let result = try await weatherService.fetchCurrentWeather(
                for: WeatherFetchRequest(
                    coordinate: coordinate,
                    locationName: locationLabel,
                    tripEndedAt: Date()
                )
            )
            let system = measurementSystem
            let condition = result.values.condition?.trimmingCharacters(in: .whitespacesAndNewlines)
            let humidityFraction = result.values.humidity
            let humidityText: String? = {
                guard let humidityFraction else { return nil }
                return "\(Int((humidityFraction * 100).rounded()))%"
            }()
            let summary = HomepageWeatherSummary(
                condition: (condition?.isEmpty == false) ? condition! : "Unknown",
                temperatureText: WeatherUnitConverter.temperatureDisplay(
                    celsius: result.values.airTemperatureC,
                    system: system
                ) ?? "--",
                windText: WeatherUnitConverter.windDisplay(
                    mps: result.values.windSpeedMps,
                    system: system
                ),
                humidityText: humidityText,
                locationLabel: locationLabel,
                temperatureC: result.values.airTemperatureC,
                windSpeedMps: result.values.windSpeedMps,
                humidity: humidityFraction
            )
            homepageWeather = summary
            gate.end(.workbenchWeather, success: true)
            didDismissWeatherNotice = false
            clearWeatherNoticeIfNeeded()
            if requestTip {
                requestHomepageTipIfNeeded(for: summary)
            }
        } catch {
            gate.end(.workbenchWeather, success: false)
            // Keep prior weather if refresh fails; show a quiet fallback only when empty.
            if homepageWeather == nil {
                homepageWeather = HomepageWeatherSummary(
                    condition: "Unavailable",
                    temperatureText: "--",
                    windText: nil,
                    humidityText: nil,
                    locationLabel: nil,
                    temperatureC: nil,
                    windSpeedMps: nil,
                    humidity: nil
                )
            }
            if !(error is CancellationError), homepageWeather?.condition == "Unavailable" {
                showWeatherUnavailableNotice()
            }
        }
    }

    /// Robot row message when weather cannot be loaded (same fetch logic, only the fallback text is new).
    private func showWeatherUnavailableNotice() {
        guard !isShowingWeatherNotice, !didDismissWeatherNotice else { return }
        isShowingWeatherNotice = true
        isHomepageTipVisible = true
        isLoadingHomepageTip = false
        homepageFishingTip = "Unable to get current weather information. Please enable location to get it."
    }

    private func clearWeatherNoticeIfNeeded() {
        guard isShowingWeatherNotice else { return }
        isShowingWeatherNotice = false
        isHomepageTipVisible = false
        isLoadingHomepageTip = false
        homepageFishingTip = nil
    }

    private func requestHomepageTipIfNeeded(for weather: HomepageWeatherSummary) {
        guard !didRequestHomepageTipThisLaunch else { return }
        guard weather.condition != "Unavailable" else { return }
        didRequestHomepageTipThisLaunch = true
        isHomepageTipVisible = true
        isLoadingHomepageTip = true
        homepageFishingTip = nil

        homepageTipTask?.cancel()
        homepageTipTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let advice = try await fishingAdviceRemote.fetchAdvice(
                    FishingAdviceRequestPayload(
                        condition: weather.condition,
                        temperatureC: weather.temperatureC,
                        windSpeedMps: weather.windSpeedMps,
                        humidity: weather.humidity,
                        locationName: weather.locationLabel
                    )
                )
                guard !Task.isCancelled else { return }
                let tip = advice.tip.trimmingCharacters(in: .whitespacesAndNewlines)
                if !tip.isEmpty {
                    homepageFishingTip = tip
                } else {
                    AppLogger.error(
                        "AI tip empty from server. source=\(advice.source ?? "nil") reason=\(advice.reason ?? "nil")"
                    )
                    homepageFishingTip = Self.fallbackHomepageTip(for: weather)
                }
                isLoadingHomepageTip = false
                seedChatWithHomepageTipIfNeeded()
            } catch {
                guard !Task.isCancelled else { return }
                AppLogger.error("AI tip request failed: \(error.localizedDescription)")
                homepageFishingTip = Self.fallbackHomepageTip(for: weather)
                isLoadingHomepageTip = false
                seedChatWithHomepageTipIfNeeded()
            }
        }
    }

    private static func fallbackHomepageTip(for weather: HomepageWeatherSummary) -> String {
        let text = weather.condition.lowercased()
        if text.contains("rain") || text.contains("drizzle") || text.contains("storm") {
            return "Soft rain can wake shore fish. Keep casts short and work deeper edges slowly."
        }
        if text.contains("wind") {
            return "Lean into the windward bank today. Bait fish gather there and predators often follow."
        }
        if text.contains("clear") || text.contains("sun") {
            return "Bright skies favor stealth. Try natural baits near shade lines and deeper drop-offs."
        }
        if text.contains("cloud") {
            return "Cloud cover is a gift. Cover water with confident retrieves and watch for surface activity."
        }
        return "Match today’s conditions, fish the edges patiently, and let the water tell you when to slow down."
    }

    private static func localChatReply(for question: String, weather: HomepageWeatherSummary?) -> String {
        let q = question.lowercased()
        if q.contains("spot") || q.contains("where") {
            return "Start on the nearest structure edge and fan casts until you mark bait or a follow."
        }
        if q.contains("bait") || q.contains("lure") {
            return "Keep one natural bait and one search lure ready. Switch if the first twenty casts stay quiet."
        }
        if q.contains("weather") || q.contains("wind") || q.contains("rain") {
            if let weather {
                return fallbackHomepageTip(for: weather)
            }
            return "Fish the protected bank first, then slide toward moving water if the bite stays soft."
        }
        if let weather {
            return fallbackHomepageTip(for: weather)
        }
        return "Slow down, watch for surface clues, and give each spot a patient first pass before moving."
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
            if phase == .ready {
                refreshHomepageWeather()
            }
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    func beginStartFishingCountdown() {
        guard canStartFishing else {
            errorMessage = nil
            showToast(
                startFishingRequirementHint
                    ?? "Choose a method and bait before starting."
            )
            return
        }
        errorMessage = nil
        showStartCountdown = true
    }

    func finishStartFishingCountdown() {
        showStartCountdown = false
        startFishing()
    }

    func bindChallengeBanner(_ banner: ChallengeWorkbenchBanner?) {
        challengeBanner = banner
        applyLockedGearIfNeeded(from: banner)
        guard var active = trip, active.isLive, let banner else { return }
        var didChange = false
        if active.challengeID == nil {
            active.challengeID = banner.challengeID
            didChange = true
        }
        if active.challengeEndsAt == nil {
            active.challengeEndsAt = banner.endsAt
            didChange = true
        }
        if banner.requiresCatchPhoto, !active.challengeRequiresCatchPhoto {
            active.challengeRequiresCatchPhoto = true
            didChange = true
        }
        if didChange {
            trip = active
            try? coordinator.persistActiveTrip(active)
        }
    }

    private func applyLockedGearIfNeeded(from banner: ChallengeWorkbenchBanner?) {
        guard let banner else { return }
        if banner.locksMethod,
           let method = banner.requiredMethodName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !method.isEmpty {
            methodName = method
        }
        if banner.locksBait,
           let baitID = banner.requiredBaitCategoryID,
           let category = BaitCategory(rawValue: baitID) {
            selectedLure = category.makeRef()
            selectedBaitCategory = category
            selectedBaitNote = ""
        }
    }

    var allowsSwitchMethod: Bool {
        challengeBanner?.locksMethod != true
    }

    var allowsSwitchBait: Bool {
        challengeBanner?.locksBait != true
    }

    /// Challenge rule: catch logging must include a real photo.
    var requiresCatchPhotoForChallenge: Bool {
        challengeBanner?.requiresCatchPhoto == true || trip?.challengeRequiresCatchPhoto == true
    }

    /// Opens Workbench and starts the live challenge trip immediately (setup can happen in-trip).
    func prepareChallengeFishing(_ banner: ChallengeWorkbenchBanner) {
        bindChallengeBanner(banner)
        // Keep the save dashboard open while a pause-hold review is active.
        if isReviewHoldActive || phase == .review || phase == .completed {
            return
        }
        if trip?.isLive == true || phase == .fishing || phase == .paused {
            // Re-show only when this PK trip never finished initial gear setup.
            if trip?.challengeEffectiveStartedAt == nil {
                presentChallengeTripSetupIfNeeded()
            } else {
                showChallengeTripSetupPrompt = false
            }
            return
        }
        // Go straight into fishing (+ setup popup if needed). Never park on Workbench ready
        // with a Start Fishing button for live PK matchups.
        errorMessage = nil
        startChallengeFishing()
    }

    /// Starts a challenge-linked trip without requiring Workbench pre-fill of method/bait.
    func startChallengeFishing() {
        if isReviewHoldActive || phase == .review {
            return
        }
        if let endsAt = resolvedChallengeEndsAt, Date() >= endsAt {
            errorMessage = nil
            showToast("This challenge window has already ended.")
            return
        }
        if trip?.isLive == true {
            phase = trip?.status == .paused ? .paused : .fishing
            if trip?.challengeEffectiveStartedAt == nil {
                presentChallengeTripSetupIfNeeded()
            } else {
                showChallengeTripSetupPrompt = false
            }
            return
        }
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
            let gearReady = hasChosenStartMethod && hasChosenStartBait
            let startedAt = Date()
            let started = try coordinator.startTrip(
                StartTripInput(
                    spot: spotRef,
                    methodName: methodName,
                    lure: selectedLure,
                    baitNote: note.isEmpty ? nil : note,
                    startedAt: startedAt,
                    challengeID: challengeBanner?.challengeID,
                    challengeEndsAt: challengeBanner?.endsAt,
                    challengeRequiresCatchPhoto: challengeBanner?.requiresCatchPhoto ?? false,
                    // Locked / pre-filled gear → effective time starts with the match.
                    // Otherwise wait until the forced setup popup is confirmed.
                    challengeEffectiveStartedAt: gearReady ? startedAt : nil
                )
            )
            trip = started
            phase = .fishing
            startTicker()
            reloadCatalog()
            errorMessage = nil
            presentChallengeTripSetupIfNeeded()
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    func presentChallengeTripSetupIfNeeded() {
        // Popup is only for initial PK entry without fishing gear state.
        guard needsChallengeTripSetup else {
            showChallengeTripSetupPrompt = false
            // Locked / pre-filled gear: start effective time immediately.
            beginChallengeEffectiveTimeIfNeeded()
            return
        }
        showChallengeTripSetupPrompt = true
    }

    func dismissChallengeTripSetupPrompt() {
        let shouldStartEffectiveClock = !needsChallengeTripSetup && trip?.isLive == true
        showChallengeTripSetupPrompt = false
        if shouldStartEffectiveClock {
            beginChallengeEffectiveTimeIfNeeded()
        }
    }

    /// Starts PK effective fishing time once method + bait are confirmed.
    private func beginChallengeEffectiveTimeIfNeeded() {
        guard isChallengeLinkedTrip,
              trip?.challengeEffectiveStartedAt == nil,
              !needsChallengeTripSetup,
              trip?.isLive == true else { return }
        do {
            trip = try coordinator.markChallengeEffectiveStart()
            errorMessage = nil
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    private func refreshChallengeTripSetupPromptAfterEdit() {
        // Forced setup: stay up until method + bait are chosen; then keep showing so user taps Continue.
        if needsChallengeTripSetup {
            showChallengeTripSetupPrompt = true
        }
    }

    func clearChallengeBanner() {
        challengeBanner = nil
        showChallengeTripSetupPrompt = false
    }

    var resolvedChallengeEndsAt: Date? {
        challengeBanner?.endsAt ?? trip?.challengeEndsAt
    }

    var challengeBannerCountdownText: String {
        guard let endsAt = resolvedChallengeEndsAt else { return "00:00:00" }
        let remaining = max(0, Int(endsAt.timeIntervalSince(now)))
        let hours = remaining / 3600
        let minutes = (remaining % 3600) / 60
        let seconds = remaining % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    func startFishing() {
        guard canStartFishing else {
            errorMessage = nil
            showToast(
                startFishingRequirementHint
                    ?? "Choose a method and bait before starting."
            )
            return
        }
        if let endsAt = resolvedChallengeEndsAt, Date() >= endsAt {
            errorMessage = nil
            showToast("This challenge window has already ended.")
            return
        }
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
                    baitNote: note.isEmpty ? nil : note,
                    challengeID: challengeBanner?.challengeID,
                    challengeEndsAt: challengeBanner?.endsAt,
                    challengeRequiresCatchPhoto: challengeBanner?.requiresCatchPhoto ?? false
                )
            )
            trip = started
            phase = .fishing
            startTicker()
            reloadCatalog()
            errorMessage = nil
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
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
            let lure = try resolveSwitchLure()
            guard !lure.isUnrecorded else {
                errorMessage = "Choose a bait or lure before starting."
                return
            }
            selectedLure = lure
            selectedBaitNote = resolvedBaitNote() ?? ""
            activeSheet = nil
            if canStartFishing {
                errorMessage = nil
            }
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    func confirmSwitchLure() {
        guard allowsSwitchBait else {
            showToast("Bait is locked by this challenge")
            dismissSheet()
            return
        }
        do {
            let lure = try resolveSwitchLure()
            guard !lure.isUnrecorded else {
                showToast("Choose a bait or lure to continue.")
                return
            }
            trip = try coordinator.switchLure(to: lure, note: resolvedBaitNote())
            selectedLure = lure
            phase = trip?.status == .paused ? .paused : .fishing
            activeSheet = nil
            reloadCatalog()
            showToast("Bait / lure updated")
            refreshChallengeTripSetupPromptAfterEdit()
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    func saveCatch() {
        Task { @MainActor in
            await saveCatchAsync()
        }
    }

    @MainActor
    private func saveCatchAsync() async {
        guard !isSavingCatch else { return }
        isSavingCatch = true
        errorMessage = nil
        defer { isSavingCatch = false }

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
            var photoURL: String?
            if let catchPhotoData {
                let saved = try await CatchPhotoStore.saveJPEG(catchPhotoData)
                photoFileName = saved.objectPath
                // Only persist a public URL after a successful remote upload.
                photoURL = saved.uploaded ? saved.publicURL?.absoluteString : nil
                if UserDefaultsPreferencesStore().bool(forKey: AppPreferenceKey.saveCatchPhotosToAlbum) {
                    _ = await CatchPhotoAlbumSaver.saveJPEGIfAllowed(catchPhotoData)
                }
            }

            if requiresCatchPhotoForChallenge, photoFileName == nil {
                errorMessage = "This challenge requires a catch photo."
                return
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
                    photoAssetName: nil,
                    photoFileName: photoFileName,
                    photoURL: photoURL,
                    caughtAt: caughtAt,
                    methodName: trip?.methodName ?? methodName,
                    baitName: baitName,
                    baitCategoryID: lure?.categoryID
                )
            )
            lastLoggedCatchID = trip?.catches.first(where: { !previousIDs.contains($0.id) })?.id
            phase = trip?.status == .paused ? .paused : .fishing
            isSavingCatch = false
            dismissCollectCatch()
            showToast("Catch saved", allowsUndo: true)
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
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
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    func pause() {
        do {
            trip = try coordinator.pause()
            phase = .paused
            startTicker()
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    func resume() {
        do {
            trip = try coordinator.resume()
            phase = .fishing
            startTicker()
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    var isChallengeLinkedTrip: Bool {
        trip?.challengeID != nil || challengeBanner != nil
    }

    /// Challenge trips use Exit Match / challenge clock instead of End Trip.
    var allowsManualEndTrip: Bool {
        !isChallengeLinkedTrip
    }

    var allowsChallengeExitMatch: Bool {
        isChallengeLinkedTrip && (phase == .fishing || phase == .paused)
    }

    func beginEnding() {
        guard phase == .fishing || phase == .paused else { return }
        guard !isEndingTrip else { return }
        if isChallengeLinkedTrip {
            // Challenge sessions are closed by Exit Match or the challenge clock.
            checkChallengeAutoEnd(force: true)
            return
        }
        enterReviewDashboard(toast: nil)
    }

    /// Either angler can leave early; current catches settle after the trip is saved.
    func beginChallengeExitMatch() {
        guard allowsChallengeExitMatch else { return }
        pendingChallengeSettlement = .earlySettle
        enterReviewDashboard(
            toast: "Match exited · save this trip to lock your score"
        )
    }

    /// Opens the save dashboard while keeping the trip live under a pause hold.
    private func enterReviewDashboard(toast: String?) {
        guard phase == .fishing || phase == .paused else { return }
        guard !isEndingTrip else { return }
        isEndingTrip = true
        defer { isEndingTrip = false }

        do {
            errorMessage = nil
            let hold = try coordinator.enterReviewHold()
            trip = hold.trip
            reviewHoldStartedWhilePaused = hold.wasAlreadyPaused
            isReviewHoldActive = true
            phase = .review
            startTicker()
            weatherEditor.resetForNewReview()
            if let trip {
                weatherEditor.bindTripID(trip.id)
                weatherEditor.prepare(for: trip)
            }
            if let toast {
                showToast(toast)
            }
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    /// Ends a live challenge trip when `endsAt` is reached.
    func checkChallengeAutoEnd(force: Bool = false) {
        guard trip?.challengeID != nil || challengeBanner != nil else { return }
        guard let endsAt = resolvedChallengeEndsAt else { return }
        guard phase == .fishing || phase == .paused else { return }
        let moment = Date()
        guard force || moment >= endsAt else { return }
        if pendingChallengeSettlement == nil {
            pendingChallengeSettlement = .normalSubmit
        }
        enterReviewDashboard(
            toast: pendingChallengeSettlement == .earlySettle
                ? "Match settled early · save this trip"
                : "Challenge window ended · save this trip"
        )
    }

    func applyRemoteChallengeUpdate(_ challenge: FishingChallenge) {
        let challengeID = challengeBanner?.challengeID ?? trip?.challengeID
        guard let challengeID, challenge.id == challengeID else { return }

        if challenge.endsAt != resolvedChallengeEndsAt {
            if var banner = challengeBanner {
                banner.endsAt = challenge.endsAt
                challengeBanner = banner
            }
            if var active = trip, active.challengeEndsAt != challenge.endsAt {
                active.challengeEndsAt = challenge.endsAt
                trip = active
            }
        }

        if challenge.result != nil {
            if phase == .fishing || phase == .paused {
                pendingChallengeSettlement = .normalSubmit
                enterReviewDashboard(
                    toast: "Match finished · save this trip to keep your log"
                )
            }
        } else if Date() >= challenge.endsAt {
            checkChallengeAutoEnd(force: true)
        }
    }

    func pollLiveChallengeIfNeeded() {
        guard isChallengeLinkedTrip else { return }
        guard phase == .fishing || phase == .paused else { return }
        guard let challengeID = challengeBanner?.challengeID ?? trip?.challengeID else { return }
        let now = Date()
        if let last = lastChallengePollAt, now.timeIntervalSince(last) < 12 {
            return
        }
        lastChallengePollAt = now
        Task { [weak self] in
            guard let self, let onPollLiveChallenge else { return }
            guard let challenge = await onPollLiveChallenge(challengeID) else { return }
            self.applyRemoteChallengeUpdate(challenge)
        }
    }

    func keepFishing() {
        guard let tripID = trip?.id else { return }
        weatherEditor.cancelInFlightFetch()
        weatherEditor.clearDraft(tripID: tripID)
        weatherEditor.resetForNewReview()
        let stayOnBreak = isReviewHoldActive && reviewHoldStartedWhilePaused
        do {
            // Leaving without Save cancels an early-exit settle intent.
            if pendingChallengeSettlement == .earlySettle {
                pendingChallengeSettlement = nil
            }
            trip = try coordinator.reopenForContinuedFishing(resumeFishing: !stayOnBreak)
            isReviewHoldActive = false
            reviewHoldStartedWhilePaused = false
            phase = stayOnBreak ? .paused : .fishing
            startTicker()
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    func saveAndViewRecap() {
        guard let activeTrip = trip else { return }
        weatherEditor.persistDraft(tripID: activeTrip.id)

        let endMoment = Date()
        guard let weatherPayload = weatherEditor.buildConfirmedPayload(
            tripID: activeTrip.id,
            tripEndedAt: activeTrip.endedAt ?? endMoment
        ) else {
            errorMessage = "Fix the highlighted weather fields before saving."
            return
        }

        // Keep the trip location snapshot. Do not replace it with a later catalog edit.
        let spotForSave = activeTrip.spot

        do {
            errorMessage = nil
            // Save is the real end: close the review-hold pause and stamp endedAt.
            trip = try coordinator.finalizeEnding(at: endMoment)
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
            isReviewHoldActive = false
            reviewHoldStartedWhilePaused = false
            stopTicker()
            let settlement = pendingChallengeSettlement
            let challengeID = finished.challengeID
            pendingChallengeSettlement = nil
            challengeBanner = nil
            // Saving finishes the trip; reopen from Spots to view boards.
            finishCompleted()
            onTripCompleted?()
            if let challengeID, let settlement {
                onChallengeTripSettled?(challengeID, finished, settlement)
            }
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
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
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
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
                if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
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
        resetReadyStartSelections()
        phase = .ready
        reloadCatalog()
        refreshHomepageWeather()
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
            pendingChallengeSettlement = nil
            isReviewHoldActive = false
            reviewHoldStartedWhilePaused = false
            weatherNote = ""
            tideNote = ""
            notes = ""
            resetReadyStartSelections()
            phase = .ready
            stopTicker()
            reloadCatalog()
            refreshHomepageWeather()
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    private func resetReadyStartSelections() {
        methodName = ""
        selectedLure = .notRecorded
        selectedBaitNote = ""
        errorMessage = nil
        showChallengeTripSetupPrompt = false
        isReviewHoldActive = false
        reviewHoldStartedWhilePaused = false
    }

    private func prepareBaitPicker(from lure: LureRef) {
        baitUsageNote = ""
        if lure.isUnrecorded {
            // Once a trip requires a bait, never default the picker to "Not Recorded".
            switchSelectedLure = nil
            selectedBaitCategory = nil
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
            throw TripSessionError.invalidState("Choose a bait or lure")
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
        throw TripSessionError.invalidState("Choose a bait or lure")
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
                guard self.phase == .fishing || self.phase == .paused else { continue }
                self.now = Date()
                self.checkChallengeAutoEnd()
                self.pollLiveChallengeIfNeeded()
            }
        }
    }

    private func stopTicker() {
        tickerTask?.cancel()
        tickerTask = nil
    }

    static func buildTimeline(from trip: TripSession) -> [TimelineEventItem] {
        var items: [TimelineEventItem] = []

        for (index, segment) in trip.segments.enumerated() {
            let note = segment.note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let detail = note.isEmpty ? segment.lure.name : "\(segment.lure.name) · \(note)"
            items.append(
                TimelineEventItem(
                    id: "seg-\(segment.id)",
                    kind: .lureSwitch,
                    at: segment.startedAt,
                    title: index == 0 ? "Started with bait / lure" : "Changed bait / lure",
                    detail: detail
                )
            )
        }

        for (index, segment) in trip.methodSegments.enumerated() {
            let detail: String
            if index == 0 {
                detail = segment.methodName
            } else {
                let previous = trip.methodSegments[index - 1].methodName
                detail = previous == segment.methodName
                    ? segment.methodName
                    : "\(previous) → \(segment.methodName)"
            }
            items.append(
                TimelineEventItem(
                    id: "method-\(segment.id)",
                    kind: .methodSwitch,
                    at: segment.startedAt,
                    title: index == 0 ? "Started with fishing method" : "Changed fishing method",
                    detail: detail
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
